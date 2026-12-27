// SPDX-License-Identifier: GPL-2.0
/* P60 Art camera viewer / snapshot tool (GTK3).
 * Supports wide (IMX858), main (IMX789), tele (OV64B) and front (IMX688).
 */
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

#define OUT_MAX_W 720
#define OUT_MAX_H 960

struct cam_cfg {
	const char *key;
	const char *label;
	const char *prefix;
	const char *phy;
	int w, h;
	int default_rot;
	int exp_max;
};

static const struct cam_cfg cam_cfgs[] = {
	{ "wide",  "超广", "imx858",        "msm_csiphy2", 3648, 2736, 90, 6252 },
	{ "main",  "主摄", "p60cam-imx789", "msm_csiphy3", 4000, 3000, 90, 10150 },
	{ "tele",  "长焦", "p60cam-ov64b",  "msm_csiphy0", 4000, 3000, 90, 4548 },
	{ "front", "前摄", "p60cam-imx688", "msm_csiphy4", 4160, 3120, 90, 7062 },
};
#define NCAMS ((int)(sizeof(cam_cfgs) / sizeof(cam_cfgs[0])))

struct cam {
	int fd;
	int subdev_fd;
	void *bufs[4];
	size_t lens[4];
	unsigned int nbufs;
	int cur_cam;
	int rot[NCAMS];
	int cur_exp, cur_gain;
	int w, h, bpl, dw, dh;
	unsigned char *rgb;
	unsigned short *ch;
	float wb_r, wb_b;
	int frame_no;
	GdkPixbuf *pix;
	GtkWidget *win;
	GtkWidget *image;
	GtkWidget *cam_btn;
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

static int find_sensor_subdev(const char *prefix)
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
		if (!strncmp(name, prefix, strlen(prefix))) {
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

static int configure_pipeline(const char *key)
{
	char cmd[256];
	snprintf(cmd, sizeof(cmd),
		 "/usr/local/sbin/p60-camera-up.sh %s >/dev/null 2>&1", key);
	return system(cmd);
}

static void cam_free_bufs(struct cam *c)
{
	for (unsigned int i = 0; i < c->nbufs; i++) {
		if (c->bufs[i] && c->bufs[i] != MAP_FAILED)
			munmap(c->bufs[i], c->lens[i]);
		c->bufs[i] = NULL;
		c->lens[i] = 0;
	}
	c->nbufs = 0;
}

static int cam_start(struct cam *c)
{
	const struct cam_cfg *cfg = &cam_cfgs[c->cur_cam];
	c->fd = -1;
	c->subdev_fd = -1;
	c->pix = NULL;
	c->frame_no = 0;
	c->wb_r = 1.0f;
	c->wb_b = 1.0f;

	if (configure_pipeline(cfg->key)) {
		fprintf(stderr, "media setup failed for %s\n", cfg->key);
		return -1;
	}
	c->fd = open("/dev/video0", O_RDWR | O_NONBLOCK);
	if (c->fd < 0) { perror("open /dev/video0"); return -1; }
	struct v4l2_format fmt = {0};
	fmt.type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
	fmt.fmt.pix_mp.width = cfg->w;
	fmt.fmt.pix_mp.height = cfg->h;
	fmt.fmt.pix_mp.pixelformat = V4L2_PIX_FMT_SBGGR10P;
	fmt.fmt.pix_mp.num_planes = 1;
	if (ioctl(c->fd, VIDIOC_S_FMT, &fmt) < 0) { perror("S_FMT"); goto fail; }
	c->w = fmt.fmt.pix_mp.width;
	c->h = fmt.fmt.pix_mp.height;
	c->bpl = fmt.fmt.pix_mp.plane_fmt[0].bytesperline;
	if (!c->bpl) c->bpl = c->w * 10 / 8;
	c->dw = c->w / 4;
	c->dh = c->h / 4;
	c->ch = g_malloc((size_t)c->dw * c->dh * 3 * sizeof(unsigned short));

	struct v4l2_requestbuffers rb = {0};
	rb.count = 4; rb.type = fmt.type; rb.memory = V4L2_MEMORY_MMAP;
	if (ioctl(c->fd, VIDIOC_REQBUFS, &rb) < 0) { perror("REQBUFS"); goto fail; }
	if (rb.count < 2) goto fail;
	c->nbufs = rb.count;
	for (unsigned int i = 0; i < rb.count; i++) {
		struct v4l2_buffer b = {0}; struct v4l2_plane pl[1] = {{0}};
		b.type = rb.type; b.memory = rb.memory; b.index = i;
		b.length = 1; b.m.planes = pl;
		if (ioctl(c->fd, VIDIOC_QUERYBUF, &b) < 0) { perror("QUERYBUF"); goto fail; }
		c->lens[i] = pl[0].length;
		c->bufs[i] = mmap(NULL, c->lens[i], PROT_READ | PROT_WRITE,
				  MAP_SHARED, c->fd, pl[0].m.mem_offset);
		if (c->bufs[i] == MAP_FAILED) { perror("mmap"); c->bufs[i] = NULL; goto fail; }
	}
	for (unsigned int i = 0; i < rb.count; i++) {
		struct v4l2_buffer b = {0}; struct v4l2_plane pl[1] = {{0}};
		b.type = rb.type; b.memory = rb.memory; b.index = i;
		b.length = 1; b.m.planes = pl;
		if (ioctl(c->fd, VIDIOC_QBUF, &b) < 0) { perror("QBUF"); goto fail; }
	}
	enum v4l2_buf_type t = rb.type;
	if (ioctl(c->fd, VIDIOC_STREAMON, &t) < 0) { perror("STREAMON"); goto fail; }
	c->subdev_fd = find_sensor_subdev(cfg->prefix);
	c->cur_exp = 3000;
	c->cur_gain = 64;
	cam_set_exp_gain(c, c->cur_exp, c->cur_gain);
	fprintf(stderr, "camera %s: %dx%d bpl=%d %s\n",
		cfg->label, c->w, c->h, c->bpl, c->subdev_fd >= 0 ? "ctrls ok" : "no ctrls");
	return 0;
fail:
	cam_free_bufs(c);
	if (c->fd >= 0) close(c->fd);
	c->fd = -1;
	g_free(c->ch); c->ch = NULL;
	return -1;
}

static inline unsigned int raw10_pix(const unsigned char *line, int x)
{
	int off = (x >> 2) * 5;
	int k = x & 3;
	return (line[off + k] << 2) | ((line[off + 4] >> (2 * k)) & 3);
}

static inline float clamp01(float v)
{
	return v < 0.0f ? 0.0f : (v > 1.0f ? 1.0f : v);
}

/* 4x4 BGGR bin -> masked AWB -> rotate -> scale to fit -> gamma/saturation. */
static GdkPixbuf *process_frame(struct cam *c, const unsigned char *raw)
{
	const int dw = c->dw, dh = c->dh, bpl = c->bpl;
	const int r = (c->rot[c->cur_cam] / 90) & 3;
	int or_w = (r & 1) ? dh : dw;
	int or_h = (r & 1) ? dw : dh;
	float scale = 1.0f;
	if (or_w > OUT_MAX_W) scale = (float)OUT_MAX_W / or_w;
	if (or_h * scale > OUT_MAX_H) scale = (float)OUT_MAX_H / or_h;
	if (scale > 1.0f) scale = 1.0f;
	int ow = (int)(or_w * scale + 0.5f);
	int oh = (int)(or_h * scale + 0.5f);
	if (ow < 1) ow = 1;
	if (oh < 1) oh = 1;

	unsigned long rsum = 0, gsum = 0, bsum = 0;
	unsigned long rmsum = 0, gmsum = 0, bmsum = 0, mcnt = 0;
	unsigned short *ch = c->ch;
	for (int y = 0; y < c->h; y += 4) {
		const unsigned char *l0 = raw + (size_t)y * bpl;
		const unsigned char *l1 = l0 + bpl;
		const unsigned char *l2 = l1 + bpl;
		const unsigned char *l3 = l2 + bpl;
		unsigned short *out = ch + (size_t)(y / 4) * dw * 3;
		for (int x = 0; x < c->w; x += 4) {
			unsigned int b = raw10_pix(l0, x) + raw10_pix(l0, x + 2) +
					 raw10_pix(l2, x) + raw10_pix(l2, x + 2);
			unsigned int g = raw10_pix(l0, x + 1) + raw10_pix(l0, x + 3) +
					 raw10_pix(l1, x) + raw10_pix(l1, x + 2) +
					 raw10_pix(l2, x + 1) + raw10_pix(l2, x + 3) +
					 raw10_pix(l3, x) + raw10_pix(l3, x + 2);
			unsigned int rr = raw10_pix(l1, x + 1) + raw10_pix(l1, x + 3) +
					  raw10_pix(l3, x + 1) + raw10_pix(l3, x + 3);
			b = (b + 2) / 4;
			g = (g + 4) / 8;
			rr = (rr + 2) / 4;
			out[0] = rr; out[1] = g; out[2] = b;
			rsum += rr; gsum += g; bsum += b;
			if (rr < 1000 && g < 1000 && b < 1000 && g > 80) {
				rmsum += rr; gmsum += g; bmsum += b; mcnt++;
			}
			out += 3;
		}
	}
	unsigned long np = (unsigned long)dw * dh;
	if (mcnt < np / 50) {
		rmsum = rsum; gmsum = gsum; bmsum = bsum; mcnt = np;
	}
	float ravg = (float)rmsum / mcnt, gavg = (float)gmsum / mcnt,
	      bavg = (float)bmsum / mcnt;
	float gr = (ravg > 1.0f) ? gavg / ravg : 1.0f;
	float gb = (bavg > 1.0f) ? gavg / bavg : 1.0f;
	if (gr < 0.35f) gr = 0.35f;
	if (gr > 3.0f) gr = 3.0f;
	if (gb < 0.35f) gb = 0.35f;
	if (gb > 3.0f) gb = 3.0f;
	if (c->frame_no == 0) {
		c->wb_r = gr;
		c->wb_b = gb;
	} else {
		c->wb_r = c->wb_r * 0.85f + gr * 0.15f;
		c->wb_b = c->wb_b * 0.85f + gb * 0.15f;
	}

	unsigned char *rgb = g_malloc((size_t)ow * oh * 3);
	for (int oy = 0; oy < oh; oy++) {
		float sy = (oy + 0.5f) / scale;
		for (int ox = 0; ox < ow; ox++) {
			float sx = (ox + 0.5f) / scale;
			int bx, by;
			switch (r) {
			case 0: bx = (int)sx; by = (int)sy; break;
			case 1: bx = (int)sy; by = dh - 1 - (int)sx; break;
			case 2: bx = dw - 1 - (int)sx; by = dh - 1 - (int)sy; break;
			default: bx = dw - 1 - (int)sy; by = (int)sx; break;
			}
			if (bx < 0) bx = 0;
			if (bx >= dw) bx = dw - 1;
			if (by < 0) by = 0;
			if (by >= dh) by = dh - 1;
			unsigned long i = (unsigned long)by * dw + bx;
			float rv = ((float)ch[i * 3] * c->wb_r - 64.0f) / 959.0f;
			float gv = ((float)ch[i * 3 + 1] - 64.0f) / 959.0f;
			float bv = ((float)ch[i * 3 + 2] * c->wb_b - 64.0f) / 959.0f;
			rv = clamp01(rv); gv = clamp01(gv); bv = clamp01(bv);
			rv = powf(rv, 0.68f); gv = powf(gv, 0.68f); bv = powf(bv, 0.68f);
			float lum = 0.2126f * rv + 0.7152f * gv + 0.0722f * bv;
			rv = clamp01(lum + (rv - lum) * 1.08f);
			gv = clamp01(lum + (gv - lum) * 1.08f);
			bv = clamp01(lum + (bv - lum) * 1.08f);
			unsigned long o = ((unsigned long)oy * ow + ox) * 3;
			rgb[o] = (unsigned char)(rv * 255.0f + 0.5f);
			rgb[o + 1] = (unsigned char)(gv * 255.0f + 0.5f);
			rgb[o + 2] = (unsigned char)(bv * 255.0f + 0.5f);
		}
	}

	int mean = (int)((rsum + gsum + bsum) / (np * 3));
	int exp = c->cur_exp, gain = c->cur_gain;
	int exp_max = cam_cfgs[c->cur_cam].exp_max;
	if (exp > exp_max) exp = exp_max;
	if (mean > 0 && mean < 190) {
		if (gain < 978) {
			gain = gain < 16 ? 16 : gain * 115 / 100 + 8;
			if (gain > 978) gain = 978;
		} else if (exp < exp_max) {
			exp = exp * 120 / 100 + 30;
			if (exp > exp_max) exp = exp_max;
		}
	} else if (mean > 400) {
		if (exp > 8) {
			exp = exp * 78 / 100;
			if (exp < 8) exp = 8;
		} else if (gain > 0) {
			gain = gain > 16 ? gain * 75 / 100 - 4 : 0;
		}
	}
	if (exp != c->cur_exp || gain != c->cur_gain) {
		c->cur_exp = exp;
		c->cur_gain = gain;
		cam_set_exp_gain(c, exp, gain);
	}
	c->frame_no++;
	return gdk_pixbuf_new_from_data(rgb, GDK_COLORSPACE_RGB,
					FALSE, 8, ow, oh, ow * 3,
					(GdkPixbufDestroyNotify)g_free, NULL);
}

static GdkPixbuf *cam_get_frame(struct cam *c)
{
	struct v4l2_buffer b = {0}; struct v4l2_plane pl[1] = {{0}};
	b.type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
	b.memory = V4L2_MEMORY_MMAP;
	b.length = 1; b.m.planes = pl;
	if (ioctl(c->fd, VIDIOC_DQBUF, &b) < 0) return NULL;
	if (b.index >= c->nbufs || !c->bufs[b.index]) return NULL;
	GdkPixbuf *pb = process_frame(c, c->bufs[b.index]);
	b.type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
	b.memory = V4L2_MEMORY_MMAP; b.length = 1; b.m.planes = pl;
	ioctl(c->fd, VIDIOC_QBUF, &b);
	return pb;
}

static gboolean on_tick(gpointer data)
{
	struct cam *c = data;
	if (c->fd < 0) return G_SOURCE_CONTINUE;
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
	char file[600];
	const char *pic = g_get_user_special_dir(G_USER_DIRECTORY_PICTURES);
	if (!pic || !*pic) pic = g_get_home_dir();
	g_mkdir_with_parents(pic, 0755);
	time_t t = time(NULL); struct tm tmv; char ts[64];
	localtime_r(&t, &tmv);
	strftime(ts, sizeof(ts), "%Y%m%d-%H%M%S", &tmv);
	snprintf(file, sizeof(file), "%s/p60cam-%s-%s.png",
		 pic, cam_cfgs[c->cur_cam].key, ts);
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

static void cam_stop(struct cam *c)
{
	enum v4l2_buf_type t = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
	if (c->fd >= 0) {
		ioctl(c->fd, VIDIOC_STREAMOFF, &t);
		close(c->fd);
		c->fd = -1;
	}
	cam_free_bufs(c);
	if (c->subdev_fd >= 0) {
		close(c->subdev_fd);
		c->subdev_fd = -1;
	}
	g_free(c->ch); c->ch = NULL;
	if (c->pix) { g_object_unref(c->pix); c->pix = NULL; }
	/* release media graph links so libcamera/Flatpak cameras can start */
	system("media-ctl -d /dev/media0 -r >/dev/null 2>&1");
}

static void update_title(struct cam *c)
{
	char title[128];
	snprintf(title, sizeof(title), "P60 Camera - %s (%d°)",
		 cam_cfgs[c->cur_cam].label, c->rot[c->cur_cam]);
	gtk_window_set_title(GTK_WINDOW(c->win), title);
	if (c->cam_btn) {
		char lbl[64];
		snprintf(lbl, sizeof(lbl), "镜头: %s", cam_cfgs[c->cur_cam].label);
		gtk_button_set_label(GTK_BUTTON(c->cam_btn), lbl);
	}
}

static void on_snap(GtkButton *btn, gpointer data) { save_snapshot(data); }

static void on_torch(GtkToggleButton *btn, gpointer data)
{
	set_torch(gtk_toggle_button_get_active(btn));
}

static void on_rotate(GtkButton *btn, gpointer data)
{
	struct cam *c = data;
	c->rot[c->cur_cam] = (c->rot[c->cur_cam] + 90) % 360;
	update_title(c);
}

static void on_switch_cam(GtkButton *btn, gpointer data)
{
	struct cam *c = data;
	if (c->fd >= 0) cam_stop(c);
	c->cur_cam = (c->cur_cam + 1) % NCAMS;
	if (cam_start(c) < 0) {
		fprintf(stderr, "failed to start next camera\n");
	}
	update_title(c);
}

static void on_destroy(GtkWidget *w, gpointer data)
{
	struct cam *c = data;
	set_torch(0);
	cam_stop(c);
	gtk_main_quit();
}

static int snapshot_cli(const char *key, const char *path)
{
	struct cam c = {0};
	c.fd = -1; c.subdev_fd = -1;
	int idx = 0;
	for (int i = 0; i < NCAMS; i++)
		if (!strcmp(cam_cfgs[i].key, key)) idx = i;
	c.cur_cam = idx;
	for (int i = 0; i < NCAMS; i++) c.rot[i] = cam_cfgs[i].default_rot;
	if (cam_start(&c) < 0) return 1;
	struct pollfd pf = { .fd = c.fd, .events = POLLIN };
	GdkPixbuf *last = NULL;
	for (int i = 0; i < 35; i++) {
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
	const char *key = "wide";
	const char *snap_path = NULL;
	for (int i = 1; i < argc; i++) {
		if (!strcmp(argv[i], "--cam") && i + 1 < argc)
			key = argv[++i];
		else if (!strcmp(argv[i], "--snapshot") && i + 1 < argc)
			snap_path = argv[++i];
	}
	if (snap_path)
		return snapshot_cli(key, snap_path);
	struct cam c = {0};
	c.fd = -1; c.subdev_fd = -1;
	c.cur_cam = 0;
	for (int i = 0; i < NCAMS; i++) c.rot[i] = cam_cfgs[i].default_rot;
	for (int i = 0; i < NCAMS; i++)
		if (!strcmp(cam_cfgs[i].key, key)) c.cur_cam = i;
	if (cam_start(&c) < 0) return 1;
	gtk_init(&argc, &argv);
	GtkWidget *win = gtk_window_new(GTK_WINDOW_TOPLEVEL);
	c.win = win;
	gtk_window_set_default_size(GTK_WINDOW(win), 740, 1040);
	GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0);
	GtkWidget *top = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6);
	c.cam_btn = gtk_button_new_with_label("镜头");
	GtkWidget *rot = gtk_button_new_with_label("旋转");
	gtk_box_pack_start(GTK_BOX(top), c.cam_btn, TRUE, TRUE, 0);
	gtk_box_pack_start(GTK_BOX(top), rot, TRUE, TRUE, 0);
	GtkWidget *bar = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6);
	GtkWidget *snap = gtk_button_new_with_label("拍照");
	GtkWidget *torch = gtk_toggle_button_new_with_label("闪光灯");
	GtkWidget *quit = gtk_button_new_with_label("退出");
	gtk_box_pack_start(GTK_BOX(bar), snap, TRUE, TRUE, 0);
	gtk_box_pack_start(GTK_BOX(bar), torch, TRUE, TRUE, 0);
	gtk_box_pack_start(GTK_BOX(bar), quit, TRUE, TRUE, 0);
	c.image = gtk_image_new();
	gtk_widget_set_size_request(c.image, 720, 960);
	gtk_box_pack_start(GTK_BOX(box), c.image, TRUE, TRUE, 0);
	gtk_box_pack_start(GTK_BOX(box), top, FALSE, FALSE, 0);
	gtk_box_pack_start(GTK_BOX(box), bar, FALSE, FALSE, 0);
	gtk_container_add(GTK_CONTAINER(win), box);
	g_signal_connect(win, "destroy", G_CALLBACK(on_destroy), &c);
	g_signal_connect(snap, "clicked", G_CALLBACK(on_snap), &c);
	g_signal_connect(torch, "toggled", G_CALLBACK(on_torch), &c);
	g_signal_connect(c.cam_btn, "clicked", G_CALLBACK(on_switch_cam), &c);
	g_signal_connect(rot, "clicked", G_CALLBACK(on_rotate), &c);
	g_signal_connect(quit, "clicked", G_CALLBACK(gtk_widget_destroy), win);
	update_title(&c);
	g_timeout_add(15, on_tick, &c);
	gtk_widget_show_all(win);
	gtk_main();
	return 0;
}
