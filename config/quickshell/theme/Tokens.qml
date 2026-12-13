pragma Singleton
import QtQuick

QtObject {
    // Tipografia (fontes verificadas no sistema)
    readonly property string fontFamily: "Inter Variable"
    readonly property string fontMono: "JetBrainsMono Nerd Font"
    readonly property string fontIcon: "Phosphor"

    // Escala tipográfica Material 3 (px)
    readonly property int typeTitleMedium: 15
    readonly property int typeTitleSmall: 13
    readonly property int typeBodyMedium: 13
    readonly property int typeBodySmall: 12
    readonly property int typeLabelLarge: 13
    readonly property int typeLabelMedium: 12
    readonly property int typeLabelSmall: 11

    // Raios de borda (ObsidianUI — base 0.5rem / 8px)
    readonly property int radiusXs: 4
    readonly property int radiusSm: 8
    readonly property int radiusMd: 10
    readonly property int radiusLg: 14
    readonly property int radiusXl: 18
    readonly property int radiusFull: 999

    // Espaçamentos (grade 4px)
    readonly property int spaceXs: 4
    readonly property int spaceSm: 8
    readonly property int spaceMd: 12
    readonly property int spaceLg: 16
    readonly property int spaceXl: 24

    // State layers ObsidianUI
    readonly property real stateHover: 0.07
    readonly property real stateFocus: 0.12
    readonly property real statePressed: 0.14
    readonly property real stateDisabled: 0.38

    // Superfícies, bordas e paleta ObsidianUI
    readonly property color islandBg: "#09090b"
    readonly property color islandCardBg: "#111114"
    readonly property color islandCardAltBg: "#18181c"
    readonly property color islandBorder: Qt.rgba(1, 1, 1, 0.10)
    readonly property color islandBorderSubtle: Qt.rgba(1, 1, 1, 0.06)
    readonly property color islandBorderStrong: Qt.rgba(1, 1, 1, 0.16)
    readonly property color islandText: "#fafafa"
    readonly property color islandSubtext: "#a1a1aa"

    readonly property int islandIdleWidth: 104
    readonly property int islandIdleHeight: 26
    readonly property int islandLiveHeight: 26
    readonly property int islandLiveWidth: 216
    readonly property int islandHoverWsWidth: 304
    readonly property int islandHoverWsHeight: 42
    readonly property int islandHoverActivityWidth: 336
    readonly property int islandHoverActivityHeight: 94
    readonly property int islandHoverMediaWidth: 372
    readonly property int islandHoverMediaHeight: 132
    readonly property int islandOsdWidth: 284
    readonly property int islandOsdHeight: 44
    readonly property int islandKeyLockWidth: 244
    readonly property int islandKeyLockHeight: 44
    readonly property int islandToastWidth: 316
    readonly property int islandToastHeight: 56
    readonly property int islandNotifWidth: 380
    readonly property int islandNotifHeight: 74
    readonly property int islandExpandedWidth: 476
    readonly property int islandExpandedHeight: 580
    readonly property int islandTopMargin: 8

    // Física Spring (estilo iOS/macOS)
    readonly property real springStiffness: 4.6
    readonly property real springDamping: 0.38
    readonly property real springRadiusStiffness: 5.0
    readonly property real springRadiusDamping: 0.44

    // Dimensões da Dock
    readonly property int dockHeight: 62
    readonly property int dockIconSize: 42
    readonly property int dockBottomMargin: 10

    // Motion Material 3 (durações em ms)
    readonly property int animInstant: 100
    readonly property int animFast: 180
    readonly property int animMedium: 280
    readonly property int animEmphasized: 360
    readonly property int animSlow: 460
}
