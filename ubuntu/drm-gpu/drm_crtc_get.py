#!/usr/bin/env python3
import ctypes, fcntl, os

class CardRes(ctypes.Structure):
    _fields_ = [
        ("fb_id_ptr", ctypes.c_uint64),
        ("crtc_id_ptr", ctypes.c_uint64),
        ("connector_id_ptr", ctypes.c_uint64),
        ("encoder_id_ptr", ctypes.c_uint64),
        ("count_fbs", ctypes.c_uint32),
        ("count_crtcs", ctypes.c_uint32),
        ("count_connectors", ctypes.c_uint32),
        ("count_encoders", ctypes.c_uint32),
        ("min_width", ctypes.c_uint32),
        ("max_width", ctypes.c_uint32),
        ("min_height", ctypes.c_uint32),
        ("max_height", ctypes.c_uint32),
    ]

class ModeInfo(ctypes.Structure):
    _fields_ = [
        ("clock", ctypes.c_uint32),
        ("hdisplay", ctypes.c_uint16), ("hsync_start", ctypes.c_uint16),
        ("hsync_end", ctypes.c_uint16), ("htotal", ctypes.c_uint16), ("hskew", ctypes.c_uint16),
        ("vdisplay", ctypes.c_uint16), ("vsync_start", ctypes.c_uint16),
        ("vsync_end", ctypes.c_uint16), ("vtotal", ctypes.c_uint16), ("vscan", ctypes.c_uint16),
        ("vrefresh", ctypes.c_uint32), ("flags", ctypes.c_uint32), ("type", ctypes.c_uint32),
        ("name", ctypes.c_char * 32),
    ]

class ModeCrtc(ctypes.Structure):
    _fields_ = [
        ("set_connectors_ptr", ctypes.c_uint64),
        ("count_connectors", ctypes.c_uint32),
        ("crtc_id", ctypes.c_uint32),
        ("fb_id", ctypes.c_uint32),
        ("x", ctypes.c_uint32), ("y", ctypes.c_uint32),
        ("gamma_size", ctypes.c_uint32), ("mode_valid", ctypes.c_uint32),
        ("mode", ModeInfo),
    ]

assert ctypes.sizeof(CardRes) == 64, ctypes.sizeof(CardRes)
assert ctypes.sizeof(ModeInfo) == 68, ctypes.sizeof(ModeInfo)
assert ctypes.sizeof(ModeCrtc) == 104, ctypes.sizeof(ModeCrtc)

fd = os.open("/dev/dri/card0", os.O_RDWR)
try:
    res = CardRes()
    fcntl.ioctl(fd, 0xC04064A0, res, True)
    print("counts fbs=%d crtcs=%d connectors=%d encoders=%d" % (res.count_fbs, res.count_crtcs, res.count_connectors, res.count_encoders))
    fbs = (ctypes.c_uint32 * max(res.count_fbs, 1))()
    crtcs = (ctypes.c_uint32 * max(res.count_crtcs, 1))()
    conns = (ctypes.c_uint32 * max(res.count_connectors, 1))()
    encs = (ctypes.c_uint32 * max(res.count_encoders, 1))()
    res2 = CardRes()
    res2.fb_id_ptr = ctypes.addressof(fbs)
    res2.crtc_id_ptr = ctypes.addressof(crtcs)
    res2.connector_id_ptr = ctypes.addressof(conns)
    res2.encoder_id_ptr = ctypes.addressof(encs)
    res2.count_fbs = res.count_fbs
    res2.count_crtcs = res.count_crtcs
    res2.count_connectors = res.count_connectors
    res2.count_encoders = res.count_encoders
    fcntl.ioctl(fd, 0xC04064A0, res2, True)
    print("fb ids:", [fbs[i] for i in range(res2.count_fbs)])
    print("crtc ids:", [crtcs[i] for i in range(res2.count_crtcs)])
    print("connector ids:", [conns[i] for i in range(res2.count_connectors)])
    print("encoder ids:", [encs[i] for i in range(res2.count_encoders)])
    for i in range(res2.count_crtcs):
        c = ModeCrtc()
        c.crtc_id = crtcs[i]
        try:
            fcntl.ioctl(fd, 0xC06864A1, c, True)
            name = bytes(c.mode.name).split(b"\0")[0].decode(errors="replace")
            print("crtc %d: fb_id=%d x=%d y=%d gamma=%d mode_valid=%d mode=%s %dx%d@%d clock=%d htotal=%d vtotal=%d" % (
                c.crtc_id, c.fb_id, c.x, c.y, c.gamma_size, c.mode_valid, name,
                c.mode.hdisplay, c.mode.vdisplay, c.mode.vrefresh, c.mode.clock,
                c.mode.htotal, c.mode.vtotal))
        except OSError as e:
            print("crtc", crtcs[i], "ioctl err", e)
finally:
    os.close(fd)
