pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Gravação de tela
    property bool recording: false
    property string recorderName: ""
    property int recordingSeconds: 0

    readonly property string recordingDurationText: {
        const mins = Math.floor(recordingSeconds / 60);
        const secs = recordingSeconds % 60;
        return String(mins).padStart(2, "0") + ":" + String(secs).padStart(2, "0");
    }

    // Downloads ativos (~/Downloads)
    property bool downloading: false
    property string downloadName: ""
    property real downloadSizeBytes: 0
    property real downloadSpeedBps: 0

    property string _lastDownloadFile: ""
    property real _lastDownloadBytes: 0
    property double _lastDownloadTs: 0

    readonly property string downloadSpeedText: {
        if (downloadSpeedBps >= 1048576) {
            return (downloadSpeedBps / 1048576).toFixed(1) + " MB/s";
        }
        if (downloadSpeedBps >= 1024) {
            return Math.round(downloadSpeedBps / 1024) + " KB/s";
        }
        if (downloadSizeBytes >= 1048576) {
            return (downloadSizeBytes / 1048576).toFixed(1) + " MB";
        }
        if (downloadSizeBytes >= 1024) {
            return Math.round(downloadSizeBytes / 1024) + " KB";
        }
        return "Baixando";
    }

    readonly property string downloadSizeText: {
        if (downloadSizeBytes >= 1073741824) {
            return (downloadSizeBytes / 1073741824).toFixed(2) + " GB";
        }
        if (downloadSizeBytes >= 1048576) {
            return (downloadSizeBytes / 1048576).toFixed(1) + " MB";
        }
        if (downloadSizeBytes >= 1024) {
            return Math.round(downloadSizeBytes / 1024) + " KB";
        }
        return Math.round(downloadSizeBytes) + " B";
    }

    function stopRecording() {
        if (!recording || !recorderName) return;
        Quickshell.execDetached(["pkill", "-INT", "-x", recorderName]);
        quickRecCheck.restart();
    }

    function toggleRecording() {
        if (recording) {
            stopRecording();
            return;
        }
        Quickshell.execDetached([
            "sh", "-c",
            "dir=\"${XDG_VIDEOS_DIR:-$HOME/Vídeos}\"; [ -d \"$dir\" ] || dir=\"$HOME/Videos\"; mkdir -p \"$dir\"; " +
            "out=\"$dir/rec-$(date +%Y%m%d-%H%M%S).mp4\"; " +
            "if command -v wl-screenrec >/dev/null 2>&1; then wl-screenrec -f \"$out\"; " +
            "elif command -v wf-recorder >/dev/null 2>&1; then wf-recorder -f \"$out\"; " +
            "elif command -v gpu-screen-recorder >/dev/null 2>&1; then gpu-screen-recorder -w screen -f 60 -o \"$out\"; fi"
        ]);
        quickRecCheck.restart();
    }

    function openDownloads() {
        Quickshell.execDetached(["sh", "-c", "xdg-open \"${XDG_DOWNLOAD_DIR:-$HOME/Downloads}\""]);
    }

    Timer {
        id: quickRecCheck
        interval: 600
        repeat: false
        onTriggered: {
            if (!recProc.running) recProc.running = true;
        }
    }

    Timer {
        id: recordClock
        interval: 1000
        running: root.recording
        repeat: true
        onTriggered: root.recordingSeconds += 1
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!recProc.running) recProc.running = true;
            if (!dlProc.running) dlProc.running = true;
        }
    }

    // Detecta gravadores de tela comuns no Wayland/Linux
    Process {
        id: recProc
        command: [
            "sh", "-c",
            "for p in wf-recorder wl-screenrec gpu-screen-recorder kooha obs; do " +
            "  if pgrep -x \"$p\" >/dev/null 2>&1; then echo \"$p\"; exit 0; fi; " +
            "done; echo 'none'"
        ]

        stdout: SplitParser {
            onRead: data => {
                const name = (data || "").trim();
                const active = (name !== "" && name !== "none");
                if (active && !root.recording) {
                    root.recordingSeconds = 0;
                }
                root.recording = active;
                root.recorderName = active ? name : "";
                if (!active) {
                    root.recordingSeconds = 0;
                }
            }
        }
    }

    // Detecta arquivos de download em andamento em ~/Downloads (ou XDG Downloads)
    Process {
        id: dlProc
        command: [
            "sh", "-c",
            "dir=\"${XDG_DOWNLOAD_DIR:-$HOME/Downloads}\"; " +
            "[ -d \"$dir\" ] || { echo 'none'; exit 0; }; " +
            "f=$(find \"$dir\" -maxdepth 1 -type f \\( -name '*.part' -o -name '*.crdownload' -o -name '*.aria2' -o -name '*.tmp' \\) -printf '%T@|%s|%f\\n' 2>/dev/null | sort -nr | head -n1); " +
            "if [ -n \"$f\" ]; then echo \"$f\"; else echo 'none'; fi"
        ]

        stdout: SplitParser {
            onRead: data => {
                const line = (data || "").trim();
                if (line === "" || line === "none") {
                    root.downloading = false;
                    root.downloadName = "";
                    root.downloadSizeBytes = 0;
                    root.downloadSpeedBps = 0;
                    root._lastDownloadFile = "";
                    root._lastDownloadBytes = 0;
                    root._lastDownloadTs = 0;
                    return;
                }

                const parts = line.split("|");
                if (parts.length < 3) return;
                const bytes = parseFloat(parts[1]) || 0;
                const rawName = parts.slice(2).join("|");
                const cleanName = rawName.replace(/\.(part|crdownload|aria2|tmp)$/i, "");
                const now = Date.now();

                if (root._lastDownloadFile === rawName && root._lastDownloadTs > 0) {
                    const dt = (now - root._lastDownloadTs) / 1000.0;
                    const delta = Math.max(0, bytes - root._lastDownloadBytes);
                    root.downloadSpeedBps = dt > 0.2 ? (delta / dt) : 0;
                } else {
                    root.downloadSpeedBps = 0;
                }

                root._lastDownloadFile = rawName;
                root._lastDownloadBytes = bytes;
                root._lastDownloadTs = now;

                root.downloading = true;
                root.downloadName = cleanName || rawName;
                root.downloadSizeBytes = bytes;
            }
        }
    }
}
