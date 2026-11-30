import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../../components"

PanelWindow {
    id: dockWindow

    property bool hovered: false
    property bool popupHovered: false
    property int hoveredIndex: -1

    // Estado do popover (preview de janelas, menu de contexto ou Lixeira)
    property string popupMode: "" // "" | "windows" | "menu" | "trash"
    property string popupAppId: ""
    property bool popupIsPinned: false
    property real popupAnchorX: 0

    signal toggleLauncher()

    readonly property bool popupOpen: popupMode !== ""

    readonly property bool suppressedForFullscreenOrGame: Settings.hideInFullscreenOrGames
        && Niri.hasFullscreenOrGameOnOutput(
            screen ? screen.name : "",
            screen ? screen.width : 0,
            screen ? screen.height : 0
        )

    onSuppressedForFullscreenOrGameChanged: {
        if (suppressedForFullscreenOrGame) {
            hideTimer.stop();
            hovered = false;
            hoveredIndex = -1;
            closePopup();
        }
    }

    visible: Displays.shouldShowDock(screen ? screen.name : "")

    // Visibilidade da Dock: "always" (sempre), "smart" (oculta só com janela tiled no monitor), "autohide" (oculta sempre)
    readonly property bool shouldShow: {
        if (suppressedForFullscreenOrGame) return false;
        if (Settings.dockHideMode === "always") return true;
        if (Niri.overviewOpen || hovered || popupOpen) return true;
        if (Settings.dockHideMode === "autohide") return false;
        // Modo inteligente ("smart"): visível se não houver janela tiled ocupando o workspace ativo deste monitor
        return !Niri.hasBlockingWindowOnOutput(screen ? screen.name : "");
    }

    // Janelas atualizadas em tempo real para o popover de janelas abertas
    readonly property var popupWindows: {
        if (!popupAppId) return [];
        return Niri.windows.filter(w => Apps.matchesAppId(popupAppId, w.app_id || ""));
    }

    // Debounce para evitar fechamento acidental ao mover o mouse entre ícones e popover
    Timer {
        id: hideTimer
        interval: 280
        repeat: false
        onTriggered: {
            if (!hitboxHover.hovered && !dockContainerHover.hovered && !edgeHoverHandler.hovered && !dockWindow.popupHovered && dockWindow.hoveredIndex < 0 && dockWindow.popupMode !== "menu" && dockWindow.popupMode !== "trash") {
                dockWindow.hovered = false;
                if (dockWindow.popupMode === "windows") {
                    dockWindow.closePopup();
                }
            }
        }
    }

    function keepVisible() {
        hideTimer.stop();
        dockWindow.hovered = true;
    }

    function scheduleHide() {
        hideTimer.restart();
    }

    function closePopup() {
        popupMode = "";
        popupAppId = "";
        popupHovered = false;
    }

    function openContextMenu(appId, openWins, isPinned, centerX) {
        keepVisible();
        popupAppId = appId;
        popupIsPinned = isPinned;
        popupAnchorX = centerX;
        popupMode = "menu";
    }

    function openWindowPreview(appId, openWins, centerX) {
        if (popupMode === "menu" || popupMode === "trash") return;
        keepVisible();
        popupAppId = appId;
        popupIsPinned = Apps.isPinned(appId);
        popupAnchorX = centerX;
        popupMode = "windows";
    }

    function openTrashMenu(centerX) {
        keepVisible();
        Trash.refresh();
        popupAppId = "";
        popupAnchorX = centerX;
        popupMode = (popupMode === "trash") ? "" : "trash";
    }

    // Agrupa janelas abertas que não pertencem aos apps fixados
    readonly property var unpinnedRunningApps: {
        const groups = [];
        const seen = {};
        for (const win of Niri.windows) {
            const wid = win.app_id || "";
            if (!wid) continue;
            const isPinned = Apps.pinnedApps.some(p => Apps.matchesAppId(p, wid));
            if (isPinned) continue;

            const key = wid.toLowerCase();
            if (!seen[key]) {
                seen[key] = {
                    appId: wid,
                    title: win.title || "",
                    windows: [],
                    isFocused: false
                };
                groups.push(seen[key]);
            }
            seen[key].windows.push(win);
            if (win.is_focused || (Niri.focusedWindow && Niri.focusedWindow.id === win.id)) {
                seen[key].isFocused = true;
            }
        }
        return groups;
    }

    function windowsForPinned(appId) {
        return Niri.windows.filter(w => Apps.matchesAppId(appId, w.app_id || ""));
    }

    function isPinnedFocused(appId) {
        return windowsForPinned(appId).some(
            w => w.is_focused || (Niri.focusedWindow && Niri.focusedWindow.id === w.id)
        );
    }

    anchors {
        bottom: true
        left: true
        right: true
    }

    // Altura fixa estável (acomoda dock + tooltips + popovers sem redimensionar a superfície Wayland!)
    implicitHeight: 360
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.layer: popupOpen ? WlrLayer.Overlay : WlrLayer.Top

    // Máscara de entrada estável:
    // - Popover aberto -> scrim inteiro captura clique fora e hover no popover
    // - Suprimida em fullscreen/jogo -> máscara 0x0 (não captura nenhum input enquanto anima a saída)
    // - Dock visível -> dockHitbox fixo (cobre borda inferior + dock + tooltips sem flicker!)
    // - Dock oculta -> faixa de 6px na borda inferior
    mask: Region {
        item: dockWindow.popupOpen
            ? popupScrim
            : (dockWindow.suppressedForFullscreenOrGame
                ? emptyMask
                : (dockWindow.shouldShow ? dockHitbox : edgeTrigger))
    }

    Item {
        id: emptyMask
        width: 0
        height: 0
    }

    // Scrim transparente para fechar popovers ao clicar fora
    Item {
        id: popupScrim
        anchors.fill: parent

        MouseArea {
            anchors.fill: parent
            enabled: dockWindow.popupOpen
            onClicked: dockWindow.closePopup()
        }
    }

    // Faixa sensível de 6px na borda inferior para revelar a dock quando oculta
    Item {
        id: edgeTrigger
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 6

        HoverHandler {
            id: edgeHoverHandler
            enabled: !dockWindow.suppressedForFullscreenOrGame
            onHoveredChanged: {
                if (hovered) dockWindow.keepVisible();
                else dockWindow.scheduleHide();
            }
        }
    }

    // Hitbox estacionário da dock (engloba dockContainer + ícones + margem inferior!)
    Item {
        id: dockHitbox
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: dockContainer.width + 48
        height: Tokens.dockHeight + Tokens.dockBottomMargin + 40

        HoverHandler {
            id: hitboxHover
            enabled: !dockWindow.suppressedForFullscreenOrGame
            onHoveredChanged: {
                if (hovered) {
                    dockWindow.keepVisible();
                } else {
                    dockWindow.hoveredIndex = -1;
                    dockWindow.scheduleHide();
                }
            }
        }

        // Cápsula principal da Dock (filha de dockHitbox -> HoverHandler nunca perde foco sobre os apps!)
        Rectangle {
            id: dockContainer
            anchors.bottom: parent.bottom
            anchors.bottomMargin: dockWindow.shouldShow ? Settings.dockBottomMargin : -(Settings.dockIconSize + 48)
            anchors.horizontalCenter: parent.horizontalCenter

            width: dockRow.implicitWidth + 24
            height: Settings.dockIconSize + 20
            radius: Tokens.radiusXl

            color: Colors.withAlpha(Tokens.islandBg, Settings.surfaceOpacity)
            border.width: Settings.borderOpacity > 0.005 ? 1 : 0
            border.color: Qt.rgba(1, 1, 1, Settings.borderOpacity)
            opacity: dockWindow.shouldShow ? 1.0 : 0.0
            scale: dockWindow.shouldShow ? 1.0 : 0.94

            Behavior on anchors.bottomMargin {
                SpringAnimation { spring: 4.8; damping: 0.42; epsilon: 0.5 }
            }
            Behavior on opacity {
                NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                SpringAnimation { spring: 5.0; damping: 0.44; epsilon: 0.005 }
            }
            Behavior on width {
                SpringAnimation { spring: 5.2; damping: 0.44; epsilon: 0.5 }
            }

            HoverHandler {
                id: dockContainerHover
                enabled: !dockWindow.suppressedForFullscreenOrGame
                onHoveredChanged: {
                    if (hovered) dockWindow.keepVisible();
                    else dockWindow.scheduleHide();
                }
            }

        RowLayout {
            id: dockRow
            anchors.centerIn: parent
            spacing: 6

            // 1. Apps fixados (persistidos em dock-pinned.json)
            Repeater {
                model: Apps.pinnedApps

                delegate: DockItem {
                    required property string modelData
                    required property int index

                    appId: modelData
                    dockIndex: index
                    hoveredIndex: dockWindow.hoveredIndex
                    openWindows: dockWindow.windowsForPinned(modelData)
                    isFocused: dockWindow.isPinnedFocused(modelData)
                    isPinned: true
                    popupOpen: dockWindow.popupOpen

                    onItemHovered: (idx, active) => {
                        if (active) {
                            dockWindow.hoveredIndex = idx;
                            dockWindow.keepVisible();
                        } else if (dockWindow.hoveredIndex === idx) {
                            dockWindow.hoveredIndex = -1;
                            dockWindow.scheduleHide();
                        }
                    }
                    onRequestContextMenu: (aid, wins, pinned, cx) => dockWindow.openContextMenu(aid, wins, pinned, cx)
                    onRequestWindowPreview: (aid, wins, cx) => dockWindow.openWindowPreview(aid, wins, cx)
                }
            }

            // Divisor antes de apps em execução não fixados
            Rectangle {
                visible: dockWindow.unpinnedRunningApps.length > 0
                implicitWidth: 1
                implicitHeight: 24
                color: Qt.rgba(1, 1, 1, 0.14)
            }

            // 2. Apps em execução não fixados
            Repeater {
                model: dockWindow.unpinnedRunningApps

                delegate: DockItem {
                    required property var modelData
                    required property int index

                    appId: modelData.appId
                    dockIndex: Apps.pinnedApps.length + index
                    hoveredIndex: dockWindow.hoveredIndex
                    openWindows: modelData.windows
                    isFocused: modelData.isFocused
                    isPinned: false
                    popupOpen: dockWindow.popupOpen

                    onItemHovered: (idx, active) => {
                        if (active) {
                            dockWindow.hoveredIndex = idx;
                            dockWindow.keepVisible();
                        } else if (dockWindow.hoveredIndex === idx) {
                            dockWindow.hoveredIndex = -1;
                            dockWindow.scheduleHide();
                        }
                    }
                    onRequestContextMenu: (aid, wins, pinned, cx) => dockWindow.openContextMenu(aid, wins, pinned, cx)
                    onRequestWindowPreview: (aid, wins, cx) => dockWindow.openWindowPreview(aid, wins, cx)
                }
            }

            // Divisor antes das utilidades (Lixeira, Launcher, Overview)
            Rectangle {
                visible: Settings.dockShowTrash || Settings.dockShowLauncher || Settings.dockShowOverview
                implicitWidth: 1
                implicitHeight: 24
                color: Qt.rgba(1, 1, 1, 0.14)
            }

            // 3. Módulo Lixeira (Trash) estilo Dhruva com badge de contagem
            Item {
                id: trashBtn
                visible: Settings.dockShowTrash
                readonly property int myIdx: Apps.pinnedApps.length + dockWindow.unpinnedRunningApps.length
                readonly property bool isHot: Settings.dockMagnification && dockWindow.hoveredIndex === myIdx

                implicitWidth: Settings.dockIconSize
                implicitHeight: Settings.dockIconSize

                Rectangle {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: trashBtn.isHot ? -5 : 0
                    width: Settings.dockIconSize
                    height: Settings.dockIconSize
                    radius: Tokens.radiusSm
                    color: dockWindow.popupMode === "trash"
                        ? Colors.withAlpha(Colors.primary, 0.22)
                        : (trashMouse.containsMouse ? Tokens.islandCardAltBg : Tokens.islandCardBg)
                    border.width: 1
                    border.color: dockWindow.popupMode === "trash"
                        ? Colors.withAlpha(Colors.primary, 0.5)
                        : Qt.rgba(1, 1, 1, 0.06)
                    scale: trashMouse.pressed ? 0.92 : (trashBtn.isHot ? 1.16 : 1.0)

                    Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.42; epsilon: 0.005 } }
                    Behavior on anchors.verticalCenterOffset { SpringAnimation { spring: 5.5; damping: 0.42; epsilon: 0.2 } }
                    Behavior on color { ColorAnimation { duration: Tokens.animFast } }

                    M3StateLayer {
                        hovered: trashMouse.containsMouse
                        pressed: trashMouse.pressed
                        stateColor: Tokens.islandText
                    }

                    M3Icon {
                        anchors.centerIn: parent
                        name: Trash.isEmpty ? "trash_can" : "trash"
                        size: 19
                        color: Trash.isEmpty ? Tokens.islandSubtext : Tokens.islandText
                    }

                    // Badge numérico quando há itens na Lixeira
                    Rectangle {
                        visible: !Trash.isEmpty
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: -3
                        anchors.rightMargin: -3
                        implicitWidth: Math.max(16, trashBadgeTxt.implicitWidth + 6)
                        height: 16
                        radius: Tokens.radiusFull
                        color: Colors.primary

                        Text {
                            id: trashBadgeTxt
                            anchors.centerIn: parent
                            text: Trash.itemCount > 99 ? "99+" : String(Trash.itemCount)
                            color: Colors.onPrimaryColor
                            font.family: Tokens.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }

                    MouseArea {
                        id: trashMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor

                        onEntered: {
                            dockWindow.hoveredIndex = trashBtn.myIdx;
                            dockWindow.keepVisible();
                        }
                        onExited: {
                            if (dockWindow.hoveredIndex === trashBtn.myIdx) dockWindow.hoveredIndex = -1;
                        }
                        onClicked: mouse => {
                            const pos = trashBtn.mapToItem(null, trashBtn.width / 2, 0);
                            if (mouse.button === Qt.RightButton) {
                                dockWindow.openTrashMenu(pos.x);
                            } else {
                                dockWindow.openTrashMenu(pos.x);
                            }
                        }
                    }
                }
            }

            // 4. Botão do Launcher de Aplicativos
            Item {
                id: launcherBtn
                visible: Settings.dockShowLauncher
                readonly property int myIdx: Apps.pinnedApps.length + dockWindow.unpinnedRunningApps.length + 1
                readonly property bool isHot: Settings.dockMagnification && dockWindow.hoveredIndex === myIdx

                implicitWidth: Settings.dockIconSize
                implicitHeight: Settings.dockIconSize

                Rectangle {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: launcherBtn.isHot ? -5 : 0
                    width: Settings.dockIconSize
                    height: Settings.dockIconSize
                    radius: Tokens.radiusSm
                    color: launcherBtnMouse.containsMouse ? Tokens.islandCardAltBg : Tokens.islandCardBg
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.06)
                    scale: launcherBtnMouse.pressed ? 0.92 : (launcherBtn.isHot ? 1.16 : 1.0)

                    Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.42; epsilon: 0.005 } }
                    Behavior on anchors.verticalCenterOffset { SpringAnimation { spring: 5.5; damping: 0.42; epsilon: 0.2 } }
                    Behavior on color { ColorAnimation { duration: Tokens.animFast } }

                    M3StateLayer {
                        hovered: launcherBtnMouse.containsMouse
                        pressed: launcherBtnMouse.pressed
                        stateColor: Tokens.islandText
                    }

                    M3Icon {
                        anchors.centerIn: parent
                        name: "apps"
                        size: 19
                        color: Tokens.islandText
                    }

                    MouseArea {
                        id: launcherBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            dockWindow.hoveredIndex = launcherBtn.myIdx;
                            dockWindow.keepVisible();
                        }
                        onExited: {
                            if (dockWindow.hoveredIndex === launcherBtn.myIdx) dockWindow.hoveredIndex = -1;
                        }
                        onClicked: {
                            dockWindow.closePopup();
                            dockWindow.toggleLauncher();
                        }
                    }
                }
            }

            // 5. Botão para abrir o Overview do Niri
            Item {
                id: overviewBtn
                visible: Settings.dockShowOverview
                readonly property int myIdx: Apps.pinnedApps.length + dockWindow.unpinnedRunningApps.length + 2
                readonly property bool isHot: Settings.dockMagnification && dockWindow.hoveredIndex === myIdx

                implicitWidth: Settings.dockIconSize
                implicitHeight: Settings.dockIconSize

                Rectangle {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: overviewBtn.isHot ? -5 : 0
                    width: Settings.dockIconSize
                    height: Settings.dockIconSize
                    radius: Niri.overviewOpen ? Tokens.radiusFull : Tokens.radiusSm
                    color: Niri.overviewOpen
                        ? Colors.primaryContainer
                        : (overviewBtnMouse.containsMouse ? Tokens.islandCardAltBg : Tokens.islandCardBg)
                    border.width: Niri.overviewOpen ? 0 : 1
                    border.color: Qt.rgba(1, 1, 1, 0.06)
                    scale: overviewBtnMouse.pressed ? 0.92 : (overviewBtn.isHot ? 1.16 : 1.0)

                    Behavior on color { ColorAnimation { duration: Tokens.animFast } }
                    Behavior on radius { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }
                    Behavior on scale { SpringAnimation { spring: 5.5; damping: 0.42; epsilon: 0.005 } }
                    Behavior on anchors.verticalCenterOffset { SpringAnimation { spring: 5.5; damping: 0.42; epsilon: 0.2 } }

                    M3StateLayer {
                        hovered: overviewBtnMouse.containsMouse
                        pressed: overviewBtnMouse.pressed
                        stateColor: Niri.overviewOpen ? Colors.onPrimaryContainerColor : Tokens.islandText
                    }

                    M3Icon {
                        anchors.centerIn: parent
                        name: "overview"
                        size: 19
                        color: Niri.overviewOpen ? Colors.onPrimaryContainerColor : Tokens.islandText
                    }

                    MouseArea {
                        id: overviewBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            dockWindow.hoveredIndex = overviewBtn.myIdx;
                            dockWindow.keepVisible();
                        }
                        onExited: {
                            if (dockWindow.hoveredIndex === overviewBtn.myIdx) dockWindow.hoveredIndex = -1;
                        }
                        onClicked: {
                            dockWindow.closePopup();
                            Niri.toggleOverview();
                        }
                    }
                }
            }
        }
        }
    }

    // Popover flutuante (Janelas abertas / Menu de contexto / Lixeira)
    DockPopup {
        id: dockPopup
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tokens.dockHeight + Tokens.dockBottomMargin + 14
        mode: dockWindow.popupMode
        appId: dockWindow.popupAppId
        openWindows: dockWindow.popupWindows
        isPinned: dockWindow.popupIsPinned
        anchorCenterX: dockWindow.popupAnchorX
        maxParentWidth: dockWindow.width
        z: 30

        onRequestClose: dockWindow.closePopup()
        onPopupHovered: active => {
            dockWindow.popupHovered = active;
            if (active) dockWindow.keepVisible();
            else dockWindow.scheduleHide();
        }
    }
}
