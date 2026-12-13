import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../../components"

// Tela de Configurações completa inspirada no Noctalia Shell v5.6
PanelWindow {
    id: settingsWin

    property bool active: false
    signal requestClose()
    signal openWallpaper()
    signal requestLock()

    property int currentSection: 0
    readonly property string currentSectionId: (sections[currentSection] && sections[currentSection].id) ? sections[currentSection].id : "island"
    property bool confirmReset: false

    readonly property var sections: [
        { id: "island",        label: "Ilha Dinâmica",    icon: "island",      subtitle: "Física spring, relógio, largura do painel e hover" },
        { id: "dock",          label: "Dock",             icon: "dock",        subtitle: "Auto-hide, magnificação Dhruva, previews e módulos" },
        { id: "monitors",      label: "Monitores",        icon: "monitor",     subtitle: "Multi-monitor, resolução, escala, posição e modo tampa fechada" },
        { id: "appearance",    label: "Aparência & Tema", icon: "palette",     subtitle: "Wallpaper, Matugen ao vivo, opacidade e contraste" },
        { id: "launcher",      label: "Launcher & Clip",  icon: "search",      subtitle: "Largura do Spotlight, calculadora e histórico cliphist" },
        { id: "lockscreen",    label: "Tela de Bloqueio", icon: "lock",        subtitle: "Vinheta do fundo, mídia, rail de energia e relógio" },
        { id: "audio",         label: "Áudio & Tela",     icon: "volume_high", subtitle: "Overdrive de volume, passo do scroll e Luz Noturna" },
        { id: "notifications", label: "Notif & OSD",      icon: "bell",        subtitle: "Cartões flutuantes, posição, DND, OSDs e alertas" },
        { id: "monitor",       label: "Monitoramento",    icon: "cpu",         subtitle: "Intervalo de coleta e limiares de alerta CPU/RAM/Temp" },
        { id: "system",        label: "Sistema & IPC",    icon: "sliders",     subtitle: "Atalhos do Niri e comandos IPC disponíveis" }
    ]

    Timer {
        id: resetConfirmTimer
        interval: 3500
        onTriggered: settingsWin.confirmReset = false
    }

    property real openProgress: active ? 1.0 : 0.0
    Behavior on openProgress {
        NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutQuint }
    }

    visible: active || openProgress > 0.01
    focusable: true
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusiveZone: 0
    color: "transparent"

    onActiveChanged: {
        if (active) {
            confirmReset = false;
            Displays.refresh();
            keyCatcher.forceActiveFocus();
        }
    }

    onCurrentSectionChanged: {
        if (currentSectionId === "monitors") {
            Displays.refresh();
        }
    }

    Item {
        id: keyCatcher
        focus: settingsWin.active
        Keys.onEscapePressed: settingsWin.requestClose()
    }

    // Scrim
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.56 * settingsWin.openProgress)

        MouseArea {
            anchors.fill: parent
            enabled: settingsWin.active
            onClicked: settingsWin.requestClose()
        }
    }

    // Modal principal
    Rectangle {
        id: modal
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (1.0 - settingsWin.openProgress) * 16

        width: Math.min(840, parent.width - 48)
        height: Math.min(600, parent.height - 64)
        radius: Tokens.radiusXl
        color: Tokens.islandBg
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, Settings.effectiveBorderOpacity)
        clip: true
        opacity: settingsWin.openProgress
        scale: 0.96 + 0.04 * settingsWin.openProgress

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // =================================================================
            // SIDEBAR ESQUERDA (estilo Noctalia)
            // =================================================================
            Rectangle {
                Layout.fillHeight: true
                implicitWidth: 214
                color: Qt.rgba(1, 1, 1, 0.025)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    // Cabeçalho
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                        Layout.bottomMargin: 4
                        spacing: 10

                        Rectangle {
                            implicitWidth: 32
                            implicitHeight: 32
                            radius: 10
                            color: Colors.withAlpha(Colors.primary, 0.16)

                            M3Icon {
                                anchors.centerIn: parent
                                name: "settings"
                                size: 16
                                color: Colors.primary
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                text: "Configurações"
                                color: Tokens.islandText
                                font.family: Tokens.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }

                            Text {
                                text: "Quickshell • Niri"
                                color: Tokens.islandSubtext
                                font.family: Tokens.fontMono
                                font.pixelSize: 10
                            }
                        }
                    }

                    // Lista de categorias
                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 3
                        model: settingsWin.sections
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            id: navItem
                            required property var modelData
                            required property int index
                            readonly property bool selected: settingsWin.currentSection === index

                            width: ListView.view ? ListView.view.width : 0
                            height: 36
                            radius: 10
                            color: selected ? Colors.withAlpha(Colors.primary, 0.16) : "transparent"
                            border.width: selected ? 1 : 0
                            border.color: selected ? Colors.withAlpha(Colors.primary, 0.36) : "transparent"

                            Behavior on color { ColorAnimation { duration: Tokens.animInstant } }

                            M3StateLayer {
                                hovered: navMouse.containsMouse && !navItem.selected
                                pressed: navMouse.pressed
                                stateColor: Tokens.islandText
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                M3Icon {
                                    name: navItem.modelData.icon
                                    size: 15
                                    color: navItem.selected ? Colors.primary : Tokens.islandSubtext
                                }

                                Text {
                                    text: navItem.modelData.label
                                    color: navItem.selected ? Tokens.islandText : Tokens.islandSubtext
                                    font.family: Tokens.fontFamily
                                    font.pixelSize: 12
                                    font.weight: navItem.selected ? Font.DemiBold : Font.Medium
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            MouseArea {
                                id: navMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    settingsWin.currentSection = navItem.index;
                                    contentFlick.contentY = 0;
                                }
                            }
                        }
                    }

                    // Botão Restaurar Padrões (2 etapas)
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 34
                        radius: 10
                        color: settingsWin.confirmReset
                            ? Colors.withAlpha(Colors.error, 0.22)
                            : Tokens.islandCardBg
                        border.width: 1
                        border.color: settingsWin.confirmReset
                            ? Colors.withAlpha(Colors.error, 0.55)
                            : Qt.rgba(1, 1, 1, 0.07)

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6

                            M3Icon {
                                name: "refresh"
                                size: 13
                                color: settingsWin.confirmReset ? Colors.error : Tokens.islandSubtext
                            }

                            Text {
                                text: settingsWin.confirmReset ? "Confirmar reset?" : "Restaurar padrões"
                                color: settingsWin.confirmReset ? Colors.error : Tokens.islandSubtext
                                font.family: Tokens.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (settingsWin.confirmReset) {
                                    Settings.resetDefaults();
                                    settingsWin.confirmReset = false;
                                } else {
                                    settingsWin.confirmReset = true;
                                    resetConfirmTimer.restart();
                                }
                            }
                        }
                    }
                }
            }

            // Divisor vertical
            Rectangle {
                Layout.fillHeight: true
                implicitWidth: 1
                color: Qt.rgba(1, 1, 1, 0.08)
            }

            // =================================================================
            // PAINEL DIREITO ROLÁVEL
            // =================================================================
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Cabeçalho da seção atual
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 64
                    color: "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 22
                        anchors.rightMargin: 18
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: settingsWin.sections[settingsWin.currentSection].label
                                color: Tokens.islandText
                                font.family: Tokens.fontFamily
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                            }

                            Text {
                                text: settingsWin.sections[settingsWin.currentSection].subtitle
                                color: Tokens.islandSubtext
                                font.family: Tokens.fontFamily
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Rectangle {
                            implicitWidth: 32
                            implicitHeight: 32
                            radius: 10
                            color: Tokens.islandCardBg
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.08)

                            M3StateLayer {
                                hovered: closeBtnM.containsMouse
                                pressed: closeBtnM.pressed
                                stateColor: Tokens.islandText
                            }

                            M3Icon {
                                anchors.centerIn: parent
                                name: "close"
                                size: 14
                                color: Tokens.islandSubtext
                            }

                            MouseArea {
                                id: closeBtnM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: settingsWin.requestClose()
                            }
                        }
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 1
                        color: Qt.rgba(1, 1, 1, 0.06)
                    }
                }

                Flickable {
                    id: contentFlick
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: sectionsCol.implicitHeight + 40
                    boundsBehavior: Flickable.StopAtBounds

                    // Indicador discreto de rolagem na borda direita
                    Rectangle {
                        parent: contentFlick
                        visible: contentFlick.contentHeight > contentFlick.height + 4
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        width: 4
                        radius: 2
                        color: Qt.rgba(1, 1, 1, 0.22)
                        height: Math.max(28, (contentFlick.height / Math.max(1, contentFlick.contentHeight)) * contentFlick.height)
                        y: (contentFlick.contentY / Math.max(1, contentFlick.contentHeight - contentFlick.height)) * (contentFlick.height - height)
                        z: 10
                    }

                    ColumnLayout {
                        id: sectionsCol
                        x: 22
                        y: 16
                        width: Math.max(200, contentFlick.width - 44)
                        spacing: 8

                        // -----------------------------------------------------
                        // 0. ILHA DINÂMICA
                        // -----------------------------------------------------
                        ColumnLayout {
                            visible: settingsWin.currentSectionId === "island"
                            Layout.fillWidth: true
                            spacing: 4

                            SettingSwitchRow {
                                title: "Ativar Ilha Dinâmica"
                                description: "Mantém a pílula superior ativa como barra principal do sistema"
                                checked: Settings.islandEnabled
                                onToggled: v => { Settings.islandEnabled = v; Settings.save(); }
                            }

                            // Seletor de modo de ocultação da Ilha (Fixa | Inteligente | Ocultar)
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 4
                                Layout.bottomMargin: 4
                                spacing: 12

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        text: "Modo de visibilidade (Auto-hide)"
                                        color: Tokens.islandText
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: Tokens.typeBodyMedium
                                        font.weight: Font.Medium
                                    }

                                    Text {
                                        text: {
                                            if (Settings.islandHideMode === "always") return "A ilha permanece sempre visível no topo da tela";
                                            if (Settings.islandHideMode === "autohide") return "Oculta sempre e revela ao encostar o cursor na borda superior";
                                            return "Inteligente: oculta apenas quando há janela tiled no monitor ativo";
                                        }
                                        color: Tokens.islandSubtext
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: Tokens.typeLabelSmall
                                    }
                                }

                                Rectangle {
                                    implicitWidth: islandModeRow.implicitWidth + 6
                                    implicitHeight: 32
                                    radius: Tokens.radiusFull
                                    color: Tokens.islandCardBg
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.07)

                                    RowLayout {
                                        id: islandModeRow
                                        anchors.centerIn: parent
                                        spacing: 2

                                        Repeater {
                                            model: [
                                                { id: "always",   label: "Fixa" },
                                                { id: "smart",    label: "Inteligente" },
                                                { id: "autohide", label: "Ocultar" }
                                            ]

                                            delegate: Rectangle {
                                                id: imBtn
                                                required property var modelData
                                                readonly property bool active: Settings.islandHideMode === modelData.id
                                                implicitWidth: imTxt.implicitWidth + 14
                                                implicitHeight: 26
                                                radius: Tokens.radiusFull
                                                color: active ? Colors.primaryContainer : "transparent"

                                                Text {
                                                    id: imTxt
                                                    anchors.centerIn: parent
                                                    text: imBtn.modelData.label
                                                    color: imBtn.active ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                                                    font.family: Tokens.fontFamily
                                                    font.pixelSize: 11
                                                    font.weight: imBtn.active ? Font.DemiBold : Font.Medium
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Settings.islandHideMode = imBtn.modelData.id;
                                                        Settings.islandAutoHide = (imBtn.modelData.id !== "always");
                                                        Settings.save();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            SettingSwitchRow {
                                title: "Ocultar em jogos e tela cheia"
                                description: "Suprime a ilha e a dock (e seus gatilhos de borda) durante jogos ou apps em tela cheia"
                                checked: Settings.hideInFullscreenOrGames
                                onToggled: v => { Settings.hideInFullscreenOrGames = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Expandir no hover"
                                description: "Mostra workspaces, tray, mídia ou downloads ao passar o cursor"
                                checked: Settings.islandHoverExpand
                                onToggled: v => { Settings.islandHoverExpand = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Controlar volume com scroll"
                                description: "Usa a roda do mouse sobre a ilha para ajustar o volume"
                                checked: Settings.islandScrollVolume
                                onToggled: v => { Settings.islandScrollVolume = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Exibir segundos no relógio"
                                description: "Mostra HH:mm:ss na pílula compacta"
                                checked: Settings.islandShowClockSeconds
                                onToggled: v => { Settings.islandShowClockSeconds = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Relógio em formato 12 horas"
                                description: "Alterna entre 24h (16:30) e 12h (04:30 PM) na ilha e lockscreen"
                                checked: Settings.use12HourClock
                                onToggled: v => { Settings.use12HourClock = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Ícones da Bandeja (Tray) no hover"
                                description: "Mostra aplicativos da bandeja do sistema ao passar o mouse"
                                checked: Settings.showTrayInHover
                                onToggled: v => { Settings.showTrayInHover = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Visualizador de áudio (Cava)"
                                description: "Mostra espectro animado na ilha enquanto há mídia tocando"
                                checked: Settings.showCava
                                onToggled: v => { Settings.showCava = v; Settings.save(); }
                            }

                            SettingSliderRow {
                                title: "Margem superior"
                                description: "Distância entre o topo da tela e a Dynamic Island"
                                value: Settings.islandTopMargin
                                minValue: 0
                                maxValue: 24
                                stepSize: 1
                                suffix: " px"
                                onValueEdited: v => { Settings.islandTopMargin = Math.round(v); Settings.save(); }
                            }

                            SettingSliderRow {
                                title: "Largura do painel expandido"
                                description: "Largura do Centro de Controle ao abrir a ilha"
                                value: Settings.islandExpandedWidth
                                minValue: 420
                                maxValue: 560
                                stepSize: 8
                                suffix: " px"
                                onValueEdited: v => { Settings.islandExpandedWidth = Math.round(v); Settings.save(); }
                            }

                            // Seletor de física Spring
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 6
                                spacing: 12

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        text: "Física de animação (Spring)"
                                        color: Tokens.islandText
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: Tokens.typeBodyMedium
                                        font.weight: Font.Medium
                                    }

                                    Text {
                                        text: "Define a elasticidade das transições da ilha"
                                        color: Tokens.islandSubtext
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: Tokens.typeLabelSmall
                                    }
                                }

                                Rectangle {
                                    implicitWidth: spRow.implicitWidth + 6
                                    implicitHeight: 32
                                    radius: Tokens.radiusFull
                                    color: Tokens.islandCardBg
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.07)

                                    RowLayout {
                                        id: spRow
                                        anchors.centerIn: parent
                                        spacing: 2

                                        Repeater {
                                            model: [
                                                { id: "snappy", label: "Ágil" },
                                                { id: "ios",    label: "iOS" },
                                                { id: "gentle", label: "Suave" }
                                            ]

                                            delegate: Rectangle {
                                                id: spBtn
                                                required property var modelData
                                                readonly property bool active: Settings.islandSpringPreset === modelData.id
                                                implicitWidth: spTxt.implicitWidth + 16
                                                implicitHeight: 26
                                                radius: Tokens.radiusFull
                                                color: active ? Colors.primaryContainer : "transparent"

                                                Text {
                                                    id: spTxt
                                                    anchors.centerIn: parent
                                                    text: spBtn.modelData.label
                                                    color: spBtn.active ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                                                    font.family: Tokens.fontFamily
                                                    font.pixelSize: 11
                                                    font.weight: Font.Medium
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Settings.islandSpringPreset = spBtn.modelData.id;
                                                        Settings.save();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // -----------------------------------------------------
                        // 1. DOCK (DHRUVA)
                        // -----------------------------------------------------
                        ColumnLayout {
                            visible: settingsWin.currentSectionId === "dock"
                            Layout.fillWidth: true
                            spacing: 4

                            SettingSwitchRow {
                                title: "Ativar Dock"
                                description: "Exibe a dock inferior estilo Dhruva com apps fixados e abertos"
                                checked: Settings.dockEnabled
                                onToggled: v => { Settings.dockEnabled = v; Settings.save(); }
                            }

                            // Seletor de modo de ocultação da Dock (Sempre visível | Inteligente | Sempre ocultar)
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 4
                                Layout.bottomMargin: 4
                                spacing: 12

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        text: "Modo de visibilidade (Auto-hide)"
                                        color: Tokens.islandText
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: Tokens.typeBodyMedium
                                        font.weight: Font.Medium
                                    }

                                    Text {
                                        text: {
                                            if (Settings.dockHideMode === "always") return "A dock permanece sempre visível na borda inferior";
                                            if (Settings.dockHideMode === "autohide") return "Oculta sempre e revela ao encostar o cursor na borda inferior";
                                            return "Inteligente: oculta apenas quando há janela tiled no monitor ativo";
                                        }
                                        color: Tokens.islandSubtext
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: Tokens.typeLabelSmall
                                    }
                                }

                                Rectangle {
                                    implicitWidth: dockModeRow.implicitWidth + 6
                                    implicitHeight: 32
                                    radius: Tokens.radiusFull
                                    color: Tokens.islandCardBg
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.07)

                                    RowLayout {
                                        id: dockModeRow
                                        anchors.centerIn: parent
                                        spacing: 2

                                        Repeater {
                                            model: [
                                                { id: "always",   label: "Fixa" },
                                                { id: "smart",    label: "Inteligente" },
                                                { id: "autohide", label: "Ocultar" }
                                            ]

                                            delegate: Rectangle {
                                                id: dmBtn
                                                required property var modelData
                                                readonly property bool active: Settings.dockHideMode === modelData.id
                                                implicitWidth: dmTxt.implicitWidth + 14
                                                implicitHeight: 26
                                                radius: Tokens.radiusFull
                                                color: active ? Colors.primaryContainer : "transparent"

                                                Text {
                                                    id: dmTxt
                                                    anchors.centerIn: parent
                                                    text: dmBtn.modelData.label
                                                    color: dmBtn.active ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                                                    font.family: Tokens.fontFamily
                                                    font.pixelSize: 11
                                                    font.weight: dmBtn.active ? Font.DemiBold : Font.Medium
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Settings.dockHideMode = dmBtn.modelData.id;
                                                        Settings.dockAutoHide = (dmBtn.modelData.id !== "always");
                                                        Settings.save();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            SettingSwitchRow {
                                title: "Ocultar em jogos e tela cheia"
                                description: "Suprime a dock e a ilha (e seus gatilhos de borda) durante jogos ou apps em tela cheia"
                                checked: Settings.hideInFullscreenOrGames
                                onToggled: v => { Settings.hideInFullscreenOrGames = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Magnificação em onda (Dhruva)"
                                description: "Amplia o ícone em foco e suavemente os ícones vizinhos"
                                checked: Settings.dockMagnification
                                onToggled: v => { Settings.dockMagnification = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Preview de janelas no hover"
                                description: "Mostra a lista de janelas abertas ao parar o cursor sobre um app"
                                checked: Settings.dockWindowPreviews
                                onToggled: v => { Settings.dockWindowPreviews = v; Settings.save(); }
                            }

                            SettingSliderRow {
                                title: "Tamanho dos ícones"
                                description: "Dimensão base de cada ícone na dock"
                                value: Settings.dockIconSize
                                minValue: 34
                                maxValue: 54
                                stepSize: 2
                                suffix: " px"
                                onValueEdited: v => { Settings.dockIconSize = Math.round(v); Settings.save(); }
                            }

                            SettingSliderRow {
                                title: "Margem inferior"
                                description: "Distância entre a borda inferior da tela e a dock"
                                value: Settings.dockBottomMargin
                                minValue: 4
                                maxValue: 24
                                stepSize: 1
                                suffix: " px"
                                onValueEdited: v => { Settings.dockBottomMargin = Math.round(v); Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Mostrar módulo Lixeira"
                                description: "Adiciona ícone da lixeira com contador de arquivos"
                                checked: Settings.dockShowTrash
                                onToggled: v => { Settings.dockShowTrash = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Mostrar botão do Launcher"
                                description: "Atalho rápido para abrir o Launcher pela dock"
                                checked: Settings.dockShowLauncher
                                onToggled: v => { Settings.dockShowLauncher = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Mostrar botão Overview (Niri)"
                                description: "Atalho para visão geral de workspaces do Niri"
                                checked: Settings.dockShowOverview
                                onToggled: v => { Settings.dockShowOverview = v; Settings.save(); }
                            }
                        }

                        // -----------------------------------------------------
                        // 2. MONITORES & MODO TAMPA FECHADA (CLAMSHELL)
                        // -----------------------------------------------------
                        MonitorsSettingsSection {
                            visible: settingsWin.currentSectionId === "monitors"
                        }

                        // -----------------------------------------------------
                        // 3. APARÊNCIA & TEMA (NOCTALIA + MATUGEN)
                        // -----------------------------------------------------
                        ColumnLayout {
                            visible: settingsWin.currentSectionId === "appearance"
                            Layout.fillWidth: true
                            spacing: 6

                            // Cartão Wallpaper & Matugen com seletor de esquema inline
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: wallCardCol.implicitHeight + 24
                                radius: Tokens.radiusMd
                                color: Tokens.islandCardBg
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.08)

                                ColumnLayout {
                                    id: wallCardCol
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 12

                                        Rectangle {
                                            implicitWidth: 40
                                            implicitHeight: 40
                                            radius: 10
                                            color: Colors.withAlpha(Colors.primary, 0.16)

                                            M3Icon {
                                                anchors.centerIn: parent
                                                name: "image"
                                                size: 18
                                                color: Colors.primary
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 3

                                            Text {
                                                text: "Wallpaper & Paleta Matugen"
                                                color: Tokens.islandText
                                                font.family: Tokens.fontFamily
                                                font.pixelSize: 13
                                                font.weight: Font.DemiBold
                                            }

                                            RowLayout {
                                                spacing: 5
                                                Repeater {
                                                    model: [Colors.primary, Colors.primaryContainer, Colors.secondary, Colors.tertiary]
                                                    Rectangle {
                                                        required property color modelData
                                                        implicitWidth: 13
                                                        implicitHeight: 13
                                                        radius: 7
                                                        color: modelData
                                                        border.width: 1
                                                        border.color: Qt.rgba(1, 1, 1, 0.18)
                                                    }
                                                }
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: 32
                                            implicitHeight: 32
                                            radius: 10
                                            color: Tokens.islandCardAltBg
                                            M3Icon { anchors.centerIn: parent; name: "shuffle"; size: 14; color: Colors.primary }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Wallpaper.randomWallpaper()
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: openWallTxt.implicitWidth + 20
                                            implicitHeight: 32
                                            radius: 10
                                            color: Colors.primaryContainer

                                            Text {
                                                id: openWallTxt
                                                anchors.centerIn: parent
                                                text: "Abrir Galeria"
                                                color: Colors.onPrimaryContainerColor
                                                font.family: Tokens.fontFamily
                                                font.pixelSize: 12
                                                font.weight: Font.DemiBold
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: settingsWin.openWallpaper()
                                            }
                                        }
                                    }

                                    // Chips de esquema Matugen
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 5

                                        Repeater {
                                            model: Wallpaper.schemes

                                            Rectangle {
                                                required property var modelData
                                                readonly property bool selected: Wallpaper.scheme === modelData.id
                                                implicitWidth: sLbl.implicitWidth + 14
                                                implicitHeight: 26
                                                radius: 8
                                                color: selected ? Colors.withAlpha(Colors.primary, 0.20) : "transparent"
                                                border.width: 1
                                                border.color: selected ? Colors.withAlpha(Colors.primary, 0.50) : Qt.rgba(1, 1, 1, 0.07)

                                                Text {
                                                    id: sLbl
                                                    anchors.centerIn: parent
                                                    text: modelData.label
                                                    color: parent.selected ? Colors.primary : Tokens.islandSubtext
                                                    font.family: Tokens.fontFamily
                                                    font.pixelSize: 11
                                                    font.weight: parent.selected ? Font.DemiBold : Font.Medium
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Wallpaper.setScheme(modelData.id)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            SettingSliderRow {
                                title: "Opacidade das superfícies"
                                description: "Controla a transparência da Dynamic Island e da Dock"
                                value: Math.round(Settings.surfaceOpacity * 100)
                                minValue: 75
                                maxValue: 100
                                stepSize: 1
                                suffix: "%"
                                onValueEdited: v => { Settings.surfaceOpacity = v / 100.0; Settings.save(); }
                            }

                            SettingSliderRow {
                                title: "Intensidade das bordas"
                                description: "Opacidade da borda fina (1px) ao redor das cápsulas"
                                value: Math.round(Settings.borderOpacity * 100)
                                minValue: 0
                                maxValue: 25
                                stepSize: 1
                                suffix: "%"
                                onValueEdited: v => { Settings.borderOpacity = v / 100.0; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Alto contraste de bordas"
                                description: "Reforça o contorno das superfícies para melhor legibilidade"
                                checked: Settings.highContrast
                                onToggled: v => { Settings.highContrast = v; Settings.save(); }
                            }

                            // Cartão: Ícones de Aplicativos (Tema + Overrides Customizados)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.topMargin: 6
                                implicitHeight: appIconsCol.implicitHeight + 24
                                radius: Tokens.radiusMd
                                color: Tokens.islandCardBg
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.08)

                                ColumnLayout {
                                    id: appIconsCol
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            Text {
                                                text: "Ícones de Aplicativos"
                                                color: Tokens.islandText
                                                font.family: Tokens.fontFamily
                                                font.pixelSize: 13
                                                font.weight: Font.DemiBold
                                            }

                                            Text {
                                                text: "Tema ativo: " + Apps.activeIconTheme + " • Adicione temas em ~/.local/share/icons"
                                                color: Tokens.islandSubtext
                                                font.family: Tokens.fontFamily
                                                font.pixelSize: 11
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: openAppFolderRow.implicitWidth + 16
                                            implicitHeight: 28
                                            radius: 8
                                            color: Tokens.islandCardAltBg
                                            RowLayout {
                                                id: openAppFolderRow
                                                anchors.centerIn: parent
                                                spacing: 5
                                                M3Icon { name: "folder"; size: 12; color: Colors.primary }
                                                Text { text: "Pasta"; color: Tokens.islandText; font.family: Tokens.fontFamily; font.pixelSize: 11 }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Apps.openAppIconsFolder()
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: 28
                                            implicitHeight: 28
                                            radius: 8
                                            color: Tokens.islandCardAltBg
                                            M3Icon { anchors.centerIn: parent; name: "refresh"; size: 13; color: Tokens.islandSubtext }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Apps.loadIconIndex()
                                            }
                                        }
                                    }

                                    // Seletor de tema instalado
                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Repeater {
                                            model: ["auto"].concat(Apps.availableIconThemes || [])

                                            Rectangle {
                                                required property string modelData
                                                readonly property bool selected: (Settings.appIconTheme || "auto") === modelData
                                                width: thTxt.implicitWidth + 16
                                                height: 26
                                                radius: 8
                                                color: selected ? Colors.withAlpha(Colors.primary, 0.20) : "transparent"
                                                border.width: 1
                                                border.color: selected ? Colors.withAlpha(Colors.primary, 0.50) : Qt.rgba(1, 1, 1, 0.08)

                                                Text {
                                                    id: thTxt
                                                    anchors.centerIn: parent
                                                    text: parent.modelData === "auto" ? "Automático" : parent.modelData
                                                    color: parent.selected ? Colors.primary : Tokens.islandSubtext
                                                    font.family: Tokens.fontFamily
                                                    font.pixelSize: 11
                                                    font.weight: parent.selected ? Font.DemiBold : Font.Medium
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Settings.appIconTheme = parent.modelData;
                                                        Settings.save();
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Adicionar ícone customizado para um app específico
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 32
                                            radius: 8
                                            color: Tokens.islandBg
                                            border.width: 1
                                            border.color: appIdField.activeFocus ? Colors.withAlpha(Colors.primary, 0.55) : Qt.rgba(1, 1, 1, 0.08)

                                            TextInput {
                                                id: appIdField
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 10
                                                verticalAlignment: TextInput.AlignVCenter
                                                color: Tokens.islandText
                                                font.family: Tokens.fontMono
                                                font.pixelSize: 11
                                                clip: true

                                                Text {
                                                    visible: appIdField.text === ""
                                                    text: "ID do app (ex: antigravity, discord, kitty)"
                                                    color: Qt.rgba(1, 1, 1, 0.35)
                                                    font.family: Tokens.fontFamily
                                                    font.pixelSize: 11
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: pickAppTxt.implicitWidth + 20
                                            implicitHeight: 32
                                            radius: 8
                                            color: appIdField.text.trim() !== "" ? Colors.primaryContainer : Tokens.islandCardAltBg
                                            opacity: appIdField.text.trim() !== "" ? 1.0 : 0.55

                                            Text {
                                                id: pickAppTxt
                                                anchors.centerIn: parent
                                                text: "Escolher ícone..."
                                                color: appIdField.text.trim() !== "" ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                                                font.family: Tokens.fontFamily
                                                font.pixelSize: 11
                                                font.weight: Font.DemiBold
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    const id = appIdField.text.trim();
                                                    if (!id) return;
                                                    Apps.pickIconFile("Escolher ícone para " + id, function(path) {
                                                        Settings.setCustomAppIcon(id, path);
                                                        appIdField.text = "";
                                                    });
                                                }
                                            }
                                        }
                                    }

                                    // Lista de overrides de apps ativos
                                    Repeater {
                                        model: Object.keys(Settings.customAppIcons || {})

                                        RowLayout {
                                            required property string modelData
                                            Layout.fillWidth: true
                                            spacing: 8

                                            Text {
                                                text: modelData + " → " + (Settings.customAppIcons[modelData] || "")
                                                color: Tokens.islandSubtext
                                                font.family: Tokens.fontMono
                                                font.pixelSize: 10
                                                elide: Text.ElideMiddle
                                                Layout.fillWidth: true
                                            }

                                            Rectangle {
                                                implicitWidth: 22
                                                implicitHeight: 22
                                                radius: 6
                                                color: Colors.withAlpha(Colors.error, 0.16)
                                                M3Icon { anchors.centerIn: parent; name: "close"; size: 11; color: Colors.error }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Settings.setCustomAppIcon(parent.parent.modelData, "")
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Cartão: Ícones de Sistema (Phosphor + Overrides Customizados)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.topMargin: 4
                                implicitHeight: sysIconsCol.implicitHeight + 24
                                radius: Tokens.radiusMd
                                color: Tokens.islandCardBg
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.08)

                                ColumnLayout {
                                    id: sysIconsCol
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            Text {
                                                text: "Ícones de Sistema"
                                                color: Tokens.islandText
                                                font.family: Tokens.fontFamily
                                                font.pixelSize: 13
                                                font.weight: Font.DemiBold
                                            }

                                            Text {
                                                text: "Fonte ativa: " + Settings.systemIconFont + " • Substitua qualquer ícone por SVG/PNG"
                                                color: Tokens.islandSubtext
                                                font.family: Tokens.fontFamily
                                                font.pixelSize: 11
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: openFontRow.implicitWidth + 16
                                            implicitHeight: 28
                                            radius: 8
                                            color: Tokens.islandCardAltBg
                                            RowLayout {
                                                id: openFontRow
                                                anchors.centerIn: parent
                                                spacing: 5
                                                M3Icon { name: "folder"; size: 12; color: Colors.primary }
                                                Text { text: "Fontes"; color: Tokens.islandText; font.family: Tokens.fontFamily; font.pixelSize: 11 }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Apps.openSystemFontsFolder()
                                            }
                                        }
                                    }

                                    // Chips rápidos de nomes de ícones do sistema
                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 5

                                        Repeater {
                                            model: ["wifi", "bluetooth", "volume_high", "lock", "settings", "apps", "search", "trash", "power", "battery"]

                                            Rectangle {
                                                required property string modelData
                                                width: siRow.implicitWidth + 14
                                                height: 26
                                                radius: 8
                                                color: sysIconField.text === modelData ? Colors.withAlpha(Colors.primary, 0.20) : "transparent"
                                                border.width: 1
                                                border.color: sysIconField.text === modelData ? Colors.withAlpha(Colors.primary, 0.50) : Qt.rgba(1, 1, 1, 0.08)

                                                RowLayout {
                                                    id: siRow
                                                    anchors.centerIn: parent
                                                    spacing: 5
                                                    M3Icon { name: parent.parent.modelData; size: 12; color: Colors.primary }
                                                    Text {
                                                        text: parent.parent.modelData
                                                        color: Tokens.islandSubtext
                                                        font.family: Tokens.fontMono
                                                        font.pixelSize: 10
                                                    }
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: sysIconField.text = parent.modelData
                                                }
                                            }
                                        }
                                    }

                                    // Substituir ícone de sistema por arquivo SVG/PNG
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 32
                                            radius: 8
                                            color: Tokens.islandBg
                                            border.width: 1
                                            border.color: sysIconField.activeFocus ? Colors.withAlpha(Colors.primary, 0.55) : Qt.rgba(1, 1, 1, 0.08)

                                            TextInput {
                                                id: sysIconField
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 10
                                                verticalAlignment: TextInput.AlignVCenter
                                                color: Tokens.islandText
                                                font.family: Tokens.fontMono
                                                font.pixelSize: 11
                                                clip: true

                                                Text {
                                                    visible: sysIconField.text === ""
                                                    text: "Nome do ícone (ex: wifi, lock, settings)"
                                                    color: Qt.rgba(1, 1, 1, 0.35)
                                                    font.family: Tokens.fontFamily
                                                    font.pixelSize: 11
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: pickSysTxt.implicitWidth + 20
                                            implicitHeight: 32
                                            radius: 8
                                            color: sysIconField.text.trim() !== "" ? Colors.primaryContainer : Tokens.islandCardAltBg
                                            opacity: sysIconField.text.trim() !== "" ? 1.0 : 0.55

                                            Text {
                                                id: pickSysTxt
                                                anchors.centerIn: parent
                                                text: "Escolher ícone..."
                                                color: sysIconField.text.trim() !== "" ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                                                font.family: Tokens.fontFamily
                                                font.pixelSize: 11
                                                font.weight: Font.DemiBold
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    const name = sysIconField.text.trim();
                                                    if (!name) return;
                                                    Apps.pickIconFile("Escolher ícone de sistema para " + name, function(path) {
                                                        Settings.setCustomSystemIcon(name, path);
                                                        sysIconField.text = "";
                                                    });
                                                }
                                            }
                                        }
                                    }

                                    // Lista de overrides de ícones de sistema ativos
                                    Repeater {
                                        model: Object.keys(Settings.customSystemIcons || {})

                                        RowLayout {
                                            required property string modelData
                                            Layout.fillWidth: true
                                            spacing: 8

                                            Text {
                                                text: modelData + " → " + (Settings.customSystemIcons[modelData] || "")
                                                color: Tokens.islandSubtext
                                                font.family: Tokens.fontMono
                                                font.pixelSize: 10
                                                elide: Text.ElideMiddle
                                                Layout.fillWidth: true
                                            }

                                            Rectangle {
                                                implicitWidth: 22
                                                implicitHeight: 22
                                                radius: 6
                                                color: Colors.withAlpha(Colors.error, 0.16)
                                                M3Icon { anchors.centerIn: parent; name: "close"; size: 11; color: Colors.error }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Settings.setCustomSystemIcon(parent.parent.modelData, "")
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // -----------------------------------------------------
                        // 3. LAUNCHER & CLIPBOARD
                        // -----------------------------------------------------
                        ColumnLayout {
                            visible: settingsWin.currentSectionId === "launcher"
                            Layout.fillWidth: true
                            spacing: 4

                            SettingSliderRow {
                                title: "Largura do Launcher"
                                description: "Dimensão horizontal da janela Spotlight"
                                value: Settings.launcherWidth
                                minValue: 520
                                maxValue: 760
                                stepSize: 20
                                suffix: " px"
                                onValueEdited: v => { Settings.launcherWidth = Math.round(v); Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Calculadora inline automática"
                                description: "Calcula expressões matemáticas direto na barra de busca"
                                checked: Settings.launcherCalcEnabled
                                onToggled: v => { Settings.launcherCalcEnabled = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Indicador de aplicativo aberto"
                                description: "Mostra ponto colorido nos apps que já têm janela no Niri"
                                checked: Settings.launcherShowRunningDot
                                onToggled: v => { Settings.launcherShowRunningDot = v; Settings.save(); }
                            }

                            SettingSliderRow {
                                title: "Limite de histórico do Clipboard"
                                description: "Quantidade máxima de entradas carregadas do cliphist"
                                value: Settings.clipboardMaxEntries
                                minValue: 20
                                maxValue: 200
                                stepSize: 10
                                suffix: " itens"
                                onValueEdited: v => { Settings.clipboardMaxEntries = Math.round(v); Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Confirmar antes de limpar Clipboard"
                                description: "Exige clique duplo de segurança no botão Limpar tudo"
                                checked: Settings.clipboardConfirmClear
                                onToggled: v => { Settings.clipboardConfirmClear = v; Settings.save(); }
                            }
                        }

                        // -----------------------------------------------------
                        // 4. TELA DE BLOQUEIO
                        // -----------------------------------------------------
                        ColumnLayout {
                            visible: settingsWin.currentSectionId === "lockscreen"
                            Layout.fillWidth: true
                            spacing: 4

                            SettingSliderRow {
                                title: "Escurecimento do fundo (vinheta)"
                                description: "Intensidade do escurecimento sobre o wallpaper na tela bloqueada"
                                value: Math.round(Settings.lockDimIntensity * 100)
                                minValue: 30
                                maxValue: 95
                                stepSize: 5
                                suffix: "%"
                                onValueEdited: v => { Settings.lockDimIntensity = v / 100.0; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Pílula de status superior"
                                description: "Exibe estado de bloqueio, Wi-Fi e bateria no topo"
                                checked: Settings.lockShowStatusPill
                                onToggled: v => { Settings.lockShowStatusPill = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Controle de mídia na Lockscreen"
                                description: "Exibe mini-player MPRIS no canto inferior esquerdo"
                                checked: Settings.lockShowMedia
                                onToggled: v => { Settings.lockShowMedia = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Rail de energia na Lockscreen"
                                description: "Exibe botões de suspender, reiniciar e desligar no canto direito"
                                checked: Settings.lockShowPowerRail
                                onToggled: v => { Settings.lockShowPowerRail = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Pulsar dois-pontos do relógio"
                                description: "Anima suavemente o separador do relógio a cada segundo"
                                checked: Settings.lockPulseColon
                                onToggled: v => { Settings.lockPulseColon = v; Settings.save(); }
                            }

                            // Botão testar Lockscreen
                            Rectangle {
                                Layout.topMargin: 8
                                implicitWidth: testLockRow.implicitWidth + 24
                                implicitHeight: 36
                                radius: 10
                                color: Colors.primaryContainer

                                RowLayout {
                                    id: testLockRow
                                    anchors.centerIn: parent
                                    spacing: 8

                                    M3Icon { name: "lock"; size: 14; color: Colors.onPrimaryContainerColor }
                                    Text {
                                        text: "Testar Tela de Bloqueio agora"
                                        color: Colors.onPrimaryContainerColor
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: settingsWin.requestLock()
                                }
                            }
                        }

                        // -----------------------------------------------------
                        // 5. ÁUDIO, BRILHO & LUZ NOTURNA
                        // -----------------------------------------------------
                        ColumnLayout {
                            visible: settingsWin.currentSectionId === "audio"
                            Layout.fillWidth: true
                            spacing: 4

                            SettingSwitchRow {
                                title: "Permitir Overdrive de volume (até 150%)"
                                description: "Libera amplificação acima de 100% no PipeWire"
                                checked: Settings.audioOverdrive
                                onToggled: v => { Settings.audioOverdrive = v; Settings.save(); }
                            }

                            SettingSliderRow {
                                title: "Passo do volume no scroll"
                                description: "Incremento percentual ao girar o scroll sobre a ilha"
                                value: Settings.audioScrollStep
                                minValue: 2
                                maxValue: 10
                                stepSize: 1
                                suffix: "%"
                                onValueEdited: v => { Settings.audioScrollStep = Math.round(v); Settings.save(); }
                            }

                            SettingSliderRow {
                                title: "Temperatura da Luz Noturna"
                                description: "Temperatura de cor aplicada pelo wlsunset ao ativar"
                                value: Settings.nightLightTemp
                                minValue: 2500
                                maxValue: 6000
                                stepSize: 100
                                suffix: " K"
                                onValueEdited: v => { Settings.nightLightTemp = Math.round(v); Settings.save(); }
                            }

                            Rectangle {
                                Layout.topMargin: 6
                                implicitWidth: nlRow.implicitWidth + 24
                                implicitHeight: 34
                                radius: 10
                                color: System.nightLightActive ? Colors.primaryContainer : Tokens.islandCardBg
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.08)

                                RowLayout {
                                    id: nlRow
                                    anchors.centerIn: parent
                                    spacing: 7
                                    M3Icon {
                                        name: "nightlight"
                                        size: 14
                                        color: System.nightLightActive ? Colors.onPrimaryContainerColor : Colors.primary
                                    }
                                    Text {
                                        text: System.nightLightActive ? "Luz Noturna: Ativa (clicar para desligar)" : "Ativar Luz Noturna agora"
                                        color: System.nightLightActive ? Colors.onPrimaryContainerColor : Tokens.islandText
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: System.toggleNightLight()
                                }
                            }
                        }

                        // -----------------------------------------------------
                        // -----------------------------------------------------
                        // 6. NOTIFICAÇÕES & OSD
                        // -----------------------------------------------------
                        ColumnLayout {
                            visible: settingsWin.currentSectionId === "notifications"
                            Layout.fillWidth: true
                            spacing: 6

                            SettingSwitchRow {
                                title: "Exibir popups de notificação"
                                description: "Mostra novas notificações na tela quando chegam de aplicativos"
                                checked: Settings.notifBannerEnabled
                                onToggled: v => { Settings.notifBannerEnabled = v; Settings.save(); }
                            }

                            // Estilo das notificações
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: notifStyleCol.implicitHeight + 20
                                radius: 12
                                color: Tokens.islandCardBg
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.07)

                                ColumnLayout {
                                    id: notifStyleCol
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.margins: 10
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Text {
                                            text: "Formato de exibição"
                                            color: Tokens.islandText
                                            font.family: Tokens.fontFamily
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                            Layout.fillWidth: true
                                        }

                                        Repeater {
                                            model: [
                                                { id: "island", label: "Na Ilha (Padrão)" },
                                                { id: "cards",  label: "Cartões flutuantes" },
                                                { id: "both",   label: "Ambos" }
                                            ]

                                            Rectangle {
                                                required property var modelData
                                                readonly property bool active: Settings.notifStyle === modelData.id
                                                implicitWidth: stTxt.implicitWidth + 16
                                                implicitHeight: 26
                                                radius: 8
                                                color: active ? Colors.primaryContainer : Tokens.islandBg
                                                border.width: active ? 0 : 1
                                                border.color: Qt.rgba(1, 1, 1, 0.08)

                                                Text {
                                                    id: stTxt
                                                    anchors.centerIn: parent
                                                    text: modelData.label
                                                    color: active ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                                                    font.family: Tokens.fontFamily
                                                    font.pixelSize: 11
                                                    font.weight: active ? Font.DemiBold : Font.Medium
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: { Settings.notifStyle = modelData.id; Settings.save(); }
                                                }
                                            }
                                        }
                                    }

                                    // Posição dos cartões flutuantes
                                    RowLayout {
                                        visible: Settings.notifStyle !== "island"
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Text {
                                            text: "Posição na tela"
                                            color: Tokens.islandSubtext
                                            font.family: Tokens.fontFamily
                                            font.pixelSize: 11
                                            Layout.fillWidth: true
                                        }

                                        Repeater {
                                            model: [
                                                { id: "top-right",    label: "Topo Dir." },
                                                { id: "top-center",   label: "Topo Centro" },
                                                { id: "top-left",     label: "Topo Esq." },
                                                { id: "bottom-right", label: "Base Dir." },
                                                { id: "bottom-left",  label: "Base Esq." }
                                            ]

                                            Rectangle {
                                                required property var modelData
                                                readonly property bool active: Settings.notifPosition === modelData.id
                                                implicitWidth: posTxt.implicitWidth + 12
                                                implicitHeight: 24
                                                radius: 7
                                                color: active ? Colors.primaryContainer : Tokens.islandBg
                                                border.width: active ? 0 : 1
                                                border.color: Qt.rgba(1, 1, 1, 0.08)

                                                Text {
                                                    id: posTxt
                                                    anchors.centerIn: parent
                                                    text: modelData.label
                                                    color: active ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                                                    font.family: Tokens.fontFamily
                                                    font.pixelSize: 10
                                                    font.weight: active ? Font.DemiBold : Font.Medium
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: { Settings.notifPosition = modelData.id; Settings.save(); }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            SettingSliderRow {
                                title: "Duração das notificações"
                                description: "Tempo visível antes de recolher automaticamente"
                                value: Settings.notifDurationMs / 1000.0
                                minValue: 2.0
                                maxValue: 12.0
                                stepSize: 0.5
                                decimals: 1
                                suffix: " s"
                                onValueEdited: v => { Settings.notifDurationMs = Math.round(v * 1000); Settings.save(); }
                            }

                            SettingSliderRow {
                                title: "Máximo de cartões simultâneos"
                                description: "Quantidade máxima de notificações empilhadas ao mesmo tempo"
                                value: Settings.notifMaxVisible
                                minValue: 1
                                maxValue: 6
                                stepSize: 1
                                suffix: " cartões"
                                onValueEdited: v => { Settings.notifMaxVisible = Math.round(v); Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Pausar temporizador ao passar o mouse"
                                description: "Mantém a notificação aberta enquanto o cursor estiver sobre ela"
                                checked: Settings.notifPauseOnHover
                                onToggled: v => { Settings.notifPauseOnHover = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Notificações críticas ignoram Não Perturbe"
                                description: "Alertas urgentes continuam aparecendo mesmo com DND ativado"
                                checked: Settings.notifCriticalBypassDnd
                                onToggled: v => { Settings.notifCriticalBypassDnd = v; Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Fixar notificações críticas até dispensar"
                                description: "Evita que alertas críticos desapareçam antes de você lê-los"
                                checked: Settings.notifCriticalSticky
                                onToggled: v => { Settings.notifCriticalSticky = v; Settings.save(); }
                            }

                            // Botões de teste de Notificações
                            Flow {
                                Layout.fillWidth: true
                                Layout.topMargin: 4
                                spacing: 8

                                Repeater {
                                    model: [
                                        { id: "normal",   label: "Testar Notificação", icon: "bell" },
                                        { id: "actions",  label: "Testar c/ Ações",    icon: "open_external" },
                                        { id: "critical", label: "Testar Crítica",     icon: "battery_alert" }
                                    ]

                                    Rectangle {
                                        required property var modelData
                                        width: ntRow.implicitWidth + 18
                                        height: 30
                                        radius: 9
                                        color: modelData.id === "critical"
                                            ? Colors.withAlpha(Colors.error, 0.16)
                                            : Colors.withAlpha(Colors.primary, 0.14)
                                        border.width: 1
                                        border.color: modelData.id === "critical"
                                            ? Colors.withAlpha(Colors.error, 0.36)
                                            : Colors.withAlpha(Colors.primary, 0.30)

                                        RowLayout {
                                            id: ntRow
                                            anchors.centerIn: parent
                                            spacing: 6
                                            M3Icon {
                                                name: modelData.icon
                                                size: 13
                                                color: modelData.id === "critical" ? Colors.error : Colors.primary
                                            }
                                            Text {
                                                text: modelData.label
                                                color: Tokens.islandText
                                                font.family: Tokens.fontFamily
                                                font.pixelSize: 11
                                                font.weight: Font.Medium
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Notifications.triggerTestNotification(modelData.id)
                                        }
                                    }
                                }
                            }

                            // Divisor OSD & Toasts
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.topMargin: 6
                                Layout.bottomMargin: 2
                                implicitHeight: 1
                                color: Qt.rgba(1, 1, 1, 0.08)
                            }

                            SettingSwitchRow {
                                title: "OSD de Volume / Brilho / Microfone"
                                description: "Expande a ilha ao ajustar áudio ou brilho"
                                checked: Settings.osdEnabled
                                onToggled: v => { Settings.osdEnabled = v; Settings.save(); }
                            }

                            SettingSliderRow {
                                title: "Duração do OSD"
                                description: "Tempo visível antes de voltar ao estado compacto"
                                value: Settings.osdDurationMs / 1000.0
                                minValue: 1.0
                                maxValue: 4.0
                                stepSize: 0.2
                                decimals: 1
                                suffix: " s"
                                onValueEdited: v => { Settings.osdDurationMs = Math.round(v * 1000); Settings.save(); }
                            }

                            SettingSwitchRow {
                                title: "Toasts de Bateria e Bluetooth"
                                description: "Exibe popups ao conectar carregador, bateria baixa ou fones"
                                checked: Settings.toastEnabled
                                onToggled: v => { Settings.toastEnabled = v; Settings.save(); }
                            }

                            SettingSliderRow {
                                title: "Limiar de alerta de bateria baixa"
                                description: "Percentual em que o aviso crítico de bateria é disparado"
                                value: Settings.batteryWarningThreshold
                                minValue: 5
                                maxValue: 30
                                stepSize: 1
                                suffix: "%"
                                onValueEdited: v => { Settings.batteryWarningThreshold = Math.round(v); Settings.save(); }
                            }

                            // Botões de teste de Toast
                            Flow {
                                Layout.fillWidth: true
                                Layout.topMargin: 4
                                spacing: 8

                                Repeater {
                                    model: [
                                        { id: "charging",    label: "Testar Carregador", icon: "battery_charging" },
                                        { id: "low_battery", label: "Testar Bateria",    icon: "battery_alert" },
                                        { id: "bt_connect",  label: "Testar Bluetooth",  icon: "bluetooth_connect" }
                                    ]

                                    Rectangle {
                                        required property var modelData
                                        width: tRow.implicitWidth + 18
                                        height: 30
                                        radius: 9
                                        color: Tokens.islandCardBg
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, 0.08)

                                        RowLayout {
                                            id: tRow
                                            anchors.centerIn: parent
                                            spacing: 6
                                            M3Icon { name: modelData.icon; size: 13; color: Colors.primary }
                                            Text {
                                                text: modelData.label
                                                color: Tokens.islandText
                                                font.family: Tokens.fontFamily
                                                font.pixelSize: 11
                                                font.weight: Font.Medium
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: System.triggerTestToast(modelData.id)
                                        }
                                    }
                                }
                            }
                        }

                        // -----------------------------------------------------
                        // 7. MONITORAMENTO DO SISTEMA
                        // -----------------------------------------------------
                        ColumnLayout {
                            visible: settingsWin.currentSectionId === "monitor"
                            Layout.fillWidth: true
                            spacing: 4

                            SettingSliderRow {
                                title: "Intervalo de coleta da telemetria"
                                description: "Frequência de leitura de CPU, RAM e sensores hwmon"
                                value: Settings.telemetryPollSeconds
                                minValue: 1
                                maxValue: 10
                                stepSize: 1
                                suffix: " s"
                                onValueEdited: v => { Settings.telemetryPollSeconds = Math.round(v); Settings.save(); }
                            }

                            SettingSliderRow {
                                title: "Limiar crítico de CPU"
                                description: "Destaca o indicador em vermelho acima deste uso"
                                value: Settings.cpuAlertThreshold
                                minValue: 50
                                maxValue: 95
                                stepSize: 5
                                suffix: "%"
                                onValueEdited: v => { Settings.cpuAlertThreshold = Math.round(v); Settings.save(); }
                            }

                            SettingSliderRow {
                                title: "Limiar crítico de RAM"
                                description: "Destaca a barra de memória em vermelho acima deste percentual"
                                value: Settings.ramAlertThreshold
                                minValue: 60
                                maxValue: 95
                                stepSize: 5
                                suffix: "%"
                                onValueEdited: v => { Settings.ramAlertThreshold = Math.round(v); Settings.save(); }
                            }

                            SettingSliderRow {
                                title: "Limiar crítico de Temperatura"
                                description: "Temperatura em °C para destaque de alerta térmico"
                                value: Settings.tempAlertThreshold
                                minValue: 60
                                maxValue: 95
                                stepSize: 5
                                suffix: " °C"
                                onValueEdited: v => { Settings.tempAlertThreshold = Math.round(v); Settings.save(); }
                            }
                        }

                        // -----------------------------------------------------
                        // 8. SISTEMA & ATALHOS IPC
                        // -----------------------------------------------------
                        ColumnLayout {
                            visible: settingsWin.currentSectionId === "system"
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "Atalhos configurados no Niri (~/.config/niri/shell.kdl)"
                                color: Tokens.islandSubtext
                                font.family: Tokens.fontFamily
                                font.pixelSize: 11
                            }

                            Repeater {
                                model: [
                                    { key: "Super (toque)",    cmd: "qs ipc call launcher toggle",    desc: "Abrir Launcher" },
                                    { key: "Mod + Space",      cmd: "qs ipc call launcher toggle",    desc: "Abrir Launcher (alternativo)" },
                                    { key: "Mod + V",          cmd: "qs ipc call launcher clipboard", desc: "Histórico do Clipboard" },
                                    { key: "Mod + I",          cmd: "qs ipc call island toggle",      desc: "Expandir Ilha Dinâmica" },
                                    { key: "Mod + ,",          cmd: "qs ipc call settings toggle",    desc: "Abrir Configurações" },
                                    { key: "Super + Alt + W",  cmd: "qs ipc call wallpaper toggle",   desc: "Galeria de Wallpapers" },
                                    { key: "Super + Alt + L",  cmd: "qs ipc call lock lock",          desc: "Bloquear Tela (PAM)" },
                                    { key: "Super + Alt + P",  cmd: "qs ipc call session toggle",          desc: "Menu de Sessão & Energia" },
                                    { key: "IPC Monitores",    cmd: "qs ipc call displays refresh",        desc: "Atualizar saídas / presets (extend_right, external_only)" },
                                    { key: "IPC Notificações", cmd: "qs ipc call notifications toggleDnd", desc: "Alternar Não Perturbe ou testar (test normal|actions|critical)" }
                                ]

                                Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: 44
                                    radius: 10
                                    color: Tokens.islandCardBg
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.06)

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        spacing: 12

                                        Rectangle {
                                            implicitWidth: kTxt.implicitWidth + 14
                                            implicitHeight: 24
                                            radius: 6
                                            color: Colors.withAlpha(Colors.primary, 0.16)

                                            Text {
                                                id: kTxt
                                                anchors.centerIn: parent
                                                text: modelData.key
                                                color: Colors.primary
                                                font.family: Tokens.fontMono
                                                font.pixelSize: 10
                                                font.weight: Font.DemiBold
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            Text {
                                                text: modelData.desc
                                                color: Tokens.islandText
                                                font.family: Tokens.fontFamily
                                                font.pixelSize: 12
                                                font.weight: Font.Medium
                                            }

                                            Text {
                                                text: modelData.cmd
                                                color: Tokens.islandSubtext
                                                font.family: Tokens.fontMono
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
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
    }
}
