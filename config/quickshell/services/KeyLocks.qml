pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool capsLock: false
    property bool numLock: false

    signal keyLockChanged(string kind, bool active)

    readonly property string watchScript: (Quickshell.env("HOME") || "/home/vimi") + "/.config/quickshell/scripts/keylock-watch.py"
    property bool _initialized: false

    Process {
        id: watcher
        running: true
        command: ["python3", "-u", root.watchScript]

        stdout: SplitParser {
            onRead: data => {
                const line = (data || "").trim();
                if (!line) return;

                if (line.startsWith("init:")) {
                    const parts = line.split(":");
                    if (parts.length >= 3) {
                        root.capsLock = parts[1] === "1";
                        root.numLock = parts[2] === "1";
                    }
                    root._initialized = true;
                    return;
                }

                if (line.startsWith("caps:")) {
                    const next = line.endsWith(":1");
                    root.capsLock = next;
                    if (root._initialized) {
                        root.keyLockChanged("capslock", next);
                    }
                    return;
                }

                if (line.startsWith("num:")) {
                    const next = line.endsWith(":1");
                    root.numLock = next;
                    if (root._initialized) {
                        root.keyLockChanged("numlock", next);
                    }
                }
            }
        }
    }
}
