pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/vimi"
    readonly property string cacheDir: homeDir + "/.cache/quickshell"
    readonly property string fileIndexCache: cacheDir + "/spotlight_file_index.txt"

    property var fileIndex: []
    property bool indexReady: false

    Component.onCompleted: loadFileIndexProc.running = true

    function applyFileIndex(raw) {
        const lines = (raw || "").trim().split("\n");
        const out = [];
        for (let i = 0; i < lines.length; i++) {
            if (lines[i]) out.push(lines[i]);
        }
        fileIndex = out;
        indexReady = true;
    }

    function reindex() {
        if (!reindexFilesProc.running) reindexFilesProc.running = true;
    }

    function searchFiles(query, limit) {
        const q = (query || "").trim().toLowerCase();
        if (q === "") return fileIndex.slice(0, limit || 40);
        const out = [];
        for (let i = 0; i < fileIndex.length; i++) {
            const p = fileIndex[i];
            if (p.toLowerCase().indexOf(q) !== -1) {
                out.push(p);
                if (out.length >= (limit || 40)) break;
            }
        }
        return out;
    }

    Process {
        id: loadFileIndexProc
        command: ["sh", "-c", "[ -s \"$1\" ] && cat \"$1\" || echo '__EMPTY__'", "_", root.fileIndexCache]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (raw === "" || raw === "__EMPTY__") {
                    root.reindex();
                } else {
                    root.applyFileIndex(raw);
                }
            }
        }
    }

    Process {
        id: reindexFilesProc
        command: [
            "bash", "-c",
            "mkdir -p \"$1\" && find \"$2\" " +
            "-not -path '*/.*' -not -path '*/node_modules/*' -not -path '*/.git/*' " +
            "-not -path '*/target/*' -not -path '*/dist/*' -not -path '*/__pycache__/*' " +
            "-type f -printf '%T@ %p\\n' 2>/dev/null | sort -rn | cut -d' ' -f2- | head -n 8000 | tee \"$3\"",
            "_", root.cacheDir, root.homeDir, root.fileIndexCache
        ]
        stdout: StdioCollector {
            onStreamFinished: root.applyFileIndex(text)
        }
    }

    Timer {
        interval: 15 * 60 * 1000
        running: true
        repeat: true
        onTriggered: root.reindex()
    }
}
