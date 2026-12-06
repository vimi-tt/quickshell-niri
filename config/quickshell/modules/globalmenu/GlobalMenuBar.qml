import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"

RowLayout {
    id: root
    spacing: 2
    visible: GlobalMenu.hasWindow

    property int openIndex: -1
    property int availableWidth: 400
    property int popupY: 40
    property var targetScreen: null

    property int overflowStart: 999

    function closeAll() {
        root.openIndex = -1;
    }

    function recomputeOverflow() {
        const avail = Math.max(80, root.availableWidth);
        let used = 0;
        let cut = repeaterMain.count;
        const overflowReserve = 34;

        for (let i = 0; i < repeaterMain.count; i++) {
            const it = repeaterMain.itemAt(i);
            if (!it) continue;
            const w = it.implicitWidth + root.spacing;
            const limit = (i < repeaterMain.count - 1) ? (avail - overflowReserve) : avail;
            if (used + w > limit) {
                cut = i;
                break;
            }
            used += w;
        }
        root.overflowStart = cut;
    }

    function openMenu(index, x, items) {
        root.openIndex = index;
        popup.xPos = x;
        popup.yPos = root.popupY;
        popup.items = items;
    }

    function openOverflow(x) {
        root.openIndex = -2;
        overflowPopup.xPos = x;
        overflowPopup.yPos = root.popupY;
        const hidden = [];
        for (let i = root.overflowStart; i < GlobalMenu.menus.length; i++) {
            hidden.push({
                label: GlobalMenu.menus[i].label,
                submenu: GlobalMenu.menus[i].items
            });
        }
        overflowPopup.items = hidden;
    }

    onAvailableWidthChanged: root.recomputeOverflow()
    onWidthChanged: root.recomputeOverflow()

    Connections {
        target: GlobalMenu
        function onMenusChanged() {
            root.openIndex = -1;
            Qt.callLater(root.recomputeOverflow);
        }
        function onAppIdChanged() {
            root.openIndex = -1;
        }
    }

    Connections {
        target: Niri
        function onActiveWorkspaceIdChanged() {
            root.openIndex = -1;
        }
    }

    Component.onCompleted: Qt.callLater(root.recomputeOverflow)

    Repeater {
        id: repeaterMain
        model: GlobalMenu.menus

        delegate: Item {
            id: menuBtn
            required property var modelData
            required property int index

            readonly property bool isOpen: root.openIndex === index
            readonly property bool isHovered: btnMouse.containsMouse

            visible: index < root.overflowStart
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: visible ? (labelText.implicitWidth + 12) : 0
            implicitHeight: 20

            Rectangle {
                anchors.fill: parent
                radius: 10
                color: menuBtn.isOpen
                    ? Colors.primaryContainer
                    : (menuBtn.isHovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent")

                Behavior on color {
                    ColorAnimation { duration: Tokens.animInstant }
                }
            }

            Text {
                id: labelText
                anchors.centerIn: parent
                text: menuBtn.modelData.label
                color: menuBtn.isOpen ? Colors.onPrimaryContainerColor : Tokens.islandText
                font.family: Tokens.fontFamily
                font.pixelSize: 12
                font.weight: menuBtn.isOpen ? Font.Medium : Font.Normal
                verticalAlignment: Text.AlignVCenter
                renderType: Text.NativeRendering
            }

            MouseArea {
                id: btnMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onEntered: {
                    if (root.openIndex !== -1 && root.openIndex !== menuBtn.index) {
                        const p = menuBtn.mapToItem(null, 0, menuBtn.height + 6);
                        root.openMenu(menuBtn.index, p.x, menuBtn.modelData.items);
                    }
                }

                onClicked: {
                    if (root.openIndex === menuBtn.index) {
                        root.openIndex = -1;
                    } else {
                        const p = menuBtn.mapToItem(null, 0, menuBtn.height + 6);
                        root.openMenu(menuBtn.index, p.x, menuBtn.modelData.items);
                    }
                }
            }
        }
    }

    Item {
        id: overflowBtn
        visible: root.overflowStart < GlobalMenu.menus.length
        Layout.alignment: Qt.AlignVCenter
        implicitWidth: visible ? 24 : 0
        implicitHeight: 20

        readonly property bool isOpen: root.openIndex === -2
        readonly property bool isHovered: overflowMouse.containsMouse

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: overflowBtn.isOpen
                ? Colors.primaryContainer
                : (overflowBtn.isHovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent")

            Behavior on color {
                ColorAnimation { duration: Tokens.animInstant }
            }
        }

        Text {
            anchors.centerIn: parent
            text: "···"
            color: overflowBtn.isOpen ? Colors.onPrimaryContainerColor : Tokens.islandText
            font.family: Tokens.fontFamily
            font.pixelSize: 12
            font.weight: Font.Bold
            verticalAlignment: Text.AlignVCenter
            renderType: Text.NativeRendering
        }

        MouseArea {
            id: overflowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            onEntered: {
                if (root.openIndex !== -1 && root.openIndex !== -2) {
                    const p = overflowBtn.mapToItem(null, 0, overflowBtn.height + 6);
                    root.openOverflow(p.x);
                }
            }

            onClicked: {
                if (root.openIndex === -2) {
                    root.openIndex = -1;
                } else {
                    const p = overflowBtn.mapToItem(null, 0, overflowBtn.height + 6);
                    root.openOverflow(p.x);
                }
            }
        }
    }

    PopupMenu {
        id: popup
        targetScreen: root.targetScreen
        opened: root.openIndex >= 0
        onCloseRequested: root.openIndex = -1
    }

    PopupMenu {
        id: overflowPopup
        targetScreen: root.targetScreen
        opened: root.openIndex === -2
        onCloseRequested: root.openIndex = -1
    }
}
