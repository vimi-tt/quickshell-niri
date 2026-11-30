import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../services"
import "../../components"

// Seção Monitores & Modo Clamshell (Configurações)
ColumnLayout {
    id: root
    Layout.fillWidth: true
    spacing: 12

    property string selectedOutputName: ""

    readonly property var selectedOutput: {
        const list = Displays.outputs || [];
        if (list.length === 0) return null;
        if (selectedOutputName !== "") {
            const hit = list.find(o => o.name === selectedOutputName);
            if (hit) return hit;
        }
        return list.find(o => o.name === Displays.effectivePrimaryOutput) || list[0];
    }

    onSelectedOutputChanged: {
        if (selectedOutput && selectedOutput.logical) {
            posXField.text = String(Math.round(selectedOutput.logical.x || 0));
            posYField.text = String(Math.round(selectedOutput.logical.y || 0));
        }
    }

    // =========================================================================
    // 1. BARRA SUPERIOR + PRESETS RÁPIDOS DE LAYOUT
    // =========================================================================
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            text: Displays.outputs.length === 0
                ? "Nenhum monitor detectado"
                : Displays.outputs.length + (Displays.outputs.length === 1 ? " monitor conectado" : " monitores conectados")
            color: Tokens.islandSubtext
            font.family: Tokens.fontFamily
            font.pixelSize: 11
            font.weight: Font.Medium
            Layout.fillWidth: true
        }

        Rectangle {
            implicitWidth: refRow.implicitWidth + 16
            implicitHeight: 28
            radius: 8
            color: Tokens.islandCardBg
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.08)

            M3StateLayer {
                hovered: refMouse.containsMouse
                pressed: refMouse.pressed
                stateColor: Tokens.islandText
            }

            RowLayout {
                id: refRow
                anchors.centerIn: parent
                spacing: 5
                M3Icon { name: "refresh"; size: 12; color: Colors.primary }
                Text {
                    text: Displays.loading ? "Atualizando..." : "Detectar"
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
            }

            MouseArea {
                id: refMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Displays.refresh()
            }
        }
    }

    // Presets rápidos quando há 2+ monitores
    Flow {
        visible: Displays.outputs.length >= 2
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: [
                { id: "extend_right",  label: "Estender à direita" },
                { id: "extend_left",   label: "Estender à esquerda" },
                { id: "extend_top",    label: "Empilhar acima" },
                { id: "external_only", label: "Apenas externo", enabled: Displays.hasExternalMonitor },
                { id: "internal_only", label: "Apenas interno", enabled: Displays.hasInternalMonitor }
            ]

            Rectangle {
                required property var modelData
                readonly property bool isAvailable: modelData.enabled === undefined ? true : !!modelData.enabled
                visible: isAvailable
                width: pTxt.implicitWidth + 18
                height: 28
                radius: 8
                color: Tokens.islandCardBg
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.08)

                M3StateLayer {
                    hovered: pMouse.containsMouse
                    pressed: pMouse.pressed
                    stateColor: Tokens.islandText
                }

                Text {
                    id: pTxt
                    anchors.centerIn: parent
                    text: modelData.label
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: pMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Displays.applyLayoutPreset(modelData.id)
                }
            }
        }
    }

    // =========================================================================
    // 2. MAPA VISUAL PROPORCIONAL DOS MONITORES
    // =========================================================================
    Rectangle {
        id: arrangementCanvas
        Layout.fillWidth: true
        implicitHeight: 164
        radius: 14
        color: Tokens.islandCardBg
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        clip: true

        // Calcula bounding box lógico para escalar os monitores proporcionalmente
        readonly property var layoutMetrics: {
            const list = Displays.outputs || [];
            if (list.length === 0) return { minX: 0, minY: 0, scale: 0.06, rects: [] };

            let minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9;
            let disabledOffsetX = 0;
            const rects = [];

            for (let i = 0; i < list.length; i++) {
                const o = list[i];
                const w = (o.logical && o.logical.width > 0) ? o.logical.width : 1920;
                const h = (o.logical && o.logical.height > 0) ? o.logical.height : 1080;
                let x = (o.logical && o.enabled) ? o.logical.x : disabledOffsetX;
                let y = (o.logical && o.enabled) ? o.logical.y : 0;
                if (o.enabled) {
                    disabledOffsetX = Math.max(disabledOffsetX, x + w + 180);
                } else {
                    disabledOffsetX += w + 180;
                }
                minX = Math.min(minX, x);
                minY = Math.min(minY, y);
                maxX = Math.max(maxX, x + w);
                maxY = Math.max(maxY, y + h);
                rects.push({ output: o, x: x, y: y, w: w, h: h });
            }

            const spanW = Math.max(1, maxX - minX);
            const spanH = Math.max(1, maxY - minY);
            const availW = Math.max(160, arrangementCanvas.width - 40);
            const availH = Math.max(80, arrangementCanvas.height - 32);
            const scale = Math.min(availW / spanW, availH / spanH, 0.11);
            const drawW = spanW * scale;
            const drawH = spanH * scale;
            const offsetX = (arrangementCanvas.width - drawW) / 2;
            const offsetY = (arrangementCanvas.height - drawH) / 2;

            return { minX: minX, minY: minY, scale: scale, offsetX: offsetX, offsetY: offsetY, rects: rects };
        }

        // Empty state se ainda não há saídas
        Text {
            visible: Displays.outputs.length === 0
            anchors.centerIn: parent
            text: "Clique em Detectar para ler os monitores do Niri"
            color: Tokens.islandSubtext
            font.family: Tokens.fontFamily
            font.pixelSize: 12
        }

        Repeater {
            model: arrangementCanvas.layoutMetrics.rects

            Rectangle {
                id: monBox
                required property var modelData
                readonly property var out: modelData.output
                readonly property bool isSelected: root.selectedOutput && root.selectedOutput.name === out.name
                readonly property bool isPrimary: Displays.effectivePrimaryOutput === out.name

                x: arrangementCanvas.layoutMetrics.offsetX + (modelData.x - arrangementCanvas.layoutMetrics.minX) * arrangementCanvas.layoutMetrics.scale
                y: arrangementCanvas.layoutMetrics.offsetY + (modelData.y - arrangementCanvas.layoutMetrics.minY) * arrangementCanvas.layoutMetrics.scale
                width: Math.max(88, modelData.w * arrangementCanvas.layoutMetrics.scale - 4)
                height: Math.max(58, modelData.h * arrangementCanvas.layoutMetrics.scale - 4)
                radius: 10
                color: !out.enabled
                    ? Qt.rgba(1, 1, 1, 0.03)
                    : (isSelected ? Colors.withAlpha(Colors.primary, 0.22) : Tokens.islandBg)
                border.width: isSelected ? 2 : 1
                border.color: !out.enabled
                    ? Qt.rgba(1, 1, 1, 0.10)
                    : (isSelected ? Colors.primary : Qt.rgba(1, 1, 1, 0.16))
                opacity: out.enabled ? 1.0 : 0.62

                Behavior on border.color { ColorAnimation { duration: Tokens.animInstant } }
                Behavior on color { ColorAnimation { duration: Tokens.animInstant } }

                ColumnLayout {
                    anchors.centerIn: parent
                    width: parent.width - 12
                    spacing: 2

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 4

                        M3Icon {
                            name: "monitor"
                            size: 12
                            color: monBox.isSelected ? Colors.primary : Tokens.islandSubtext
                        }

                        Text {
                            text: monBox.out.name
                            color: Tokens.islandText
                            font.family: Tokens.fontMono
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: monBox.out.enabled
                            ? (monBox.modelData.w + "×" + monBox.modelData.h)
                            : "Desligado"
                        color: Tokens.islandSubtext
                        font.family: Tokens.fontMono
                        font.pixelSize: 9
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 4
                        visible: monBox.isPrimary || monBox.out.isInternal

                        Rectangle {
                            visible: monBox.isPrimary
                            implicitWidth: primLbl.implicitWidth + 8
                            implicitHeight: 14
                            radius: Tokens.radiusFull
                            color: Colors.withAlpha(Colors.primary, 0.25)

                            Text {
                                id: primLbl
                                anchors.centerIn: parent
                                text: "Principal"
                                color: Colors.primary
                                font.family: Tokens.fontFamily
                                font.pixelSize: 8
                                font.weight: Font.Bold
                            }
                        }

                        Rectangle {
                            visible: monBox.out.isInternal
                            implicitWidth: intLbl.implicitWidth + 8
                            implicitHeight: 14
                            radius: Tokens.radiusFull
                            color: Qt.rgba(1, 1, 1, 0.08)

                            Text {
                                id: intLbl
                                anchors.centerIn: parent
                                text: "Interno"
                                color: Tokens.islandSubtext
                                font.family: Tokens.fontFamily
                                font.pixelSize: 8
                                font.weight: Font.Medium
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selectedOutputName = monBox.out.name
                }
            }
        }
    }

    // =========================================================================
    // 3. INSPETOR DO MONITOR SELECIONADO
    // =========================================================================
    Rectangle {
        id: inspectorCard
        visible: root.selectedOutput !== null
        Layout.fillWidth: true
        implicitHeight: inspectorCol.implicitHeight + 24
        radius: 14
        color: Tokens.islandCardBg
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)

        readonly property var out: root.selectedOutput
        readonly property bool isPrimary: out && Displays.effectivePrimaryOutput === out.name
        readonly property bool isOnlyEnabled: out && out.enabled && Displays.enabledOutputs.length <= 1

        ColumnLayout {
            id: inspectorCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 12
            spacing: 10

            // Cabeçalho do monitor selecionado
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: inspectorCard.out
                            ? (inspectorCard.out.name + (inspectorCard.out.isInternal ? " (Tela do notebook)" : " (Monitor externo)"))
                            : ""
                        color: Tokens.islandText
                        font.family: Tokens.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }

                    Text {
                        text: inspectorCard.out
                            ? ((inspectorCard.out.make || inspectorCard.out.model) ? (inspectorCard.out.make + " " + inspectorCard.out.model).trim() : "Saída Wayland / Niri")
                            : ""
                        color: Tokens.islandSubtext
                        font.family: Tokens.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                // Definir como Principal
                Rectangle {
                    readonly property bool isPrim: inspectorCard.isPrimary
                    implicitWidth: primBtnRow.implicitWidth + 16
                    implicitHeight: 28
                    radius: 8
                    color: isPrim ? Colors.primaryContainer : Tokens.islandCardAltBg
                    border.width: isPrim ? 0 : 1
                    border.color: Qt.rgba(1, 1, 1, 0.08)

                    RowLayout {
                        id: primBtnRow
                        anchors.centerIn: parent
                        spacing: 5
                        M3Icon {
                            name: isPrim ? "check" : "pin"
                            size: 12
                            color: isPrim ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                        }
                        Text {
                            text: isPrim ? "Principal" : "Tornar principal"
                            color: isPrim ? Colors.onPrimaryContainerColor : Tokens.islandText
                            font.family: Tokens.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.selectedOutput) Displays.setPrimary(root.selectedOutput.name);
                        }
                    }
                }

                // Ligar / Desligar monitor
                Rectangle {
                    readonly property var o: root.selectedOutput
                    readonly property bool isOn: o ? !!o.enabled : false
                    readonly property bool lockedOn: inspectorCard.isOnlyEnabled

                    implicitWidth: pwrTxt.implicitWidth + 18
                    implicitHeight: 28
                    radius: 8
                    opacity: lockedOn ? 0.45 : 1.0
                    color: isOn ? Colors.withAlpha(Colors.primary, 0.18) : Tokens.islandCardAltBg
                    border.width: 1
                    border.color: isOn ? Colors.withAlpha(Colors.primary, 0.42) : Qt.rgba(1, 1, 1, 0.08)

                    Text {
                        id: pwrTxt
                        anchors.centerIn: parent
                        text: isOn ? "Ligado" : "Desligado"
                        color: isOn ? Colors.primary : Tokens.islandSubtext
                        font.family: Tokens.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !parent.lockedOn
                        cursorShape: parent.lockedOn ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                        onClicked: {
                            if (root.selectedOutput) {
                                Displays.setEnabled(root.selectedOutput.name, !root.selectedOutput.enabled);
                            }
                        }
                    }
                }
            }

            // Modos (Resolução & Hz)
            ColumnLayout {
                visible: root.selectedOutput && root.selectedOutput.enabled && (root.selectedOutput.modes || []).length > 0
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "Resolução & Taxa de Atualização"
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: root.selectedOutput ? (root.selectedOutput.modes || []).slice(0, 10) : []

                        Rectangle {
                            required property var modelData
                            readonly property bool isCurrent: root.selectedOutput && root.selectedOutput.currentModeIndex === modelData.index

                            width: modeTxt.implicitWidth + 16
                            height: 26
                            radius: 8
                            color: isCurrent ? Colors.primaryContainer : Tokens.islandBg
                            border.width: isCurrent ? 0 : 1
                            border.color: Qt.rgba(1, 1, 1, 0.08)

                            Text {
                                id: modeTxt
                                anchors.centerIn: parent
                                text: modelData.label + (modelData.isPreferred ? " ★" : "")
                                color: isCurrent ? Colors.onPrimaryContainerColor : Tokens.islandText
                                font.family: Tokens.fontMono
                                font.pixelSize: 10
                                font.weight: isCurrent ? Font.DemiBold : Font.Normal
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.selectedOutput) {
                                        Displays.setMode(root.selectedOutput.name, modelData.cliMode);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Escala (presets + slider fino)
            ColumnLayout {
                visible: root.selectedOutput && root.selectedOutput.enabled
                Layout.fillWidth: true
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "Escala de exibição"
                        color: Tokens.islandSubtext
                        font.family: Tokens.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        Layout.fillWidth: true
                    }

                    Repeater {
                        model: [1.0, 1.25, 1.5, 1.75, 2.0]

                        Rectangle {
                            required property real modelData
                            readonly property real curScale: (root.selectedOutput && root.selectedOutput.logical) ? root.selectedOutput.logical.scale : 1.0
                            readonly property bool active: Math.abs(curScale - modelData) < 0.03

                            implicitWidth: scTxt.implicitWidth + 14
                            implicitHeight: 24
                            radius: 7
                            color: active ? Colors.primaryContainer : Tokens.islandBg
                            border.width: active ? 0 : 1
                            border.color: Qt.rgba(1, 1, 1, 0.08)

                            Text {
                                id: scTxt
                                anchors.centerIn: parent
                                text: modelData + "x"
                                color: active ? Colors.onPrimaryContainerColor : Tokens.islandText
                                font.family: Tokens.fontMono
                                font.pixelSize: 10
                                font.weight: active ? Font.DemiBold : Font.Normal
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.selectedOutput) Displays.setScale(root.selectedOutput.name, modelData);
                                }
                            }
                        }
                    }
                }
            }

            // Rotação / Transformação
            RowLayout {
                visible: root.selectedOutput && root.selectedOutput.enabled
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Orientação"
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    Layout.fillWidth: true
                }

                Repeater {
                    model: [
                        { id: "normal", label: "Normal" },
                        { id: "90",     label: "90°" },
                        { id: "180",    label: "180°" },
                        { id: "270",    label: "270°" }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property string curTr: {
                            const raw = (root.selectedOutput && root.selectedOutput.logical)
                                ? String(root.selectedOutput.logical.transform || "Normal").toLowerCase()
                                : "normal";
                            return raw.replace(/^_/, "");
                        }
                        readonly property bool active: curTr === modelData.id

                        implicitWidth: trTxt.implicitWidth + 14
                        implicitHeight: 26
                        radius: 7
                        color: active ? Colors.primaryContainer : Tokens.islandBg
                        border.width: active ? 0 : 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)

                        Text {
                            id: trTxt
                            anchors.centerIn: parent
                            text: modelData.label
                            color: active ? Colors.onPrimaryContainerColor : Tokens.islandText
                            font.family: Tokens.fontFamily
                            font.pixelSize: 11
                            font.weight: active ? Font.DemiBold : Font.Medium
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.selectedOutput) Displays.setTransform(root.selectedOutput.name, modelData.id);
                            }
                        }
                    }
                }
            }

            // Posição lógica (X, Y)
            RowLayout {
                visible: root.selectedOutput && root.selectedOutput.enabled
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Posição lógica"
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    Layout.fillWidth: true
                }

                Text { text: "X"; color: Tokens.islandSubtext; font.family: Tokens.fontMono; font.pixelSize: 11 }
                Rectangle {
                    implicitWidth: 62
                    implicitHeight: 26
                    radius: 7
                    color: Tokens.islandBg
                    border.width: 1
                    border.color: posXField.activeFocus ? Colors.primary : Qt.rgba(1, 1, 1, 0.08)

                    TextInput {
                        id: posXField
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        color: Tokens.islandText
                        font.family: Tokens.fontMono
                        font.pixelSize: 11
                        text: (root.selectedOutput && root.selectedOutput.logical) ? String(Math.round(root.selectedOutput.logical.x || 0)) : "0"
                    }
                }

                Text { text: "Y"; color: Tokens.islandSubtext; font.family: Tokens.fontMono; font.pixelSize: 11 }
                Rectangle {
                    implicitWidth: 62
                    implicitHeight: 26
                    radius: 7
                    color: Tokens.islandBg
                    border.width: 1
                    border.color: posYField.activeFocus ? Colors.primary : Qt.rgba(1, 1, 1, 0.08)

                    TextInput {
                        id: posYField
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        color: Tokens.islandText
                        font.family: Tokens.fontMono
                        font.pixelSize: 11
                        text: (root.selectedOutput && root.selectedOutput.logical) ? String(Math.round(root.selectedOutput.logical.y || 0)) : "0"
                    }
                }

                Rectangle {
                    implicitWidth: applyPosTxt.implicitWidth + 14
                    implicitHeight: 26
                    radius: 7
                    color: Colors.primaryContainer

                    Text {
                        id: applyPosTxt
                        anchors.centerIn: parent
                        text: "Aplicar"
                        color: Colors.onPrimaryContainerColor
                        font.family: Tokens.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.selectedOutput) {
                                Displays.setPosition(root.selectedOutput.name, Number(posXField.text), Number(posYField.text));
                            }
                        }
                    }
                }

                Rectangle {
                    implicitWidth: autoPosTxt.implicitWidth + 14
                    implicitHeight: 26
                    radius: 7
                    color: Tokens.islandBg
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.08)

                    Text {
                        id: autoPosTxt
                        anchors.centerIn: parent
                        text: "Auto"
                        color: Tokens.islandSubtext
                        font.family: Tokens.fontFamily
                        font.pixelSize: 11
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.selectedOutput) Displays.setPositionAuto(root.selectedOutput.name);
                        }
                    }
                }
            }

            // VRR (quando suportado pelo monitor)
            SettingSwitchRow {
                visible: root.selectedOutput && root.selectedOutput.enabled && root.selectedOutput.vrrSupported
                title: "Taxa de atualização variável (VRR / FreeSync)"
                description: "Sincroniza a taxa de quadros do monitor para reduzir tearing"
                checked: root.selectedOutput ? !!root.selectedOutput.vrrEnabled : false
                onToggled: v => {
                    if (root.selectedOutput) Displays.setVrr(root.selectedOutput.name, v);
                }
            }
        }
    }

    // =========================================================================
    // 4. MODO TAMPA FECHADA (CLAMSHELL)
    // =========================================================================
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: clamshellCol.implicitHeight + 22
        radius: 14
        color: Tokens.islandCardBg
        border.width: 1
        border.color: Settings.clamshellMode
            ? Colors.withAlpha(Colors.primary, 0.36)
            : Qt.rgba(1, 1, 1, 0.08)

        ColumnLayout {
            id: clamshellCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 11
            spacing: 8

            // Status ao vivo da tampa e do monitor externo
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                spacing: 8

                Text {
                    text: "Modo Tampa Fechada (Clamshell)"
                    color: Tokens.islandText
                    font.family: Tokens.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    Layout.fillWidth: true
                }

                Rectangle {
                    implicitWidth: lidStatusTxt.implicitWidth + 14
                    implicitHeight: 22
                    radius: Tokens.radiusFull
                    color: Displays.hasLid
                        ? (Displays.lidClosed ? Colors.withAlpha(Colors.primary, 0.20) : Qt.rgba(1, 1, 1, 0.07))
                        : Qt.rgba(1, 1, 1, 0.05)

                    Text {
                        id: lidStatusTxt
                        anchors.centerIn: parent
                        text: Displays.hasLid
                            ? (Displays.lidClosed ? "Tampa: Fechada" : "Tampa: Aberta")
                            : "Sem sensor de tampa"
                        color: (Displays.hasLid && Displays.lidClosed) ? Colors.primary : Tokens.islandSubtext
                        font.family: Tokens.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }
                }

                Rectangle {
                    implicitWidth: extStatusTxt.implicitWidth + 14
                    implicitHeight: 22
                    radius: Tokens.radiusFull
                    color: Displays.hasExternalMonitor
                        ? Colors.withAlpha("#34d399", 0.16)
                        : Qt.rgba(1, 1, 1, 0.05)

                    Text {
                        id: extStatusTxt
                        anchors.centerIn: parent
                        text: Displays.hasExternalMonitor ? "Externo conectado" : "Sem externo"
                        color: Displays.hasExternalMonitor ? "#34d399" : Tokens.islandSubtext
                        font.family: Tokens.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }
                }
            }

            SettingSwitchRow {
                title: "Apenas monitor externo com a tampa fechada"
                description: "Desliga a tela do notebook ao fechar a tampa quando houver monitor externo conectado e impede suspensão automática"
                checked: Settings.clamshellMode
                onToggled: v => {
                    Settings.clamshellMode = v;
                    Settings.save();
                }
            }

            // Seletor de qual tela é a interna (caso o usuário queira sobrescrever a detecção eDP)
            RowLayout {
                visible: Settings.clamshellMode && Displays.outputs.length > 0
                Layout.fillWidth: true
                Layout.leftMargin: 12
                Layout.rightMargin: 12
                spacing: 8

                Text {
                    text: "Tela interna do notebook"
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: 11
                    Layout.fillWidth: true
                }

                Repeater {
                    model: Displays.outputs

                    Rectangle {
                        required property var modelData
                        readonly property bool active: Displays.internalOutputName === modelData.name

                        implicitWidth: intOptTxt.implicitWidth + 14
                        implicitHeight: 24
                        radius: 7
                        color: active ? Colors.primaryContainer : Tokens.islandBg
                        border.width: active ? 0 : 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)

                        Text {
                            id: intOptTxt
                            anchors.centerIn: parent
                            text: modelData.name
                            color: active ? Colors.onPrimaryContainerColor : Tokens.islandSubtext
                            font.family: Tokens.fontMono
                            font.pixelSize: 10
                            font.weight: active ? Font.DemiBold : Font.Normal
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Settings.clamshellInternalOutput = modelData.name;
                                Settings.save();
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 5. POSICIONAMENTO DO SHELL NOS MONITORES
    // =========================================================================
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: placementCol.implicitHeight + 24
        radius: 14
        color: Tokens.islandCardBg
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)

        ColumnLayout {
            id: placementCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 12
            spacing: 10

            Text {
                text: "Distribuição do Shell nos Monitores"
                color: Tokens.islandText
                font.family: Tokens.fontFamily
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }

            // Ilha Dinâmica
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Ilha Dinâmica"
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: 12
                    Layout.fillWidth: true
                }

                Repeater {
                    model: [
                        { id: "all",     label: "Todos" },
                        { id: "primary", label: "Principal" },
                        { id: "focused", label: "Em foco" }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property bool active: Settings.islandMonitorMode === modelData.id
                        implicitWidth: imTxt.implicitWidth + 16
                        implicitHeight: 26
                        radius: 8
                        color: active ? Colors.primaryContainer : Tokens.islandBg
                        border.width: active ? 0 : 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)

                        Text {
                            id: imTxt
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
                            onClicked: { Settings.islandMonitorMode = modelData.id; Settings.save(); }
                        }
                    }
                }
            }

            // Dock
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Dock"
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: 12
                    Layout.fillWidth: true
                }

                Repeater {
                    model: [
                        { id: "all",     label: "Todos" },
                        { id: "primary", label: "Principal" },
                        { id: "focused", label: "Em foco" }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property bool active: Settings.dockMonitorMode === modelData.id
                        implicitWidth: dmTxt.implicitWidth + 16
                        implicitHeight: 26
                        radius: 8
                        color: active ? Colors.primaryContainer : Tokens.islandBg
                        border.width: active ? 0 : 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)

                        Text {
                            id: dmTxt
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
                            onClicked: { Settings.dockMonitorMode = modelData.id; Settings.save(); }
                        }
                    }
                }
            }

            // Notificações & OSD
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Notificações & OSD"
                    color: Tokens.islandSubtext
                    font.family: Tokens.fontFamily
                    font.pixelSize: 12
                    Layout.fillWidth: true
                }

                Repeater {
                    model: [
                        { id: "focused", label: "Em foco" },
                        { id: "primary", label: "Principal" },
                        { id: "all",     label: "Todos" }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property bool active: Settings.notifMonitorMode === modelData.id
                        implicitWidth: nmTxt.implicitWidth + 16
                        implicitHeight: 26
                        radius: 8
                        color: active ? Colors.primaryContainer : Tokens.islandBg
                        border.width: active ? 0 : 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)

                        Text {
                            id: nmTxt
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
                            onClicked: { Settings.notifMonitorMode = modelData.id; Settings.save(); }
                        }
                    }
                }
            }
        }
    }
}
