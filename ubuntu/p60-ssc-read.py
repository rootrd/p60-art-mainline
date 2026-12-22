#!/usr/bin/env python3
import importlib.util
import struct
import sys
import time

spec = importlib.util.spec_from_file_location("ssc", "/tmp/p60-ssc-probe.py")
ssc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ssc)

# accel SUID discovered from P60 SSC registry: name acc_s001_004
ACCEL_UID = (0x9b418d19f8d7ba44, 0x2fbb6afc01727ea6)


def wait_packets(q, ep, txn, seconds, mode, state, want_ack=True):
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
                print("ACK txn", txn, "client", ack["client"])
        elif data[0] == ssc.QMI_INDICATION and ssc.u16(data, 3) == 0x21:
            client, payload = ssc.parse_report(data[7:])
            before = len(state["samples"])
            ssc.parse_events(payload, mode, state)
            if mode == 1 and state["attr_seen"]:
                print("ATTR", state.get("sensor_type"), state.get("name"), state.get("available"), state.get("attr_count"))
            if mode == 2:
                for vals, status, ts in state["samples"][before:]:
                    print("SAMPLE values=%s status=0x%x ts=%d" % (",".join("%.6f" % x for x in vals), status, ts))
        if want_ack and ack_seen and (mode == 1 and state.get("attr_seen")):
            return ack_seen
    return ack_seen


def main():
    q = ssc.Qrtr()
    try:
        ep = ssc.find_endpoint(q)
        print("endpoint", ep)
        state = {"requested_type": "accel", "suid": ACCEL_UID, "suid_seen": True,
                 "sensor_type": None, "name": None, "available": False,
                 "attr_seen": False, "attr_count": 0, "samples": [], "sns_error": 0}
        # Attributes query (message 1) using known accel SUID
        q.send(ssc.build_query(2, ACCEL_UID, None), *ep)
        wait_packets(q, ep, 2, 3.0, 1, state)
        if not state["attr_seen"]:
            print("attribute query failed")
        # Enable continuous 10 Hz streaming (txn 3, message 513)
        state["samples"] = []
        q.send(ssc.build_stream(3, ACCEL_UID, 10.0), *ep)
        wait_packets(q, ep, 3, 5.0, 2, state, want_ack=False)
        print("TOTAL_SAMPLES", len(state["samples"]))
        # Disable stream (txn 4, message 10)
        q.send(ssc.build_disable(4, ACCEL_UID), *ep)
        wait_packets(q, ep, 4, 1.5, 2, state, want_ack=True)
    finally:
        q.close()


if __name__ == "__main__":
    main()
