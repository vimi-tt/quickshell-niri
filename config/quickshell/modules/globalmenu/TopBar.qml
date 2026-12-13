import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"
import "../../components"

PanelWindow {
    id: root

    signal openSettings()
    signal openWallpaper()
    signal openLauncher()
    signal openLock()
    signal openSession()

    property bool systemMenuOpen: false
    property string currentDate: Qt.formatDate(new Date(), "ddd, d MMM")

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: root.currentDate = Qt.formatDate(new Date(), "ddd, d MMM")
    }

    readonly property bool suppressedForFullscreenOrGame: Settings.hideInFullscreenOrGames
        && Niri.hasFullscreenOrGameOnOutput(
            screen ? screen.name : "",
            screen ? screen.width : 0,
            screen ? screen.height : 0
        )

    visible: Settings.globalMenuEnabled && !suppressedForFullscreenOrGame

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 32
    exclusiveZone: visible ? 32 : 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell:topbar"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Máscara de entrada restrita às pílulas laterais para não bloquear a Dynamic Island no centro
    mask: Region {
        item: leftRow
        Region { item: rightPill }
    }

    RowLayout {
        id: leftRow
        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        // Pílula 1: Botão do menu do sistema (estilo Mac/Island)
        Rectangle {
            id: sysPill
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: 32
            implicitHeight: 26
            radius: Tokens.radiusSm
            color: root.systemMenuOpen
                ? Colors.primaryContainer
                : (sysMouse.containsMouse
                    ? Colors.withAlpha(Tokens.islandCardAltBg, Math.max(0.92, Settings.surfaceOpacity))
                    : Colors.withAlpha(Tokens.islandBg, Math.max(0.90, Settings.surfaceOpacity)))
            border.width: Settings.effectiveBorderOpacity > 0.005 ? 1 : 0
            border.color: Qt.rgba(1, 1, 1, Settings.effectiveBorderOpacity)

            Behavior on color {
                ColorAnimation { duration: Tokens.animInstant }
            }

            M3Icon {
                anchors.centerIn: parent
                name: "apps"
                size: 14
                color: root.systemMenuOpen ? Colors.onPrimaryContainerColor : Colors.primary
            }

            MouseArea {
                id: sysMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    menuBar.closeAll();
                    root.systemMenuOpen = !root.systemMenuOpen;
                }
            }
        }

        // Pílula 2: App ativo + Menu Global (expande conforme as opções)
        Rectangle {
            id: menuPill
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: menuPillRow.implicitWidth + 16
            implicitHeight: 26
            radius: Tokens.radiusSm
            clip: true
            color: Colors.withAlpha(Tokens.islandBg, Math.max(0.90, Settings.surfaceOpacity))
            border.width: Settings.effectiveBorderOpacity > 0.005 ? 1 : 0
            border.color: Qt.rgba(1, 1, 1, Settings.effectiveBorderOpacity)

            Behavior on implicitWidth {
                SpringAnimation {
                    spring: Settings.springStiffness
                    damping: Settings.springDamping
                    epsilon: 0.5
                }
            }

            RowLayout {
                id: menuPillRow
                anchors.centerIn: parent
                spacing: 6

                // Nome do aplicativo ativo alinhado com os itens de função
                Item {
                    id: appNameBox
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: appNameLabel.implicitWidth + 6
                    implicitHeight: 20

                    Text {
                        id: appNameLabel
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, 148)
                        text: GlobalMenu.appName
                        color: Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        renderType: Text.NativeRendering
                    }
                }

                // Separador sutil entre nome do app e funções
                Rectangle {
                    visible: GlobalMenu.hasWindow && GlobalMenu.menus.length > 0
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 1
                    implicitHeight: 12
                    color: Qt.rgba(1, 1, 1, 0.16)
                }

                // Menu global contextual por aplicativo
                GlobalMenuBar {
                    id: menuBar
                    Layout.alignment: Qt.AlignVCenter
                    targetScreen: root.screen
                    popupY: root.implicitHeight + 2
                    availableWidth: Math.max(
                        80,
                        (root.width / 2) - (Tokens.islandLiveWidth / 2) - sysPill.width - appNameBox.width - 64
                    )

                    onOpenIndexChanged: {
                        if (menuBar.openIndex !== -1) {
                            root.systemMenuOpen = false;
                        }
                    }
                }
            }
        }
    }

    // Pílula direita: Data compacta + Bateria (%)
    Rectangle {
        id: rightPill
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: rightRow.implicitWidth + 20
        implicitHeight: 26
        radius: Tokens.radiusSm
        color: Colors.withAlpha(Tokens.islandBg, Math.max(0.90, Settings.surfaceOpacity))
        border.width: Settings.effectiveBorderOpacity > 0.005 ? 1 : 0
        border.color: Qt.rgba(1, 1, 1, Settings.effectiveBorderOpacity)

        RowLayout {
            id: rightRow
            anchors.centerIn: parent
            spacing: 8

            RowLayout {
                spacing: 5

                M3Icon {
                    Layout.alignment: Qt.AlignVCenter
                    name: "calendar"
                    size: 13
                    color: Colors.primary
                }

                Text {
                    Layout.alignment: Qt.AlignVCenter
                    text: root.currentDate
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    verticalAlignment: Text.AlignVCenter
                    renderType: Text.NativeRendering
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 1
                implicitHeight: 12
                color: Qt.rgba(1, 1, 1, 0.16)
            }

            RowLayout {
                spacing: 4

                M3Icon {
                    Layout.alignment: Qt.AlignVCenter
                    name: System.batteryCharging
                        ? "battery_charging"
                        : (System.batteryPercent <= Settings.batteryWarningThreshold ? "battery_alert" : "battery")
                    size: 14
                    color: System.batteryCharging
                        ? Colors.primary
                        : (System.batteryPercent <= Settings.batteryWarningThreshold ? Colors.error : Tokens.islandText)
                }

                Text {
                    Layout.alignment: Qt.AlignVCenter
                    text: System.batteryPercent + "%"
                    color: System.batteryPercent <= Settings.batteryWarningThreshold && !System.batteryCharging
                        ? Colors.error
                        : Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    verticalAlignment: Text.AlignVCenter
                    renderType: Text.NativeRendering
                }
            }
        }
    }

    SystemMenu {
        id: sysMenu
        targetScreen: root.screen
        opened: root.systemMenuOpen
        xPos: 10
        yPos: root.implicitHeight + 2
        onCloseRequested: root.systemMenuOpen = false
        onOpenSettings: root.openSettings()
        onOpenWallpaper: root.openWallpaper()
        onOpenLauncher: root.openLauncher()
        onOpenLock: root.openLock()
        onOpenSession: root.openSession()
    }
}
