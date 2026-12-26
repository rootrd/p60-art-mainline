// SPDX-License-Identifier: GPL-2.0
/* Minimal P60 Art IMX858 V4L2 viewer / snapshot tool (GTK3). */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <math.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <dirent.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <poll.h>
#include <time.h>
#include <linux/videodev2.h>
#include <gtk/gtk.h>

#ifndef V4L2_CTRL_WHICH_CUR_VAL
#define V4L2_CTRL_WHICH_CUR_VAL 0
#endif

#define W 3648
#define H 2736
#define DW (W / 4)
#define DH (H / 4)

struct cam {
	int fd;
	void *bufs[4];
	size_t lens[4];
	int subdev_fd;
	int cur_exp, cur_gain;
	int frame_no;
	float wb_r, wb_b;
	unsigned short *ch;
	GtkWidget *image;
	GdkPixbuf *pix;
};

static int sysfs_read_str(const char *path, char *buf, size_t len)
{
	FILE *f = fopen(path, "r");
	if (!f) return -1;
	if (!fgets(buf, len, f)) { fclose(f); return -1; }
	fclose(f);
	size_t n = strlen(buf);
	while (n && (buf[n - 1] == '\n' || buf[n - 1] == '\r')) buf[--n] = 0;
	return 0;
}

static int find_sensor_subdev(void)
{
	DIR *d = opendir("/sys/class/video4linux");
	if (!d) return -1;
	struct dirent *de;
	int ret = -1;
	while ((de = readdir(d))) {
		if (strncmp(de->d_name, "v4l-subdev", 10)) continue;
		char path[256], name[128];
		snprintf(path, sizeof(path), "/sys/class/video4linux/%s/name", de->d_name);
		if (sysfs_read_str(path, name, sizeof(name))) continue;
		if (strstr(name, "imx858")) {
			snprintf(path, sizeof(path), "/dev/%s", de->d_name);
			ret = open(path, O_RDWR);
			if (ret >= 0) break;
		}
	}
	closedir(d);
	return ret;
}

static int cam_set_exp_gain(struct cam *c, int exp, int gain)
{
	if (c->subdev_fd < 0) return -1;
	struct v4l2_ext_control ctrls[2] = {
		{ .id = V4L2_CID_EXPOSURE, .value = exp },
		{ .id = V4L2_CID_ANALOGUE_GAIN, .value = gain },
	};
	struct v4l2_ext_controls ext = {
		.which = V4L2_CTRL_WHICH_CUR_VAL,
		.count = 2,
		.controls = ctrls,
	};
	int r = ioctl(c->subdev_fd, VIDIOC_S_EXT_CTRLS, &ext);
	static int warned;
	if (r < 0 && !warned) {
		fprintf(stderr, "S_EXT_CTRLS failed: %s\n", strerror(errno));
		warned = 1;
	}
	return r;
}

static int cam_start(struct cam *c)
{
	c->fd = open("/dev/video0", O_RDWR | O_NONBLOCK);
	if (c->fd < 0) { perror("open /dev/video0"); return -1; }
	struct v4l2_format fmt = {0};
	fmt.type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
	fmt.fmt.pix_mp.width = W;
	fmt.fmt.pix_mp.height = H;
	fmt.fmt.pix_mp.pixelformat = V4L2_PIX_FMT_SBGGR10P;
	fmt.fmt.pix_mp.num_planes = 1;
	if (ioctl(c->fd, VIDIOC_S_FMT, &fmt) < 0) { perror("S_FMT"); return -1; }
	struct v4l2_requestbuffers rb = {0};
	rb.count = 4; rb.type = fmt.type; rb.memory = V4L2_MEMORY_MMAP;
	if (ioctl(c->fd, VIDIOC_REQBUFS, &rb) < 0) { perror("REQBUFS"); return -1; }
	if (rb.count < 2) return -1;
	for (int i = 0; i < (int)rb.count; i++) {
		struct v4l2_buffer b = {0}; struct v4l2_plane pl[1] = {{0}};
		b.type = rb.type; b.memory = rb.memory; b.index = i;
		b.length = 1; b.m.planes = pl;
		if (ioctl(c->fd, VIDIOC_QUERYBUF, &b) < 0) { perror("QUERYBUF"); return -1; }
		c->lens[i] = pl[0].length;
		c->bufs[i] = mmap(NULL, c->lens[i], PROT_READ | PROT_WRITE,
				  MAP_SHARED, c->fd, pl[0].m.mem_offset);
		if (c->bufs[i] == MAP_FAILED) { perror("mmap"); return -1; }
	}
	for (int i = 0; i < (int)rb.count; i++) {
		struct v4l2_buffer b = {0}; struct v4l2_plane pl[1] = {{0}};
		b.type = rb.type; b.memory = rb.memory; b.index = i;
		b.length = 1; b.m.planes = pl;
		if (ioctl(c->fd, VIDIOC_QBUF, &b) < 0) { perror("QBUF"); return -1; }
	}
	enum v4l2_buf_type t = rb.type;
	if (ioctl(c->fd, VIDIOC_STREAMON, &t) < 0) { perror("STREAMON"); return -1; }
	c->subdev_fd = find_sensor_subdev();
	c->cur_exp = 1600;
	c->cur_gain = 0;
	c->wb_r = 1.0f;
	c->wb_b = 1.0f;
	c->ch = g_malloc((size_t)DW * DH * 3 * sizeof(unsigned short));
	cam_set_exp_gain(c, c->cur_exp, c->cur_gain);
	return 0;
}

