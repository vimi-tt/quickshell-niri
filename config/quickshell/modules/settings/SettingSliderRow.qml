import QtQuick
import QtQuick.Layouts
import "../../theme"

// Linha de configuração estilo Noctalia com slider horizontal e valor tabular
Rectangle {
    id: root

    property string title: ""
    property string description: ""
    property real value: 0
    property real minValue: 0
    property real maxValue: 100
    property real stepSize: 1
    property string suffix: ""
    property int decimals: 0

    signal valueEdited(real newValue)

    readonly property real ratio: maxValue > minValue
        ? Math.max(0, Math.min(1, (value - minValue) / (maxValue - minValue)))
        : 0

    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + 20
    radius: Tokens.radiusMd
    color: "transparent"

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 10
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: root.title
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeBodyMedium
                    font.weight: Font.Medium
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

            Rectangle {
                implicitWidth: Math.max(46, valTxt.implicitWidth + 14)
                implicitHeight: 24
                radius: Tokens.radiusFull
                color: Tokens.islandCardBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.07)

                Text {
                    id: valTxt
                    anchors.centerIn: parent
                    text: (root.decimals > 0 ? root.value.toFixed(root.decimals) : String(Math.round(root.value))) + root.suffix
                    color: Colors.primary
                    font.family: Tokens.fontMono
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
            }
        }

        // Trilha interativa
        Item {
            id: track
            Layout.fillWidth: true
            implicitHeight: 22

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 6
                radius: Tokens.radiusFull
                color: Qt.rgba(1, 1, 1, 0.12)

                Rectangle {
                    width: parent.width * root.ratio
                    height: parent.height
                    radius: Tokens.radiusFull
                    color: Colors.primary
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: Math.max(0, Math.min(parent.width - width, parent.width * root.ratio - width / 2))
                width: dragMouse.pressed ? 18 : 15
                height: dragMouse.pressed ? 18 : 15
                radius: Tokens.radiusFull
                color: Tokens.islandText
                border.width: 2
                border.color: Colors.primary

                Behavior on width { NumberAnimation { duration: Tokens.animInstant } }
                Behavior on height { NumberAnimation { duration: Tokens.animInstant } }
            }

            MouseArea {
                id: dragMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => applyX(mouse.x)
                onPositionChanged: mouse => {
                    if (pressed) applyX(mouse.x);
                }

                function applyX(px) {
                    const r = Math.max(0, Math.min(1, px / Math.max(1, width)));
                    let v = root.minValue + r * (root.maxValue - root.minValue);
                    if (root.stepSize > 0) {
                        v = Math.round(v / root.stepSize) * root.stepSize;
                    }
                    v = Math.max(root.minValue, Math.min(root.maxValue, v));
                    root.valueEdited(v);
                }
            }
        }
    }
}
