pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Apps fixados padrão importados da sua configuração do Noctalia
    readonly property var defaultPinnedApps: [
        "app.zen_browser.zen",
        "discord",
        "io.winspace.Development",
        "dev.zed.Zed",
        "ai.opencode.desktop",
        "antigravity",
        "kitty",
        "limusic"
    ]

    property var pinnedApps: defaultPinnedApps.slice()
    property var iconIndex: ({})
    property var availableIconThemes: []
    property string activeIconTheme: "Hatter"
    property int iconIndexVersion: 0
    readonly property string homeDir: Quickshell.env("HOME") || "/home/vimi"
    readonly property string stateDir: Quickshell.env("XDG_STATE_HOME") || (homeDir + "/.local/state")
    readonly property string defaultConfigFile: (Quickshell.env("XDG_CONFIG_HOME") || (homeDir + "/.config")) + "/quickshell/dock-pinned.json"
    readonly property string configFile: stateDir + "/quickshell/dock-pinned.json"
    readonly property string iconScript: (Quickshell.env("XDG_CONFIG_HOME") || (homeDir + "/.config")) + "/quickshell/scripts/icon-index.py"

    Component.onCompleted: {
        loadPinned();
        loadIconIndex();
    }

    Connections {
        target: Settings
        function onAppIconThemeChanged() {
            root.loadIconIndex();
        }
        function onCustomAppIconsChanged() {
            root.iconIndexVersion++;
        }
    }

    function loadPinned() {
        if (!loadProc.running) loadProc.running = true;
    }

    function loadIconIndex() {
        if (iconIndexProc.running) iconIndexProc.running = false;
        iconIndexProc.command = ["python3", root.iconScript, Settings.appIconTheme || "auto"];
        iconIndexProc.running = true;
    }

    function openAppIconsFolder() {
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$HOME/.local/share/icons\" && xdg-open \"$HOME/.local/share/icons\""
        ]);
    }

    function openSystemFontsFolder() {
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$HOME/.config/quickshell/assets/fonts\" && xdg-open \"$HOME/.config/quickshell/assets/fonts\""
        ]);
    }

    property var _pickCallback: null

    function pickIconFile(title, cb) {
        if (pickProc.running) return;
        _pickCallback = cb;
        pickProc.command = [
            "zenity", "--file-selection",
            "--title=" + (title || "Selecionar ícone"),
            "--file-filter=Ícones (*.svg *.png *.jpg *.jpeg *.webp) | *.svg *.png *.jpg *.jpeg *.webp"
        ];
        pickProc.running = true;
    }

    Process {
        id: pickProc
        stdout: StdioCollector {
            onStreamFinished: {
                const chosen = (text || "").trim();
                const cb = root._pickCallback;
                root._pickCallback = null;
                if (chosen && typeof cb === "function") {
                    cb(chosen);
                }
            }
        }
    }

    function savePinned() {
        const json = JSON.stringify(pinnedApps, null, 2);
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$(dirname \"$2\")\" && printf '%s\\n' \"$1\" > \"$2\"",
            "_", json, configFile
        ]);
    }

    function isPinned(appId) {
        if (!appId) return false;
        return pinnedApps.some(p => matchesAppId(p, appId));
    }

    function pinApp(appId) {
        if (!appId || isPinned(appId)) return;
        const next = pinnedApps.slice();
        next.push(appId);
        pinnedApps = next;
        savePinned();
    }

    function unpinApp(appId) {
        if (!appId) return;
        const next = pinnedApps.filter(p => !matchesAppId(p, appId));
        if (next.length !== pinnedApps.length) {
            pinnedApps = next;
            savePinned();
        }
    }

    function togglePin(appId) {
        if (isPinned(appId)) unpinApp(appId);
        else pinApp(appId);
    }

    function canMovePinned(appId, delta) {
        if (!appId) return false;
        const idx = pinnedApps.findIndex(p => matchesAppId(p, appId));
        if (idx < 0) return false;
        const target = idx + delta;
        return target >= 0 && target < pinnedApps.length;
    }

    function movePinned(appId, delta) {
        if (!canMovePinned(appId, delta)) return;
        const idx = pinnedApps.findIndex(p => matchesAppId(p, appId));
        const next = pinnedApps.slice();
        const swap = next[idx + delta];
        next[idx + delta] = next[idx];
        next[idx] = swap;
        pinnedApps = next;
        savePinned();
    }

    Process {
        id: loadProc
        command: [
            "sh", "-c",
            "if [ -r \"$1\" ]; then cat \"$1\"; " +
            "elif [ -r \"$2\" ]; then mkdir -p \"$(dirname \"$1\")\" && cp \"$2\" \"$1\" 2>/dev/null || true; cat \"$2\"; " +
            "else echo ''; fi",
            "_", root.configFile, root.defaultConfigFile
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const parsed = JSON.parse(raw);
                    if (Array.isArray(parsed) && parsed.length > 0) {
                        root.pinnedApps = parsed.filter(x => typeof x === "string" && x.trim() !== "");
                    }
                } catch (e) {
                    // Mantém padrão se JSON inválido
                }
            }
        }
    }

    Process {
        id: iconIndexProc
        command: ["python3", root.iconScript, "auto"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const parsed = JSON.parse(raw);
                    if (parsed && typeof parsed === "object") {
                        if (parsed.icons && typeof parsed.icons === "object") {
                            root.iconIndex = parsed.icons;
                            if (Array.isArray(parsed.themes)) root.availableIconThemes = parsed.themes;
                            if (typeof parsed.active === "string") root.activeIconTheme = parsed.active;
                        } else {
                            root.iconIndex = parsed;
                        }
                        root.iconIndexVersion++;
                    }
                } catch (e) {
                    // Fallback silencioso
                }
            }
        }
    }

    function resolveEntry(appId) {
        if (!appId) return null;
        const direct = DesktopEntries.byId(appId) || DesktopEntries.heuristicLookup(appId);
        if (direct) return direct;

        const lower = appId.toLowerCase();
        const shortName = lower.split(".").pop();
        const all = DesktopEntries.applications.values || [];
        for (const entry of all) {
            const eid = (entry.id || "").toLowerCase();
            const ename = (entry.name || "").toLowerCase();
            const wm = (entry.startupClass || "").toLowerCase();
            if (eid === lower || wm === lower || eid.endsWith("." + shortName) || ename === shortName) {
                return entry;
            }
        }
        return null;
    }

    function resolveIconPath(iconName, appId) {
        // Cria dependência reativa para atualizar ícones assim que o índice ou overrides mudarem
        const _v = root.iconIndexVersion;
        const idx = root.iconIndex;
        const customMap = Settings.customAppIcons || ({});

        // 1. Verifica overrides customizados do usuário primeiro
        const customKeys = [];
        if (appId) {
            const lowId = String(appId).trim().toLowerCase();
            customKeys.push(lowId);
            if (lowId.indexOf(".") >= 0) customKeys.push(lowId.split(".").pop());
        }
        if (iconName) customKeys.push(String(iconName).trim().toLowerCase());
        for (let c = 0; c < customKeys.length; c++) {
            const ov = customMap[customKeys[c]];
            if (ov) return ov.startsWith("file://") ? ov : ("file://" + ov);
        }

        if (iconName) {
            if (iconName.startsWith("file://")) return iconName;
            if (iconName.startsWith("/")) return "file://" + iconName;
        }

        const candidates = [];
        function addCandidate(raw) {
            if (!raw) return;
            const low = String(raw).trim().toLowerCase().replace(/\.desktop$/, "");
            if (!low) return;
            if (candidates.indexOf(low) < 0) candidates.push(low);
            if (low.indexOf(".") >= 0) {
                const tail = low.split(".").pop();
                if (tail && candidates.indexOf(tail) < 0) candidates.push(tail);
            }
            if (low.endsWith("-symbolic")) {
                const base = low.slice(0, -9);
                if (base && candidates.indexOf(base) < 0) candidates.push(base);
            }
        }

        addCandidate(iconName);
        addCandidate(appId);

        if (idx) {
            for (let i = 0; i < candidates.length; i++) {
                const hit = idx[candidates[i]];
                if (hit) return "file://" + hit;
            }
            if (idx["application-x-executable"]) {
                return "file://" + idx["application-x-executable"];
            }
        }

        const fallbackName = iconName || (appId ? appId.split(".").pop().toLowerCase() : "application-x-executable");
        return Quickshell.iconPath(fallbackName, "application-x-executable");
    }

    function iconForEntry(entry) {
        if (!entry) return resolveIconPath("", "");
        return resolveIconPath(entry.icon || "", entry.id || "");
    }

    function iconFor(appId) {
        const entry = resolveEntry(appId);
        return resolveIconPath(entry ? (entry.icon || "") : "", appId || "");
    }

    function nameFor(appId) {
        const entry = resolveEntry(appId);
        if (entry && entry.name) return entry.name;
        if (!appId) return "App";
        const last = appId.split(".").pop();
        return last.charAt(0).toUpperCase() + last.slice(1);
    }

    function matchesAppId(pinnedId, windowAppId) {
        if (!pinnedId || !windowAppId) return false;
        const a = pinnedId.toLowerCase();
        const b = windowAppId.toLowerCase();
        if (a === b) return true;
        const shortA = a.split(".").pop();
        const shortB = b.split(".").pop();
        return shortA === shortB || a.endsWith("." + b) || b.endsWith("." + a);
    }

    function launch(appId) {
        const entry = resolveEntry(appId);
        if (entry) {
            entry.execute();
        } else {
            Quickshell.execDetached(["gtk-launch", appId]);
        }
    }
}
