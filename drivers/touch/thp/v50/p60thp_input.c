// SPDX-License-Identifier: GPL-2.0-only
/*
 * p60thp_input - minimal bound input driver for the P60 (SM8450) Synaptics S3911.
 *
 * This is a mainline spi_driver on the existing p60,thp-probe node.  It does
 * NOT implement Huawei's vendor THP core.  It keeps the confirmed regulator
 * state, resets the TCA6416 P0.2 line, fetches TouchComm's touch report config
 * (command 0x25 with the 3-byte command form seen in the vendor driver), then
 * polls the 1594-byte frame while registering a real evdev/multitouch input
 * device.  The first version only logs non-empty reports while the report
 * layout is being determined; it does not publish coordinates yet.
 */
#include <linux/module.h>
#include <linux/debugfs.h>
#include <linux/spi/spi.h>
#include <linux/regulator/consumer.h>
#include <linux/i2c.h>
#include <linux/delay.h>
#include <linux/input.h>
#include <linux/input/mt.h>
#include <linux/mutex.h>
#include <linux/workqueue.h>
#include <linux/slab.h>
#include <linux/string.h>
#include <linux/kernel.h>
#include <linux/interrupt.h>
#include <linux/of_irq.h>
#include <linux/gpio.h>
#include <linux/kthread.h>
#include <linux/ktime.h>

#define P60THP_FRAME_MAX 1594
#define P60THP_SLOTS 10
#define P60THP_CFG_MAX 1024
#define P60THP_DUMP_MAX 32
#define P60THP_BAD_LOG_MAX 20

static int speed_hz = 10000000;
module_param(speed_hz, int, 0644);
MODULE_PARM_DESC(speed_hz, "SPI speed in Hz (default 10000000)");

static int spi_mode = -1;
module_param(spi_mode, int, 0644);
MODULE_PARM_DESC(spi_mode, "SPI mode 0-3; -1 leaves the DT default");

static int reset_hi_ms = 60;
module_param(reset_hi_ms, int, 0644);
MODULE_PARM_DESC(reset_hi_ms, "Wait after THP reset high; clamped to 20..1000 ms");

static int poll_ms = 8;
module_param(poll_ms, int, 0644);
MODULE_PARM_DESC(poll_ms, "Target frame polling period in ms; clamped to 1..1000 ms");

static int get_config = 1;
module_param(get_config, int, 0644);
MODULE_PARM_DESC(get_config, "Send TouchComm 0x25 to read the touch report config");

static int enable_report = 1;
module_param(enable_report, int, 0644);
MODULE_PARM_DESC(enable_report, "After init send 0x05 01 00 c0 (vendor enable-frame)");
static int exit_sleep = 1;
module_param(exit_sleep, int, 0644);
MODULE_PARM_DESC(exit_sleep, "After init send 0x2d 00 00 (vendor exit-sleep)");
static int report_mode = 1;
module_param(report_mode, int, 0644);
MODULE_PARM_DESC(report_mode, "0 none, 1 C7 2E 00 (to AP), 2 C7 4C 00 (use_ap_gesture)");
static int set_ap_state = 0;
module_param(set_ap_state, int, 0644);
MODULE_PARM_DESC(set_ap_state, "Also send C7 4C 01 and C7 2A (vendor set_ap_state)");
static int use_irq = 1;
module_param(use_irq, int, 0644);
MODULE_PARM_DESC(use_irq, "Try GPIO56 IRQ in addition to polling");

#define P60_GRID_W 40
#define P60_GRID_ROWS 18
#define P60_GRID_N 720
#define P60_GRID_OFFSET 4 /* int16 payload offset: 4 metadata words precede grid */
#define P60_GRID_RAW_MIN 5000
#define P60_GRID_RAW_MAX 30000
#define P60_SCREEN_W 1220
#define P60_SCREEN_H 2700

/* Multi-touch decoding: cells, local peaks, per-finger component weights. */
#define P60_CELL_MIN 55
#define P60_PEAK_MIN 110
#define P60_TOUCH_START_WEIGHT 160
#define P60_TOUCH_HOLD_WEIGHT 70
#define P60_MAX_FINGERS P60THP_SLOTS
#define P60_MATCH_RADIUS2 (600 * 600)
#define P60_TOUCH_SMOOTH_DIV 3
/* A new blob must stay present for this many frames before it becomes a
 * contact; a momentary extra peak from a merged two-finger blob (ghost
 * third finger) must not reach HarmonyOS MMI as a new pointer.
 */
#define P60_TOUCH_START_FRAMES 3
#define P60_PENDING_RADIUS2 (300 * 300)

struct p60thp_touch {
	bool active;
	bool report_release;
	u16 id;
	int x, y;
	int raw_x, raw_y;
	int pressure;
};

struct p60thp_blob {
	int x, y, pressure;
};

struct p60thp_pending {
	int x, y;
	int frames;
};

