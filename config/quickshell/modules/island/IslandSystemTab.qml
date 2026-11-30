import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"
import "../../components"

// Aba "Sistema": Telemetria (CPU/RAM/Temp), Calendário mensal e Captura/Gravação
ColumnLayout {
    id: root

    signal requestClose()

    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth() // 0..11

    readonly property var monthNames: [
        "Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho",
        "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro"
    ]
    readonly property var weekDays: ["D", "S", "T", "Q", "Q", "S", "S"]

    readonly property bool isCurrentMonth: {
        const now = new Date();
        return viewYear === now.getFullYear() && viewMonth === now.getMonth();
    }

    readonly property var calendarCells: {
        const now = new Date();
        const todayY = now.getFullYear();
        const todayM = now.getMonth();
        const todayD = now.getDate();

        const firstDay = new Date(viewYear, viewMonth, 1).getDay();
        const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
        const prevMonthDays = new Date(viewYear, viewMonth, 0).getDate();

        const cells = [];
        for (let i = firstDay - 1; i >= 0; i--) {
            cells.push({ day: prevMonthDays - i, current: false, today: false });
        }
        for (let d = 1; d <= daysInMonth; d++) {
            cells.push({
                day: d,
                current: true,
                today: (viewYear === todayY && viewMonth === todayM && d === todayD)
            });
        }
        let nextDay = 1;
        while (cells.length < 42) {
            cells.push({ day: nextDay++, current: false, today: false });
        }
        return cells;
    }

    function prevMonth() {
        if (viewMonth === 0) {
            viewMonth = 11;
            viewYear -= 1;
        } else {
            viewMonth -= 1;
        }
    }

    function nextMonth() {
        if (viewMonth === 11) {
            viewMonth = 0;
            viewYear += 1;
        } else {
            viewMonth += 1;
        }
    }

    function resetToday() {
        const now = new Date();
        viewYear = now.getFullYear();
        viewMonth = now.getMonth();
    }

    function metricColor(value, warnAt, critAt) {
        if (value >= critAt) return Colors.error;
        if (value >= warnAt) return "#f59e0b";
        return Colors.primary;
    }

    spacing: 14

    // 1. Telemetria do Sistema (CPU, RAM, Temp + Uptime)
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8

        RowLayout {
            Layout.fillWidth: true

            Text {
                text: "Desempenho"
                color: Tokens.islandText
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.typeLabelLarge
                font.weight: Font.DemiBold
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: System.uptimeText !== ""
                text: "Ativo há " + System.uptimeText
                color: Tokens.islandSubtext
                font.family: Tokens.fontMono
                font.pixelSize: 10
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // CPU
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 70
                radius: Tokens.radiusMd
                color: Tokens.islandCardBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.06)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        M3Icon { name: "cpu"; size: 13; color: Tokens.islandSubtext }
                        Text {
                            text: "CPU"
                            color: Tokens.islandSubtext
                            font.family: Tokens.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: System.cpuPercent + "%"
                            color: Tokens.islandText
                            font.family: Tokens.fontMono
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 4
                        radius: Tokens.radiusFull
                        color: Qt.rgba(1, 1, 1, 0.10)

                        Rectangle {
                            width: parent.width * Math.min(1, System.cpuPercent / 100.0)
                            height: parent.height
                            radius: Tokens.radiusFull
                            color: root.metricColor(System.cpuPercent, 75, 90)
                            Behavior on width { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }
                        }
                    }

                    Text {
                        text: System.cpuPercent >= 75 ? "Carga alta" : "Normal"
                        color: Tokens.islandSubtext
                        font.family: Tokens.fontFamily
                        font.pixelSize: 10
                    }
                }
            }

            // RAM
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 70
                radius: Tokens.radiusMd
                color: Tokens.islandCardBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.06)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        M3Icon { name: "ram"; size: 13; color: Tokens.islandSubtext }
                        Text {
                            text: "RAM"
                            color: Tokens.islandSubtext
                            font.family: Tokens.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: System.ramPercent + "%"
                            color: Tokens.islandText
                            font.family: Tokens.fontMono
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 4
                        radius: Tokens.radiusFull
                        color: Qt.rgba(1, 1, 1, 0.10)

                        Rectangle {
                            width: parent.width * Math.min(1, System.ramPercent / 100.0)
                            height: parent.height
                            radius: Tokens.radiusFull
                            color: root.metricColor(System.ramPercent, Math.max(40, Settings.ramAlertThreshold - 15), Settings.ramAlertThreshold)
                            Behavior on width { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }
                        }
                    }

                    Text {
                        text: System.ramUsedGb + " / " + System.ramTotalGb + " GB"
                        color: Tokens.islandSubtext
                        font.family: Tokens.fontMono
                        font.pixelSize: 10
                    }
                }
            }

            // Temperatura
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 70
                radius: Tokens.radiusMd
                color: Tokens.islandCardBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.06)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        M3Icon { name: "temp"; size: 13; color: Tokens.islandSubtext }
                        Text {
                            text: "Temp"
                            color: Tokens.islandSubtext
                            font.family: Tokens.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: System.tempCelsius > 0 ? (System.tempCelsius + "°") : "--"
                            color: Tokens.islandText
                            font.family: Tokens.fontMono
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 4
                        radius: Tokens.radiusFull
                        color: Qt.rgba(1, 1, 1, 0.10)

                        Rectangle {
                            width: parent.width * Math.min(1, Math.max(0, (System.tempCelsius - 25) / 75.0))
                            height: parent.height
                            radius: Tokens.radiusFull
                            color: root.metricColor(System.tempCelsius, Math.max(45, Settings.tempAlertThreshold - 12), Settings.tempAlertThreshold)
                            Behavior on width { NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic } }
                        }
                    }

                    Text {
                        text: System.gpuTempCelsius > 0
                            ? ("GPU " + System.gpuTempCelsius + "°")
                            : (System.tempCelsius >= 80 ? "Quente" : (System.tempCelsius > 0 ? System.tempSource : "Indisponível"))
                        color: Tokens.islandSubtext
                        font.family: System.gpuTempCelsius > 0 ? Tokens.fontMono : Tokens.fontFamily
                        font.pixelSize: 10
                    }
                }
            }
        }
    }

    // Separador sutil
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Qt.rgba(1, 1, 1, 0.08)
    }

    // 2. Calendário Mensal Limpo
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: root.monthNames[root.viewMonth] + " " + root.viewYear
                color: Tokens.islandText
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.typeTitleSmall
                font.weight: Font.DemiBold
            }

            Rectangle {
                visible: !root.isCurrentMonth
                implicitWidth: todayLabel.implicitWidth + 12
                implicitHeight: 20
                radius: Tokens.radiusFull
                color: Colors.withAlpha(Colors.primary, 0.18)

                Text {
                    id: todayLabel
                    anchors.centerIn: parent
                    text: "Hoje"
                    color: Colors.primary
                    font.family: Tokens.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.resetToday()
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: Tokens.radiusFull
                color: Tokens.islandCardBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.06)
                scale: prevMonthMouse.pressed ? 0.90 : 1.0
                Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                M3StateLayer {
                    hovered: prevMonthMouse.containsMouse
                    pressed: prevMonthMouse.pressed
                    stateColor: Tokens.islandText
                }

                M3Icon {
                    anchors.centerIn: parent
                    name: "chevron_left"
                    size: 15
                    color: Tokens.islandText
                }

                MouseArea {
                    id: prevMonthMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.prevMonth()
                }
            }

            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: Tokens.radiusFull
                color: Tokens.islandCardBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.06)
                scale: nextMonthMouse.pressed ? 0.90 : 1.0
                Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                M3StateLayer {
                    hovered: nextMonthMouse.containsMouse
                    pressed: nextMonthMouse.pressed
                    stateColor: Tokens.islandText
                }

                M3Icon {
                    anchors.centerIn: parent
                    name: "chevron_right"
                    size: 15
                    color: Tokens.islandText
                }

                MouseArea {
                    id: nextMonthMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.nextMonth()
                }
            }
        }

        // Cabeçalho dos dias da semana
        GridLayout {
            Layout.fillWidth: true
            columns: 7
            columnSpacing: 2

            Repeater {
                model: root.weekDays
                delegate: Text {
                    required property string modelData
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }
            }
        }

        // Grade dos dias
        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 7
            rowSpacing: 3
            columnSpacing: 2

            Repeater {
                model: root.calendarCells
                delegate: Item {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 26

                    Rectangle {
                        anchors.centerIn: parent
                        width: 26
                        height: 26
                        radius: Tokens.radiusFull
                        color: modelData.today ? Colors.primary : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: String(modelData.day)
                            color: modelData.today
                                ? Colors.onPrimaryColor
                                : (modelData.current ? Tokens.islandText : Qt.rgba(1, 1, 1, 0.24))
                            font.family: Tokens.fontMono
                            font.pixelSize: 11
                            font.weight: modelData.today ? Font.Bold : Font.Medium
                        }
                    }
                }
            }
        }
    }

    // Separador sutil
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Qt.rgba(1, 1, 1, 0.08)
    }

    // 3. Ações rápidas de Captura (Niri) e Gravação de Tela
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: [
                { id: "region", label: "Região", icon: "screenshot" },
                { id: "screen", label: "Tela", icon: "monitor" },
                { id: "window", label: "Janela", icon: "overview" }
            ]

            delegate: Rectangle {
                id: capBtn
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 36
                radius: Tokens.radiusFull
                color: Tokens.islandCardBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.07)
                scale: capMouse.pressed ? 0.95 : 1.0
                Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

                M3StateLayer {
                    hovered: capMouse.containsMouse
                    pressed: capMouse.pressed
                    stateColor: Tokens.islandText
                }

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 5
                    M3Icon { name: capBtn.modelData.icon; size: 13; color: Tokens.islandText }
                    Text {
                        text: capBtn.modelData.label
                        color: Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: Tokens.typeLabelSmall
                        font.weight: Font.Medium
                    }
                }

                MouseArea {
                    id: capMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.requestClose();
                        if (capBtn.modelData.id === "region") Niri.screenshotRegion();
                        else if (capBtn.modelData.id === "screen") Niri.screenshotScreen();
                        else Niri.screenshotWindow();
                    }
                }
            }
        }

        // Botão Gravar / Parar Tela
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 36
            radius: Tokens.radiusFull
            color: Activities.recording ? "#ff453a" : Tokens.islandCardBg
            border.width: Activities.recording ? 0 : 1
            border.color: Qt.rgba(1, 1, 1, 0.07)
            scale: recActionMouse.pressed ? 0.95 : 1.0
            Behavior on color { ColorAnimation { duration: Tokens.animFast } }
            Behavior on scale { NumberAnimation { duration: Tokens.animInstant } }

            M3StateLayer {
                hovered: recActionMouse.containsMouse
                pressed: recActionMouse.pressed
                stateColor: Activities.recording ? "#ffffff" : Tokens.islandText
            }

            RowLayout {
                anchors.centerIn: parent
                spacing: 5
                M3Icon {
                    name: Activities.recording ? "stop" : "record"
                    size: 13
                    color: Activities.recording ? "#ffffff" : "#ff453a"
                }
                Text {
                    text: Activities.recording ? Activities.recordingDurationText : "Gravar"
                    color: Activities.recording ? "#ffffff" : Tokens.islandText
                    font.family: Activities.recording ? Tokens.fontMono : Tokens.fontFamily
                    font.pixelSize: Tokens.typeLabelSmall
                    font.weight: Font.DemiBold
                }
            }

            MouseArea {
                id: recActionMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Activities.toggleRecording()
            }
        }
    }
}
