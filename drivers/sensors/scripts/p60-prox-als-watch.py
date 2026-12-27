#!/usr/bin/env python3
"""Stream ALS and proximity TCS3718 working instances together for cover test.
Usage: p60-prox-als-watch.py [seconds] [rate_hz] [log]
UIDs:
  ALS 0xef49dfb91c177728:0x57069a9c48dd76bd
  PROX 0x1c451146e9d70645:0x340e699861080aa2
"""
import importlib.util, os, struct, sys, time

probe = next((p for p in ["/opt/p60slpi/tools/p60-ssc-probe.py", "/tmp/p60-ssc-probe.py"] if os.path.exists(p)), None)
if not probe:
    raise SystemExit("probe missing")
spec = importlib.util.spec_from_file_location("ssc", probe)
ssc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ssc)

ALS = (0xef49dfb91c177728, 0x57069a9c48dd76bd)
PROX = (0x1c451146e9d70645, 0x340e699861080aa2)
LOG = "/root/p60_prox_als.log"


def emit(line, log):
    s = "%.3f %s" % (time.time(), line)
    print(s, flush=True)
    with open(log, "a") as f:
        f.write(s + "\n")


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


def main():
    seconds = float(sys.argv[1]) if len(sys.argv) > 1 else 60.0
    rate = float(sys.argv[2]) if len(sys.argv) > 2 else 5.0
    log = sys.argv[3] if len(sys.argv) > 3 else LOG
    q = ssc.Qrtr()
    try:
        ep = ssc.find_endpoint(q)
        emit("ENDPOINT %r" % (ep,), log)
        states = {}
        txns = {}
        txn = 1
        for label, suid in (("ALS", ALS), ("PROX", PROX)):
            st = {"requested_type": label.lower(), "suid": suid, "suid_seen": True,
                  "attr_seen": False, "attr_count": 0, "name": label,
                  "sensor_type": label, "available": True, "samples": [], "sns_error": 0,
                  "label": label}
            states[suid] = st
            txn += 1
            txns[txn] = (label, "stream")
            q.send(ssc.build_stream(txn, suid, rate), *ep)
        emit("STREAM_REQ ALS+PROX rate=%.1f" % rate, log)
        acks = set()
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            data = q.recv(max(0.05, min(1.0, end - time.monotonic())))
            if data is None:
                continue
            if len(data) < 7 or ssc.u16(data, 5) != len(data) - 7:
                continue
            if data[0] == ssc.QMI_RESPONSE and ssc.u16(data, 3) == 0x20:
                t = ssc.u16(data, 1)
                ack = ssc.parse_ack(data[7:])
                if ack["seen"] & 1:
                    label = txns.get(t, ("?", "?"))[0]
                    emit("ACK txn=%d %s result=%s error=%s sns=%r client=%r" % (
                        t, label, ack["result"], ack["error"], ack["sns_result"], ack["client"]), log)
                    acks.add(t)
            elif data[0] == ssc.QMI_INDICATION and ssc.u16(data, 3) == 0x21:
                client, payload = ssc.parse_report(data[7:])
                uid = None
                for fid, wire, val, raw, _ in ssc.fields(payload):
                    if fid == 1 and wire == 2:
                        uid = ssc.parse_suid(raw)
                        break
                st = states.get(uid)
                if st is None:
                    continue
                before = len(st["samples"])
                try:
                    ssc.parse_events(payload, 2, st)
                except Exception as ex:
                    emit("PARSE_ERR %s %r payload=%s" % (st["label"], ex, payload.hex()), log)
                    continue
                for fid, wire, val, raw, _ in ssc.fields(payload):
                    if fid == 2 and wire == 2:
                        ev_msg = None
                        ev_ts = 0
                        ev_data = None
                        for efid, ewire, eval_, eraw, _ in ssc.fields(raw):
                            if efid == 1 and ewire == 5:
                                ev_msg = eval_
                            elif efid == 2 and ewire == 1:
                                ev_ts = eval_
                            elif efid == 3 and ewire == 2:
                                ev_data = eraw
                        if ev_msg == 769 and ev_data is not None:
                            fs = []
                            for dfid, dwire, dval, draw, _ in ssc.fields(ev_data):
                                if dwire == 0:
                                    fs.append((dfid, dval))
                                elif draw is not None:
                                    fs.append((dfid, draw.hex()))
                                else:
                                    fs.append((dfid, dval))
                            emit("SAMPLE PROX msg769 ts=%d fields=%r raw=%s" % (
                                ev_ts, fs, ev_data.hex()), log)
                        elif ev_msg != 1025:
                            emit("EVENT %s msg=%d raw=%s" % (st["label"], ev_msg, raw.hex()), log)
                for vals, status, ts in st["samples"][before:]:
                    st_s = "none" if status is None else "0x%x" % status
                    emit("SAMPLE %s values=%s status=%s ts=%d" % (
                        st["label"], ",".join("%.4f" % x for x in vals), st_s, ts), log)
        for suid, st in states.items():
            emit("TOTAL %s samples=%d sns_error=%r" % (st["label"], len(st["samples"]), st["sns_error"]), log)
        for suid in states:
            txn += 1
            q.send(ssc.build_disable(txn, suid), *ep)
        time.sleep(0.5)
        emit("DONE", log)
    finally:
        q.close()


if __name__ == "__main__":
    main()
