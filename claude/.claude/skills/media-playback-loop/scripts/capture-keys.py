#!/usr/bin/env python3
"""Capture EV_KEY events from a Linux input device and show their cadence.

Usage: sudo python3 capture-keys.py /dev/input/event14 [seconds]

Run as root (or with read access to the event device). A media key firing with no
button press, at a regular interval, is the signature of a device spamming AVRCP.
"""

import select
import struct
import sys
import time
from collections import Counter

KEY_NAMES = {
    113: "KEY_MUTE",
    114: "KEY_VOLUMEDOWN",
    115: "KEY_VOLUMEUP",
    163: "KEY_NEXTSONG",
    164: "KEY_PLAYPAUSE",
    165: "KEY_PREVIOUSSONG",
    166: "KEY_STOPCD",
    201: "KEY_PLAYPAUSE",
}

EVENT_FORMAT = "llHHi"
EVENT_SIZE = struct.calcsize(EVENT_FORMAT)
EV_SYN = 0
EV_KEY = 1

KEY_RELEASE, KEY_PRESS, KEY_REPEAT = 0, 1, 2
KEY_STATE = {KEY_RELEASE: "up", KEY_PRESS: "down", KEY_REPEAT: "repeat"}


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__.strip(), file=sys.stderr)
        return 2

    device = sys.argv[1]
    seconds = float(sys.argv[2]) if len(sys.argv) > 2 else 10.0

    counts: Counter[str] = Counter()
    presses: list[float] = []
    start = time.monotonic()

    print(f"Reading {device} for {seconds:g}s...", flush=True)

    with open(device, "rb", buffering=0) as stream:
        while True:
            remaining = seconds - (time.monotonic() - start)
            if remaining <= 0:
                break

            ready, _, _ = select.select([stream], [], [], min(remaining, 0.5))
            if not ready:
                continue

            chunk = stream.read(EVENT_SIZE)
            if not chunk:
                break
            if len(chunk) < EVENT_SIZE:
                continue

            _sec, _usec, ev_type, code, value = struct.unpack(EVENT_FORMAT, chunk)
            if ev_type != EV_KEY or value == EV_SYN:
                continue

            elapsed = time.monotonic() - start
            name = KEY_NAMES.get(code, f"keycode={code}")
            print(f"{elapsed:6.2f}s  {name} {KEY_STATE.get(value, value)}", flush=True)

            if value == KEY_PRESS:
                counts[name] += 1
                presses.append(elapsed)

    print("\nCounts:")
    for name, count in counts.most_common():
        print(f"  {name}: {count}")

    if len(presses) >= 3:
        gaps = [b - a for a, b in zip(presses, presses[1:])]
        avg = sum(gaps) / len(gaps)
        spread = max(gaps) - min(gaps)
        print(f"\nInterval between presses: avg {avg:.2f}s, spread {spread:.2f}s")
        if spread < 0.5:
            print("Regular cadence: a device or timer is emitting on its own.")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
