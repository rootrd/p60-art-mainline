#!/usr/bin/env python3
"""Minimal P60 SSC (Sensor Core) probe over AF_QIPCRTR.

Port of the verified QMI/SSC wire format in
anyhmos_sheng/compat/sensors/ssc_wire.h, without libqmi/libssc.
Queries the accel sensor, enables a 10 Hz stream, and prints samples.
"""
import ctypes
import os
import select
import socket
import struct
import sys
import time

AF_QIPCRTR = 42
QRTR_NODE_BCAST = 0xFFFFFFFF
QRTR_PORT_CTRL = 0xFFFFFFFE
QRTR_TYPE_NEW_SERVER = 4
QRTR_TYPE_NEW_LOOKUP = 10
QMI_REQUEST = 0
QMI_RESPONSE = 2
QMI_INDICATION = 4
SSC_SERVICE = 400
SSC_VERSION = 1
LOOKUP_SUID = (0xABABABABABABABAB, 0xABABABABABABABAB)


def sockaddr(node, port):
    return struct.pack("<HxxII", AF_QIPCRTR, node, port)


class Qrtr:
    def __init__(self):
        self.s = socket.socket(AF_QIPCRTR, socket.SOCK_DGRAM, 0)
        self.s.setblocking(False)
        self.libc = ctypes.CDLL(None, use_errno=True)
        self.libc.sendto.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_size_t,
                                     ctypes.c_int, ctypes.c_char_p, ctypes.c_size_t]
        self.libc.sendto.restype = ctypes.c_ssize_t

    def send(self, data, node, port):
        d = sockaddr(node, port)
        n = self.libc.sendto(self.s.fileno(), data, len(data), 0, d, len(d))
        if n < 0:
            err = ctypes.get_errno()
            raise OSError(err, os.strerror(err))

    def recv(self, timeout=1.0):
        r, _, _ = select.select([self.s], [], [], timeout)
        if not r:
            return None
        return self.s.recv(4096)
    def close(self):
        self.s.close()


def u16(b, o):
    return struct.unpack_from("<H", b, o)[0]


def u32(b, o):
    return struct.unpack_from("<I", b, o)[0]


def u64(b, o):
    return struct.unpack_from("<Q", b, o)[0]


def varint_decode(b, pos):
    val = 0
    for i in range(10):
        if pos >= len(b):
            raise ValueError("truncated varint")
        c = b[pos]; pos += 1
        if i == 9 and c > 1:
            raise ValueError("varint too long")
        val |= (c & 0x7f) << (7 * i)
        if not (c & 0x80):
            return val, pos
    raise ValueError("varint")


def varint_encode(v):
    out = bytearray()
    while True:
        c = v & 0x7f
        v >>= 7
        if v:
            c |= 0x80
        out.append(c)
        if not v:
            return bytes(out)


def next_field(b, pos):
    if pos >= len(b):
        return None
    tag, pos = varint_decode(b, pos)
    fid, wire = tag >> 3, tag & 7
    if fid == 0:
        raise ValueError("field id 0")
    if wire == 0:
        val, pos = varint_decode(b, pos)
        return (fid, wire, val, None, pos)
    if wire == 1:
        if pos + 8 > len(b):
            raise ValueError("truncated fixed64")
        return (fid, wire, u64(b, pos), None, pos + 8)
    if wire == 5:
        if pos + 4 > len(b):
            raise ValueError("truncated fixed32")
        return (fid, wire, u32(b, pos), None, pos + 4)
    if wire == 2:
        n, pos = varint_decode(b, pos)
        if pos + n > len(b):
            raise ValueError("truncated bytes")
        return (fid, wire, None, b[pos:pos + n], pos + n)
    raise ValueError("unsupported wire type %d" % wire)


def fields(b):
    pos = 0
    out = []
    while pos < len(b):
        f = next_field(b, pos)
        out.append(f)
        pos = f[4]
    return out


def put_bytes(out, fid, data):
    out += varint_encode((fid << 3) | 2)
    out += varint_encode(len(data))
    out += data


