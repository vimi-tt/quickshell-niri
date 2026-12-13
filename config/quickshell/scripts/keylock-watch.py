#!/usr/bin/env python3
import glob
import signal
import sys
import time

signal.signal(signal.SIGPIPE, signal.SIG_DFL)


def find_leds(suffix):
    return sorted(glob.glob(f"/sys/class/leds/*::{suffix}/brightness"))


def read_led_state(paths):
    if not paths:
        return None
    active = False
    missing = False
    for p in paths:
        try:
            with open(p, "r", encoding="ascii") as f:
                val = f.read().strip()
            if val and val != "0":
                active = True
        except OSError:
            missing = True
    return None if missing and not active else active


def main():
    caps_paths = find_leds("capslock")
    num_paths = find_leds("numlock")

    prev_caps = read_led_state(caps_paths)
    prev_num = read_led_state(num_paths)

    init_caps = 1 if prev_caps else 0
    init_num = 1 if prev_num else 0
    print(f"init:{init_caps}:{init_num}", flush=True)

    ticks = 0
    while True:
        time.sleep(0.20)
        ticks += 1
        if ticks >= 150 or not caps_paths or not num_paths:
            ticks = 0
            caps_paths = find_leds("capslock")
            num_paths = find_leds("numlock")

        caps = read_led_state(caps_paths)
        if caps is None and caps_paths:
            caps_paths = find_leds("capslock")
            caps = read_led_state(caps_paths)

        num = read_led_state(num_paths)
        if num is None and num_paths:
            num_paths = find_leds("numlock")
            num = read_led_state(num_paths)

        if caps is not None:
            if prev_caps is not None and caps != prev_caps:
                print(f"caps:{1 if caps else 0}", flush=True)
            prev_caps = caps

        if num is not None:
            if prev_num is not None and num != prev_num:
                print(f"num:{1 if num else 0}", flush=True)
            prev_num = num


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
