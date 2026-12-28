#!/usr/bin/env python3
"""Read raw Linux hid-wiimote D-Pad evdev events and forward press/release lines to stdout."""

import os
import select
import struct
import sys

EV_KEY = 1
DPAD_CODES = (103, 105, 106, 108)
EVENT_STRUCT = struct.Struct("qqHHi")


def main() -> int:
    if len(sys.argv) < 2:
        return 2
    evdev_path = sys.argv[1]
    try:
        fd = os.open(evdev_path, os.O_RDONLY | os.O_NONBLOCK)
    except OSError:
        return 1

    print("READY", flush=True)
    buf = b""
    try:
        while os.getppid() > 1:
            readable, _, _ = select.select([fd], [], [], 0.25)
            if not readable:
                continue
            try:
                chunk = os.read(fd, EVENT_STRUCT.size * 32)
            except BlockingIOError:
                continue
            if not chunk:
                break
            buf += chunk
            while len(buf) >= EVENT_STRUCT.size:
                pkt = buf[:EVENT_STRUCT.size]
                buf = buf[EVENT_STRUCT.size:]
                _sec, _usec, ev_type, code, value = EVENT_STRUCT.unpack(pkt)
                if ev_type == EV_KEY and code in DPAD_CODES and value in (0, 1):
                    print(f"{code} {value}", flush=True)
    except (OSError, BrokenPipeError, KeyboardInterrupt):
        pass
    finally:
        try:
            os.close(fd)
        except OSError:
            pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
