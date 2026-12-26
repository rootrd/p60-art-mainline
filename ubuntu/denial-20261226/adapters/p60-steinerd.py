#!/usr/bin/env python3
"""P60 Art steinerd-compatible D-Bus sensor service for Denial Mobile.

Exposes org.steinerd.Sensors1 on the system bus with:
  HasOrientation/Orientation (from SLPI accelerometer)
  HasLight/Light             (from SLPI 7-channel ALS; channel 0 approximation)
  HasProximity/Near          (from SLPI proximity msg 769 raw ADC threshold)
Denial prefers steinerd over iio-sensor-proxy and uses these for auto-rotation,
automatic brightness and call screen-off.
"""
import importlib.util
import logging
import math
import struct
import sys
import threading
import time

from gi.repository import Gio, GLib

SSC_PROBE = "/usr/local/lib/p60-ssc-probe.py"
SERVICE = "org.steinerd"
OBJECT = "/org/steinerd"
IFACE = "org.steinerd.Sensors1"

ACCEL_UID = (0x9b418d19f8d7ba44, 0x2fbb6afc01727ea6)  # acc_s001_004
ALS_UID = (0xef49dfb91c177728, 0x57069a9c48dd76bd)    # als_s001_003
PROX_UID = (0x1c451146e9d70645, 0x340e699861080aa2)   # ps_s001_003

XML = """<node>
  <interface name="org.steinerd.Sensors1">
    <method name="Claim">
      <arg type="s" name="sensor" direction="in"/>
    </method>
    <method name="Release">
      <arg type="s" name="sensor" direction="in"/>
    </method>
    <property name="HasOrientation" type="b" access="read"/>
    <property name="Orientation" type="s" access="read"/>
    <property name="HasLight" type="b" access="read"/>
    <property name="Light" type="d" access="read"/>
    <property name="HasProximity" type="b" access="read"/>
    <property name="Near" type="b" access="read"/>
  </interface>
</node>"""

logging.basicConfig(
    stream=sys.stderr,
    level=logging.INFO,
    format="p60-steinerd: %(asctime)s %(levelname)s %(message)s",
)
log = logging.getLogger("p60-steinerd")

spec = importlib.util.spec_from_file_location("p60ssc", SSC_PROBE)
ssc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ssc)


def parse_sample_any(data, ts, state):
    vals = []
    status = None
    for fid, wire, val, raw, _ in ssc.fields(data):
        if fid == 1 and wire in (2, 5):
            if wire == 5:
                raw = struct.pack("<I", val)
            if len(raw) % 4:
                raise ValueError("bad float array")
            for i in range(0, len(raw), 4):
                vals.append(struct.unpack_from("<f", raw, i)[0])
        elif fid == 2 and wire == 0:
            status = val
    if not vals:
        raise ValueError("sample without values")
    state["samples"].append((vals, status, ts))


ssc.parse_sample = parse_sample_any

_state_lock = threading.Lock()
_state = {
    "orientation": "normal",
    "light": 100.0,
    "near": False,
}
_last_accel = [None]
_conn = None
_workers = {}
_claimed = set()
_claimed_lock = threading.Lock()
_props = {
    "orientation": ("Orientation", "s"),
    "light": ("Light", "d"),
    "near": ("Near", "b"),
}
_sensor_key = {
    "orientation": "orientation",
    "light": "light",
    "proximity": "near",
}


def emit_changes(changes):
    try:
        if _conn is None:
            return False
        variants = {}
        for prop, sig, val in changes:
            variants[prop] = GLib.Variant(sig, val)
        if variants:
            _conn.emit_signal(
                None,
                OBJECT,
                "org.freedesktop.DBus.Properties",
                "PropertiesChanged",
                GLib.Variant("(sa{sv}as)", (IFACE, variants, [])),
            )
    except Exception:
        log.exception("emit PropertiesChanged failed")
    return False


def update_value(key, value, log_values=False):
    changed = False
    with _state_lock:
        old = _state.get(key)
        if old != value:
            _state[key] = value
            changed = True
    if changed:
        prop, sig = _props[key]
        GLib.idle_add(emit_changes, [(prop, sig, value)])
        if log_values:
            log.info("%s -> %r", key, value)


