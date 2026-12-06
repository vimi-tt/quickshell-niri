import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"
import "../../components"

Scope {
    id: root

    property bool opened: false
    property int xPos: 12
    property int yPos: 40
    property var targetScreen: null

    signal closeRequested()
    signal openSettings()
    signal openWallpaper()
    signal openLauncher()
    signal openLock()
    signal openSession()

    readonly property var menuEntries: [
        { label: "Visão Geral", icon: "overview", shortcut: "", action: "overview" },
        { label: "Launcher de Apps", icon: "apps", shortcut: "Super+Space", action: "launcher" },
        { separator: true },
        { label: "Configurações do Shell...", icon: "settings", shortcut: "Super+,", action: "settings" },
        { label: "Galeria de Wallpapers...", icon: "image", shortcut: "Super+Alt+W", action: "wallpaper" },
        { separator: true },
        { label: "Fechar Janela Ativa", icon: "close", shortcut: "", action: "close_window", disabled: !GlobalMenu.hasWindow },
        { separator: true },
        { label: "Bloquear Tela", icon: "lock", shortcut: "", action: "lock" },
        { label: "Sessão e Energia...", icon: "power", shortcut: "Super+Alt+P", action: "session" }
    ]

    function executeAction(action) {
        root.closeRequested();
        switch (action) {
        case "overview":
            Niri.toggleOverview();
            break;
        case "launcher":
            root.openLauncher();
            break;
        case "settings":
            root.openSettings();
            break;
        case "wallpaper":
            root.openWallpaper();
            break;
        case "close_window":
            if (Niri.focusedWindow && Niri.focusedWindow.id !== undefined) {
                Niri.closeWindow(Niri.focusedWindow.id);
            }
            break;
        case "lock":
            root.openLock();
            break;
        case "session":
            root.openSession();
            break;
        }
    }

    Loader {
        active: root.opened
        sourceComponent: Component {
            PanelWindow {
                id: panel
                screen: root.targetScreen || Quickshell.screens[0]

                property bool entered: false
                Component.onCompleted: panel.entered = true

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }
                color: "transparent"
                exclusiveZone: -1
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "quickshell:systemmenu"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                MouseArea {
                    anchors.fill: parent
                    z: 0
                    onClicked: root.closeRequested()
                }

                Rectangle {
                    id: menuContainer
                    readonly property int menuWidth: 264
                    x: Math.max(8, Math.min(panel.width - menuWidth - 8, root.xPos))
                    y: Math.max(8, Math.min(panel.height - height - 8, root.yPos))
                    width: menuWidth
                    height: col.implicitHeight + 12
                    z: 1
                    radius: Tokens.radiusMd
                    color: Colors.withAlpha(Colors.surfaceContainerHigh, Math.max(0.94, Settings.surfaceOpacity))
                    border.width: 1
                    border.color: Colors.withAlpha(Colors.outlineVariant, 0.85)
                    clip: true

                    opacity: (root.opened && panel.entered) ? 1.0 : 0.0
                    scale: (root.opened && panel.entered) ? 1.0 : 0.96
                    transformOrigin: Item.TopLeft

                    Behavior on opacity {
                        NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {}
                    }

                    ColumnLayout {
                        id: col
                        x: 0
                        y: 6
                        width: menuContainer.width
                        spacing: 2

                        Repeater {
                            model: root.menuEntries

                            delegate: Item {
                                id: row
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: modelData.separator ? 9 : 30

                                readonly property bool isDisabled: modelData.disabled === true
                                readonly property bool isHovered: rowMouse.containsMouse && !isDisabled

                                Rectangle {
                                    visible: row.modelData.separator === true
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 1
                                    color: Colors.withAlpha(Colors.outlineVariant, 0.7)
                                }

                                Rectangle {
                                    visible: !row.modelData.separator
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    radius: Tokens.radiusXs
                                    color: row.isHovered ? Colors.primaryContainer : "transparent"

                                    Behavior on color {
                                        ColorAnimation { duration: Tokens.animInstant }
                                    }
                                }

                                RowLayout {
                                    visible: !row.modelData.separator
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    spacing: 10

                                    M3Icon {
                                        name: row.modelData.icon || ""
                                        size: 15
                                        color: row.isDisabled
                                            ? Colors.withAlpha(Colors.onSurfaceColor, Tokens.stateDisabled)
                                            : (row.isHovered ? Colors.onPrimaryContainerColor : Colors.onSurfaceVariant)
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: row.modelData.label || ""
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: Tokens.typeBodyMedium
                                        font.weight: row.isHovered ? Font.Medium : Font.Normal
                                        color: row.isDisabled
                                            ? Colors.withAlpha(Colors.onSurfaceColor, Tokens.stateDisabled)
                                            : (row.isHovered ? Colors.onPrimaryContainerColor : Colors.onSurfaceColor)
                                        elide: Text.ElideRight
                                        renderType: Text.NativeRendering
                                    }

                                    Text {
                                        visible: !!(row.modelData.shortcut && row.modelData.shortcut !== "")
                                        text: row.modelData.shortcut || ""
                                        font.family: Tokens.fontMono
                                        font.pixelSize: 11
                                        color: row.isDisabled
                                            ? Colors.withAlpha(Colors.onSurfaceColor, Tokens.stateDisabled)
                                            : (row.isHovered ? Colors.withAlpha(Colors.onPrimaryContainerColor, 0.85) : Colors.onSurfaceVariant)
                                        renderType: Text.NativeRendering
                                    }
                                }

                                MouseArea {
                                    id: rowMouse
                                    visible: !row.modelData.separator
                                    anchors.fill: parent
                                    hoverEnabled: !row.isDisabled
                                    enabled: !row.isDisabled
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.executeAction(row.modelData.action)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
