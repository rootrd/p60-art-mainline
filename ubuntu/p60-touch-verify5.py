#!/usr/bin/env python3
"""P60 cold-boot touch verify: 4 corners + center."""
import time, subprocess, tkinter as tk

W, H = 1220, 2700
LOG = "/root/p60_touch_verify5.log"
TARGETS = [(80, 80, "TL"), (1140, 80, "TR"), (610, 1350, "C"), (80, 2620, "BL"), (1140, 2620, "BR")]

root = tk.Tk()
root.overrideredirect(True)
root.geometry("1220x2700+0+0")
root.attributes("-topmost", True)
c = tk.Canvas(root, width=W, height=H, bg="#0b1520", highlightthickness=0)
c.pack()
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
msg = c.create_text(610, 20, anchor="center", text="冷启动确认：按 1→5 点击黄色圈中心",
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


def click(e):
    if state["done"]:
        return
    idx = state["idx"] + 1
    tx, ty, name = TARGETS[state["idx"]]
    with open(LOG, "a") as f:
        f.write("%.3f CLICK %d %s target=(%d,%d) click=(%d,%d) dxy=(%+d,%+d)\n" % (
            time.time(), idx, name, tx, ty, e.x, e.y, e.x - tx, e.y - ty))
    c.create_oval(e.x - 6, e.y - 6, e.x + 6, e.y + 6, outline="#39ff88", width=2)
    state["idx"] += 1
    if state["idx"] >= len(TARGETS):
        state["done"] = True
        c.itemconfigure(msg, text="冷启动确认完成，请回复主机")
    else:
        highlight()


c.bind("<ButtonPress-1>", click)
highlight()
root.mainloop()
