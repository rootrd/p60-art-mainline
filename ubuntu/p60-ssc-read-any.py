#!/usr/bin/env python3
"""Read arbitrary P60 SSC sensor samples over AF_QIPCRTR.

Usage:
  p60-ssc-read-any.py <sensor_type_or_uid_hex> [seconds] [rate_hz]
Examples:
  p60-ssc-read-any.py gyro 4 20
  p60-ssc-read-any.py 0xac450869b71d795b:0x64bba517c99049bf 4 20
"""
import importlib.util
import struct
import sys
import time

spec = importlib.util.spec_from_file_location("ssc", "/tmp/p60-ssc-probe.py")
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
                    print("ACK txn=%d client=%s" % (txn, ack["client"]))
        elif data[0] == ssc.QMI_INDICATION and ssc.u16(data, 3) == 0x21:
            client, payload = ssc.parse_report(data[7:])
            before = len(state["samples"])
            ssc.parse_events(payload, mode, state)
            if mode == 1 and state["attr_seen"]:
                print("ATTR type=%r name=%r available=%r count=%d" % (
                    state.get("sensor_type"), state.get("name"), state.get("available"),
                    state.get("attr_count")))
            if mode == 2:
                for vals, status, ts in state["samples"][before:]:
                    st = "none" if status is None else "0x%x" % status
                    print("SAMPLE n=%d values=%s status=%s ts=%d" % (
                        len(vals), ",".join("%.6f" % x for x in vals), st, ts))
        if want_ack and ack_seen and (mode != 1 or state.get("attr_seen")):
            return ack_seen
    return ack_seen


def resolve_uid(q, ep, arg):
    if ":" in arg or arg.startswith("0x") and ":" in arg:
        a, b = arg.split(":")
        return (int(a, 16), int(b, 16)), None
    state = {"requested_type": arg, "suid": None, "suid_seen": False,
             "attr_seen": False, "attr_count": 0, "name": None,
             "sensor_type": None, "available": False, "samples": [], "sns_error": 0}
    q.send(ssc.build_query(1, ssc.LOOKUP_SUID, arg), *ep)
    wait_packets(q, ep, 1, 4.0, 0, state)
    if state.get("suid") is None:
        raise RuntimeError("SUID lookup failed for %r" % arg)
    return state["suid"], state


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    target = sys.argv[1]
    seconds = float(sys.argv[2]) if len(sys.argv) > 2 else 4.0
    rate = float(sys.argv[3]) if len(sys.argv) > 3 else 20.0
    q = ssc.Qrtr()
    txn = 1
    try:
        ep = ssc.find_endpoint(q)
        print("endpoint", ep)
        suid, lookup_state = resolve_uid(q, ep, target)
        print("SUID 0x%016x:0x%016x" % suid)
        state = {"requested_type": target, "suid": suid, "suid_seen": True,
                 "attr_seen": False, "attr_count": 0, "name": None,
                 "sensor_type": None, "available": False, "samples": [], "sns_error": 0}
        txn += 1
        q.send(ssc.build_query(txn, suid, None), *ep)
        wait_packets(q, ep, txn, 3.0, 1, state)
        if not state["attr_seen"]:
            print("attribute query returned no attributes")
        print("AVAILABLE", state.get("available"), "NAME", state.get("name"))
        state["samples"] = []
        txn += 1
        q.send(ssc.build_stream(txn, suid, rate), *ep)
        wait_packets(q, ep, txn, seconds, 2, state, want_ack=False)
        print("TOTAL_SAMPLES", len(state["samples"]), "SNS_ERROR", state.get("sns_error"))
        txn += 1
        q.send(ssc.build_disable(txn, suid), *ep)
        wait_packets(q, ep, txn, 1.5, 2, state, want_ack=True)
    finally:
        q.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
