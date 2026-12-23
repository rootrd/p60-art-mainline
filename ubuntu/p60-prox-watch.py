#!/usr/bin/env python3
"""Watch P60 proximity sensor (ps_s001_003) for on-change events.

Usage:
  p60-prox-watch.py [seconds] [rate_hz] [log_path]
Default: 60 seconds, 5 Hz, /root/p60_prox.log
Prints every SAMPLE immediately and flushes to log; safe to run in background
while physically covering/uncovering the top-front proximity sensor.
"""
import importlib.util
import os
import struct
import sys
import time

PROBE_PATHS = [
    "/opt/p60slpi/tools/p60-ssc-probe.py",
    "/tmp/p60-ssc-probe.py",
]
probe_path = next((p for p in PROBE_PATHS if os.path.exists(p)), None)
if probe_path is None:
    raise SystemExit("p60-ssc-probe.py not found")
spec = importlib.util.spec_from_file_location("ssc", probe_path)
ssc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ssc)

PROX_UID = (0x1c451146e9d70645, 0x340e699861080aa2)
LOG = "/root/p60_prox.log"


def emit(line, log):
    full = "%.3f %s" % (time.time(), line)
    print(full, flush=True)
    with open(log, "a") as f:
        f.write(full + "\n")


def parse_sample_prox(data, ts, state):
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


ssc.parse_sample = parse_sample_prox


def wait_packets(q, ep, txn, seconds, mode, state, want_ack=True, ack_ok=False):
    end = time.monotonic() + seconds
    ack_seen = False
    while time.monotonic() < end:
        data = q.recv(max(0.05, end - time.monotonic()))
        if data is None:
            break
        if len(data) < 7 or ssc.u16(data, 5) != len(data) - 7:
            continue
        if data[0] == ssc.QMI_RESPONSE and ssc.u16(data, 1) == txn and ssc.u16(data, 3) == 0x20:
            ack = ssc.parse_ack(data[7:])
            if ack["seen"] & 1:
                if ack["result"] or ack["error"] or (ack["sns_result"] not in (None, 0)):
                    raise RuntimeError("QMI error %r" % (ack,))
                ack_seen = True
                if ack_ok:
                    print("ACK txn=%d client=%s" % (txn, ack["client"]), flush=True)
        elif data[0] == ssc.QMI_INDICATION and ssc.u16(data, 3) == 0x21:
            client, payload = ssc.parse_report(data[7:])
            before = len(state["samples"])
            ssc.parse_events(payload, mode, state)
            if mode == 1 and state["attr_seen"]:
                print("ATTR type=%r name=%r available=%r count=%d" % (
                    state.get("sensor_type"), state.get("name"), state.get("available"),
                    state.get("attr_count")), flush=True)
            if mode == 2:
                for vals, status, ts in state["samples"][before:]:
                    st = "none" if status is None else "0x%x" % status
                    emit("SAMPLE values=%s status=%s ts=%d" % (
                        ",".join("%.6f" % x for x in vals), st, ts), log)
        if want_ack and ack_seen and (mode != 1 or state.get("attr_seen")):
            return ack_seen
    return ack_seen


def main():
    seconds = float(sys.argv[1]) if len(sys.argv) > 1 else 60.0
    rate = float(sys.argv[2]) if len(sys.argv) > 2 else 5.0
    log = sys.argv[3] if len(sys.argv) > 3 else LOG
    q = ssc.Qrtr()
    txn = 1
    try:
        ep = ssc.find_endpoint(q)
        emit("ENDPOINT %r" % (ep,), log)
        state = {"requested_type": "proximity", "suid": PROX_UID, "suid_seen": True,
                 "attr_seen": False, "attr_count": 0, "name": None,
                 "sensor_type": None, "available": False, "samples": [], "sns_error": 0}
        txn += 1
        q.send(ssc.build_query(txn, state["suid"], None), *ep)
        wait_packets(q, ep, txn, 3.0, 1, state)
        emit("AVAILABLE %r NAME %r" % (state.get("available"), state.get("name")), log)
        state["samples"] = []
        txn += 1
        q.send(ssc.build_stream(txn, state["suid"], rate), *ep)
        wait_packets(q, ep, txn, 2.0, 2, state, want_ack=True, ack_ok=True)
        emit("STREAM_ON seconds=%.1f rate=%.1f" % (seconds, rate), log)
        wait_packets(q, ep, txn, seconds, 2, state, want_ack=False)
        emit("TOTAL_SAMPLES %d SNS_ERROR %r" % (len(state["samples"]), state.get("sns_error")), log)
        txn += 1
        q.send(ssc.build_disable(txn, state["suid"]), *ep)
        wait_packets(q, ep, txn, 1.5, 2, state, want_ack=True)
        emit("DONE", log)
    finally:
        q.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
