pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool available: false
    property var devices: []
    readonly property var primaryDevice: devices.length > 0 ? devices[0] : null

    property int batteryPercent: -1
    property bool batteryCharging: false

    signal actionToast(string title, string subtitle)

    function refresh() {
        if (!listProc.running) listProc.running = true;
    }

    function sendClipboard() {
        if (!primaryDevice) return;
        const devId = primaryDevice.id;
        const devName = primaryDevice.name;
        Quickshell.execDetached([
            "sh", "-c",
            "txt=$(wl-paste --no-newline 2>/dev/null); " +
            "if [ -n \"$txt\" ]; then kdeconnect-cli -d \"$1\" --send-clipboard \"$txt\" 2>/dev/null || true; fi",
            "_", devId
        ]);
        actionToast("Clipboard enviado", devName);
    }

    function ringDevice() {
        if (!primaryDevice) return;
        Quickshell.execDetached(["kdeconnect-cli", "-d", primaryDevice.id, "--ring"]);
        actionToast("Tocando dispositivo", primaryDevice.name);
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Process {
        id: listProc
        command: [
            "sh", "-c",
            "command -v kdeconnect-cli >/dev/null 2>&1 || { echo '__NO_KDE__'; exit 0; }; " +
            "kdeconnect-cli -a --id-name-only 2>/dev/null"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (raw === "__NO_KDE__") {
                    root.available = false;
                    root.devices = [];
                    root.batteryPercent = -1;
                    return;
                }
                root.available = true;
                if (raw === "") {
                    root.devices = [];
                    root.batteryPercent = -1;
                    return;
                }
                const lines = raw.split("\n");
                const out = [];
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (!line) continue;
                    const sp = line.indexOf(" ");
                    if (sp > 0) {
                        out.push({ id: line.slice(0, sp).trim(), name: line.slice(sp + 1).trim() });
                    }
                }
                root.devices = out;
                if (out.length > 0 && !batProc.running) {
                    batProc.command = [
                        "sh", "-c",
                        "if command -v gdbus >/dev/null 2>&1; then " +
                        "  pct=$(gdbus call --session --dest org.kde.kdeconnect --object-path /modules/kdeconnect/devices/\"$1\"/battery --method org.freedesktop.DBus.Properties.Get org.kde.kdeconnect.device.battery charge 2>/dev/null | sed -n 's/.*<\\([0-9]*\\)>.*/\\1/p'); " +
                        "  chg=$(gdbus call --session --dest org.kde.kdeconnect --object-path /modules/kdeconnect/devices/\"$1\"/battery --method org.freedesktop.DBus.Properties.Get org.kde.kdeconnect.device.battery isCharging 2>/dev/null | sed -n 's/.*<\\(true\\|false\\)>.*/\\1/p'); " +
                        "  printf '%s|%s\\n' \"${pct:--1}\" \"${chg:-false}\"; " +
                        "else echo '-1|false'; fi",
                        "_", out[0].id
                    ];
                    batProc.running = true;
                } else if (out.length === 0) {
                    root.batteryPercent = -1;
                    root.batteryCharging = false;
                }
            }
        }
    }

    Process {
        id: batProc
        stdout: SplitParser {
            onRead: data => {
                const parts = (data || "").trim().split("|");
                if (parts.length < 2) return;
                const pct = parseInt(parts[0], 10);
                root.batteryPercent = isNaN(pct) ? -1 : pct;
                root.batteryCharging = parts[1] === "true";
            }
        }
    }
}
