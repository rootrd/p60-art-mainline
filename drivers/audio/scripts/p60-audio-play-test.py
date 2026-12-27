#!/usr/bin/env python3
"""P60 audio playback test: route MultiMedia1 -> SENARY_MI2S_RX and play 1 kHz tone."""
import ctypes
import fcntl
import math
import os
import struct
import sys
import time

sys.stdout.reconfigure(line_buffering=True)

CTL_PATH = "/dev/snd/controlC0"
IOCTL_INFO = 0xC1105511
IOCTL_READ = 0xC4C85512
IOCTL_WRITE = 0xC4C85513
SIZE_ID = 64
SIZE_INFO = 272
SIZE_VALUE = 1224


def make_id(name, iface=2, index=0):
    b = bytearray(SIZE_ID)
    struct.pack_into("<Iiii", b, 0, 0, iface, 0, 0)
    raw = name.encode("ascii")[:43]
    b[16:16 + len(raw)] = raw
    struct.pack_into("<I", b, 60, index)
    return b


def set_mixer(name, values):
    fd = os.open(CTL_PATH, os.O_RDWR)
    try:
        info = bytearray(SIZE_INFO)
        info[0:SIZE_ID] = make_id(name)
        fcntl.ioctl(fd, IOCTL_INFO, info, True)
        typ = struct.unpack_from("<i", info, 64)[0]
        count = struct.unpack_from("<I", info, 72)[0]
        if len(values) != count:
            values = (values + [values[0]] * count)[:count]
        buf = bytearray(SIZE_VALUE)
        buf[0:SIZE_ID] = bytes(info[0:SIZE_ID])
        if typ == 3:
            struct.pack_into("<" + "I" * count, buf, 72, *values)
        else:
            struct.pack_into("<" + "q" * count, buf, 72, *values)
        fcntl.ioctl(fd, IOCTL_WRITE, buf, True)
        rd = bytearray(SIZE_VALUE)
        rd[0:SIZE_ID] = bytes(info[0:SIZE_ID])
        fcntl.ioctl(fd, IOCTL_READ, rd, True)
        if typ == 3:
            got = list(struct.unpack_from("<" + "I" * count, rd, 72))
        else:
            got = list(struct.unpack_from("<" + "q" * count, rd, 72))
        print("MIXER", name, "type", typ, "count", count, "->", got)
    finally:
        os.close(fd)


def main():
    lib = ctypes.CDLL("libasound.so.2")
    V = ctypes.c_void_p
    lib.snd_pcm_open.argtypes = [ctypes.POINTER(V), ctypes.c_char_p, ctypes.c_int, ctypes.c_int]
    lib.snd_pcm_open.restype = ctypes.c_int
    lib.snd_pcm_set_params.argtypes = [V, ctypes.c_int, ctypes.c_int, ctypes.c_uint,
                                        ctypes.c_uint, ctypes.c_int, ctypes.c_uint]
    lib.snd_pcm_set_params.restype = ctypes.c_int
    lib.snd_pcm_writei.argtypes = [V, ctypes.c_void_p, ctypes.c_ulong]
    lib.snd_pcm_writei.restype = ctypes.c_long
    lib.snd_pcm_recover.argtypes = [V, ctypes.c_int, ctypes.c_int]
    lib.snd_pcm_recover.restype = ctypes.c_int
    lib.snd_pcm_drain.argtypes = [V]
    lib.snd_pcm_drain.restype = ctypes.c_int
    lib.snd_pcm_drop.argtypes = [V]
    lib.snd_pcm_drop.restype = ctypes.c_int
    lib.snd_pcm_close.argtypes = [V]
    lib.snd_pcm_close.restype = ctypes.c_int

    set_mixer("SENARY_MI2S_RX Audio Mixer MultiMedia1", [1, 1])
    pcm = V()
    rc = lib.snd_pcm_open(ctypes.byref(pcm), b"hw:0,0", 0, 0)
    print("OPEN_RC", rc)
    if rc < 0:
        return 1
    # S16_LE=2, RW_INTERLEAVED=3, 2ch, 48000, soft_resample=0, latency=200000us
    rc = lib.snd_pcm_set_params(pcm, 2, 3, 2, 48000, 0, 200000)
    print("SET_PARAMS_RC", rc)
    if rc < 0:
        lib.snd_pcm_close(pcm)
        return 2

    frames = 480  # 10 ms
    periods = 200  # 2 seconds
    buf = (ctypes.c_short * (frames * 2))()
    total = 0
    t0 = time.monotonic()
    for p in range(periods):
        for i in range(frames):
            # 1 kHz stereo sine, amplitude 12000
            v = int(12000 * math.sin(2 * math.pi * 1000.0 * (p * frames + i) / 48000.0))
            buf[2 * i] = v
            buf[2 * i + 1] = v
        n = lib.snd_pcm_writei(pcm, ctypes.cast(buf, ctypes.c_void_p), frames)
        if n < 0:
            print("WRITE_ERR", p, n)
            r = lib.snd_pcm_recover(pcm, n, 1)
            print("RECOVER", r)
            if r < 0:
                break
            n = lib.snd_pcm_writei(pcm, ctypes.cast(buf, ctypes.c_void_p), frames)
            if n < 0:
                break
        total += n
    dt = time.monotonic() - t0
    print("PLAYED_FRAMES", total, "ELAPSED", round(dt, 3))
    rc = lib.snd_pcm_drain(pcm)
    print("DRAIN_RC", rc)
    rc = lib.snd_pcm_drop(pcm)
    print("DROP_RC", rc)
    rc = lib.snd_pcm_close(pcm)
    print("CLOSE_RC", rc)
    return 0


if __name__ == "__main__":
    sys.exit(main())
