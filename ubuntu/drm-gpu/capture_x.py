#!/usr/bin/env python3
# Capture current X root window to PNG using libX11 XGetImage (no PIL needed).
import ctypes, struct, zlib, sys, os

W_DISP = os.environ.get("DISPLAY", ":0").encode()
x11 = ctypes.CDLL("libX11.so.6")
x11.XOpenDisplay.restype = ctypes.c_void_p
x11.XOpenDisplay.argtypes = [ctypes.c_char_p]
x11.XDefaultRootWindow.restype = ctypes.c_ulong
x11.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
x11.XGetImage.restype = ctypes.c_void_p
x11.XGetImage.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_int, ctypes.c_uint, ctypes.c_uint, ctypes.c_ulong, ctypes.c_int]
x11.XDisplayWidth.restype = ctypes.c_int
x11.XDisplayWidth.argtypes = [ctypes.c_void_p, ctypes.c_int]
x11.XDisplayHeight.restype = ctypes.c_int
x11.XDisplayHeight.argtypes = [ctypes.c_void_p, ctypes.c_int]

class XImage(ctypes.Structure):
    _fields_ = [
        ("width", ctypes.c_int), ("height", ctypes.c_int),
        ("xoffset", ctypes.c_int), ("format", ctypes.c_int),
        ("data", ctypes.c_void_p),
        ("byte_order", ctypes.c_int), ("bitmap_unit", ctypes.c_int),
        ("bitmap_bit_order", ctypes.c_int), ("bitmap_pad", ctypes.c_int),
        ("depth", ctypes.c_int), ("bytes_per_line", ctypes.c_int),
        ("bits_per_pixel", ctypes.c_int),
        ("red_mask", ctypes.c_ulong), ("green_mask", ctypes.c_ulong),
        ("blue_mask", ctypes.c_ulong),
    ]

dpy = x11.XOpenDisplay(W_DISP)
if not dpy:
    print("XOpenDisplay failed", file=sys.stderr); sys.exit(1)
root = x11.XDefaultRootWindow(dpy)
sw = x11.XDisplayWidth(dpy, 0)
sh = x11.XDisplayHeight(dpy, 0)
imgp = x11.XGetImage(dpy, root, 0, 0, sw, sh, ctypes.c_ulong(-1).value, 2)
if not imgp:
    print("XGetImage failed", file=sys.stderr); sys.exit(2)
img = ctypes.cast(imgp, ctypes.POINTER(XImage)).contents
w, h = img.width, img.height
bpl, bpp = img.bytes_per_line, img.bits_per_pixel
print(f"capture {w}x{h} bpp={bpp} bpl={bpl} data={hex(img.data or 0)}")
raw = ctypes.string_at(img.data, bpl * h)
# XGetPixel masks: red 0xff0000, green 0xff00, blue 0xff => little-endian memory BGRA
rows = []
for y in range(h):
    off = y * bpl
    row = raw[off:off + w * 4]
    rgb = bytearray(w * 3)
    rgb[0::3] = row[2::4]
    rgb[1::3] = row[1::4]
    rgb[2::3] = row[0::4]
    rows.append(b"\x00" + bytes(rgb))
png = b"\x89PNG\r\n\x1a\n"
def chunk(t, d):
    return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
png += chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
png += chunk(b"IDAT", zlib.compress(b"".join(rows), 6))
png += chunk(b"IEND", b"")
out = sys.argv[1] if len(sys.argv) > 1 else "/root/p60displaytry/screen.png"
open(out, "wb").write(png)
print("wrote", out, len(png))
