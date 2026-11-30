pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property int itemCount: 0
    readonly property bool isEmpty: itemCount === 0

    function refresh() {
        if (!countProc.running) countProc.running = true;
    }

    function openTrash() {
        Quickshell.execDetached(["xdg-open", "trash:///"]);
    }

    function emptyTrash() {
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v gio >/dev/null 2>&1; then gio trash --empty; " +
            "else rm -rf \"$HOME/.local/share/Trash/files\"/* \"$HOME/.local/share/Trash/info\"/*; fi"
        ]);
        refreshDelay.restart();
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Timer {
        id: refreshDelay
        interval: 600
        repeat: false
        onTriggered: root.refresh()
    }

    Process {
        id: countProc
        command: [
            "sh", "-c",
            "dir=\"${XDG_DATA_HOME:-$HOME/.local/share}/Trash/files\"; " +
            "[ -d \"$dir\" ] && ls -A \"$dir\" 2>/dev/null | wc -l || echo 0"
        ]
        stdout: SplitParser {
            onRead: data => {
                const n = parseInt((data || "").trim(), 10);
                root.itemCount = isNaN(n) ? 0 : Math.max(0, n);
            }
        }
    }
}