static inline unsigned int raw10_pix(const unsigned char *line, int x)
{
	int off = (x >> 2) * 5;
	int k = x & 3;
	/* MIPI RAW10: upper 8 bits in byte k, remaining 2 LSBs in byte 4. */
	return (line[off + k] << 2) | ((line[off + 4] >> (2 * k)) & 3);
}

/* Average every 4x4 BGGR block to one RGB pixel, then AWB + gamma. */
static GdkPixbuf *process_frame(struct cam *c, const unsigned char *raw)
{
	unsigned char *rgb = g_malloc((size_t)DW * DH * 3);
	unsigned long rsum = 0, gsum = 0, bsum = 0;
	unsigned short *ch = c->ch;
	const int bpl = 4560;
	for (int y = 0; y < H; y += 4) {
		const unsigned char *l0 = raw + (size_t)y * bpl;
		const unsigned char *l1 = l0 + bpl;
		const unsigned char *l2 = l1 + bpl;
		const unsigned char *l3 = l2 + bpl;
		unsigned short *out = ch + (size_t)(y / 4) * DW * 3;
		for (int x = 0; x < W; x += 4) {
			unsigned int b = raw10_pix(l0, x) + raw10_pix(l0, x + 2) +
					 raw10_pix(l2, x) + raw10_pix(l2, x + 2);
			unsigned int g = raw10_pix(l0, x + 1) + raw10_pix(l0, x + 3) +
					 raw10_pix(l1, x) + raw10_pix(l1, x + 2) +
					 raw10_pix(l2, x + 1) + raw10_pix(l2, x + 3) +
					 raw10_pix(l3, x) + raw10_pix(l3, x + 2);
			unsigned int r = raw10_pix(l1, x + 1) + raw10_pix(l1, x + 3) +
					 raw10_pix(l3, x + 1) + raw10_pix(l3, x + 3);
			b = (b + 2) / 4;
			g = (g + 4) / 8;
			r = (r + 2) / 4;
			out[0] = r; out[1] = g; out[2] = b;
			rsum += r; gsum += g; bsum += b;
			out += 3;
		}
	}
	unsigned long np = (unsigned long)DW * DH;
	float ravg = (float)rsum / np, gavg = (float)gsum / np, bavg = (float)bsum / np;
	float gr = (ravg > 1.0f) ? gavg / ravg : 1.0f;
	float gb = (bavg > 1.0f) ? gavg / bavg : 1.0f;
	if (gr < 0.5f) gr = 0.5f; if (gr > 3.0f) gr = 3.0f;
	if (gb < 0.5f) gb = 0.5f; if (gb > 3.0f) gb = 3.0f;
	c->wb_r = c->wb_r * 0.8f + gr * 0.2f;
	c->wb_b = c->wb_b * 0.8f + gb * 0.2f;
	for (unsigned long i = 0; i < np; i++) {
		float r = ((float)ch[i * 3] * c->wb_r - 64.0f) / 959.0f;
		float g = ((float)ch[i * 3 + 1] - 64.0f) / 959.0f;
		float b = ((float)ch[i * 3 + 2] * c->wb_b - 64.0f) / 959.0f;
		r = r < 0.0f ? 0.0f : (r > 1.0f ? 1.0f : r);
		g = g < 0.0f ? 0.0f : (g > 1.0f ? 1.0f : g);
		b = b < 0.0f ? 0.0f : (b > 1.0f ? 1.0f : b);
		float rf = powf(r, 0.75f) * 255.0f;
		float gf = powf(g, 0.75f) * 255.0f;
		float bf = powf(b, 0.75f) * 255.0f;
		rgb[i * 3] = (unsigned char)(rf > 255.0f ? 255.0f : rf);
		rgb[i * 3 + 1] = (unsigned char)(gf > 255.0f ? 255.0f : gf);
		rgb[i * 3 + 2] = (unsigned char)(bf > 255.0f ? 255.0f : bf);
	}
	/* Auto exposure: prefer exposure lines, use analogue gain last. */
	int mean = (int)((rsum + gsum + bsum) / (np * 3));
	int exp = c->cur_exp, gain = c->cur_gain;
	if (mean > 0 && mean < 190) {
		if (exp < 6252) {
			exp = exp * 115 / 100 + 30;
			if (exp > 6252) exp = 6252;
		} else if (gain < 978) {
			gain = gain < 16 ? 16 : gain * 115 / 100 + 8;
			if (gain > 978) gain = 978;
		}
	} else if (mean > 360) {
		if (gain > 0) {
			gain = gain > 16 ? gain * 80 / 100 - 4 : 0;
		} else if (exp > 8) {
			exp = exp * 85 / 100;
			if (exp < 8) exp = 8;
		}
	}
	if (exp != c->cur_exp || gain != c->cur_gain) {
		c->cur_exp = exp;
		c->cur_gain = gain;
		cam_set_exp_gain(c, exp, gain);
	}
	GdkPixbuf *pb = gdk_pixbuf_new_from_data(rgb, GDK_COLORSPACE_RGB,
			FALSE, 8, DW, DH, DW * 3,
			(GdkPixbufDestroyNotify)g_free, NULL);
	return pb;
}

