#!/usr/bin/env python3
"""P60 Art hapticd-compatible D-Bus service for Denial Mobile.

Implements org.hapticd / /org/hapticd/Haptics / org.hapticd.Haptics1 and
drives the P60 AW86907 /dev/haptics vendor character device.
"""
import logging
import os
import queue
import sys
import threading
import time

from gi.repository import Gio, GLib

SERVICE = "org.hapticd"
OBJECT = "/org/hapticd/Haptics"
IFACE = "org.hapticd.Haptics1"
HAPTIC_DEV = "/dev/haptics"

XML = """<node>
  <interface name="org.hapticd.Haptics1">
    <property name="MaxDurationMs" type="u" access="read"/>
    <method name="ListEffects">
      <arg type="s" name="actuator" direction="in"/>
      <arg type="as" name="effects" direction="out"/>
    </method>
    <method name="PlayEffect">
      <arg type="s" name="actuator" direction="in"/>
      <arg type="s" name="effect" direction="in"/>
      <arg type="d" name="intensity" direction="in"/>
      <arg type="t" name="id" direction="out"/>
    </method>
    <method name="PlayPattern">
      <arg type="s" name="actuator" direction="in"/>
      <arg type="a(ud)" name="pattern" direction="in"/>
      <arg type="t" name="id" direction="out"/>
    </method>
  </interface>
</node>"""

logging.basicConfig(
    stream=sys.stderr,
    level=logging.INFO,
    format="p60-hapticd: %(asctime)s %(levelname)s %(message)s",
)
log = logging.getLogger("p60-hapticd")

_jobs = queue.Queue(maxsize=8)
_id_lock = threading.Lock()
_next_id = [0]


def intensity_to_amp(intensity):
    """P60 aw869xx vendor encoding: amp 1 is maximum (gain 0x80).

    Denial's touch templates are short and low-intensity; the AW86907 speaker
    feels weak at lower amps, so always use the maximum gain for nonzero
    haptic requests.
    """
    try:
        v = float(intensity)
    except Exception:
        v = 0.3
    return 1 if v > 0.01 else 0


def write_one(ms, intensity):
    ms = int(round(float(ms)))
    try:
        inten = float(intensity)
    except Exception:
        inten = 0.0
    if ms <= 0 or inten <= 0.01:
        return
    amp = intensity_to_amp(inten)
    # The AW86907 long-vibrate encoding requires type > 2999, i.e. at least
    # 30 ms; shorter Denial tap patterns fall into the missing RTP branch.
    # Stretch short taps to 45 ms for a more noticeable feel.
    ms = max(45, min(120, ms * 2))
    code = str(ms * 100 + amp)
    try:
        fd = os.open(HAPTIC_DEV, os.O_WRONLY)
        try:
            os.write(fd, code.encode("ascii"))
        finally:
            os.close(fd)
    except Exception as exc:
        log.warning("write %s to %s failed: %s", code, HAPTIC_DEV, exc)


def worker():
    while True:
        pattern = _jobs.get()
        try:
            for dur, inten in pattern:
                ms = int(dur)
                if ms <= 0:
                    continue
                if inten > 0.01:
                    write_one(ms, inten)
                time.sleep(max(0, ms) / 1000.0)
        except Exception:
            log.exception("haptic pattern failed")
        finally:
            _jobs.task_done()


def enqueue(pattern):
    clean = []
    for item in pattern:
        try:
            dur = int(item[0])
            inten = float(item[1])
        except Exception:
            continue
        if dur > 0:
            clean.append((dur, inten))
    if not clean:
        return 0
    with _id_lock:
        _next_id[0] += 1
        job_id = _next_id[0]
    try:
        _jobs.put_nowait(clean)
    except queue.Full:
        try:
            _jobs.get_nowait()
            _jobs.task_done()
        except Exception:
            pass
        try:
            _jobs.put_nowait(clean)
        except Exception:
            pass
    return job_id


def on_method(conn, sender, path, iface_name, method_name, params, invocation):
    try:
        args = params.unpack()
        if method_name == "ListEffects":
            # Returning no stored effects makes Denial use PlayPattern() with
            # its own calibrated short touch patterns.
            log.info("ListEffects(%r) -> []", args[0] if args else "")
            invocation.return_value(GLib.Variant("(as)", ([],)))
        elif method_name == "PlayPattern":
            actor = args[0] if args else ""
            raw_pattern = args[1] if len(args) > 1 else []
            pattern = []
            for item in raw_pattern:
                if isinstance(item, (tuple, list)) and len(item) >= 2:
                    pattern.append((item[0], item[1]))
            job_id = enqueue(pattern)
            log.info("PlayPattern(%r, %r) -> %d", actor, pattern, job_id)
            invocation.return_value(GLib.Variant("(t)", (job_id,)))
        elif method_name == "PlayEffect":
            actor = args[0] if args else ""
            name = str(args[1]) if len(args) > 1 else ""
            try:
                inten = float(args[2]) if len(args) > 2 else 1.0
            except Exception:
                inten = 1.0
            table = {
                "tick": (12, 0.35),
                "click": (15, 0.55),
                "heavy-click": (25, 0.9),
                "texture-tick": (8, 0.2),
            }
            ms, level = table.get(name, (15, 0.4))
            job_id = enqueue([(ms, max(0.05, min(1.0, level * inten)))])
            log.info("PlayEffect(%r, %r, %.2f) -> %d", actor, name, inten, job_id)
            invocation.return_value(GLib.Variant("(t)", (job_id,)))
        else:
            invocation.return_dbus_error(
                "org.freedesktop.DBus.Error.UnknownMethod",
                "unknown method %s" % method_name,
            )
    except Exception as exc:
        log.exception("method %s failed", method_name)
        try:
            invocation.return_dbus_error("org.freedesktop.DBus.Error.Failed", str(exc))
        except Exception:
            pass


def on_get_prop(conn, sender, path, iface_name, prop_name):
    if prop_name == "MaxDurationMs":
        return GLib.Variant("u", 200)
    return None


def main():
    threading.Thread(target=worker, daemon=True, name="p60-haptic-worker").start()
    conn = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
    node = Gio.DBusNodeInfo.new_for_xml(XML)
    iface = node.lookup_interface(IFACE)
    conn.register_object(OBJECT, iface, on_method, on_get_prop, None)
    r = conn.call_sync(
        "org.freedesktop.DBus",
        "/org/freedesktop/DBus",
        "org.freedesktop.DBus",
        "RequestName",
        GLib.Variant("(su)", (SERVICE, 0)),
        GLib.VariantType("(u)"),
        Gio.DBusCallFlags.NONE,
        5000,
        None,
    )
    log.info("RequestName %s -> %s", SERVICE, r.unpack())
    log.info("ready: %s %s %s", SERVICE, OBJECT, IFACE)
    GLib.MainLoop().run()


if __name__ == "__main__":
    main()
