pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource

    readonly property bool ready: sink !== null && sink.audio !== null
    readonly property real volume: ready ? Math.max(0, Math.min(1.5, sink.audio.volume)) : 0.0
    readonly property bool muted: ready ? sink.audio.muted : false

    readonly property bool micReady: source !== null && source.audio !== null
    readonly property real micVolume: micReady ? Math.max(0, Math.min(1.0, source.audio.volume)) : 0.0
    readonly property bool micMuted: micReady ? source.audio.muted : false

    // Saídas de áudio e streams por app (PipeWire / pactl)
    property var sinks: []
    property var sinkInputs: []
    property string defaultSinkName: ""
    property string defaultSinkLabel: "Saída de Áudio"

    // Sinal disparado apenas em mudanças reais (ignora inicialização)
    signal osdTriggered(string kind, real value, bool isMuted)

    property bool _initialized: false
    property real _lastVolume: -1
    property bool _lastMuted: false

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }

    Timer {
        id: initGuard
        interval: 600
        running: true
        onTriggered: {
            root._lastVolume = root.volume;
            root._lastMuted = root.muted;
            root._initialized = true;
        }
    }

    onVolumeChanged: {
        if (!_initialized) return;
        if (Math.abs(volume - _lastVolume) > 0.005) {
            _lastVolume = volume;
            osdTriggered("volume", volume, muted);
        }
    }

    onMutedChanged: {
        if (!_initialized) return;
        if (muted !== _lastMuted) {
            _lastMuted = muted;
            osdTriggered("volume", volume, muted);
        }
    }

    function setVolume(val) {
        if (!ready) return;
        sink.audio.volume = Math.max(0, Math.min(Settings.maxVolume, val));
    }

    function toggleMute() {
        if (!ready) return;
        sink.audio.muted = !sink.audio.muted;
    }

    function setMicVolume(val) {
        if (!micReady) return;
        source.audio.volume = Math.max(0, Math.min(1.0, val));
    }

    function toggleMicMute() {
        if (!micReady) return;
        source.audio.muted = !source.audio.muted;
        osdTriggered("mic", micMuted ? 0 : 1, micMuted);
    }

    function refreshSinks() {
        if (!sinksProc.running) sinksProc.running = true;
    }

    function refreshSinkInputs() {
        if (!sinkInputsProc.running) sinkInputsProc.running = true;
    }

    function setSinkInputVolume(index, val) {
        const clamped = Math.max(0, Math.min(Settings.maxVolume, val));
        const pct = Math.round(clamped * 100);
        Quickshell.execDetached(["pactl", "set-sink-input-volume", String(index), pct + "%"]);
        const updated = [];
        for (let i = 0; i < sinkInputs.length; i++) {
            const item = sinkInputs[i];
            if (item.index === index) {
                updated.push({
                    index: item.index,
                    appName: item.appName,
                    mediaName: item.mediaName,
                    volume: clamped,
                    muted: item.muted
                });
            } else {
                updated.push(item);
            }
        }
        sinkInputs = updated;
    }

    function toggleSinkInputMute(index) {
        Quickshell.execDetached(["pactl", "set-sink-input-mute", String(index), "toggle"]);
        sinkInputRefreshTimer.restart();
    }

    function setDefaultSink(sinkName) {
        if (!sinkName) return;
        defaultSinkName = sinkName;
        Quickshell.execDetached([
            "sh", "-c",
            "pactl set-default-sink \"$1\" && " +
            "for i in $(pactl list short sink-inputs 2>/dev/null | awk '{print $1}'); do " +
            "  pactl move-sink-input \"$i\" \"$1\" 2>/dev/null; " +
            "done",
            "_", sinkName
        ]);
        sinkRefreshTimer.restart();
    }

    Timer {
        id: sinkRefreshTimer
        interval: 350
        repeat: false
        onTriggered: root.refreshSinks()
    }

    Timer {
        id: sinkInputRefreshTimer
        interval: 220
        repeat: false
        onTriggered: root.refreshSinkInputs()
    }

    Component.onCompleted: {
        refreshSinks();
        refreshSinkInputs();
    }

    Process {
        id: sinkInputsProc
        command: ["sh", "-c", "pactl -f json list sink-inputs 2>/dev/null || echo '[]'"]

        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) {
                    root.sinkInputs = [];
                    return;
                }
                try {
                    const arr = JSON.parse(raw);
                    const out = [];
                    for (const item of arr) {
                        const props = item.properties || {};
                        const appName = props["application.name"] || props["node.name"] || "App";
                        const mediaName = props["media.name"] || "";
                        let vol = 1.0;
                        if (item.volume) {
                            const keys = Object.keys(item.volume);
                            if (keys.length > 0 && item.volume[keys[0]] && item.volume[keys[0]].value_percent) {
                                const parsedPct = parseInt(String(item.volume[keys[0]].value_percent).replace("%", ""), 10);
                                if (!isNaN(parsedPct)) vol = Math.max(0, Math.min(1.5, parsedPct / 100.0));
                            }
                        }
                        out.push({
                            index: item.index,
                            appName: appName,
                            mediaName: mediaName !== appName ? mediaName : "",
                            volume: vol,
                            muted: !!item.mute
                        });
                    }
                    root.sinkInputs = out;
                } catch (e) {
                    root.sinkInputs = [];
                }
            }
        }
    }

    Process {
        id: sinksProc
        command: [
            "sh", "-c",
            "def=$(pactl get-default-sink 2>/dev/null); " +
            "json=$(pactl -f json list sinks 2>/dev/null); " +
            "printf '%s\\n%s\\n' \"$def\" \"$json\""
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                const nl = raw.indexOf("\n");
                if (nl < 0) return;
                const defName = raw.slice(0, nl).trim();
                const jsonStr = raw.slice(nl + 1).trim();
                root.defaultSinkName = defName;

                try {
                    const arr = JSON.parse(jsonStr);
                    const out = [];
                    let activeLabel = "Saída de Áudio";
                    for (const s of arr) {
                        const props = s.properties || {};
                        const nick = props["node.nick"] || "";
                        let portDesc = "";
                        if (s.active_port && Array.isArray(s.ports)) {
                            const p = s.ports.find(x => x.name === s.active_port);
                            if (p && p.description) portDesc = p.description;
                        }
                        const label = nick && portDesc && !nick.toLowerCase().includes(portDesc.toLowerCase())
                            ? (portDesc + " · " + nick)
                            : (nick || portDesc || s.description || s.name);

                        const lower = (label + " " + (s.name || "")).toLowerCase();
                        let icon = "volume_high";
                        if (lower.includes("headphone") || lower.includes("headset") || lower.includes("bluez")) icon = "headphones";
                        else if (lower.includes("hdmi") || lower.includes("displayport") || lower.includes("tv")) icon = "monitor";

                        const isDef = (s.name === defName);
                        if (isDef) activeLabel = label;

                        out.push({
                            name: s.name,
                            label: label,
                            icon: icon,
                            isDefault: isDef
                        });
                    }
                    root.sinks = out;
                    root.defaultSinkLabel = activeLabel;
                } catch (e) {
                    // Ignora JSON inválido
                }
            }
        }
    }
}
