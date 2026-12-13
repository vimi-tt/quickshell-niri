pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Paleta reativa ObsidianUI (Dark Monochrome + Accent) — atualizada ao vivo pelo Matugen
Singleton {
    id: root

    readonly property string paletteFile: (Quickshell.env("HOME") || "/home/vimi") + "/.config/quickshell/palette.json"

    property color primary: "#fafafa"
    property color onPrimaryColor: "#09090b"
    property color primaryContainer: "#27272a"
    property color onPrimaryContainerColor: "#fafafa"

    property color secondary: "#d4d4d8"
    property color onSecondaryColor: "#18181b"
    property color secondaryContainer: "#1f1f23"
    property color onSecondaryContainerColor: "#e4e4e7"

    property color tertiary: "#8cb4ff"
    property color onTertiaryColor: "#09090b"
    property color tertiaryContainer: "#1e293b"
    property color onTertiaryContainerColor: "#dbeafe"

    property color surface: "#09090b"
    property color surfaceDim: "#09090b"
    property color surfaceContainerLowest: "#050507"
    property color surfaceContainerLow: "#0f0f12"
    property color surfaceContainer: "#141418"
    property color surfaceContainerHigh: "#1c1c21"
    property color surfaceContainerHighest: "#27272a"

    property color onSurfaceColor: "#fafafa"
    property color onSurfaceVariant: "#a1a1aa"
    property color outline: "#52525b"
    property color outlineVariant: "#27272a"

    property color inverseSurface: "#fafafa"
    property color inverseOnSurface: "#18181b"

    property color error: "#f87171"
    property color onErrorColor: "#450a0a"
    property color errorContainer: "#7f1d1d"
    property color onErrorContainerColor: "#fee2e2"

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