def handle_accel(vals):
    if len(vals) < 3:
        return
    ax, ay, az = float(vals[0]), float(vals[1]), float(vals[2])
    norm = math.sqrt(ax * ax + ay * ay + az * az)
    if norm < 1.0:
        return
    if _last_accel[0] is None:
        _last_accel[0] = (ax, ay, az)
        log.info("accel initial x=%.3f y=%.3f z=%.3f", ax, ay, az)
    # Lying nearly flat: keep the last orientation instead of guessing.
    if abs(az) > 0.78 * norm and abs(ax) < 0.35 * norm and abs(ay) < 0.35 * norm:
        return
    if abs(ax) > abs(ay):
        if ax < -4.0:
            orient = "left-up"
        elif ax > 4.0:
            orient = "right-up"
        else:
            return
    else:
        if ay > 4.0:
            orient = "normal"
        elif ay < -4.0:
            orient = "bottom-up"
        else:
            return
    with _state_lock:
        old = _state["orientation"]
        _state["orientation"] = orient
    if orient != old:
        log.info("orientation %s -> %s (x=%.2f y=%.2f z=%.2f)", old, orient, ax, ay, az)
        GLib.idle_add(emit_changes, [("Orientation", "s", orient)])


def handle_light(vals):
    if not vals:
        return
    lux = float(vals[0])
    if not math.isfinite(lux) or lux < 0:
        lux = 0.0
    # Keep the exact value but quantize tiny ADC noise.
    update_value("light", round(lux, 2), log_values=False)


def handle_prox(near_far, raw_adc):
    near = bool(near_far) or (raw_adc is not None and int(raw_adc) >= 600)
    if raw_adc:
        log.info("proximity raw_adc=%s near_far=%s -> near=%s", raw_adc, near_far, near)
    update_value("near", near)


class SensorWorker(threading.Thread):
    def __init__(self, name, suid, rate, on_values=None):
        super().__init__(daemon=True, name="p60-sensor-" + name)
        self.sensor_name = name
        self.suid = suid
        self.rate = rate
        self.on_values = on_values
        self.claimed = threading.Event()
        self.endpoint = None

    def handle_indication(self, payload):
        state = {
            "samples": [],
            "suid": self.suid,
            "requested_type": self.sensor_name,
            "suid_seen": True,
            "attr_seen": False,
            "attr_count": 0,
            "name": None,
            "sensor_type": self.sensor_name,
            "available": True,
            "sns_error": 0,
        }
        ssc.parse_events(payload, 2, state)
        for vals, status, ts in state["samples"]:
            if self.on_values:
                self.on_values(vals)

    def run(self):
        q = None
        ep = None
        txn = 0
        while True:
            try:
                if q is None:
                    q = ssc.Qrtr()
                    ep = self.endpoint
                if not self.claimed.is_set():
                    self.claimed.wait(0.5)
                    continue
                txn += 1
                q.send(ssc.build_stream(txn, self.suid, self.rate), *ep)
                log.info("%s stream start rate=%.1f txn=%d", self.sensor_name, self.rate, txn)
                stream_failed = False
                stream_active = False
                while self.claimed.is_set():
                    data = q.recv(0.2)
                    if data is None:
                        continue
                    if len(data) < 7 or ssc.u16(data, 5) != len(data) - 7:
                        continue
                    if data[0] == ssc.QMI_RESPONSE:
                        try:
                            ack = ssc.parse_ack(data[7:])
                            if ack.get("seen", 0) & 1:
                                if (
                                    ack.get("result") or ack.get("error") or
                                    ack.get("sns_result") not in (None, 0)
                                ):
                                    log.warning("%s stream ack error %r", self.sensor_name, ack)
                                    stream_failed = True
                                    break
                                if not stream_active:
                                    stream_active = True
                                    log.info("%s stream active client=%s", self.sensor_name, ack.get("client"))
                        except Exception:
                            pass
                    elif data[0] == ssc.QMI_INDICATION and len(data) > 7 and ssc.u16(data, 3) == 0x21:
                        try:
                            _client, payload = ssc.parse_report(data[7:])
                            self.handle_indication(payload)
                        except Exception as exc:
                            log.debug("%s parse: %s", self.sensor_name, exc)
                if stream_failed:
                    # SLPI sensor service can take tens of seconds after cold
                    # boot; keep retrying the stream while the claim is held.
                    time.sleep(2.0)
                else:
                    txn += 1
                    try:
                        q.send(ssc.build_disable(txn, self.suid), *ep)
                    except Exception:
                        pass
                    log.info("%s stream stop", self.sensor_name)
            except Exception as exc:
                log.warning("%s loop error: %s", self.sensor_name, exc)
                if q is not None:
                    try:
                        q.close()
                    except Exception:
                        pass
                q = None
                ep = None
                time.sleep(2.0)


