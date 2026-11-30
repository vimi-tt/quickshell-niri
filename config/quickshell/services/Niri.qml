pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var workspaces: []
    property var windows: []
    property var focusedWindow: null
    property int activeWorkspaceId: -1
    property int activeWorkspaceIndex: 1
    property string focusedOutput: ""
    property bool overviewOpen: false

    readonly property bool hasWindowsOnActiveWorkspace: {
        if (activeWorkspaceId < 0) return windows.length > 0;
        return windows.some(w => w.workspace_id === activeWorkspaceId);
    }

    // Lista de app_ids conhecidos de jogos/emuladores (para ocultar dock/ilha mesmo em modo janela/borderless)
    readonly property var _knownGameAppIds: ({
        "gamescope": true,
        "retroarch": true,
        "dolphin-emu": true,
        "pcsx2": true,
        "pcsx2-qt": true,
        "rpcs3": true,
        "ryujinx": true,
        "yuzu": true,
        "suyu": true,
        "cemu": true,
        "ppsspp": true,
        "ppssppsdl": true,
        "duckstation": true,
        "duckstation-qt": true,
        "citra": true,
        "azahar": true,
        "melonds": true,
        "mgba": true,
        "mgba-qt": true,
        "flycast": true,
        "xemu": true,
        "xenia": true,
        "shadps4": true,
        "mednafen": true,
        "snes9x-gtk": true,
        "stardew valley": true,
        "stardewvalley": true,
        "stardewmoddingapi": true,
        "cs2": true,
        "dota2": true,
        "hl2_linux": true,
        "tf_linux64": true,
        "factorio": true,
        "terraria": true,
        "celeste": true,
        "hollow_knight": true,
        "deadcells": true,
        "hades": true,
        "balatro": true,
        "undertale": true,
        "deltarune": true,
        "osu!": true,
        "veloren": true,
        "veloren-voxygen": true,
        "supertuxkart": true,
        "xonotic": true,
        "0ad": true,
        "wesnoth": true,
        "openttd": true,
        "rimworld": true,
        "projectzomboid": true,
        "valheim": true,
        "vintagestory": true,
        "vintage story": true,
        "org.vinegarhq.sober": true,
        "sober": true,
        "net.minetest.minetest": true,
        "luanti": true
    })

    // Detecta se uma janela está em tela cheia real (sem confundir janelas maximizadas com fullscreen)
    function isFullscreenWindow(win, screenWidth, screenHeight) {
        if (!win) return false;
        if (win.is_fullscreen === true) return true;
        if (win.sizing_mode === 2 || win.sizing_mode === "Fullscreen") return true;
        return false;
    }

    // Detecta janelas de jogos (Steam/Proton, Wine, Gamescope, Minecraft, Stardew, emuladores, etc.)
    function isGameWindow(win) {
        if (!win) return false;
        const appId = String(win.app_id || "").trim().toLowerCase();
        if (!appId) return false;

        if (_knownGameAppIds[appId]) return true;
        if (appId.startsWith("steam_app_")) return true;
        if (appId.startsWith("steam_proton")) return true;
        if (appId.endsWith(".exe")) return true;
        if (appId.indexOf("gamescope") >= 0) return true;
        if (appId.startsWith("minecraft") || appId.startsWith("net.minecraft") || appId.startsWith("com.mojang")) return true;
        if (appId.startsWith("stardew")) return true;
        return false;
    }

    // Retorna true quando o monitor tem um jogo ou janela em tela cheia ativo no workspace atual
    function hasFullscreenOrGameOnOutput(outputName, screenWidth, screenHeight) {
        if (overviewOpen) return false;

        let ws = null;
        if (outputName && workspaces && workspaces.length > 0) {
            ws = workspaces.find(w => w.output === outputName && w.is_active) || null;
        }
        if (!ws && activeWorkspaceId >= 0) {
            ws = workspaces.find(w => w.id === activeWorkspaceId) || null;
        }

        const wsId = ws ? ws.id : activeWorkspaceId;
        const wsWindows = (wsId >= 0)
            ? windows.filter(w => w.workspace_id === wsId)
            : windows;
        if (wsWindows.length === 0) return false;

        const activeId = ws ? ws.active_window_id : null;
        const activeWin = wsWindows.find(w => w.is_focused)
            || (activeId !== null && activeId !== undefined ? wsWindows.find(w => w.id === activeId) : null)
            || null;

        if (!activeWin) return false;
        return isFullscreenWindow(activeWin, screenWidth, screenHeight) || isGameWindow(activeWin);
    }

    // Modo inteligente por monitor: oculta apenas se houver janela tiled (não-flutuante) no workspace ativo do monitor
    function hasBlockingWindowOnOutput(outputName) {
        let wsId = activeWorkspaceId;
        if (outputName && workspaces && workspaces.length > 0) {
            const ws = workspaces.find(w => w.output === outputName && w.is_active);
            if (ws && ws.id !== undefined) wsId = ws.id;
        }
        if (wsId < 0) return windows.some(w => !w.is_floating);
        return windows.some(w => w.workspace_id === wsId && !w.is_floating);
    }

    function workspacesForOutput(outputName) {
        const list = outputName
            ? workspaces.filter(w => !w.output || w.output === outputName)
            : workspaces;
        return list.slice().sort((a, b) => (a.idx ?? 0) - (b.idx ?? 0));
    }

    // Stream contínuo de eventos JSON do Niri com reconexão automática
    Process {
        id: eventStream
        command: ["niri", "msg", "--json", "event-stream"]
        running: true

        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim() === "") return;
                try {
                    const ev = JSON.parse(data);
                    root.handleEvent(ev);
                } catch (e) {
                    // Ignora linhas parciais
                }
            }
        }

        onExited: reconnectTimer.restart()
    }

    Timer {
        id: reconnectTimer
        interval: 1500
        repeat: false
        onTriggered: {
            if (!eventStream.running) eventStream.running = true;
        }
    }

    function _syncActiveWorkspace() {
        const active = workspaces.find(w => w.is_focused) || workspaces.find(w => w.is_active);
        if (active) {
            activeWorkspaceId = active.id ?? -1;
            activeWorkspaceIndex = active.idx ?? 1;
            if (active.output) focusedOutput = active.output;
        }
    }

    function handleEvent(ev) {
        if (ev.WorkspacesChanged) {
            const list = (ev.WorkspacesChanged.workspaces || []).slice();
            list.sort((a, b) => (a.idx ?? 0) - (b.idx ?? 0));
            workspaces = list;
            _syncActiveWorkspace();
        } else if (ev.WorkspaceActivated) {
            const id = ev.WorkspaceActivated.id;
            const focused = !!ev.WorkspaceActivated.focused;
            const target = workspaces.find(w => w.id === id);
            const targetOutput = target ? target.output : "";

            workspaces = workspaces.map(w => {
                const copy = Object.assign({}, w);
                if (w.id === id) {
                    copy.is_active = true;
                    if (focused) copy.is_focused = true;
                } else {
                    if (targetOutput && w.output === targetOutput) copy.is_active = false;
                    if (focused) copy.is_focused = false;
                }
                return copy;
            });

            if (focused || activeWorkspaceId < 0) {
                activeWorkspaceId = id;
                if (target) {
                    activeWorkspaceIndex = target.idx ?? 1;
                    if (target.output) focusedOutput = target.output;
                }
            }
        } else if (ev.WorkspaceActiveWindowChanged) {
            const wsId = ev.WorkspaceActiveWindowChanged.workspace_id;
            const winId = ev.WorkspaceActiveWindowChanged.active_window_id;
            workspaces = workspaces.map(w => {
                if (w.id !== wsId) return w;
                const copy = Object.assign({}, w);
                copy.active_window_id = winId;
                return copy;
            });
        } else if (ev.WindowsChanged) {
            windows = ev.WindowsChanged.windows || [];
            focusedWindow = windows.find(w => w.is_focused) || null;
        } else if (ev.WindowOpenedOrChanged) {
            const win = ev.WindowOpenedOrChanged.window;
            if (!win) return;
            const next = windows.filter(w => w.id !== win.id).map(w => {
                if (win.is_focused && w.is_focused) {
                    const copy = Object.assign({}, w);
                    copy.is_focused = false;
                    return copy;
                }
                return w;
            });
            next.push(win);
            windows = next;
            if (win.is_focused) {
                focusedWindow = win;
            } else if (focusedWindow && focusedWindow.id === win.id) {
                focusedWindow = win;
            }
        } else if (ev.WindowClosed) {
            const cid = ev.WindowClosed.id;
            windows = windows.filter(w => w.id !== cid);
            if (focusedWindow && focusedWindow.id === cid) {
                focusedWindow = windows.find(w => w.is_focused) || null;
            }
        } else if (ev.WindowFocusChanged) {
            const fid = ev.WindowFocusChanged.id;
            let found = null;
            windows = windows.map(w => {
                const isFoc = (fid !== null && fid !== undefined && w.id === fid);
                if (isFoc) found = Object.assign({}, w, { is_focused: true });
                if (!!w.is_focused === isFoc) return w;
                return Object.assign({}, w, { is_focused: isFoc });
            });
            focusedWindow = found;
            if (found && found.workspace_id !== undefined) {
                const ws = workspaces.find(w => w.id === found.workspace_id);
                if (ws && ws.output) focusedOutput = ws.output;
            }
        } else if (ev.WindowLayoutsChanged) {
            const changes = ev.WindowLayoutsChanged.changes || [];
            if (changes.length === 0) return;
            const byId = {};
            for (let i = 0; i < changes.length; i++) {
                const pair = changes[i];
                if (Array.isArray(pair) && pair.length >= 2) {
                    byId[pair[0]] = pair[1];
                }
            }
            let updated = false;
            const next = windows.map(w => {
                const newLayout = byId[w.id];
                if (!newLayout) return w;
                updated = true;
                return Object.assign({}, w, { layout: newLayout });
            });
            if (updated) {
                windows = next;
                if (focusedWindow && byId[focusedWindow.id]) {
                    focusedWindow = Object.assign({}, focusedWindow, { layout: byId[focusedWindow.id] });
                }
            }
        } else if (ev.OverviewOpenedOrClosed) {
            overviewOpen = !!ev.OverviewOpenedOrClosed.is_open;
        } else if (ev.WindowSizingModeChanged) {
            const wid = ev.WindowSizingModeChanged.id;
            const mode = ev.WindowSizingModeChanged.sizing_mode;
            const isFs = (mode === 2 || mode === "Fullscreen");
            windows = windows.map(w => {
                if (w.id !== wid) return w;
                return Object.assign({}, w, {
                    sizing_mode: mode,
                    is_fullscreen: isFs
                });
            });
            if (focusedWindow && focusedWindow.id === wid) {
                focusedWindow = Object.assign({}, focusedWindow, {
                    sizing_mode: mode,
                    is_fullscreen: isFs
                });
            }
        }
    }

    function focusWorkspace(idx) {
        Quickshell.execDetached(["niri", "msg", "action", "focus-workspace", String(idx)]);
    }

    function focusMonitor(outputName) {
        if (!outputName) return;
        Quickshell.execDetached(["niri", "msg", "action", "focus-monitor", String(outputName)]);
    }

    function focusWindow(id) {
        Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", String(id)]);
    }

    function closeWindow(id) {
        Quickshell.execDetached(["niri", "msg", "action", "close-window", "--id", String(id)]);
    }

    function workspaceIndexForId(wsId) {
        const ws = workspaces.find(w => w.id === wsId);
        return ws ? (ws.idx ?? 1) : 0;
    }

    function focusApp(hint) {
        if (!hint) return false;
        const needle = String(hint).toLowerCase();
        const shortNeedle = needle.split(".").pop();
        for (const win of windows) {
            const appId = (win.app_id || "").toLowerCase();
            const title = (win.title || "").toLowerCase();
            if (appId === needle || appId.includes(shortNeedle) || shortNeedle.includes(appId) || title.includes(shortNeedle)) {
                focusWindow(win.id);
                return true;
            }
        }
        return false;
    }

    function toggleOverview() {
        Quickshell.execDetached(["niri", "msg", "action", "toggle-overview"]);
    }

    function screenshotRegion() {
        Quickshell.execDetached(["niri", "msg", "action", "screenshot"]);
    }

    function screenshotScreen() {
        Quickshell.execDetached(["niri", "msg", "action", "screenshot-screen"]);
    }

    function screenshotWindow() {
        Quickshell.execDetached(["niri", "msg", "action", "screenshot-window"]);
    }
}
