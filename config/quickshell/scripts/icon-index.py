#!/usr/bin/env python3
import json
import os
import re
import sys

home = os.path.expanduser("~")
requested = sys.argv[1].strip() if len(sys.argv) > 1 else ""
theme = "" if requested in ("", "auto") else requested

if not theme:
    for cfg, pat in [
        (os.path.join(home, ".config/qt6ct/qt6ct.conf"), r"^\s*icon_theme\s*=\s*(.+)$"),
        (os.path.join(home, ".config/gtk-3.0/settings.ini"), r"^\s*gtk-icon-theme-name\s*=\s*(.+)$"),
        (os.path.join(home, ".config/gtk-4.0/settings.ini"), r"^\s*gtk-icon-theme-name\s*=\s*(.+)$"),
    ]:
        if os.path.isfile(cfg):
            try:
                with open(cfg, "r", errors="ignore") as f:
                    for line in f:
                        m = re.match(pat, line)
                        if m and m.group(1).strip():
                            theme = m.group(1).strip()
                            break
            except OSError:
                pass
        if theme:
            break

roots = [
    os.path.join(home, ".local/share/icons"),
    os.path.join(home, ".icons"),
    os.path.join(home, ".local/share/flatpak/exports/share/icons"),
    "/var/lib/flatpak/exports/share/icons",
    "/usr/share/icons",
]

# Descobre todos os temas de ícones instalados
found_themes = []
for r in roots:
    if not os.path.isdir(r):
        continue
    try:
        for entry in sorted(os.listdir(r)):
            if entry in ("default", "locolor", "vendor") or entry.startswith("."):
                continue
            p = os.path.join(r, entry)
            if os.path.isdir(p) and os.path.isfile(os.path.join(p, "index.theme")):
                if entry not in found_themes:
                    found_themes.append(entry)
    except OSError:
        pass

themes = []
for th in [theme, "Hatter", "Papirus-Dark", "Papirus", "Adwaita", "hicolor"]:
    if th and th not in themes:
        themes.append(th)

subdirs = [
    "scalable/apps",
    "scalable/mimetypes",
    "scalable/places",
    "scalable/devices",
    "scalable/status",
    "scalable/actions",
    "scalable/legacy",
    "64x64/apps",
    "48x48/apps",
    "128x128/apps",
    "256x256/apps",
    "512x512/apps",
    "32x32/apps",
    "24x24/panel",
    "22x22/panel",
    "16x16/panel",
    "scalable/panel",
    "48x48/status",
    "24x24/status",
    "22x22/status",
    "16x16/status",
    "48x48/actions",
    "24x24/actions",
    "64x64/mimetypes",
    "48x48/mimetypes",
    "48x48/places",
    "48x48/devices",
    "48x48/categories",
    "apps/scalable",
    "apps/64",
    "apps/48",
]

index = {}

has_qsvg = any(
    os.path.isfile(p)
    for p in (
        "/usr/lib/x86_64-linux-gnu/qt6/plugins/imageformats/libqsvg.so",
        "/usr/lib/qt6/plugins/imageformats/libqsvg.so",
        "/usr/lib64/qt6/plugins/imageformats/libqsvg.so",
    )
)


def scan_dir(d):
    if not os.path.isdir(d):
        return
    try:
        entries = os.listdir(d)
    except OSError:
        return
    if has_qsvg:
        entries.sort(key=lambda x: (0 if x.endswith(".svg") else 1 if x.endswith(".png") else 2, x))
    else:
        entries.sort(key=lambda x: (0 if x.endswith(".png") else 1 if x.endswith(".xpm") else 2, x))
    for name in entries:
        low = name.lower()
        if has_qsvg:
            if not (low.endswith(".svg") or low.endswith(".png") or low.endswith(".xpm")):
                continue
        else:
            if not (low.endswith(".png") or low.endswith(".xpm")):
                continue
        stem = os.path.splitext(low)[0]
        if stem not in index:
            index[stem] = os.path.join(d, name)


for th in themes:
    for r in roots:
        base = os.path.join(r, th)
        if not os.path.isdir(base):
            continue
        for sd in subdirs:
            scan_dir(os.path.join(base, sd))

scan_dir("/usr/share/pixmaps")
print(json.dumps({
    "active": theme or "Hatter",
    "themes": found_themes,
    "icons": index,
}, ensure_ascii=False))
