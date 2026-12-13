import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../../components"

// Overlay dedicado para cartões flutuantes de notificação (Material 3 / Operate)
PanelWindow {
    id: notifWindow

    readonly property bool enabledByStyle: Settings.notifBannerEnabled
        && (Settings.notifStyle === "cards" || Settings.notifStyle === "both")
    readonly property bool enabledOnScreen: Displays.shouldShowNotif(screen ? screen.name : "")
    readonly property var activePopups: (enabledByStyle && enabledOnScreen) ? Notifications.popups : []

    readonly property bool isTop: !Settings.notifPosition.startsWith("bottom")
    readonly property bool isLeft: Settings.notifPosition.endsWith("left")
    readonly property bool isCenter: Settings.notifPosition.endsWith("center")

    visible: activePopups.length > 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusiveZone: 0
    color: "transparent"
    focusable: false
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Máscara de entrada restrita apenas à pilha de cartões visíveis
    mask: Region {
        item: stackWrapper
    }

    Item {
        id: stackWrapper
        width: 368
        height: Math.min(parent.height - 96, stackCol.implicitHeight)

        anchors.top: notifWindow.isTop ? parent.top : undefined
        anchors.bottom: notifWindow.isTop ? undefined : parent.bottom
        anchors.left: notifWindow.isLeft ? parent.left : undefined
        anchors.right: (!notifWindow.isLeft && !notifWindow.isCenter) ? parent.right : undefined
        anchors.horizontalCenter: notifWindow.isCenter ? parent.horizontalCenter : undefined

        anchors.topMargin: notifWindow.isCenter ? (Settings.islandTopMargin + 54) : 16
        anchors.bottomMargin: 82
        anchors.leftMargin: 16
        anchors.rightMargin: 16

        Column {
            id: stackCol
            width: parent.width
            spacing: 10

            move: Transition {
                NumberAnimation { properties: "y"; duration: Tokens.animFast; easing.type: Easing.OutCubic }
            }

            Repeater {
                model: notifWindow.activePopups

                delegate: Item {
                    id: cardHost
                    required property var modelData
                    required property int index

                    readonly property bool isCritical: modelData.urgency === "critical"
                    readonly property bool isLow: modelData.urgency === "low"
                    readonly property bool isSticky: !!modelData.sticky
                    readonly property int totalMs: Math.max(1500, modelData.durationMs || 5000)

                    property real remainingMs: totalMs
                    property bool hovered: cardHover.hovered
                    property real enterProgress: 0.0

                    width: stackCol.width
                    height: cardRect.implicitHeight

                    Component.onCompleted: enterProgress = 1.0
                    Behavior on enterProgress {
                        NumberAnimation { duration: 210; easing.type: Easing.OutCubic }
                    }

                    // Temporizador com suporte a pausa no hover e barra de progresso suave
                    Timer {
                        id: countdownTimer
                        interval: 50
                        repeat: true
                        running: !cardHost.isSticky && !(Settings.notifPauseOnHover && cardHost.hovered)
                        onTriggered: {
                            cardHost.remainingMs -= interval;
                            if (cardHost.remainingMs <= 0) {
                                Notifications.dismissPopup(cardHost.modelData.id);
                            }
                        }
                    }

                    Rectangle {
                        id: cardRect
                        width: parent.width
                        implicitHeight: cardContent.implicitHeight + 24 + (progressTrack.visible ? 4 : 0)
                        radius: Math.round(Tokens.radiusLg * Settings.cornerRadiusScale)
                        color: Colors.withAlpha(Tokens.islandBg, Math.min(0.98, Settings.surfaceOpacity + 0.02))
                        border.width: 1
                        border.color: cardHost.isCritical
                            ? Colors.withAlpha(Colors.error, 0.58)
                            : (cardHost.hovered
                                ? Colors.withAlpha(Colors.primary, 0.36)
                                : Qt.rgba(1, 1, 1, Math.max(0.10, Settings.effectiveBorderOpacity)))
                        clip: true

                        opacity: cardHost.enterProgress
                        y: (1.0 - cardHost.enterProgress) * (notifWindow.isTop ? -12 : 12)
                        scale: 0.96 + 0.04 * cardHost.enterProgress

                        Behavior on border.color { ColorAnimation { duration: Tokens.animInstant } }

                        // Tint sutil de fundo para notificações críticas
                        Rectangle {
                            anchors.fill: parent
                            visible: cardHost.isCritical
                            color: Colors.withAlpha(Colors.error, 0.07)
                        }

                        HoverHandler {
                            id: cardHover
                        }

                        // Clique esquerdo ativa/foca app; clique direito dispensa popup
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    Notifications.dismissPopup(cardHost.modelData.id);
                                } else {
                                    Notifications.activate(cardHost.modelData.id);
                                }
                            }
                        }

                        ColumnLayout {
                            id: cardContent
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.topMargin: 12
                            anchors.leftMargin: 14
                            anchors.rightMargin: 12
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 11

                                // Ícone do app ou avatar
                                Rectangle {
                                    Layout.alignment: Qt.AlignTop
                                    Layout.topMargin: 1
                                    implicitWidth: 36
                                    implicitHeight: 36
                                    radius: 10
                                    color: cardHost.isCritical
                                        ? Colors.withAlpha(Colors.error, 0.18)
                                        : Colors.withAlpha(Colors.primary, 0.14)
                                    clip: true

                                    Image {
                                        id: appIconImg
                                        anchors.fill: parent
                                        anchors.margins: 4
                                        source: cardHost.modelData.iconSource || ""
                                        visible: source !== "" && status === Image.Ready
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        asynchronous: true
                                        sourceSize: Qt.size(64, 64)
                                    }

                                    M3Icon {
                                        anchors.centerIn: parent
                                        visible: !appIconImg.visible
                                        name: cardHost.isCritical ? "battery_alert" : "bell"
                                        size: 17
                                        color: cardHost.isCritical ? Colors.error : Colors.primary
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3

                                    // Cabeçalho: Nome do app + badge crítica + hora + fechar
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Text {
                                            text: cardHost.modelData.appName || "Sistema"
                                            color: cardHost.isCritical ? Colors.error : Colors.primary
                                            font.family: Tokens.fontFamily
                                            font.pixelSize: Math.round(11 * Settings.fontScale)
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                            Layout.maximumWidth: 150
                                        }

                                        Rectangle {
                                            visible: cardHost.isCritical
                                            implicitWidth: critLbl.implicitWidth + 10
                                            implicitHeight: 16
                                            radius: Tokens.radiusFull
                                            color: Colors.withAlpha(Colors.error, 0.20)

                                            Text {
                                                id: critLbl
                                                anchors.centerIn: parent
                                                text: "Crítica"
                                                color: Colors.error
                                                font.family: Tokens.fontFamily
                                                font.pixelSize: 9
                                                font.weight: Font.Bold
                                            }
                                        }

                                        Item { Layout.fillWidth: true }

                                        Text {
                                            text: Notifications.relativeTime(cardHost.modelData.timestamp, Notifications.clockTick)
                                            color: Tokens.islandSubtext
                                            font.family: Tokens.fontMono
                                            font.pixelSize: 10
                                        }

                                        // Botão fechar popup
                                        Rectangle {
                                            implicitWidth: 22
                                            implicitHeight: 22
                                            radius: Tokens.radiusFull
                                            color: closeMouse.containsMouse
                                                ? Qt.rgba(1, 1, 1, 0.14)
                                                : Qt.rgba(1, 1, 1, 0.05)
                                            opacity: (cardHost.hovered || cardHost.isCritical) ? 1.0 : 0.55
                                            Behavior on opacity { NumberAnimation { duration: Tokens.animInstant } }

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
                                                onClicked: Notifications.dismissPopup(cardHost.modelData.id)
                                            }
                                        }
                                    }

                                    // Título / Summary
                                    Text {
                                        visible: (cardHost.modelData.summary || "") !== ""
                                        text: cardHost.modelData.summary || ""
                                        color: Tokens.islandText
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: Math.round(13 * Settings.fontScale)
                                        font.weight: Font.DemiBold
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    // Corpo da mensagem
                                    Text {
                                        visible: (cardHost.modelData.body || "") !== ""
                                        text: cardHost.modelData.body || ""
                                        color: Tokens.islandSubtext
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: Math.round(12 * Settings.fontScale)
                                        lineHeight: 1.28
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 4
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }
                            }

                            // Prévia de imagem (quando a notificação traz screenshot, capa ou foto)
                            Rectangle {
                                visible: (cardHost.modelData.imageSource || "") !== "" && notifImg.status === Image.Ready
                                Layout.fillWidth: true
                                implicitHeight: 112
                                radius: 10
                                color: Tokens.islandCardBg
                                clip: true

                                Image {
                                    id: notifImg
                                    anchors.fill: parent
                                    source: cardHost.modelData.imageSource || ""
                                    fillMode: Image.PreserveAspectCrop
                                    smooth: true
                                    asynchronous: true
                                    sourceSize: Qt.size(340, 140)
                                }
                            }

                            // Botões de ação da notificação (freedesktop actions)
                            Flow {
                                visible: (cardHost.modelData.actions || []).length > 0
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: cardHost.modelData.actions || []

                                    Rectangle {
                                        id: actBtn
                                        required property var modelData
                                        required property int index

                                        width: Math.min(160, actTxt.implicitWidth + 22)
                                        height: 28
                                        radius: 8
                                        color: index === 0
                                            ? (cardHost.isCritical ? Colors.withAlpha(Colors.error, 0.24) : Colors.primaryContainer)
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
                                                ? (cardHost.isCritical ? Colors.error : Colors.onPrimaryContainerColor)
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
                                            onClicked: Notifications.invokeAction(cardHost.modelData.id, actBtn.modelData.identifier)
                                        }
                                    }
                                }
                            }
                        }

                        // Barra sutil de progresso de auto-dispensa (pausa no hover)
                        Rectangle {
                            id: progressTrack
                            visible: !cardHost.isSticky
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 2.5
                            color: Qt.rgba(1, 1, 1, 0.05)

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: parent.width * Math.max(0, Math.min(1, cardHost.remainingMs / cardHost.totalMs))
                                color: cardHost.hovered
                                    ? Colors.withAlpha(Colors.primary, 0.35)
                                    : (cardHost.isCritical ? Colors.error : Colors.primary)
                            }
                        }
                    }
                }
            }
        }
    }
}
