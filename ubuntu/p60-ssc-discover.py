#!/usr/bin/env python3
import importlib.util
import struct
import time

spec = importlib.util.spec_from_file_location("ssc", "/tmp/p60-ssc-probe.py")
ssc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ssc)


def build_query_opts(txn, suid, type_name, enable=0, only_default=0):
    body = bytearray()
    ssc.put_bytes(body, 1, type_name.encode())
    body += bytes((0x10, 1 if enable else 0, 0x18, 1 if only_default else 0))
    return ssc.build_sensor_request(txn, suid, 512, bytes(body))


def drain_until(q, deadline):
    out = []
    while time.monotonic() < deadline:
        data = q.recv(max(0.02, deadline - time.monotonic()))
        if data is None:
            break
        out.append(data)
    return out


q = ssc.Qrtr()
try:
    ep = ssc.find_endpoint(q)
    print("endpoint", ep)
    txn = 1

    # Wildcard SUID lookup: empty data_type, enable_updates=0, only_default=0
    q.send(build_query_opts(txn, ssc.LOOKUP_SUID, "", 0, 0), *ep)
    uids = []
    end = time.monotonic() + 2.0
    while time.monotonic() < end:
        data = q.recv(max(0.05, end - time.monotonic()))
        if data is None:
            break
        if len(data) >= 7 and data[0] == ssc.QMI_INDICATION and ssc.u16(data, 3) == 0x21:
            body = data[7:]
            client, payload = ssc.parse_report(body)
            # payload has field 1 = SUID lookup UID, field 2 = event
            for fid, wire, val, raw, _ in ssc.fields(payload):
                if fid != 2 or wire != 2:
                    continue
                msg = None
                evdata = None
                for efid, ewire, eval_, eraw, _ in ssc.fields(raw):
                    if efid == 1 and ewire == 5:
                        msg = eval_
                    elif efid == 3 and ewire == 2:
                        evdata = eraw
                if msg != 768 or evdata is None:
                    continue
                for dfid, dwire, dval, draw, _ in ssc.fields(evdata):
                    if dfid == 2 and dwire == 2:
                        try:
                            uid = ssc.parse_suid(draw)
                        except Exception:
                            continue
                        if uid not in uids:
                            uids.append(uid)
    print("UID_COUNT", len(uids))
    for i, u in enumerate(uids):
        print("UID", i, "0x%016x" % u[0], "0x%016x" % u[1])

    for i, uid in enumerate(uids):
        txn += 1
        q.send(ssc.build_query(txn, uid, None), *ep)
        state = {"requested_type": "", "suid": uid, "suid_seen": False,
                 "attr_seen": False, "attr_count": 0, "name": None,
                 "sensor_type": None, "available": False, "samples": [],
                 "sns_error": 0}
        end = time.monotonic() + 1.2
        ack_seen = False
        while time.monotonic() < end:
            data = q.recv(max(0.02, end - time.monotonic()))
            if data is None:
                break
            if len(data) < 7 or ssc.u16(data, 5) != len(data) - 7:
                continue
            if data[0] == ssc.QMI_RESPONSE and ssc.u16(data, 1) == txn and ssc.u16(data, 3) == 0x20:
                ack = ssc.parse_ack(data[7:])
                if ack["seen"] & 1:
                    ack_seen = True
            elif data[0] == ssc.QMI_INDICATION and ssc.u16(data, 3) == 0x21:
                client, payload = ssc.parse_report(data[7:])
                ssc.parse_events(payload, 1, state)
                if state["attr_seen"]:
                    # wait briefly for remaining attribute events
                    more = drain_until(q, min(end, time.monotonic() + 0.15))
                    for d2 in more:
                        if len(d2) >= 7 and d2[0] == ssc.QMI_INDICATION and ssc.u16(d2, 3) == 0x21:
                            _, p2 = ssc.parse_report(d2[7:])
                            ssc.parse_events(p2, 1, state)
                    break
        print("ATTR", i, "type=%r" % state.get("sensor_type"), "name=%r" % state.get("name"),
              "avail=%r" % state.get("available"), "count=%d" % state.get("attr_count"),
              "ack=%r" % ack_seen)
finally:
    q.close()
