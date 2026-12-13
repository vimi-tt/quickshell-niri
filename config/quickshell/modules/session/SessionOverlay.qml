import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

PanelWindow {
    id: sessionWindow

    property bool active: false
    signal requestClose()
    signal requestLock()

    property int selectedIndex: 0
    property real openProgress: active ? 1.0 : 0.0

    Behavior on openProgress {
        NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutQuint }
    }

    visible: active || openProgress > 0.01
    focusable: true
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusiveZone: 0
    color: "transparent"

    readonly property var actions: [
        { id: "lock",     label: "Bloquear",     key: "L", icon: "lock",   danger: false },
        { id: "suspend",  label: "Suspender",    key: "S", icon: "sleep",  danger: false },
        { id: "reboot",   label: "Reiniciar",    key: "R", icon: "reboot", danger: true  },
        { id: "poweroff", label: "Desligar",     key: "P", icon: "power",  danger: true  },
        { id: "logout",   label: "Sair do Niri", key: "E", icon: "logout", danger: true  }
    ]

    onActiveChanged: {
        if (active) {
            selectedIndex = 0;
            keyCatcher.forceActiveFocus();
        }
    }

    function runAction(actionId) {
        sessionWindow.requestClose();
        switch (actionId) {
            case "lock":     sessionWindow.requestLock(); break;
            case "suspend":  System.suspendSession(); break;
            case "reboot":   System.rebootSession(); break;
            case "poweroff": System.poweroffSession(); break;
            case "logout":   Quickshell.execDetached(["niri", "msg", "action", "quit", "--skip-confirmation"]); break;
        }
    }

    Item {
        id: keyCatcher
        focus: sessionWindow.active

        Keys.onEscapePressed: sessionWindow.requestClose()
        Keys.onLeftPressed: sessionWindow.selectedIndex = (sessionWindow.selectedIndex - 1 + sessionWindow.actions.length) % sessionWindow.actions.length
        Keys.onRightPressed: sessionWindow.selectedIndex = (sessionWindow.selectedIndex + 1) % sessionWindow.actions.length
        Keys.onReturnPressed: sessionWindow.runAction(sessionWindow.actions[sessionWindow.selectedIndex].id)
        Keys.onEnterPressed: sessionWindow.runAction(sessionWindow.actions[sessionWindow.selectedIndex].id)
        Keys.onPressed: event => {
            if (event.key === Qt.Key_L) { sessionWindow.runAction("lock"); event.accepted = true; }
            else if (event.key === Qt.Key_S) { sessionWindow.runAction("suspend"); event.accepted = true; }
            else if (event.key === Qt.Key_R) { sessionWindow.runAction("reboot"); event.accepted = true; }
            else if (event.key === Qt.Key_P) { sessionWindow.runAction("poweroff"); event.accepted = true; }
            else if (event.key === Qt.Key_E) { sessionWindow.runAction("logout"); event.accepted = true; }
        }
    }

    // Scrim fullscreen escuro
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.70 * sessionWindow.openProgress)

        MouseArea {
            anchors.fill: parent
            enabled: sessionWindow.active
            onClicked: sessionWindow.requestClose()
        }
    }

    // Card central Dark Island
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(680, parent.width - 48)
        height: contentCol.implicitHeight + 44
        radius: Tokens.radiusXl
        color: Tokens.islandBg
        border.width: 1
        border.color: Tokens.islandBorder
        opacity: sessionWindow.openProgress
        scale: 0.94 + 0.06 * sessionWindow.openProgress

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        ColumnLayout {
            id: contentCol
            anchors.fill: parent
            anchors.margins: 22
            spacing: 18

            // Cabeçalho
            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: "Sessão & Energia"
                        color: Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                    }

                    Text {
                        text: (Quickshell.env("USER") || "vimi") + " • Use ←/→ + Enter ou a tecla de atalho"
                        color: Tokens.islandSubtext
                        font.family: Tokens.fontFamily
                        font.pixelSize: 11
                    }
                }

                Rectangle {
                    implicitWidth: 36
                    implicitHeight: 24
                    radius: 7
                    color: Qt.rgba(1, 1, 1, 0.06)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.09)

                    Text {
                        anchors.centerIn: parent
                        text: "ESC"
                        color: Tokens.islandSubtext
                        font.family: Tokens.fontMono
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }
                }
            }

            // 5 cartões de ação
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Repeater {
                    model: sessionWindow.actions

                    Rectangle {
                        id: actionCard
                        required property var modelData
                        required property int index
                        readonly property bool focused: sessionWindow.selectedIndex === index
                        readonly property color accent: modelData.danger ? Colors.error : Colors.primary

                        Layout.fillWidth: true
                        implicitHeight: 122
                        radius: 16
                        color: focused ? Colors.withAlpha(accent, 0.16) : Tokens.islandCardBg
                        border.width: focused ? 1.5 : 1
                        border.color: focused ? Colors.withAlpha(accent, 0.65) : Qt.rgba(1, 1, 1, 0.07)

                        Behavior on color { ColorAnimation { duration: Tokens.animInstant } }
                        Behavior on border.color { ColorAnimation { duration: Tokens.animInstant } }

                        M3StateLayer {
                            hovered: cardMouse.containsMouse && !actionCard.focused
                            pressed: cardMouse.pressed
                            stateColor: actionCard.accent
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 10

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: 44
                                implicitHeight: 44
                                radius: 14
                                color: actionCard.focused
                                    ? Colors.withAlpha(actionCard.accent, 0.24)
                                    : Tokens.islandCardAltBg

                                M3Icon {
                                    anchors.centerIn: parent
                                    name: actionCard.modelData.icon
                                    size: 20
                                    color: actionCard.focused ? actionCard.accent : Tokens.islandText
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: actionCard.modelData.label
                                color: Tokens.islandText
                                font.family: Tokens.fontFamily
                                font.pixelSize: 12
                                font.weight: actionCard.focused ? Font.DemiBold : Font.Medium
                            }

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: 22
                                implicitHeight: 18
                                radius: 5
                                color: Qt.rgba(1, 1, 1, 0.06)

                                Text {
                                    anchors.centerIn: parent
                                    text: actionCard.modelData.key
                                    color: Tokens.islandSubtext
                                    font.family: Tokens.fontMono
                                    font.pixelSize: 9
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        MouseArea {
                            id: cardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: sessionWindow.selectedIndex = actionCard.index
                            onClicked: sessionWindow.runAction(actionCard.modelData.id)
                        }
                    }
                }
            }
        }
    }
}
