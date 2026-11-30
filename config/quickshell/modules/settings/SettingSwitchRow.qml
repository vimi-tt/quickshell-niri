import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"

// Linha de configuração estilo Noctalia com toggle switch tátil
Rectangle {
    id: root

    property string title: ""
    property string description: ""
    property bool checked: false
    signal toggled(bool value)

    Layout.fillWidth: true
    implicitHeight: Math.max(56, textCol.implicitHeight + 20)
    radius: Tokens.radiusMd
    color: rowMouse.containsMouse ? Tokens.islandCardBg : "transparent"

    Behavior on color { ColorAnimation { duration: Tokens.animInstant } }

    MouseArea {
        id: rowMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 14

        ColumnLayout {
            id: textCol
            Layout.fillWidth: true
            spacing: 2

            Text {
                text: root.title
                color: Tokens.islandText
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.typeBodyMedium
                font.weight: Font.Medium
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Text {
                visible: root.description !== ""
                text: root.description
                color: Tokens.islandSubtext
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.typeLabelSmall
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }

        // Switch pill estilo Material 3 / Noctalia
        Rectangle {
            implicitWidth: 44
            implicitHeight: 24
            radius: Tokens.radiusFull
            color: root.checked ? Colors.primary : Tokens.islandCardAltBg
            border.width: root.checked ? 0 : 1
            border.color: Qt.rgba(1, 1, 1, 0.14)

            Behavior on color { ColorAnimation { duration: Tokens.animFast } }

            Rectangle {
                width: root.checked ? 18 : 14
                height: root.checked ? 18 : 14
                radius: Tokens.radiusFull
                anchors.verticalCenter: parent.verticalCenter
                x: root.checked ? (parent.width - width - 3) : 5
                color: root.checked ? Colors.onPrimaryColor : Tokens.islandSubtext

                Behavior on x { SpringAnimation { spring: 6.0; damping: 0.45; epsilon: 0.2 } }
                Behavior on width { NumberAnimation { duration: Tokens.animFast } }
                Behavior on height { NumberAnimation { duration: Tokens.animFast } }
            }
        }
    }
}
