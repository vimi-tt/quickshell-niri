import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris
import "../../theme"
import "../../components"
import "../../services"

Scope {
    id: lockRoot

    property bool locked: false
    readonly property bool lockSecure: sessionLock.secure
    property string pamService: "login"
    property bool pamChecked: false
    property bool pamAvailable: false
    signal unlocked()
    property string password: ""
    property bool authenticating: false
    property bool unlockSuccess: false
    property string errorText: ""
    property int shakeCount: 0
    property string confirmPower: ""
    property date now: new Date()
    property bool colonLit: true

    readonly property string currentUser: Quickshell.env("USER") || "vimi"
    readonly property string userInitial: currentUser.length > 0 ? currentUser.charAt(0).toUpperCase() : "V"

    readonly property string formattedDate: {
        const raw = Qt.locale("pt_BR").toString(now, "dddd, d 'de' MMMM");
        return raw.length > 0 ? (raw.charAt(0).toUpperCase() + raw.slice(1)) : raw;
    }

    readonly property var activePlayer: {
        const list = Mpris.players.values || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].playbackState === MprisPlaybackState.Playing) return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    function warnPamUnavailable() {
        console.warn("[LockScreen] Nenhum serviço PAM utilizável encontrado em /etc/pam.d; bloqueio desativado.");
        Quickshell.execDetached([
            "notify-send", "-u", "critical", "-a", "Quickshell",
            "Bloqueio de tela indisponível",
            "Serviço PAM 'login' não encontrado em /etc/pam.d. Verifique a configuração PAM."
        ]);
    }

    onLockedChanged: {
        if (locked) {
            if (pamChecked && !pamAvailable) {
                warnPamUnavailable();
                unlocked();
                return;
            }
            password = "";
            errorText = "";
            authenticating = false;
            unlockSuccess = false;
            confirmPower = "";
            now = new Date();
        } else {
            if (pam.active) pam.abort();
            password = "";
            errorText = "";
            authenticating = false;
            unlockSuccess = false;
        }
    }

    function submitPassword() {
        if (authenticating || unlockSuccess || password.length === 0) return;
        errorText = "";
        authenticating = true;
        if (pam.active) pam.abort();
        if (!pam.start()) {
            authenticating = false;
            errorText = "Falha ao iniciar autenticação PAM";
            shakeCount++;
        }
    }

    Timer {
        interval: 1000
        running: lockRoot.locked
        repeat: true
        onTriggered: {
            lockRoot.now = new Date();
            lockRoot.colonLit = !lockRoot.colonLit;
        }
    }

    Timer {
        interval: 250
        running: lockRoot.locked && Settings.lockShowMedia && lockRoot.activePlayer !== null && lockRoot.activePlayer.playbackState === MprisPlaybackState.Playing
        repeat: true
        onTriggered: {
            if (lockRoot.activePlayer) {
                Lyrics.syncTrack(lockRoot.activePlayer.trackTitle || "", lockRoot.activePlayer.trackArtist || "", lockRoot.activePlayer.length || 0);
                Lyrics.updatePosition(lockRoot.activePlayer.position || 0);
            }
        }
    }

    Timer {
        id: confirmResetTimer
        interval: 3500
        onTriggered: lockRoot.confirmPower = ""
    }

    Timer {
        id: unlockFinishTimer
        interval: 260
        onTriggered: {
            lockRoot.unlockSuccess = false;
            lockRoot.unlocked();
        }
    }

    Process {
        id: pamCheckProc
        running: true
        command: [
            "sh", "-c",
            "for s in login system-auth common-auth swaylock; do " +
            "  if [ -r \"/etc/pam.d/$s\" ]; then echo \"$s\"; exit 0; fi; " +
            "done; echo 'NONE'"
        ]
        stdout: SplitParser {
            onRead: data => {
                const svc = (data || "").trim();
                lockRoot.pamChecked = true;
                if (svc && svc !== "NONE") {
                    lockRoot.pamService = svc;
                    lockRoot.pamAvailable = true;
                } else {
                    lockRoot.pamAvailable = false;
                    if (lockRoot.locked) {
                        lockRoot.warnPamUnavailable();
                        lockRoot.unlocked();
                    }
                }
            }
        }
    }

    PamContext {
        id: pam
        config: lockRoot.pamService
        user: lockRoot.currentUser

        onPamMessage: {
            if (pam.responseRequired) {
                pam.respond(lockRoot.password);
            }
        }

        onCompleted: result => {
            lockRoot.authenticating = false;
            if (result === PamResult.Success) {
                lockRoot.password = "";
                lockRoot.errorText = "";
                lockRoot.unlockSuccess = true;
                unlockFinishTimer.restart();
            } else {
                lockRoot.password = "";
                lockRoot.errorText = "Senha incorreta";
                lockRoot.shakeCount++;
            }
        }

        onError: err => {
            lockRoot.authenticating = false;
            lockRoot.password = "";
            lockRoot.errorText = "Erro PAM: " + PamError.toString(err);
            lockRoot.shakeCount++;
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: lockRoot.locked && lockRoot.pamAvailable

        onLockStateChanged: {
            if (!sessionLock.locked && lockRoot.locked) {
                lockRoot.unlocked();
            }
        }

        WlSessionLockSurface {
            id: lockSurface
            color: "#050507"

            property real appearProgress: 0.0
            Component.onCompleted: appearProgress = 1.0
            Behavior on appearProgress {
                NumberAnimation { duration: 520; easing.type: Easing.OutCubic }
            }

            // Wallpaper com assentamento suave de escala
            Image {
                anchors.fill: parent
                visible: Wallpaper.currentPath !== ""
                source: Wallpaper.currentPath !== ""
                    ? (Wallpaper.currentPath.startsWith("file://") ? Wallpaper.currentPath : ("file://" + Wallpaper.currentPath))
                    : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                scale: 1.035 - 0.035 * lockSurface.appearProgress
            }

            // Vinheta atmosférica garantindo contraste >= 7:1 no relógio e na barra inferior
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.00; color: Qt.rgba(5 / 255, 5 / 255, 7 / 255, Math.min(0.96, Settings.lockDimIntensity + 0.12)) }
                    GradientStop { position: 0.36; color: Qt.rgba(5 / 255, 5 / 255, 7 / 255, Math.max(0.20, Settings.lockDimIntensity - 0.16)) }
                    GradientStop { position: 0.72; color: Qt.rgba(5 / 255, 5 / 255, 7 / 255, Settings.lockDimIntensity) }
                    GradientStop { position: 1.00; color: Qt.rgba(5 / 255, 5 / 255, 7 / 255, Math.min(0.98, Settings.lockDimIntensity + 0.26)) }
                }
            }

            // =================================================================
            // 1. TOPO: Dynamic Island Lock Pill (morfologia viva de estado)
            // =================================================================
            Rectangle {
                id: topIslandPill
                visible: Settings.lockShowStatusPill || lockRoot.authenticating || lockRoot.unlockSuccess || lockRoot.errorText !== ""
                anchors.top: parent.top
                anchors.topMargin: Settings.islandTopMargin + 6
                anchors.horizontalCenter: parent.horizontalCenter

                width: topPillRow.implicitWidth + 30
                height: 36
                radius: 18
                color: Tokens.islandBg
                border.width: 1
                border.color: {
                    if (lockRoot.unlockSuccess) return Colors.withAlpha(Colors.primary, 0.75);
                    if (lockRoot.errorText !== "") return Colors.withAlpha(Colors.error, 0.72);
                    if (lockRoot.authenticating) return Colors.withAlpha(Colors.primary, 0.48);
                    return Qt.rgba(1, 1, 1, 0.13);
                }

                Behavior on width {
                    SpringAnimation {
                        spring: Settings.springStiffness
                        damping: Settings.springDamping
                    }
                }
                Behavior on border.color { ColorAnimation { duration: Tokens.animFast } }

                RowLayout {
                    id: topPillRow
                    anchors.centerIn: parent
                    spacing: 10

                    M3Icon {
                        name: lockRoot.unlockSuccess ? "check" : "lock"
                        size: 13
                        color: {
                            if (lockRoot.unlockSuccess) return Colors.primary;
                            if (lockRoot.errorText !== "") return Colors.error;
                            return Colors.primary;
                        }
                    }

                    Text {
                        text: {
                            if (lockRoot.unlockSuccess) return "Desbloqueado";
                            if (lockRoot.authenticating) return "Verificando...";
                            if (lockRoot.errorText !== "") return lockRoot.errorText;
                            return "Sessão bloqueada";
                        }
                        color: lockRoot.errorText !== "" ? Colors.error : Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }

                    // Separador + status discretos quando ocioso
                    Rectangle {
                        visible: !lockRoot.authenticating && !lockRoot.unlockSuccess && lockRoot.errorText === "" && (System.wifiEnabled || System.hasBattery)
                        implicitWidth: 1
                        implicitHeight: 12
                        color: Qt.rgba(1, 1, 1, 0.14)
                    }

                    M3Icon {
                        visible: !lockRoot.authenticating && !lockRoot.unlockSuccess && lockRoot.errorText === "" && System.wifiEnabled
                        name: System.wifiConnected ? "wifi" : "wifi_off"
                        size: 13
                        color: System.wifiConnected ? Qt.rgba(245 / 255, 245 / 255, 247 / 255, 0.85) : Tokens.islandSubtext
                    }

                    RowLayout {
                        visible: !lockRoot.authenticating && !lockRoot.unlockSuccess && lockRoot.errorText === "" && System.hasBattery
                        spacing: 4

                        M3Icon {
                            name: System.batteryCharging ? "battery_charging" : "battery"
                            size: 13
                            color: System.batteryPercent <= 20 ? Colors.error : Qt.rgba(245 / 255, 245 / 255, 247 / 255, 0.85)
                        }

                        Text {
                            text: System.batteryPercent + "%"
                            color: Qt.rgba(245 / 255, 245 / 255, 247 / 255, 0.88)
                            font.family: Tokens.fontMono
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }

            // =================================================================
            // 2. CENTRO-SUPERIOR: Relógio Monumental Escultural
            // =================================================================
            ColumnLayout {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: Math.max(108, parent.height * 0.17)
                spacing: 10
                opacity: lockSurface.appearProgress

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 2

                    Text {
                        text: Qt.formatTime(lockRoot.now, Settings.use12HourClock ? "hh" : "HH")
                        color: Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: 124
                        font.weight: Font.DemiBold
                        font.letterSpacing: -4
                    }

                    Text {
                        text: ":"
                        color: Colors.primary
                        opacity: (!Settings.lockPulseColon || lockRoot.colonLit) ? 0.92 : 0.35
                        font.family: Tokens.fontFamily
                        font.pixelSize: 112
                        font.weight: Font.Light
                        Layout.alignment: Qt.AlignVCenter
                        Layout.bottomMargin: 8

                        Behavior on opacity { NumberAnimation { duration: 280 } }
                    }

                    Text {
                        text: Qt.formatTime(lockRoot.now, "mm")
                        color: Qt.rgba(245 / 255, 245 / 255, 247 / 255, 0.88)
                        font.family: Tokens.fontFamily
                        font.pixelSize: 124
                        font.weight: Font.Light
                        font.letterSpacing: -4
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: lockRoot.formattedDate
                    color: Qt.rgba(245 / 255, 245 / 255, 247 / 255, 0.82)
                    font.family: Tokens.fontFamily
                    font.pixelSize: 16
                    font.weight: Font.Medium
                    font.letterSpacing: 0.3
                }
            }

            // =================================================================
            // 3. BASE INFERIOR: 3 cápsulas alinhadas na mesma linha de base
            //    [Mídia à esquerda]   [Autenticação ao centro]   [Energia à direita]
            // =================================================================

            // 3A. Cápsula de Mídia (canto inferior esquerdo, discreta)
            Rectangle {
                visible: Settings.lockShowMedia && lockRoot.activePlayer !== null && (lockRoot.activePlayer.trackTitle || "") !== ""
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: 32
                anchors.bottomMargin: 36

                width: Math.min(312, Math.max(240, lockSurface.width * 0.24))
                height: 52
                radius: 26
                color: Tokens.islandBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.12)
                opacity: lockSurface.appearProgress

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 10
                    spacing: 10

                    Rectangle {
                        implicitWidth: 36
                        implicitHeight: 36
                        radius: 18
                        color: Tokens.islandCardAltBg
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: lockRoot.activePlayer ? (lockRoot.activePlayer.trackArtUrl || "") : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }

                        M3Icon {
                            visible: !lockRoot.activePlayer || !(lockRoot.activePlayer.trackArtUrl || "")
                            anchors.centerIn: parent
                            name: "music"
                            size: 15
                            color: Colors.primary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            text: lockRoot.activePlayer ? (lockRoot.activePlayer.trackTitle || "") : ""
                            color: Tokens.islandText
                            font.family: Tokens.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: (Lyrics.hasSynced && Lyrics.currentLine !== "")
                                ? Lyrics.currentLine
                                : (lockRoot.activePlayer ? (lockRoot.activePlayer.trackArtist || "") : "")
                            color: (Lyrics.hasSynced && Lyrics.currentLine !== "")
                                ? Colors.primary
                                : Qt.rgba(245 / 255, 245 / 255, 247 / 255, 0.65)
                            font.family: Tokens.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    RowLayout {
                        spacing: 2

                        Rectangle {
                            implicitWidth: 28
                            implicitHeight: 28
                            radius: 14
                            color: prevM.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                            M3Icon { anchors.centerIn: parent; name: "prev"; size: 13; color: Tokens.islandText }
                            MouseArea {
                                id: prevM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (lockRoot.activePlayer) lockRoot.activePlayer.previous()
                            }
                        }

                        Rectangle {
                            implicitWidth: 32
                            implicitHeight: 32
                            radius: 16
                            color: Colors.primary
                            M3Icon {
                                anchors.centerIn: parent
                                name: (lockRoot.activePlayer && lockRoot.activePlayer.playbackState === MprisPlaybackState.Playing) ? "pause" : "play"
                                size: 14
                                color: Colors.onPrimaryColor
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (lockRoot.activePlayer) lockRoot.activePlayer.togglePlaying()
                            }
                        }

                        Rectangle {
                            implicitWidth: 28
                            implicitHeight: 28
                            radius: 14
                            color: nextM.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                            M3Icon { anchors.centerIn: parent; name: "next"; size: 13; color: Tokens.islandText }
                            MouseArea {
                                id: nextM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (lockRoot.activePlayer) lockRoot.activePlayer.next()
                            }
                        }
                    }
                }
            }

            // 3B. Cápsula Central de Autenticação (irmã da Dynamic Island)
            Rectangle {
                id: authCapsule
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 36

                width: 344
                height: 52
                radius: 26
                color: Tokens.islandBg
                border.width: 1.5
                border.color: {
                    if (lockRoot.unlockSuccess) return Colors.primary;
                    if (lockRoot.errorText !== "") return Colors.error;
                    if (passInput.activeFocus) return Colors.withAlpha(Colors.primary, 0.68);
                    return Qt.rgba(1, 1, 1, 0.14);
                }
                opacity: lockSurface.appearProgress

                Behavior on border.color { ColorAnimation { duration: Tokens.animFast } }

                transform: Translate { id: shakeTx; x: 0 }

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: shakeTx; property: "x"; to: -11; duration: 42 }
                    NumberAnimation { target: shakeTx; property: "x"; to: 11; duration: 42 }
                    NumberAnimation { target: shakeTx; property: "x"; to: -7; duration: 42 }
                    NumberAnimation { target: shakeTx; property: "x"; to: 7; duration: 42 }
                    NumberAnimation { target: shakeTx; property: "x"; to: 0; duration: 42 }
                }

                Connections {
                    target: lockRoot
                    function onShakeCountChanged() {
                        if (lockRoot.shakeCount > 0) {
                            shakeAnim.restart();
                            passInput.forceActiveFocus();
                        }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 10

                    // Monograma do usuário
                    Rectangle {
                        implicitWidth: 36
                        implicitHeight: 36
                        radius: 18
                        color: Colors.withAlpha(Colors.primary, 0.18)
                        border.width: 1
                        border.color: Colors.withAlpha(Colors.primary, 0.42)

                        Text {
                            anchors.centerIn: parent
                            text: lockRoot.userInitial
                            color: Colors.primary
                            font.family: Tokens.fontFamily
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                    }

                    TextInput {
                        id: passInput
                        Layout.fillWidth: true
                        text: lockRoot.password
                        echoMode: TextInput.Password
                        passwordCharacter: "•"
                        color: Tokens.islandText
                        selectionColor: Colors.primaryContainer
                        selectedTextColor: Colors.onPrimaryContainerColor
                        font.family: Tokens.fontFamily
                        font.pixelSize: 14
                        clip: true
                        focus: true
                        enabled: !lockRoot.authenticating && !lockRoot.unlockSuccess

                        Component.onCompleted: forceActiveFocus()

                        Connections {
                            target: lockRoot
                            function onPasswordChanged() {
                                if (passInput.text !== lockRoot.password) {
                                    passInput.text = lockRoot.password;
                                }
                            }
                        }

                        onTextEdited: {
                            lockRoot.password = text;
                            if (lockRoot.errorText !== "") lockRoot.errorText = "";
                        }

                        Keys.onReturnPressed: lockRoot.submitPassword()
                        Keys.onEnterPressed: lockRoot.submitPassword()
                        Keys.onEscapePressed: {
                            lockRoot.password = "";
                            lockRoot.errorText = "";
                        }

                        Text {
                            visible: passInput.text === ""
                            text: lockRoot.authenticating
                                ? "Verificando..."
                                : ("Senha de " + lockRoot.currentUser)
                            color: Qt.rgba(245 / 255, 245 / 255, 247 / 255, 0.54)
                            font.family: Tokens.fontFamily
                            font.pixelSize: 13
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    // Botão de desbloqueio
                    Rectangle {
                        implicitWidth: 36
                        implicitHeight: 36
                        radius: 18
                        color: lockRoot.unlockSuccess
                            ? Colors.primary
                            : (lockRoot.password.length > 0 ? Colors.primary : Tokens.islandCardAltBg)
                        scale: submitMouse.pressed ? 0.92 : 1.0

                        Behavior on color { ColorAnimation { duration: Tokens.animInstant } }
                        Behavior on scale { NumberAnimation { duration: 90 } }

                        M3Icon {
                            anchors.centerIn: parent
                            name: lockRoot.unlockSuccess ? "check" : "arrow_right"
                            size: 16
                            color: (lockRoot.password.length > 0 || lockRoot.unlockSuccess)
                                ? Colors.onPrimaryColor
                                : Qt.rgba(245 / 255, 245 / 255, 247 / 255, 0.60)
                        }

                        MouseArea {
                            id: submitMouse
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: lockRoot.submitPassword()
                        }
                    }
                }
            }

            // 3C. Rail Discreto de Energia (canto inferior direito, 2 etapas)
            Rectangle {
                visible: Settings.lockShowPowerRail
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 32
                anchors.bottomMargin: 36

                width: powerRailRow.implicitWidth + 16
                height: 52
                radius: 26
                color: Tokens.islandBg
                border.width: 1
                border.color: lockRoot.confirmPower !== ""
                    ? Colors.withAlpha(Colors.error, 0.55)
                    : Qt.rgba(1, 1, 1, 0.12)
                opacity: lockSurface.appearProgress

                Behavior on width {
                    SpringAnimation {
                        spring: Settings.springStiffness
                        damping: Settings.springDamping
                    }
                }

                RowLayout {
                    id: powerRailRow
                    anchors.centerIn: parent
                    spacing: 4

                    Repeater {
                        model: [
                            { id: "suspend",  label: "Suspender", icon: "sleep" },
                            { id: "reboot",   label: "Reiniciar", icon: "reboot" },
                            { id: "poweroff", label: "Desligar",  icon: "power" }
                        ]

                        Rectangle {
                            required property var modelData
                            readonly property bool armed: lockRoot.confirmPower === modelData.id

                            implicitWidth: armed ? (pItemRow.implicitWidth + 20) : 36
                            implicitHeight: 36
                            radius: 18
                            color: armed
                                ? Colors.withAlpha(Colors.error, 0.24)
                                : (pMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : "transparent")

                            Behavior on color { ColorAnimation { duration: Tokens.animInstant } }

                            RowLayout {
                                id: pItemRow
                                anchors.centerIn: parent
                                spacing: 6

                                M3Icon {
                                    name: modelData.icon
                                    size: 15
                                    color: parent.parent.armed
                                        ? Colors.error
                                        : (pMouse.containsMouse ? Tokens.islandText : Qt.rgba(245 / 255, 245 / 255, 247 / 255, 0.70))
                                }

                                Text {
                                    visible: parent.parent.armed
                                    text: "Confirmar " + modelData.label
                                    color: Colors.error
                                    font.family: Tokens.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                            }

                            MouseArea {
                                id: pMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (lockRoot.confirmPower === modelData.id) {
                                        lockRoot.confirmPower = "";
                                        if (modelData.id === "suspend") System.suspendSession();
                                        else if (modelData.id === "reboot") System.rebootSession();
                                        else if (modelData.id === "poweroff") System.poweroffSession();
                                    } else {
                                        lockRoot.confirmPower = modelData.id;
                                        confirmResetTimer.restart();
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
