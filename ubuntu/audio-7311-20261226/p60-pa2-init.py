#!/usr/bin/env python3
"""P60 Art second (bottom) TFA9874 Smart PA init.

The P60 Art has two TFA9874 PAs on i2c-1:
  * 0x34 (ADS pins 00): top speaker, TDM slot 0 / left channel
  * 0x35 (ADS1 high)  : bottom speaker, TDM slot 1 / right channel

The generic tfa987x driver only instantiates 0x34 (from the p60audioout
overlay) and programs it with the tfa9874_0 ("POWER_ON_L", slot 0)
register set.  This script instantiates the second TFA9874 at 0x35 via
sysfs (the driver probes it and applies the L register set) and then
switches it to the stock tfa9874_1 ("POWER_ON_R", slot 1) configuration:
DCDC values, TDM_CFG6/7 slot selection and POWER_ON_R.  The chip
auto-enables its amplifier when the I2S clocks start and powers down
when they stop, so no further userspace action is needed per stream.
"""
import fcntl
import os
import subprocess
import sys
import time

I2C_DEV = "/dev/i2c-1"
ADDR = 0x35
SYSFS_DIR = "/sys/bus/i2c/devices/1-0035"
NEW_DEV = "/sys/bus/i2c/devices/i2c-1/new_device"
I2C_SLAVE = 0x0703
I2C_SLAVE_FORCE = 0x0706

# tfa9874_1_configs.xml: INIT_CHIP differences vs channel 0
INIT_R = [
    (0x70, 0x87e0),  # DCDC_CTRL0 (boost)
    (0x74, 0x5098),  # DCDC_CTRL4
    (0x75, 0x8d28),  # DCDC_CTRL5
    (0x26, 0x1001),  # TDM_CFG6: SPKS=1 (slot 1), CSS=1, DCS=1
    (0x27, 0x0000),  # TDM_CFG7
]
# POWER_ON_R
POWER_ON_R = [
    (0x61, 0x03c0, 0x0100),  # gain 17 dB
    (0x02, 0x0010, 0x0000),  # clear SYS_CTRL2 bit4 (channel 1)
    (0x22, 0x0600, 0x0400),  # TDM_CFG2
    (0x00, 0x0001, 0x0000),  # PWDN = 0
    (0x00, 0x0008, 0x0008),  # AMPE = 1
    (0x00, 0x0010, 0x0010),  # DCDC = 1
    (0x01, 0x0014, 0x0014),
    (0x48, 0xffff, 0x001d),  # enable interrupts
]


def _wait_driver(timeout=5.0):
    t0 = time.monotonic()
    while time.monotonic() - t0 < timeout:
        if os.path.exists(os.path.join(SYSFS_DIR, "driver")):
            return True
        time.sleep(0.1)
    return False


def pulse_gpio11_low():
    """Wake/reset-release the second TFA9874.

    At cold boot GPIO11 (TLMM line 11, stock DTBO smartpa@35 hw_reset)
    floats low but the PA at 0x35 does not ACK I2C until the line is
    actively driven low.  A short output-low pulse releases it and the
    chip stays responsive after the line is released; driving it high
    puts the chip back into reset.  Use libgpiod's gpioset (v2 holds the
    line until the process exits).
    """
    try:
        p = subprocess.Popen(["gpioset", "--chip", "gpiochip0", "11=0"],
                             stdout=subprocess.DEVNULL,
                             stderr=subprocess.DEVNULL)
    except OSError as e:
        print(f"pa2: gpioset unavailable: {e}")
        return False
    time.sleep(0.1)
    p.terminate()
    try:
        p.wait(timeout=1)
    except subprocess.TimeoutExpired:
        p.kill()
        p.wait()
    time.sleep(0.05)
    return True


def ensure_device():
    pulse_gpio11_low()
    if not os.path.exists(SYSFS_DIR):
        with open(NEW_DEV, "w") as f:
            f.write("tfa9874 0x35\n")
    if not _wait_driver():
        # Device exists but no driver bound yet: try explicit bind.
        try:
            with open("/sys/bus/i2c/drivers/tfa987x/bind", "w") as f:
                f.write("1-0035\n")
        except OSError:
            pass
        if not _wait_driver():
            raise SystemExit("pa2: 1-0035 driver not bound")


def open_slave():
    fd = os.open(I2C_DEV, os.O_RDWR)
    try:
        fcntl.ioctl(fd, I2C_SLAVE, ADDR)
    except OSError:
        fcntl.ioctl(fd, I2C_SLAVE_FORCE, ADDR)
    return fd


def rd(fd, reg):
    os.write(fd, bytes([reg & 0xff]))
    return int.from_bytes(os.read(fd, 2), "big")


def wr(fd, reg, val):
    os.write(fd, bytes([reg & 0xff, (val >> 8) & 0xff, val & 0xff]))


def rmw(fd, reg, mask, val):
    cur = rd(fd, reg)
    new = (cur & ~mask) | (val & mask)
    if new != cur:
        wr(fd, reg, new)
    return new


def main():
    ensure_device()
    fd = open_slave()
    try:
        rev = None
        last_err = None
        for _ in range(25):
            try:
                rev = rd(fd, 0x03)
                break
            except OSError as e:
                last_err = e
                time.sleep(0.1)
        if rev is None:
            raise SystemExit(f"pa2: cannot read revision at 0x35: {last_err}")
        if rev != 0x0c74:
            raise SystemExit(f"pa2: unexpected revision 0x{rev:04x} at 0x35")
        for reg, val in INIT_R:
            wr(fd, reg, val)
        for reg, mask, val in POWER_ON_R:
            rmw(fd, reg, mask, val)
        checks = {0x03: 0x0c74, 0x26: 0x1001, 0x27: 0x0000,
                  0x70: 0x87e0, 0x74: 0x5098, 0x75: 0x8d28}
        bad = []
        for reg, want in checks.items():
            got = rd(fd, reg)
            if (got & 0xffff) != want:
                bad.append((reg, got, want))
        if (rd(fd, 0x61) & 0x03c0) != 0x0100:
            bad.append((0x61, rd(fd, 0x61), 0x0100))
        if rd(fd, 0x02) & 0x0010:
            bad.append((0x02, rd(fd, 0x02), 0x0000))
        print("pa2: 0x35 rev=0x%04x regs=%s" % (
            rev,
            " ".join("%02x=%04x" % (r, rd(fd, r)) for r in
                     (0x00, 0x02, 0x26, 0x27, 0x61, 0x70, 0x74, 0x75))))
        if bad:
            for reg, got, want in bad:
                print("pa2: MISMATCH reg 0x%02x got 0x%04x want 0x%04x" %
                      (reg, got, want))
            return 1
    finally:
        os.close(fd)
    return 0


if __name__ == "__main__":
    sys.exit(main())