static GdkPixbuf *cam_get_frame(struct cam *c)
{
	struct v4l2_buffer b = {0}; struct v4l2_plane pl[1] = {{0}};
	b.type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
	b.memory = V4L2_MEMORY_MMAP;
	b.length = 1; b.m.planes = pl;
	if (ioctl(c->fd, VIDIOC_DQBUF, &b) < 0) return NULL;
	GdkPixbuf *pb = process_frame(c, c->bufs[b.index]);
	b.type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
	b.memory = V4L2_MEMORY_MMAP; b.length = 1; b.m.planes = pl;
	ioctl(c->fd, VIDIOC_QBUF, &b);
	return pb;
}

static gboolean on_tick(gpointer data)
{
	struct cam *c = data;
	struct pollfd pf = { .fd = c->fd, .events = POLLIN };
	int pr = poll(&pf, 1, 0);
	if (pr <= 0 || !(pf.revents & POLLIN)) return G_SOURCE_CONTINUE;
	GdkPixbuf *pb = cam_get_frame(c);
	if (!pb) return G_SOURCE_CONTINUE;
	if (c->pix) g_object_unref(c->pix);
	c->pix = pb;
	gtk_image_set_from_pixbuf(GTK_IMAGE(c->image), pb);
	return G_SOURCE_CONTINUE;
}

static void save_snapshot(struct cam *c)
{
	char dir[512], file[600];
	const char *pic = g_get_user_special_dir(G_USER_DIRECTORY_PICTURES);
	if (!pic || !*pic) pic = g_get_home_dir();
	g_snprintf(dir, sizeof(dir), "%s", pic);
	g_mkdir_with_parents(dir, 0755);
	time_t t = time(NULL); struct tm tmv; char ts[64];
	localtime_r(&t, &tmv);
	strftime(ts, sizeof(ts), "%Y%m%d-%H%M%S", &tmv);
	snprintf(file, sizeof(file), "%s/p60cam-%s.png", dir, ts);
	if (c->pix) {
		gdk_pixbuf_save(c->pix, file, "png", NULL, NULL);
		g_print("saved %s\n", file);
	}
}

