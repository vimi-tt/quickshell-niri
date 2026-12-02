import QtQuick
import QtQuick.Layouts
import "../../theme"

RowLayout {
    id: root

    property string kind: "capslock" // "capslock" | "numlock"
    property bool active: false

    spacing: Tokens.spaceSm

    Rectangle {
        implicitWidth: 28
        implicitHeight: 28
        radius: Tokens.radiusFull
        color: root.active ? Colors.primaryContainer : Qt.rgba(1, 1, 1, 0.10)

        Behavior on color { ColorAnimation { duration: Tokens.animFast } }

        Text {
            anchors.centerIn: parent
            text: root.kind === "numlock" ? "123" : "AA"
            color: root.active ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
            font.family: Tokens.fontMono
            font.pixelSize: root.kind === "numlock" ? 10 : 11
            font.weight: Font.Bold
        }
    }

    Text {
        Layout.fillWidth: true
        text: root.kind === "numlock" ? "Num Lock" : "Caps Lock"
        color: Tokens.islandText
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.typeBodyMedium
        font.weight: Font.DemiBold
        elide: Text.ElideRight
    }

    Rectangle {
        implicitWidth: statusLabel.implicitWidth + 14
        implicitHeight: 22
        radius: Tokens.radiusFull
        color: root.active ? Colors.withAlpha(Colors.primary, 0.22) : Qt.rgba(1, 1, 1, 0.08)

        Behavior on color { ColorAnimation { duration: Tokens.animFast } }

        Text {
            id: statusLabel
            anchors.centerIn: parent
            text: root.active ? "Ativado" : "Desativado"
            color: root.active ? Colors.primary : Tokens.islandSubtext
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.typeLabelSmall
            font.weight: Font.DemiBold
        }
    }
}
