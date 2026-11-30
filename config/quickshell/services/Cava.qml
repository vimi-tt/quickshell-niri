pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool active: false
    property int barCount: 12
    property var bars: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

    Process {
        id: cavaProc
        running: root.active
        command: [
            "sh", "-c",
            "printf '[general]\\nbars = 12\\nframerate = 30\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 100\\n' | cava -p /dev/stdin"
        ]

        stdout: SplitParser {
            onRead: data => {
                if (!data) return;
                const parts = data.trim().split(";").filter(s => s.length > 0);
                if (parts.length === 0) return;
                const next = [];
                for (let i = 0; i < root.barCount; i++) {
                    const v = i < parts.length ? parseInt(parts[i], 10) : 0;
                    next.push(isNaN(v) ? 0 : Math.max(0.08, Math.min(1.0, v / 100.0)));
                }
                root.bars = next;
            }
        }
    }

    onActiveChanged: {
        if (!active) {
            bars = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        }
    }
}
