import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../theme"
import "../../services"
import "../../components"

// Menu de contexto estilizado Dark Island para aplicativos da System Tray
Rectangle {
    id: menuBox

    property var rootHandle: null
    property var menuStack: [] // [{ handle, title }]
    property bool open: false
    property real anchorX: 0
    property real anchorY: 56
    signal requestClose()

    readonly property var currentHandle: menuStack.length > 0 ? menuStack[menuStack.length - 1].handle : rootHandle
    readonly property string currentTitle: menuStack.length > 0 ? menuStack[menuStack.length - 1].title : ""

    function openFor(handle, ax, ay) {
        if (!handle) return;
        rootHandle = handle;
        menuStack = [];
        anchorX = ax;
        anchorY = ay;
        open = true;
    }

    function closeMenu() {
        open = false;
        menuStack = [];
        rootHandle = null;
        requestClose();
    }

    function pushSubmenu(entry) {
        if (!entry) return;
        const next = menuStack.slice();
        next.push({ handle: entry, title: entry.text || "Submenu" });
        menuStack = next;
    }

    function popSubmenu() {
        if (menuStack.length === 0) {
            closeMenu();
            return;
        }
        const next = menuStack.slice(0, menuStack.length - 1);
        menuStack = next;
    }

    QsMenuOpener {
        id: opener
        menu: menuBox.open ? menuBox.currentHandle : null
    }

    visible: open
    width: 232
    height: Math.min(380, Math.max(44, menuCol.implicitHeight + 12))
    radius: 14
    color: Colors.withAlpha(Tokens.islandBg, Math.max(0.95, Settings.surfaceOpacity))
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, Math.max(0.13, Settings.effectiveBorderOpacity))
    clip: true

    x: parent ? Math.max(12, Math.min(parent.width - width - 12, anchorX - width / 2)) : anchorX
    y: parent ? Math.max(12, Math.min(parent.height - height - 12, anchorY)) : anchorY

    // Impede cliques internos de fecharem via backdrop
    MouseArea {
        anchors.fill: parent
        onClicked: {}
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 6
        clip: true
        contentWidth: width
        contentHeight: menuCol.implicitHeight
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: menuCol
            width: parent.width
            spacing: 2

            // Cabeçalho de retorno para submenus
            Rectangle {
                visible: menuBox.menuStack.length > 0
                Layout.fillWidth: true
                implicitHeight: 30
                radius: 8
                color: backMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6

                    M3Icon {
                        name: "chevron_left"
                        size: 13
                        color: Colors.primary
                    }

                    Text {
                        text: menuBox.currentTitle || "Voltar"
                        color: Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                MouseArea {
                    id: backMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: menuBox.popSubmenu()
                }
            }

            Rectangle {
                visible: menuBox.menuStack.length > 0
                Layout.fillWidth: true
                Layout.topMargin: 2
                Layout.bottomMargin: 2
                implicitHeight: 1
                color: Qt.rgba(1, 1, 1, 0.08)
            }

            Repeater {
                model: opener.children

                delegate: Item {
                    id: entryWrap
                    required property var modelData
                    readonly property bool isSep: modelData ? modelData.isSeparator : false
                    readonly property bool isEnabled: modelData ? modelData.enabled : false
                    readonly property bool hasSub: modelData ? modelData.hasChildren : false
                    readonly property bool isChecked: modelData ? (modelData.checkState === Qt.Checked) : false

                    Layout.fillWidth: true
                    implicitHeight: isSep ? 9 : 32

                    // Separador sutil
                    Rectangle {
                        visible: entryWrap.isSep
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        height: 1
                        color: Qt.rgba(1, 1, 1, 0.08)
                    }

                    // Item clicável
                    Rectangle {
                        visible: !entryWrap.isSep
                        anchors.fill: parent
                        radius: 8
                        color: (entryMouse.containsMouse && entryWrap.isEnabled)
                            ? Colors.withAlpha(Colors.primary, 0.16)
                            : "transparent"
                        opacity: entryWrap.isEnabled ? 1.0 : 0.42

                        Behavior on color { ColorAnimation { duration: Tokens.animInstant } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            // Checkmark para itens marcáveis
                            M3Icon {
                                visible: entryWrap.isChecked
                                name: "check"
                                size: 12
                                color: Colors.primary
                            }

                            Text {
                                text: entryWrap.modelData ? (entryWrap.modelData.text || "").replace(/&/g, "") : ""
                                color: (entryMouse.containsMouse && entryWrap.isEnabled)
                                    ? Tokens.islandText
                                    : Qt.rgba(245 / 255, 245 / 255, 247 / 255, 0.88)
                                font.family: Tokens.fontFamily
                                font.pixelSize: 12
                                font.weight: entryWrap.isChecked ? Font.DemiBold : Font.Medium
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            M3Icon {
                                visible: entryWrap.hasSub
                                name: "chevron_right"
                                size: 12
                                color: Tokens.islandSubtext
                            }
                        }

                        MouseArea {
                            id: entryMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: entryWrap.isEnabled
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!entryWrap.modelData) return;
                                if (entryWrap.hasSub) {
                                    menuBox.pushSubmenu(entryWrap.modelData);
                                } else {
                                    entryWrap.modelData.triggered();
                                    menuBox.closeMenu();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
