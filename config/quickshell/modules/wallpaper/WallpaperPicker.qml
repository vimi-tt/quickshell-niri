import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

PanelWindow {
    id: pickerWindow

    property bool active: false
    signal requestClose()

    property real openProgress: active ? 1.0 : 0.0
    Behavior on openProgress {
        NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutQuint }
    }

    visible: active || openProgress > 0.01
    focusable: true
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusiveZone: 0
    color: "transparent"

    onActiveChanged: {
        if (active) {
            Wallpaper.refreshList();
            keyCatcher.forceActiveFocus();
        }
    }

    Item {
        id: keyCatcher
        focus: pickerWindow.active
        Keys.onEscapePressed: pickerWindow.requestClose()
    }

    // Scrim
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.56 * pickerWindow.openProgress)

        MouseArea {
            anchors.fill: parent
            enabled: pickerWindow.active
            onClicked: pickerWindow.requestClose()
        }
    }

    // Modal central
    Rectangle {
        id: modal
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (1.0 - pickerWindow.openProgress) * 16

        width: Math.min(820, parent.width - 48)
        height: Math.min(580, parent.height - 64)
        radius: 22
        color: Tokens.islandBg
        border.width: 1
        border.color: Tokens.islandBorder
        clip: true
        opacity: pickerWindow.openProgress
        scale: 0.96 + 0.04 * pickerWindow.openProgress

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // 1. Cabeçalho
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    implicitWidth: 36
                    implicitHeight: 36
                    radius: 11
                    color: Colors.withAlpha(Colors.primary, 0.16)

                    M3Icon {
                        anchors.centerIn: parent
                        name: "image"
                        size: 18
                        color: Colors.primary
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: "Wallpapers & Matugen"
                        color: Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }

                    Text {
                        text: Wallpaper.generatingColors
                            ? "Gerando paleta dinâmica com Matugen..."
                            : (Wallpaper.wallpapers.length + " imagens em " + Wallpaper.folder.replace(Wallpaper.homeDir, "~"))
                        color: Wallpaper.generatingColors ? Colors.primary : Tokens.islandSubtext
                        font.family: Tokens.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideMiddle
                        Layout.fillWidth: true
                    }
                }

                // Prévia da paleta Matugen ativa (4 swatches)
                RowLayout {
                    spacing: 5

                    Repeater {
                        model: [Colors.primary, Colors.primaryContainer, Colors.secondary, Colors.tertiary]

                        Rectangle {
                            required property color modelData
                            implicitWidth: 16
                            implicitHeight: 16
                            radius: 8
                            color: modelData
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.18)
                        }
                    }
                }

                // Botão Aleatório
                Rectangle {
                    implicitWidth: randRow.implicitWidth + 20
                    implicitHeight: 32
                    radius: 10
                    color: Tokens.islandCardBg
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.08)

                    M3StateLayer {
                        hovered: randMouse.containsMouse
                        pressed: randMouse.pressed
                        stateColor: Tokens.islandText
                    }

                    RowLayout {
                        id: randRow
                        anchors.centerIn: parent
                        spacing: 6

                        M3Icon {
                            name: "shuffle"
                            size: 13
                            color: Colors.primary
                        }

                        Text {
                            text: "Aleatório"
                            color: Tokens.islandText
                            font.family: Tokens.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: randMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Wallpaper.randomWallpaper()
                    }
                }

                // Botão Atualizar
                Rectangle {
                    implicitWidth: 32
                    implicitHeight: 32
                    radius: 10
                    color: Tokens.islandCardBg
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.08)

                    M3StateLayer {
                        hovered: refMouse.containsMouse
                        pressed: refMouse.pressed
                        stateColor: Tokens.islandText
                    }

                    M3Icon {
                        anchors.centerIn: parent
                        name: "refresh"
                        size: 14
                        color: Tokens.islandSubtext
                    }

                    MouseArea {
                        id: refMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Wallpaper.refreshList()
                    }
                }

                // Botão Fechar
                Rectangle {
                    implicitWidth: 32
                    implicitHeight: 32
                    radius: 10
                    color: Tokens.islandCardBg
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.08)

                    M3StateLayer {
                        hovered: closeMouse.containsMouse
                        pressed: closeMouse.pressed
                        stateColor: Tokens.islandText
                    }

                    M3Icon {
                        anchors.centerIn: parent
                        name: "close"
                        size: 14
                        color: Tokens.islandSubtext
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: pickerWindow.requestClose()
                    }
                }
            }

            // 2. Barra de Pastas + Esquemas Matugen
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // Pastas
                Repeater {
                    model: Wallpaper.presetFolders

                    Rectangle {
                        required property var modelData
                        readonly property bool selected: Wallpaper.folder === modelData.path

                        implicitWidth: folderRow.implicitWidth + 18
                        implicitHeight: 28
                        radius: 9
                        color: selected ? Colors.withAlpha(Colors.primary, 0.18) : Tokens.islandCardBg
                        border.width: 1
                        border.color: selected ? Colors.withAlpha(Colors.primary, 0.45) : Qt.rgba(1, 1, 1, 0.06)

                        RowLayout {
                            id: folderRow
                            anchors.centerIn: parent
                            spacing: 5

                            M3Icon {
                                name: "folder"
                                size: 12
                                color: parent.parent.selected ? Colors.primary : Tokens.islandSubtext
                            }

                            Text {
                                text: modelData.label
                                color: parent.parent.selected ? Tokens.islandText : Tokens.islandSubtext
                                font.family: Tokens.fontFamily
                                font.pixelSize: 11
                                font.weight: parent.parent.selected ? Font.DemiBold : Font.Medium
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Wallpaper.setFolder(modelData.path)
                        }
                    }
                }

                Rectangle {
                    implicitWidth: 1
                    implicitHeight: 16
                    color: Qt.rgba(1, 1, 1, 0.10)
                }

                // Esquemas Matugen
                Repeater {
                    model: Wallpaper.schemes

                    Rectangle {
                        required property var modelData
                        readonly property bool selected: Wallpaper.scheme === modelData.id

                        implicitWidth: schText.implicitWidth + 16
                        implicitHeight: 28
                        radius: 9
                        color: selected ? Colors.withAlpha(Colors.primary, 0.18) : "transparent"
                        border.width: 1
                        border.color: selected ? Colors.withAlpha(Colors.primary, 0.45) : Qt.rgba(1, 1, 1, 0.07)

                        Text {
                            id: schText
                            anchors.centerIn: parent
                            text: modelData.label
                            color: parent.selected ? Colors.primary : Tokens.islandSubtext
                            font.family: Tokens.fontFamily
                            font.pixelSize: 11
                            font.weight: parent.selected ? Font.DemiBold : Font.Medium
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Wallpaper.setScheme(modelData.id)
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Toggle Auto Matugen
                Rectangle {
                    implicitWidth: matRow.implicitWidth + 16
                    implicitHeight: 28
                    radius: 9
                    color: Wallpaper.autoMatugen ? Colors.withAlpha(Colors.primary, 0.16) : Tokens.islandCardBg
                    border.width: 1
                    border.color: Wallpaper.autoMatugen ? Colors.withAlpha(Colors.primary, 0.40) : Qt.rgba(1, 1, 1, 0.06)

                    RowLayout {
                        id: matRow
                        anchors.centerIn: parent
                        spacing: 5

                        M3Icon {
                            name: "palette"
                            size: 12
                            color: Wallpaper.autoMatugen ? Colors.primary : Tokens.islandSubtext
                        }

                        Text {
                            text: "Auto"
                            color: Wallpaper.autoMatugen ? Tokens.islandText : Tokens.islandSubtext
                            font.family: Tokens.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Wallpaper.setAutoMatugen(!Wallpaper.autoMatugen)
                    }
                }
            }

            // 3. Grade de miniaturas (3 colunas)
            GridView {
                id: wallGrid
                visible: Wallpaper.wallpapers.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cellWidth: Math.floor(width / 3)
                cellHeight: Math.floor(cellWidth * 0.62)
                model: Wallpaper.wallpapers
                boundsBehavior: Flickable.StopAtBounds

                delegate: Item {
                    id: tileWrap
                    required property var modelData
                    readonly property bool isActive: Wallpaper.currentPath === modelData.path

                    width: wallGrid.cellWidth
                    height: wallGrid.cellHeight

                    Rectangle {
                        id: thumbCard
                        anchors.fill: parent
                        anchors.margins: 6
                        radius: 14
                        color: Tokens.islandCardBg
                        border.width: tileWrap.isActive ? 2 : 1
                        border.color: tileWrap.isActive
                            ? Colors.primary
                            : (tileMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.08))
                        clip: true

                        Behavior on border.color { ColorAnimation { duration: Tokens.animInstant } }

                        Image {
                            anchors.fill: parent
                            anchors.margins: tileWrap.isActive ? 2 : 1
                            source: "file://" + tileWrap.modelData.path
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            smooth: true
                            sourceSize: Qt.size(320, 200)
                        }

                        // Gradiente inferior com nome
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 36
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.78) }
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                anchors.bottomMargin: 7
                                text: tileWrap.modelData.name
                                color: "#f5f5f7"
                                font.family: Tokens.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }
                        }

                        // Badge "Ativo"
                        Rectangle {
                            visible: tileWrap.isActive
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 8
                            width: activeBadgeRow.implicitWidth + 14
                            height: 22
                            radius: 11
                            color: Colors.primary

                            RowLayout {
                                id: activeBadgeRow
                                anchors.centerIn: parent
                                spacing: 4

                                M3Icon {
                                    name: "check"
                                    size: 11
                                    color: Colors.onPrimaryColor
                                }

                                Text {
                                    text: "Ativo"
                                    color: Colors.onPrimaryColor
                                    font.family: Tokens.fontFamily
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Wallpaper.setWallpaper(tileWrap.modelData.path)
                        }
                    }
                }
            }

            // Estado vazio
            Item {
                visible: Wallpaper.wallpapers.length === 0
                Layout.fillWidth: true
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 8

                    M3Icon {
                        Layout.alignment: Qt.AlignHCenter
                        name: "image"
                        size: 28
                        color: Qt.rgba(1, 1, 1, 0.30)
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Wallpaper.scanning
                            ? "Procurando wallpapers..."
                            : "Nenhuma imagem encontrada nesta pasta"
                        color: Tokens.islandSubtext
                        font.family: Tokens.fontFamily
                        font.pixelSize: 13
                    }
                }
            }
        }
    }
}
