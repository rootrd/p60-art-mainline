#!/usr/bin/env python3
"""Bring hci0 up without libbluetooth/hciconfig."""
import fcntl
import os
import socket

AF_BLUETOOTH = 31
SOCK_RAW = 3
BTPROTO_HCI = 1
HCIDEVUP = 0x400448C9

s = socket.socket(AF_BLUETOOTH, SOCK_RAW, BTPROTO_HCI)
try:
    try:
        fcntl.ioctl(s.fileno(), HCIDEVUP, 0)
        print("hci0: HCIDEVUP ok")
    except OSError as e:
        if e.errno == 114:  # EALREADY
            print("hci0: already up")
        else:
            print(f"hci0: HCIDEVUP failed errno={e.errno} {os.strerror(e.errno)}")
            raise
finally:
    s.close()
