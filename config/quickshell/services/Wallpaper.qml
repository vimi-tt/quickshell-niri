pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/vimi"
    readonly property string stateFile: homeDir + "/.config/quickshell/wallpaper.json"
    readonly property var presetFolders: [
        { label: "Wallpapers", path: homeDir + "/Imagens/wallpaper" },
        { label: "Imagens",    path: homeDir + "/Imagens" }
    ]

    property string currentPath: ""
    property string folder: homeDir + "/Imagens/wallpaper"
    property string scheme: "scheme-tonal-spot"
    property bool autoMatugen: true
    property var wallpapers: []
    property bool scanning: false
    property bool generatingColors: false
    property string lastError: ""

    readonly property var schemes: [
        { id: "scheme-tonal-spot",  label: "Tonal Spot" },
        { id: "scheme-vibrant",     label: "Vibrant" },
        { id: "scheme-expressive",  label: "Expressive" },
        { id: "scheme-fidelity",    label: "Fidelity" },
        { id: "scheme-neutral",     label: "Neutral" },
        { id: "scheme-monochrome",  label: "Mono" }
    ]

    Component.onCompleted: {
        loadState();
        refreshList();
    }

    function loadState() {
        if (!loadStateProc.running) loadStateProc.running = true;
    }

    function saveState() {
        const data = {
            currentPath: currentPath,
            folder: folder,
            scheme: scheme,
            autoMatugen: autoMatugen
        };
        Quickshell.execDetached([
            "sh", "-c",
            "printf '%s\\n' \"$1\" > \"$2\"",
            "_", JSON.stringify(data, null, 2), stateFile
        ]);
    }

    function setFolder(nextFolder) {
        if (!nextFolder || folder === nextFolder) return;
        folder = nextFolder;
        saveState();
        refreshList();
    }

    function setScheme(nextScheme) {
        if (!nextScheme || scheme === nextScheme) return;
        scheme = nextScheme;
        saveState();
        if (currentPath !== "") {
            generateColors(currentPath);
        }
    }

    function setAutoMatugen(enabled) {
        autoMatugen = !!enabled;
        saveState();
        if (autoMatugen && currentPath !== "") {
            generateColors(currentPath);
        }
    }

    function refreshList() {
        if (scanProc.running) return;
        scanning = true;
        scanProc.command = [
            "python3", "-c",
            "import os, json, sys\n" +
            "d = sys.argv[1]\n" +
            "exts = ('.jpg', '.jpeg', '.png', '.webp')\n" +
            "out = []\n" +
            "if os.path.isdir(d):\n" +
            "  for name in os.listdir(d):\n" +
            "    p = os.path.join(d, name)\n" +
            "    low = name.lower()\n" +
            "    if os.path.isfile(p) and low.endswith(exts) and not low.startswith('screenshot_'):\n" +
            "      try: mt = os.path.getmtime(p)\n" +
            "      except OSError: mt = 0\n" +
            "      out.append({'path': p, 'name': os.path.splitext(name)[0], 'mtime': mt})\n" +
            "out.sort(key=lambda x: x['mtime'], reverse=True)\n" +
            "print(json.dumps(out, ensure_ascii=False))\n",
            root.folder
        ];
        scanProc.running = true;
    }

    function setWallpaper(path) {
        if (!path) return;
        currentPath = path;
        lastError = "";
        saveState();
        if (autoMatugen) {
            generateColors(path);
        }
    }

    function randomWallpaper() {
        const list = wallpapers || [];
        if (list.length === 0) return;
        if (list.length === 1) {
            setWallpaper(list[0].path);
            return;
        }
        const candidates = list.filter(w => w.path !== currentPath);
        const pick = candidates[Math.floor(Math.random() * candidates.length)];
        if (pick) setWallpaper(pick.path);
    }

    function generateColors(path) {
        if (!path) return;
        if (matugenProc.running) {
            matugenProc.running = false;
        }
        generatingColors = true;
        lastError = "";
        matugenProc.command = [
            "matugen", "image", path,
            "-m", "dark",
            "-t", root.scheme,
            "--source-color-index", "0",
            "--json", "hex",
            "--dry-run"
        ];
        matugenProc.running = true;
    }

    Process {
        id: loadStateProc
        command: ["sh", "-c", "[ -r \"$1\" ] && cat \"$1\" || echo ''", "_", root.stateFile]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const parsed = JSON.parse(raw);
                    if (parsed.folder && typeof parsed.folder === "string") root.folder = parsed.folder;
                    if (parsed.scheme && typeof parsed.scheme === "string") root.scheme = parsed.scheme;
                    if (typeof parsed.autoMatugen === "boolean") root.autoMatugen = parsed.autoMatugen;
                    if (parsed.currentPath && typeof parsed.currentPath === "string") root.currentPath = parsed.currentPath;
                    root.refreshList();
                } catch (e) {
                    // Mantém padrões
                }
            }
        }
    }

    Process {
        id: scanProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.scanning = false;
                const raw = (text || "").trim();
                if (!raw) {
                    root.wallpapers = [];
                    return;
                }
                try {
                    const parsed = JSON.parse(raw);
                    if (Array.isArray(parsed)) {
                        root.wallpapers = parsed;
                    }
                } catch (e) {
                    root.wallpapers = [];
                }
            }
        }
    }

    Process {
        id: matugenProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.generatingColors = false;
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const parsed = JSON.parse(raw);
                    if (parsed && parsed.colors) {
                        Colors.applyMatugenColors(parsed.colors, true);
                    }
                } catch (e) {
                    root.lastError = "Falha ao processar paleta do Matugen";
                }
            }
        }
    }
}
