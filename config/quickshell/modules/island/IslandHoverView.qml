import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"
import "../../components"

Item {
    id: root

    property var activePlayer: null
    property var parentWindow: null
    property int playerCount: 0
    property int playerIndex: 0
    property string hoverKind: "ws" // "recording" | "download" | "media" | "ws"
    property var screenWorkspaces: []
    property string clockText: ""
    property string dateText: ""

    readonly property int wsBarImplicitWidth: wsBarRow.implicitWidth + Tokens.spaceMd * 2

    signal requestExpand()
    signal cyclePlayer()

    property real trackPos: 0
    readonly property real trackLen: (activePlayer && activePlayer.length > 0) ? activePlayer.length : 0

    function formatTime(seconds) {
        if (!seconds || seconds < 0 || !isFinite(seconds)) return "0:00";
        const total = Math.floor(seconds);
        const m = Math.floor(total / 60);
        const s = total % 60;
        return m + ":" + String(s).padStart(2, "0");
    }

    function focusActivePlayer() {
        if (!activePlayer) {
            requestExpand();
            return;
        }
        const hint = activePlayer.desktopEntry || activePlayer.identity || "";
        const focused = Niri.focusApp(hint);
        if (!focused && activePlayer.canRaise) {
            activePlayer.raise();
        }
    }

    Timer {
        interval: 1000
        running: root.visible && root.hoverKind === "media" && root.activePlayer !== null
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (root.activePlayer) {
                root.trackPos = root.activePlayer.position || 0;
            }
        }
    }

    onActivePlayerChanged: {
        trackPos = activePlayer ? (activePlayer.position || 0) : 0;
    }

    // A) Hover Card: Gravação de Tela (com botão Parar seguro via SIGINT)
    RowLayout {
        anchors.fill: parent
        anchors.margins: Tokens.spaceMd
        spacing: Tokens.spaceMd
        visible: root.hoverKind === "recording"

        Rectangle {
            implicitWidth: 44
            implicitHeight: 44
            radius: Tokens.radiusFull
            color: Qt.rgba(1, 0.27, 0.23, 0.2)

            Rectangle {
                anchors.centerIn: parent
                width: 16
                height: 16
                radius: Tokens.radiusFull
                color: "#ff453a"

                SequentialAnimation on opacity {
                    running: root.visible && root.hoverKind === "recording"
                    loops: Animation.Infinite
                    NumberAnimation { from: 1.0; to: 0.3; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.3; to: 1.0; duration: 700; easing.type: Easing.InOutSine }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            RowLayout {
                spacing: 6
                Text {
                    text: "Gravando tela"
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeTitleSmall
                    font.weight: Font.DemiBold
                }
                Text {
                    text: Activities.recordingDurationText
                    color: "#ff453a"
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.typeLabelMedium
                    font.weight: Font.Bold
                }
            }

            Text {
                text: Activities.recorderName || "Gravador ativo"
                color: Tokens.islandSubtext
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.typeLabelSmall
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        Rectangle {
            implicitWidth: stopRecRow.implicitWidth + 20
            implicitHeight: 34
            radius: Tokens.radiusFull
            color: stopRecMouse.pressed ? "#d9382e" : "#ff453a"
            scale: stopRecMouse.pressed ? 0.94 : 1.0
            Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

            RowLayout {
                id: stopRecRow
                anchors.centerIn: parent
                spacing: 5
                M3Icon {
                    name: "stop"
                    size: 14
                    color: "#ffffff"
                }
                Text {
                    text: "Parar"
                    color: "#ffffff"
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeLabelSmall
                    font.weight: Font.Bold
                }
            }

            MouseArea {
                id: stopRecMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Activities.stopRecording()
            }
        }
    }

    // B) Hover Card: Download Ativo (nome, tamanho/velocidade, barra animada e abrir pasta)
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Tokens.spaceMd
        spacing: 8
        visible: root.hoverKind === "download"

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            Rectangle {
                implicitWidth: 38
                implicitHeight: 38
                radius: Tokens.radiusFull
                color: Colors.withAlpha(Colors.primary, 0.2)

                M3Icon {
                    anchors.centerIn: parent
                    name: "download"
                    size: 18
                    color: Colors.primary
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: Activities.downloadName || "Download em andamento"
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeBodyMedium
                    font.weight: Font.DemiBold
                    elide: Text.ElideMiddle
                    Layout.fillWidth: true
                }

                Text {
                    text: Activities.downloadSizeText + " · " + Activities.downloadSpeedText
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.typeLabelSmall
                }
            }

            Rectangle {
                implicitWidth: openDlRow.implicitWidth + 16
                implicitHeight: 30
                radius: Tokens.radiusFull
                color: openDlMouse.containsMouse ? Colors.withAlpha(Colors.primary, 0.28) : Tokens.islandCardAltBg

                RowLayout {
                    id: openDlRow
                    anchors.centerIn: parent
                    spacing: 5
                    M3Icon {
                        name: "folder"
                        size: 13
                        color: Tokens.islandText
                    }
                    Text {
                        text: "Abrir"
                        color: Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.typeLabelSmall
                        font.weight: Font.Medium
                    }
                }

                MouseArea {
                    id: openDlMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Activities.openDownloads()
                }
            }
        }

        // Barra animada de atividade de download
        Rectangle {
            id: dlTrack
            Layout.fillWidth: true
            implicitHeight: 5
            radius: Tokens.radiusFull
            color: Qt.rgba(1, 1, 1, 0.14)
            clip: true

            Rectangle {
                id: dlPulse
                width: parent.width * 0.36
                height: parent.height
                radius: Tokens.radiusFull
                color: Colors.primary

                SequentialAnimation on x {
                    running: root.visible && root.hoverKind === "download"
                    loops: Animation.Infinite
                    NumberAnimation {
                        from: -dlPulse.width
                        to: dlTrack.width
                        duration: 1250
                        easing.type: Easing.InOutCubic
                    }
                }
            }
        }
    }

    // B2) Hover Card: Timer / Pomodoro ativo
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Tokens.spaceMd
        spacing: 8
        visible: root.hoverKind === "timer"

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            Rectangle {
                implicitWidth: 38
                implicitHeight: 38
                radius: Tokens.radiusFull
                color: Colors.withAlpha("#f59e0b", 0.18)

                M3Icon {
                    anchors.centerIn: parent
                    name: "bolt"
                    size: 18
                    color: "#f59e0b"
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    text: Timers.label
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeLabelSmall
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    text: Timers.remainingText
                    color: Tokens.islandText
                    font.family: Tokens.fontMono
                    font.pixelSize: 16
                    font.weight: Font.Bold
                }
            }

            Rectangle {
                implicitWidth: 34
                implicitHeight: 28
                radius: Tokens.radiusFull
                color: plusMinMouse.containsMouse ? Tokens.islandCardAltBg : Tokens.islandCardBg
                Text {
                    anchors.centerIn: parent
                    text: "+1m"
                    color: Tokens.islandText
                    font.family: Tokens.fontMono
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    id: plusMinMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Timers.addMinute()
                }
            }

            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: Tokens.radiusFull
                color: Colors.withAlpha("#f59e0b", 0.22)
                M3Icon {
                    anchors.centerIn: parent
                    name: Timers.running ? "pause" : "play"
                    size: 14
                    color: "#f59e0b"
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Timers.togglePause()
                }
            }

            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: Tokens.radiusFull
                color: Colors.withAlpha("#ff453a", 0.22)
                M3Icon {
                    anchors.centerIn: parent
                    name: "stop"
                    size: 13
                    color: "#ff453a"
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Timers.stop()
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 5
            radius: Tokens.radiusFull
            color: Qt.rgba(1, 1, 1, 0.12)
            Rectangle {
                width: parent.width * Timers.progress
                height: parent.height
                radius: Tokens.radiusFull
                color: "#f59e0b"
                Behavior on width { NumberAnimation { duration: 250 } }
            }
        }
    }

    // C) Hover Card: Mini-Player Interativo (foco no player + multi-player + seek)
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Tokens.spaceMd
        spacing: 8
        visible: root.hoverKind === "media" && root.activePlayer !== null

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceMd

            // Apenas a capa é clicável para focar o player no Niri
            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceMd

                Rectangle {
                    implicitWidth: 46
                    implicitHeight: 46
                    radius: Tokens.radiusSm
                    color: Tokens.islandCardAltBg
                    clip: true

                    M3Icon {
                        anchors.centerIn: parent
                        visible: hoverArt.status !== Image.Ready
                        name: "music"
                        size: 20
                        color: Colors.primary
                    }

                    Image {
                        id: hoverArt
                        anchors.fill: parent
                        source: root.activePlayer && root.activePlayer.trackArtUrl ? root.activePlayer.trackArtUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                    }

                    // Overlay sutil ao passar o mouse indicando foco no app
                    Rectangle {
                        anchors.fill: parent
                        color: Qt.rgba(0, 0, 0, playerFocusMouse.containsMouse ? 0.45 : 0.0)
                        Behavior on color { ColorAnimation { duration: Tokens.animInstant } }

                        M3Icon {
                            anchors.centerIn: parent
                            name: "open_external"
                            size: 16
                            color: "#ffffff"
                            opacity: playerFocusMouse.containsMouse ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: Tokens.animInstant } }
                        }
                    }

                    MouseArea {
                        id: playerFocusMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.focusActivePlayer()
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: root.activePlayer ? (root.activePlayer.trackTitle || "Sem título") : ""
                        color: Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.typeTitleSmall
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: root.activePlayer ? (root.activePlayer.trackArtist || root.activePlayer.identity || "Player MPRIS") : ""
                        color: Tokens.islandSubtext
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.typeBodySmall
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }

            // Controles compactos à direita
            Row {
                spacing: 4
                Layout.alignment: Qt.AlignVCenter

                Rectangle {
                    width: 28
                    height: 28
                    radius: Tokens.radiusFull
                    color: prevHoverMouse.containsMouse ? Tokens.islandCardAltBg : "transparent"

                    M3Icon {
                        anchors.centerIn: parent
                        name: "prev"
                        size: 15
                        color: Tokens.islandText
                    }

                    MouseArea {
                        id: prevHoverMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.activePlayer && root.activePlayer.canGoPrevious) root.activePlayer.previous()
                    }
                }

                Rectangle {
                    width: 34
                    height: 34
                    radius: (root.activePlayer && root.activePlayer.isPlaying) ? Tokens.radiusSm : Tokens.radiusFull
                    color: Colors.primary
                    scale: playHoverMouse.pressed ? 0.92 : 1.0

                    Behavior on radius { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                    M3Icon {
                        anchors.centerIn: parent
                        name: root.activePlayer && root.activePlayer.isPlaying ? "pause" : "play"
                        size: 16
                        color: Colors.onPrimaryColor
                    }

                    MouseArea {
                        id: playHoverMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.activePlayer) root.activePlayer.togglePlaying()
                    }
                }

                Rectangle {
                    width: 28
                    height: 28
                    radius: Tokens.radiusFull
                    color: nextHoverMouse.containsMouse ? Tokens.islandCardAltBg : "transparent"

                    M3Icon {
                        anchors.centerIn: parent
                        name: "next"
                        size: 15
                        color: Tokens.islandText
                    }

                    MouseArea {
                        id: nextHoverMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.activePlayer && root.activePlayer.canGoNext) root.activePlayer.next()
                    }
                }
            }
        }

        // Barra de progresso / seek MPRIS + tempos
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: root.formatTime(root.trackPos)
                color: Tokens.islandSubtext
                font.family: Tokens.fontMono
                font.pixelSize: 10
            }

            Item {
                id: seekTrack
                Layout.fillWidth: true
                implicitHeight: 14

                readonly property real progress: root.trackLen > 0
                    ? Math.max(0, Math.min(1, root.trackPos / root.trackLen))
                    : 0

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: seekMouse.containsMouse ? 6 : 4
                    radius: Tokens.radiusFull
                    color: Qt.rgba(1, 1, 1, 0.16)
                    Behavior on height { NumberAnimation { duration: Tokens.animInstant } }

                    Rectangle {
                        width: parent.width * seekTrack.progress
                        height: parent.height
                        radius: Tokens.radiusFull
                        color: Colors.primary
                        Behavior on width { NumberAnimation { duration: 150 } }
                    }
                }

                MouseArea {
                    id: seekMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: (root.activePlayer && root.activePlayer.canSeek && root.trackLen > 0)
                        ? Qt.PointingHandCursor
                        : Qt.ArrowCursor
                    onClicked: mouse => {
                        if (root.activePlayer && root.activePlayer.canSeek && root.trackLen > 0) {
                            const ratio = Math.max(0, Math.min(1, mouse.x / width));
                            const target = ratio * root.trackLen;
                            root.activePlayer.position = target;
                            root.trackPos = target;
                        }
                    }
                }
            }

            Text {
                text: root.formatTime(root.trackLen)
                color: Tokens.islandSubtext
                font.family: Tokens.fontMono
                font.pixelSize: 10
            }
        }

        // Rodapé: Workspaces + Seletor multi-player + Abrir controles
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Row {
                spacing: 4
                Repeater {
                    model: root.screenWorkspaces
                    delegate: Rectangle {
                        id: miniWs
                        required property var modelData
                        readonly property bool isActive: !!(modelData.is_focused || modelData.is_active)
                        width: isActive ? 16 : 6
                        height: 6
                        radius: Tokens.radiusFull
                        color: isActive ? Colors.primary : Qt.rgba(1, 1, 1, 0.25)
                        Behavior on width { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -3
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Niri.focusWorkspace(miniWs.modelData.idx ?? 1)
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Botão para alternar entre players MPRIS quando há mais de 1
            Rectangle {
                visible: root.playerCount > 1
                implicitWidth: swapRow.implicitWidth + 12
                implicitHeight: 20
                radius: Tokens.radiusFull
                color: swapMouse.containsMouse ? Tokens.islandCardAltBg : Qt.rgba(1, 1, 1, 0.08)

                RowLayout {
                    id: swapRow
                    anchors.centerIn: parent
                    spacing: 4
                    M3Icon {
                        name: "swap"
                        size: 11
                        color: Colors.primary
                    }
                    Text {
                        text: (root.playerIndex + 1) + "/" + root.playerCount
                        color: Tokens.islandText
                        font.family: Tokens.fontMono
                        font.pixelSize: 10
                    }
                }

                MouseArea {
                    id: swapMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cyclePlayer()
                }
            }

            Text {
                text: "Controles"
                color: ctrlLinkMouse.containsMouse ? Tokens.islandText : Tokens.islandSubtext
                font.family: Tokens.fontFamily
                font.pixelSize: 10
                font.weight: Font.Medium

                MouseArea {
                    id: ctrlLinkMouse
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.requestExpand()
                }
            }
        }
    }

    // D) Barra de Workspaces Niri + System Tray + Bluetooth + Data/Hora
    RowLayout {
        id: wsBarRow
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Tokens.spaceMd
        anchors.rightMargin: Tokens.spaceMd
        spacing: Tokens.spaceSm
        visible: root.hoverKind === "ws"

        Row {
            spacing: 5
            Layout.alignment: Qt.AlignVCenter

            Repeater {
                model: root.screenWorkspaces.length > 0
                    ? root.screenWorkspaces
                    : [{ idx: Niri.activeWorkspaceIndex, is_active: true, is_focused: true }]

                delegate: Rectangle {
                    id: wsPill
                    required property var modelData
                    readonly property bool isActive: !!(modelData.is_focused || modelData.is_active)

                    width: isActive ? 22 : 8
                    height: 8
                    radius: Tokens.radiusFull
                    anchors.verticalCenter: parent.verticalCenter
                    color: isActive ? Colors.primary : Qt.rgba(1, 1, 1, 0.28)

                    Behavior on width { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: Tokens.animFast } }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Niri.focusWorkspace(wsPill.modelData.idx ?? 1)
                    }
                }
            }
        }

        Rectangle {
            implicitWidth: 1
            implicitHeight: 12
            color: Qt.rgba(1, 1, 1, 0.16)
        }

        // Badge de dispositivo Bluetooth conectado (clique rápido desconecta)
        Rectangle {
            visible: System.primaryBluetoothDevice !== null
            implicitWidth: Math.min(115, btChipRow.implicitWidth + 12)
            implicitHeight: 22
            radius: Tokens.radiusFull
            color: btChipMouse.containsMouse ? Colors.withAlpha(Colors.error, 0.22) : Colors.withAlpha(Colors.primary, 0.16)

            RowLayout {
                id: btChipRow
                anchors.centerIn: parent
                spacing: 4

                M3Icon {
                    name: btChipMouse.containsMouse ? "bluetooth_off" : "headphones"
                    size: 11
                    color: btChipMouse.containsMouse ? Colors.error : Colors.primary
                }

                Text {
                    text: System.primaryBluetoothDevice
                        ? (System.primaryBluetoothDevice.battery >= 0
                            ? System.primaryBluetoothDevice.battery + "%"
                            : System.primaryBluetoothDevice.name)
                        : ""
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    Layout.maximumWidth: 74
                }
            }

            MouseArea {
                id: btChipMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (System.primaryBluetoothDevice) {
                        System.disconnectBluetooth(System.primaryBluetoothDevice.mac);
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        // System Tray compacto (apps rodando em segundo plano)
        IslandTrayBar {
            visible: Settings.showTrayInHover
            parentWindow: root.parentWindow
            iconSize: 15
            itemSize: 22
            maxVisible: 5
            Layout.alignment: Qt.AlignVCenter
        }

        M3Icon {
            visible: System.caffeineEnabled
            name: "coffee"
            size: 13
            color: "#f59e0b"
        }

        M3Icon {
            visible: Audio.muted
            name: "volume_mute"
            size: 13
            color: Colors.error
        }

        M3Icon {
            visible: Notifications.dnd
            name: "bell_off"
            size: 13
            color: Tokens.islandSubtext
        }

        Row {
            visible: System.hasBattery
            spacing: 3
            Layout.alignment: Qt.AlignVCenter

            M3Icon {
                name: System.batteryCharging ? "battery_charging" : "battery"
                size: 13
                color: System.batteryCharging ? "#34d399" : (System.batteryPercent <= 20 ? Colors.error : Tokens.islandSubtext)
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: System.batteryPercent + "%"
                color: Tokens.islandSubtext
                font.family: Tokens.fontMono
                font.pixelSize: 10
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        Text {
            visible: root.dateText !== ""
            text: root.dateText
            color: Tokens.islandSubtext
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.typeLabelSmall
            font.weight: Font.Medium
        }

        Text {
            text: root.clockText
            color: Tokens.islandText
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.typeLabelLarge
            font.weight: Font.DemiBold
        }

        Rectangle {
            implicitWidth: 24
            implicitHeight: 24
            radius: Tokens.radiusFull
            color: openCtrlMouse.containsMouse ? Tokens.islandCardAltBg : Qt.rgba(1, 1, 1, 0.08)

            M3Icon {
                anchors.centerIn: parent
                name: "sliders"
                size: 12
                color: Tokens.islandText
            }

            MouseArea {
                id: openCtrlMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.requestExpand()
            }
        }
    }
}
