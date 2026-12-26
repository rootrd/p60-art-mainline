/*
 * P60 Art Denial Settings storage override (LD_PRELOAD, aarch64).
 *
 * Denial Settings' "About phone" card calls statvfs("/") and its Storage page
 * calls statvfs($HOME); both only see the 32 GiB root filesystem (p60root)
 * while most of the 512 GB UFS is p60data mounted at /data.
 *
 * For those two paths only, report the whole UFS block device as the total
 * size and count the free space available on both Linux filesystems (/ and
 * /data); everything else (vendor partitions, swap, ext4 metadata/reserved
 * blocks, used files) is reported as used.  All other statvfs callers/paths
 * pass through to the normal libc conversion.
 *
 * Build (aarch64, no libc sysroot needed):
 *   clang-18 --target=aarch64-linux-gnu -O2 -fPIC -fno-stack-protector \
 *       -nostdlib -shared -Wl,-soname,p60-storage-shim.so \
 *       -o p60-storage-shim.so p60_storage_shim.c
 */

typedef unsigned long p60_ulong;

/* aarch64 Linux / glibc 64-bit layouts (verified against device headers). */
struct p60_statfs {
	long f_type;
	long f_bsize;
	long f_blocks;
	long f_bfree;
	long f_bavail;
	long f_files;
	long f_ffree;
	int f_fsid[2];
	long f_namelen;
	long f_frsize;
	long f_flags;
	long f_spare[4];
};

struct p60_statvfs {
	unsigned long f_bsize;
	unsigned long f_frsize;
	unsigned long f_blocks;
	unsigned long f_bfree;
	unsigned long f_bavail;
	unsigned long f_files;
	unsigned long f_ffree;
	unsigned long f_favail;
	unsigned long f_fsid;
	unsigned long f_flag;
	unsigned long f_namemax;
	unsigned int f_type;
	int __f_spare[5];
};

extern int statfs(const char *path, struct p60_statfs *buf);
extern int open(const char *pathname, int flags, ...);
extern long read(int fd, void *buf, unsigned long count);
extern int close(int fd);

static int p60_streq(const char *a, const char *b)
{
	while (*a && *a == *b) {
		a++;
		b++;
	}
	return *a == *b;
}

static unsigned long long p60_frsize(const struct p60_statfs *s)
{
	long fr = s->f_frsize ? s->f_frsize : s->f_bsize;
	return fr > 0 ? (unsigned long long)fr : 4096ULL;
}

static void p60_copy_statfs(const struct p60_statfs *s, struct p60_statvfs *v)
{
	unsigned long long fr = p60_frsize(s);
	int i;

	v->f_bsize = (unsigned long)(s->f_bsize > 0 ? (unsigned long long)s->f_bsize : fr);
	v->f_frsize = (unsigned long)fr;
	v->f_blocks = (unsigned long)(s->f_blocks > 0 ? (unsigned long long)s->f_blocks : 0ULL);
	v->f_bfree = (unsigned long)(s->f_bfree > 0 ? (unsigned long long)s->f_bfree : 0ULL);
	v->f_bavail = (unsigned long)(s->f_bavail > 0 ? (unsigned long long)s->f_bavail : 0ULL);
	v->f_files = (unsigned long)(s->f_files > 0 ? (unsigned long long)s->f_files : 0ULL);
	v->f_ffree = (unsigned long)(s->f_ffree > 0 ? (unsigned long long)s->f_ffree : 0ULL);
	v->f_favail = v->f_ffree;
	v->f_fsid = (unsigned long)(unsigned int)s->f_fsid[0] |
		    ((unsigned long)(unsigned int)s->f_fsid[1] << 32);
	v->f_flag = 0;
	v->f_namemax = (unsigned long)(s->f_namelen > 0 ? (unsigned long long)s->f_namelen : 255ULL);
	v->f_type = (unsigned int)s->f_type;
	for (i = 0; i < 5; i++)
		v->__f_spare[i] = 0;
}

static int p60_read_text(const char *path, char *buf, int cap)
{
	int fd;
	long n;

	fd = open(path, 0);
	if (fd < 0)
		return -1;
	n = read(fd, buf, (unsigned long)(cap - 1));
	close(fd);
	if (n <= 0)
		return -1;
	buf[n] = '\0';
	return (int)n;
}

static unsigned long long p60_disk_bytes(void)
{
	char buf[64];
	int i = 0;
	unsigned long long sectors = 0;

	if (p60_read_text("/sys/block/sda/size", buf, (int)sizeof(buf)) < 0)
		return 0;
	while (i < (int)sizeof(buf) && buf[i] >= '0' && buf[i] <= '9') {
		sectors = sectors * 10ULL + (unsigned long long)(buf[i] - '0');
		i++;
	}
	return sectors * 512ULL;
}

static int p60_whole_disk(struct p60_statvfs *v)
{
	struct p60_statfs rootfs, datafs;
	unsigned long long rfr, dfr, root_total, data_total, total, avail;
	const unsigned long long block = 4096ULL;
	int have_data, i;

	if (statfs("/", &rootfs) != 0)
		return -1;
	rfr = p60_frsize(&rootfs);
	root_total = (unsigned long long)(rootfs.f_blocks > 0 ? rootfs.f_blocks : 0) * rfr;
	avail = (unsigned long long)(rootfs.f_bavail > 0 ? rootfs.f_bavail : 0) * rfr;

	have_data = statfs("/data", &datafs) == 0;
	if (have_data) {
		dfr = p60_frsize(&datafs);
		data_total = (unsigned long long)(datafs.f_blocks > 0 ? datafs.f_blocks : 0) * dfr;
		avail += (unsigned long long)(datafs.f_bavail > 0 ? datafs.f_bavail : 0) * dfr;
	} else {
		dfr = 0;
		data_total = 0;
	}

	total = p60_disk_bytes();
	if (total == 0)
		total = root_total + data_total;
	if (avail > total)
		avail = total;

	p60_copy_statfs(&rootfs, v);
	v->f_bsize = (unsigned long)block;
	v->f_frsize = (unsigned long)block;
	v->f_blocks = (unsigned long)(total / block);
	v->f_bfree = (unsigned long)(avail / block);
	v->f_bavail = (unsigned long)(avail / block);
	if (have_data) {
		v->f_files = (unsigned long)(rootfs.f_files + datafs.f_files);
		v->f_ffree = (unsigned long)(rootfs.f_ffree + datafs.f_ffree);
		v->f_favail = v->f_ffree;
	}
	v->f_fsid = 0;
	v->f_flag = 0;
	v->f_namemax = 255;
	for (i = 0; i < 5; i++)
		v->__f_spare[i] = 0;
	return 0;
}

int statvfs(const char *path, struct p60_statvfs *buf)
{
	struct p60_statfs s;

	if (path && buf &&
	    (p60_streq(path, "/") || p60_streq(path, "/home/p60"))) {
		if (p60_whole_disk(buf) == 0)
			return 0;
	}
	if (!path || !buf)
		return -1;
	if (statfs(path, &s) != 0)
		return -1;
	p60_copy_statfs(&s, buf);
	return 0;
}

int statvfs64(const char *path, struct p60_statvfs *buf)
	__attribute__((alias("statvfs")));
