pragma Singleton
import QtQuick

// Template matugen -> gere em config/quickshell/theme/Colors.qml
QtObject {
    readonly property color primary: "{{colors.primary.default.hex}}"
    readonly property color onPrimaryColor: "{{colors.on_primary.default.hex}}"
    readonly property color primaryContainer: "{{colors.primary_container.default.hex}}"
    readonly property color onPrimaryContainerColor: "{{colors.on_primary_container.default.hex}}"

    readonly property color secondary: "{{colors.secondary.default.hex}}"
    readonly property color onSecondaryColor: "{{colors.on_secondary.default.hex}}"
    readonly property color secondaryContainer: "{{colors.secondary_container.default.hex}}"
    readonly property color onSecondaryContainerColor: "{{colors.on_secondary_container.default.hex}}"

    readonly property color tertiary: "{{colors.tertiary.default.hex}}"
    readonly property color onTertiaryColor: "{{colors.on_tertiary.default.hex}}"
    readonly property color tertiaryContainer: "{{colors.tertiary_container.default.hex}}"
    readonly property color onTertiaryContainerColor: "{{colors.on_tertiary_container.default.hex}}"

    readonly property color surface: "{{colors.surface.default.hex}}"
    readonly property color surfaceDim: "{{colors.surface_dim.default.hex}}"
    readonly property color surfaceContainerLowest: "{{colors.surface_container_lowest.default.hex}}"
    readonly property color surfaceContainerLow: "{{colors.surface_container_low.default.hex}}"
    readonly property color surfaceContainer: "{{colors.surface_container.default.hex}}"
    readonly property color surfaceContainerHigh: "{{colors.surface_container_high.default.hex}}"
    readonly property color surfaceContainerHighest: "{{colors.surface_container_highest.default.hex}}"

    readonly property color onSurfaceColor: "{{colors.on_surface.default.hex}}"
    readonly property color onSurfaceVariant: "{{colors.on_surface_variant.default.hex}}"
    readonly property color outline: "{{colors.outline.default.hex}}"
    readonly property color outlineVariant: "{{colors.outline_variant.default.hex}}"

    readonly property color inverseSurface: "{{colors.inverse_surface.default.hex}}"
    readonly property color inverseOnSurface: "{{colors.inverse_on_surface.default.hex}}"

    readonly property color error: "{{colors.error.default.hex}}"
    readonly property color onErrorColor: "{{colors.on_error.default.hex}}"
    readonly property color errorContainer: "{{colors.error_container.default.hex}}"
    readonly property color onErrorContainerColor: "{{colors.on_error_container.default.hex}}"

    readonly property color scrim: "#000000"

    function withAlpha(col, alpha) {
        return Qt.rgba(col.r, col.g, col.b, alpha);
    }
}
