import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"
import "../../components"

// Central de Notificações (aba Notif da Dynamic Island)
ColumnLayout {
    id: root
    spacing: Tokens.spaceSm

    // Cabeçalho: Contador + Toggle DND inline + Limpar tudo
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Text {
            text: Notifications.count > 0
                ? Notifications.count + (Notifications.count === 1 ? " notificação" : " notificações")
                : "Caixa limpa"
            color: Tokens.islandSubtext
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.typeLabelMedium
            font.weight: Font.Medium
            Layout.fillWidth: true
        }

        // Toggle Não Perturbe direto no cabeçalho
        Rectangle {
            implicitWidth: dndRow.implicitWidth + 16
            implicitHeight: 28
            radius: Tokens.radiusFull
            color: Notifications.dnd
                ? Colors.withAlpha(Colors.primary, 0.22)
                : Tokens.islandCardBg
            border.width: 1
            border.color: Notifications.dnd
                ? Colors.withAlpha(Colors.primary, 0.48)
                : Qt.rgba(1, 1, 1, 0.07)

            M3StateLayer {
                hovered: dndMouse.containsMouse
                pressed: dndMouse.pressed
                stateColor: Notifications.dnd ? Colors.primary : Tokens.islandText
            }

            RowLayout {
                id: dndRow
                anchors.centerIn: parent
                spacing: 5

                M3Icon {
                    name: Notifications.dnd ? "bell_off" : "bell"
                    size: 12
                    color: Notifications.dnd ? Colors.primary : Tokens.islandSubtext
                }

                Text {
                    text: Notifications.dnd ? "DND ativo" : "DND"
                    color: Notifications.dnd ? Colors.primary : Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeLabelSmall
                    font.weight: Font.Medium
                }
            }

            MouseArea {
                id: dndMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Notifications.toggleDnd()
            }
        }

        // Limpar tudo
        Rectangle {
            visible: Notifications.count > 0
            implicitWidth: clearRow.implicitWidth + 16
            implicitHeight: 28
            radius: Tokens.radiusFull
            color: Tokens.islandCardBg
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.07)

            M3StateLayer {
                hovered: clearMouse.containsMouse
                pressed: clearMouse.pressed
                stateColor: Tokens.islandText
            }

            RowLayout {
                id: clearRow
                anchors.centerIn: parent
                spacing: 5

                M3Icon {
                    name: "trash"
                    size: 12
                    color: Tokens.islandText
                }

                Text {
                    text: "Limpar"
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeLabelSmall
                    font.weight: Font.Medium
                }
            }

            MouseArea {
                id: clearMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Notifications.clearAll()
            }
        }
    }

    // Empty state instrutivo
    Item {
        visible: Notifications.count === 0
        Layout.fillWidth: true
        Layout.fillHeight: true

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 8

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 48
                implicitHeight: 48
                radius: Tokens.radiusFull
                color: Notifications.dnd
                    ? Colors.withAlpha(Colors.primary, 0.16)
                    : Tokens.islandCardBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.07)

                M3Icon {
                    anchors.centerIn: parent
                    name: Notifications.dnd ? "bell_off" : "bell"
                    size: 20
                    color: Notifications.dnd ? Colors.primary : Tokens.islandSubtext
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Notifications.dnd ? "Não Perturbe ativado" : "Nenhuma notificação"
                color: Tokens.islandText
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.typeBodyMedium
                font.weight: Font.Medium
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Notifications.dnd
                    ? "Alertas silenciosos enquanto você foca"
                    : "Novas notificações dos aplicativos aparecerão aqui"
                color: Tokens.islandSubtext
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.typeLabelSmall
            }
        }
    }

    // Lista de notificações com ícones reais, expansão de texto e ações
    ListView {
        visible: Notifications.count > 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 8
        boundsBehavior: Flickable.StopAtBounds
        model: Notifications.items

        delegate: Rectangle {
            id: notifCard
            required property var modelData

            readonly property bool isCritical: modelData.urgency === "critical"
            property bool expandedBody: false

            width: ListView.view ? ListView.view.width : 0
            height: cardCol.implicitHeight + 22
            radius: Tokens.radiusMd
            color: isCritical
                ? Colors.withAlpha(Colors.error, 0.10)
                : Tokens.islandCardBg
            border.width: 1
            border.color: isCritical
                ? Colors.withAlpha(Colors.error, 0.42)
                : (cardMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06))

            Behavior on border.color { ColorAnimation { duration: Tokens.animInstant } }

            MouseArea {
                id: cardMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: notifCard.expandedBody = !notifCard.expandedBody
            }

            ColumnLayout {
                id: cardCol
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 11
                spacing: 7

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // Ícone do app
                    Rectangle {
                        Layout.alignment: Qt.AlignTop
                        implicitWidth: 32
                        implicitHeight: 32
                        radius: 9
                        color: notifCard.isCritical
                            ? Colors.withAlpha(Colors.error, 0.18)
                            : Colors.withAlpha(Colors.primary, 0.14)
                        clip: true

                        Image {
                            id: histIcon
                            anchors.fill: parent
                            anchors.margins: 4
                            source: notifCard.modelData.iconSource || ""
                            visible: source !== "" && status === Image.Ready
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            asynchronous: true
                            sourceSize: Qt.size(56, 56)
                        }

                        M3Icon {
                            anchors.centerIn: parent
                            visible: !histIcon.visible
                            name: notifCard.isCritical ? "battery_alert" : "bell"
                            size: 15
                            color: notifCard.isCritical ? Colors.error : Colors.primary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: notifCard.modelData.appName || "Sistema"
                                color: notifCard.isCritical ? Colors.error : Colors.primary
                                font.family: Tokens.fontFamily
                                font.pixelSize: Tokens.typeLabelSmall
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                Layout.maximumWidth: 160
                            }

                            Rectangle {
                                visible: notifCard.isCritical
                                implicitWidth: cTxt.implicitWidth + 8
                                implicitHeight: 15
                                radius: Tokens.radiusFull
                                color: Colors.withAlpha(Colors.error, 0.22)
                                Text {
                                    id: cTxt
                                    anchors.centerIn: parent
                                    text: "Crítica"
                                    color: Colors.error
                                    font.family: Tokens.fontFamily
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: Notifications.relativeTime(notifCard.modelData.timestamp, Notifications.clockTick)
                                color: Tokens.islandSubtext
                                font.family: Tokens.fontMono
                                font.pixelSize: 10
                            }
                        }

                        Text {
                            visible: (notifCard.modelData.summary || "") !== ""
                            text: notifCard.modelData.summary || ""
                            color: Tokens.islandText
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.typeBodyMedium
                            font.weight: Font.DemiBold
                            wrapMode: Text.Wrap
                            maximumLineCount: notifCard.expandedBody ? 4 : 1
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: (notifCard.modelData.body || "") !== ""
                            text: notifCard.modelData.body || ""
                            color: Tokens.islandSubtext
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.typeBodySmall
                            lineHeight: 1.25
                            wrapMode: Text.Wrap
                            maximumLineCount: notifCard.expandedBody ? 12 : 2
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    // Ações rápidas à direita (Abrir app + Dispensar)
                    ColumnLayout {
                        Layout.alignment: Qt.AlignTop
                        spacing: 4

                        Rectangle {
                            implicitWidth: 24
                            implicitHeight: 24
                            radius: Tokens.radiusFull
                            color: dismissMouse.containsMouse
                                ? Colors.withAlpha(Colors.error, 0.22)
                                : Tokens.islandCardAltBg

                            M3Icon {
                                anchors.centerIn: parent
                                name: "close"
                                size: 11
                                color: dismissMouse.containsMouse ? Colors.error : Tokens.islandSubtext
                            }

                            MouseArea {
                                id: dismissMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Notifications.dismiss(notifCard.modelData.id)
                            }
                        }

                        Rectangle {
                            visible: (notifCard.modelData.desktopEntry || notifCard.modelData.appName || "") !== ""
                            implicitWidth: 24
                            implicitHeight: 24
                            radius: Tokens.radiusFull
                            color: openMouse.containsMouse
                                ? Colors.withAlpha(Colors.primary, 0.22)
                                : Tokens.islandCardAltBg

                            M3Icon {
                                anchors.centerIn: parent
                                name: "open_external"
                                size: 11
                                color: openMouse.containsMouse ? Colors.primary : Tokens.islandSubtext
                            }

                            MouseArea {
                                id: openMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Notifications.activate(notifCard.modelData.id)
                            }
                        }
                    }
                }

                // Botões de ação da notificação no histórico
                Flow {
                    visible: (notifCard.modelData.actions || []).length > 0
                    Layout.fillWidth: true
                    Layout.leftMargin: 42
                    spacing: 6

                    Repeater {
                        model: notifCard.modelData.actions || []

                        Rectangle {
                            id: hActBtn
                            required property var modelData
                            width: Math.min(150, hActTxt.implicitWidth + 18)
                            height: 24
                            radius: 7
                            color: Tokens.islandCardAltBg
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.08)

                            M3StateLayer {
                                hovered: hActMouse.containsMouse
                                pressed: hActMouse.pressed
                                stateColor: Tokens.islandText
                            }

                            Text {
                                id: hActTxt
                                anchors.centerIn: parent
                                text: hActBtn.modelData.text
                                color: Tokens.islandText
                                font.family: Tokens.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }

                            MouseArea {
                                id: hActMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Notifications.invokeAction(notifCard.modelData.id, hActBtn.modelData.identifier)
                            }
                        }
                    }
                }
            }
        }
    }
}
