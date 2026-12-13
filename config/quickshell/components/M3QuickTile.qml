import QtQuick
import QtQuick.Layouts
import "../theme"

// Quick Settings Tile (ObsidianUI dark surface + crisp 1px ring + ação lateral opcional)
Rectangle {
    id: root

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool checked: false
    property bool destructive: false
    property bool enabled: true
    property bool hasAction: false

    signal clicked()
    signal actionClicked()

    readonly property color bgRole: {
        if (!checked) return Tokens.islandCardBg;
        return destructive ? Colors.errorContainer : Colors.primaryContainer;
    }

    readonly property color fgRole: {
        if (!checked) return Tokens.islandText;
        return destructive ? Colors.onErrorContainerColor : Colors.onPrimaryContainerColor;
    }

    readonly property color subFgRole: {
        if (!checked) return Tokens.islandSubtext;
        return destructive
            ? Colors.withAlpha(Colors.onErrorContainerColor, 0.80)
            : Colors.withAlpha(Colors.onPrimaryContainerColor, 0.80);
    }

    implicitHeight: 56
    radius: Tokens.radiusMd
    color: bgRole
    border.width: 1
    border.color: checked
        ? (destructive ? Colors.withAlpha(Colors.error, 0.45) : Tokens.islandBorderStrong)
        : Tokens.islandBorderSubtle
    opacity: enabled ? 1.0 : Tokens.stateDisabled
    scale: tileMouse.pressed ? 0.97 : 1.0

    Behavior on color { ColorAnimation { duration: Tokens.animFast } }
    Behavior on border.color { ColorAnimation { duration: Tokens.animFast } }
    Behavior on scale { NumberAnimation { duration: Tokens.animInstant; easing.type: Easing.OutCubic } }

    M3StateLayer {
        hovered: tileMouse.containsMouse && !actionMouse.containsMouse
        pressed: tileMouse.pressed
        stateColor: root.fgRole
    }

    MouseArea {
        id: tileMouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: root.hasAction ? 8 : 10
        spacing: 9

        // Container do ícone
        Rectangle {
            implicitWidth: 34
            implicitHeight: 34
            radius: Tokens.radiusSm
            color: root.checked
                ? Colors.withAlpha(root.fgRole, 0.14)
                : Tokens.islandCardAltBg
            border.width: 1
            border.color: root.checked ? Colors.withAlpha(root.fgRole, 0.16) : Tokens.islandBorderSubtle

            M3Icon {
                anchors.centerIn: parent
                name: root.icon
                size: 16
                color: root.fgRole
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            Text {
                text: root.title
                color: root.fgRole
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.typeLabelLarge
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Text {
                visible: root.subtitle !== ""
                text: root.subtitle
                color: root.subFgRole
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.typeLabelSmall
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        // Botão de ação secundária integrado (ex.: abrir lista de redes Wi-Fi sem sobrepor texto)
        Rectangle {
            visible: root.hasAction
            implicitWidth: 26
            implicitHeight: 26
            radius: Tokens.radiusFull
            color: actionMouse.containsMouse
                ? Colors.withAlpha(root.fgRole, 0.20)
                : Colors.withAlpha(root.fgRole, 0.10)
            scale: actionMouse.pressed ? 0.90 : 1.0

            Behavior on color { ColorAnimation { duration: Tokens.animInstant } }
            Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

            M3Icon {
                anchors.centerIn: parent
                name: "chevron_right"
                size: 15
                color: root.fgRole
            }

            MouseArea {
                id: actionMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    mouse.accepted = true;
                    root.actionClicked();
                }
            }
        }
    }
}
