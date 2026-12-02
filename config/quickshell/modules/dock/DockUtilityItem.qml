import QtQuick
import "../../theme"
import "../../services"
import "../../components"

Item {
    id: root

    required property string icon
    required property string label
    property int dockIndex: 0
    property int hoveredIndex: -1
    property bool active: false
    property bool popupOpen: false
    property bool mutedIcon: false
    property int badgeCount: 0

    signal itemHovered(int idx, bool hovered)
    signal triggered(int button, real centerX)

    readonly property int hoverDistance: (Settings.dockMagnification && hoveredIndex >= 0)
        ? Math.abs(dockIndex - hoveredIndex)
        : 99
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

    implicitWidth: Settings.dockIconSize + (hoverDistance === 0 ? 10 : (hoverDistance === 1 ? 4 : 0))
    implicitHeight: Settings.dockIconSize
    z: hoverDistance === 0 ? 5 : (hoverDistance === 1 ? 2 : 0)

    Behavior on implicitWidth {
        SpringAnimation { spring: 5.5; damping: 0.45; epsilon: 0.25 }
    }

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
            text: root.badgeCount > 0 ? (root.label + " · " + root.badgeCount) : root.label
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
        anchors.verticalCenterOffset: root.targetLiftY
        width: Settings.dockIconSize
        height: Settings.dockIconSize
        radius: root.active ? Tokens.radiusFull : Tokens.radiusSm
        color: root.active
            ? Colors.primaryContainer
            : (btnMouse.containsMouse ? Tokens.islandCardAltBg : Tokens.islandCardBg)
        border.width: root.active ? 0 : 1
        border.color: Qt.rgba(1, 1, 1, 0.06)
        scale: root.targetScale

        Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.42; epsilon: 0.005 } }
        Behavior on anchors.verticalCenterOffset { SpringAnimation { spring: 5.5; damping: 0.42; epsilon: 0.2 } }
        Behavior on color { ColorAnimation { duration: Tokens.animFast } }
        Behavior on radius { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }

        M3StateLayer {
            hovered: btnMouse.containsMouse
            pressed: btnMouse.pressed
            stateColor: root.active ? Colors.onPrimaryContainerColor : Tokens.islandText
        }

        M3Icon {
            anchors.centerIn: parent
            name: root.icon
            size: 19
            color: root.active
                ? Colors.onPrimaryContainerColor
                : (root.mutedIcon ? Tokens.islandSubtext : Tokens.islandText)
        }

        Rectangle {
            visible: root.badgeCount > 0
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: -3
            anchors.rightMargin: -3
            implicitWidth: Math.max(16, badgeTxt.implicitWidth + 6)
            height: 16
            radius: Tokens.radiusFull
            color: Colors.primary

            Text {
                id: badgeTxt
                anchors.centerIn: parent
                text: root.badgeCount > 99 ? "99+" : String(root.badgeCount)
                color: Colors.onPrimaryColor
                font.family: Tokens.fontMono
                font.pixelSize: 9
                font.weight: Font.Bold
            }
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor

            onEntered: root.itemHovered(root.dockIndex, true)
            onExited: root.itemHovered(root.dockIndex, false)
            onClicked: mouse => {
                const pos = root.mapToItem(null, root.width / 2, 0);
                root.triggered(mouse.button, pos.x);
            }
        }
    }
}
