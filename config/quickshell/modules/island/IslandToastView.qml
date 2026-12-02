import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"

RowLayout {
    id: root

    property string kind: "charging" // "charging" | "unplugged" | "battery_low" | "bt_connected" | "bt_disconnected"
    property string title: ""
    property string subtitle: ""
    property int percent: -1

    readonly property color accentColor: {
        if (kind === "charging") return "#34d399";
        if (kind === "battery_low") return Colors.error;
        if (kind === "bt_connected") return Colors.primary;
        if (kind === "timer_done") return "#f59e0b";
        if (kind === "ocr_done") return "#34d399";
        if (kind === "kdeconnect") return Colors.primary;
        return Tokens.islandSubtext;
    }

    readonly property string iconName: {
        if (kind === "charging") return "battery_charging";
        if (kind === "unplugged") return "battery";
        if (kind === "battery_low") return "battery_alert";
        if (kind === "bt_connected") return "bluetooth_connect";
        if (kind === "timer_done") return "bolt";
        if (kind === "ocr_done") return "copy";
        if (kind === "kdeconnect") return "swap";
        return "bluetooth_off";
    }

    spacing: Tokens.spaceSm

    Rectangle {
        implicitWidth: 34
        implicitHeight: 34
        radius: Tokens.radiusFull
        color: Colors.withAlpha(root.accentColor, 0.18)

        M3Icon {
            anchors.centerIn: parent
            name: root.iconName
            size: 17
            color: root.accentColor
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 1

        Text {
            text: root.title
            color: Tokens.islandText
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.typeBodyMedium
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            Layout.fillWidth: true
        }

        Text {
            visible: root.subtitle !== ""
            text: root.subtitle
            color: Tokens.islandSubtext
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.typeLabelSmall
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }

    Rectangle {
        visible: root.percent >= 0
        implicitWidth: pctText.implicitWidth + 14
        implicitHeight: 24
        radius: Tokens.radiusFull
        color: Colors.withAlpha(root.accentColor, 0.18)

        Text {
            id: pctText
            anchors.centerIn: parent
            text: root.percent + "%"
            color: root.accentColor
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.typeLabelSmall
            font.weight: Font.Bold
        }
    }
}
