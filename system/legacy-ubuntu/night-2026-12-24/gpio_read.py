#!/usr/bin/env python3
import os, sys, fcntl, struct, ctypes
def iowr(nr, size):
    return (3 << 30) | (size << 16) | (0xB4 << 8) | nr
REQ=iowr(0x07, 592); GET=iowr(0x0E, 16)
def read_line(chip, offset, flags=4):
    fd=os.open(chip, os.O_RDWR)
    try:
        buf=bytearray(592)
        struct.pack_into('<I', buf, 0, offset)
        c=b'p60gpio\0'; buf[256:256+len(c)]=c
        struct.pack_into('<Q', buf, 288, flags) # config.flags
        struct.pack_into('<I', buf, 296, 0)     # num_attrs
        struct.pack_into('<I', buf, 560, 1)     # num_lines
        fcntl.ioctl(fd, REQ, buf, True)
        lfd=struct.unpack_from('<i', buf, 588)[0]
        try:
            v=bytearray(struct.pack('<QQ', 0, 1))
            fcntl.ioctl(lfd, GET, v, True)
            bits=struct.unpack_from('<Q', v, 0)[0]
            return bits & 1
        finally:
            os.close(lfd)
    finally:
        os.close(fd)
if __name__=='__main__':
    chip=sys.argv[1]
    for s in sys.argv[2:]:
        off=int(s)
        try: print(f'{chip} line {off}: {read_line(chip,off)}')
        except OSError as e: print(f'{chip} line {off}: ERR {e}')
