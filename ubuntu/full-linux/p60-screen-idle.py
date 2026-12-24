#!/usr/bin/python3
"""P60 screen idle daemon: blank backlight after N seconds idle, wake on touch.

Phosh/phoc 0.38's output-power-manager DPMS-off path intermittently fails on
this MSM/DSI stack ("Failed to commit power mode change to 0"), leaving the
compositor stuck; it also races with gsd-power dimming. Use the panel
backlight sysfs (root:video 0664, p60 in video group) instead: brightness 0
turns the OLED black without touching DRM state, and touch immediately
restores the saved brightness.
"""
import os
import select
import signal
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
BACKLIGHT = "/sys/class/backlight/p60-backlight/brightness"
_wake_requested = False


def read_brightness():
    try:
        with open(BACKLIGHT) as f:
            return int(f.read().strip())
    except (OSError, ValueError):
        return 0


def write_brightness(value):
    try:
        with open(BACKLIGHT, "w") as f:
            f.write(str(int(value)))
        return True
    except OSError as exc:
        print(f"p60-screen-idle: write brightness {value} failed: {exc}", flush=True)
        return False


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


def gdbus_set_active(active):
    """Best-effort screensaver state cleanup; never used to blank."""
    for _ in range(2):
        try:
            cmd = [
                "gdbus", "call", "--session",
                "--dest", "org.gnome.ScreenSaver",
                "--object-path", "/org/gnome/ScreenSaver",
                "--method", "org.gnome.ScreenSaver.SetActive",
                "true" if active else "false",
            ]
            if subprocess.run(cmd, env=ENV, stdout=subprocess.DEVNULL,
                              stderr=subprocess.DEVNULL, timeout=2).returncode == 0:
                return
        except Exception:
            pass
        time.sleep(0.2)


def wake(saved, reason):
    restored = saved if saved and saved > 0 else 3284
    write_brightness(restored)
    gdbus_set_active(False)
    print(f"p60-screen-idle: wake by {reason}, brightness restored to {restored}", flush=True)


def on_usr1(_signum, _frame):
    global _wake_requested
    _wake_requested = True


def main():
    global _wake_requested
    dev = find_touch_dev()
    while not os.path.exists(dev):
        time.sleep(1)
    fd = None
    while fd is None:
        try:
            fd = os.open(dev, os.O_RDONLY | os.O_NONBLOCK)
        except OSError:
            time.sleep(1)

    signal.signal(signal.SIGUSR1, on_usr1)
    off = False
    saved = 0
    last = time.monotonic()
    print(f"p60-screen-idle: dev={dev} idle={IDLE}s mode=backlight", flush=True)

    while True:
        r, _, _ = select.select([fd], [], [], 1.0)
        now = time.monotonic()
        if _wake_requested:
            _wake_requested = False
            if off:
                wake(saved, "SIGUSR1(test)")
            off = False
            last = now
            continue
        if r:
            try:
                data = os.read(fd, 24 * 64)
            except OSError:
                data = b""
            if data:
                last = now
                if off:
                    wake(saved, "touch")
                    off = False
        elif not off and (now - last) >= IDLE:
            saved = read_brightness()
            if saved <= 0:
                # Already blanked externally; remember a sane restore level.
                saved = 3284
            off = True
            write_brightness(0)
            print(f"p60-screen-idle: screen off after idle (saved={saved})", flush=True)


if __name__ == "__main__":
    main()
