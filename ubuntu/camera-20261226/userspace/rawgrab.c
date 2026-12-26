#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <poll.h>
#include <linux/videodev2.h>

#define W 3648
#define H 2736

int main(int argc, char **argv)
{
	int fd = open("/dev/video0", O_RDWR);
	if (fd < 0) { perror("open"); return 1; }
	struct v4l2_format fmt = {0};
	fmt.type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
	fmt.fmt.pix_mp.width = W;
	fmt.fmt.pix_mp.height = H;
	fmt.fmt.pix_mp.pixelformat = V4L2_PIX_FMT_SBGGR10P;
	fmt.fmt.pix_mp.num_planes = 1;
	if (ioctl(fd, VIDIOC_S_FMT, &fmt) < 0) { perror("S_FMT"); return 1; }
	unsigned int bpl = fmt.fmt.pix_mp.plane_fmt[0].bytesperline;
	unsigned int size = fmt.fmt.pix_mp.plane_fmt[0].sizeimage;
	printf("fmt=%ux%u bpl=%u size=%u\n", fmt.fmt.pix_mp.width,
	       fmt.fmt.pix_mp.height, bpl, size);
	struct v4l2_requestbuffers rb = {0};
	rb.count = 4; rb.type = fmt.type; rb.memory = V4L2_MEMORY_MMAP;
	if (ioctl(fd, VIDIOC_REQBUFS, &rb) < 0) { perror("REQBUFS"); return 1; }
	void *bufs[4]; size_t lens[4];
	for (int i = 0; i < 4; i++) {
		struct v4l2_buffer b = {0}; struct v4l2_plane pl[1] = {{0}};
		b.type = rb.type; b.memory = rb.memory; b.index = i;
		b.length = 1; b.m.planes = pl;
		if (ioctl(fd, VIDIOC_QUERYBUF, &b) < 0) { perror("QUERYBUF"); return 1; }
		lens[i] = pl[0].length;
		bufs[i] = mmap(NULL, lens[i], PROT_READ | PROT_WRITE, MAP_SHARED,
			       fd, pl[0].m.mem_offset);
		if (bufs[i] == MAP_FAILED) { perror("mmap"); return 1; }
		memset(bufs[i], 0xAA, lens[i]);
	}
	for (int i = 0; i < 4; i++) {
		struct v4l2_buffer b = {0}; struct v4l2_plane pl[1] = {{0}};
		b.type = rb.type; b.memory = rb.memory; b.index = i;
		b.length = 1; b.m.planes = pl;
		if (ioctl(fd, VIDIOC_QBUF, &b) < 0) { perror("QBUF"); return 1; }
	}
	enum v4l2_buf_type t = rb.type;
	if (ioctl(fd, VIDIOC_STREAMON, &t) < 0) { perror("STREAMON"); return 1; }
	struct pollfd pf = {.fd = fd, .events = POLLIN};
	int pr = poll(&pf, 1, 2000);
	printf("poll=%d revents=%#x\n", pr, pf.revents);
	if (pr <= 0) { ioctl(fd, VIDIOC_STREAMOFF, &t); return 1; }
	struct v4l2_buffer b = {0}; struct v4l2_plane pl[1] = {{0}};
	b.type = rb.type; b.memory = rb.memory; b.length = 1; b.m.planes = pl;
	if (ioctl(fd, VIDIOC_DQBUF, &b) < 0) { perror("DQBUF"); return 1; }
	printf("DQBUF idx=%u bytes=%u seq=%u flags=%#x\n", b.index,
	       pl[0].bytesused, b.sequence, b.flags);
	unsigned char *raw = bufs[b.index];
	size_t n = pl[0].bytesused;
	/* RAW10 packed: groups of 5 bytes = 4 pixels */
	unsigned char *gray = malloc(W * H);
	unsigned long sum = 0;
	unsigned int mn = 1023, mx = 0;
	for (int y = 0; y < H; y++) {
		unsigned char *line = raw + (size_t)y * bpl;
		for (int x = 0; x < W; x += 4) {
			size_t off = (size_t)(x / 4) * 5;
			unsigned int hi = line[off + 4];
			for (int k = 0; k < 4 && x + k < W; k++) {
				unsigned int p = line[off + k] |
					(((hi >> (2 * k)) & 3) << 8);
				if (p < mn) mn = p;
				if (p > mx) mx = p;
				sum += p;
				gray[(size_t)y * W + x + k] = p >> 2;
			}
		}
	}
	printf("raw10 min=%u max=%u mean=%.2f\n", mn, mx,
	       (double)sum / ((double)W * H));
	const char *rawpath = argc > 1 ? argv[1] : "/tmp/frame.raw";
	const char *pgnpath = argc > 2 ? argv[2] : "/tmp/frame.pgm";
	FILE *f = fopen(rawpath, "wb");
	if (f) { fwrite(raw, 1, n, f); fclose(f); }
	/* downscaled 4x PGM for quick visual inspection */
	int dw = W / 4, dh = H / 4;
	FILE *g = fopen(pgnpath, "wb");
	if (g) {
		fprintf(g, "P5\n%d %d\n255\n", dw, dh);
		unsigned char *row = malloc(dw);
		for (int y = 0; y < dh; y++) {
			for (int x = 0; x < dw; x++) {
				unsigned int acc = 0;
				for (int j = 0; j < 4; j++)
					for (int i = 0; i < 4; i++)
						acc += gray[(size_t)(y * 4 + j) * W + x * 4 + i];
				row[x] = acc / 16;
			}
			fwrite(row, 1, dw, g);
		}
		free(row);
		fclose(g);
	}
	free(gray);
	ioctl(fd, VIDIOC_STREAMOFF, &t);
	close(fd);
	return 0;
}