struct p60thp_dev {
	struct spi_device *spi;
	struct input_dev *input;
	struct task_struct *thread;
	struct mutex lock; /* serializes every SPI transfer and cfg access */
	u8 *tx;
	u8 *rx;
	u8 cfg[P60THP_CFG_MAX];
	unsigned int cfg_len;
	unsigned long polls;
	unsigned long idle;
	unsigned long nonempty;
	unsigned long bad;
	unsigned long irqs;
	unsigned int dumps;
	u32 last_hash;
	bool stopped;
	s32 grid_base[P60_GRID_N];
	int grid_n;
	int ntouches;
	u16 next_touch_id;
	struct p60thp_touch touches[P60THP_SLOTS];
	struct p60thp_pending pending[P60THP_SLOTS];
	int npending;
	u8 dbg_buf[P60THP_FRAME_MAX];
	int scan_w[P60_GRID_ROWS][P60_GRID_W];
	u8 scan_seen[P60_GRID_ROWS][P60_GRID_W];
	int scan_queue[P60_GRID_N];
	int scan_comp[P60_GRID_N];
	int scan_pr[P60_GRID_N], scan_pc[P60_GRID_N], scan_pw[P60_GRID_N];
	struct debugfs_blob_wrapper dbg_blob;
	struct dentry *dbg_file;
};

static int tca_set_reset(struct device *dev, bool high)
{
	struct i2c_adapter *adap;
	struct i2c_client *cli;
	int out0, cfg0, ret = 0;

	adap = i2c_get_adapter(0);
	if (!adap)
		return -ENODEV;
	cli = i2c_new_dummy_device(adap, 0x20);
	if (IS_ERR(cli)) {
		ret = PTR_ERR(cli);
		goto put_adap;
	}
	out0 = i2c_smbus_read_byte_data(cli, 0x02);
	cfg0 = i2c_smbus_read_byte_data(cli, 0x06);
	if (out0 < 0 || cfg0 < 0) {
		ret = -EIO;
		goto put_cli;
	}
	out0 = (out0 & ~BIT(2)) | (high ? BIT(2) : 0);
	ret = i2c_smbus_write_byte_data(cli, 0x02, out0);
	if (ret) {
		dev_err(dev, "p60thp: TCA out0 write err %d\n", ret);
		goto put_cli;
	}
	if (cfg0 & BIT(2)) {
		ret = i2c_smbus_write_byte_data(cli, 0x06, cfg0 & ~BIT(2));
		if (ret)
			dev_err(dev, "p60thp: TCA cfg0 write err %d\n", ret);
	}
	ret = 0;
put_cli:
	i2c_unregister_device(cli);
put_adap:
	i2c_put_adapter(adap);
	return ret;
}

static int p60thp_xfer(struct spi_device *spi, const void *txb, void *rxb,
		       unsigned int len)
{
	struct spi_transfer x = { .tx_buf = txb, .rx_buf = rxb, .len = len };
	struct spi_message m;

	spi_message_init(&m);
	spi_message_add_tail(&x, &m);
	return spi_sync(spi, &m);
}

static u32 p60thp_hash(const u8 *buf, unsigned int len)
{
	u32 h = 2166136261U;
	unsigned int i;

	for (i = 0; i < len; i++) {
		h ^= buf[i];
		h *= 16777619U;
	}
	return h;
}

static void p60thp_dump(struct device *dev, const char *tag, const u8 *buf,
			unsigned int len)
{
	unsigned int off;

	for (off = 0; off < len; off += 64) {
		unsigned int n = len - off;

		if (n > 64)
			n = 64;
		dev_info(dev, "p60thp: %s+%u %*phN\n", tag, off, n, buf + off);
	}
}

static void p60thp_get_cfg(struct p60thp_dev *p)
{
	const u8 cmd[3] = { 0x25, 0x00, 0x00 };
	u8 junk[3] = { 0 };
	unsigned int attempt, plen;
	int ret;

	memset(p->rx, 0, P60THP_FRAME_MAX);
	memset(p->tx, 0xff, P60THP_FRAME_MAX);
	ret = p60thp_xfer(p->spi, cmd, junk, sizeof(cmd));
	dev_info(&p->spi->dev, "p60thp: GET_TOUCH_REPORT_CONFIG cmd25 write ret=%d\n", ret);
	if (ret)
		return;

	for (attempt = 0; attempt < 5; attempt++) {
		msleep(50);
		memset(p->rx, 0, P60THP_FRAME_MAX);
		memset(p->tx, 0xff, P60THP_FRAME_MAX);
		ret = p60thp_xfer(p->spi, p->tx, p->rx, P60THP_FRAME_MAX);
		plen = p->rx[2] | ((unsigned int)p->rx[3] << 8);
		dev_info(&p->spi->dev, "p60thp: cfg25 try=%u ret=%d hdr=%02x %02x %02x %02x plen=%u\n",
			 attempt, ret, p->rx[0], p->rx[1], p->rx[2], p->rx[3], plen);
		if (ret)
			continue;
		if (p->rx[0] != 0xa5) {
			dev_info(&p->spi->dev, "p60thp: cfg25 non-marker head=%16phN\n", p->rx);
			continue;
		}
		if (p->rx[1] == 0x01 && plen > 0 && plen <= P60THP_FRAME_MAX - 4) {
			p->cfg_len = plen < P60THP_CFG_MAX ? plen : P60THP_CFG_MAX;
			memcpy(p->cfg, p->rx + 4, p->cfg_len);
			dev_info(&p->spi->dev, "p60thp: TOUCH_CONFIG ok len=%u stored=%u hash=%08x\n",
				 plen, p->cfg_len, p60thp_hash(p->cfg, p->cfg_len));
			p60thp_dump(&p->spi->dev, "cfg25", p->cfg, p->cfg_len);
			return;
		}
		if (p->rx[1] == 0x00 && plen == 0)
			continue;
		if (p->rx[1] != 0x00) {
			dev_info(&p->spi->dev, "p60thp: cfg25 non-ok reply head=%32phN\n", p->rx);
			continue;
		}
	}
	dev_info(&p->spi->dev, "p60thp: TOUCH_CONFIG not obtained; cfg_len=0\n");
}


