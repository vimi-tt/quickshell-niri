pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    property string currentKey: ""
    property var lines: []
    property bool hasSynced: false
    property string currentLine: ""
    property bool loading: false

    function _parseLrc(lrcText) {
        if (!lrcText) return [];
        const rawLines = lrcText.split("\n");
        const parsed = [];
        const re = /\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]/g;

        for (let i = 0; i < rawLines.length; i++) {
            const raw = rawLines[i];
            re.lastIndex = 0;
            const timestamps = [];
            let m;
            while ((m = re.exec(raw)) !== null) {
                const mins = parseInt(m[1], 10) || 0;
                const secs = parseInt(m[2], 10) || 0;
                const msRaw = m[3] || "0";
                const frac = msRaw.length === 3
                    ? parseInt(msRaw, 10) / 1000.0
                    : parseInt(msRaw, 10) / 100.0;
                timestamps.push(mins * 60 + secs + frac);
            }
            if (timestamps.length === 0) continue;
            const text = raw.replace(re, "").trim();
            for (let t = 0; t < timestamps.length; t++) {
                parsed.push({ time: timestamps[t], text: text });
            }
        }
        parsed.sort((a, b) => a.time - b.time);
        return parsed;
    }

    function syncTrack(title, artist, durationSec) {
        const cleanTitle = (title || "").trim();
        const cleanArtist = (artist || "").trim();
        if (!cleanTitle) {
            currentKey = "";
            lines = [];
            hasSynced = false;
            currentLine = "";
            return;
        }

        const key = cleanArtist + "|" + cleanTitle;
        if (key === currentKey) return;

        currentKey = key;
        lines = [];
        hasSynced = false;
        currentLine = "";
        loading = true;

        const qTitle = encodeURIComponent(cleanTitle);
        const qArtist = encodeURIComponent(cleanArtist);
        let url = "https://lrclib.net/api/get?track_name=" + qTitle;
        if (cleanArtist) url += "&artist_name=" + qArtist;
        if (durationSec && durationSec > 5) url += "&duration=" + Math.round(durationSec);

        const req = new XMLHttpRequest();
        req.onreadystatechange = function() {
            if (req.readyState !== XMLHttpRequest.DONE) return;
            if (root.currentKey !== key) return;
            root.loading = false;

            if (req.status === 200) {
                try {
                    const data = JSON.parse(req.responseText);
                    if (data && data.syncedLyrics) {
                        const parsed = root._parseLrc(data.syncedLyrics);
                        if (parsed.length > 0) {
                            root.lines = parsed;
                            root.hasSynced = true;
                            return;
                        }
                    }
                } catch (e) {}
            }
            root._searchFallback(key, cleanTitle, cleanArtist);
        };
        req.open("GET", url);
        req.setRequestHeader("User-Agent", "quickshell-niri/1.0");
        req.send();
    }

    function _searchFallback(key, title, artist) {
        const q = encodeURIComponent((artist ? artist + " " : "") + title);
        const url = "https://lrclib.net/api/search?q=" + q;
        const req = new XMLHttpRequest();
        req.onreadystatechange = function() {
            if (req.readyState !== XMLHttpRequest.DONE) return;
            if (root.currentKey !== key) return;
            if (req.status !== 200) return;
            try {
                const arr = JSON.parse(req.responseText);
                if (!Array.isArray(arr)) return;
                for (let i = 0; i < arr.length; i++) {
                    if (arr[i] && arr[i].syncedLyrics) {
                        const parsed = root._parseLrc(arr[i].syncedLyrics);
                        if (parsed.length > 0) {
                            root.lines = parsed;
                            root.hasSynced = true;
                            return;
                        }
                    }
                }
            } catch (e) {}
        };
        req.open("GET", url);
        req.setRequestHeader("User-Agent", "quickshell-niri/1.0");
        req.send();
    }

    function updatePosition(posSec) {
        if (!hasSynced || lines.length === 0) {
            if (currentLine !== "") currentLine = "";
            return;
        }
        const t = posSec || 0;
        let idx = -1;
        for (let i = 0; i < lines.length; i++) {
            if (lines[i].time <= t + 0.15) idx = i;
            else break;
        }
        const nextText = idx >= 0 ? (lines[idx].text || "") : "";
        if (currentLine !== nextText) currentLine = nextText;
    }
}
