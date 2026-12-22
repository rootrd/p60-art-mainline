#!/usr/bin/env python3
"""P60 touch verify: compact 9-target screen test logging X click coords vs targets."""
import time, subprocess, tkinter as tk

W, H = 1220, 2700
LOG = "/root/p60_touch_verify.log"
TARGETS = [
    (80, 80, "TL"), (610, 80, "TC"), (1140, 80, "TR"),
    (80, 1350, "ML"), (610, 1350, "C"), (1140, 1350, "MR"),
    (80, 2620, "BL"), (610, 2620, "BC"), (1140, 2620, "BR"),
]

root = tk.Tk()
root.overrideredirect(True)
root.geometry("1220x2700+0+0")
root.attributes("-topmost", True)
c = tk.Canvas(root, width=W, height=H, bg="#0b1520", highlightthickness=0)
c.pack()

for x in range(0, W + 1, 100):
    c.create_line(x, 0, x, H, fill="#152b3b")
for y in range(0, H + 1, 100):
    c.create_line(0, y, W, y, fill="#152b3b")
for x in range(0, W + 1, 200):
    c.create_line(x, 0, x, H, fill="#294b64")
for y in range(0, H + 1, 200):
    c.create_line(0, y, W, y, fill="#294b64")

objs = []
for i, (x, y, name) in enumerate(TARGETS, 1):
    r = 20
    oval = c.create_oval(x - r, y - r, x + r, y + r, outline="#444", width=3)
    num = c.create_text(x, y, text=str(i), fill="#aaa", font=("DejaVu Sans", 12, "bold"))
    objs.append((oval, num))
c.create_text(610, 20, anchor="center", text="测试：按 1→9 点击黄色圈中心",
              fill="#ffd24a", font=("DejaVu Sans", 12))

state = {"idx": 0, "done": False}


def highlight():
    for i, (oval, num) in enumerate(objs):
        if state["done"] or i < state["idx"]:
            col = "#26343e"; ncol = "#3c4a54"
        elif i == state["idx"]:
            col = "#ffd24a"; ncol = "#ffd24a"
        else:
            col = "#648296"; ncol = "#93b2c6"
        c.itemconfigure(oval, outline=col)
        c.itemconfigure(num, fill=ncol)


def last_touch_line():
    try:
        out = subprocess.run(["dmesg"], capture_output=True, text=True, timeout=3).stdout
        ls = [l for l in out.splitlines() if "p60thp: TOUCH" in l]
        return ls[-1] if ls else ""
    except Exception as ex:
        return str(ex)


def finish_log(idx, tx, ty, name, ex, ey):
    line = "%.3f CLICK %d %s target=(%d,%d) click=(%d,%d) dxy=(%+d,%+d) %s" % (
        time.time(), idx, name, tx, ty, ex, ey, ex - tx, ey - ty, last_touch_line())
    with open(LOG, "a") as f:
        f.write(line + "\n")


def click(e):
    if state["done"]:
        return
    idx = state["idx"] + 1
    tx, ty, name = TARGETS[state["idx"]]
    ex, ey = e.x, e.y
    c.create_oval(ex - 6, ey - 6, ex + 6, ey + 6, outline="#39ff88", width=2)
    root.update_idletasks()
    # Allow input/dmesg to settle, then log actual X click and driver line.
    root.after(120, lambda: finish_log(idx, tx, ty, name, ex, ey))
    state["idx"] += 1
    if state["idx"] >= len(TARGETS):
        state["done"] = True
        c.itemconfigure(c.find_all()[-1], text="9 个点完成，请回复主机")
    else:
        highlight()
    with open(LOG, "a") as f:
        f.write("%.3f ACCEPT %d %s target=(%d,%d) click=(%d,%d)\n" % (
            time.time(), idx, name, tx, ty, ex, ey))


c.bind("<ButtonPress-1>", click)
highlight()
root.mainloop()
