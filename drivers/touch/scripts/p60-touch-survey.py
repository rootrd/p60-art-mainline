#!/usr/bin/env python3
"""P60 touch raw-grid survey: compact 9-target overlay + race-safe raw 40x18 capture."""
import os, struct, time, tkinter as tk

W, H = 1220, 2700
GRID_W = 40
GRID_ROWS = 18
GRID_N = GRID_W * GRID_ROWS
OFFSET = 4  # grid starts at payload int16 index 4
FRAME = "/sys/kernel/debug/p60thp_frame"
LOG = "/root/p60_touch_survey.log"

TARGETS = [
    (80, 80, "TL"),
    (610, 80, "TC"),
    (1140, 80, "TR"),
    (80, 1350, "ML"),
    (610, 1350, "C"),
    (1140, 1350, "MR"),
    (80, 2620, "BL"),
    (610, 2620, "BC"),
    (1140, 2620, "BR"),
]


def log(msg):
    line = "%.3f %s" % (time.time(), msg)
    print(line, flush=True)
    with open(LOG, "a") as f:
        f.write(line + "\n")


def read_vals():
    try:
        d = open(FRAME, "rb").read()
    except Exception:
        return None
    if len(d) < 1594 or d[0] != 0xa5 or d[1] != 0xc0:
        return None
    v = struct.unpack_from("<795h", d, 4)
    g = v[OFFSET:OFFSET + GRID_N]
    # Reject snapshots that raced the driver's rx memset/SPI fill: valid
    # baseline cells are all ~18.6k-19.5k; partial fills contain zeros.
    ok = 0
    for x in g:
        if 12000 <= x <= 25000:
            ok += 1
    if ok < GRID_N:
        return None
    return v


root = tk.Tk()
root.overrideredirect(True)
root.geometry("1220x2700+0+0")
root.attributes("-topmost", True)
c = tk.Canvas(root, width=W, height=H, bg="#0b1520", highlightthickness=0)
c.pack()

for x in range(0, W + 1, 200):
    c.create_line(x, 0, x, H, fill="#1d3446")
for y in range(0, H + 1, 200):
    c.create_line(0, y, W, y, fill="#1d3446")

objs = []
for i, (x, y, name) in enumerate(TARGETS, 1):
    r = 20
    oval = c.create_oval(x - r, y - r, x + r, y + r, outline="#444", width=3)
    num = c.create_text(x, y, text=str(i), fill="#aaa", font=("DejaVu Sans", 12, "bold"))
    objs.append((oval, num))

topmsg = c.create_text(610, 20, anchor="center", text="请按 1→9 点击黄色圈中心",
                       fill="#ffd24a", font=("DejaVu Sans", 12))

baseline = [0.0] * GRID_N
base_count = 0
base_samples = 30
base_done = False
touching = False
target_idx = 0
done = False


def highlight():
    for i, (oval, num) in enumerate(objs):
        if done or i < target_idx:
            col = "#26343e"; ncol = "#3c4a54"
        elif i == target_idx:
            col = "#ffd24a"; ncol = "#ffd24a"
        else:
            col = "#648296"; ncol = "#93b2c6"
        c.itemconfigure(oval, outline=col)
        c.itemconfigure(num, fill=ncol)


def log_touch(vals, sumw, sxs, sys_, cells):
    cx = sxs / sumw if sumw else -1
    cy = sys_ / sumw if sumw else -1
    x, y, name = TARGETS[target_idx]
    top = sorted(cells, key=lambda z: -z[3])[:40]
    desc = ",".join("%d:%d,%d:%d" % (j, col, row, w) for j, col, row, w in top)
    log("TOUCH %d %s screen=(%d,%d) sumw=%d cx=%.3f cy=%.3f cells=%d mincol=%d maxcol=%d minrow=%d maxrow=%d top=%s" % (
        target_idx + 1, name, x, y, sumw, cx, cy, len(cells),
        min(z[1] for z in cells), max(z[1] for z in cells),
        min(z[2] for z in cells), max(z[2] for z in cells), desc))


bad_reads = 0
def poll():
    global base_count, base_done, touching, target_idx, done, bad_reads
    vals = read_vals()
    if vals is None:
        bad_reads += 1
        root.after(10, poll)
        return
    if not base_done:
        for j in range(GRID_N):
            baseline[j] += vals[OFFSET + j]
        base_count += 1
        if base_count >= base_samples:
            for j in range(GRID_N):
                baseline[j] /= base_count
            base_done = True
            c.itemconfigure(topmsg, text="基线就绪：请按 1→9 点击黄色圈中心")
            highlight()
            log("BASELINE_DONE n=%d" % base_count)
        root.after(25, poll)
        return

    sumw = 0; sxs = 0; sys_ = 0; cells = []
    for j in range(GRID_N):
        w = baseline[j] - vals[OFFSET + j]
        if w > 60 and w < 4000:
            col = j % GRID_W
            row = j // GRID_W
            sumw += w; sxs += w * col; sys_ += w * row
            if w > 80:
                cells.append((j, col, row, w))
    threshold = 120 if touching else 260
    if sumw > threshold and cells:
        if not touching and target_idx < len(TARGETS):
            log_touch(vals, sumw, sxs, sys_, cells)
        touching = True
    elif touching and sumw < 90:
        touching = False
        if target_idx < len(TARGETS):
            log("RELEASE %d %s" % (target_idx + 1, TARGETS[target_idx][2]))
            target_idx += 1
            if target_idx >= len(TARGETS):
                done = True
                c.itemconfigure(topmsg, text="9 个点记录完成，请回复主机")
                log("SURVEY_DONE")
            else:
                c.itemconfigure(topmsg, text="请点击 %d 号（%s）" % (target_idx + 1, TARGETS[target_idx][2]))
                highlight()
    root.after(15, poll)


highlight()
root.after(20, poll)
root.mainloop()
