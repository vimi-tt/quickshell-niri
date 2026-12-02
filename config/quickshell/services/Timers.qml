pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    property bool active: false
    property bool running: false
    property string label: "Timer"
    property int totalSeconds: 0
    property int remainingSeconds: 0

    signal finished(string timerLabel)

    readonly property real progress: totalSeconds > 0
        ? Math.max(0.0, Math.min(1.0, 1.0 - (remainingSeconds / totalSeconds)))
        : 0.0

    readonly property string remainingText: {
        const s = Math.max(0, remainingSeconds);
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const sec = s % 60;
        if (h > 0) {
            return h + ":" + String(m).padStart(2, "0") + ":" + String(sec).padStart(2, "0");
        }
        return String(m).padStart(2, "0") + ":" + String(sec).padStart(2, "0");
    }

    function startPreset(minutes, customLabel) {
        const secs = Math.max(1, Math.round(minutes * 60));
        label = customLabel || (minutes + " min");
        totalSeconds = secs;
        remainingSeconds = secs;
        active = true;
        running = true;
    }

    function togglePause() {
        if (!active) return;
        running = !running;
    }

    function addMinute() {
        if (!active) return;
        totalSeconds += 60;
        remainingSeconds += 60;
    }

    function stop() {
        running = false;
        active = false;
        totalSeconds = 0;
        remainingSeconds = 0;
    }

    Timer {
        interval: 1000
        running: root.active && root.running
        repeat: true
        onTriggered: {
            if (root.remainingSeconds > 1) {
                root.remainingSeconds -= 1;
            } else {
                const doneLabel = root.label;
                root.stop();
                root.finished(doneLabel);
                Quickshell.execDetached([
                    "sh", "-c",
                    "command -v paplay >/dev/null 2>&1 && paplay /usr/share/sounds/freedesktop/stereo/complete.oga 2>/dev/null || true"
                ]);
            }
        }
    }
}
