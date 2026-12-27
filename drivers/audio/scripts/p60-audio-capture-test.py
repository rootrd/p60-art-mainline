#!/usr/bin/env python3
"""Capture VA DMIC0 for 3 s and report RMS/peak plus 1 kHz Goertzel magnitude."""
import ctypes
import math
import sys
import time

sys.stdout.reconfigure(line_buffering=True)


def goertzel(samples, fs, freq):
    n = len(samples)
    if n == 0:
        return 0.0
    k = int(0.5 + n * freq / fs)
    w = 2.0 * math.pi * k / n
    coeff = 2.0 * math.cos(w)
    s0 = s1 = s2 = 0.0
    for x in samples:
        s0 = x + coeff * s1 - s2
        s2 = s1
        s1 = s0
    power = s1 * s1 + s2 * s2 - coeff * s1 * s2
    return math.sqrt(max(0.0, power)) / n


def main():
    lib = ctypes.CDLL("libasound.so.2")
    V = ctypes.c_void_p
    lib.snd_pcm_open.argtypes = [ctypes.POINTER(V), ctypes.c_char_p, ctypes.c_int, ctypes.c_int]
    lib.snd_pcm_open.restype = ctypes.c_int
    lib.snd_pcm_set_params.argtypes = [V, ctypes.c_int, ctypes.c_int, ctypes.c_uint,
                                        ctypes.c_uint, ctypes.c_int, ctypes.c_uint]
    lib.snd_pcm_set_params.restype = ctypes.c_int
    lib.snd_pcm_start.argtypes = [V]
    lib.snd_pcm_start.restype = ctypes.c_int
    lib.snd_pcm_readi.argtypes = [V, ctypes.c_void_p, ctypes.c_ulong]
    lib.snd_pcm_readi.restype = ctypes.c_long
    lib.snd_pcm_drop.argtypes = [V]
    lib.snd_pcm_drop.restype = ctypes.c_int
    lib.snd_pcm_close.argtypes = [V]
    lib.snd_pcm_close.restype = ctypes.c_int
    lib.snd_pcm_wait.argtypes = [V, ctypes.c_int]
    lib.snd_pcm_wait.restype = ctypes.c_int

    pcm = V()
    rc = lib.snd_pcm_open(ctypes.byref(pcm), b"hw:0,2", 1, 0)
    print("OPEN_RC", rc)
    if rc < 0:
        return 1
    rc = lib.snd_pcm_set_params(pcm, 2, 3, 2, 48000, 0, 500000)
    print("SET_PARAMS_RC", rc)
    if rc < 0:
        lib.snd_pcm_close(pcm)
        return 2
    rc = lib.snd_pcm_start(pcm)
    print("START_RC", rc)

    frames = 960  # 20 ms
    chunks = 150  # 3 s
    buf = (ctypes.c_short * (frames * 2))()
    left = []
    right = []
    total = 0
    peak = 0
    for c in range(chunks):
        w = lib.snd_pcm_wait(pcm, 1000)
        if w <= 0:
            print("WAIT_TIMEOUT", c, w)
            break
        n = lib.snd_pcm_readi(pcm, ctypes.cast(buf, ctypes.c_void_p), frames)
        if n < 0:
            print("READ_ERR", c, n)
            break
        total += n
        for i in range(n):
            l = buf[2 * i]
            r = buf[2 * i + 1]
            left.append(l)
            right.append(r)
            peak = max(peak, abs(l), abs(r))
        if c % 25 == 24:
            l = left[-24000:]
            print("CHUNK", c + 1, "total", total, "left_rms", round(math.sqrt(sum(x*x for x in l)/len(l)), 1))
    print("TOTAL_FRAMES", total, "PEAK", peak)
    if left:
        # Remove mean for tone detection
        ml = sum(left) / len(left)
        l0 = [x - ml for x in left]
        mr = sum(right) / len(right)
        r0 = [x - mr for x in right]
        print("LEFT_RMS", round(math.sqrt(sum(x*x for x in l0)/len(l0)), 1),
              "RIGHT_RMS", round(math.sqrt(sum(x*x for x in r0)/len(r0)), 1))
        print("LEFT_1KHZ", round(goertzel(l0, 48000, 1000.0), 1),
              "RIGHT_1KHZ", round(goertzel(r0, 48000, 1000.0), 1))
    lib.snd_pcm_drop(pcm)
    lib.snd_pcm_close(pcm)
    print("CAPTURE_DONE")
    return 0


if __name__ == "__main__":
    sys.exit(main())
