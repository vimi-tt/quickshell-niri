#!/usr/bin/env python3
"""Observa downloads ativos em ~/Downloads usando inotify (sem polling quando ocioso)."""

import ctypes
import ctypes.util
import os
import select
import signal
import subprocess
import time

signal.signal(signal.SIGPIPE, signal.SIG_DFL)

EXTENSIONS = (".part", ".crdownload", ".aria2", ".tmp")
IN_CREATE = 0x00000100
IN_DELETE = 0x00000200
IN_MOVED_FROM = 0x00000040
IN_MOVED_TO = 0x00000080
IN_CLOSE_WRITE = 0x00000008
WATCH_MASK = IN_CREATE | IN_DELETE | IN_MOVED_FROM | IN_MOVED_TO | IN_CLOSE_WRITE


def get_downloads_dir():
    env_dir = os.environ.get("XDG_DOWNLOAD_DIR")
    if env_dir:
        return env_dir
    try:
        out = subprocess.check_output(["xdg-user-dir", "DOWNLOAD"], text=True).strip()
        if out:
            return out
    except Exception:
        pass
    return os.path.expanduser("~/Downloads")


def find_active_download(dl_dir):
    best = None
    try:
        with os.scandir(dl_dir) as it:
            for entry in it:
                if not entry.name.endswith(EXTENSIONS):
                    continue
                try:
                    if not entry.is_file():
                        continue
                    st = entry.stat()
                except OSError:
                    continue
                if best is None or st.st_mtime > best[0]:
                    best = (st.st_mtime, st.st_size, entry.name)
    except OSError:
        return None
    return best


def setup_inotify(dl_dir):
    libc_name = ctypes.util.find_library("c")
    if not libc_name:
        return None
    libc = ctypes.CDLL(libc_name, use_errno=True)
    fd = libc.inotify_init1(os.O_NONBLOCK)
    if fd < 0:
        return None
    wd = libc.inotify_add_watch(fd, os.fsencode(dl_dir), WATCH_MASK)
    if wd < 0:
        os.close(fd)
        return None
    return fd


def main():
    dl_dir = get_downloads_dir()
    while not os.path.isdir(dl_dir):
        print("none", flush=True)
        time.sleep(15)
        dl_dir = get_downloads_dir()

    ino_fd = setup_inotify(dl_dir)
    last_was_none = None

    while True:
        best = find_active_download(dl_dir)
        if best is not None:
            print(f"{best[0]}|{best[1]}|{best[2]}", flush=True)
            last_was_none = False
            timeout = 1.5
        else:
            if last_was_none is not True:
                print("none", flush=True)
                last_was_none = True
            timeout = None if ino_fd is not None else 10.0

        if ino_fd is not None:
            try:
                readable, _, _ = select.select([ino_fd], [], [], timeout)
                if readable:
                    os.read(ino_fd, 4096)
            except OSError:
                try:
                    os.close(ino_fd)
                except OSError:
                    pass
                ino_fd = setup_inotify(dl_dir)
        else:
            time.sleep(timeout)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
