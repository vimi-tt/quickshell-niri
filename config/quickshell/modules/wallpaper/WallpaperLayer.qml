import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../services"

PanelWindow {
    id: bgWindow

    visible: Wallpaper.currentPath !== ""
    focusable: false
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "#09090b"

    property bool showSlotA: true
    property string slotASource: ""
    property string slotBSource: ""

    function applyPath(path) {
        if (!path) return;
        const url = path.startsWith("file://") ? path : ("file://" + path);
        if (showSlotA) {
            if (slotASource === url) return;
            slotBSource = url;
        } else {
            if (slotBSource === url) return;
            slotASource = url;
        }
    }

    Component.onCompleted: {
        if (Wallpaper.currentPath !== "") {
            slotASource = Wallpaper.currentPath.startsWith("file://")
                ? Wallpaper.currentPath
                : ("file://" + Wallpaper.currentPath);
            showSlotA = true;
        }
    }

    Connections {
        target: Wallpaper
        function onCurrentPathChanged() {
            bgWindow.applyPath(Wallpaper.currentPath);
        }
    }

    Image {
        id: imgA
        anchors.fill: parent
        source: bgWindow.slotASource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        smooth: true
        sourceSize: Qt.size(Math.max(1280, bgWindow.width), Math.max(720, bgWindow.height))
        opacity: bgWindow.showSlotA ? 1.0 : 0.0
        z: bgWindow.showSlotA ? 2 : 1

        Behavior on opacity {
            NumberAnimation { duration: 520; easing.type: Easing.OutCubic }
        }

        onStatusChanged: {
            if (status === Image.Ready && !bgWindow.showSlotA && source !== "") {
                bgWindow.showSlotA = true;
            }
        }
    }

    Image {
        id: imgB
        anchors.fill: parent
        source: bgWindow.slotBSource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        smooth: true
        sourceSize: Qt.size(Math.max(1280, bgWindow.width), Math.max(720, bgWindow.height))
        opacity: bgWindow.showSlotA ? 0.0 : 1.0
        z: bgWindow.showSlotA ? 1 : 2

        Behavior on opacity {
            NumberAnimation { duration: 520; easing.type: Easing.OutCubic }
        }

        onStatusChanged: {
            if (status === Image.Ready && bgWindow.showSlotA && source !== "") {
                bgWindow.showSlotA = false;
            }
        }
    }
}
