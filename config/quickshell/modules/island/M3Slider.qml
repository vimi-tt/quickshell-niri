import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"

// Slider Material 3 Expressive (trilha espessa + gap + handle vertical)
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

    // Botão de ícone à esquerda (36x36)
    Rectangle {
        implicitWidth: 36
        implicitHeight: 36
        radius: Tokens.radiusFull
        color: root.muted ? Colors.errorContainer : Colors.surfaceContainerHighest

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

    // Área interativa da trilha M3 Expressive
    Item {
        id: trackArea
        Layout.fillWidth: true
        implicitHeight: 32

        readonly property real handleWidth: dragArea.pressed ? 3 : 4
        readonly property real handleGap: 5
        readonly property real usableWidth: Math.max(1, width - handleWidth)
        property real visualValue: root.clampedValue

        Behavior on visualValue {
            enabled: !dragArea.pressed
            NumberAnimation { duration: Tokens.animInstant; easing.type: Easing.OutCubic }
        }

        readonly property real handleX: visualValue * usableWidth

        // Trilha ativa (esquerda)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            width: Math.max(0, trackArea.handleX - trackArea.handleGap)
            height: 14
            radius: 7
            color: root.activeColor
            visible: width > 2

            Behavior on color { ColorAnimation { duration: Tokens.animFast } }
        }

        // Trilha inativa (direita)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            width: Math.max(0, trackArea.width - (trackArea.handleX + trackArea.handleWidth + trackArea.handleGap))
            height: 14
            radius: 7
            color: Colors.surfaceContainerHighest
            visible: width > 2

            // Stop dot M3 na extremidade direita
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 5
                anchors.verticalCenter: parent.verticalCenter
                width: 4
                height: 4
                radius: Tokens.radiusFull
                color: root.activeColor
                opacity: 0.65
                visible: parent.width > 14
            }
        }

        // Handle vertical Material 3
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: trackArea.handleX
            width: trackArea.handleWidth
            height: dragArea.pressed ? 28 : 24
            radius: Tokens.radiusFull
            color: root.activeColor

            Behavior on height { NumberAnimation { duration: Tokens.animInstant; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: Tokens.animInstant; easing.type: Easing.OutCubic } }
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