static int p60thp_send_simple_cmd(struct p60thp_dev *p, const u8 *cmd,
				  unsigned int clen)
{
	u8 rsp[16];
	unsigned int i;
	int ret;

	if (clen == 0 || clen > 16)
		return -EINVAL;
	memset(p->tx, 0xff, P60THP_FRAME_MAX);
	memset(p->rx, 0, P60THP_FRAME_MAX);
	memcpy(p->tx, cmd, clen);
	ret = p60thp_xfer(p->spi, p->tx, p->rx, clen);
	dev_info(&p->spi->dev, "p60thp: cmd %02x %02x %02x ret=%d\n",
		 cmd[0], clen > 1 ? cmd[1] : 0, clen > 2 ? cmd[2] : 0, ret);
	if (ret)
		return ret;
	for (i = 0; i < 5; i++) {
		msleep(50);
		memset(p->tx, 0xff, sizeof(rsp));
		memset(rsp, 0, sizeof(rsp));
		ret = p60thp_xfer(p->spi, p->tx, rsp, sizeof(rsp));
		if (ret)
			continue;
		dev_info(&p->spi->dev, "p60thp: cmd %02x reply %*phN\n",
			 cmd[0], (int)sizeof(rsp), rsp);
		if (rsp[0] == 0xa5 && rsp[1] == 0x01)
			return 0;
	}
	dev_warn(&p->spi->dev, "p60thp: cmd %02x no STATUS_OK\n", cmd[0]);
	return -EIO;
}

static void p60thp_enable_path(struct p60thp_dev *p)
{
	static const u8 enable_cmd[] = { 0x05, 0x01, 0x00, 0xc0 };
	static const u8 exit_sleep_cmd[] = { 0x2d, 0x00, 0x00 };
	static const u8 to_ap_cmd[] = { 0xc7, 0x02, 0x00, 0x2e, 0x00 };
	static const u8 to_ap_gesture_cmd[] = { 0xc7, 0x02, 0x00, 0x4c, 0x00 };
	static const u8 ap_state_cmd[] = { 0xc7, 0x02, 0x00, 0x4c, 0x01 };
	static const u8 gesture_cmd[] = { 0xc7, 0x05, 0x00, 0x2a, 0, 0, 0, 0 };

	if (exit_sleep)
		p60thp_send_simple_cmd(p, exit_sleep_cmd, sizeof(exit_sleep_cmd));
	if (report_mode == 1)
		p60thp_send_simple_cmd(p, to_ap_cmd, sizeof(to_ap_cmd));
	else if (report_mode == 2)
		p60thp_send_simple_cmd(p, to_ap_gesture_cmd, sizeof(to_ap_gesture_cmd));
	if (set_ap_state) {
		p60thp_send_simple_cmd(p, ap_state_cmd, sizeof(ap_state_cmd));
		p60thp_send_simple_cmd(p, gesture_cmd, sizeof(gesture_cmd));
	}
	if (enable_report)
		p60thp_send_simple_cmd(p, enable_cmd, sizeof(enable_cmd));
}


static int p60thp_clamp(int v, int lo, int hi)
{
	if (v < lo)
		return lo;
	if (v > hi)
		return hi;
	return v;
}

static int p60thp_grid_to_x(int sum_row, int sumw)
{
	int x = (int)(((s64)sum_row * P60_SCREEN_W + (s64)sumw * 17 / 2) /
		      ((s64)sumw * 17));
	return p60thp_clamp(x, 0, P60_SCREEN_W - 1);
}

static int p60thp_grid_to_y(int sum_col, int sumw)
{
	int y = (int)(((s64)sum_col * P60_SCREEN_H + (s64)sumw * 39 / 2) /
		      ((s64)sumw * 39));
	return p60thp_clamp(y, 0, P60_SCREEN_H - 1);
}