def put_fixed(out, fid, val, width):
    out += varint_encode((fid << 3) | (1 if width == 8 else 5))
    out += struct.pack("<Q" if width == 8 else "<I", val & ((1 << (width * 8)) - 1))


def parse_suid(data):
    low = high = None
    for fid, wire, val, raw, _ in fields(data):
        if fid == 1 and wire == 1:
            low = val
        elif fid == 2 and wire == 1:
            high = val
    if low is None or high is None:
        raise ValueError("invalid suid")
    return low, high


def build_sensor_request(txn, suid, message, payload=None):
    low, high = suid
    uid = bytearray()
    put_fixed(uid, 1, low, 8)
    put_fixed(uid, 2, high, 8)
    standard = bytearray()
    if payload is not None:
        put_bytes(standard, 2, payload)
    request = bytearray()
    put_bytes(request, 1, bytes(uid))
    put_fixed(request, 2, message, 4)
    put_bytes(request, 3, bytes((0x08, 1, 0x10, 0)))
    put_bytes(request, 4, bytes(standard))
    pkt = bytearray()
    pkt += struct.pack("<BHHH", QMI_REQUEST, txn, 0x20, len(request) + 5)
    pkt += bytes((1,)) + struct.pack("<HH", len(request) + 2, len(request)) + request
    return bytes(pkt)


def build_query(txn, suid, type_name=None):
    if type_name is None:
        return build_sensor_request(txn, suid, 1, None)
    body = bytearray()
    put_bytes(body, 1, type_name.encode())
    body += bytes((0x10, 0, 0x18, 1))
    return build_sensor_request(txn, suid, 512, bytes(body))


def build_stream(txn, suid, rate_hz):
    config = bytes((0x0d,)) + struct.pack("<f", rate_hz)
    return build_sensor_request(txn, suid, 513, config)


def build_disable(txn, suid):
    return build_sensor_request(txn, suid, 10, None)


def parse_ack(body):
    res = {"result": 0, "error": 0, "client": None, "sns_result": None, "seen": 0}
    # Parse TLVs as raw bytes: id u8, length u16 LE, value
    pos = 0
    seen = 0
    while pos < len(body):
        if len(body) - pos < 3:
            raise ValueError("truncated ack")
        fid = body[pos]; n = u16(body, pos + 1); pos += 3
        if pos + n > len(body):
            raise ValueError("truncated ack value")
        val = body[pos:pos + n]
        if fid == 2 and n == 4:
            res["result"] = u16(val, 0); res["error"] = u16(val, 2); seen |= 1
        elif fid == 0x10 and n == 8:
            res["client"] = u64(val, 0)
        elif fid == 0x11 and n == 4:
            res["sns_result"] = u32(val, 0)
        pos += n
    res["seen"] = seen
    return res


def parse_report(body):
    pos = 0
    client = None
    payload = None
    seen = 0
    while pos < len(body):
        if len(body) - pos < 3:
            raise ValueError("truncated report")
        fid = body[pos]; n = u16(body, pos + 1); pos += 3
        if pos + n > len(body):
            raise ValueError("truncated report value")
        val = body[pos:pos + n]
        if fid == 1 and n == 8:
            client = u64(val, 0); seen |= 1
        elif fid == 2 and n >= 2:
            if u16(val, 0) != n - 2 or n > 1002:
                raise ValueError("bad report payload length")
            payload = val[2:]; seen |= 2
        pos += n
    if seen != 3:
        raise ValueError("missing report fields")
    return client, payload


