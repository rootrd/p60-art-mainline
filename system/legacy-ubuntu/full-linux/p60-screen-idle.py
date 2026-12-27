#!/usr/bin/python3
"""P60 screen idle daemon: darken backlight after N seconds idle, wake on touch.

Phosh/phoc 0.38's output-power-manager DPMS-off path intermittently fails on
this MSM/DSI stack ("Failed to commit power mode change to 0"), leaving the
compositor stuck. Use the panel backlight sysfs instead (root:video 0664, p60
in video group): brightness 0 turns the OLED near-black (stack floor ~1% = 40)
without touching DRM state. Save the GSD Power brightness property and restore
both it and sysfs on touch; restore before shutdown so systemd-backlight saves
a usable level across reboots.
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
STATE_FILE = os.path.expanduser("~/.local/state/p60-screen-idle.brightness")
DEFAULT_PROP = 80
_wake_requested = False
_stop_requested = False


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


def prop_to_sysfs(prop):
    return max(0, min(4095, (int(prop) + 1) * 4095 // 101))


def get_dbus_brightness():
    try:
        out = subprocess.check_output(
            [
                "busctl", "--user", "get-property",
                "org.gnome.SettingsDaemon.Power",
                "/org/gnome/SettingsDaemon/Power",
                "org.gnome.SettingsDaemon.Power.Screen", "Brightness",
            ],
            env=ENV, stderr=subprocess.DEVNULL, timeout=2, text=True,
        ).strip()
        return int(out.split()[-1])
    except Exception:
        return None


def set_dbus_brightness(value):
    try:
        subprocess.run(
            [
                "busctl", "--user", "set-property",
                "org.gnome.SettingsDaemon.Power",
                "/org/gnome/SettingsDaemon/Power",
                "org.gnome.SettingsDaemon.Power.Screen", "Brightness",
                "i", str(int(value)),
            ],
            env=ENV, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            timeout=2, check=False,
        )
    except Exception:
        pass


def load_last_good():
    try:
        with open(STATE_FILE) as f:
            v = int(f.read().strip())
            if 1 <= v <= 100:
                return v
    except (OSError, ValueError):
        pass
    return DEFAULT_PROP


def save_last_good(value):
    if not value or value <= 0:
        return
    try:
        os.makedirs(os.path.dirname(STATE_FILE), exist_ok=True)
        with open(STATE_FILE, "w") as f:
            f.write(str(int(value)))
    except OSError:
        pass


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


def wake(saved_sysfs, saved_prop, reason):
    target_prop = saved_prop if saved_prop and saved_prop > 0 else load_last_good()
    target_sysfs = saved_sysfs if saved_sysfs and saved_sysfs > 200 else prop_to_sysfs(target_prop)
    # Update GSD property first (keeps the Phosh slider in sync), then enforce
    # sysfs target because setting the same property value may be a no-op.
    set_dbus_brightness(target_prop)
    write_brightness(prop_to_sysfs(target_prop))
    gdbus_set_active(False)
    print(f"p60-screen-idle: wake by {reason}, brightness restored prop={target_prop} sysfs={read_brightness()}", flush=True)


def on_usr1(_signum, _frame):
    global _wake_requested
    _wake_requested = True


def on_term(_signum, _frame):
    global _stop_requested
    _stop_requested = True


def main():
    global _wake_requested, _stop_requested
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
    signal.signal(signal.SIGTERM, on_term)
    signal.signal(signal.SIGINT, on_term)

    # If the previous boot saved the darkened ~1% level, recover the last
    # user-selected brightness so Phosh starts usable after a reboot.
    prop = get_dbus_brightness()
    if prop is not None and prop > 0:
        save_last_good(prop)
    else:
        good = load_last_good()
        set_dbus_brightness(good)
        print(f"p60-screen-idle: restored brightness prop={good} after boot", flush=True)

    off = False
    saved = 0
    saved_prop = None
    last = time.monotonic()
    print(f"p60-screen-idle: dev={dev} idle={IDLE}s mode=backlight", flush=True)

    while True:
        r, _, _ = select.select([fd], [], [], 1.0)
        now = time.monotonic()
        if _stop_requested:
            if off:
                wake(saved, saved_prop, "shutdown")
            print("p60-screen-idle: stopping", flush=True)
            return
        if _wake_requested:
            _wake_requested = False
            if off:
                wake(saved, saved_prop, "SIGUSR1(test)")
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
                    wake(saved, saved_prop, "touch")
                    off = False
        elif not off and (now - last) >= IDLE:
            saved = read_brightness()
            p = get_dbus_brightness()
            saved_prop = p if p and p > 0 else load_last_good()
            save_last_good(saved_prop)
            if saved <= 0:
                saved = prop_to_sysfs(saved_prop)
            off = True
            write_brightness(0)
            print(f"p60-screen-idle: screen off after idle (saved_sysfs={saved} prop={saved_prop})", flush=True)


if __name__ == "__main__":
    main()
