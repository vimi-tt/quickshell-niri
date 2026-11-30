import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"
import "../../components"

// Banner rico de notificação integrado à Dynamic Island
Item {
    id: root

    property var notification: null
    property int queueExtraCount: 0
    property bool hovered: false
    property bool active: false
    property real cornerRadius: 26

    signal dismissRequested(int notifId)
    signal activateRequested(int notifId)
    signal openCenterRequested()

    readonly property bool isCritical: notification !== null && notification.urgency === "critical"
    readonly property bool isSticky: notification !== null && !!notification.sticky
    readonly property int totalMs: Math.max(1800, (notification && notification.durationMs) ? notification.durationMs : (Settings.notifDurationMs || 5000))
    readonly property int contentHeight: contentCol.implicitHeight + 28 + (progressTrack.visible ? 4 : 0)

    property real remainingMs: totalMs
    property int _lastNotifId: -999999

    onNotificationChanged: {
        const nextId = notification ? notification.id : -999999;
        if (nextId !== _lastNotifId) {
            _lastNotifId = nextId;
            remainingMs = totalMs;
        }
    }

    // Temporizador suave com pausa ao passar o mouse
    Timer {
        id: countdownTimer
        interval: 50
        repeat: true
        running: root.active && root.notification !== null && !root.isSticky && !(Settings.notifPauseOnHover && root.hovered)
        onTriggered: {
            root.remainingMs -= interval;
            if (root.remainingMs <= 0 && root.notification) {
                root.dismissRequested(root.notification.id);
            }
        }
    }

    // Tint sutil para alertas críticos
    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        visible: root.isCritical
        color: Colors.withAlpha(Colors.error, 0.08)
    }

    ColumnLayout {
        id: contentCol
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 13
        anchors.leftMargin: 15
        anchors.rightMargin: 13
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            // Ícone do aplicativo (squircle)
            Rectangle {
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: 1
                implicitWidth: 40
                implicitHeight: 40
                radius: 12
                color: root.isCritical
                    ? Colors.withAlpha(Colors.error, 0.20)
                    : Colors.withAlpha(Colors.primary, 0.16)
                clip: true

                Image {
                    id: appIconImg
                    anchors.fill: parent
                    anchors.margins: 4
                    source: root.notification ? (root.notification.iconSource || "") : ""
                    visible: source !== "" && status === Image.Ready
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    asynchronous: true
                    sourceSize: Qt.size(64, 64)
                }

                M3Icon {
                    anchors.centerIn: parent
                    visible: !appIconImg.visible
                    name: root.isCritical ? "battery_alert" : "bell"
                    size: 18
                    color: root.isCritical ? Colors.error : Colors.primary
                }
            }

            // Conteúdo textual
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                // Linha superior: App + badge crítica + fila + hora
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: root.notification ? (root.notification.appName || "Sistema") : ""
                        color: root.isCritical ? Colors.error : Colors.primary
                        font.family: Tokens.fontFamily
                        font.pixelSize: Math.round(11 * Settings.fontScale)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        Layout.maximumWidth: 160
                    }

                    Rectangle {
                        visible: root.isCritical
                        implicitWidth: critTxt.implicitWidth + 10
                        implicitHeight: 16
                        radius: Tokens.radiusFull
                        color: Colors.withAlpha(Colors.error, 0.22)

                        Text {
                            id: critTxt
                            anchors.centerIn: parent
                            text: "Crítica"
                            color: Colors.error
                            font.family: Tokens.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.Bold
                        }
                    }

                    Rectangle {
                        visible: root.queueExtraCount > 0
                        implicitWidth: qTxt.implicitWidth + 10
                        implicitHeight: 16
                        radius: Tokens.radiusFull
                        color: Qt.rgba(1, 1, 1, 0.10)

                        Text {
                            id: qTxt
                            anchors.centerIn: parent
                            text: "+" + root.queueExtraCount
                            color: Tokens.islandText
                            font.family: Tokens.fontMono
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openCenterRequested()
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: root.notification ? Notifications.relativeTime(root.notification.timestamp, Notifications.clockTick) : ""
                        color: Tokens.islandSubtext
                        font.family: Tokens.fontMono
                        font.pixelSize: 10
                    }
                }

                // Título
                Text {
                    visible: root.notification !== null && (root.notification.summary || "") !== ""
                    text: root.notification ? (root.notification.summary || "") : ""
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: Math.round(13.5 * Settings.fontScale)
                    font.weight: Font.DemiBold
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                // Corpo legível com quebra de linha
                Text {
                    visible: root.notification !== null && (root.notification.body || "") !== ""
                    text: root.notification ? (root.notification.body || "") : ""
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: Math.round(12 * Settings.fontScale)
                    lineHeight: 1.3
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            // Miniatura lateral (quando a notificação traz imagem)
            Rectangle {
                visible: root.notification !== null && (root.notification.imageSource || "") !== "" && thumbImg.status === Image.Ready
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 52
                implicitHeight: 52
                radius: 10
                color: Tokens.islandCardBg
                clip: true

                Image {
                    id: thumbImg
                    anchors.fill: parent
                    source: root.notification ? (root.notification.imageSource || "") : ""
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    asynchronous: true
                    sourceSize: Qt.size(96, 96)
                }
            }

            // Botão fechar discreto no canto superior direito
            Rectangle {
                Layout.alignment: Qt.AlignTop
                implicitWidth: 24
                implicitHeight: 24
                radius: Tokens.radiusFull
                color: closeMouse.containsMouse
                    ? Qt.rgba(1, 1, 1, 0.16)
                    : Qt.rgba(1, 1, 1, 0.06)

                M3Icon {
                    anchors.centerIn: parent
                    name: "close"
                    size: 11
                    color: Tokens.islandText
                }

                MouseArea {
                    id: closeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.notification) root.dismissRequested(root.notification.id);
                    }
                }
            }
        }

        // Botões de ação (freedesktop actions)
        Flow {
            visible: root.notification !== null && (root.notification.actions || []).length > 0
            Layout.fillWidth: true
            Layout.leftMargin: 52
            spacing: 6

            Repeater {
                model: root.notification ? (root.notification.actions || []) : []

                Rectangle {
                    id: actBtn
                    required property var modelData
                    required property int index

                    width: Math.min(165, actTxt.implicitWidth + 22)
                    height: 28
                    radius: 10
                    color: index === 0
                        ? (root.isCritical ? Colors.withAlpha(Colors.error, 0.24) : Colors.primaryContainer)
                        : Tokens.islandCardAltBg
                    border.width: index === 0 ? 0 : 1
                    border.color: Qt.rgba(1, 1, 1, 0.08)

                    M3StateLayer {
                        hovered: actMouse.containsMouse
                        pressed: actMouse.pressed
                        stateColor: actBtn.index === 0 ? Colors.onPrimaryContainerColor : Tokens.islandText
                    }

                    Text {
                        id: actTxt
                        anchors.centerIn: parent
                        width: parent.width - 14
                        horizontalAlignment: Text.AlignHCenter
                        text: actBtn.modelData.text
                        color: actBtn.index === 0
                            ? (root.isCritical ? Colors.error : Colors.onPrimaryContainerColor)
                            : Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        id: actMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.notification) {
                                Notifications.invokeAction(root.notification.id, actBtn.modelData.identifier);
                            }
                        }
                    }
                }
            }
        }
    }

    // Barra sutil de progresso acompanhando o contorno arredondado inferior da ilha
    Canvas {
        id: progressTrack
        visible: root.notification !== null && !root.isSticky
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.max(8, Math.ceil(root.cornerRadius) + 2)
        antialiasing: true

        readonly property real progress: Math.max(0, Math.min(1, root.remainingMs / root.totalMs))
        readonly property color trackColor: Qt.rgba(1, 1, 1, 0.07)
        readonly property color fillColor: root.hovered
            ? Colors.withAlpha(Colors.primary, 0.35)
            : (root.isCritical ? Colors.error : Colors.primary)
        readonly property real radiusValue: root.cornerRadius

        onProgressChanged: requestPaint()
        onFillColorChanged: requestPaint()
        onRadiusValueChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (width <= 0 || height <= 0) return;

            const strokeW = 2.5;
            const borderInset = Settings.effectiveBorderOpacity > 0.005 ? 1.0 : 0.0;
            const inset = borderInset + strokeW / 2.0 + 0.5;
            const R = Math.max(inset + 1, Math.min(radiusValue, width / 2.0, root.height / 2.0));
            const r = Math.max(1, R - inset);
            const alpha = Math.PI / 3.0; // 60° de curva em cada canto inferior

            const cxL = R;
            const cxR = width - R;
            const cy = height - R;
            const yBot = height - inset;

            const arcLen = r * alpha;
            const straightLen = Math.max(0, cxR - cxL);
            const totalLen = arcLen * 2.0 + straightLen;
            if (totalLen <= 0) return;

            const drawSegment = function(len, strokeColor) {
                if (len <= 0) return;
                ctx.beginPath();
                ctx.lineWidth = strokeW;
                ctx.lineCap = "round";
                ctx.lineJoin = "round";
                ctx.strokeStyle = strokeColor;

                const d1 = Math.min(len, arcLen);
                const startL = Math.PI / 2.0 + alpha;
                const endL = startL - (d1 / r);
                ctx.arc(cxL, cy, r, startL, endL, true);

                if (len > arcLen) {
                    const d2 = Math.min(len - arcLen, straightLen);
                    ctx.lineTo(cxL + d2, yBot);
                }

                if (len > arcLen + straightLen) {
                    const d3 = Math.min(len - arcLen - straightLen, arcLen);
                    const endR = Math.PI / 2.0 - (d3 / r);
                    ctx.arc(cxR, cy, r, Math.PI / 2.0, endR, true);
                }

                ctx.stroke();
            };

            drawSegment(totalLen, trackColor);
            drawSegment(totalLen * progress, fillColor);
        }
    }
}
