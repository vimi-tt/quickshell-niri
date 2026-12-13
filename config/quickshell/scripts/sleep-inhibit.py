#!/usr/bin/env python3
"""Inhibidor de suspensão logind (PrepareForSleep) para bloquear antes de suspender."""

import os
import select
import signal
import sys

signal.signal(signal.SIGPIPE, signal.SIG_DFL)

try:
    import gi
    gi.require_version("Gio", "2.0")
    from gi.repository import Gio, GLib
except Exception as exc:
    print(f"error:gio_unavailable:{exc}", flush=True)
    sys.exit(1)


class SleepInhibitor:
    def __init__(self):
        self.bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
        self.fd = None
        self.acquire_inhibitor()
        self.bus.signal_subscribe(
            "org.freedesktop.login1",
            "org.freedesktop.login1.Manager",
            "PrepareForSleep",
            "/org/freedesktop/login1",
            None,
            Gio.DBusSignalFlags.NONE,
            self.on_prepare_for_sleep,
        )

    def acquire_inhibitor(self):
        if self.fd is not None:
            return
        try:
            res, fds = self.bus.call_with_unix_fd_list_sync(
                "org.freedesktop.login1",
                "/org/freedesktop/login1",
                "org.freedesktop.login1.Manager",
                "Inhibit",
                GLib.Variant(
                    "(ssss)",
                    ("sleep", "quickshell-niri", "Bloquear tela antes de suspender", "delay"),
                ),
                GLib.VariantType("(h)"),
                Gio.DBusCallFlags.NONE,
                -1,
                None,
                None,
            )
            handle = res.get_child_value(0).get_handle()
            self.fd = os.dup(fds.get(handle))
        except Exception as exc:
            print(f"warn:inhibit_failed:{exc}", flush=True)
            self.fd = None

    def release_inhibitor(self):
        if self.fd is not None:
            try:
                os.close(self.fd)
            except OSError:
                pass
            self.fd = None

    def wait_for_ready(self, timeout_sec=4.0):
        try:
            ready, _, _ = select.select([sys.stdin], [], [], timeout_sec)
            if ready:
                sys.stdin.readline()
        except Exception:
            pass

    def on_prepare_for_sleep(self, _conn, _sender, _path, _iface, _signal, params):
        going_to_sleep = bool(params.unpack()[0])
        if going_to_sleep:
            print("prepare_for_sleep", flush=True)
            self.wait_for_ready(timeout_sec=4.0)
            self.release_inhibitor()
        else:
            self.acquire_inhibitor()
            print("resumed", flush=True)


def main():
    SleepInhibitor()
    loop = GLib.MainLoop()
    loop.run()


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