def parse_events(payload, mode, state):
    """mode 0: SUID query, 1: ATTR query, 2: stream samples."""
    lookup = {"uid": None, "events": []}
    for fid, wire, val, raw, _ in fields(payload):
        if fid == 1 and wire == 2:
            lookup["uid"] = parse_suid(raw)
    if lookup["uid"] is None:
        raise ValueError("events missing uid")
    if mode != 0 and lookup["uid"] != state["suid"]:
        return
    if mode == 0 and lookup["uid"] != LOOKUP_SUID:
        return
    for fid, wire, val, raw, _ in fields(payload):
        if fid != 2 or wire != 2:
            continue
        ev = {"msg": None, "ts": None, "data": None}
        for efid, ewire, eval_, eraw, _ in fields(raw):
            if efid == 1 and ewire == 5:
                ev["msg"] = eval_
            elif efid == 2 and ewire == 1:
                ev["ts"] = eval_
            elif efid == 3 and ewire == 2:
                ev["data"] = eraw
        if ev["msg"] is None or ev["ts"] is None or ev["data"] is None:
            raise ValueError("incomplete event")
        msg, data = ev["msg"], ev["data"]
        if mode == 2 and msg == 1025:
            parse_sample(data, ev["ts"], state)
        elif msg == 130:
            # sensor error event: field 1 varint
            for fid, wire, val, raw, _ in fields(data):
                if fid == 1 and wire == 0:
                    state["sns_error"] = val
        elif mode == 0 and msg == 768:
            parse_suid_event(data, state)
        elif mode == 1 and msg == 128:
            for afid, awire, aval, araw, _ in fields(data):
                if afid == 1 and awire == 2:
                    parse_attribute(araw, state)


def parse_suid_event(data, state):
    type_seen = False
    chosen = None
    count = 0
    for fid, wire, val, raw, _ in fields(data):
        if fid == 1 and wire == 2:
            type_seen = True
            type_matches = (raw == state["requested_type"].encode())
        elif fid == 2 and wire == 2:
            chosen = parse_suid(raw)
            count += 1
    if type_seen and type_matches and chosen is not None:
        state["suid"] = chosen
        state["suid_count"] = count
        state["suid_seen"] = True


def parse_attribute(data, state):
    attr_id = None
    attr_val = None
    for fid, wire, val, raw, _ in fields(data):
        if fid == 1 and wire == 0:
            attr_id = val
        elif fid == 2 and wire == 2:
            attr_val = raw
    if attr_id is None or attr_val is None:
        raise ValueError("bad attribute")
    state["attr_seen"] = True
    state["attr_count"] += 1
    if attr_id in (0, 2, 3):
        for fid, wire, val, raw, _ in fields(attr_val):
            if fid != 1 or wire != 2:
                continue
            for dfid, dwire, dval, draw, _ in fields(raw):
                if attr_id == 2 and dfid == 2 and dwire == 2:
                    state["sensor_type"] = draw.rstrip(b"\0").decode("ascii", "replace")
                elif attr_id == 3 and dfid == 5 and dwire == 0:
                    state["available"] = bool(dval)
                elif attr_id == 0 and dfid == 2 and dwire == 2:
                    state["name"] = draw.rstrip(b"\0").decode("ascii", "replace")


def parse_sample(data, ts, state):
    vals = []
    status = None
    for fid, wire, val, raw, _ in fields(data):
        if fid == 1 and wire in (2, 5):
            if wire == 5:
                raw = struct.pack("<I", val)
            if len(raw) % 4:
                raise ValueError("bad float array")
            for i in range(0, len(raw), 4):
                vals.append(struct.unpack_from("<f", raw, i)[0])
        elif fid == 2 and wire == 0:
            status = val
    if len(vals) != 3 or status is None:
        raise ValueError("bad sample")
    state["samples"].append((vals, status, ts))


