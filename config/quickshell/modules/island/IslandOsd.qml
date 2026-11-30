import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"

RowLayout {
    id: root

    property string kind: "volume" // "volume" | "brightness" | "mic"
    property real value: 0.0
    property bool muted: false

    readonly property real clamped: Math.max(0, Math.min(1, muted ? 0 : value))
    readonly property string iconName: {
        if (kind === "brightness") return "brightness";
        if (kind === "mic") return muted ? "mic_off" : "mic";
        if (muted || value <= 0.01) return "volume_mute";
        if (value < 0.35) return "volume_low";
        if (value < 0.7) return "volume_medium";
        return "volume_high";
    }

    spacing: Tokens.spaceSm

    Rectangle {
        implicitWidth: 28
        implicitHeight: 28
        radius: Tokens.radiusFull
        color: root.muted ? Colors.errorContainer : Colors.primaryContainer

        M3Icon {
            anchors.centerIn: parent
            name: root.iconName
            size: 15
            color: root.muted ? Colors.onErrorContainerColor : Colors.onPrimaryContainerColor
        }
    }

    // Barra de progresso iOS/M3
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 7
        radius: Tokens.radiusFull
        color: Qt.rgba(1, 1, 1, 0.14)

        Rectangle {
            width: parent.width * root.clamped
            height: parent.height
            radius: Tokens.radiusFull
            color: root.muted ? Colors.error : Colors.primary

            Behavior on width { NumberAnimation { duration: Tokens.animInstant; easing.type: Easing.OutCubic } }
        }
    }

    Text {
        Layout.preferredWidth: 38
        horizontalAlignment: Text.AlignRight
        text: root.kind === "mic"
            ? (root.muted ? "Mudo" : "Ativo")
            : (root.muted ? "Mudo" : Math.round(root.value * 100) + "%")
        color: root.muted ? Colors.error : Tokens.islandText
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.typeLabelSmall
        font.weight: Font.DemiBold
    }
}
