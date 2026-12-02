import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"
import "../../components"

ColumnLayout {
    id: root

    required property var activePlayer
    property var parentWindow: null
    signal requestClose()

    // Confirmação inline de 2 passos para ações destrutivas de sessão (Reiniciar / Desligar)
    property string pendingSessionAction: ""

    // Sub-view inline ("": principal | "audio": saída de áudio | "wifi": redes Wi-Fi)
    property string subView: ""
    property string passwordTargetSsid: ""

    onVisibleChanged: {
        if (!visible) {
            subView = "";
            passwordTargetSsid = "";
            pendingSessionAction = "";
        }
    }

    // Escape navega de volta progressivamente (senha -> sub-tela -> fecha ilha)
    function handleEscape() {
        if (passwordTargetSsid !== "") {
            passwordTargetSsid = "";
            wifiPwdInput.text = "";
            return true;
        }
        if (subView !== "") {
            subView = "";
            return true;
        }
        return false;
    }

    Connections {
        target: System
        function onWifiConnectResult(ok, ssid, message) {
            if (ok) {
                root.passwordTargetSsid = "";
                wifiPwdInput.text = "";
            } else if (root.subView === "wifi" && ssid) {
                // Rede protegida sem perfil salvo -> abre campo de senha inline
                root.passwordTargetSsid = ssid;
                wifiPwdInput.forceActiveFocus();
            }
        }
    }

    Timer {
        id: sessionConfirmTimer
        interval: 3500
        repeat: false
        onTriggered: root.pendingSessionAction = ""
    }

    function requestSessionAction(action) {
        if (action === "lock") {
            root.requestClose();
            System.lockSession();
            return;
        }
        if (action === "suspend") {
            root.requestClose();
            System.suspendSession();
            return;
        }
        if (pendingSessionAction === action) {
            pendingSessionAction = "";
            sessionConfirmTimer.stop();
            root.requestClose();
            if (action === "reboot") System.rebootSession();
            else if (action === "poweroff") System.poweroffSession();
        } else {
            pendingSessionAction = action;
            sessionConfirmTimer.restart();
        }
    }

    spacing: 10

    // =========================================================================
    // SUB-VIEW A: Seletor inline de Saída de Áudio
    // =========================================================================
    ColumnLayout {
        visible: root.subView === "audio"
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: Tokens.radiusFull
                color: Tokens.islandCardBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.07)
                scale: backAudioMouse.pressed ? 0.92 : 1.0
                Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                M3StateLayer {
                    hovered: backAudioMouse.containsMouse
                    pressed: backAudioMouse.pressed
                    stateColor: Tokens.islandText
                }

                M3Icon {
                    anchors.centerIn: parent
                    name: "chevron_left"
                    size: 16
                    color: Tokens.islandText
                }

                MouseArea {
                    id: backAudioMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.subView = ""
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    text: "Saída de Áudio"
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeTitleSmall
                    font.weight: Font.DemiBold
                }

                Text {
                    text: Audio.defaultSinkLabel
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            Rectangle {
                implicitWidth: refAudioTxt.implicitWidth + 18
                implicitHeight: 30
                radius: Tokens.radiusFull
                color: Tokens.islandCardBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.07)
                scale: refAudioMouse.pressed ? 0.94 : 1.0
                Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                M3StateLayer {
                    hovered: refAudioMouse.containsMouse
                    pressed: refAudioMouse.pressed
                    stateColor: Tokens.islandText
                }

                Text {
                    id: refAudioTxt
                    anchors.centerIn: parent
                    text: "Atualizar"
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: refAudioMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Audio.refreshSinks();
                        Audio.refreshSinkInputs();
                    }
                }
            }
        }

        // Empty state de saída de áudio
        Item {
            visible: Audio.sinks.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 8

                M3Icon {
                    Layout.alignment: Qt.AlignHCenter
                    name: "volume_mute"
                    size: 24
                    color: Tokens.islandSubtext
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Nenhuma saída de áudio encontrada"
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeBodySmall
                }
            }
        }

        ListView {
            visible: Audio.sinks.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(180, Audio.sinks.length * 56)
            clip: true
            spacing: 6
            model: Audio.sinks

            delegate: Rectangle {
                id: sinkRow
                required property var modelData
                readonly property bool active: modelData.isDefault || modelData.name === Audio.defaultSinkName

                width: ListView.view.width
                height: 50
                radius: Tokens.radiusMd
                color: active ? Colors.primaryContainer : Tokens.islandCardBg
                border.width: active ? 0 : 1
                border.color: Qt.rgba(1, 1, 1, 0.06)
                scale: sinkMouse.pressed ? 0.98 : 1.0

                Behavior on color { ColorAnimation { duration: Tokens.animFast } }
                Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                M3StateLayer {
                    hovered: sinkMouse.containsMouse
                    pressed: sinkMouse.pressed
                    stateColor: sinkRow.active ? Colors.onPrimaryContainerColor : Tokens.islandText
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    M3Icon {
                        name: sinkRow.modelData.icon || "volume_high"
                        size: 17
                        color: sinkRow.active ? Colors.onPrimaryContainerColor : Tokens.islandText
                    }

                    Text {
                        text: sinkRow.modelData.label
                        color: sinkRow.active ? Colors.onPrimaryContainerColor : Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.typeBodyMedium
                        font.weight: sinkRow.active ? Font.DemiBold : Font.Medium
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    M3Icon {
                        visible: sinkRow.active
                        name: "check"
                        size: 16
                        color: Colors.onPrimaryContainerColor
                    }
                }

                MouseArea {
                    id: sinkMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Audio.setDefaultSink(sinkRow.modelData.name)
                }
            }
        }

        // Separador + Mixer por App
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "Volume por app"
                color: Tokens.islandSubtext
                font.family: Tokens.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
            }

            Item { Layout.fillWidth: true }

            Text {
                text: Audio.sinkInputs.length === 0 ? "Nenhum app tocando" : (Audio.sinkInputs.length + " ativo(s)")
                color: Tokens.islandSubtext
                font.family: Tokens.fontMono
                font.pixelSize: 10
            }
        }

        ListView {
            visible: Audio.sinkInputs.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: Audio.sinkInputs

            delegate: Rectangle {
                id: appAudioRow
                required property var modelData
                width: ListView.view.width
                height: 62
                radius: Tokens.radiusMd
                color: Tokens.islandCardBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.06)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    anchors.topMargin: 8
                    anchors.bottomMargin: 8
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: appAudioRow.modelData.appName
                            color: Tokens.islandText
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.typeBodySmall
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: appAudioRow.modelData.mediaName !== ""
                            text: "· " + appAudioRow.modelData.mediaName
                            color: Tokens.islandSubtext
                            font.family: Tokens.fontFamily
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Item {
                            visible: appAudioRow.modelData.mediaName === ""
                            Layout.fillWidth: true
                        }

                        Text {
                            text: appAudioRow.modelData.muted ? "Mudo" : Math.round(appAudioRow.modelData.volume * 100) + "%"
                            color: appAudioRow.modelData.muted ? Colors.error : Tokens.islandSubtext
                            font.family: Tokens.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        Rectangle {
                            implicitWidth: 22
                            implicitHeight: 22
                            radius: Tokens.radiusFull
                            color: appMuteMouse.containsMouse ? Tokens.islandCardAltBg : "transparent"

                            M3Icon {
                                anchors.centerIn: parent
                                name: appAudioRow.modelData.muted ? "volume_mute" : "volume_high"
                                size: 13
                                color: appAudioRow.modelData.muted ? Colors.error : Tokens.islandText
                            }

                            MouseArea {
                                id: appMuteMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Audio.toggleSinkInputMute(appAudioRow.modelData.index)
                            }
                        }
                    }

                    M3Slider {
                        Layout.fillWidth: true
                        value: appAudioRow.modelData.muted ? 0 : Math.min(1.0, appAudioRow.modelData.volume)
                        onMoved: v => Audio.setSinkInputVolume(appAudioRow.modelData.index, v)
                    }
                }
            }
        }
    }

    // =========================================================================
    // SUB-VIEW B: Seletor inline de Redes Wi-Fi (com senha inline)
    // =========================================================================
    ColumnLayout {
        visible: root.subView === "wifi"
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: Tokens.radiusFull
                color: Tokens.islandCardBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.07)
                scale: backWifiMouse.pressed ? 0.92 : 1.0
                Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                M3StateLayer {
                    hovered: backWifiMouse.containsMouse
                    pressed: backWifiMouse.pressed
                    stateColor: Tokens.islandText
                }

                M3Icon {
                    anchors.centerIn: parent
                    name: "chevron_left"
                    size: 16
                    color: Tokens.islandText
                }

                MouseArea {
                    id: backWifiMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.passwordTargetSsid = "";
                        root.subView = "";
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    text: "Redes Wi-Fi"
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeTitleSmall
                    font.weight: Font.DemiBold
                }

                Text {
                    text: System.wifiConnected ? ("Conectado a " + System.wifiSsid) : (System.wifiEnabled ? "Selecione uma rede" : "Wi-Fi desligado")
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            Rectangle {
                visible: System.wifiEnabled
                implicitWidth: scanWifiTxt.implicitWidth + 18
                implicitHeight: 30
                radius: Tokens.radiusFull
                color: Tokens.islandCardBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.07)
                opacity: System.wifiScanning ? 0.55 : 1.0
                scale: scanWifiMouse.pressed ? 0.94 : 1.0
                Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                M3StateLayer {
                    hovered: scanWifiMouse.containsMouse && !System.wifiScanning
                    pressed: scanWifiMouse.pressed
                    stateColor: Tokens.islandText
                }

                Text {
                    id: scanWifiTxt
                    anchors.centerIn: parent
                    text: System.wifiScanning ? "Buscando..." : "Escanear"
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: scanWifiMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !System.wifiScanning
                    cursorShape: Qt.PointingHandCursor
                    onClicked: System.scanWifi(true)
                }
            }
        }

        // Campo de senha inline quando a rede selecionada exige autenticação
        Rectangle {
            visible: root.passwordTargetSsid !== ""
            Layout.fillWidth: true
            implicitHeight: 42
            radius: Tokens.radiusMd
            color: Tokens.islandCardAltBg
            border.width: 1
            border.color: Colors.withAlpha(Colors.primary, 0.55)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 8
                spacing: 8

                TextInput {
                    id: wifiPwdInput
                    Layout.fillWidth: true
                    color: Tokens.islandText
                    selectionColor: Colors.primary
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeBodySmall
                    echoMode: TextInput.Password
                    clip: true

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Senha para " + root.passwordTargetSsid
                        color: Tokens.islandSubtext
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.typeBodySmall
                        visible: wifiPwdInput.text.length === 0
                    }

                    Keys.onReturnPressed: {
                        if (text.length > 0) System.connectWifi(root.passwordTargetSsid, text);
                    }
                    Keys.onEscapePressed: {
                        root.passwordTargetSsid = "";
                        text = "";
                    }
                }

                Rectangle {
                    implicitWidth: connBtnTxt.implicitWidth + 16
                    implicitHeight: 28
                    radius: Tokens.radiusFull
                    color: Colors.primary

                    Text {
                        id: connBtnTxt
                        anchors.centerIn: parent
                        text: "Conectar"
                        color: Colors.onPrimaryColor
                        font.family: Tokens.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (wifiPwdInput.text.length > 0) {
                                System.connectWifi(root.passwordTargetSsid, wifiPwdInput.text);
                            }
                        }
                    }
                }
            }
        }

        Text {
            visible: System.wifiError !== ""
            text: System.wifiError
            color: Colors.error
            font.family: Tokens.fontFamily
            font.pixelSize: 11
            elide: Text.ElideRight
            Layout.fillWidth: true
        }

        // Estado: Wi-Fi desligado (com CTA direto)
        Item {
            visible: !System.wifiEnabled
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 10

                M3Icon {
                    Layout.alignment: Qt.AlignHCenter
                    name: "wifi_off"
                    size: 26
                    color: Tokens.islandSubtext
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Wi-Fi está desligado"
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeBodySmall
                }
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: enableWifiTxt.implicitWidth + 24
                    implicitHeight: 32
                    radius: Tokens.radiusFull
                    color: Colors.primary

                    Text {
                        id: enableWifiTxt
                        anchors.centerIn: parent
                        text: "Ativar Wi-Fi"
                        color: Colors.onPrimaryColor
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.typeLabelSmall
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            System.toggleWifi();
                            System.scanWifi(true);
                        }
                    }
                }
            }
        }

        // Skeleton loading durante o primeiro scan
        ColumnLayout {
            visible: System.wifiEnabled && System.wifiScanning && System.wifiNetworks.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            Repeater {
                model: 4
                delegate: Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 46
                    radius: Tokens.radiusMd
                    color: Tokens.islandCardBg

                    SequentialAnimation on opacity {
                        running: System.wifiScanning && System.wifiNetworks.length === 0
                        loops: Animation.Infinite
                        NumberAnimation { from: 0.45; to: 0.85; duration: 750; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 0.85; to: 0.45; duration: 750; easing.type: Easing.InOutSine }
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }

        // Empty state quando nenhuma rede foi encontrada
        Item {
            visible: System.wifiEnabled && !System.wifiScanning && System.wifiNetworks.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 8

                M3Icon {
                    Layout.alignment: Qt.AlignHCenter
                    name: "wifi"
                    size: 24
                    color: Tokens.islandSubtext
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Nenhuma rede encontrada"
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeBodySmall
                }
            }
        }

        ListView {
            visible: System.wifiEnabled && System.wifiNetworks.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: System.wifiNetworks

            delegate: Rectangle {
                id: netRow
                required property var modelData
                readonly property bool isConnecting: System.wifiConnectingSsid === modelData.ssid

                width: ListView.view.width
                height: 48
                radius: Tokens.radiusMd
                color: modelData.active ? Colors.primaryContainer : Tokens.islandCardBg
                border.width: modelData.active ? 0 : 1
                border.color: Qt.rgba(1, 1, 1, 0.06)
                scale: netMouse.pressed ? 0.98 : 1.0

                Behavior on color { ColorAnimation { duration: Tokens.animFast } }
                Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                M3StateLayer {
                    hovered: netMouse.containsMouse
                    pressed: netMouse.pressed
                    stateColor: netRow.modelData.active ? Colors.onPrimaryContainerColor : Tokens.islandText
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    M3Icon {
                        name: "wifi"
                        size: 16
                        color: netRow.modelData.active ? Colors.onPrimaryContainerColor : Tokens.islandText
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            text: netRow.modelData.ssid
                            color: netRow.modelData.active ? Colors.onPrimaryContainerColor : Tokens.islandText
                            font.family: Tokens.fontFamily
                            font.pixelSize: Tokens.typeBodyMedium
                            font.weight: netRow.modelData.active ? Font.DemiBold : Font.Medium
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: netRow.isConnecting
                                ? "Conectando..."
                                : (netRow.modelData.active ? "Conectado" : (netRow.modelData.secured ? netRow.modelData.security : "Aberta"))
                            color: netRow.modelData.active
                                ? Colors.withAlpha(Colors.onPrimaryContainerColor, 0.8)
                                : Tokens.islandSubtext
                            font.family: Tokens.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    M3Icon {
                        visible: netRow.modelData.secured && !netRow.modelData.active
                        name: "lock"
                        size: 12
                        color: Tokens.islandSubtext
                    }

                    Text {
                        text: netRow.modelData.signal + "%"
                        color: netRow.modelData.active ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                        font.family: Tokens.fontMono
                        font.pixelSize: 11
                    }
                }

                MouseArea {
                    id: netMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (netRow.modelData.active) return;
                        root.passwordTargetSsid = "";
                        System.connectWifi(netRow.modelData.ssid, "");
                    }
                }
            }
        }
    }

    // =========================================================================
    // VIEW PRINCIPAL DO CONTROL CENTER
    // =========================================================================
    // 1. Card de Mídia MPRIS + Capa do Álbum + Cava
    Rectangle {
        visible: root.subView === ""
        Layout.fillWidth: true
        Layout.preferredHeight: 82
        radius: Tokens.radiusLg
        color: Tokens.islandCardBg
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.06)

        RowLayout {
            anchors.fill: parent
            anchors.margins: Tokens.spaceMd
            spacing: Tokens.spaceMd

            // Capa do álbum (ou ícone fallback M3)
            Rectangle {
                implicitWidth: 60
                implicitHeight: 60
                radius: Tokens.radiusMd
                color: Colors.primaryContainer
                clip: true

                M3Icon {
                    anchors.centerIn: parent
                    visible: albumArt.status !== Image.Ready
                    name: "music"
                    size: 24
                    color: Colors.onPrimaryContainerColor
                }

                Image {
                    id: albumArt
                    anchors.fill: parent
                    source: root.activePlayer && root.activePlayer.trackArtUrl ? root.activePlayer.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                }

                // Apenas a capa abre/foca o app de música
                Rectangle {
                    anchors.fill: parent
                    visible: root.activePlayer !== null
                    color: Qt.rgba(0, 0, 0, ccArtMouse.containsMouse ? 0.45 : 0.0)
                    Behavior on color { ColorAnimation { duration: Tokens.animInstant } }

                    M3Icon {
                        anchors.centerIn: parent
                        name: "open_external"
                        size: 18
                        color: "#ffffff"
                        opacity: ccArtMouse.containsMouse ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: Tokens.animInstant } }
                    }
                }

                MouseArea {
                    id: ccArtMouse
                    anchors.fill: parent
                    enabled: root.activePlayer !== null
                    hoverEnabled: true
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (!root.activePlayer) return;
                        const hint = root.activePlayer.desktopEntry || root.activePlayer.identity || "";
                        const focused = Niri.focusApp(hint);
                        if (!focused && root.activePlayer.canRaise) {
                            root.activePlayer.raise();
                        }
                        root.requestClose();
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceSm

                    Text {
                        text: root.activePlayer ? (root.activePlayer.trackTitle || "Sem título") : "Nenhuma mídia"
                        color: Colors.onSurfaceColor
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.typeTitleSmall
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Text {
                    text: root.activePlayer
                        ? (root.activePlayer.trackArtist || "Player MPRIS")
                        : "Toque algo para controlar por aqui"
                    color: Colors.onSurfaceVariant
                    font.family: Tokens.fontFamily
                    font.pixelSize: Tokens.typeBodySmall
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    visible: root.activePlayer !== null && Lyrics.hasSynced && Lyrics.currentLine !== ""
                    text: Lyrics.currentLine
                    color: Colors.primary
                    font.family: Tokens.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            // Controles de mídia M3 (Play/Pause com shape morph!)
            Row {
                visible: root.activePlayer !== null
                spacing: Tokens.spaceXs
                Layout.alignment: Qt.AlignVCenter

                Rectangle {
                    width: 32
                    height: 32
                    radius: Tokens.radiusFull
                    color: Colors.surfaceContainerHighest

                    M3StateLayer {
                        hovered: prevMouse.containsMouse
                        pressed: prevMouse.pressed
                    }

                    M3Icon {
                        anchors.centerIn: parent
                        name: "prev"
                        size: 16
                        color: Colors.onSurfaceColor
                    }

                    MouseArea {
                        id: prevMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.activePlayer && root.activePlayer.canGoPrevious) root.activePlayer.previous()
                    }
                }

                Rectangle {
                    width: 38
                    height: 38
                    radius: (root.activePlayer && root.activePlayer.isPlaying) ? Tokens.radiusMd : Tokens.radiusFull
                    color: Colors.primary
                    scale: playMouse.pressed ? 0.92 : 1.0

                    Behavior on radius { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                    M3StateLayer {
                        hovered: playMouse.containsMouse
                        pressed: playMouse.pressed
                        stateColor: Colors.onPrimaryColor
                    }

                    M3Icon {
                        anchors.centerIn: parent
                        name: root.activePlayer && root.activePlayer.isPlaying ? "pause" : "play"
                        size: 18
                        color: Colors.onPrimaryColor
                    }

                    MouseArea {
                        id: playMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.activePlayer) root.activePlayer.togglePlaying()
                    }
                }

                Rectangle {
                    width: 32
                    height: 32
                    radius: Tokens.radiusFull
                    color: Colors.surfaceContainerHighest

                    M3StateLayer {
                        hovered: nextMouse.containsMouse
                        pressed: nextMouse.pressed
                    }

                    M3Icon {
                        anchors.centerIn: parent
                        name: "next"
                        size: 16
                        color: Colors.onSurfaceColor
                    }

                    MouseArea {
                        id: nextMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (root.activePlayer && root.activePlayer.canGoNext) root.activePlayer.next()
                    }
                }
            }
        }
    }

    // 2. Sliders M3 Expressive (Volume + Seletor de Saída + Brilho)
    Rectangle {
        visible: root.subView === ""
        Layout.fillWidth: true
        implicitHeight: slidersCol.implicitHeight + Tokens.spaceMd * 2
        radius: Tokens.radiusLg
        color: Tokens.islandCardBg
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.06)

        ColumnLayout {
            id: slidersCol
            anchors.fill: parent
            anchors.margins: Tokens.spaceMd
            spacing: Tokens.spaceSm

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                M3Slider {
                    Layout.fillWidth: true
                    icon: {
                        if (Audio.muted || Audio.volume <= 0.01) return "volume_mute";
                        if (Audio.volume < 0.35) return "volume_low";
                        if (Audio.volume < 0.7) return "volume_medium";
                        return "volume_high";
                    }
                    value: Audio.volume
                    muted: Audio.muted
                    onMoved: val => Audio.setVolume(val)
                    onIconClicked: Audio.toggleMute()
                }

                // Botão para abrir o seletor de Saída de Áudio
                Rectangle {
                    implicitWidth: 32
                    implicitHeight: 32
                    radius: Tokens.radiusFull
                    color: Tokens.islandCardAltBg
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.08)
                    scale: audioPickerMouse.pressed ? 0.92 : 1.0
                    Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                    M3StateLayer {
                        hovered: audioPickerMouse.containsMouse
                        pressed: audioPickerMouse.pressed
                        stateColor: Tokens.islandText
                    }

                    M3Icon {
                        anchors.centerIn: parent
                        name: "chevron_right"
                        size: 16
                        color: Tokens.islandText
                    }

                    MouseArea {
                        id: audioPickerMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Audio.refreshSinks();
                            root.subView = "audio";
                        }
                    }
                }
            }

            M3Slider {
                Layout.fillWidth: true
                visible: Audio.micReady
                icon: Audio.micMuted || Audio.micVolume <= 0.01 ? "mic_off" : "mic"
                value: Audio.micVolume
                muted: Audio.micMuted
                onMoved: val => Audio.setMicVolume(val)
                onIconClicked: Audio.toggleMicMute()
            }

            M3Slider {
                Layout.fillWidth: true
                visible: Brightness.available
                icon: "brightness"
                value: Brightness.percent
                onMoved: val => Brightness.setPercent(val)
            }
        }
    }

    // 3. Grid 2x3 de Quick Settings Tiles (Noctalia / Material 3 Expressive)
    GridLayout {
        visible: root.subView === ""
        Layout.fillWidth: true
        columns: 2
        rowSpacing: Tokens.spaceSm
        columnSpacing: Tokens.spaceSm

        M3QuickTile {
            Layout.fillWidth: true
            icon: System.wifiEnabled ? "wifi" : "wifi_off"
            title: "Wi-Fi"
            subtitle: System.wifiConnected ? System.wifiSsid : (System.wifiEnabled ? "Desconectado" : "Desligado")
            checked: System.wifiEnabled
            hasAction: true
            onClicked: System.toggleWifi()
            onActionClicked: {
                System.scanWifi(false);
                root.subView = "wifi";
            }
        }

        M3QuickTile {
            Layout.fillWidth: true
            icon: System.bluetoothAvailable
                ? (System.primaryBluetoothDevice ? "bluetooth_connect" : (System.bluetoothEnabled ? "bluetooth" : "bluetooth_off"))
                : "overview"
            title: System.bluetoothAvailable ? "Bluetooth" : "Overview"
            subtitle: {
                if (!System.bluetoothAvailable) return Niri.overviewOpen ? "Aberto" : "Janelas Niri";
                if (System.primaryBluetoothDevice) {
                    const dev = System.primaryBluetoothDevice;
                    return dev.battery >= 0 ? (dev.name + " · " + dev.battery + "%") : dev.name;
                }
                return System.bluetoothEnabled ? "Ativado" : "Desligado";
            }
            checked: System.bluetoothAvailable ? System.bluetoothEnabled : Niri.overviewOpen
            onClicked: {
                if (System.bluetoothAvailable) System.toggleBluetooth();
                else Niri.toggleOverview();
            }
        }

        M3QuickTile {
            Layout.fillWidth: true
            icon: Notifications.dnd ? "bell_off" : "bell"
            title: "Não Perturbe"
            subtitle: Notifications.dnd ? "Silencioso" : (Notifications.count > 0 ? Notifications.count + " na fila" : "Ativo")
            checked: Notifications.dnd
            onClicked: Notifications.toggleDnd()
        }

        M3QuickTile {
            Layout.fillWidth: true
            icon: Audio.micMuted ? "mic_off" : "mic"
            title: "Microfone"
            subtitle: Audio.micMuted ? "Silenciado" : "Em uso"
            checked: Audio.micMuted
            destructive: true
            onClicked: Audio.toggleMicMute()
        }

        M3QuickTile {
            Layout.fillWidth: true
            icon: "power_profile"
            title: "Energia"
            subtitle: {
                if (!System.powerProfileAvailable) return "Padrão";
                if (System.powerProfile === "performance") return "Desempenho";
                if (System.powerProfile === "power-saver") return "Econômico";
                return "Equilibrado";
            }
            checked: System.powerProfile === "performance"
            enabled: System.powerProfileAvailable
            onClicked: System.cyclePowerProfile()
        }

        M3QuickTile {
            Layout.fillWidth: true
            icon: "coffee"
            title: "Cafeína"
            subtitle: System.caffeineEnabled ? "Tela ativa" : "Desligado"
            checked: System.caffeineEnabled
            onClicked: System.toggleCaffeine()
        }
    }

    // Separador sutil antes da barra operacional (Tray + Luz Noturna + Sessão)
    Rectangle {
        visible: root.subView === ""
        Layout.fillWidth: true
        implicitHeight: 1
        color: Qt.rgba(1, 1, 1, 0.08)
    }

    // Rodapé operacional: System Tray + Luz Noturna + Bateria + Menu de Sessão inline
    RowLayout {
        visible: root.subView === ""
        Layout.fillWidth: true
        spacing: 6

        // System Tray real (StatusNotifierItem)
        IslandTrayBar {
            parentWindow: root.parentWindow
            iconSize: 16
            itemSize: 28
            maxVisible: 5
            Layout.alignment: Qt.AlignVCenter
        }

        // Toggle rápido Luz Noturna (wlsunset)
        Rectangle {
            implicitWidth: 32
            implicitHeight: 32
            radius: Tokens.radiusFull
            color: System.nightLightEnabled ? Colors.primaryContainer : Tokens.islandCardBg
            border.width: System.nightLightEnabled ? 0 : 1
            border.color: Qt.rgba(1, 1, 1, 0.07)
            scale: nlMouse.pressed ? 0.92 : 1.0
            Behavior on color { ColorAnimation { duration: Tokens.animFast } }
            Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

            M3StateLayer {
                hovered: nlMouse.containsMouse
                pressed: nlMouse.pressed
                stateColor: System.nightLightEnabled ? Colors.onPrimaryContainerColor : Tokens.islandText
            }

            M3Icon {
                anchors.centerIn: parent
                name: "nightlight"
                size: 14
                color: System.nightLightEnabled ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
            }

            MouseArea {
                id: nlMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: System.toggleNightLight()
            }
        }

        // Chip rápido de desconexão Bluetooth quando há dispositivo conectado
        Rectangle {
            visible: System.primaryBluetoothDevice !== null
            implicitWidth: Math.min(130, btDiscRow.implicitWidth + 14)
            implicitHeight: 30
            radius: Tokens.radiusFull
            color: btDiscMouse.containsMouse ? Colors.errorContainer : Tokens.islandCardBg

            RowLayout {
                id: btDiscRow
                anchors.centerIn: parent
                spacing: 5

                M3Icon {
                    name: btDiscMouse.containsMouse ? "bluetooth_off" : "headphones"
                    size: 13
                    color: btDiscMouse.containsMouse ? Colors.onErrorContainerColor : Colors.primary
                }
                Text {
                    text: btDiscMouse.containsMouse
                        ? "Desconectar"
                        : (System.primaryBluetoothDevice ? System.primaryBluetoothDevice.name : "")
                    color: btDiscMouse.containsMouse ? Colors.onErrorContainerColor : Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    Layout.maximumWidth: 82
                }
            }

            MouseArea {
                id: btDiscMouse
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

        RowLayout {
            visible: System.hasBattery
            spacing: 4

            M3Icon {
                name: System.batteryCharging ? "battery_charging" : "battery"
                size: 14
                color: System.batteryCharging ? "#34d399" : (System.batteryPercent <= 20 ? Colors.error : Tokens.islandSubtext)
            }

            Text {
                text: System.batteryPercent + "%"
                color: Tokens.islandSubtext
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.typeLabelSmall
                font.weight: Font.Medium
            }
        }

        Item { Layout.fillWidth: true }

        // Confirmação inline de 2 passos para Reiniciar / Desligar
        Rectangle {
            visible: root.pendingSessionAction !== ""
            implicitWidth: confirmRow.implicitWidth + 16
            implicitHeight: 30
            radius: Tokens.radiusFull
            color: Colors.error

            RowLayout {
                id: confirmRow
                anchors.centerIn: parent
                spacing: 5
                M3Icon {
                    name: root.pendingSessionAction === "reboot" ? "reboot" : "power"
                    size: 13
                    color: Colors.onErrorColor
                }
                Text {
                    text: root.pendingSessionAction === "reboot" ? "Reiniciar?" : "Desligar?"
                    color: Colors.onErrorColor
                    font.family: Tokens.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.requestSessionAction(root.pendingSessionAction)
            }
        }

        // Botões de Sessão (Bloquear, Suspender, Reiniciar, Desligar)
        Row {
            visible: root.pendingSessionAction === ""
            spacing: 5

            Repeater {
                model: [
                    { id: "lock", icon: "lock", danger: false },
                    { id: "suspend", icon: "sleep", danger: false },
                    { id: "reboot", icon: "reboot", danger: false },
                    { id: "poweroff", icon: "power", danger: true }
                ]

                delegate: Rectangle {
                    id: sessBtn
                    required property var modelData
                    width: 32
                    height: 32
                    radius: Tokens.radiusFull
                    color: sessMouse.containsMouse && sessBtn.modelData.danger
                        ? Colors.errorContainer
                        : Tokens.islandCardBg
                    border.width: (sessMouse.containsMouse && sessBtn.modelData.danger) ? 0 : 1
                    border.color: Qt.rgba(1, 1, 1, 0.07)
                    scale: sessMouse.pressed ? 0.92 : 1.0

                    Behavior on color { ColorAnimation { duration: Tokens.animFast } }
                    Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                    M3StateLayer {
                        hovered: sessMouse.containsMouse && !sessBtn.modelData.danger
                        pressed: sessMouse.pressed
                        stateColor: Tokens.islandText
                    }

                    M3Icon {
                        anchors.centerIn: parent
                        name: sessBtn.modelData.icon
                        size: 14
                        color: sessMouse.containsMouse && sessBtn.modelData.danger
                            ? Colors.onErrorContainerColor
                            : Tokens.islandText
                    }

                    MouseArea {
                        id: sessMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.requestSessionAction(sessBtn.modelData.id)
                    }
                }
            }
        }
    }
}