static void p60thp_touch_decode(struct p60thp_dev *p, unsigned int plen)
{
	s16 *v = (s16 *)(p->rx + 4);
	int (*w)[P60_GRID_W] = p->scan_w;
	u8 (*seen)[P60_GRID_W] = p->scan_seen;
	int *queue = p->scan_queue;
	int *comp = p->scan_comp;
	int *pr = p->scan_pr, *pc = p->scan_pc, *pw = p->scan_pw;
	struct p60thp_blob blobs[P60_MAX_FINGERS];
	int nblobs = 0;
	bool old_used[P60THP_SLOTS];
	bool new_used[P60_MAX_FINGERS];
	bool matched[P60THP_SLOTS];
	bool old_active[P60THP_SLOTS];
	bool slot_taken[P60THP_SLOTS];
	bool old_pending_used[P60THP_SLOTS];
	struct p60thp_pending new_pending[P60THP_SLOTS];
	int new_npending = 0;
	struct { int d2, oi, ni; } pairs[P60THP_SLOTS * P60_MAX_FINGERS];
	int npairs = 0;
	int min_weight = p->ntouches ? P60_TOUCH_HOLD_WEIGHT : P60_TOUCH_START_WEIGHT;
	int r, c, i, j, k;

	if (p->rx[1] != 0xc0 ||
	    plen < (P60_GRID_OFFSET + P60_GRID_N) * 2)
		return;

	if (p->grid_n < 100) {
		for (j = 0; j < P60_GRID_N; j++) {
			int raw = v[P60_GRID_OFFSET + j];

			if (raw < P60_GRID_RAW_MIN || raw > P60_GRID_RAW_MAX)
				continue;
			p->grid_base[j] += raw;
		}
		p->grid_n++;
		if (p->grid_n == 100) {
			for (j = 0; j < P60_GRID_N; j++)
				p->grid_base[j] /= 100;
			dev_info(&p->spi->dev, "p60thp: touch grid baseline ready (40x18, offset=%d)\n",
				 P60_GRID_OFFSET);
		}
		return;
	}

	for (r = 0; r < P60_GRID_ROWS; r++) {
		for (c = 0; c < P60_GRID_W; c++) {
			int idx = r * P60_GRID_W + c;
			int raw = v[P60_GRID_OFFSET + idx];
			int delta = 0;

			seen[r][c] = 0;
			if (raw >= P60_GRID_RAW_MIN && raw <= P60_GRID_RAW_MAX) {
				delta = p->grid_base[idx] - raw;
				if (delta < 0 || delta >= 4000)
					delta = 0;
			}
			w[r][c] = delta;
		}
	}

	/* Split active cells into 4-connected components, then split each
	 * component at local maxima so two fingers sharing a weak bridge
	 * become two blobs.  A single finger keeps the weighted centroid of
	 * all its cells, matching the previous one-point mapping.
	 */
	for (r = 0; r < P60_GRID_ROWS; r++) {
		for (c = 0; c < P60_GRID_W; c++) {
			int qh = 0, qt = 0, comp_n = 0, comp_sum = 0;
			int np = 0, nsel = 0;
			int sel_r[P60_MAX_FINGERS], sel_c[P60_MAX_FINGERS];

			if (w[r][c] < P60_CELL_MIN || seen[r][c])
				continue;

			seen[r][c] = 1;
			queue[qt++] = r * P60_GRID_W + c;
			while (qh < qt) {
				int idx = queue[qh++];
				int cr = idx / P60_GRID_W;
				int cc = idx % P60_GRID_W;
				static const int dr[4] = { -1, 1, 0, 0 };
				static const int dc[4] = { 0, 0, -1, 1 };

				comp[comp_n++] = idx;
				comp_sum += w[cr][cc];
				for (k = 0; k < 4; k++) {
					int nr = cr + dr[k];
					int nc = cc + dc[k];

					if (nr < 0 || nr >= P60_GRID_ROWS ||
					    nc < 0 || nc >= P60_GRID_W)
						continue;
					if (seen[nr][nc] || w[nr][nc] < P60_CELL_MIN)
						continue;
					seen[nr][nc] = 1;
					queue[qt++] = nr * P60_GRID_W + nc;
				}
			}

			if (comp_sum < min_weight)
				continue;

			/* Local-max cells (8-neighbour; plateaus break ties by index). */
			for (i = 0; i < comp_n; i++) {
				int idx = comp[i];
				int cr = idx / P60_GRID_W;
				int cc = idx % P60_GRID_W;
				int cur = w[cr][cc];
				bool peak = cur >= P60_PEAK_MIN;

				for (k = 0; peak && k < 8; k++) {
					static const int rr[8] = { -1, -1, -1, 0, 0, 1, 1, 1 };
					static const int cc8[8] = { -1, 0, 1, -1, 1, -1, 0, 1 };
					int nr = cr + rr[k];
					int nc = cc + cc8[k];
					int nidx, nw;

					if (nr < 0 || nr >= P60_GRID_ROWS ||
					    nc < 0 || nc >= P60_GRID_W)
						continue;
					nidx = nr * P60_GRID_W + nc;
					nw = w[nr][nc];
					if (nw > cur || (nw == cur && nidx < idx))
						peak = false;
				}
				if (peak) {
					pr[np] = cr;
					pc[np] = cc;
					pw[np] = cur;
					np++;
				}
			}

			/* Choose well-separated peaks, strongest first. */
			while (nsel < nsel + 1 && nsel < P60_MAX_FINGERS) {
				int best = -1;

				for (i = 0; i < np; i++) {
					bool near = false;

					if (pw[i] < 0)
						continue;
					for (k = 0; k < nsel; k++) {
						int ddr = pr[i] - sel_r[k];
						int ddc = pc[i] - sel_c[k];

						if (abs(ddr) < 2 && abs(ddc) < 2) {
							near = true;
							break;
						}
					}
					if (near)
						continue;
					if (best < 0 || pw[i] > pw[best])
						best = i;
				}
				if (best < 0)
					break;
				sel_r[nsel] = pr[best];
				sel_c[nsel] = pc[best];
				nsel++;
				pw[best] = -1;
			}

			if (nsel == 0) {
				int sum_row = 0, sum_col = 0;

				for (i = 0; i < comp_n; i++) {
					int idx = comp[i];
					int cr = idx / P60_GRID_W;
					int cc = idx % P60_GRID_W;

					sum_row += w[cr][cc] * cr;
					sum_col += w[cr][cc] * cc;
				}
				if (nblobs < P60_MAX_FINGERS) {
					blobs[nblobs].x = p60thp_grid_to_x(sum_row, comp_sum);
					blobs[nblobs].y = p60thp_grid_to_y(sum_col, comp_sum);
					blobs[nblobs].pressure = comp_sum > 255 ? 255 : comp_sum;
					nblobs++;
				}
				continue;
			}

			/* Assign every component cell to its nearest selected peak. */
			for (i = 0; i < nsel; i++) {
				int sumw = 0, sum_row = 0, sum_col = 0;

				for (j = 0; j < comp_n; j++) {
					int idx = comp[j];
					int cr = idx / P60_GRID_W;
					int cc = idx % P60_GRID_W;
					int best = 0, best_d = 0x7fffffff;

					for (k = 0; k < nsel; k++) {
						int ddr = cr - sel_r[k];
						int ddc = cc - sel_c[k];
						int d2 = ddr * ddr + ddc * ddc;

						if (d2 < best_d) {
							best_d = d2;
							best = k;
						}
					}
					if (best != i)
						continue;
					sumw += w[cr][cc];
					sum_row += w[cr][cc] * cr;
					sum_col += w[cr][cc] * cc;
				}
				if (sumw < min_weight)
					continue;
				if (nblobs < P60_MAX_FINGERS) {
					blobs[nblobs].x = p60thp_grid_to_x(sum_row, sumw);
					blobs[nblobs].y = p60thp_grid_to_y(sum_col, sumw);
					blobs[nblobs].pressure = sumw > 255 ? 255 : sumw;
					nblobs++;
				}
			}
		}
	}

	for (i = 0; i < P60THP_SLOTS; i++) {
		old_active[i] = p->touches[i].active;
		old_used[i] = false;
		matched[i] = false;
		slot_taken[i] = false;
	}
	for (i = 0; i < P60_MAX_FINGERS; i++)
		new_used[i] = false;

	/* When nothing is down, keep the per-cell baseline fresh. */
	if (p->ntouches == 0 && nblobs == 0) {
		for (j = 0; j < P60_GRID_N; j++) {
			int raw = v[P60_GRID_OFFSET + j];

			if (raw < P60_GRID_RAW_MIN || raw > P60_GRID_RAW_MAX)
				continue;
			p->grid_base[j] += (raw - p->grid_base[j]) >> 5;
		}
	}

	/* Stable tracking IDs: greedy nearest-neighbour matching. */
	for (i = 0; i < P60THP_SLOTS; i++) {
		if (!old_active[i])
			continue;
		for (j = 0; j < nblobs; j++) {
			int dx = p->touches[i].raw_x - blobs[j].x;
			int dy = p->touches[i].raw_y - blobs[j].y;
			int d2 = dx * dx + dy * dy;

			if (d2 <= P60_MATCH_RADIUS2) {
				pairs[npairs].d2 = d2;
				pairs[npairs].oi = i;
				pairs[npairs].ni = j;
				npairs++;
			}
		}
	}
	for (i = 0; i < npairs; i++) {
		int best = i;

		for (j = i + 1; j < npairs; j++) {
			if (pairs[j].d2 < pairs[best].d2)
				best = j;
		}
		if (best != i) {
			int td2 = pairs[i].d2, toi = pairs[i].oi, tni = pairs[i].ni;

			pairs[i] = pairs[best];
			pairs[best].d2 = td2;
			pairs[best].oi = toi;
			pairs[best].ni = tni;
		}
	}
	for (i = 0; i < npairs; i++) {
		int oi = pairs[i].oi;
		int ni = pairs[i].ni;

		if (old_used[oi] || new_used[ni])
			continue;
		old_used[oi] = true;
		new_used[ni] = true;
		slot_taken[oi] = true;
		matched[oi] = true;
		{
			int rx = blobs[ni].x, ry = blobs[ni].y;
			int jx = abs(rx - p->touches[oi].x);
			int jy = abs(ry - p->touches[oi].y);

			p->touches[oi].raw_x = rx;
			p->touches[oi].raw_y = ry;
			/* Low-pass the centroid to suppress capacitive jitter;
			 * follow a jump immediately so tracking stays responsive. */
			if (jx > 400 || jy > 400) {
				p->touches[oi].x = rx;
				p->touches[oi].y = ry;
			} else {
				p->touches[oi].x += (rx - p->touches[oi].x) / P60_TOUCH_SMOOTH_DIV;
				p->touches[oi].y += (ry - p->touches[oi].y) / P60_TOUCH_SMOOTH_DIV;
			}
		}
		p->touches[oi].pressure = blobs[ni].pressure;
		p->touches[oi].active = true;
		p->touches[oi].report_release = false;
	}

	/* New blobs take an unused slot and a fresh tracking ID, but only
	 * after persisting for P60_TOUCH_START_FRAMES frames.  Peak splitting
	 * inside a merged two-finger component can briefly produce an extra
	 * (ghost) blob for one or two 6 ms frames; if reported as a slot,
	 * HarmonyOS MMI sees a third pointer down/up and cancels the pinch.
	 */
	for (i = 0; i < P60THP_SLOTS; i++)
		old_pending_used[i] = false;
	for (j = 0; j < nblobs; j++) {
		int slot = -1, best = -1, best_d2 = 0x7fffffff;
		int frames;

		if (new_used[j])
			continue;
		/* A new contact must be a deliberate touch; low-weight edge blobs
		 * while another finger is down are palm/curved-edge ghosts. */
		if (blobs[j].pressure < P60_TOUCH_START_WEIGHT)
			continue;
		for (k = 0; k < p->npending && k < P60THP_SLOTS; k++) {
			int dx, dy, d2;

			if (old_pending_used[k])
				continue;
			dx = blobs[j].x - p->pending[k].x;
			dy = blobs[j].y - p->pending[k].y;
			d2 = dx * dx + dy * dy;
			if (d2 <= P60_PENDING_RADIUS2 && d2 < best_d2) {
				best_d2 = d2;
				best = k;
			}
		}
		if (best >= 0) {
			old_pending_used[best] = true;
			frames = p->pending[best].frames + 1;
		} else {
			frames = 1;
		}
		if (frames < P60_TOUCH_START_FRAMES) {
			if (new_npending < P60THP_SLOTS) {
				new_pending[new_npending].x = blobs[j].x;
				new_pending[new_npending].y = blobs[j].y;
				new_pending[new_npending].frames = frames;
				new_npending++;
			}
			continue;
		}
		for (i = 0; i < P60THP_SLOTS; i++) {
			if (!old_active[i] && !slot_taken[i]) {
				slot = i;
				break;
			}
		}
		if (slot < 0)
			continue;
		slot_taken[slot] = true;
		new_used[j] = true;
		p->next_touch_id++;
		if (p->next_touch_id == 0)
			p->next_touch_id = 1;
		p->touches[slot].active = true;
		p->touches[slot].report_release = false;
		p->touches[slot].id = p->next_touch_id;
		p->touches[slot].x = blobs[j].x;
		p->touches[slot].y = blobs[j].y;
		p->touches[slot].raw_x = blobs[j].x;
		p->touches[slot].raw_y = blobs[j].y;
		p->touches[slot].pressure = blobs[j].pressure;
	}
	for (i = 0; i < new_npending; i++)
		p->pending[i] = new_pending[i];
	p->npending = new_npending;

	/* Old touches that did not match any blob were lifted. */
	for (i = 0; i < P60THP_SLOTS; i++) {
		if (old_active[i] && !matched[i]) {
			p->touches[i].active = false;
			p->touches[i].report_release = true;
		}
	}

	/* Report every active slot every frame; released slots once. */
	{
		int active_count = 0;

		for (i = 0; i < P60THP_SLOTS; i++) {
			if (p->touches[i].active) {
				input_mt_slot(p->input, i);
				input_mt_report_slot_state(p->input, MT_TOOL_FINGER, true);
				input_report_abs(p->input, ABS_MT_POSITION_X, p->touches[i].x);
				input_report_abs(p->input, ABS_MT_POSITION_Y, p->touches[i].y);
				input_report_abs(p->input, ABS_MT_PRESSURE, p->touches[i].pressure);
				active_count++;
			} else if (p->touches[i].report_release) {
				input_mt_slot(p->input, i);
				input_mt_report_slot_state(p->input, MT_TOOL_FINGER, false);
				p->touches[i].report_release = false;
			}
		}
		input_report_key(p->input, BTN_TOUCH, active_count > 0);
		input_sync(p->input);
		p->ntouches = active_count;
	}
}