def receive_qmi(q, timeout, endpoint, state, txn, want_suid=False, want_attr=False, want_samples=False, max_samples=0):
    end = time.monotonic() + timeout
    ack_seen = False
    while time.monotonic() < end:
        data = q.recv(max(0.1, end - time.monotonic()))
        if data is None:
            break
        if len(data) < 7 or u16(data, 5) != len(data) - 7:
            continue
        print("RXQMI", len(data), data.hex())
        body = data[7:]
        if data[0] == QMI_RESPONSE and u16(data, 1) == txn and u16(data, 3) == 0x20:
            ack = parse_ack(body)
            if ack["seen"] & 1 == 0:
                continue
            if ack["result"] or ack["error"] or (ack["sns_result"] not in (None, 0)):
                raise RuntimeError("QMI error result=%s error=%s sns=%s" %
                                   (ack["result"], ack["error"], ack["sns_result"]))
            ack_seen = True
            state["client"] = ack["client"]
            print("ACK txn=%d client=%s" % (txn, ack["client"]))
        elif data[0] == QMI_INDICATION and u16(data, 3) == 0x21:
            client, payload = parse_report(body)
            mode = 0 if want_suid else 1 if want_attr else 2
            parse_events(payload, mode, state)
            if want_suid and state.get("suid_seen"):
                print("SUID", state["suid"], "type", state.get("sensor_type"))
            if want_attr and state.get("attr_seen"):
                print("ATTR count", state["attr_count"], "name", state.get("name"),
                      "type", state.get("sensor_type"), "available", state.get("available"))
            if want_samples and state["samples"]:
                sample = state["samples"].pop(0)
                print("SAMPLE values=%s status=0x%x ts=%d" % (
                    ",".join("%.5f" % x for x in sample[0]), sample[1], sample[2]))
                max_samples -= 1
        if want_suid and ack_seen and state.get("suid_seen"):
            return
        if want_attr and ack_seen and state.get("attr_seen"):
            return
        if want_samples and ack_seen and max_samples <= 0:
            return


def find_endpoint(q):
    req = struct.pack("<IIIII", QRTR_TYPE_NEW_LOOKUP, 0, 0, 0, 0)
    q.send(req, QRTR_NODE_BCAST, QRTR_PORT_CTRL)
    end = time.monotonic() + 3.0
    endpoints = []
    while time.monotonic() < end:
        data = q.recv(max(0.1, end - time.monotonic()))
        if data is None:
            break
        if len(data) < 20:
            continue
        cmd, service, instance, node, port = struct.unpack_from("<IIIII", data, 0)
        if cmd == QRTR_TYPE_NEW_SERVER and service == 0 and instance == 0 and node == 0 and port == 0:
            break
        if cmd == QRTR_TYPE_NEW_SERVER and service == SSC_SERVICE and (instance & 0xff) == SSC_VERSION and port:
            ep = (node, port)
            if ep not in endpoints:
                endpoints.append(ep)
    if len(endpoints) != 1:
        raise RuntimeError("expected one SSC endpoint, got %r" % (endpoints,))
    return endpoints[0]


def main():
    rate = float(sys.argv[1]) if len(sys.argv) > 1 else 10.0
    q = Qrtr()
    try:
        ep = find_endpoint(q)
        print("SSC endpoint node=%d port=0x%x" % ep)
        state = {"requested_type": "accel", "suid_seen": False, "suid_count": 0,
                 "suid": None, "type_seen": False, "type_matches": False,
                 "available_seen": False, "available": False, "attr_seen": False,
                 "attr_count": 0, "name": None, "sensor_type": None,
                 "samples": [], "sns_error": 0}
        # SUID lookup by type "accel"
        q.send(build_query(1, LOOKUP_SUID, "accel"), *ep)
        receive_qmi(q, 3.0, ep, state, 1, want_suid=True)
        if not state["suid_seen"] or state["suid"] is None:
            raise RuntimeError("accel SUID not found")
        print("accel suid=0x%016x:0x%016x" % state["suid"])
        # Attribute query by SUID
        q.send(build_query(2, state["suid"], None), *ep)
        receive_qmi(q, 3.0, ep, state, 2, want_attr=True)
        if not state["available"]:
            raise RuntimeError("accel not available: %r" % state)
        # Stream 5 samples
        q.send(build_stream(3, state["suid"], rate), *ep)
        state["samples"] = []
        receive_qmi(q, 8.0, ep, state, 3, want_samples=True, max_samples=5)
        if not state["samples"] and not state.get("_got_samples"):
            pass
        try:
            q.send(build_disable(4, state["suid"]), *ep)
            receive_qmi(q, 1.5, ep, state, 4)
        except Exception as e:
            print("disable warning", e)
    finally:
        q.close()


if __name__ == "__main__":
    main()
