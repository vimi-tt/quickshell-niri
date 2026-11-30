pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Paleta reativa Material 3 (Dark) — atualizada ao vivo pelo Matugen
Singleton {
    id: root

    readonly property string paletteFile: (Quickshell.env("HOME") || "/home/vimi") + "/.config/quickshell/palette.json"

    property color primary: "#d0bcff"
    property color onPrimaryColor: "#381e72"
    property color primaryContainer: "#4f378b"
    property color onPrimaryContainerColor: "#eaddff"

    property color secondary: "#ccc2dc"
    property color onSecondaryColor: "#332d41"
    property color secondaryContainer: "#4a4458"
    property color onSecondaryContainerColor: "#e8def8"

    property color tertiary: "#efb8c8"
    property color onTertiaryColor: "#492532"
    property color tertiaryContainer: "#633b48"
    property color onTertiaryContainerColor: "#ffd8e4"

    property color surface: "#141218"
    property color surfaceDim: "#141218"
    property color surfaceContainerLowest: "#0f0d13"
    property color surfaceContainerLow: "#1d1b20"
    property color surfaceContainer: "#211f26"
    property color surfaceContainerHigh: "#2b2930"
    property color surfaceContainerHighest: "#36343b"

    property color onSurfaceColor: "#e6e0e9"
    property color onSurfaceVariant: "#cac4d0"
    property color outline: "#938f99"
    property color outlineVariant: "#49454f"

    property color inverseSurface: "#e6e0e9"
    property color inverseOnSurface: "#322f35"

    property color error: "#f2b8b5"
    property color onErrorColor: "#601410"
    property color errorContainer: "#8c1d18"
    property color onErrorContainerColor: "#f9dedc"

    readonly property color scrim: "#000000"

    Behavior on primary { ColorAnimation { duration: 360 } }
    Behavior on primaryContainer { ColorAnimation { duration: 360 } }
    Behavior on secondary { ColorAnimation { duration: 360 } }
    Behavior on tertiary { ColorAnimation { duration: 360 } }

    Component.onCompleted: {
        if (!loadPaletteProc.running) loadPaletteProc.running = true;
    }

    function _pickHex(colorsObj, key) {
        if (!colorsObj || !colorsObj[key]) return "";
        const entry = colorsObj[key];
        if (typeof entry === "string") return entry;
        if (entry.dark && entry.dark.color) return entry.dark.color;
        if (entry.default && entry.default.color) return entry.default.color;
        if (entry.default && entry.default.hex) return entry.default.hex;
        return "";
    }

    function applyMatugenColors(colorsObj, persist) {
        if (!colorsObj || typeof colorsObj !== "object") return;
        const map = {
            primary: "primary",
            onPrimaryColor: "on_primary",
            primaryContainer: "primary_container",
            onPrimaryContainerColor: "on_primary_container",
            secondary: "secondary",
            onSecondaryColor: "on_secondary",
            secondaryContainer: "secondary_container",
            onSecondaryContainerColor: "on_secondary_container",
            tertiary: "tertiary",
            onTertiaryColor: "on_tertiary",
            tertiaryContainer: "tertiary_container",
            onTertiaryContainerColor: "on_tertiary_container",
            surface: "surface",
            surfaceDim: "surface_dim",
            surfaceContainerLowest: "surface_container_lowest",
            surfaceContainerLow: "surface_container_low",
            surfaceContainer: "surface_container",
            surfaceContainerHigh: "surface_container_high",
            surfaceContainerHighest: "surface_container_highest",
            onSurfaceColor: "on_surface",
            onSurfaceVariant: "on_surface_variant",
            outline: "outline",
            outlineVariant: "outline_variant",
            inverseSurface: "inverse_surface",
            inverseOnSurface: "inverse_on_surface",
            error: "error",
            onErrorColor: "on_error",
            errorContainer: "error_container",
            onErrorContainerColor: "on_error_container"
        };

        const flat = {};
        const keys = Object.keys(map);
        for (let i = 0; i < keys.length; i++) {
            const prop = keys[i];
            const mKey = map[prop];
            const hex = _pickHex(colorsObj, mKey) || _pickHex(colorsObj, prop);
            if (hex) {
                root[prop] = hex;
                flat[prop] = hex;
            }
        }

        if (persist !== false && Object.keys(flat).length > 0) {
            Quickshell.execDetached([
                "sh", "-c",
                "printf '%s\\n' \"$1\" > \"$2\"",
                "_", JSON.stringify(flat, null, 2), root.paletteFile
            ]);
        }
    }

    function withAlpha(col, alpha) {
        return Qt.rgba(col.r, col.g, col.b, alpha);
    }

    Process {
        id: loadPaletteProc
        command: ["sh", "-c", "[ -r \"$1\" ] && cat \"$1\" || echo ''", "_", root.paletteFile]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (!raw) return;
                try {
                    const parsed = JSON.parse(raw);
                    root.applyMatugenColors(parsed, false);
                } catch (e) {
                    // Mantém paleta padrão
                }
            }
        }
    }
}
