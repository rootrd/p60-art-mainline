#!/usr/bin/python3
"""P60 Phosh screen idle daemon: blank after N seconds idle, wake on touch.

Phosh 0.38 with this mainline MSM/DSI stack does not wake from its own DPMS
off state on touchscreen events (kernel evdev still receives them).  This
small daemon owns the 60 s timeout via org.gnome.ScreenSaver and listens on
the p60thp touchscreen event node so any touch immediately wakes the screen.
"""
import os
import select
import subprocess
import time

IDLE = int(os.environ.get("P60_IDLE_SECONDS", "60"))
RUNTIME_DIR = f"/run/user/{os.getuid()}"
ENV = dict(
    os.environ,
    XDG_RUNTIME_DIR=RUNTIME_DIR,
    DBUS_SESSION_BUS_ADDRESS=os.environ.get(
        "DBUS_SESSION_BUS_ADDRESS", f"unix:path={RUNTIME_DIR}/bus"
    ),
)


def find_touch_dev():
    for ev in sorted(os.listdir("/sys/class/input")):
        if not ev.startswith("event"):
            continue
        try:
            name = open(f"/sys/class/input/{ev}/device/name").read().strip()
        except OSError:
            continue
        if "p60thp" in name:
            return f"/dev/input/{ev}"
    return "/dev/input/event0"


def gdbus(method, arg=None):
    for _ in range(3):
        try:
            cmd = [
                "gdbus", "call", "--session",
                "--dest", "org.gnome.ScreenSaver",
                "--object-path", "/org/gnome/ScreenSaver",
                "--method", f"org.gnome.ScreenSaver.{method}",
            ]
            if arg is not None:
                cmd.append(arg)
            r = subprocess.run(
                cmd, env=ENV, stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL, timeout=2,
            )
            if r.returncode == 0:
                return r.stdout.decode(errors="replace")
        except Exception:
            pass
        time.sleep(0.2)
    return ""


def is_active():
    out = gdbus("GetActive")
    return "true" in out.lower()


def main():
    dev = find_touch_dev()
    while not os.path.exists(dev):
        time.sleep(1)
    fd = None
    while fd is None:
        try:
            fd = os.open(dev, os.O_RDONLY | os.O_NONBLOCK)
        except OSError:
            time.sleep(1)

    off = is_active()
    last = time.monotonic()
    last_check = 0.0
    print(f"p60-screen-idle: dev={dev} idle={IDLE}s initial_off={off}", flush=True)

    while True:
        r, _, _ = select.select([fd], [], [], 1.0)
        now = time.monotonic()
        if r:
            try:
                data = os.read(fd, 24 * 64)
            except OSError:
                data = b""
            if data:
                last = now
                # Throttle D-Bus checks to at most once per second during a
                # touch stream, but always re-read the real screen state so a
                # blank triggered by someone else is still woken by touch.
                if now - last_check >= 1.0:
                    last_check = now
                    if is_active():
                        gdbus("SetActive", "false")
                        print("p60-screen-idle: wake by touch", flush=True)
                    off = False
        elif not off and (now - last) >= IDLE:
            off = True
            gdbus("SetActive", "true")
            print("p60-screen-idle: screen off after idle", flush=True)


if __name__ == "__main__":
    main()
