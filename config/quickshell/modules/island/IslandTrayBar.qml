import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import "../../theme"
import "../../services"
import "../../components"

// Barra compacta de System Tray (StatusNotifierItem) para Hover e Control Center
Row {
    id: root

    property var parentWindow: null
    property int iconSize: 16
    property int itemSize: 24
    property int maxVisible: 6

    spacing: 4
    visible: trayRepeater.count > 0

    function resolveTrayIcon(item) {
        // Cria dependência reativa ao índice de ícones
        const _v = Apps.iconIndexVersion;
        if (!item) return "";
        const raw = String(item.icon || "");
        if (raw.startsWith("image://icon/")) {
            const namePart = raw.slice("image://icon/".length).split("?")[0].trim().toLowerCase();
            const idx = Apps.iconIndex;
            if (idx && namePart) {
                if (idx[namePart]) return "file://" + idx[namePart];
                if (namePart.endsWith("-symbolic") && idx[namePart.slice(0, -9)]) {
                    return "file://" + idx[namePart.slice(0, -9)];
                }
            }
            // Não entrega image://icon/... não resolvido para evitar placeholder quebrado do Qt
            return "";
        }
        return raw;
    }

    function fallbackGlyph(item) {
        const hay = ((item ? (item.id || "") + " " + (item.title || "") + " " + (item.icon || "") : "")).toLowerCase();
        if (hay.indexOf("update") >= 0 || hay.indexOf("pika") >= 0 || hay.indexOf("apt") >= 0) return "refresh";
        if (hay.indexOf("network") >= 0 || hay.indexOf("wifi") >= 0) return "wifi";
        if (hay.indexOf("bluetooth") >= 0) return "bluetooth";
        if (hay.indexOf("audio") >= 0 || hay.indexOf("volume") >= 0) return "volume_high";
        return "apps";
    }

    Repeater {
        id: trayRepeater
        model: SystemTray.items

        delegate: Rectangle {
            id: trayBtn
            required property var modelData
            required property int index

            visible: index < root.maxVisible
            width: root.itemSize
            height: root.itemSize
            radius: Tokens.radiusFull
            color: trayMouse.pressed
                ? Qt.rgba(1, 1, 1, 0.16)
                : (trayMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent")

            Behavior on color { ColorAnimation { duration: Tokens.animInstant } }

            Image {
                id: trayImg
                anchors.centerIn: parent
                width: root.iconSize
                height: root.iconSize
                source: root.resolveTrayIcon(trayBtn.modelData)
                fillMode: Image.PreserveAspectFit
                smooth: true
                asynchronous: true
                visible: status === Image.Ready
            }

            // Fallback nítido em Phosphor caso o ícone do SNI não carregue (ex: update-none do PikaOS)
            M3Icon {
                anchors.centerIn: parent
                visible: trayImg.status !== Image.Ready
                name: root.fallbackGlyph(trayBtn.modelData)
                size: Math.max(13, root.iconSize - 2)
                color: Colors.primary
            }

            MouseArea {
                id: trayMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor

                onClicked: mouse => {
                    const item = trayBtn.modelData;
                    if (!item) return;

                    if (mouse.button === Qt.MiddleButton) {
                        item.secondaryActivate();
                        return;
                    }

                    if (mouse.button === Qt.RightButton || item.onlyMenu) {
                        if (item.hasMenu && root.parentWindow) {
                            const pos = trayBtn.mapToItem(null, trayBtn.width / 2, trayBtn.height + 8);
                            if (typeof root.parentWindow.openTrayMenu === "function" && item.menu) {
                                root.parentWindow.openTrayMenu(item.menu, pos.x, pos.y);
                            } else {
                                item.display(root.parentWindow, pos.x, pos.y);
                            }
                        } else {
                            item.secondaryActivate();
                        }
                        return;
                    }

                    item.activate();
                }
            }
        }
    }
}
