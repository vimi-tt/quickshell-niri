import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../../theme"
import "../../components"
import "../../services"

PanelWindow {
    id: launcherWindow

    property bool active: false
    property string initialMode: "apps" // "apps" | "actions" | "clipboard"
    signal requestClose()
    signal openSettings()
    signal openIsland()
    signal openWallpaper()
    signal openSession()
    signal openLock()

    property string mode: "apps"
    property bool confirmClearClip: false
    property bool calcCopied: false

    // Progresso animado para entrada/saída suave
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
            mode = initialMode || "apps";
            searchInput.text = "";
            confirmClearClip = false;
            calcCopied = false;
            resultList.currentIndex = 0;
            if (mode === "clipboard") Clipboard.refresh();
            searchInput.forceActiveFocus();
        }
    }

    onModeChanged: {
        confirmClearClip = false;
        resultList.currentIndex = 0;
        if (mode === "clipboard") Clipboard.refresh();
    }

    function setMode(nextMode) {
        if (mode === nextMode) return;
        mode = nextMode;
        searchInput.forceActiveFocus();
    }

    function cycleMode(delta) {
        const modes = ["apps", "actions", "clipboard"];
        const idx = modes.indexOf(mode);
        const nextIdx = (idx + delta + modes.length) % modes.length;
        setMode(modes[nextIdx]);
    }

    // Modo efetivo (respeita prefixos > e : digitados na busca)
    readonly property string effectiveMode: {
        const raw = searchInput.text;
        if (raw.startsWith(">")) return "actions";
        if (raw.startsWith(":")) return "clipboard";
        return mode;
    }

    onEffectiveModeChanged: {
        if (effectiveMode === "clipboard") Clipboard.refresh();
        resultList.currentIndex = 0;
    }

    readonly property string cleanQuery: {
        const raw = searchInput.text.trim();
        if (raw.startsWith(">") || raw.startsWith(":") || raw.startsWith("=")) {
            return raw.slice(1).trim();
        }
        return raw;
    }

    // --- Calculadora segura em JS (latência zero) ---
    function evalMath(rawInput) {
        const trimmed = (rawInput || "").trim();
        if (!trimmed) return null;

        const explicit = trimmed.startsWith("=");
        let expr = explicit ? trimmed.slice(1).trim() : trimmed;
        if (!expr) return null;

        // Sem prefixo '=', exige pelo menos um dígito e um operador/função matemática
        if (!explicit) {
            if (!/\d/.test(expr)) return null;
            if (!/[+\-*/%^()]|\b(sqrt|abs|round|floor|ceil|sin|cos|tan|log|pow|min|max|pi)\b/i.test(expr)) {
                return null;
            }
        }

        // Normaliza vírgula decimal simples e ^ para potência
        let normalized = expr.replace(/(\d),(\d)/g, "$1.$2").replace(/\^/g, "**");

        // Valida apenas caracteres e identificadores matemáticos permitidos
        const stripped = normalized.replace(/\b(sqrt|abs|round|floor|ceil|sin|cos|tan|log|pow|min|max|pi|e)\b/gi, "");
        if (!/^[\d\s+\-*/%().,]+$/.test(stripped)) return null;

        try {
            const fn = new Function(
                "sqrt", "abs", "round", "floor", "ceil", "sin", "cos", "tan", "log", "pow", "min", "max", "pi", "PI", "e", "E",
                "return (" + normalized + ");"
            );
            const val = fn(
                Math.sqrt, Math.abs, Math.round, Math.floor, Math.ceil,
                Math.sin, Math.cos, Math.tan, Math.log10 || Math.log, Math.pow,
                Math.min, Math.max, Math.PI, Math.PI, Math.E, Math.E
            );
            if (typeof val !== "number" || !isFinite(val)) return null;
            const rounded = Math.round(val * 1e10) / 1e10;
            return {
                expr: expr,
                result: String(rounded),
                explicit: explicit
            };
        } catch (err) {
            return null;
        }
    }

    readonly property var calcResult: (effectiveMode === "apps" && Settings.launcherCalcEnabled) ? evalMath(searchInput.text) : null

    // --- Busca Fuzzy com pontuação ---
    function fuzzyScore(text, query) {
        if (!text || !query) return 0;
        const t = text.toLowerCase();
        const q = query.toLowerCase();
        if (t === q) return 1000;
        if (t.startsWith(q)) return 800 - t.length * 0.1;

        const wordIdx = t.indexOf(" " + q);
        if (wordIdx >= 0) return 650 - wordIdx;

        const subIdx = t.indexOf(q);
        if (subIdx >= 0) return 500 - subIdx;

        // Subsequência fuzzy (ex: "vsc" -> "Visual Studio Code")
        let qi = 0;
        let score = 0;
        let streak = 0;
        for (let ti = 0; ti < t.length && qi < q.length; ti++) {
            if (t[ti] === q[qi]) {
                qi++;
                streak++;
                score += 12 + streak * 8;
                if (ti === 0 || t[ti - 1] === " " || t[ti - 1] === "-" || t[ti - 1] === ".") {
                    score += 18;
                }
            } else {
                streak = 0;
            }
        }
        return qi === q.length ? score : 0;
    }

    function isAppRunning(appId) {
        if (!appId) return false;
        const wins = Niri.windows || [];
        for (let i = 0; i < wins.length; i++) {
            if (Apps.matchesAppId(appId, wins[i].app_id)) return true;
        }
        return false;
    }

    // --- Lista de Aplicativos filtrada ---
    readonly property var filteredApps: {
        if (effectiveMode !== "apps") return [];
        const q = cleanQuery.toLowerCase();
        const all = (DesktopEntries.applications.values || []).filter(e => e && !e.noDisplay);

        if (q === "") {
            return all.slice().sort((a, b) => {
                const ap = Apps.isPinned(a.id) ? 0 : 1;
                const bp = Apps.isPinned(b.id) ? 0 : 1;
                if (ap !== bp) return ap - bp;
                return (a.name || "").localeCompare(b.name || "");
            });
        }

        const scored = [];
        for (let i = 0; i < all.length; i++) {
            const e = all[i];
            const sName = fuzzyScore(e.name || "", q) * 1.4;
            const sGen = fuzzyScore(e.genericName || "", q) * 0.9;
            const sId = fuzzyScore(e.id || "", q) * 0.85;
            const sCom = fuzzyScore(e.comment || "", q) * 0.6;
            const best = Math.max(sName, sGen, sId, sCom);
            if (best > 0) {
                scored.push({ entry: e, score: best });
            }
        }
        scored.sort((a, b) => b.score - a.score || (a.entry.name || "").localeCompare(b.entry.name || ""));
        return scored.map(x => x.entry);
    }

    // --- Ações Rápidas do Sistema ---
    readonly property var allActions: [
        { id: "settings",   name: "Abrir Configurações do Shell",   subtitle: "Aparência, Ilha Dinâmica, Dock e atalhos",   icon: "settings",     keywords: "config preferencias tema" },
        { id: "wallpaper",  name: "Abrir Galeria de Wallpapers",    subtitle: "Trocar papel de parede e paleta Matugen",    icon: "image",        keywords: "wallpaper fundo matugen cores tema" },
        { id: "wall_rand",  name: "Wallpaper Aleatório + Matugen",  subtitle: "Sortear papel de parede e atualizar cores",  icon: "shuffle",      keywords: "wallpaper aleatorio matugen random" },
        { id: "island",     name: "Abrir Painel de Controle",       subtitle: "Expandir Ilha Dinâmica",                     icon: "island",       keywords: "controle ilha audio wifi" },
        { id: "shot_reg",   name: "Captura de Região",              subtitle: "Selecionar área da tela (Niri)",             icon: "screenshot",   keywords: "print screenshot recorte" },
        { id: "shot_scr",   name: "Captura de Tela Inteira",        subtitle: "Salvar monitor atual",                       icon: "monitor",      keywords: "print screenshot tela" },
        { id: "shot_win",   name: "Captura de Janela",              subtitle: "Capturar janela em foco",                    icon: "overview",     keywords: "print screenshot janela" },
        { id: "record",     name: Activities.recording ? "Parar Gravação de Tela" : "Iniciar Gravação de Tela", subtitle: Activities.recording ? "Encerrar gravação ativa" : "Gravar tela em vídeo", icon: Activities.recording ? "stop" : "record", keywords: "gravar video tela rec" },
        { id: "dnd",        name: Notifications.dnd ? "Desativar Não Perturbe" : "Ativar Não Perturbe", subtitle: "Silenciar popups de notificação", icon: Notifications.dnd ? "bell" : "bell_off", keywords: "silenciar notificacoes dnd" },
        { id: "nightlight", name: System.nightLightActive ? "Desativar Luz Noturna" : "Ativar Luz Noturna", subtitle: "Filtro de luz azul (wlsunset)", icon: "nightlight", keywords: "noite filtro cor" },
        { id: "caffeine",   name: System.caffeineActive ? "Desativar Cafeína" : "Ativar Cafeína", subtitle: "Impedir suspensão automática", icon: "coffee", keywords: "acordado energia tela" },
        { id: "power_prof", name: "Alternar Perfil de Energia",     subtitle: "Atual: " + System.powerProfile,              icon: "power_profile", keywords: "desempenho bateria economia" },
        { id: "trash",      name: "Abrir Lixeira",                  subtitle: Trash.count > 0 ? (Trash.count + " itens na lixeira") : "Lixeira vazia", icon: "trash_can", keywords: "lixo arquivos" },
        { id: "session",    name: "Menu de Sessão & Energia",       subtitle: "Bloquear, suspender, reiniciar ou sair",     icon: "power",        keywords: "energia power menu sessao sair" },
        { id: "lock",       name: "Bloquear Sessão",                subtitle: "Tela de bloqueio nativa (PAM)",              icon: "lock",         keywords: "travar senha lock" },
        { id: "suspend",    name: "Suspender Sistema",              subtitle: "Entrar em modo de espera",                   icon: "sleep",        keywords: "dormir suspender sleep" },
        { id: "reboot",     name: "Reiniciar Computador",           subtitle: "Reinicialização imediata",                   icon: "reboot",       keywords: "restart reiniciar", danger: true },
        { id: "poweroff",   name: "Desligar Computador",            subtitle: "Encerrar sistema",                           icon: "power",        keywords: "shutdown desligar", danger: true }
    ]

    readonly property var filteredActions: {
        if (effectiveMode !== "actions") return [];
        const q = cleanQuery.toLowerCase();
        if (q === "") return allActions;
        const scored = [];
        for (let i = 0; i < allActions.length; i++) {
            const a = allActions[i];
            const score = Math.max(
                fuzzyScore(a.name, q) * 1.3,
                fuzzyScore(a.subtitle, q) * 0.8,
                fuzzyScore(a.keywords || "", q) * 0.9
            );
            if (score > 0) scored.push({ action: a, score: score });
        }
        scored.sort((a, b) => b.score - a.score);
        return scored.map(x => x.action);
    }

    // --- Histórico do Clipboard filtrado ---
    readonly property var filteredClipboard: {
        if (effectiveMode !== "clipboard") return [];
        const q = cleanQuery.toLowerCase();
        const list = Clipboard.entries || [];
        if (q === "") return list;
        return list.filter(item => (item.preview || "").toLowerCase().includes(q));
    }

    readonly property var currentModel: {
        if (effectiveMode === "actions") return filteredActions;
        if (effectiveMode === "clipboard") return filteredClipboard;
        return filteredApps;
    }

    function executeAction(actionId) {
        launcherWindow.requestClose();
        switch (actionId) {
            case "settings":   launcherWindow.openSettings(); break;
            case "wallpaper":  launcherWindow.openWallpaper(); break;
            case "wall_rand":  Wallpaper.randomWallpaper(); break;
            case "island":     launcherWindow.openIsland(); break;
            case "shot_reg":   Niri.screenshotRegion(); break;
            case "shot_scr":   Niri.screenshotScreen(); break;
            case "shot_win":   Niri.screenshotWindow(); break;
            case "record":     Activities.toggleRecording(); break;
            case "dnd":        Notifications.toggleDnd(); break;
            case "nightlight": System.toggleNightLight(); break;
            case "caffeine":   System.toggleCaffeine(); break;
            case "power_prof": System.cyclePowerProfile(); break;
            case "trash":      Trash.openTrash(); break;
            case "session":    launcherWindow.openSession(); break;
            case "lock":       launcherWindow.openLock(); break;
            case "suspend":    System.suspendSession(); break;
            case "reboot":     System.rebootSession(); break;
            case "poweroff":   System.poweroffSession(); break;
        }
    }

    function copyCalcResult() {
        if (!calcResult) return;
        Clipboard.copyText(calcResult.result);
        calcCopied = true;
        calcCopyResetTimer.restart();
    }

    Timer {
        id: calcCopyResetTimer
        interval: 900
        onTriggered: {
            launcherWindow.calcCopied = false;
            launcherWindow.requestClose();
        }
    }

    function activateCurrent() {
        // Se for cálculo explícito (=...) ou não há apps na lista mas há resultado de cálculo
        if (effectiveMode === "apps" && calcResult && (calcResult.explicit || filteredApps.length === 0)) {
            copyCalcResult();
            return;
        }

        const list = currentModel;
        if (!list || list.length === 0) return;
        const idx = Math.max(0, Math.min(resultList.currentIndex, list.length - 1));
        const item = list[idx];
        if (!item) return;

        if (effectiveMode === "apps") {
            item.execute();
            launcherWindow.requestClose();
        } else if (effectiveMode === "actions") {
            executeAction(item.id);
        } else if (effectiveMode === "clipboard") {
            Clipboard.copyEntry(item.rawLine);
            launcherWindow.requestClose();
        }
    }

    // Scrim escuro suave
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.52 * launcherWindow.openProgress)

        MouseArea {
            anchors.fill: parent
            enabled: launcherWindow.active
            onClicked: launcherWindow.requestClose()
        }
    }

    // Card central na estética Dark Island
    Rectangle {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -24 + (1.0 - launcherWindow.openProgress) * 16

        width: Math.min(Settings.launcherWidth, parent.width - 48)
        height: Math.min(540, Math.max(240,
            138
            + (launcherWindow.calcResult ? 62 : 0)
            + Math.min(Math.max(launcherWindow.currentModel.length, 1), 6) * 54
            + 34
        ))
        radius: 22
        color: Tokens.islandBg
        border.width: 1
        border.color: Tokens.islandBorder
        clip: true
        opacity: launcherWindow.openProgress
        scale: 0.96 + 0.04 * launcherWindow.openProgress

        Behavior on height {
            NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
        }

        // Bloqueia cliques internos de fechar o modal
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // 1. Barra de busca principal
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 48
                radius: 14
                color: Tokens.islandCardBg
                border.width: 1
                border.color: searchInput.activeFocus
                    ? Colors.withAlpha(Colors.primary, 0.55)
                    : Qt.rgba(1, 1, 1, 0.08)

                Behavior on border.color { ColorAnimation { duration: Tokens.animFast } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 10
                    spacing: 10

                    M3Icon {
                        name: {
                            if (launcherWindow.calcResult && launcherWindow.calcResult.explicit) return "calculator";
                            if (launcherWindow.effectiveMode === "actions") return "bolt";
                            if (launcherWindow.effectiveMode === "clipboard") return "clipboard";
                            return "search";
                        }
                        size: 18
                        color: Colors.primary
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        color: Tokens.islandText
                        selectionColor: Colors.primaryContainer
                        selectedTextColor: Colors.onPrimaryContainerColor
                        font.family: Tokens.fontFamily
                        font.pixelSize: 15
                        font.weight: Font.Medium
                        clip: true

                        Text {
                            visible: searchInput.text === ""
                            text: {
                                if (launcherWindow.effectiveMode === "actions") return "Buscar ações rápidas do sistema...";
                                if (launcherWindow.effectiveMode === "clipboard") return "Filtrar histórico da área de transferência...";
                                return "Buscar apps, =calc, >ações, :clipboard...";
                            }
                            color: Qt.rgba(1, 1, 1, 0.36)
                            font.family: Tokens.fontFamily
                            font.pixelSize: 14
                            elide: Text.ElideRight
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        onTextChanged: {
                            resultList.currentIndex = 0;
                            launcherWindow.confirmClearClip = false;
                        }

                        Keys.onEscapePressed: launcherWindow.requestClose()
                        Keys.onTabPressed: event => {
                            event.accepted = true;
                            launcherWindow.cycleMode(1);
                        }
                        Keys.onBacktabPressed: event => {
                            event.accepted = true;
                            launcherWindow.cycleMode(-1);
                        }
                        Keys.onUpPressed: {
                            if (resultList.count > 0) {
                                resultList.currentIndex = (resultList.currentIndex - 1 + resultList.count) % resultList.count;
                                resultList.positionViewAtIndex(resultList.currentIndex, ListView.Contain);
                            }
                        }
                        Keys.onDownPressed: {
                            if (resultList.count > 0) {
                                resultList.currentIndex = (resultList.currentIndex + 1) % resultList.count;
                                resultList.positionViewAtIndex(resultList.currentIndex, ListView.Contain);
                            }
                        }
                        Keys.onReturnPressed: launcherWindow.activateCurrent()
                        Keys.onEnterPressed: launcherWindow.activateCurrent()
                    }

                    // Botão limpar busca
                    Rectangle {
                        visible: searchInput.text !== ""
                        implicitWidth: 26
                        implicitHeight: 26
                        radius: 13
                        color: Tokens.islandCardAltBg

                        M3StateLayer {
                            hovered: clearMouse.containsMouse
                            pressed: clearMouse.pressed
                            stateColor: Tokens.islandText
                        }

                        M3Icon {
                            anchors.centerIn: parent
                            name: "close"
                            size: 13
                            color: Tokens.islandSubtext
                        }

                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchInput.text = "";
                                searchInput.forceActiveFocus();
                            }
                        }
                    }

                    // Badge ESC
                    Rectangle {
                        implicitWidth: 34
                        implicitHeight: 22
                        radius: 6
                        color: Qt.rgba(1, 1, 1, 0.05)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)

                        Text {
                            anchors.centerIn: parent
                            text: "ESC"
                            color: Tokens.islandSubtext
                            font.family: Tokens.fontMono
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }

            // 2. Barra de modos (Apps | Ações | Clipboard) + botão Limpar Clipboard
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { id: "apps",      label: "Apps",      icon: "apps",      prefix: "" },
                        { id: "actions",   label: "Ações",     icon: "bolt",      prefix: ">" },
                        { id: "clipboard", label: "Clipboard", icon: "clipboard", prefix: ":" }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property bool selected: launcherWindow.effectiveMode === modelData.id

                        implicitWidth: modeRow.implicitWidth + 20
                        implicitHeight: 30
                        radius: 10
                        color: selected ? Colors.withAlpha(Colors.primary, 0.18) : Tokens.islandCardBg
                        border.width: 1
                        border.color: selected ? Colors.withAlpha(Colors.primary, 0.45) : Qt.rgba(1, 1, 1, 0.06)

                        Behavior on color { ColorAnimation { duration: Tokens.animInstant } }

                        M3StateLayer {
                            hovered: modeMouse.containsMouse && !parent.selected
                            pressed: modeMouse.pressed
                            stateColor: Tokens.islandText
                        }

                        RowLayout {
                            id: modeRow
                            anchors.centerIn: parent
                            spacing: 6

                            M3Icon {
                                name: modelData.icon
                                size: 13
                                color: parent.parent.selected ? Colors.primary : Tokens.islandSubtext
                            }

                            Text {
                                text: modelData.label
                                color: parent.parent.selected ? Tokens.islandText : Tokens.islandSubtext
                                font.family: Tokens.fontFamily
                                font.pixelSize: 12
                                font.weight: parent.parent.selected ? Font.DemiBold : Font.Medium
                            }

                            Text {
                                visible: modelData.prefix !== ""
                                text: modelData.prefix
                                color: Qt.rgba(1, 1, 1, 0.30)
                                font.family: Tokens.fontMono
                                font.pixelSize: 10
                            }
                        }

                        MouseArea {
                            id: modeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                // Remove prefixo de outro modo se houver
                                if (searchInput.text.startsWith(">") || searchInput.text.startsWith(":")) {
                                    searchInput.text = searchInput.text.slice(1).trim();
                                }
                                launcherWindow.setMode(modelData.id);
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Botão Limpar Tudo (2 passos) quando em modo Clipboard
                Rectangle {
                    visible: launcherWindow.effectiveMode === "clipboard" && Clipboard.entries.length > 0
                    implicitWidth: clearClipLabel.implicitWidth + 20
                    implicitHeight: 28
                    radius: 9
                    color: launcherWindow.confirmClearClip
                        ? Colors.withAlpha(Colors.error, 0.24)
                        : Qt.rgba(1, 1, 1, 0.05)
                    border.width: 1
                    border.color: launcherWindow.confirmClearClip
                        ? Colors.withAlpha(Colors.error, 0.55)
                        : Qt.rgba(1, 1, 1, 0.08)

                    Text {
                        id: clearClipLabel
                        anchors.centerIn: parent
                        text: launcherWindow.confirmClearClip ? "Confirmar limpeza?" : "Limpar tudo"
                        color: launcherWindow.confirmClearClip ? Colors.error : Tokens.islandSubtext
                        font.family: Tokens.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!Settings.clipboardConfirmClear || launcherWindow.confirmClearClip) {
                                Clipboard.clearAll();
                                launcherWindow.confirmClearClip = false;
                            } else {
                                launcherWindow.confirmClearClip = true;
                            }
                        }
                    }
                }
            }

            // 3. Banner inline da Calculadora (quando há expressão válida)
            Rectangle {
                visible: launcherWindow.calcResult !== null
                Layout.fillWidth: true
                implicitHeight: 54
                radius: 14
                color: Colors.withAlpha(Colors.primary, 0.14)
                border.width: 1
                border.color: Colors.withAlpha(Colors.primary, 0.42)

                M3StateLayer {
                    hovered: calcMouse.containsMouse
                    pressed: calcMouse.pressed
                    stateColor: Colors.primary
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 12

                    Rectangle {
                        implicitWidth: 34
                        implicitHeight: 34
                        radius: 10
                        color: Colors.withAlpha(Colors.primary, 0.22)

                        M3Icon {
                            anchors.centerIn: parent
                            name: launcherWindow.calcCopied ? "check" : "calculator"
                            size: 17
                            color: Colors.primary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            text: launcherWindow.calcResult ? ("= " + launcherWindow.calcResult.result) : ""
                            color: Tokens.islandText
                            font.family: Tokens.fontMono
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: launcherWindow.calcCopied
                                ? "Resultado copiado para a área de transferência"
                                : (launcherWindow.calcResult ? launcherWindow.calcResult.expr : "")
                            color: launcherWindow.calcCopied ? Colors.primary : Tokens.islandSubtext
                            font.family: Tokens.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Rectangle {
                        implicitWidth: copyHintRow.implicitWidth + 14
                        implicitHeight: 24
                        radius: 7
                        color: Qt.rgba(1, 1, 1, 0.08)

                        RowLayout {
                            id: copyHintRow
                            anchors.centerIn: parent
                            spacing: 4

                            M3Icon {
                                name: "copy"
                                size: 11
                                color: Tokens.islandText
                            }

                            Text {
                                text: "Copiar"
                                color: Tokens.islandText
                                font.family: Tokens.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }
                    }
                }

                MouseArea {
                    id: calcMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: launcherWindow.copyCalcResult()
                }
            }

            // 4. Lista de resultados (Apps / Ações / Clipboard)
            ListView {
                id: resultList
                visible: launcherWindow.currentModel.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: launcherWindow.currentModel
                currentIndex: 0
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: itemRow
                    required property var modelData
                    required property int index

                    readonly property bool isCurrent: index === resultList.currentIndex
                    readonly property string rowMode: launcherWindow.effectiveMode
                    readonly property bool pinned: rowMode === "apps" && Apps.isPinned(modelData.id)
                    readonly property bool running: rowMode === "apps" && launcherWindow.isAppRunning(modelData.id)

                    width: ListView.view ? ListView.view.width : 0
                    height: 50
                    radius: 12
                    color: isCurrent ? Tokens.islandCardAltBg : "transparent"
                    border.width: isCurrent ? 1 : 0
                    border.color: isCurrent ? Qt.rgba(1, 1, 1, 0.10) : "transparent"

                    Behavior on color { ColorAnimation { duration: Tokens.animInstant } }

                    // Indicador lateral sutil no item selecionado
                    Rectangle {
                        visible: itemRow.isCurrent
                        anchors.left: parent.left
                        anchors.leftMargin: 3
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: 22
                        radius: 2
                        color: (itemRow.rowMode === "actions" && itemRow.modelData.danger) ? Colors.error : Colors.primary
                    }

                    M3StateLayer {
                        hovered: rowMouse.containsMouse && !itemRow.isCurrent
                        pressed: rowMouse.pressed
                        stateColor: Tokens.islandText
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        spacing: 12

                        // Ícone (App / Ação / Clipboard)
                        Item {
                            implicitWidth: 32
                            implicitHeight: 32

                            IconImage {
                                visible: itemRow.rowMode === "apps"
                                anchors.centerIn: parent
                                source: itemRow.rowMode === "apps"
                                    ? Apps.iconForEntry(itemRow.modelData)
                                    : ""
                                implicitSize: 30
                            }

                            Rectangle {
                                visible: itemRow.rowMode !== "apps"
                                anchors.fill: parent
                                radius: 9
                                color: {
                                    if (itemRow.rowMode === "actions" && itemRow.modelData.danger) {
                                        return Colors.withAlpha(Colors.error, 0.16);
                                    }
                                    return itemRow.isCurrent
                                        ? Colors.withAlpha(Colors.primary, 0.18)
                                        : Tokens.islandCardBg;
                                }

                                M3Icon {
                                    anchors.centerIn: parent
                                    name: itemRow.rowMode === "actions"
                                        ? (itemRow.modelData.icon || "bolt")
                                        : (itemRow.modelData.isImage ? "screenshot" : "clipboard")
                                    size: 16
                                    color: {
                                        if (itemRow.rowMode === "actions" && itemRow.modelData.danger) return Colors.error;
                                        return itemRow.isCurrent ? Colors.primary : Tokens.islandSubtext;
                                    }
                                }
                            }

                            // Ponto indicador de app aberto
                            Rectangle {
                                visible: itemRow.running && Settings.launcherShowRunningDot
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                width: 8
                                height: 8
                                radius: 4
                                color: Colors.primary
                                border.width: 1.5
                                border.color: Tokens.islandBg
                            }
                        }

                        // Título + Subtítulo
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: {
                                    if (itemRow.rowMode === "apps") return itemRow.modelData.name || itemRow.modelData.id || "";
                                    if (itemRow.rowMode === "actions") return itemRow.modelData.name || "";
                                    return itemRow.modelData.preview || "";
                                }
                                color: (itemRow.rowMode === "actions" && itemRow.modelData.danger)
                                    ? Colors.error
                                    : Tokens.islandText
                                font.family: itemRow.rowMode === "clipboard" ? Tokens.fontMono : Tokens.fontFamily
                                font.pixelSize: itemRow.rowMode === "clipboard" ? 12 : 13
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                visible: text !== ""
                                text: {
                                    if (itemRow.rowMode === "apps") return itemRow.modelData.genericName || itemRow.modelData.comment || "";
                                    if (itemRow.rowMode === "actions") return itemRow.modelData.subtitle || "";
                                    return itemRow.modelData.isImage ? "Imagem na área de transferência" : ("ID #" + itemRow.modelData.id);
                                }
                                color: Tokens.islandSubtext
                                font.family: Tokens.fontFamily
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        // Botão Fixar/Desafixar na Dock (modo Apps)
                        Rectangle {
                            visible: itemRow.rowMode === "apps" && (itemRow.isCurrent || rowMouse.containsMouse || itemRow.pinned)
                            implicitWidth: 28
                            implicitHeight: 28
                            radius: 8
                            color: pinMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                            z: 2

                            M3Icon {
                                anchors.centerIn: parent
                                name: itemRow.pinned ? "pin" : "unpin"
                                size: 13
                                color: itemRow.pinned ? Colors.primary : Tokens.islandSubtext
                            }

                            MouseArea {
                                id: pinMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    mouse.accepted = true;
                                    Apps.togglePin(itemRow.modelData.id);
                                }
                            }
                        }

                        // Botão Apagar entrada (modo Clipboard)
                        Rectangle {
                            visible: itemRow.rowMode === "clipboard" && (itemRow.isCurrent || rowMouse.containsMouse)
                            implicitWidth: 28
                            implicitHeight: 28
                            radius: 8
                            color: delClipMouse.containsMouse ? Colors.withAlpha(Colors.error, 0.22) : "transparent"
                            z: 2

                            M3Icon {
                                anchors.centerIn: parent
                                name: "close"
                                size: 13
                                color: delClipMouse.containsMouse ? Colors.error : Tokens.islandSubtext
                            }

                            MouseArea {
                                id: delClipMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    mouse.accepted = true;
                                    Clipboard.deleteEntry(itemRow.modelData.rawLine);
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: resultList.currentIndex = itemRow.index
                        onClicked: {
                            resultList.currentIndex = itemRow.index;
                            launcherWindow.activateCurrent();
                        }
                    }
                }
            }

            // 5. Estado vazio
            Item {
                visible: launcherWindow.currentModel.length === 0 && !launcherWindow.calcResult
                Layout.fillWidth: true
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 8

                    M3Icon {
                        Layout.alignment: Qt.AlignHCenter
                        name: launcherWindow.effectiveMode === "clipboard" ? "clipboard" : "search"
                        size: 24
                        color: Qt.rgba(1, 1, 1, 0.32)
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: {
                            if (launcherWindow.effectiveMode === "clipboard") {
                                if (!Clipboard.available) return "cliphist não encontrado no sistema";
                                if (Clipboard.loading) return "Carregando histórico...";
                                return "Histórico da área de transferência vazio";
                            }
                            if (launcherWindow.effectiveMode === "actions") return "Nenhuma ação correspondente";
                            return "Nenhum aplicativo encontrado";
                        }
                        color: Tokens.islandSubtext
                        font.family: Tokens.fontFamily
                        font.pixelSize: 13
                    }
                }
            }

            // 6. Rodapé com atalhos de teclado e contador
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 26
                radius: 8
                color: Qt.rgba(1, 1, 1, 0.03)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 14

                    Text {
                        text: "↑↓ Navegar   ↵ Executar   Tab Modo   = Calc"
                        color: Qt.rgba(1, 1, 1, 0.36)
                        font.family: Tokens.fontMono
                        font.pixelSize: 10
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: launcherWindow.currentModel.length + (launcherWindow.currentModel.length === 1 ? " item" : " itens")
                        color: Qt.rgba(1, 1, 1, 0.40)
                        font.family: Tokens.fontMono
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
}