class ProxWorker(SensorWorker):
    def handle_indication(self, payload):
        for fid, wire, val, raw, _ in ssc.fields(payload):
            if fid != 2 or wire != 2:
                continue
            ev_msg = None
            ev_data = None
            for efid, ewire, _eval, eraw, _ in ssc.fields(raw):
                if efid == 1 and ewire == 5:
                    ev_msg = _eval
                elif efid == 3 and ewire == 2:
                    ev_data = eraw
            if ev_msg != 769 or ev_data is None:
                continue
            near_far = 0
            raw_adc = None
            for dfid, dwire, dval, _draw, _ in ssc.fields(ev_data):
                if dfid == 1:
                    near_far = dval
                elif dfid == 2:
                    if dwire == 0:
                        raw_adc = dval
                    elif dwire == 5:
                        raw_adc = dval
            if raw_adc is not None:
                handle_prox(near_far, raw_adc)


def on_method(conn, sender, path, iface_name, method_name, params, invocation):
    try:
        args = params.unpack()
        sensor = str(args[0]) if args else ""
        if method_name == "Claim":
            log.info("Claim(%s)", sensor)
            with _claimed_lock:
                _claimed.add(sensor)
                worker = _workers.get(sensor)
            if worker is not None:
                worker.claimed.set()
            key = _sensor_key.get(sensor)
            if key:
                with _state_lock:
                    value = _state[key]
                prop, sig = _props[key]
                GLib.idle_add(emit_changes, [(prop, sig, value)])
            invocation.return_value(GLib.Variant("()", ()))
        elif method_name == "Release":
            log.info("Release(%s)", sensor)
            with _claimed_lock:
                _claimed.discard(sensor)
                worker = _workers.get(sensor)
            if worker is not None:
                worker.claimed.clear()
            invocation.return_value(GLib.Variant("()", ()))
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
    with _state_lock:
        if prop_name == "HasOrientation":
            return GLib.Variant("b", True)
        if prop_name == "Orientation":
            return GLib.Variant("s", _state["orientation"])
        if prop_name == "HasLight":
            return GLib.Variant("b", True)
        if prop_name == "Light":
            return GLib.Variant("d", _state["light"])
        if prop_name == "HasProximity":
            return GLib.Variant("b", True)
        if prop_name == "Near":
            return GLib.Variant("b", _state["near"])
    return None


ENDPOINT_CACHE = "/run/p60-ssc-endpoint"


def discover_endpoint():
    # Reuse the endpoint within this boot to avoid repeated QRTR broadcast
    # lookups (the kernel QRTR broadcast path can wedge on concurrent lookups).
    try:
        with open(ENDPOINT_CACHE) as f:
            a, b = f.read().split()
        ep = (int(a), int(b))
        log.info("SSC endpoint cached %r", ep)
        return ep
    except Exception:
        pass
    while True:
        try:
            q = ssc.Qrtr()
            ep = ssc.find_endpoint(q)
            q.close()
            with open(ENDPOINT_CACHE, "w") as f:
                f.write("%d %d" % (ep[0], ep[1]))
                f.write(chr(10))
            log.info("SSC endpoint %r", ep)
            return ep
        except Exception as exc:
            log.warning("endpoint discovery failed: %s", exc)
            time.sleep(2.0)


def sensor_bootstrap():
    try:
        endpoint = discover_endpoint()
        workers = {
            "orientation": SensorWorker("orientation", ACCEL_UID, 10.0, handle_accel),
            "light": SensorWorker("light", ALS_UID, 5.0, handle_light),
            "proximity": ProxWorker("proximity", PROX_UID, 5.0),
        }
        with _claimed_lock:
            claimed_now = set(_claimed)
            for name, worker in workers.items():
                worker.endpoint = endpoint
                if name in claimed_now:
                    worker.claimed.set()
                _workers[name] = worker
        for worker in workers.values():
            worker.start()
        log.info("sensor workers started")
    except Exception:
        log.exception("sensor bootstrap failed")


def main():
    global _conn
    _conn = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
    node = Gio.DBusNodeInfo.new_for_xml(XML)
    iface = node.lookup_interface(IFACE)
    _conn.register_object(OBJECT, iface, on_method, on_get_prop, None)
    r = _conn.call_sync(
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
    threading.Thread(target=sensor_bootstrap, daemon=True, name="p60-sensor-bootstrap").start()
    GLib.MainLoop().run()


if __name__ == "__main__":
    main()
