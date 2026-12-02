import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"
import "../../components"

Item {
    id: root

    property var activePlayer: null
    property bool isPlaying: false
    property string liveKind: "none" // "recording" | "download" | "media" | "none"
    property string clockText: ""

    TextMetrics {
        id: mediaTitleMetrics
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.typeLabelSmall
        font.weight: Font.Medium
        text: root.activePlayer ? (root.activePlayer.trackTitle || "Tocando") : ""
    }

    readonly property int contentImplicitWidth: {
        if (liveKind === "recording") return Math.ceil(recRow.implicitWidth);
        if (liveKind === "download") return Math.ceil(dlRow.implicitWidth);
        if (liveKind === "timer") return Math.ceil(timerRow.implicitWidth);
        if (liveKind === "media") return Math.ceil(22 + 8 + mediaTitleMetrics.advanceWidth + 8 + 22 + 20);
        return Math.ceil(idleRow.implicitWidth);
    }

    // 1. Idle ultra-minimalista (apenas relógio + indicadores pontuais)
    RowLayout {
        id: idleRow
        anchors.centerIn: parent
        spacing: 7
        visible: root.liveKind === "none"

        Rectangle {
            visible: Audio.muted
            implicitWidth: 6
            implicitHeight: 6
            radius: Tokens.radiusFull
            color: Colors.error
        }

        M3Icon {
            visible: Notifications.dnd
            name: "bell_off"
            size: 11
            color: Tokens.islandSubtext
        }

        Text {
            text: root.clockText
            color: Tokens.islandText
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.typeLabelLarge
            font.weight: Font.DemiBold
        }

        Rectangle {
            visible: System.caffeineEnabled
            implicitWidth: 6
            implicitHeight: 6
            radius: Tokens.radiusFull
            color: "#f59e0b"
        }

        Rectangle {
            visible: Notifications.count > 0 && !Notifications.dnd
            implicitWidth: 6
            implicitHeight: 6
            radius: Tokens.radiusFull
            color: Colors.primary
        }
    }

    // 2. Live: Gravação de tela (ponto pulsante + cronômetro + relógio)
    RowLayout {
        id: recRow
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Tokens.spaceMd
        anchors.rightMargin: Tokens.spaceMd
        spacing: Tokens.spaceSm
        visible: root.liveKind === "recording"

        Rectangle {
            implicitWidth: 9
            implicitHeight: 9
            radius: Tokens.radiusFull
            color: "#ff453a"

            SequentialAnimation on opacity {
                running: recRow.visible
                loops: Animation.Infinite
                NumberAnimation { from: 1.0; to: 0.25; duration: 750; easing.type: Easing.InOutSine }
                NumberAnimation { from: 0.25; to: 1.0; duration: 750; easing.type: Easing.InOutSine }
            }
        }

        Text {
            text: "REC"
            color: "#ff453a"
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.typeLabelSmall
            font.weight: Font.Bold
        }

        Text {
            text: Activities.recordingDurationText
            color: Tokens.islandText
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.typeLabelMedium
            font.weight: Font.DemiBold
        }

        Item { Layout.fillWidth: true }

        Text {
            text: root.clockText
            color: Tokens.islandSubtext
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.typeLabelMedium
            font.weight: Font.Medium
        }
    }

    // 3. Live: Download ativo
    RowLayout {
        id: dlRow
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Tokens.spaceMd
        anchors.rightMargin: Tokens.spaceMd
        spacing: Tokens.spaceSm
        visible: root.liveKind === "download"

        Rectangle {
            implicitWidth: 22
            implicitHeight: 22
            radius: Tokens.radiusFull
            color: Colors.withAlpha(Colors.primary, 0.2)

            M3Icon {
                anchors.centerIn: parent
                name: "download"
                size: 13
                color: Colors.primary
            }
        }

        Text {
            text: Activities.downloadName
            color: Tokens.islandText
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.typeLabelSmall
            font.weight: Font.Medium
            elide: Text.ElideMiddle
            Layout.fillWidth: true
        }

        Text {
            text: Activities.downloadSpeedText
            color: Colors.primary
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.typeLabelSmall
            font.weight: Font.DemiBold
        }
    }

    // 3b. Live: Timer / Pomodoro ativo
    RowLayout {
        id: timerRow
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Tokens.spaceMd
        anchors.rightMargin: Tokens.spaceMd
        spacing: Tokens.spaceSm
        visible: root.liveKind === "timer"

        Rectangle {
            implicitWidth: 8
            implicitHeight: 8
            radius: Tokens.radiusFull
            color: Timers.running ? "#f59e0b" : Tokens.islandSubtext
        }

        Text {
            text: Timers.label
            color: Tokens.islandSubtext
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.typeLabelSmall
            font.weight: Font.Medium
            elide: Text.ElideRight
            Layout.fillWidth: true
        }

        Text {
            text: Timers.remainingText
            color: Timers.running ? "#f59e0b" : Tokens.islandText
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.typeLabelMedium
            font.weight: Font.Bold
        }
    }

    // 4. Live: Mídia tocando (Capa 22px + Título + Mini Cava)
    RowLayout {
        id: mediaRow
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 8
        anchors.rightMargin: Tokens.spaceMd
        spacing: Tokens.spaceSm
        visible: root.liveKind === "media"

        Rectangle {
            implicitWidth: 22
            implicitHeight: 22
            radius: 6
            color: Tokens.islandCardAltBg
            clip: true

            M3Icon {
                anchors.centerIn: parent
                visible: miniArt.status !== Image.Ready
                name: "music"
                size: 12
                color: Colors.primary
            }

            Image {
                id: miniArt
                anchors.fill: parent
                source: root.activePlayer && root.activePlayer.trackArtUrl ? root.activePlayer.trackArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
            }
        }

        Text {
            text: root.activePlayer ? (root.activePlayer.trackTitle || "Tocando") : ""
            color: Tokens.islandText
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.typeLabelSmall
            font.weight: Font.Medium
            elide: Text.ElideRight
            Layout.fillWidth: true
        }

        Item {
            Layout.preferredWidth: 21
            Layout.preferredHeight: 16
            Layout.alignment: Qt.AlignVCenter

            Repeater {
                model: 5
                delegate: Rectangle {
                    required property int index
                    x: index * 4.5
                    width: 2.5
                    height: 4 + (Cava.bars[index * 2] || 0.12) * 12
                    y: (16 - height) * 0.5
                    radius: Tokens.radiusFull
                    color: Colors.primary
                    Behavior on height { NumberAnimation { duration: 75 } }
                }
            }
        }
    }
}
