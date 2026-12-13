import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import "../../theme"
import "../../services"
import "../../components"

PanelWindow {
    id: islandWindow

    property bool expanded: false
    property bool hovered: false
    property bool autoHideRevealed: false
    property int activeTab: 0 // 0 = Controle, 1 = Sistema, 2 = Notificações
    signal openSettings()
    signal openSession()

    readonly property bool trayMenuOpen: trayMenu.open
    readonly property bool suppressedForFullscreenOrGame: Settings.hideInFullscreenOrGames
        && Niri.hasFullscreenOrGameOnOutput(
            screen ? screen.name : "",
            screen ? screen.width : 0,
            screen ? screen.height : 0
        )

    onSuppressedForFullscreenOrGameChanged: {
        if (suppressedForFullscreenOrGame) {
            hoverExitTimer.stop();
            autoHideTimer.stop();
            osdTimer.stop();
            keyLockTimer.stop();
            toastTimer.stop();
            hovered = false;
            autoHideRevealed = false;
            osdActive = false;
            keyLockActive = false;
            toastActive = false;
        }
    }

    readonly property bool islandShouldAutoHide: {
        if (suppressedForFullscreenOrGame) return true;
        if (Settings.islandHideMode === "always") return false;
        if (Settings.islandHideMode === "smart") {
            return !Niri.overviewOpen && Niri.hasBlockingWindowOnOutput(screen ? screen.name : "");
        }
        return !Niri.overviewOpen;
    }
    readonly property bool isHidden: islandShouldAutoHide
        && !expanded
        && !trayMenuOpen
        && !osdActive
        && !keyLockActive
        && !toastActive
        && !notifBannerActive
        && !hovered
        && !autoHideRevealed

    function openTrayMenu(menuHandle, ax, ay) {
        if (!menuHandle) return;
        hoverExitTimer.stop();
        autoHideTimer.stop();
        autoHideRevealed = true;
        trayMenu.openFor(menuHandle, ax, ay);
    }

    visible: Displays.shouldShowIsland(screen ? screen.name : "")
        && (!suppressedForFullscreenOrGame || pill.opacity > 0.01)

    // Estados transitórios: OSD, Toast (Bateria/Bluetooth) e Notificação
    property bool osdActive: false
    property string osdKind: "volume"
    property real osdValue: 0.0
    property bool osdMuted: false

    property bool keyLockActive: false
    property string keyLockKind: "capslock"
    property bool keyLockState: false

    property bool toastActive: false
    property string toastKind: "charging"
    property string toastTitle: ""
    property string toastSubtitle: ""
    property int toastPercent: -1

    readonly property bool islandNotifEnabled: Settings.notifBannerEnabled
        && (Settings.notifStyle === "island" || Settings.notifStyle === "both")
        && Displays.shouldShowNotif(screen ? screen.name : "")
        && !suppressedForFullscreenOrGame
    readonly property var activeIslandNotif: (islandNotifEnabled && Notifications.popups.length > 0)
        ? Notifications.popups[0]
        : null
    readonly property bool notifBannerActive: activeIslandNotif !== null
    readonly property var bannerNotif: activeIslandNotif

    property string currentTime: Qt.formatTime(new Date(), "HH:mm")
    property string currentDate: Qt.formatDate(new Date(), "ddd d MMM")
    property int playerIndex: 0

    readonly property var players: Mpris.players.values
    readonly property var activePlayer: {
        if (players.length === 0) return null;
        return players[playerIndex % players.length];
    }
    readonly property bool isPlaying: activePlayer !== null && activePlayer.isPlaying
    readonly property var screenWorkspaces: Niri.workspacesForOutput(screen ? screen.name : "")

    function cyclePlayer() {
        if (players.length <= 1) return;
        playerIndex = (playerIndex + 1) % players.length;
    }

    readonly property string liveKind: {
        if (Activities.recording) return "recording";
        if (Activities.downloading) return "download";
        if (Timers.active) return "timer";
        if (isPlaying) return "media";
        return "none";
    }

    readonly property string hoverKind: {
        if (Activities.recording) return "recording";
        if (Activities.downloading) return "download";
        if (Timers.active) return "timer";
        if (isPlaying) return "media";
        return "ws";
    }

    readonly property string mode: {
        if (expanded) return "expanded";
        if (keyLockActive) return "keylock";
        if (osdActive) return "osd";
        if (toastActive) return "toast";
        if (notifBannerActive && bannerNotif !== null) return "notif";
        if (hovered) return "hover_" + hoverKind;
        if (liveKind !== "none") return "live";
        return "idle";
    }

    function showToast(kind, title, subtitle, percent) {
        if (expanded || suppressedForFullscreenOrGame || !Settings.toastEnabled || !Displays.shouldShowOsd(screen ? screen.name : "")) return;
        toastKind = kind;
        toastTitle = title;
        toastSubtitle = subtitle;
        toastPercent = percent;
        toastActive = true;
        toastTimer.restart();
    }

    onIsPlayingChanged: Cava.active = isPlaying && Settings.showCava
    Component.onCompleted: Cava.active = isPlaying && Settings.showCava

    readonly property string _activeTrackKey: activePlayer
        ? ((activePlayer.trackArtist || "") + "|" + (activePlayer.trackTitle || ""))
        : ""

    on_ActiveTrackKeyChanged: {
        if (activePlayer && activePlayer.trackTitle) {
            Lyrics.syncTrack(activePlayer.trackTitle, activePlayer.trackArtist || "", activePlayer.length || 0);
        } else {
            Lyrics.syncTrack("", "", 0);
        }
    }

    Timer {
        interval: 250
        running: islandWindow.isPlaying && Lyrics.hasSynced && (islandWindow.expanded || islandWindow.hovered)
        repeat: true
        onTriggered: {
            if (islandWindow.activePlayer) {
                Lyrics.updatePosition(islandWindow.activePlayer.position || 0);
            }
        }
    }
    Connections {
        target: Settings
        function onShowCavaChanged() {
            Cava.active = islandWindow.isPlaying && Settings.showCava;
        }
    }
    onExpandedChanged: {
        System.telemetryActive = (expanded && activeTab === 1);
        if (expanded) {
            hovered = false;
            System.refresh();
            Audio.refreshSinks();
            Audio.refreshSinkInputs();
            escapeScope.forceActiveFocus();
        }
    }
    onActiveTabChanged: {
        System.telemetryActive = (expanded && activeTab === 1);
    }

    // Relógio e data compartilhados entre as sub-views
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            const now = new Date();
            islandWindow.currentTime = Qt.formatTime(now, Settings.clockFormat);
            islandWindow.currentDate = Qt.formatDate(now, "ddd d MMM");
        }
    }

    // Debounce na saída do hover para interação estável com botões/seek
    Timer {
        id: hoverExitTimer
        interval: 220
        repeat: false
        onTriggered: {
            if (!pillHover.hovered) {
                islandWindow.hovered = false;
            }
        }
    }

    Timer {
        id: autoHideTimer
        interval: 480
        onTriggered: {
            if (!pillHover.hovered && !topEdgeHover.hovered && !islandWindow.expanded && !islandWindow.trayMenuOpen) {
                islandWindow.autoHideRevealed = false;
            }
        }
    }

    // Gatilho invisível na borda superior para revelar a ilha quando auto-hide está ativo
    Item {
        id: topEdgeTrigger
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: 320
        height: 8

        HoverHandler {
            id: topEdgeHover
            enabled: Settings.islandHideMode !== "always" && !islandWindow.expanded && !islandWindow.suppressedForFullscreenOrGame
            onHoveredChanged: {
                if (hovered) {
                    autoHideTimer.stop();
                    islandWindow.autoHideRevealed = true;
                } else {
                    autoHideTimer.restart();
                }
            }
        }
    }

    // Superfície Wayland estável (não redimensiona a cada frame!)
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusiveZone: -1
    color: "transparent"
    WlrLayershell.layer: (expanded || trayMenuOpen) ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: (expanded || trayMenuOpen) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Máscara de entrada:
    // - Aberta/menu -> scrim total
    // - Suprimida em fullscreen/jogo -> máscara 0x0 (zero input enquanto anima a saída)
    // - Oculta -> gatilho superior; Visível -> pílula
    mask: Region {
        item: (islandWindow.expanded || islandWindow.trayMenuOpen)
            ? backdrop
            : (islandWindow.suppressedForFullscreenOrGame
                ? emptyMask
                : (islandWindow.isHidden ? topEdgeTrigger : pill))
    }

    Item {
        id: emptyMask
        width: 0
        height: 0
    }

    // Fecha com Escape (volta de sub-telas antes de fechar a ilha)
    Item {
        id: escapeScope
        focus: islandWindow.expanded || islandWindow.trayMenuOpen
        Keys.onEscapePressed: {
            if (islandWindow.trayMenuOpen) {
                trayMenu.popSubmenu();
                return;
            }
            if (islandWindow.activeTab === 0 && controlCenterView.handleEscape()) {
                return;
            }
            islandWindow.expanded = false;
        }
    }

    // Escuta eventos de OSD (Áudio, Brilho e CapsLock/NumLock)
    Connections {
        target: Audio
        function onOsdTriggered(kind, value, isMuted) {
            if (islandWindow.expanded || islandWindow.suppressedForFullscreenOrGame || !Settings.osdEnabled || !Displays.shouldShowOsd(islandWindow.screen ? islandWindow.screen.name : "")) return;
            islandWindow.keyLockActive = false;
            keyLockTimer.stop();
            islandWindow.osdKind = kind;
            islandWindow.osdValue = value;
            islandWindow.osdMuted = isMuted;
            islandWindow.osdActive = true;
            osdTimer.restart();
        }
    }

    Connections {
        target: Brightness
        function onOsdTriggered(value) {
            if (islandWindow.expanded || islandWindow.suppressedForFullscreenOrGame || !Settings.osdEnabled || !Displays.shouldShowOsd(islandWindow.screen ? islandWindow.screen.name : "")) return;
            islandWindow.keyLockActive = false;
            keyLockTimer.stop();
            islandWindow.osdKind = "brightness";
            islandWindow.osdValue = value;
            islandWindow.osdMuted = false;
            islandWindow.osdActive = true;
            osdTimer.restart();
        }
    }

    Connections {
        target: KeyLocks
        function onKeyLockChanged(kind, active) {
            if (islandWindow.expanded || islandWindow.suppressedForFullscreenOrGame || !Settings.osdEnabled || !Displays.shouldShowOsd(islandWindow.screen ? islandWindow.screen.name : "")) return;
            islandWindow.osdActive = false;
            osdTimer.stop();
            islandWindow.keyLockKind = kind;
            islandWindow.keyLockState = active;
            islandWindow.keyLockActive = true;
            keyLockTimer.restart();
        }
    }

    // Escuta eventos de Bateria/Carregador e Bluetooth
    Connections {
        target: System
        function onChargingToast(charging, percent) {
            islandWindow.showToast(
                charging ? "charging" : "unplugged",
                charging ? "Carregando" : "Na bateria",
                charging ? "Energia conectada" : "Carregador desconectado",
                percent
            );
        }
        function onLowBatteryToast(percent) {
            islandWindow.showToast("battery_low", "Bateria fraca", "Conecte o carregador", percent);
        }
        function onBluetoothDeviceToast(connected, deviceName, batteryPercent) {
            islandWindow.showToast(
                connected ? "bt_connected" : "bt_disconnected",
                deviceName,
                connected ? "Bluetooth conectado" : "Bluetooth desconectado",
                batteryPercent
            );
        }
        function onOcrToast(ok, preview) {
            islandWindow.showToast(
                "ocr_done",
                ok ? "Texto copiado (OCR)" : "OCR",
                preview || "",
                -1
            );
        }
    }

    Connections {
        target: KdeConnect
        function onActionToast(title, subtitle) {
            islandWindow.showToast("kdeconnect", title, subtitle, -1);
        }
    }

    Connections {
        target: Timers
        function onFinished(timerLabel) {
            islandWindow.showToast("timer_done", "Timer concluído", timerLabel, -1);
        }
    }

    Timer {
        id: osdTimer
        interval: Settings.osdDurationMs
        onTriggered: islandWindow.osdActive = false
    }

    Timer {
        id: keyLockTimer
        interval: 1400
        onTriggered: islandWindow.keyLockActive = false
    }

    Timer {
        id: toastTimer
        interval: 3000
        onTriggered: islandWindow.toastActive = false
    }

    // Scrim clicável para fechar a ilha ou o menu da tray ao clicar fora
    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: Colors.withAlpha(Colors.scrim, islandWindow.expanded ? 0.34 : 0.0)
        visible: islandWindow.expanded || islandWindow.trayMenuOpen || opacity > 0.01

        Behavior on color { ColorAnimation { duration: Tokens.animFast } }

        MouseArea {
            anchors.fill: parent
            enabled: islandWindow.expanded || islandWindow.trayMenuOpen
            onClicked: {
                if (islandWindow.trayMenuOpen) {
                    trayMenu.closeMenu();
                } else {
                    islandWindow.expanded = false;
                }
            }
        }
    }

    // Pílula / Container principal da Dynamic Island (estilo iOS + Spring Physics)
    Rectangle {
        id: pill
        anchors.top: parent.top
        anchors.topMargin: {
            if (islandWindow.isHidden) return -(pill.height + 16);
            if (!Settings.globalMenuEnabled) return Settings.islandTopMargin;
            if (islandWindow.mode === "idle" || islandWindow.mode === "live") return 3;
            return 6;
        }
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: islandWindow.isHidden ? 0.0 : 1.0

        Behavior on anchors.topMargin {
            SpringAnimation {
                spring: Settings.springStiffness
                damping: Settings.springDamping
                epsilon: 0.5
            }
        }
        Behavior on opacity { NumberAnimation { duration: Tokens.animFast } }

        width: {
            switch (islandWindow.mode) {
                case "expanded": return Settings.islandExpandedWidth;
                case "notif": return 424;
                case "toast": return Tokens.islandToastWidth;
                case "keylock": return Tokens.islandKeyLockWidth;
                case "osd": return Tokens.islandOsdWidth;
                case "hover_media": return Tokens.islandHoverMediaWidth;
                case "hover_recording":
                case "hover_download":
                case "hover_timer": return Tokens.islandHoverActivityWidth;
                case "hover_ws": return Math.max(Tokens.islandHoverWsWidth, Math.min(540, hoverView.wsBarImplicitWidth + 16));
                case "live": return Math.max(Tokens.islandLiveWidth, Math.min(340, compactView.contentImplicitWidth + 32));
                default: return Math.max(Tokens.islandIdleWidth, compactView.contentImplicitWidth + 28);
            }
        }

        height: {
            switch (islandWindow.mode) {
                case "expanded": return Tokens.islandExpandedHeight;
                case "notif": return Math.max(82, Math.min(220, notifBannerView.contentHeight));
                case "toast": return Tokens.islandToastHeight;
                case "keylock": return Tokens.islandKeyLockHeight;
                case "osd": return Tokens.islandOsdHeight;
                case "hover_media": return Tokens.islandHoverMediaHeight;
                case "hover_recording":
                case "hover_download":
                case "hover_timer": return Tokens.islandHoverActivityHeight;
                case "hover_ws": return Tokens.islandHoverWsHeight;
                case "live": return Tokens.islandLiveHeight;
                default: return Tokens.islandIdleHeight;
            }
        }

        radius: {
            switch (islandWindow.mode) {
                case "expanded": return Tokens.radiusXl;
                case "hover_media": return Tokens.radiusXl;
                case "hover_recording":
                case "hover_download":
                case "hover_timer": return Tokens.radiusLg;
                case "notif": return Tokens.radiusLg;
                case "toast": return Tokens.radiusLg;
                case "keylock":
                case "osd": return Tokens.radiusMd;
                case "hover_ws": return Tokens.radiusMd;
                case "live": return 12;
                default: return 12;
            }
        }

        color: Colors.withAlpha(Tokens.islandBg, Settings.surfaceOpacity)
        border.width: Settings.effectiveBorderOpacity > 0.005 ? 1 : 0
        border.color: (islandWindow.mode === "notif" && islandWindow.bannerNotif && islandWindow.bannerNotif.urgency === "critical")
            ? Colors.withAlpha(Colors.error, 0.60)
            : Qt.rgba(1, 1, 1, islandWindow.expanded ? Math.min(0.32, Settings.effectiveBorderOpacity + 0.03) : Settings.effectiveBorderOpacity)
        clip: true

        // Física Spring estilo iOS/macOS (configurável ao vivo)
        Behavior on width {
            SpringAnimation {
                spring: Settings.springStiffness
                damping: Settings.springDamping
                epsilon: 0.5
            }
        }
        Behavior on height {
            SpringAnimation {
                spring: Settings.springStiffness
                damping: Settings.springDamping
                epsilon: 0.5
            }
        }
        Behavior on radius {
            SpringAnimation {
                spring: Settings.springStiffness + 0.4
                damping: Settings.springDamping + 0.06
                epsilon: 0.5
            }
        }

        // HoverHandler não bloqueia cliques dos botões filhos!
        HoverHandler {
            id: pillHover
            enabled: !islandWindow.expanded && (Settings.islandHoverExpand || Settings.islandHideMode !== "always" || islandWindow.mode === "notif")
            onHoveredChanged: {
                if (hovered) {
                    hoverExitTimer.stop();
                    autoHideTimer.stop();
                    islandWindow.autoHideRevealed = true;
                    if (Settings.islandHoverExpand) islandWindow.hovered = true;
                } else {
                    hoverExitTimer.restart();
                    autoHideTimer.restart();
                }
            }
        }

        // Scroll na pílula ajusta o volume rapidamente e dispara o OSD
        WheelHandler {
            enabled: !islandWindow.expanded && Settings.islandScrollVolume
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                if (event.angleDelta.y === 0) return;
                const delta = Settings.audioScrollStep / 100.0;
                const step = event.angleDelta.y > 0 ? delta : -delta;
                Audio.setVolume(Audio.volume + step);
            }
        }

        // Clique no fundo da pílula abre Control Center (ou ativa/dispensa notificação no banner)
        MouseArea {
            id: bgClickArea
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: islandWindow.expanded ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: mouse => {
                if (islandWindow.expanded) return;
                if (islandWindow.mode === "notif" && islandWindow.bannerNotif) {
                    if (mouse.button === Qt.RightButton) {
                        Notifications.dismissPopup(islandWindow.bannerNotif.id);
                    } else {
                        const n = islandWindow.bannerNotif;
                        const hasTarget = !!(n.defaultAction || n.desktopEntry || (n.appName && n.appName !== "Sistema" && n.appName !== "Quickshell"));
                        if (hasTarget) {
                            Notifications.activate(n.id);
                        } else {
                            Notifications.dismissPopup(n.id);
                            islandWindow.activeTab = 2;
                            islandWindow.expanded = true;
                        }
                    }
                    return;
                }
                islandWindow.activeTab = 0;
                islandWindow.expanded = true;
            }
        }

        // 1. Estado Compacto (Idle ultra-minimalista / Live Activities)
        IslandCompactView {
            id: compactView
            anchors.fill: parent
            activePlayer: islandWindow.activePlayer
            isPlaying: islandWindow.isPlaying
            liveKind: islandWindow.liveKind
            clockText: islandWindow.currentTime

            opacity: (islandWindow.mode === "idle" || islandWindow.mode === "live") ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }
        }

        // 2. Estado Hover Contextual (Gravação / Download / Mini-Player MPRIS / Workspaces + Tray)
        IslandHoverView {
            id: hoverView
            anchors.fill: parent
            activePlayer: islandWindow.activePlayer
            parentWindow: islandWindow
            playerCount: islandWindow.players.length
            playerIndex: islandWindow.players.length > 0 ? (islandWindow.playerIndex % islandWindow.players.length) : 0
            hoverKind: islandWindow.hoverKind
            screenWorkspaces: islandWindow.screenWorkspaces
            clockText: islandWindow.currentTime
            dateText: islandWindow.currentDate
            onCyclePlayer: islandWindow.cyclePlayer()
            onRequestExpand: {
                islandWindow.activeTab = 0;
                islandWindow.expanded = true;
            }

            opacity: islandWindow.mode.startsWith("hover_") ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }
        }

        // 3. Estado OSD (Volume / Brilho / Mic)
        IslandOsd {
            anchors.fill: parent
            anchors.leftMargin: Tokens.spaceMd
            anchors.rightMargin: Tokens.spaceMd
            opacity: islandWindow.mode === "osd" ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }

            kind: islandWindow.osdKind
            value: islandWindow.osdValue
            muted: islandWindow.osdMuted
        }

        // 3b. Estado KeyLock OSD (CapsLock / NumLock)
        IslandKeyLockOsd {
            anchors.fill: parent
            anchors.leftMargin: Tokens.spaceMd
            anchors.rightMargin: Tokens.spaceMd
            opacity: islandWindow.mode === "keylock" ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }

            kind: islandWindow.keyLockKind
            active: islandWindow.keyLockState
        }

        // 4. Estado Toast (Carregador / Bateria Baixa / Bluetooth)
        IslandToastView {
            anchors.fill: parent
            anchors.leftMargin: Tokens.spaceMd
            anchors.rightMargin: Tokens.spaceMd
            opacity: islandWindow.mode === "toast" ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }

            kind: islandWindow.toastKind
            title: islandWindow.toastTitle
            subtitle: islandWindow.toastSubtitle
            percent: islandWindow.toastPercent
        }

        // 5. Estado Banner de Notificação integrado na Dynamic Island
        IslandNotifBanner {
            id: notifBannerView
            anchors.fill: parent
            cornerRadius: pill.radius
            notification: islandWindow.bannerNotif
            queueExtraCount: Math.max(0, Notifications.popups.length - 1)
            hovered: pillHover.hovered
            active: islandWindow.mode === "notif"
            onDismissRequested: id => Notifications.dismissPopup(id)
            onActivateRequested: id => Notifications.activate(id)
            onOpenCenterRequested: {
                islandWindow.activeTab = 2;
                islandWindow.expanded = true;
            }

            opacity: islandWindow.mode === "notif" ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }
        }

        // 6. Estado Expandido (Control Center + Notificações)
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Tokens.spaceLg
            spacing: Tokens.spaceMd

            opacity: islandWindow.mode === "expanded" ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }

            // Cabeçalho com título + Segmented Control + Fechar
            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceSm

                Text {
                    text: Niri.focusedWindow ? (Niri.focusedWindow.title || "Desktop") : "Niri"
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeTitleSmall
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Rectangle {
                    implicitWidth: segRow.implicitWidth + 6
                    implicitHeight: 34
                    radius: Tokens.radiusFull
                    color: Tokens.islandCardBg
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.06)

                    RowLayout {
                        id: segRow
                        anchors.centerIn: parent
                        spacing: 2

                        Rectangle {
                            implicitWidth: tabCtrlRow.implicitWidth + 16
                            implicitHeight: 28
                            radius: Tokens.radiusFull
                            color: islandWindow.activeTab === 0 ? Colors.primaryContainer : "transparent"

                            Behavior on color { ColorAnimation { duration: Tokens.animFast } }

                            M3StateLayer {
                                hovered: tabCtrlMouse.containsMouse
                                pressed: tabCtrlMouse.pressed
                                stateColor: islandWindow.activeTab === 0 ? Colors.onPrimaryContainerColor : Tokens.islandText
                            }

                            RowLayout {
                                id: tabCtrlRow
                                anchors.centerIn: parent
                                spacing: 5
                                M3Icon {
                                    name: "sliders"
                                    size: 13
                                    color: islandWindow.activeTab === 0 ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                                }
                                Text {
                                    text: "Controle"
                                    color: islandWindow.activeTab === 0 ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                                    font.family: Tokens.fontFamily
                                    font.pixelSize: Tokens.typeLabelSmall
                                    font.weight: Font.Medium
                                }
                            }

                            MouseArea {
                                id: tabCtrlMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: islandWindow.activeTab = 0
                            }
                        }

                        Rectangle {
                            implicitWidth: tabSysRow.implicitWidth + 16
                            implicitHeight: 28
                            radius: Tokens.radiusFull
                            color: islandWindow.activeTab === 1 ? Colors.primaryContainer : "transparent"

                            Behavior on color { ColorAnimation { duration: Tokens.animFast } }

                            M3StateLayer {
                                hovered: tabSysMouse.containsMouse
                                pressed: tabSysMouse.pressed
                                stateColor: islandWindow.activeTab === 1 ? Colors.onPrimaryContainerColor : Tokens.islandText
                            }

                            RowLayout {
                                id: tabSysRow
                                anchors.centerIn: parent
                                spacing: 5
                                M3Icon {
                                    name: "calendar"
                                    size: 13
                                    color: islandWindow.activeTab === 1 ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                                }
                                Text {
                                    text: "Sistema"
                                    color: islandWindow.activeTab === 1 ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                                    font.family: Tokens.fontFamily
                                    font.pixelSize: Tokens.typeLabelSmall
                                    font.weight: Font.Medium
                                }
                            }

                            MouseArea {
                                id: tabSysMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: islandWindow.activeTab = 1
                            }
                        }

                        Rectangle {
                            implicitWidth: tabNotifRow.implicitWidth + 16
                            implicitHeight: 28
                            radius: Tokens.radiusFull
                            color: islandWindow.activeTab === 2 ? Colors.primaryContainer : "transparent"

                            Behavior on color { ColorAnimation { duration: Tokens.animFast } }

                            M3StateLayer {
                                hovered: tabNotifMouse.containsMouse
                                pressed: tabNotifMouse.pressed
                                stateColor: islandWindow.activeTab === 2 ? Colors.onPrimaryContainerColor : Tokens.islandText
                            }

                            RowLayout {
                                id: tabNotifRow
                                anchors.centerIn: parent
                                spacing: 5
                                M3Icon {
                                    name: "bell"
                                    size: 13
                                    color: islandWindow.activeTab === 2 ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                                }
                                Text {
                                    text: Notifications.count > 0 ? String(Notifications.count) : "Notif"
                                    color: islandWindow.activeTab === 2 ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                                    font.family: Tokens.fontFamily
                                    font.pixelSize: Tokens.typeLabelSmall
                                    font.weight: Font.Medium
                                }
                            }

                            MouseArea {
                                id: tabNotifMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: islandWindow.activeTab = 2
                            }
                        }
                    }
                }

                // Botão Configurações (abre tela estilo Noctalia)
                Rectangle {
                    implicitWidth: 30
                    implicitHeight: 30
                    radius: Tokens.radiusFull
                    color: Tokens.islandCardBg
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.07)
                    scale: settingsBtnMouse.pressed ? 0.92 : 1.0
                    Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                    M3StateLayer {
                        hovered: settingsBtnMouse.containsMouse
                        pressed: settingsBtnMouse.pressed
                        stateColor: Tokens.islandText
                    }

                    M3Icon {
                        anchors.centerIn: parent
                        name: "settings"
                        size: 14
                        color: Tokens.islandText
                    }

                    MouseArea {
                        id: settingsBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            islandWindow.expanded = false;
                            islandWindow.openSettings();
                        }
                    }
                }

                // Botão direto para Tela de Logout / Sessão
                Rectangle {
                    implicitWidth: 30
                    implicitHeight: 30
                    radius: Tokens.radiusFull
                    color: Tokens.islandCardBg
                    border.width: 1
                    border.color: sessionBtnMouse.containsMouse
                        ? Colors.withAlpha(Colors.error, 0.45)
                        : Qt.rgba(1, 1, 1, 0.07)
                    scale: sessionBtnMouse.pressed ? 0.92 : 1.0
                    Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                    M3StateLayer {
                        hovered: sessionBtnMouse.containsMouse
                        pressed: sessionBtnMouse.pressed
                        stateColor: Colors.error
                    }

                    M3Icon {
                        anchors.centerIn: parent
                        name: "power"
                        size: 14
                        color: sessionBtnMouse.containsMouse ? Colors.error : Tokens.islandText
                    }

                    MouseArea {
                        id: sessionBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            islandWindow.expanded = false;
                            islandWindow.openSession();
                        }
                    }
                }

                Rectangle {
                    implicitWidth: 30
                    implicitHeight: 30
                    radius: Tokens.radiusFull
                    color: Tokens.islandCardAltBg

                    M3StateLayer {
                        hovered: closeMouse.containsMouse
                        pressed: closeMouse.pressed
                    }

                    M3Icon {
                        anchors.centerIn: parent
                        name: "close"
                        size: 14
                        color: Tokens.islandText
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: islandWindow.expanded = false
                    }
                }
            }

            IslandControlCenter {
                id: controlCenterView
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: islandWindow.activeTab === 0
                activePlayer: islandWindow.activePlayer
                parentWindow: islandWindow
                onRequestClose: islandWindow.expanded = false
            }

            IslandSystemTab {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: islandWindow.activeTab === 1
                onRequestClose: islandWindow.expanded = false
            }

            IslandNotifications {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: islandWindow.activeTab === 2
            }
        }
    }

    // Menu de contexto estilizado Dark Island para aplicativos da System Tray
    IslandTrayMenu {
        id: trayMenu
        z: 99
        onRequestClose: {
            hoverExitTimer.restart();
            autoHideTimer.restart();
        }
    }
}