static void p60thp_report(struct p60thp_dev *p)
{
	unsigned int plen = p->rx[2] | ((unsigned int)p->rx[3] << 8);
	unsigned int usable = plen;
	u32 h;


	if (usable > P60THP_FRAME_MAX - 4)
		usable = P60THP_FRAME_MAX - 4;
	p60thp_touch_decode(p, plen);
	p->nonempty++;
	h = p60thp_hash(p->rx + 4, usable);
	if (h != p->last_hash && p->dumps < P60THP_DUMP_MAX) {
		p->last_hash = h;
		p->dumps++;
		dev_info(&p->spi->dev, "p60thp: REPORT #%u code=0x%02x len=%u hash=%08x\n",
			 p->dumps, p->rx[1], plen, h);
		p60thp_dump(&p->spi->dev, "report", p->rx, usable + 4 > 516 ? 516 : usable + 4);
	} else if (h == p->last_hash && p->dumps < P60THP_DUMP_MAX) {
		dev_info(&p->spi->dev, "p60thp: REPORT same hash=%08x code=0x%02x len=%u\n", h, p->rx[1], plen);
		p->dumps++;
	}
}


static void p60thp_poll_once(struct p60thp_dev *p)
{
	int ret;

	mutex_lock(&p->lock);
	memset(p->tx, 0xff, P60THP_FRAME_MAX);
	memset(p->rx, 0, P60THP_FRAME_MAX);
	ret = p60thp_xfer(p->spi, p->tx, p->rx, P60THP_FRAME_MAX);
	p->polls++;
	if (ret) {
		p->bad++;
		if (p->bad <= P60THP_BAD_LOG_MAX)
			dev_err(&p->spi->dev, "p60thp: poll xfer ret=%d bad=%lu\n", ret, p->bad);
		goto out;
	}
	if (p->rx[0] != 0xa5) {
		p->bad++;
		if (p->bad <= P60THP_BAD_LOG_MAX)
			dev_info(&p->spi->dev, "p60thp: non-marker poll=%lu head=%16phN\n", p->polls, p->rx);
		goto out;
	}
	memcpy(p->dbg_buf, p->rx, P60THP_FRAME_MAX);
	if (p->rx[1] == 0x00 && p->rx[2] == 0 && p->rx[3] == 0) {
		p->idle++;
	} else {
		p60thp_report(p);
	}
out:
	if (!(p->polls % 500))
		dev_info(&p->spi->dev, "p60thp: summary polls=%lu idle=%lu nonempty=%lu bad=%lu cfg_len=%u dumps=%u\n",
			 p->polls, p->idle, p->nonempty, p->bad, p->cfg_len, p->dumps);
	mutex_unlock(&p->lock);
}

