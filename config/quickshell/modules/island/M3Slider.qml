import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"

// Slider ObsidianUI (trilha fina contínua + thumb circular de precisão)
RowLayout {
    id: root

    property string icon: "volume_high"
    property real value: 0.5
    property bool muted: false
    signal moved(real newValue)
    signal iconClicked()

    readonly property real clampedValue: Math.max(0, Math.min(1, value))
    readonly property color activeColor: muted ? Colors.outline : Colors.primary

    spacing: Tokens.spaceSm

    // Botão de ícone à esquerda (34x34)
    Rectangle {
        implicitWidth: 34
        implicitHeight: 34
        radius: Tokens.radiusSm
        color: root.muted ? Colors.errorContainer : Colors.surfaceContainerHighest
        border.width: 1
        border.color: root.muted ? Colors.withAlpha(Colors.error, 0.40) : Tokens.islandBorderSubtle

        Behavior on color { ColorAnimation { duration: Tokens.animFast } }

        M3StateLayer {
            hovered: iconMouse.containsMouse
            pressed: iconMouse.pressed
            stateColor: root.muted ? Colors.onErrorContainerColor : Colors.onSurfaceColor
        }

        M3Icon {
            anchors.centerIn: parent
            name: root.icon
            size: 17
            color: root.muted ? Colors.onErrorContainerColor : Colors.onSurfaceColor
        }

        MouseArea {
            id: iconMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.iconClicked()
        }
    }

    // Área interativa da trilha ObsidianUI
    Item {
        id: trackArea
        Layout.fillWidth: true
        implicitHeight: 28

        readonly property real thumbSize: dragArea.pressed ? 16 : 14
        readonly property real usableWidth: Math.max(1, width - thumbSize)
        property real visualValue: root.clampedValue

        Behavior on visualValue {
            enabled: !dragArea.pressed
            NumberAnimation { duration: Tokens.animInstant; easing.type: Easing.OutCubic }
        }

        readonly property real thumbX: visualValue * usableWidth

        // Trilha de fundo contínua
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            height: 6
            radius: Tokens.radiusFull
            color: Colors.surfaceContainerHighest
            border.width: 1
            border.color: Tokens.islandBorderSubtle

            // Preenchimento ativo
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(0, Math.min(parent.width, trackArea.thumbX + trackArea.thumbSize * 0.5))
                radius: Tokens.radiusFull
                color: root.activeColor

                Behavior on color { ColorAnimation { duration: Tokens.animFast } }
            }
        }

        // Thumb circular de precisão
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: trackArea.thumbX
            width: trackArea.thumbSize
            height: trackArea.thumbSize
            radius: Tokens.radiusFull
            color: root.activeColor
            border.width: 2
            border.color: Tokens.islandBg

            Behavior on width { NumberAnimation { duration: Tokens.animInstant; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: Tokens.animInstant; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: Tokens.animFast } }
        }

        MouseArea {
            id: dragArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => updateVal(mouse.x)
            onPositionChanged: mouse => {
                if (pressed) updateVal(mouse.x);
            }

            function updateVal(x) {
                const ratio = Math.max(0, Math.min(1, x / width));
                root.moved(ratio);
            }
        }
    }

    // Percentual tabular
    Text {
        Layout.preferredWidth: 38
        horizontalAlignment: Text.AlignRight
        text: root.muted ? "Mudo" : Math.round(root.clampedValue * 100) + "%"
        color: root.muted ? Colors.error : Colors.onSurfaceVariant
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.typeLabelSmall
        font.weight: Font.Medium
    }
}
