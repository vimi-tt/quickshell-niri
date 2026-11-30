pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Lista normalizada de saídas do Niri (`niri msg --json outputs`)
    // Cada item: { name, make, model, serial, isInternal, enabled, logical, modes, currentModeIndex, vrrSupported, vrrEnabled, physicalSize }
    property var outputs: []
    property bool loading: false
    property string lastError: ""

    // Estado da tampa do notebook (/proc/acpi/button/lid/*/state)
    property bool hasLid: false
    property bool lidClosed: false
    property string _lastLidState: ""

    // Caminho para persistência opcional de saídas do Niri
    readonly property string niriOutputsFile: (Quickshell.env("HOME") || "/home/vimi") + "/.config/niri/outputs.kdl"

    readonly property var enabledOutputs: outputs.filter(o => o.enabled)
    readonly property var externalOutputs: outputs.filter(o => !o.isInternal)
    readonly property var internalOutputs: outputs.filter(o => o.isInternal)
    readonly property bool hasExternalMonitor: externalOutputs.length > 0
    readonly property bool hasInternalMonitor: internalOutputs.length > 0
    readonly property bool isMultiMonitor: outputs.length > 1

    readonly property string internalOutputName: {
        if (Settings.clamshellInternalOutput && Settings.clamshellInternalOutput !== "") {
            const explicit = outputs.find(o => o.name === Settings.clamshellInternalOutput);
            if (explicit) return explicit.name;
        }
        const firstInt = internalOutputs[0];
        return firstInt ? firstInt.name : "";
    }

    // Monitor principal efetivo (respeita escolha do usuário com fallback seguro)
    readonly property string effectivePrimaryOutput: {
        const pref = Settings.primaryMonitor || "";
        if (pref !== "") {
            const match = outputs.find(o => o.name === pref && o.enabled);
            if (match) return match.name;
        }
        // Em clamshell com tampa fechada, prioriza monitor externo ativo
        if (Settings.clamshellMode && lidClosed) {
            const ext = externalOutputs.find(o => o.enabled) || externalOutputs[0];
            if (ext) return ext.name;
        }
        // Com tampa aberta (sem preferência explícita), prioriza a tela interna do notebook
        const enabledInternal = internalOutputs.find(o => o.enabled);
        if (enabledInternal) return enabledInternal.name;
        if (enabledOutputs.length > 0) return enabledOutputs[0].name;
        if (outputs.length > 0) return outputs[0].name;
        const screens = Quickshell.screens;
        return (screens && screens.length > 0 && screens[0]) ? screens[0].name : "";
    }

    // Inibe suspensão do systemd-logind ao fechar a tampa enquanto clamshell está ativo com monitor externo
    readonly property bool clamshellInhibitActive: Settings.clamshellMode && hasExternalMonitor

    Process {
        id: lidInhibitProc
        running: root.clamshellInhibitActive
        command: [
            "systemd-inhibit",
            "--what=handle-lid-switch:handle-lid-switch-docked",
            "--who=Quickshell",
            "--why=Clamshell mode active with external monitor",
            "sleep", "infinity"
        ]
    }

    Component.onCompleted: {
        refresh();
        pollLid();
    }

    // Recarrega quando telas Wayland mudam (plug/unplug HDMI/DP/USB-C)
    Connections {
        target: Quickshell
        function onScreensChanged() {
            refreshDebounce.restart();
        }
    }

    // Reage a alterações de configuração de clamshell
    Connections {
        target: Settings
        function onClamshellModeChanged() {
            root.applyClamshellPolicy();
        }
        function onClamshellInternalOutputChanged() {
            root.applyClamshellPolicy();
        }
    }

    Timer {
        id: refreshDebounce
        interval: 350
        repeat: false
        onTriggered: root.refresh()
    }

    // Poll leve da tampa do notebook (a cada 1.5s)
    Timer {
        id: lidPollTimer
        interval: 1500
        running: true
        repeat: true
        onTriggered: root.pollLid()
    }

    function pollLid() {
        if (!lidProc.running) lidProc.running = true;
    }

    Process {
        id: lidProc
        command: ["sh", "-c", "cat /proc/acpi/button/lid/*/state 2>/dev/null | head -n 1 || echo 'none'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim().toLowerCase();
                if (!raw || raw === "none") {
                    root.hasLid = false;
                    root.lidClosed = false;
                    return;
                }
                root.hasLid = true;
                const closed = raw.indexOf("closed") >= 0;
                const changed = (root._lastLidState !== "" && root._lastLidState !== (closed ? "closed" : "open"));
                root._lastLidState = closed ? "closed" : "open";
                root.lidClosed = closed;
                if (changed) {
                    root.applyClamshellPolicy();
                }
            }
        }
    }

    // Permite acionamento instantâneo via Niri switch-events (qs ipc call displays lidClosed|lidOpened)
    function notifyLidClosed() {
        hasLid = true;
        lidClosed = true;
        _lastLidState = "closed";
        applyClamshellPolicy();
    }

    function notifyLidOpened() {
        hasLid = true;
        lidClosed = false;
        _lastLidState = "open";
        applyClamshellPolicy();
    }

    function applyClamshellPolicy() {
        if (!Settings.clamshellMode) return;
        const internalName = internalOutputName;
        if (!internalName) return;

        if (lidClosed && hasExternalMonitor) {
            // Garante que pelo menos um monitor externo está ligado antes de desligar o interno
            const anyExtEnabled = externalOutputs.some(o => o.enabled);
            if (!anyExtEnabled && externalOutputs.length > 0) {
                Quickshell.execDetached(["niri", "msg", "output", externalOutputs[0].name, "on"]);
            }
            Quickshell.execDetached(["niri", "msg", "output", internalName, "off"]);
            refreshDebounce.restart();
        } else {
            // Tampa aberta ou monitor externo desconectado → reativa a tela do notebook
            const internalObj = outputs.find(o => o.name === internalName);
            if (!internalObj || !internalObj.enabled) {
                Quickshell.execDetached(["niri", "msg", "output", internalName, "on"]);
                refreshDebounce.restart();
            }
        }
    }

    function _isInternalName(name) {
        const n = String(name || "").toLowerCase();
        return n.startsWith("edp") || n.startsWith("lvds") || n.startsWith("dsi");
    }

    function _formatHz(refreshMHz) {
        const hz = (Number(refreshMHz) || 60000) / 1000.0;
        const rounded = Math.round(hz * 100) / 100;
        return (Math.abs(rounded - Math.round(rounded)) < 0.05)
            ? String(Math.round(rounded))
            : rounded.toFixed(2);
    }

    function refresh() {
        if (outputsProc.running) return;
        loading = true;
        outputsProc.running = true;
    }

    Process {
        id: outputsProc
        command: ["niri", "msg", "--json", "outputs"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                const raw = (text || "").trim();
                if (!raw) {
                    root._fallbackFromScreens();
                    return;
                }
                try {
                    const parsed = JSON.parse(raw);
                    const list = [];
                    const keys = Object.keys(parsed || {});
                    for (let i = 0; i < keys.length; i++) {
                        const key = keys[i];
                        const o = parsed[key] || {};
                        const name = o.name || key;
                        const modesRaw = Array.isArray(o.modes) ? o.modes : [];
                        const modes = modesRaw.map((m, idx) => {
                            const hzVal = (Number(m.refresh_rate) || 60000) / 1000.0;
                            const hzStr = root._formatHz(m.refresh_rate);
                            return {
                                index: idx,
                                width: m.width || 0,
                                height: m.height || 0,
                                refreshRate: hzVal,
                                refreshLabel: hzStr + " Hz",
                                isPreferred: !!m.is_preferred,
                                label: (m.width || 0) + "×" + (m.height || 0) + " @ " + hzStr + "Hz",
                                cliMode: (m.width || 0) + "x" + (m.height || 0) + "@" + hzVal.toFixed(3)
                            };
                        });

                        const curIdx = (typeof o.current_mode === "number") ? o.current_mode : -1;
                        const logical = o.logical ? {
                            x: Number(o.logical.x) || 0,
                            y: Number(o.logical.y) || 0,
                            width: Number(o.logical.width) || 1920,
                            height: Number(o.logical.height) || 1080,
                            scale: Number(o.logical.scale) || 1.0,
                            transform: String(o.logical.transform || "Normal")
                        } : null;

                        list.push({
                            name: name,
                            make: o.make || "",
                            model: o.model || "",
                            serial: o.serial || "",
                            isInternal: root._isInternalName(name),
                            enabled: logical !== null && curIdx >= 0,
                            logical: logical,
                            modes: modes,
                            currentModeIndex: curIdx,
                            currentMode: (curIdx >= 0 && curIdx < modes.length) ? modes[curIdx] : null,
                            vrrSupported: !!o.vrr_supported,
                            vrrEnabled: !!o.vrr_enabled,
                            physicalSize: o.physical_size || null
                        });
                    }

                    // Ordena: interno primeiro ou por posição X
                    list.sort((a, b) => {
                        const ax = a.logical ? a.logical.x : 99999;
                        const bx = b.logical ? b.logical.x : 99999;
                        if (ax !== bx) return ax - bx;
                        return a.name.localeCompare(b.name);
                    });

                    root.outputs = list;
                    root.lastError = "";

                    // Se tampa já estava fechada e clamshell está ativo, aplica política
                    if (Settings.clamshellMode && root.lidClosed) {
                        root.applyClamshellPolicy();
                    }
                } catch (e) {
                    root.lastError = "Erro ao ler saídas do Niri";
                    root._fallbackFromScreens();
                }
            }
        }
        onExited: (code) => {
            if (code !== 0) {
                root.loading = false;
                root._fallbackFromScreens();
            }
        }
    }

    function _fallbackFromScreens() {
        const screens = Quickshell.screens || [];
        const list = [];
        for (let i = 0; i < screens.length; i++) {
            const s = screens[i];
            if (!s) continue;
            list.push({
                name: s.name || ("Monitor-" + (i + 1)),
                make: "",
                model: s.model || "",
                serial: "",
                isInternal: _isInternalName(s.name),
                enabled: true,
                logical: {
                    x: s.x || 0,
                    y: s.y || 0,
                    width: s.width || 1920,
                    height: s.height || 1080,
                    scale: s.devicePixelRatio || 1.0,
                    transform: "Normal"
                },
                modes: [],
                currentModeIndex: -1,
                currentMode: null,
                vrrSupported: false,
                vrrEnabled: false,
                physicalSize: null
            });
        }
        if (list.length > 0) outputs = list;
    }

    function outputByName(name) {
        return outputs.find(o => o.name === name) || null;
    }

    // Regras de exibição dos módulos do shell por monitor
    function shouldShowIsland(screenName) {
        if (!Settings.islandEnabled) return false;
        const mode = Settings.islandMonitorMode || "all";
        if (mode === "all") return true;
        if (mode === "primary") return screenName === effectivePrimaryOutput || effectivePrimaryOutput === "";
        if (mode === "focused") {
            const foc = Niri.focusedOutput || effectivePrimaryOutput;
            return foc === "" || screenName === foc;
        }
        return true;
    }

    function shouldShowDock(screenName) {
        if (!Settings.dockEnabled) return false;
        const mode = Settings.dockMonitorMode || "all";
        if (mode === "all") return true;
        if (mode === "primary") return screenName === effectivePrimaryOutput || effectivePrimaryOutput === "";
        if (mode === "focused") {
            const foc = Niri.focusedOutput || effectivePrimaryOutput;
            return foc === "" || screenName === foc;
        }
        return true;
    }

    function shouldShowNotif(screenName) {
        const mode = Settings.notifMonitorMode || "focused";
        if (mode === "all") return true;
        if (mode === "primary") return screenName === effectivePrimaryOutput || effectivePrimaryOutput === "";
        const foc = Niri.focusedOutput || effectivePrimaryOutput;
        return foc === "" || screenName === foc;
    }

    function shouldShowOsd(screenName) {
        return shouldShowNotif(screenName);
    }

    // =========================================================================
    // Ações ao vivo via `niri msg output`
    // =========================================================================
    function _normalizeTransformCli(t) {
        const low = String(t || "normal").toLowerCase();
        if (low === "90" || low === "_90") return "90";
        if (low === "180" || low === "_180") return "180";
        if (low === "270" || low === "_270") return "270";
        if (low === "flipped") return "flipped";
        if (low === "flipped90" || low === "flipped-90") return "flipped-90";
        if (low === "flipped180" || low === "flipped-180") return "flipped-180";
        if (low === "flipped270" || low === "flipped-270") return "flipped-270";
        return "normal";
    }

    function setEnabled(name, enabled) {
        if (!name) return;
        // Impede desligar o único monitor ativo
        if (!enabled && enabledOutputs.length <= 1) {
            const only = enabledOutputs[0];
            if (only && only.name === name) return;
        }
        Quickshell.execDetached(["niri", "msg", "output", name, enabled ? "on" : "off"]);
        refreshDebounce.restart();
        saveKdlTimer.restart();
    }

    function setMode(name, cliMode) {
        if (!name || !cliMode) return;
        Quickshell.execDetached(["niri", "msg", "output", name, "mode", String(cliMode)]);
        refreshDebounce.restart();
        saveKdlTimer.restart();
    }

    function setScale(name, scale) {
        if (!name) return;
        const s = Math.max(0.5, Math.min(3.0, Number(scale) || 1.0));
        Quickshell.execDetached(["niri", "msg", "output", name, "scale", s.toFixed(2)]);
        refreshDebounce.restart();
        saveKdlTimer.restart();
    }

    function setTransform(name, transform) {
        if (!name) return;
        const cli = _normalizeTransformCli(transform);
        Quickshell.execDetached(["niri", "msg", "output", name, "transform", cli]);
        refreshDebounce.restart();
        saveKdlTimer.restart();
    }

    function setPosition(name, x, y) {
        if (!name) return;
        Quickshell.execDetached([
            "niri", "msg", "output", name, "position", "set",
            String(Math.round(Number(x) || 0)),
            String(Math.round(Number(y) || 0))
        ]);
        refreshDebounce.restart();
        saveKdlTimer.restart();
    }

    function setPositionAuto(name) {
        if (!name) return;
        Quickshell.execDetached(["niri", "msg", "output", name, "position", "auto"]);
        refreshDebounce.restart();
        saveKdlTimer.restart();
    }

    function setVrr(name, enabled) {
        if (!name) return;
        Quickshell.execDetached(["niri", "msg", "output", name, "vrr", enabled ? "on" : "off"]);
        refreshDebounce.restart();
        saveKdlTimer.restart();
    }

    function setPrimary(name) {
        Settings.primaryMonitor = name || "";
        Settings.save();
    }

    // Presets rápidos de arranjo para 2+ monitores
    function applyLayoutPreset(preset) {
        if (outputs.length < 2) return;
        const primary = outputs.find(o => o.name === effectivePrimaryOutput) || outputs[0];
        const others = outputs.filter(o => o.name !== primary.name);
        const pw = (primary.logical ? primary.logical.width : 1920);
        const ph = (primary.logical ? primary.logical.height : 1080);

        if (preset === "extend_right") {
            Quickshell.execDetached(["niri", "msg", "output", primary.name, "on"]);
            Quickshell.execDetached(["niri", "msg", "output", primary.name, "position", "set", "0", "0"]);
            let curX = pw;
            for (const o of others) {
                Quickshell.execDetached(["niri", "msg", "output", o.name, "on"]);
                Quickshell.execDetached(["niri", "msg", "output", o.name, "position", "set", String(curX), "0"]);
                curX += (o.logical ? o.logical.width : 1920);
            }
        } else if (preset === "extend_left") {
            let totalLeft = 0;
            for (const o of others) {
                const ow = (o.logical ? o.logical.width : 1920);
                Quickshell.execDetached(["niri", "msg", "output", o.name, "on"]);
                Quickshell.execDetached(["niri", "msg", "output", o.name, "position", "set", String(totalLeft), "0"]);
                totalLeft += ow;
            }
            Quickshell.execDetached(["niri", "msg", "output", primary.name, "on"]);
            Quickshell.execDetached(["niri", "msg", "output", primary.name, "position", "set", String(totalLeft), "0"]);
        } else if (preset === "extend_top") {
            let curY = 0;
            for (const o of others) {
                const oh = (o.logical ? o.logical.height : 1080);
                Quickshell.execDetached(["niri", "msg", "output", o.name, "on"]);
                Quickshell.execDetached(["niri", "msg", "output", o.name, "position", "set", "0", String(curY)]);
                curY += oh;
            }
            Quickshell.execDetached(["niri", "msg", "output", primary.name, "on"]);
            Quickshell.execDetached(["niri", "msg", "output", primary.name, "position", "set", "0", String(curY)]);
        } else if (preset === "external_only") {
            if (externalOutputs.length === 0) return;
            for (const ext of externalOutputs) {
                Quickshell.execDetached(["niri", "msg", "output", ext.name, "on"]);
            }
            for (const intr of internalOutputs) {
                Quickshell.execDetached(["niri", "msg", "output", intr.name, "off"]);
            }
        } else if (preset === "internal_only") {
            if (internalOutputs.length === 0) return;
            for (const intr of internalOutputs) {
                Quickshell.execDetached(["niri", "msg", "output", intr.name, "on"]);
            }
            for (const ext of externalOutputs) {
                Quickshell.execDetached(["niri", "msg", "output", ext.name, "off"]);
            }
        }

        refreshDebounce.restart();
        saveKdlTimer.restart();
    }

    // Salva a configuração atual em ~/.config/niri/outputs.kdl (incluído via shell.kdl)
    Timer {
        id: saveKdlTimer
        interval: 900
        repeat: false
        onTriggered: root.persistNiriOutputsKdl()
    }

    function persistNiriOutputsKdl() {
        if (!outputs || outputs.length === 0) return;
        const lines = [
            "// Gerado automaticamente pelo quickshell-niri (Configurações → Monitores)",
            "// Edições manuais aqui podem ser sobrescritas ao alterar monitores no shell.",
            ""
        ];
        for (const o of outputs) {
            lines.push('output "' + o.name + '" {');
            if (!o.enabled) {
                lines.push("    off");
            } else {
                if (o.currentMode && o.currentMode.cliMode) {
                    lines.push('    mode "' + o.currentMode.cliMode + '"');
                }
                if (o.logical) {
                    lines.push("    scale " + Number(o.logical.scale || 1.0).toFixed(2));
                    const tr = _normalizeTransformCli(o.logical.transform);
                    if (tr !== "normal") {
                        lines.push('    transform "' + tr + '"');
                    }
                    lines.push("    position x=" + Math.round(o.logical.x || 0) + " y=" + Math.round(o.logical.y || 0));
                }
                if (o.vrrEnabled) {
                    lines.push("    variable-refresh-rate");
                }
            }
            lines.push("}");
            lines.push("");
        }
        const content = lines.join("\n");
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$(dirname \"$2\")\" && printf '%s\\n' \"$1\" > \"$2\"",
            "_", content, niriOutputsFile
        ]);
    }
}