static void set_torch(int on)
{
	const char *v = on ? "100" : "0";
	g_file_set_contents("/sys/class/leds/white:flash-0/brightness", v, -1, NULL);
	g_file_set_contents("/sys/class/leds/white:flash-1/brightness", v, -1, NULL);
}

static void on_snap(GtkButton *btn, gpointer data) { save_snapshot(data); }

static void on_torch(GtkToggleButton *btn, gpointer data)
{
	set_torch(gtk_toggle_button_get_active(btn));
}

static void cam_stop(struct cam *c)
{
	enum v4l2_buf_type t = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;

	if (c->fd >= 0) {
		ioctl(c->fd, VIDIOC_STREAMOFF, &t);
		close(c->fd);
		c->fd = -1;
	}
	if (c->subdev_fd >= 0) {
		close(c->subdev_fd);
		c->subdev_fd = -1;
	}
}

static void on_destroy(GtkWidget *w, gpointer data)
{
	struct cam *c = data;
	set_torch(0);
	cam_stop(c);
	gtk_main_quit();
}

static int snapshot_cli(const char *path)
{
	struct cam c = { .fd = -1, .subdev_fd = -1 };
	if (system("/usr/local/sbin/p60-camera-up.sh >/dev/null 2>&1") != 0) {
		fprintf(stderr, "media setup failed\n"); return 1;
	}
	if (cam_start(&c) < 0) return 1;
	struct pollfd pf = { .fd = c.fd, .events = POLLIN };
	GdkPixbuf *last = NULL;
	/* capture ~20 frames so exposure control settles */
	for (int i = 0; i < 20; i++) {
		pf.revents = 0;
		if (poll(&pf, 1, 1000) <= 0) break;
		GdkPixbuf *pb = cam_get_frame(&c);
		if (!pb) continue;
		if (last) g_object_unref(last);
		last = pb;
	}
	if (last) {
		gdk_pixbuf_save(last, path, "png", NULL, NULL);
		g_print("saved %s\n", path);
		g_object_unref(last);
	}
	cam_stop(&c);
	return last ? 0 : 1;
}

int main(int argc, char **argv)
{
	if (argc >= 3 && !strcmp(argv[1], "--snapshot"))
		return snapshot_cli(argv[2]);
	if (system("/usr/local/sbin/p60-camera-up.sh >/dev/null 2>&1") != 0)
		fprintf(stderr, "media setup failed\n");
	struct cam c = { .fd = -1, .subdev_fd = -1 };
	if (cam_start(&c) < 0) return 1;
	gtk_init(&argc, &argv);
	GtkWidget *win = gtk_window_new(GTK_WINDOW_TOPLEVEL);
	gtk_window_set_title(GTK_WINDOW(win), "P60 Camera");
	gtk_window_set_default_size(GTK_WINDOW(win), 912, 720);
	GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0);
	GtkWidget *bar = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6);
	GtkWidget *snap = gtk_button_new_with_label("拍照");
	GtkWidget *torch = gtk_toggle_button_new_with_label("闪光灯");
	GtkWidget *quit = gtk_button_new_with_label("退出");
	gtk_box_pack_start(GTK_BOX(bar), snap, TRUE, TRUE, 0);
	gtk_box_pack_start(GTK_BOX(bar), torch, TRUE, TRUE, 0);
	gtk_box_pack_start(GTK_BOX(bar), quit, TRUE, TRUE, 0);
	c.image = gtk_image_new();
	gtk_widget_set_size_request(c.image, 912, 684);
	gtk_box_pack_start(GTK_BOX(box), c.image, TRUE, TRUE, 0);
	gtk_box_pack_start(GTK_BOX(box), bar, FALSE, FALSE, 0);
	gtk_container_add(GTK_CONTAINER(win), box);
	g_signal_connect(win, "destroy", G_CALLBACK(on_destroy), &c);
	g_signal_connect(snap, "clicked", G_CALLBACK(on_snap), &c);
	g_signal_connect(torch, "toggled", G_CALLBACK(on_torch), &c);
	g_signal_connect(quit, "clicked", G_CALLBACK(gtk_widget_destroy), win);
	g_timeout_add(15, on_tick, &c);
	gtk_widget_show_all(win);
	gtk_main();
	return 0;
}