static int p60thp_thread(void *data)
{
	struct p60thp_dev *p = data;

	while (!kthread_should_stop()) {
		ktime_t start = ktime_get();
		unsigned int period_ms = poll_ms < 1 ? 1 : (poll_ms > 1000 ? 1000 : poll_ms);
		s64 period_ns = (s64)period_ms * NSEC_PER_MSEC;
		s64 elapsed, remain;

		p60thp_poll_once(p);
		elapsed = ktime_to_ns(ktime_sub(ktime_get(), start));
		remain = period_ns - elapsed;
		if (remain > 200000)
			usleep_range(remain / 1000, remain / 1000 + 400);
		else
			cond_resched();
	}
	return 0;
}

static int p60thp_probe(struct spi_device *spi)
{
	struct regulator *vcc, *iovdd;
	struct p60thp_dev *p;
	u8 *boot;
	int ret, i;

	dev_info(&spi->dev, "p60thp-input: probe entry mode=0x%x max_hz=%u bits=%u\n",
		 spi->mode, spi->max_speed_hz, spi->bits_per_word);
	p = devm_kzalloc(&spi->dev, sizeof(*p), GFP_KERNEL);
	if (!p)
		return -ENOMEM;
	p->spi = spi;
	mutex_init(&p->lock);
	spi_set_drvdata(spi, p);

	vcc = devm_regulator_get(&spi->dev, "vreg_l3c_3p0");
	if (IS_ERR(vcc)) {
		dev_err(&spi->dev, "p60thp: vreg_l3c_3p0 get failed %ld\n", PTR_ERR(vcc));
		return PTR_ERR(vcc);
	}
	dev_info(&spi->dev, "p60thp: vcc is_enabled=%d voltage_uV=%d\n",
		 regulator_is_enabled(vcc), regulator_get_voltage(vcc));
	if (regulator_is_enabled(vcc) <= 0) {
		ret = regulator_enable(vcc);
		if (ret) {
			dev_err(&spi->dev, "p60thp: vcc enable failed %d\n", ret);
			return ret;
		}
	}
	iovdd = devm_regulator_get(&spi->dev, "vreg_l2c_1p8");
	if (IS_ERR(iovdd)) {
		dev_err(&spi->dev, "p60thp: vreg_l2c_1p8 get failed %ld\n", PTR_ERR(iovdd));
		return PTR_ERR(iovdd);
	}
	dev_info(&spi->dev, "p60thp: iovdd is_enabled=%d voltage_uV=%d\n",
		 regulator_is_enabled(iovdd), regulator_get_voltage(iovdd));
	ret = regulator_set_voltage(iovdd, 1800000, 1800000);
	dev_info(&spi->dev, "p60thp: iovdd set_voltage(1800000) ret=%d\n", ret);
	if (regulator_is_enabled(iovdd) <= 0) {
		ret = regulator_enable(iovdd);
		if (ret) {
			dev_err(&spi->dev, "p60thp: iovdd enable failed %d\n", ret);
			return ret;
		}
	}
	msleep(5);
	ret = tca_set_reset(&spi->dev, false);
	if (ret)
		dev_err(&spi->dev, "p60thp: TCA reset low failed %d\n", ret);
	msleep(10);
	ret = tca_set_reset(&spi->dev, true);
	if (ret)
		dev_err(&spi->dev, "p60thp: TCA reset high failed %d\n", ret);
	msleep(reset_hi_ms < 20 ? 20 : (reset_hi_ms > 1000 ? 1000 : reset_hi_ms));

	if (speed_hz > 0)
		spi->max_speed_hz = speed_hz;
	if (spi_mode >= 0)
		spi->mode = spi_mode;
	spi->bits_per_word = 8;
	ret = spi_setup(spi);
	dev_info(&spi->dev, "p60thp: after setup ret=%d mode=0x%x max_hz=%u bits=%u\n",
		 ret, spi->mode, spi->max_speed_hz, spi->bits_per_word);
	if (ret)
		return ret;

	p->tx = devm_kmalloc(&spi->dev, P60THP_FRAME_MAX, GFP_KERNEL);
	p->rx = devm_kmalloc(&spi->dev, P60THP_FRAME_MAX, GFP_KERNEL);
	boot = devm_kmalloc(&spi->dev, 32, GFP_KERNEL);
	if (!p->tx || !p->rx || !boot)
		return -ENOMEM;

	for (i = 0; i < 4; i++) {
		memset(p->tx, 0xff, 32);
		memset(boot, 0, 32);
		ret = p60thp_xfer(spi, p->tx, boot, 32);
		dev_info(&spi->dev, "p60thp: id try=%d ret=%d RX32=%*phN\n", i, ret, 32, boot);
		if (!ret && boot[0] == 0xa5)
			break;
		msleep(20);
	}
	if (ret || boot[0] != 0xa5) {
		dev_err(&spi->dev, "p60thp: no 0xa5 identification response (ret=%d first=0x%02x)\n",
			ret, boot[0]);
		return -EIO;
	}
	dev_info(&spi->dev, "p60thp: id code=0x%02x len=%u version=0x%02x mode=0x%02x part=%.16s\n",
		 boot[1], boot[2] | ((unsigned int)boot[3] << 8), boot[4], boot[5], &boot[6]);

	if (get_config)
		p60thp_get_cfg(p);
	p60thp_enable_path(p);

	p->input = input_allocate_device();
	if (!p->input)
		return -ENOMEM;
	p->input->name = "p60thp";
	p->input->phys = "spi0.0/input0";
	p->input->id.bustype = BUS_SPI;
	p->input->dev.parent = &spi->dev;
	input_set_capability(p->input, EV_KEY, BTN_TOUCH);
	input_set_abs_params(p->input, ABS_MT_SLOT, 0, P60THP_SLOTS - 1, 0, 0);
	input_set_abs_params(p->input, ABS_MT_TRACKING_ID, 0, 0xffff, 0, 0);
	input_set_abs_params(p->input, ABS_MT_POSITION_X, 0, 1220, 0, 0);
	input_set_abs_params(p->input, ABS_MT_POSITION_Y, 0, 2700, 0, 0);
	input_set_abs_params(p->input, ABS_MT_PRESSURE, 0, 255, 0, 0);
	ret = input_mt_init_slots(p->input, P60THP_SLOTS, INPUT_MT_DIRECT);
	if (ret) {
		dev_err(&spi->dev, "p60thp: input_mt_init_slots ret=%d\n", ret);
		input_free_device(p->input);
		return ret;
	}
	ret = input_register_device(p->input);
	if (ret) {
		dev_err(&spi->dev, "p60thp: input_register_device ret=%d\n", ret);
		input_free_device(p->input);
		return ret;
	}
	p->thread = kthread_run(p60thp_thread, p, "p60thp");
	if (IS_ERR(p->thread)) {
		ret = PTR_ERR(p->thread);
		p->thread = NULL;
		dev_err(&p->spi->dev, "p60thp: kthread_run failed %d\n", ret);
		input_unregister_device(p->input);
		p->input = NULL;
		return ret;
	}
	dev_info(&spi->dev, "p60thp: bound input name=%s cfg_len=%u poll_ms=%d\n",
		 p->input->name, p->cfg_len, poll_ms);
	p->dbg_blob.data = p->dbg_buf;
	p->dbg_blob.size = P60THP_FRAME_MAX;
	p->dbg_file = debugfs_create_blob("p60thp_frame", 0444, NULL, &p->dbg_blob);
	if (IS_ERR(p->dbg_file)) { dev_info(&spi->dev, "p60thp: debugfs blob err %ld\n", PTR_ERR(p->dbg_file)); p->dbg_file = NULL; }
	return 0;
}

static void p60thp_remove(struct spi_device *spi)
{
	struct p60thp_dev *p = spi_get_drvdata(spi);

	if (p->thread)
		kthread_stop(p->thread);
	debugfs_remove(p->dbg_file);
	if (p->input) {
		input_unregister_device(p->input);
		p->input = NULL;
	}
	dev_info(&spi->dev, "p60thp: removed after polls=%lu idle=%lu nonempty=%lu bad=%lu cfg_len=%u\n",
		 p->polls, p->idle, p->nonempty, p->bad, p->cfg_len);
}

static const struct of_device_id p60thp_of_match[] = {
	{ .compatible = "p60,thp-probe" },
	{ }
};
MODULE_DEVICE_TABLE(of, p60thp_of_match);

static struct spi_driver p60thp_driver = {
	.driver = { .name = "p60-thp-input", .of_match_table = p60thp_of_match },
	.probe = p60thp_probe,
	.remove = p60thp_remove,
};
module_spi_driver(p60thp_driver);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("P60 SM8450 Synaptics S3911 input driver (v50 40x18 multi-touch, new-touch debounce)");