pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var entries: []
    property bool loading: false
    property bool available: true

    function refresh() {
        if (listProc.running) return;
        root.loading = true;
        const limit = Math.max(20, Math.min(200, Settings.clipboardMaxEntries || 60));
        listProc.command = ["sh", "-c", "command -v cliphist >/dev/null 2>&1 && cliphist list | head -n " + limit + " || echo '__NO_CLIPHIST__'"];
        listProc.running = true;
    }

    function copyEntry(rawLine) {
        if (!rawLine) return;
        Quickshell.execDetached([
            "sh", "-c",
            "printf '%s\\n' \"$1\" | cliphist decode | wl-copy",
            "_", rawLine
        ]);
    }

    function copyText(text) {
        if (text === undefined || text === null) return;
        Quickshell.execDetached([
            "sh", "-c",
            "printf '%s' \"$1\" | wl-copy",
            "_", String(text)
        ]);
    }

    function deleteEntry(rawLine) {
        if (!rawLine) return;
        Quickshell.execDetached([
            "sh", "-c",
            "printf '%s\\n' \"$1\" | cliphist delete",
            "_", rawLine
        ]);
        refreshDelayTimer.restart();
    }

    function clearAll() {
        Quickshell.execDetached(["cliphist", "wipe"]);
        root.entries = [];
        refreshDelayTimer.restart();
    }

    Timer {
        id: refreshDelayTimer
        interval: 220
        onTriggered: root.refresh()
    }

    Process {
        id: listProc
        command: ["sh", "-c", "command -v cliphist >/dev/null 2>&1 && cliphist list | head -n 60 || echo '__NO_CLIPHIST__'"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                const raw = (text || "").trim();
                if (raw === "__NO_CLIPHIST__") {
                    root.available = false;
                    root.entries = [];
                    return;
                }
                root.available = true;
                if (raw === "") {
                    root.entries = [];
                    return;
                }
                const lines = raw.split("\n");
                const parsed = [];
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i];
                    if (!line) continue;
                    const tabIdx = line.indexOf("\t");
                    const id = tabIdx >= 0 ? line.slice(0, tabIdx) : String(i);
                    const preview = (tabIdx >= 0 ? line.slice(tabIdx + 1) : line).trim();
                    const isImage = /^\[\[ binary data /i.test(preview);
                    parsed.push({
                        id: id,
                        preview: preview,
                        rawLine: line,
                        isImage: isImage
                    });
                }
                root.entries = parsed;
            }
        }
    }
}
