pragma Singleton
import QtQuick

QtObject {
    function keySymbol(key) {
        switch (key) {
        case "plus": return "+"
        case "minus": return "-"
        case "Left": return "←"
        case "Right": return "→"
        case "Up": return "↑"
        case "Down": return "↓"
        case "Delete": return "Del"
        case "Return": return "Enter"
        case "Tab": return "Tab"
        case "space": return "Space"
        case "grave": return "`"
        case "slash": return "/"
        case "bar": return "|"
        case "comma": return ","
        case "Page_Down": return "PgDn"
        case "Page_Up": return "PgUp"
        default: return key
        }
    }

    function format(mods, key) {
        const parts = []
        const m = mods || ""
        if (m.indexOf("SUPER") !== -1) parts.push("Super")
        if (m.indexOf("CTRL") !== -1) parts.push("Ctrl")
        if (m.indexOf("ALT") !== -1) parts.push("Alt")
        if (m.indexOf("SHIFT") !== -1) parts.push("Shift")
        const k = keySymbol(key)
        if (k) parts.push(k)
        return parts.join("+")
    }

    function formatChord(chord) {
        const parts = []
        for (let i = 0; i < chord.length; i++) {
            parts.push(format(chord[i].mods, chord[i].key))
        }
        return parts.join(" ")
    }
}
