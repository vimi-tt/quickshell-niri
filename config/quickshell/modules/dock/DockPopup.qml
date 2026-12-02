import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../theme"
import "../../services"
import "../../components"

// Popover unificado da Dock: lista de janelas ("windows"), menu de contexto ("menu") ou Lixeira ("trash")
Rectangle {
    id: root

    property string mode: "" // "" | "windows" | "menu" | "trash"
    property string appId: ""
    property var openWindows: []
    property bool isPinned: false
    property real anchorCenterX: 0
    property real maxParentWidth: 1200

    property bool confirmEmptyTrash: false

    signal requestClose()
    signal popupHovered(bool active)

    readonly property bool isOpen: mode !== ""
    readonly property int targetWidth: mode === "windows" ? 276 : 228

    onModeChanged: confirmEmptyTrash = false

    Timer {
        id: trashConfirmTimer
        interval: 3500
        repeat: false
        onTriggered: root.confirmEmptyTrash = false
    }

    width: targetWidth
    height: contentCol.implicitHeight + 20
    x: Math.max(12, Math.min(maxParentWidth - width - 12, anchorCenterX - width / 2))
    radius: Tokens.radiusLg
    color: Tokens.islandBg
    border.width: 1
    border.color: Tokens.islandBorder

    opacity: isOpen ? 1.0 : 0.0
    scale: isOpen ? 1.0 : 0.94
    visible: opacity > 0.01

    Behavior on opacity { NumberAnimation { duration: Tokens.animInstant; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }
    Behavior on x { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }

    HoverHandler {
        id: popHover
        onHoveredChanged: root.popupHovered(hovered)
    }

    // Absorve cliques dentro do popover para não fechar pelo scrim
    MouseArea {
        anchors.fill: parent
        onClicked: {}
    }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 10
        spacing: 6

        // =====================================================================
        // MODO 1: Preview / Lista de Janelas Abertas do App
        // =====================================================================
        ColumnLayout {
            visible: root.mode === "windows"
            Layout.fillWidth: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                IconImage {
                    source: Apps.iconFor(root.appId)
                    implicitSize: 18
                }

                Text {
                    text: Apps.nameFor(root.appId)
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeLabelLarge
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                // Abrir nova janela
                Rectangle {
                    implicitWidth: 24
                    implicitHeight: 24
                    radius: Tokens.radiusFull
                    color: Tokens.islandCardBg
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.07)

                    M3StateLayer {
                        hovered: newWinMouse.containsMouse
                        pressed: newWinMouse.pressed
                        stateColor: Tokens.islandText
                    }

                    M3Icon {
                        anchors.centerIn: parent
                        name: "plus"
                        size: 13
                        color: Tokens.islandText
                    }

                    MouseArea {
                        id: newWinMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Apps.launch(root.appId);
                            root.requestClose();
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Qt.rgba(1, 1, 1, 0.08)
            }

            Repeater {
                model: root.openWindows

                delegate: Rectangle {
                    id: winItem
                    required property var modelData
                    readonly property bool focused: !!(modelData.is_focused || (Niri.focusedWindow && Niri.focusedWindow.id === modelData.id))
                    readonly property int wsIdx: Niri.workspaceIndexForId(modelData.workspace_id)

                    Layout.fillWidth: true
                    implicitHeight: 38
                    radius: Tokens.radiusSm
                    color: focused ? Colors.withAlpha(Colors.primary, 0.18) : Tokens.islandCardBg
                    border.width: 1
                    border.color: focused ? Colors.withAlpha(Colors.primary, 0.35) : Qt.rgba(1, 1, 1, 0.05)

                    M3StateLayer {
                        hovered: winFocusMouse.containsMouse && !winCloseMouse.containsMouse
                        pressed: winFocusMouse.pressed
                        stateColor: Tokens.islandText
                    }

                    MouseArea {
                        id: winFocusMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Niri.focusWindow(winItem.modelData.id);
                            root.requestClose();
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 6
                        spacing: 8

                        Rectangle {
                            implicitWidth: 6
                            implicitHeight: 6
                            radius: Tokens.radiusFull
                            color: winItem.focused ? Colors.primary : Tokens.islandSubtext
                        }

                        Text {
                            text: winItem.modelData.title || Apps.nameFor(root.appId)
                            color: Tokens.islandText
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.typeLabelMedium
                            font.weight: winItem.focused ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            visible: winItem.wsIdx > 0
                            implicitWidth: wsBadgeTxt.implicitWidth + 10
                            implicitHeight: 18
                            radius: Tokens.radiusFull
                            color: Qt.rgba(1, 1, 1, 0.08)

                            Text {
                                id: wsBadgeTxt
                                anchors.centerIn: parent
                                text: "W" + winItem.wsIdx
                                color: Tokens.islandSubtext
                                font.family: Tokens.fontMono
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                            }
                        }

                        Rectangle {
                            implicitWidth: 22
                            implicitHeight: 22
                            radius: Tokens.radiusFull
                            color: winCloseMouse.containsMouse ? Colors.errorContainer : "transparent"

                            M3Icon {
                                anchors.centerIn: parent
                                name: "close"
                                size: 12
                                color: winCloseMouse.containsMouse ? Colors.onErrorContainerColor : Tokens.islandSubtext
                            }

                            MouseArea {
                                id: winCloseMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    mouse.accepted = true;
                                    Niri.closeWindow(winItem.modelData.id);
                                    if (root.openWindows.length <= 1) root.requestClose();
                                }
                            }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // MODO 2: Menu de Contexto (Botão Direito)
        // =====================================================================
        ColumnLayout {
            visible: root.mode === "menu"
            Layout.fillWidth: true
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 2
                spacing: 8

                IconImage {
                    source: Apps.iconFor(root.appId)
                    implicitSize: 18
                }

                Text {
                    text: Apps.nameFor(root.appId)
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeLabelLarge
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Qt.rgba(1, 1, 1, 0.08)
            }

            // Nova janela
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 34
                radius: Tokens.radiusSm
                color: "transparent"

                M3StateLayer {
                    hovered: mNewMouse.containsMouse
                    pressed: mNewMouse.pressed
                    stateColor: Tokens.islandText
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 9
                    M3Icon { name: "plus"; size: 14; color: Tokens.islandText }
                    Text {
                        text: root.openWindows.length > 0 ? "Nova janela" : "Abrir"
                        color: Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.typeBodySmall
                        font.weight: Font.Medium
                        Layout.fillWidth: true
                    }
                }

                MouseArea {
                    id: mNewMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Apps.launch(root.appId);
                        root.requestClose();
                    }
                }
            }

            // Reordenar na Dock (← / →) quando fixado
            RowLayout {
                visible: root.isPinned
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    readonly property bool canLeft: Apps.canMovePinned(root.appId, -1)
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: Tokens.radiusSm
                    color: Tokens.islandCardBg
                    opacity: canLeft ? 1.0 : 0.4

                    M3StateLayer {
                        hovered: moveLeftMouse.containsMouse && parent.canLeft
                        pressed: moveLeftMouse.pressed && parent.canLeft
                        stateColor: Tokens.islandText
                    }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 4
                        M3Icon { name: "chevron_left"; size: 12; color: Tokens.islandText }
                        Text {
                            text: "Mover"
                            color: Tokens.islandText
                            font.family: Tokens.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: moveLeftMouse
                        anchors.fill: parent
                        enabled: parent.canLeft
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: Apps.movePinned(root.appId, -1)
                    }
                }

                Rectangle {
                    readonly property bool canRight: Apps.canMovePinned(root.appId, 1)
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: Tokens.radiusSm
                    color: Tokens.islandCardBg
                    opacity: canRight ? 1.0 : 0.4

                    M3StateLayer {
                        hovered: moveRightMouse.containsMouse && parent.canRight
                        pressed: moveRightMouse.pressed && parent.canRight
                        stateColor: Tokens.islandText
                    }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 4
                        Text {
                            text: "Mover"
                            color: Tokens.islandText
                            font.family: Tokens.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                        M3Icon { name: "chevron_right"; size: 12; color: Tokens.islandText }
                    }

                    MouseArea {
                        id: moveRightMouse
                        anchors.fill: parent
                        enabled: parent.canRight
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: Apps.movePinned(root.appId, 1)
                    }
                }
            }

            // Fixar / Desafixar
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 34
                radius: Tokens.radiusSm
                color: "transparent"

                M3StateLayer {
                    hovered: mPinMouse.containsMouse
                    pressed: mPinMouse.pressed
                    stateColor: Tokens.islandText
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 9
                    M3Icon {
                        name: root.isPinned ? "unpin" : "pin"
                        size: 14
                        color: root.isPinned ? Tokens.islandSubtext : Colors.primary
                    }
                    Text {
                        text: root.isPinned ? "Desafixar da Dock" : "Fixar na Dock"
                        color: Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.typeBodySmall
                        font.weight: Font.Medium
                        Layout.fillWidth: true
                    }
                }

                MouseArea {
                    id: mPinMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Apps.togglePin(root.appId);
                        root.requestClose();
                    }
                }
            }

            // Fechar janela(s) abertas
            Rectangle {
                visible: root.openWindows.length > 0
                Layout.fillWidth: true
                implicitHeight: 34
                radius: Tokens.radiusSm
                color: mCloseMouse.containsMouse ? Colors.errorContainer : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 9
                    M3Icon {
                        name: "close"
                        size: 14
                        color: mCloseMouse.containsMouse ? Colors.onErrorContainerColor : Colors.error
                    }
                    Text {
                        text: root.openWindows.length > 1
                            ? ("Fechar todas (" + root.openWindows.length + ")")
                            : "Fechar janela"
                        color: mCloseMouse.containsMouse ? Colors.onErrorContainerColor : Colors.error
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.typeBodySmall
                        font.weight: Font.Medium
                        Layout.fillWidth: true
                    }
                }

                MouseArea {
                    id: mCloseMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        for (const w of root.openWindows) {
                            Niri.closeWindow(w.id);
                        }
                        root.requestClose();
                    }
                }
            }
        }

        // =====================================================================
        // MODO 3: Menu da Lixeira (Trash)
        // =====================================================================
        ColumnLayout {
            visible: root.mode === "trash"
            Layout.fillWidth: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                M3Icon { name: "trash_can"; size: 15; color: Trash.isEmpty ? Tokens.islandSubtext : Colors.primary }
                Text {
                    text: Trash.isEmpty
                        ? "Lixeira vazia"
                        : (Trash.itemCount + (Trash.itemCount === 1 ? " item na Lixeira" : " itens na Lixeira"))
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeLabelLarge
                    font.weight: Font.DemiBold
                    Layout.fillWidth: true
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Qt.rgba(1, 1, 1, 0.08)
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 34
                radius: Tokens.radiusSm
                color: "transparent"

                M3StateLayer {
                    hovered: tOpenMouse.containsMouse
                    pressed: tOpenMouse.pressed
                    stateColor: Tokens.islandText
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 9
                    M3Icon { name: "folder"; size: 14; color: Tokens.islandText }
                    Text {
                        text: "Abrir Lixeira"
                        color: Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.typeBodySmall
                        font.weight: Font.Medium
                        Layout.fillWidth: true
                    }
                }

                MouseArea {
                    id: tOpenMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Trash.openTrash();
                        root.requestClose();
                    }
                }
            }

            Rectangle {
                visible: !Trash.isEmpty
                Layout.fillWidth: true
                implicitHeight: 34
                radius: Tokens.radiusSm
                color: root.confirmEmptyTrash
                    ? Colors.error
                    : (tEmptyMouse.containsMouse ? Colors.errorContainer : "transparent")

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 9
                    M3Icon {
                        name: "trash"
                        size: 14
                        color: root.confirmEmptyTrash
                            ? Colors.onErrorColor
                            : (tEmptyMouse.containsMouse ? Colors.onErrorContainerColor : Colors.error)
                    }
                    Text {
                        text: root.confirmEmptyTrash ? "Confirmar esvaziar?" : "Esvaziar Lixeira"
                        color: root.confirmEmptyTrash
                            ? Colors.onErrorColor
                            : (tEmptyMouse.containsMouse ? Colors.onErrorContainerColor : Colors.error)
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.typeBodySmall
                        font.weight: root.confirmEmptyTrash ? Font.Bold : Font.Medium
                        Layout.fillWidth: true
                    }
                }

                MouseArea {
                    id: tEmptyMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.confirmEmptyTrash) {
                            root.confirmEmptyTrash = false;
                            trashConfirmTimer.stop();
                            Trash.emptyTrash();
                            root.requestClose();
                        } else {
                            root.confirmEmptyTrash = true;
                            trashConfirmTimer.restart();
                        }
                    }
                }
            }
        }
    }
}
