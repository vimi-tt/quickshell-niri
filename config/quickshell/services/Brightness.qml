pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool available: false
    property real percent: 0.5
    property string deviceName: ""

    signal osdTriggered(real value)

    property bool _initialized: false
    property real _lastPercent: -1

    Process {
        id: reader
        command: ["brightnessctl", "-m"]
        running: true

        stdout: SplitParser {
            onRead: data => {
                if (!data || data.trim() === "") return;
                // Formato: device,class,current,percent%,max
                const parts = data.trim().split(",");
                if (parts.length >= 4 && parts[1] === "backlight") {
                    root.deviceName = parts[0];
                    root.available = true;
                    const pctStr = parts[3].replace("%", "");
                    const pct = parseFloat(pctStr) / 100.0;
                    if (!isNaN(pct)) {
                        if (root._initialized && Math.abs(pct - root._lastPercent) > 0.005) {
                            root.osdTriggered(pct);
                        }
                        root._lastPercent = pct;
                        root.percent = pct;
                    }
                    root._initialized = true;
                }
            }
        }
    }

    // Atualiza periodicamente caso o brilho mude por atalho de teclado
    Timer {
        interval: 1500
        running: true
        repeat: true
        onTriggered: {
            if (!reader.running) reader.running = true;
        }
    }

    function setPercent(val) {
        if (!available) return;
        const clamped = Math.max(0.05, Math.min(1.0, val));
        percent = clamped;
        _lastPercent = clamped;
        const pctInt = Math.round(clamped * 100);
        Quickshell.execDetached(["brightnessctl", "set", pctInt + "%"]);
        osdTriggered(clamped);
    }
}
