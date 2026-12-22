#!/usr/bin/env python3
"""Capture VA DMIC and find dominant frequency during concurrent playback."""
import ctypes, math, sys

sys.stdout.reconfigure(line_buffering=True)

def goertzel(samples, fs, freq):
    n = len(samples)
    k = int(0.5 + n * freq / fs)
    w = 2.0 * math.pi * k / n
    coeff = 2.0 * math.cos(w)
    s0 = s1 = s2 = 0.0
    for x in samples:
        s0 = x + coeff * s1 - s2
        s2 = s1
        s1 = s0
    return math.sqrt(max(0.0, s1*s1 + s2*s2 - coeff*s1*s2)) / n

def main():
    lib = ctypes.CDLL("libasound.so.2")
    V = ctypes.c_void_p
    lib.snd_pcm_open.argtypes = [ctypes.POINTER(V), ctypes.c_char_p, ctypes.c_int, ctypes.c_int]
    lib.snd_pcm_set_params.argtypes = [V, ctypes.c_int, ctypes.c_int, ctypes.c_uint, ctypes.c_uint, ctypes.c_int, ctypes.c_uint]
    lib.snd_pcm_start.argtypes = [V]
    lib.snd_pcm_readi.argtypes = [V, ctypes.c_void_p, ctypes.c_ulong]
    lib.snd_pcm_readi.restype = ctypes.c_long
    lib.snd_pcm_wait.argtypes = [V, ctypes.c_int]
    lib.snd_pcm_drop.argtypes = [V]
    lib.snd_pcm_close.argtypes = [V]
    pcm = V()
    rc = lib.snd_pcm_open(ctypes.byref(pcm), b"hw:0,2", 1, 0)
    print("OPEN_RC", rc)
    rc = lib.snd_pcm_set_params(pcm, 2, 3, 2, 48000, 0, 500000)
    print("SET_PARAMS_RC", rc)
    lib.snd_pcm_start(pcm)
    frames = 960
    chunks = 150
    buf = (ctypes.c_short * (frames * 2))()
    left = []
    for c in range(chunks):
        if lib.snd_pcm_wait(pcm, 1000) <= 0:
            break
        n = lib.snd_pcm_readi(pcm, ctypes.cast(buf, ctypes.c_void_p), frames)
        if n < 0:
            print("READ_ERR", c, n)
            break
        for i in range(n):
            left.append(buf[2*i])
    lib.snd_pcm_drop(pcm)
    lib.snd_pcm_close(pcm)
    print("FRAMES", len(left))
    if len(left) < 96000:
        return
    seg = left[24000:24000+65536]  # 0.5s .. 1.86s
    mean = sum(seg)/len(seg)
    seg = [x-mean for x in seg]
    rms = math.sqrt(sum(x*x for x in seg)/len(seg))
    print("SEG_RMS", round(rms, 1), "PEAK", max(abs(x) for x in seg))
    peaks = []
    for f in range(50, 4001, 25):
        m = goertzel(seg, 48000.0, float(f))
        peaks.append((m, f))
    peaks.sort(reverse=True)
    print("TOP", [(round(m,1), f) for m, f in peaks[:10]])
    return 0

if __name__ == "__main__":
    sys.exit(main())
