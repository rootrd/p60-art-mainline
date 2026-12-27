#!/usr/bin/env python3
"""Minimal ALSA control ioctl helper (no libasound dependency)."""
import fcntl
import os
import struct
import sys

CTL_PATH = "/dev/snd/controlC0"
IOCTL_INFO = 0xC1105511
IOCTL_READ = 0xC4C85512
IOCTL_WRITE = 0xC4C85513

SIZE_ID = 64
SIZE_INFO = 272
SIZE_VALUE = 1224
IFACE_MIXER = 2
TYPE_BOOLEAN = 1
TYPE_INTEGER = 2
TYPE_ENUMERATED = 3

# VA macro DEC0/DEC1 digital capture gain.  Raw 84 = 0 dB (stock ODM
# mixer_paths.xml value); 1 LSB = 1 dB (0..124 = -84..+40 dB).  Mainline
# bypasses the stock ACDB/smartpakit DSP chain, so recordings are quiet at
# 0 dB; raise the hardware gain instead (see P60_ART_AUDIO_DUAL_PA_2026-12-27.md).
CAPTURE_GAIN_RAW = 102  # +18 dB


def make_id(name, numid=0, iface=IFACE_MIXER, device=0, subdevice=0, index=0):
    b = bytearray(SIZE_ID)
    struct.pack_into("<Iiii", b, 0, numid, iface, device, subdevice)
    raw = name.encode("ascii")[:43]
    b[16:16 + len(raw)] = raw
    struct.pack_into("<I", b, 60, index)
    return b


def elem_info(fd, name):
    buf = bytearray(SIZE_INFO)
    buf[0:SIZE_ID] = make_id(name)
    fcntl.ioctl(fd, IOCTL_INFO, buf, True)
    typ = struct.unpack_from("<i", buf, 64)[0]
    count = struct.unpack_from("<I", buf, 72)[0]
    items = struct.unpack_from("<I", buf, 80)[0]
    cur_item = struct.unpack_from("<I", buf, 84)[0]
    return typ, count, items, cur_item, bytes(buf[0:SIZE_ID])


def elem_read(fd, idbytes, typ, count):
    buf = bytearray(SIZE_VALUE)
    buf[0:SIZE_ID] = idbytes
    fcntl.ioctl(fd, IOCTL_READ, buf, True)
    if typ == TYPE_ENUMERATED:
        return list(struct.unpack_from("<" + "I" * count, buf, 72))
    return list(struct.unpack_from("<" + "q" * count, buf, 72))


def elem_write(fd, idbytes, typ, values):
    buf = bytearray(SIZE_VALUE)
    buf[0:SIZE_ID] = idbytes
    if typ == TYPE_ENUMERATED:
        struct.pack_into("<" + "I" * len(values), buf, 72, *values)
    else:
        struct.pack_into("<" + "q" * len(values), buf, 72, *values)
    fcntl.ioctl(fd, IOCTL_WRITE, buf, True)


def enum_name(fd, name, item):
    buf = bytearray(SIZE_INFO)
    buf[0:SIZE_ID] = make_id(name)
    struct.pack_into("<I", buf, 84, item)
    fcntl.ioctl(fd, IOCTL_INFO, buf, True)
    return bytes(buf[88:88 + 64]).split(b"\0", 1)[0].decode("ascii", "replace")


def main():
    fd = os.open(CTL_PATH, os.O_RDWR)
    try:
        # Mixer switches required for stereo VA DMIC0/DMIC1 capture.
        for name in ("MultiMedia3 Mixer VA_CODEC_DMA_TX_0",
                     "VA_AIF1_CAP Mixer DEC0",
                     "VA_AIF1_CAP Mixer DEC1"):
            typ, count, items, cur_item, idb = elem_info(fd, name)
            old = elem_read(fd, idb, typ, count)
            new = [1] * count
            elem_write(fd, idb, typ, new)
            now = elem_read(fd, idb, typ, count)
            print(f"{name}: type={typ} count={count} old={old} new={now}")

        for name, want in (("VA DMIC MUX0", "DMIC0"), ("VA DMIC MUX1", "DMIC1")):
            typ, count, items, cur_item, idb = elem_info(fd, name)
            old = elem_read(fd, idb, typ, count)
            names = [enum_name(fd, name, i) for i in range(items)]
            print(f"{name}: type={typ} count={count} items={items} old={old} names={names}")
            if typ != TYPE_ENUMERATED or want not in names:
                continue
            item = names.index(want)
            elem_write(fd, idb, typ, [item] * count)
            now = elem_read(fd, idb, typ, count)
            print(f"{name}: new={now} ({want})")

        # Capture digital gain for both active decimators (DMIC0/DMIC1).
        for name in ("VA_DEC0 Volume", "VA_DEC1 Volume"):
            typ, count, items, cur_item, idb = elem_info(fd, name)
            if typ != TYPE_INTEGER:
                print(f"{name}: unexpected type={typ}, skipped")
                continue
            old = elem_read(fd, idb, typ, count)
            elem_write(fd, idb, typ, [CAPTURE_GAIN_RAW] * count)
            now = elem_read(fd, idb, typ, count)
            print(f"{name}: old={old} new={now} (raw {CAPTURE_GAIN_RAW}, "
                  f"{CAPTURE_GAIN_RAW - 84:+d} dB)")

        # Playback route: Senary MI2S (TFA9874) from MultiMedia1.
        name = "SENARY_MI2S_RX Audio Mixer MultiMedia1"
        typ, count, items, cur_item, idb = elem_info(fd, name)
        old = elem_read(fd, idb, typ, count)
        new = [1] * count
        elem_write(fd, idb, typ, new)
        now = elem_read(fd, idb, typ, count)
        print(f"{name}: type={typ} count={count} old={old} new={now}")
    finally:
        os.close(fd)


if __name__ == "__main__":
    main()
