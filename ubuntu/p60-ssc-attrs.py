#!/usr/bin/env python3
"""Dump SSC sensor attributes for a SUID (read-only)."""
import importlib.util
import struct
import sys
import time

spec = importlib.util.spec_from_file_location("ssc", "/tmp/p60-ssc-probe.py")
ssc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ssc)


def f32(raw, off):
    return struct.unpack_from("<f", raw, off)[0]


def parse_attr_value(attr_id, val):
    """Best-effort decode of generic attribute list and float arrays/ranges."""
    out = []
    for fid, wire, v, raw, _ in ssc.fields(val):
        if fid != 1 or wire != 2:
            continue
        item = {}
        floats = []
        for dfid, dwire, dv, draw, _ in ssc.fields(raw):
            if dfid == 2 and dwire == 2:
                item["text"] = draw.rstrip(b"\0").decode("ascii", "replace")
            elif dfid == 3 and dwire == 5:
                floats.append(struct.unpack("<f", struct.pack("<I", dv))[0])
            elif dfid == 4 and dwire == 1:
                item["u64"] = dv
            elif dfid == 5 and dwire == 0:
                item["bool"] = dv
            elif dfid == 1 and dwire == 2:
                # nested float array/range
                sub = []
                for nfid, nwire, nv, nraw, _ in ssc.fields(draw):
                    if nfid == 1 and nwire == 2:
                        vals = []
                        for xfid, xwire, xv, xraw, _ in ssc.fields(nraw):
                            if xfid == 3 and xwire == 5:
                                vals.append(struct.unpack("<f", struct.pack("<I", xv))[0])
                        if vals:
                            sub.append(vals)
                if sub:
                    item["nested"] = sub
        if floats:
            item["floats"] = floats
        out.append(item)
    return out


def main():
    if len(sys.argv) < 2:
        print("usage: p60-ssc-attrs.py <uid_low:uid_high>")
        return 2
    a, b = sys.argv[1].split(":")
    suid = (int(a, 16), int(b, 16))
    q = ssc.Qrtr()
    try:
        ep = ssc.find_endpoint(q)
        txn = 1
        q.send(ssc.build_query(txn, suid, None), *ep)
        end = time.monotonic() + 2.0
        attrs = []
        while time.monotonic() < end:
            data = q.recv(max(0.05, end - time.monotonic()))
            if data is None:
                break
            if len(data) < 7 or data[0] != ssc.QMI_INDICATION or ssc.u16(data, 3) != 0x21:
                continue
            client, payload = ssc.parse_report(data[7:])
            uid = None
            event_views = []
            for fid, wire, val, raw, _ in ssc.fields(payload):
                if fid == 1 and wire == 2:
                    uid = ssc.parse_suid(raw)
                elif fid == 2 and wire == 2:
                    event_views.append(raw)
            if uid != suid:
                continue
            for ev in event_views:
                msg = None
                evdata = None
                for efid, ewire, eval_, eraw, _ in ssc.fields(ev):
                    if efid == 1 and ewire == 5:
                        msg = eval_
                    elif efid == 3 and ewire == 2:
                        evdata = eraw
                if msg != 128 or evdata is None:
                    if msg == 130:
                        for dfid, dwire, dval, draw, _ in ssc.fields(evdata):
                            if dfid == 1 and dwire == 0:
                                print("ERROR_EVENT", dval)
                    continue
                for dfid, dwire, dval, draw, _ in ssc.fields(evdata):
                    if dfid != 1 or dwire != 2:
                        continue
                    aid = None
                    aval = None
                    for afid, awire, aval_, araw, _ in ssc.fields(draw):
                        if afid == 1 and awire == 0:
                            aid = aval_
                        elif afid == 2 and awire == 2:
                            aval = araw
                    if aid is not None and aval is not None:
                        attrs.append((aid, aval))
        print("ATTR_COUNT", len(attrs))
        for aid, aval in attrs:
            if aid > 32:
                print("ATTR", aid, "rawlen", len(aval))
                continue
            print("ATTR", aid, parse_attr_value(aid, aval), "raw", aval.hex()[:180])
    finally:
        q.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
