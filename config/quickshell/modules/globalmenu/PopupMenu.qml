import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../theme"
import "../../services"
import "../../components"

Scope {
    id: root

    property bool opened: false
    property int xPos: 0
    property int yPos: 40
    property var items: []
    property var targetScreen: null
    signal closeRequested()

    property int subIndex: -1
    property bool subKeep: false
    property var subItems: []
    property int subX: 0
    property int subY: 0

    onOpenedChanged: {
        if (!root.opened) {
            root.subIndex = -1;
            root.subKeep = false;
            root.subItems = [];
        }
    }

    onSubIndexChanged: {
        if (root.subIndex !== -1 && root.items && root.items[root.subIndex]) {
            root.subItems = root.items[root.subIndex].submenu || [];
            root.subKeep = true;
        }
    }

    function openSub(index, x, y) {
        root.subIndex = index;
        root.subX = x;
        root.subY = y;
    }

    function trigger(modelData) {
        if (GlobalMenu.triggerItem(modelData)) {
            root.subIndex = -1;
            root.closeRequested();
        }
    }

    Loader {
        active: root.opened
        sourceComponent: Component {
            PanelWindow {
                id: panel
                screen: root.targetScreen || Quickshell.screens[0]

                property bool entered: false
                Component.onCompleted: panel.entered = true

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }
                color: "transparent"
                exclusiveZone: -1
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "quickshell:globalmenu"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                MouseArea {
                    anchors.fill: parent
                    z: 0
                    onClicked: root.closeRequested()
                }

                Rectangle {
                    id: menuContainer
                    readonly property int menuWidth: 292
                    readonly property int clampedX: Math.max(8, Math.min(panel.width - menuWidth - 8, root.xPos))
                    readonly property int clampedY: Math.max(8, Math.min(panel.height - height - 8, root.yPos))

                    x: clampedX
                    y: clampedY
                    width: menuWidth
                    height: itemsColumn.implicitHeight + 12
                    z: 1
                    radius: Tokens.radiusMd
                    color: Colors.withAlpha(Colors.surfaceContainerHigh, Math.max(0.94, Settings.surfaceOpacity))
                    border.width: 1
                    border.color: Colors.withAlpha(Colors.outlineVariant, 0.85)
                    clip: true

                    opacity: (root.opened && panel.entered) ? 1.0 : 0.0
                    scale: (root.opened && panel.entered) ? 1.0 : 0.96
                    transformOrigin: Item.TopLeft

                    Behavior on opacity {
                        NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                    }

                    // Impede que cliques na borda do popup fechem pelo scrim
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {}
                    }

                    ColumnLayout {
                        id: itemsColumn
                        x: 0
                        y: 6
                        width: menuContainer.width
                        spacing: 2

                        Repeater {
                            model: root.items

                            delegate: Item {
                                id: menuRow
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                Layout.preferredHeight: modelData.separator ? 9 : 30

                                readonly property bool isDisabled: menuRow.modelData.disabled === true
                                readonly property bool hasSubmenu: !!(menuRow.modelData.submenu && menuRow.modelData.submenu.length > 0)
                                readonly property bool hasAction: !!((menuRow.modelData.chord && menuRow.modelData.chord.length > 0) || (menuRow.modelData.key && menuRow.modelData.key !== ""))
                                readonly property bool isHovered: (rowMouse.containsMouse || root.subIndex === menuRow.index) && !isDisabled

                                Rectangle {
                                    visible: menuRow.modelData.separator === true
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 1
                                    color: Colors.withAlpha(Colors.outlineVariant, 0.7)
                                }

                                Rectangle {
                                    visible: !menuRow.modelData.separator
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    radius: Tokens.radiusXs
                                    color: menuRow.isHovered ? Colors.primaryContainer : "transparent"

                                    Behavior on color {
                                        ColorAnimation { duration: Tokens.animInstant }
                                    }
                                }

                                RowLayout {
                                    visible: !menuRow.modelData.separator
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    spacing: 10

                                    Item {
                                        Layout.preferredWidth: 15
                                        Layout.preferredHeight: 15
                                        visible: !!menuRow.modelData.icon

                                        Image {
                                            id: rowIcon
                                            anchors.fill: parent
                                            source: menuRow.modelData.icon ? Qt.resolvedUrl("../../assets/icons/globalmenu/" + menuRow.modelData.icon) : ""
                                            sourceSize: Qt.size(16, 16)
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            visible: false
                                        }

                                        MultiEffect {
                                            anchors.fill: rowIcon
                                            source: rowIcon
                                            colorization: 1.0
                                            colorizationColor: menuRow.isDisabled
                                                ? Colors.withAlpha(Colors.onSurfaceColor, Tokens.stateDisabled)
                                                : (menuRow.isHovered ? Colors.onPrimaryContainerColor : Colors.onSurfaceVariant)
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: menuRow.modelData.label || ""
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: Tokens.typeBodyMedium
                                        font.weight: menuRow.isHovered ? Font.Medium : Font.Normal
                                        color: menuRow.isDisabled
                                            ? Colors.withAlpha(Colors.onSurfaceColor, Tokens.stateDisabled)
                                            : (menuRow.isHovered ? Colors.onPrimaryContainerColor : Colors.onSurfaceColor)
                                        elide: Text.ElideRight
                                        renderType: Text.NativeRendering
                                    }

                                    Text {
                                        visible: menuRow.hasSubmenu || menuRow.hasAction
                                        text: menuRow.hasSubmenu
                                            ? "›"
                                            : (menuRow.modelData.chord
                                                ? ShortcutSymbols.formatChord(menuRow.modelData.chord)
                                                : ShortcutSymbols.format(menuRow.modelData.mods, menuRow.modelData.key))
                                        font.family: menuRow.hasSubmenu ? Tokens.fontFamily : Tokens.fontMono
                                        font.pixelSize: menuRow.hasSubmenu ? 15 : 11
                                        color: menuRow.isDisabled
                                            ? Colors.withAlpha(Colors.onSurfaceColor, Tokens.stateDisabled)
                                            : (menuRow.isHovered ? Colors.withAlpha(Colors.onPrimaryContainerColor, 0.85) : Colors.onSurfaceVariant)
                                        renderType: Text.NativeRendering
                                    }
                                }

                                MouseArea {
                                    id: rowMouse
                                    visible: !menuRow.modelData.separator
                                    anchors.fill: parent
                                    hoverEnabled: !menuRow.isDisabled
                                    enabled: !menuRow.isDisabled
                                    cursorShape: Qt.PointingHandCursor

                                    onEntered: {
                                        if (menuRow.hasSubmenu) {
                                            if (root.subIndex !== menuRow.index) {
                                                const p = menuRow.mapToItem(null, menuContainer.width - 4, 0);
                                                root.openSub(menuRow.index, p.x, p.y);
                                            }
                                        } else {
                                            root.subIndex = -1;
                                        }
                                    }

                                    onClicked: {
                                        if (menuRow.hasSubmenu) {
                                            const p = menuRow.mapToItem(null, menuContainer.width - 4, 0);
                                            root.openSub(menuRow.index, p.x, p.y);
                                        } else {
                                            root.trigger(menuRow.modelData);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Loader {
        id: subLoader
        active: root.subKeep && root.opened
        source: "PopupMenu.qml"
        onLoaded: {
            item.targetScreen = Qt.binding(function() { return root.targetScreen; });
            item.opened = Qt.binding(function() { return root.subIndex !== -1; });
            item.xPos = Qt.binding(function() { return root.subX; });
            item.yPos = Qt.binding(function() { return root.subY; });
            item.items = Qt.binding(function() { return root.subItems; });
            item.closeRequested.connect(function() {
                root.subIndex = -1;
                root.closeRequested();
            });
        }
    }
}
