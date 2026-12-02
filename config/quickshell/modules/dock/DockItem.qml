import QtQuick
import Quickshell.Widgets
import "../../theme"
import "../../services"
import "../../components"

Item {
    id: root

    required property string appId
    property int dockIndex: 0
    property int hoveredIndex: -1
    property var openWindows: []
    property bool isFocused: false
    property bool isPinned: false
    property bool popupOpen: false

    readonly property bool isRunning: openWindows.length > 0
    readonly property string label: Apps.nameFor(appId)
    readonly property int notifCount: Notifications.countForApp(appId, label)

    // Onda de magnificação estilo Dhruva (ícone focado + vizinhos)
    readonly property int hoverDistance: (Settings.dockMagnification && hoveredIndex >= 0) ? Math.abs(dockIndex - hoveredIndex) : 99
    readonly property real targetScale: {
        if (btnMouse.pressed) return 0.94;
        if (hoverDistance === 0) return 1.24;
        if (hoverDistance === 1) return 1.11;
        if (hoverDistance === 2) return 1.04;
        return 1.0;
    }
    readonly property real targetLiftY: {
        if (btnMouse.pressed) return 1;
        if (hoverDistance === 0) return -7;
        if (hoverDistance === 1) return -3;
        if (hoverDistance === 2) return -1;
        return 0;
    }

    property real launchBounceY: 0

    signal itemHovered(int idx, bool active)
    signal requestContextMenu(string appId, var openWindows, bool isPinned, real centerX)
    signal requestWindowPreview(string appId, var openWindows, real centerX)

    implicitWidth: Settings.dockIconSize + (hoverDistance === 0 ? 10 : (hoverDistance === 1 ? 4 : 0))
    implicitHeight: Settings.dockIconSize
    z: hoverDistance === 0 ? 5 : (hoverDistance === 1 ? 2 : 0)

    Behavior on implicitWidth {
        SpringAnimation { spring: 5.5; damping: 0.45; epsilon: 0.25 }
    }

    SequentialAnimation {
        id: bounceAnim
        NumberAnimation { target: root; property: "launchBounceY"; to: -11; duration: 150; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "launchBounceY"; to: 0; duration: 160; easing.type: Easing.InQuad }
        NumberAnimation { target: root; property: "launchBounceY"; to: -5; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "launchBounceY"; to: 0; duration: 120; easing.type: Easing.InQuad }
    }

    // Timer curto para abrir preview de janelas no hover (apenas se o app tiver janelas abertas)
    Timer {
        id: previewTimer
        interval: 360
        repeat: false
        onTriggered: {
            if (btnMouse.containsMouse && root.isRunning) {
                const pos = root.mapToItem(null, root.width / 2, 0);
                root.requestWindowPreview(root.appId, root.openWindows, pos.x);
            }
        }
    }

    // Tooltip limpo (oculto quando popover já está aberto)
    Rectangle {
        id: tooltip
        anchors.bottom: btnBg.top
        anchors.bottomMargin: btnMouse.containsMouse ? 10 : 4
        anchors.horizontalCenter: parent.horizontalCenter
        width: tipText.implicitWidth + 16
        height: 24
        radius: Tokens.radiusFull
        color: Tokens.islandBg
        border.width: 1
        border.color: Tokens.islandBorder
        opacity: (btnMouse.containsMouse && !root.popupOpen) ? 1.0 : 0.0
        visible: opacity > 0.01
        z: 20

        Behavior on opacity { NumberAnimation { duration: Tokens.animInstant; easing.type: Easing.OutCubic } }
        Behavior on anchors.bottomMargin { NumberAnimation { duration: Tokens.animInstant; easing.type: Easing.OutCubic } }

        Text {
            id: tipText
            anchors.centerIn: parent
            text: root.openWindows.length > 1
                ? (root.label + " · " + root.openWindows.length)
                : root.label
            color: Tokens.islandText
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.typeLabelSmall
            font.weight: Font.Medium
        }
    }

    Rectangle {
        id: btnBg
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.targetLiftY + root.launchBounceY
        width: Settings.dockIconSize
        height: Settings.dockIconSize
        radius: root.isFocused ? Tokens.radiusMd : Tokens.radiusSm
        color: root.isFocused
            ? Colors.withAlpha(Colors.primary, 0.22)
            : (btnMouse.containsMouse ? Tokens.islandCardAltBg : Tokens.islandCardBg)
        border.width: 1
        border.color: root.isFocused
            ? Colors.withAlpha(Colors.primary, 0.55)
            : Qt.rgba(1, 1, 1, 0.06)

        scale: root.targetScale

        Behavior on scale {
            SpringAnimation { spring: 5.5; damping: 0.42; epsilon: 0.005 }
        }
        Behavior on anchors.verticalCenterOffset {
            SpringAnimation { spring: 5.5; damping: 0.42; epsilon: 0.2 }
        }
        Behavior on color { ColorAnimation { duration: Tokens.animFast } }
        Behavior on radius { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }

        M3StateLayer {
            hovered: btnMouse.containsMouse
            pressed: btnMouse.pressed
            stateColor: Tokens.islandText
        }

        IconImage {
            anchors.centerIn: parent
            source: Apps.iconFor(root.appId)
            implicitSize: 28
        }

        // Badge numérico de notificações pendentes do app
        Rectangle {
            visible: root.notifCount > 0
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: -3
            anchors.rightMargin: -3
            implicitWidth: Math.max(16, notifBadgeTxt.implicitWidth + 6)
            height: 16
            radius: Tokens.radiusFull
            color: Colors.error

            Text {
                id: notifBadgeTxt
                anchors.centerIn: parent
                text: root.notifCount > 9 ? "9+" : String(root.notifCount)
                color: Colors.onErrorColor
                font.family: Tokens.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }
        }

        WheelHandler {
            enabled: root.openWindows.length > 1
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                if (event.angleDelta.y === 0) return;
                const step = event.angleDelta.y > 0 ? -1 : 1;
                const focusedIdx = root.openWindows.findIndex(w => w.is_focused || (Niri.focusedWindow && Niri.focusedWindow.id === w.id));
                const baseIdx = focusedIdx >= 0 ? focusedIdx : 0;
                const nextIdx = (baseIdx + step + root.openWindows.length) % root.openWindows.length;
                Niri.focusWindow(root.openWindows[nextIdx].id);
            }
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor

            onEntered: {
                root.itemHovered(root.dockIndex, true);
                if (root.isRunning && Settings.dockWindowPreviews) previewTimer.restart();
            }
            onExited: {
                previewTimer.stop();
                root.itemHovered(root.dockIndex, false);
            }

            onClicked: mouse => {
                previewTimer.stop();
                const pos = root.mapToItem(null, root.width / 2, 0);

                if (mouse.button === Qt.RightButton) {
                    root.requestContextMenu(root.appId, root.openWindows, root.isPinned, pos.x);
                    return;
                }

                if (mouse.button === Qt.MiddleButton || !root.isRunning) {
                    bounceAnim.restart();
                    Apps.launch(root.appId);
                    return;
                }

                // Se houver múltiplas janelas e a janela atual já está focada, abre o seletor ou alterna
                if (root.openWindows.length > 1) {
                    const focusedIdx = root.openWindows.findIndex(w => w.is_focused || (Niri.focusedWindow && Niri.focusedWindow.id === w.id));
                    const nextIdx = focusedIdx >= 0 ? (focusedIdx + 1) % root.openWindows.length : 0;
                    Niri.focusWindow(root.openWindows[nextIdx].id);
                } else {
                    Niri.focusWindow(root.openWindows[0].id);
                }
            }
        }
    }

    // Indicador Dhruva de app em execução / focado / múltiplas janelas
    Row {
        visible: root.isRunning
        anchors.bottom: parent.bottom
        anchors.bottomMargin: -6
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 3

        Rectangle {
            width: root.isFocused ? 16 : 5
            height: 3.5
            radius: Tokens.radiusFull
            color: root.isFocused ? Colors.primary : Tokens.islandSubtext
            Behavior on width { SpringAnimation { spring: 5.5; damping: 0.45; epsilon: 0.2 } }
            Behavior on color { ColorAnimation { duration: Tokens.animFast } }
        }

        // Segundo ponto discreto quando há mais de 1 janela aberta do mesmo app
        Rectangle {
            visible: root.openWindows.length > 1
            width: 3.5
            height: 3.5
            radius: Tokens.radiusFull
            color: root.isFocused ? Colors.withAlpha(Colors.primary, 0.7) : Qt.rgba(1, 1, 1, 0.4)
        }
    }
}
