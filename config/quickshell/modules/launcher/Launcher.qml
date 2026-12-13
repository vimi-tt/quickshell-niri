import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "../../theme"
import "../../components"
import "../../services"
import "SpotlightCalc.js" as Calc
import "SpotlightEmojiData.js" as EmojiData

PanelWindow {
    id: launcherWindow

    property bool active: false
    property string initialMode: "apps" // "apps" | "files" | "actions" | "clipboard" | "wallpapers"
    signal requestClose()
    signal openSettings()
    signal openIsland()
    signal openWallpaper()
    signal openSession()
    signal openLock()

    property string mode: "apps"
    property bool confirmClearClip: false
    property bool calcCopied: false
    property string statusToast: ""

    // --- Dados persistentes do Spotlight (uso de apps, índice de arquivos, todos) ---
    readonly property string homeDir: Quickshell.env("HOME") || "/home/vimi"
    readonly property string cacheDir: homeDir + "/.cache/quickshell"
    readonly property string usageFile: cacheDir + "/spotlight_app_usage.json"
    readonly property string fileIndexCache: cacheDir + "/spotlight_file_index.txt"
    readonly property string todosFile: cacheDir + "/spotlight_todos.json"

    property var appUsage: ({})
    property var fileIndex: []
    property bool indexReady: false
    property var todos: []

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

    Component.onCompleted: {
        loadUsageProc.running = true;
        loadTodosProc.running = true;
        loadFileIndexProc.running = true;
    }

    onActiveChanged: {
        if (active) {
            mode = initialMode || "apps";
            searchInput.text = "";
            confirmClearClip = false;
            calcCopied = false;
            statusToast = "";
            resultList.currentIndex = 0;
            if (mode === "clipboard") Clipboard.refresh();
            if (mode === "wallpapers" && Wallpaper.wallpapers.length === 0) Wallpaper.refreshList();
            searchInput.forceActiveFocus();
        }
    }

    onModeChanged: {
        confirmClearClip = false;
        resultList.currentIndex = 0;
        if (mode === "clipboard") Clipboard.refresh();
        if (mode === "wallpapers" && Wallpaper.wallpapers.length === 0) Wallpaper.refreshList();
    }

    function setMode(nextMode) {
        if (mode === nextMode) return;
        mode = nextMode;
        searchInput.forceActiveFocus();
    }

    function cycleMode(delta) {
        const modes = ["apps", "files", "actions", "clipboard", "wallpapers"];
        const idx = modes.indexOf(mode);
        const nextIdx = (idx + delta + modes.length) % modes.length;
        setMode(modes[nextIdx]);
    }

    function showToast(msg) {
        statusToast = msg;
        toastResetTimer.restart();
    }

    Timer {
        id: toastResetTimer
        interval: 1200
        onTriggered: launcherWindow.statusToast = ""
    }

    // --- Persistência: Uso de Apps ---
    Process {
        id: loadUsageProc
        command: ["sh", "-c", "cat \"$1\" 2>/dev/null || echo '{}'", "_", launcherWindow.usageFile]
        stdout: StdioCollector {
            onStreamFinished: {
                try { launcherWindow.appUsage = JSON.parse((text || "{}").trim() || "{}"); }
                catch (e) { launcherWindow.appUsage = {}; }
            }
        }
    }

    function recordAppUsage(entry) {
        if (!entry || !entry.name) return;
        const next = Object.assign({}, appUsage);
        next[entry.name] = (next[entry.name] || 0) + 1;
        appUsage = next;
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$(dirname \"$2\")\" && printf '%s\\n' \"$1\" > \"$2\"",
            "_", JSON.stringify(next), usageFile
        ]);
    }

    // --- Persistência: Todos (>todo / >+) ---
    Process {
        id: loadTodosProc
        command: ["sh", "-c", "cat \"$1\" 2>/dev/null || echo '[]'", "_", launcherWindow.todosFile]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse((text || "[]").trim() || "[]");
                    launcherWindow.todos = Array.isArray(parsed) ? parsed : [];
                } catch (e) {
                    launcherWindow.todos = [];
                }
            }
        }
    }

    function saveTodos(list) {
        todos = list;
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$(dirname \"$2\")\" && printf '%s\\n' \"$1\" > \"$2\"",
            "_", JSON.stringify(list), todosFile
        ]);
    }

    function addTodo(text) {
        const t = (text || "").trim();
        if (!t) return;
        const next = [{ id: Date.now() + "_" + Math.floor(Math.random() * 1000), text: t, done: false }].concat(todos);
        saveTodos(next);
    }

    function toggleTodo(id) {
        const next = todos.map(t => t.id === id ? { id: t.id, text: t.text, done: !t.done } : t);
        saveTodos(next);
    }

    function removeTodo(id) {
        const next = todos.filter(t => t.id !== id);
        saveTodos(next);
    }

    // --- Indexação de Arquivos (Spotlight) ---
    function applyFileIndex(raw) {
        const lines = (raw || "").trim().split("\n");
        const out = [];
        for (let i = 0; i < lines.length; i++) {
            if (lines[i]) out.push(lines[i]);
        }
        fileIndex = out;
        indexReady = true;
    }

    Process {
        id: loadFileIndexProc
        command: ["sh", "-c", "[ -s \"$1\" ] && cat \"$1\" || echo '__EMPTY__'", "_", launcherWindow.fileIndexCache]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (raw === "" || raw === "__EMPTY__") {
                    reindexFilesProc.running = true;
                } else {
                    launcherWindow.applyFileIndex(raw);
                }
            }
        }
    }

    Process {
        id: reindexFilesProc
        command: [
            "bash", "-c",
            "mkdir -p \"$1\" && find \"$2\" " +
            "-not -path '*/.*' -not -path '*/node_modules/*' -not -path '*/.git/*' " +
            "-not -path '*/target/*' -not -path '*/dist/*' -not -path '*/__pycache__/*' " +
            "-type f -printf '%T@ %p\\n' 2>/dev/null | sort -rn | cut -d' ' -f2- | head -n 8000 | tee \"$3\"",
            "_", launcherWindow.cacheDir, launcherWindow.homeDir, launcherWindow.fileIndexCache
        ]
        stdout: StdioCollector {
            onStreamFinished: launcherWindow.applyFileIndex(text)
        }
    }

    Timer {
        interval: 15 * 60 * 1000
        running: true
        repeat: true
        onTriggered: if (!reindexFilesProc.running) reindexFilesProc.running = true
    }

    function searchFiles(query, limit) {
        const q = (query || "").trim().toLowerCase();
        if (q === "") return fileIndex.slice(0, limit || 40);
        const out = [];
        for (let i = 0; i < fileIndex.length; i++) {
            const p = fileIndex[i];
            if (p.toLowerCase().indexOf(q) !== -1) {
                out.push(p);
                if (out.length >= (limit || 40)) break;
            }
        }
        return out;
    }

    function runShellCommand(cmd) {
        const c = (cmd || "").trim();
        if (!c) return;
        const script = "#!/usr/bin/env bash\n" + c + "\nst=$?\necho\nif [ $st -eq 0 ]; then echo '[concluído]'; else echo \"[erro: código $st]\"; fi\nread -r -p 'Pressione Enter para fechar...'\n";
        Quickshell.execDetached([
            "bash", "-c",
            "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/spotlight_shell_run.sh\" && chmod +x \"$1/spotlight_shell_run.sh\" && " +
            "term=$(command -v kitty || command -v foot || command -v alacritty || command -v wezterm || command -v xterm); " +
            "\"$term\" -e \"$1/spotlight_shell_run.sh\"",
            "_", launcherWindow.cacheDir, script
        ]);
    }

    function openWebSearch(query) {
        const q = (query || "").trim();
        if (!q) return;
        Quickshell.execDetached(["xdg-open", "https://www.google.com/search?q=" + encodeURIComponent(q)]);
    }

    // --- Detecção de Sub-comandos Spotlight (>calc, >emoji, >todo, >sh, >search, >wall) ---
    readonly property var calcAliases:   ["calc ", "= "]
    readonly property var searchAliases: ["search ", "? "]
    readonly property var wallAliases:   ["wall", "~"]
    readonly property var emojiAliases:  ["emoji ", ": "]
    readonly property var shellAliases:  ["sh ", "$ "]
    readonly property var todoAliases:   ["todo", "+"]

    function matchAlias(sub, aliases) {
        const low = sub.toLowerCase();
        for (let i = 0; i < aliases.length; i++) {
            const al = aliases[i];
            if (al.endsWith(" ")) {
                if (low.startsWith(al)) return sub.slice(al.length);
            } else {
                if (low === al) return "";
                if (low.startsWith(al + " ")) return sub.slice(al.length + 1);
                if (al.length === 1 && low.startsWith(al)) return sub.slice(1);
            }
        }
        return null;
    }

    // Modo efetivo respeitando prefixos >, :, /, ~
    readonly property string effectiveMode: {
        const raw = searchInput.text;
        if (raw.startsWith(">")) return "actions";
        if (raw.startsWith(":")) return "clipboard";
        if (raw.startsWith("/") || raw.startsWith("~")) return "files";
        return mode;
    }

    onEffectiveModeChanged: {
        if (effectiveMode === "clipboard") Clipboard.refresh();
        resultList.currentIndex = 0;
    }

    readonly property string cleanQuery: {
        const raw = searchInput.text.trim();
        if (raw.startsWith(">") || raw.startsWith(":") || raw.startsWith("=") || raw.startsWith("/") || raw.startsWith("~")) {
            return raw.slice(1).trim();
        }
        return raw;
    }

    // --- Calculadora Científica (SpotlightCalc.js) ---
    function evalMath(rawInput) {
        const trimmed = (rawInput || "").trim();
        if (!trimmed) return null;

        const explicit = trimmed.startsWith("=");
        let expr = explicit ? trimmed.slice(1).trim() : trimmed;
        if (!expr) return null;

        if (!explicit) {
            if (!/\d/.test(expr)) return null;
            if (!/[+\-*/%^()!×÷]|\b(sqrt|cbrt|abs|sin|cos|tan|asin|acos|atan|sinh|cosh|tanh|ln|log|log2|exp|floor|ceil|round|sign|min|max|pow|atan2|hypot|pi|tau|phi)\b/i.test(expr)) {
                return null;
            }
        }

        const res = Calc.evaluate(expr);
        if (!res.ok) return null;
        return {
            expr: expr,
            result: res.display,
            explicit: explicit
        };
    }

    readonly property var calcResult: {
        if (effectiveMode === "apps" && Settings.launcherCalcEnabled) {
            return evalMath(searchInput.text);
        }
        if (effectiveMode === "actions") {
            const sub = searchInput.text.slice(1);
            const rest = matchAlias(sub, calcAliases);
            if (rest !== null && rest.trim() !== "") {
                const res = Calc.evaluate(rest.trim());
                if (res.ok) return { expr: rest.trim(), result: res.display, explicit: true };
            }
        }
        return null;
    }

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

    // --- Ações Rápidas do Sistema (Niri + Quickshell) ---
    readonly property var allActions: [
        { id: "settings",    name: "Abrir Configurações do Shell",   subtitle: "Aparência, Ilha Dinâmica, Dock e atalhos",    icon: "settings",      keywords: "config preferencias tema" },
        { id: "wallpaper",   name: "Abrir Galeria de Wallpapers",    subtitle: "Trocar papel de parede e paleta Matugen",     icon: "image",         keywords: "wallpaper fundo matugen cores tema" },
        { id: "wall_rand",   name: "Wallpaper Aleatório + Matugen",  subtitle: "Sortear papel de parede e atualizar cores",   icon: "shuffle",       keywords: "wallpaper aleatorio matugen random" },
        { id: "island",      name: "Abrir Painel de Controle",       subtitle: "Expandir Ilha Dinâmica",                      icon: "island",        keywords: "controle ilha audio wifi" },
        { id: "shot_reg",    name: "Captura de Região",              subtitle: "Selecionar área da tela (Screenshot)",        icon: "screenshot",    keywords: "print screenshot recorte" },
        { id: "shot_scr",    name: "Captura de Tela Inteira",        subtitle: "Salvar monitor atual",                        icon: "monitor",       keywords: "print screenshot tela" },
        { id: "shot_win",    name: "Captura de Janela",              subtitle: "Capturar janela em foco (Niri)",              icon: "overview",      keywords: "print screenshot janela" },
        { id: "pick_color",  name: "Seletor de Cores (Niri)",        subtitle: "Capturar cor hex da tela",                    icon: "palette",       keywords: "cor color picker hex" },
        { id: "record",      name: Activities.recording ? "Parar Gravação de Tela" : "Iniciar Gravação de Tela", subtitle: Activities.recording ? "Encerrar gravação ativa" : "Gravar tela em vídeo", icon: Activities.recording ? "stop" : "record", keywords: "gravar video tela rec" },
        { id: "dnd",         name: Notifications.dnd ? "Desativar Não Perturbe" : "Ativar Não Perturbe", subtitle: "Silenciar popups de notificação", icon: Notifications.dnd ? "bell" : "bell_off", keywords: "silenciar notificacoes dnd" },
        { id: "nightlight",  name: System.nightLightActive ? "Desativar Luz Noturna" : "Ativar Luz Noturna", subtitle: "Filtro de luz azul (wlsunset)", icon: "nightlight", keywords: "noite filtro cor" },
        { id: "caffeine",    name: System.caffeineActive ? "Desativar Cafeína" : "Ativar Cafeína", subtitle: "Impedir suspensão automática", icon: "coffee", keywords: "acordado energia tela" },
        { id: "power_prof",  name: "Alternar Perfil de Energia",     subtitle: "Atual: " + System.powerProfile,               icon: "power_profile", keywords: "desempenho bateria economia" },
        { id: "reindex",     name: "Reindexar Arquivos",             subtitle: "Atualizar índice de busca do Spotlight",      icon: "refresh",       keywords: "reindexar arquivos indice spotlight" },
        { id: "clear_clip",  name: "Limpar Histórico do Clipboard",  subtitle: "Apagar todas as entradas salvas",             icon: "trash_can",     keywords: "limpar clipboard wipe" },
        { id: "trash",       name: "Abrir Lixeira",                  subtitle: Trash.count > 0 ? (Trash.count + " itens na lixeira") : "Lixeira vazia", icon: "trash_can", keywords: "lixo arquivos" },
        { id: "session",     name: "Menu de Sessão & Energia",       subtitle: "Bloquear, suspender, reiniciar ou sair",      icon: "power",         keywords: "energia power menu sessao sair" },
        { id: "lock",        name: "Bloquear Sessão",                subtitle: "Tela de bloqueio nativa (PAM)",               icon: "lock",          keywords: "travar senha lock" },
        { id: "suspend",     name: "Suspender Sistema",              subtitle: "Entrar em modo de espera",                    icon: "sleep",         keywords: "dormir suspender sleep" },
        { id: "logout",      name: "Encerrar Sessão (Niri)",         subtitle: "Sair do compositor Niri",                     icon: "logout",        keywords: "logout sair sessao", danger: true },
        { id: "reboot_bios", name: "Reiniciar para BIOS / UEFI",     subtitle: "Entrar no setup de firmware",                 icon: "reboot",        keywords: "bios uefi firmware reboot", danger: true },
        { id: "reboot",      name: "Reiniciar Computador",           subtitle: "Reinicialização imediata",                    icon: "reboot",        keywords: "restart reiniciar", danger: true },
        { id: "poweroff",    name: "Desligar Computador",            subtitle: "Encerrar sistema",                            icon: "power",         keywords: "shutdown desligar", danger: true }
    ]

    readonly property var prefixHints: [
        { kind: "hint", name: "Calculadora Científica", subtitle: "Prefixo: >= ou >calc — pi, sin, sqrt, log, ^, !, %", icon: "calculator", targetPrefix: ">calc " },
        { kind: "hint", name: "Pesquisa Web",           subtitle: "Prefixo: >? ou >search — abrir busca no navegador",  icon: "search",     targetPrefix: ">search " },
        { kind: "hint", name: "Wallpapers + Matugen",   subtitle: "Prefixo: >~ ou >wall — trocar papel de parede",      icon: "image",      targetPrefix: ">wall " },
        { kind: "hint", name: "Seletor de Emojis",      subtitle: "Prefixo: >: ou >emoji — buscar e copiar emoji",      icon: "plus",       targetPrefix: ">emoji " },
        { kind: "hint", name: "Comando Shell",          subtitle: "Prefixo: >$ ou >sh — executar comando no terminal",  icon: "terminal",   targetPrefix: ">sh " },
        { kind: "hint", name: "Lista de Tarefas (Todo)",subtitle: "Prefixo: >+ ou >todo — gerenciar tarefas rápidas",   icon: "check",      targetPrefix: ">todo " }
    ]

    // --- Modelos por Modo ---
    readonly property var filteredApps: {
        const q = cleanQuery.toLowerCase();
        const all = (DesktopEntries.applications.values || []).filter(e => e && !e.noDisplay);

        if (q === "") {
            return all.slice().sort((a, b) => {
                const ua = appUsage[a.name] || 0;
                const ub = appUsage[b.name] || 0;
                if (ua !== ub) return ub - ua;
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
                const usageBonus = Math.min(80, (appUsage[e.name] || 0) * 6);
                scored.push({ entry: e, score: best + usageBonus });
            }
        }
        scored.sort((a, b) => b.score - a.score || (a.entry.name || "").localeCompare(b.entry.name || ""));
        return scored.map(x => x.entry);
    }

    function makeFileItem(p) {
        const parts = p.split("/");
        const name = parts[parts.length - 1] || p;
        const dir = parts.slice(0, -1).join("/").replace(homeDir, "~");
        return {
            kind: "file",
            name: name,
            subtitle: dir || "~",
            path: p,
            icon: "folder"
        };
    }

    // --- Lista Unificada (Spotlight) quando digitando no modo Apps ---
    readonly property var unifiedResults: {
        const q = searchInput.text.trim();
        if (q === "") {
            return filteredApps.map(e => ({ kind: "app", entry: e }));
        }

        const out = [];
        const apps = filteredApps.slice(0, 6);
        for (let i = 0; i < apps.length; i++) {
            out.push({ kind: "app", entry: apps[i] });
        }

        const files = searchFiles(q, 5);
        for (let fi = 0; fi < files.length; fi++) {
            out.push(makeFileItem(files[fi]));
        }

        const ql = q.toLowerCase();
        const acts = allActions.filter(a => {
            return fuzzyScore(a.name, ql) > 0 || fuzzyScore(a.keywords || "", ql) > 120;
        }).slice(0, 3);
        for (let ai = 0; ai < acts.length; ai++) {
            out.push({ kind: "action", action: acts[ai] });
        }

        if (!q.startsWith("=")) {
            out.push({
                kind: "web",
                name: "Pesquisar \"" + q + "\" na web",
                subtitle: "Abrir no navegador padrão",
                query: q,
                icon: "open_external"
            });
        }
        return out;
    }

    readonly property var actionModeResults: {
        const rawSub = searchInput.text.startsWith(">") ? searchInput.text.slice(1) : cleanQuery;

        const wallRest = matchAlias(rawSub, wallAliases);
        if (wallRest !== null) {
            const wq = wallRest.trim().toLowerCase();
            return (Wallpaper.wallpapers || [])
                .filter(w => wq === "" || (w.name || "").toLowerCase().includes(wq))
                .map(w => ({ kind: "wallpaper", name: w.name, path: w.path, subtitle: "Aplicar wallpaper + Matugen" }));
        }

        const emojiRest = matchAlias(rawSub, emojiAliases);
        if (emojiRest !== null) {
            const eq = emojiRest.trim().toLowerCase();
            const list = EmojiData.list();
            const out = [];
            for (let i = 0; i < list.length && out.length < 40; i++) {
                const row = list[i];
                if (eq === "" || row[1].toLowerCase().includes(eq) || row[2].toLowerCase().includes(eq)) {
                    out.push({ kind: "emoji", emoji: row[0], name: row[1], subtitle: "Emoji · Enter para copiar" });
                }
            }
            return out;
        }

        const todoRest = matchAlias(rawSub, todoAliases);
        if (todoRest !== null) {
            const task = todoRest.trim();
            if (task !== "") {
                return [{ kind: "todo_add", name: "Adicionar tarefa: \"" + task + "\"", subtitle: "Enter para salvar na lista", text: task, icon: "plus" }];
            }
            if (todos.length === 0) {
                return [{ kind: "hint", name: "Nenhuma tarefa pendente", subtitle: "Digite após >todo para adicionar uma tarefa", icon: "check", targetPrefix: ">todo " }];
            }
            return todos.map(t => ({
                kind: "todo_item",
                todoId: t.id,
                name: t.text,
                done: t.done,
                subtitle: t.done ? "Concluída · Enter para remover" : "Pendente · Enter para concluir",
                icon: "check"
            }));
        }

        const shellRest = matchAlias(rawSub, shellAliases);
        if (shellRest !== null) {
            const cmd = shellRest.trim();
            if (cmd === "") {
                return [{ kind: "hint", name: "Executar comando no terminal", subtitle: "Digite um comando após >sh ", icon: "terminal", targetPrefix: ">sh " }];
            }
            return [{ kind: "shell", name: cmd, subtitle: "Executar no terminal · Enter para rodar", cmd: cmd, icon: "terminal" }];
        }

        const searchRest = matchAlias(rawSub, searchAliases);
        if (searchRest !== null) {
            const sq = searchRest.trim();
            if (sq === "") {
                return [{ kind: "hint", name: "Pesquisar na Web", subtitle: "Digite sua busca após >search ", icon: "search", targetPrefix: ">search " }];
            }
            return [{ kind: "web", name: "Pesquisar \"" + sq + "\"", subtitle: "Abrir busca no navegador", query: sq, icon: "open_external" }];
        }

        const calcRest = matchAlias(rawSub, calcAliases);
        if (calcRest !== null) {
            return [];
        }

        const q = rawSub.trim().toLowerCase();
        let list = [];
        if (q === "") {
            list = prefixHints.slice();
        }
        const scored = [];
        for (let i = 0; i < allActions.length; i++) {
            const a = allActions[i];
            if (q === "") {
                scored.push({ action: a, score: 1 });
            } else {
                const score = Math.max(
                    fuzzyScore(a.name, q) * 1.3,
                    fuzzyScore(a.subtitle, q) * 0.8,
                    fuzzyScore(a.keywords || "", q) * 0.9
                );
                if (score > 0) scored.push({ action: a, score: score });
            }
        }
        if (q !== "") scored.sort((a, b) => b.score - a.score);
        for (let j = 0; j < scored.length; j++) {
            list.push({ kind: "action", action: scored[j].action });
        }
        return list;
    }

    readonly property var currentModel: {
        if (effectiveMode === "actions") return actionModeResults;
        if (effectiveMode === "clipboard") {
            const q = cleanQuery.toLowerCase();
            const list = Clipboard.entries || [];
            const filtered = q === "" ? list : list.filter(item => (item.preview || "").toLowerCase().includes(q));
            return filtered.map(item => ({ kind: "clipboard", clip: item }));
        }
        if (effectiveMode === "files") {
            return searchFiles(cleanQuery, 50).map(p => makeFileItem(p));
        }
        if (effectiveMode === "wallpapers") {
            const q = cleanQuery.toLowerCase();
            return (Wallpaper.wallpapers || [])
                .filter(w => q === "" || (w.name || "").toLowerCase().includes(q))
                .map(w => ({ kind: "wallpaper", name: w.name, path: w.path, subtitle: "Aplicar wallpaper + Matugen" }));
        }
        return unifiedResults;
    }

    function executeAction(actionId) {
        if (actionId === "reindex") {
            if (!reindexFilesProc.running) reindexFilesProc.running = true;
            showToast("Reindexando arquivos em segundo plano...");
            return;
        }
        if (actionId === "clear_clip") {
            Clipboard.clearAll();
            showToast("Histórico do clipboard limpo");
            return;
        }
        launcherWindow.requestClose();
        switch (actionId) {
            case "settings":    launcherWindow.openSettings(); break;
            case "wallpaper":   launcherWindow.openWallpaper(); break;
            case "wall_rand":   Wallpaper.randomWallpaper(); break;
            case "island":      launcherWindow.openIsland(); break;
            case "shot_reg":    Niri.screenshotRegion(); break;
            case "shot_scr":    Niri.screenshotScreen(); break;
            case "shot_win":    Niri.screenshotWindow(); break;
            case "pick_color":  Quickshell.execDetached(["niri", "msg", "pick-color"]); break;
            case "record":      Activities.toggleRecording(); break;
            case "dnd":         Notifications.toggleDnd(); break;
            case "nightlight":  System.toggleNightLight(); break;
            case "caffeine":    System.toggleCaffeine(); break;
            case "power_prof":  System.cyclePowerProfile(); break;
            case "trash":       Trash.openTrash(); break;
            case "session":     launcherWindow.openSession(); break;
            case "lock":        launcherWindow.openLock(); break;
            case "suspend":     System.suspendSession(); break;
            case "logout":      Quickshell.execDetached(["niri", "msg", "action", "quit", "--skip-confirmation"]); break;
            case "reboot_bios": Quickshell.execDetached(["systemctl", "reboot", "--firmware-setup"]); break;
            case "reboot":      System.rebootSession(); break;
            case "poweroff":    System.poweroffSession(); break;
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
        if (calcResult && (calcResult.explicit || currentModel.length === 0)) {
            copyCalcResult();
            return;
        }

        const list = currentModel;
        if (!list || list.length === 0) return;
        const idx = Math.max(0, Math.min(resultList.currentIndex, list.length - 1));
        const item = list[idx];
        if (!item) return;

        switch (item.kind) {
            case "app":
                recordAppUsage(item.entry);
                item.entry.execute();
                launcherWindow.requestClose();
                break;
            case "file":
                Quickshell.execDetached(["xdg-open", item.path]);
                launcherWindow.requestClose();
                break;
            case "action":
                executeAction(item.action.id);
                break;
            case "clipboard":
                Clipboard.copyEntry(item.clip.rawLine);
                launcherWindow.requestClose();
                break;
            case "wallpaper":
                Wallpaper.setWallpaper(item.path);
                launcherWindow.requestClose();
                break;
            case "emoji":
                Clipboard.copyText(item.emoji);
                showToast("Emoji " + item.emoji + " copiado!");
                launcherWindow.requestClose();
                break;
            case "shell":
                runShellCommand(item.cmd);
                launcherWindow.requestClose();
                break;
            case "web":
                openWebSearch(item.query);
                launcherWindow.requestClose();
                break;
            case "todo_add":
                addTodo(item.text);
                searchInput.text = ">todo";
                showToast("Tarefa adicionada!");
                break;
            case "todo_item":
                if (item.done) removeTodo(item.todoId);
                else toggleTodo(item.todoId);
                break;
            case "hint":
                searchInput.text = item.targetPrefix || ">";
                searchInput.forceActiveFocus();
                break;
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

    // Card central na estética Dark Island / Material 3
    Rectangle {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -24 + (1.0 - launcherWindow.openProgress) * 16

        width: Math.min(Math.max(Settings.launcherWidth, 620), parent.width - 48)
        height: Math.min(580, Math.max(250,
            142
            + (launcherWindow.calcResult ? 62 : 0)
            + Math.min(Math.max(launcherWindow.currentModel.length, 1), 7) * 54
            + 34
        ))
        radius: Tokens.radiusXl
        color: Tokens.islandBg
        border.width: 1
        border.color: Tokens.islandBorder
        clip: true
        opacity: launcherWindow.openProgress
        scale: 0.96 + 0.04 * launcherWindow.openProgress

        Behavior on height {
            NumberAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
        }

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
                            if (launcherWindow.effectiveMode === "files") return "folder";
                            if (launcherWindow.effectiveMode === "wallpapers") return "image";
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
                                if (launcherWindow.effectiveMode === "files") return "Buscar arquivos em ~ (" + launcherWindow.fileIndex.length + " indexados)...";
                                if (launcherWindow.effectiveMode === "actions") return "Ações ou >calc, >emoji, >todo, >sh, >wall, >search...";
                                if (launcherWindow.effectiveMode === "clipboard") return "Filtrar histórico da área de transferência...";
                                if (launcherWindow.effectiveMode === "wallpapers") return "Filtrar wallpapers...";
                                return "Spotlight: apps, arquivos, =calc, >ações, :clipboard...";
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

            // 2. Barra de modos Spotlight
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { id: "apps",       label: "Tudo",       icon: "apps",      prefix: "" },
                        { id: "files",      label: "Arquivos",   icon: "folder",    prefix: "/" },
                        { id: "actions",    label: "Ações",      icon: "bolt",      prefix: ">" },
                        { id: "clipboard",  label: "Clipboard",  icon: "clipboard", prefix: ":" },
                        { id: "wallpapers", label: "Wallpapers", icon: "image",     prefix: "" }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property bool selected: launcherWindow.effectiveMode === modelData.id

                        implicitWidth: modeRow.implicitWidth + 18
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
                            spacing: 5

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
                                if (searchInput.text.startsWith(">") || searchInput.text.startsWith(":") || searchInput.text.startsWith("/") || searchInput.text.startsWith("~")) {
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

            // 3. Banner inline da Calculadora Científica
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

            // 4. Lista de resultados (Apps / Arquivos / Ações / Clipboard / Wallpapers / Emojis / Todos)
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
                    readonly property string kind: modelData.kind || "app"
                    readonly property bool isDanger: kind === "action" && !!modelData.action.danger
                    readonly property bool pinned: kind === "app" && Apps.isPinned(modelData.entry.id)
                    readonly property bool running: kind === "app" && launcherWindow.isAppRunning(modelData.entry.id)

                    width: ListView.view ? ListView.view.width : 0
                    height: 50
                    radius: 12
                    color: isCurrent ? Tokens.islandCardAltBg : "transparent"
                    border.width: isCurrent ? 1 : 0
                    border.color: isCurrent ? Qt.rgba(1, 1, 1, 0.10) : "transparent"

                    Behavior on color { ColorAnimation { duration: Tokens.animInstant } }

                    Rectangle {
                        visible: itemRow.isCurrent
                        anchors.left: parent.left
                        anchors.leftMargin: 3
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: 22
                        radius: 2
                        color: itemRow.isDanger ? Colors.error : Colors.primary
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

                        // Ícone / Thumbnail / Emoji
                        Item {
                            implicitWidth: 34
                            implicitHeight: 34

                            IconImage {
                                visible: itemRow.kind === "app"
                                anchors.centerIn: parent
                                source: itemRow.kind === "app" ? Apps.iconForEntry(itemRow.modelData.entry) : ""
                                implicitSize: 30
                            }

                            Rectangle {
                                visible: itemRow.kind === "wallpaper"
                                anchors.fill: parent
                                radius: 8
                                clip: true
                                color: Tokens.islandCardBg

                                Image {
                                    anchors.fill: parent
                                    source: itemRow.kind === "wallpaper" ? ("file://" + itemRow.modelData.path) : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    sourceSize.width: 96
                                    sourceSize.height: 96
                                }
                            }

                            Text {
                                visible: itemRow.kind === "emoji"
                                anchors.centerIn: parent
                                text: itemRow.kind === "emoji" ? (itemRow.modelData.emoji || "") : ""
                                font.pixelSize: 22
                            }

                            Rectangle {
                                visible: itemRow.kind !== "app" && itemRow.kind !== "wallpaper" && itemRow.kind !== "emoji"
                                anchors.fill: parent
                                radius: 9
                                color: {
                                    if (itemRow.isDanger) return Colors.withAlpha(Colors.error, 0.16);
                                    if (itemRow.kind === "todo_item" && itemRow.modelData.done) return Colors.withAlpha(Colors.primary, 0.24);
                                    return itemRow.isCurrent ? Colors.withAlpha(Colors.primary, 0.18) : Tokens.islandCardBg;
                                }

                                M3Icon {
                                    anchors.centerIn: parent
                                    name: {
                                        if (itemRow.kind === "action") return itemRow.modelData.action.icon || "bolt";
                                        if (itemRow.kind === "clipboard") return itemRow.modelData.clip.isImage ? "screenshot" : "clipboard";
                                        return itemRow.modelData.icon || "search";
                                    }
                                    size: 16
                                    color: {
                                        if (itemRow.isDanger) return Colors.error;
                                        return itemRow.isCurrent ? Colors.primary : Tokens.islandSubtext;
                                    }
                                }
                            }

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
                                    if (itemRow.kind === "app") return itemRow.modelData.entry.name || itemRow.modelData.entry.id || "";
                                    if (itemRow.kind === "action") return itemRow.modelData.action.name || "";
                                    if (itemRow.kind === "clipboard") return itemRow.modelData.clip.preview || "";
                                    return itemRow.modelData.name || "";
                                }
                                color: itemRow.isDanger ? Colors.error : Tokens.islandText
                                font.family: (itemRow.kind === "clipboard" || itemRow.kind === "shell") ? Tokens.fontMono : Tokens.fontFamily
                                font.pixelSize: itemRow.kind === "clipboard" ? 12 : 13
                                font.weight: Font.Medium
                                font.strikeout: itemRow.kind === "todo_item" && !!itemRow.modelData.done
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                visible: text !== ""
                                text: {
                                    if (itemRow.kind === "app") return itemRow.modelData.entry.genericName || itemRow.modelData.entry.comment || "";
                                    if (itemRow.kind === "action") return itemRow.modelData.action.subtitle || "";
                                    if (itemRow.kind === "clipboard") return itemRow.modelData.clip.isImage ? "Imagem na área de transferência" : ("ID #" + itemRow.modelData.clip.id);
                                    return itemRow.modelData.subtitle || "";
                                }
                                color: Tokens.islandSubtext
                                font.family: Tokens.fontFamily
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        // Badge de categoria na busca unificada
                        Rectangle {
                            visible: launcherWindow.effectiveMode === "apps" && searchInput.text.trim() !== "" && itemRow.kind !== "app"
                            implicitWidth: kindTag.implicitWidth + 12
                            implicitHeight: 20
                            radius: 6
                            color: Qt.rgba(1, 1, 1, 0.06)

                            Text {
                                id: kindTag
                                anchors.centerIn: parent
                                text: {
                                    if (itemRow.kind === "file") return "Arquivo";
                                    if (itemRow.kind === "action") return "Ação";
                                    if (itemRow.kind === "web") return "Web";
                                    return "";
                                }
                                color: Tokens.islandSubtext
                                font.family: Tokens.fontMono
                                font.pixelSize: 10
                            }
                        }

                        // Botão Fixar/Desafixar na Dock (Apps)
                        Rectangle {
                            visible: itemRow.kind === "app" && (itemRow.isCurrent || rowMouse.containsMouse || itemRow.pinned)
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
                                    Apps.togglePin(itemRow.modelData.entry.id);
                                }
                            }
                        }

                        // Botão Apagar entrada (Clipboard)
                        Rectangle {
                            visible: itemRow.kind === "clipboard" && (itemRow.isCurrent || rowMouse.containsMouse)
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
                                    Clipboard.deleteEntry(itemRow.modelData.clip.rawLine);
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
                            if (launcherWindow.effectiveMode === "files") return "Nenhum arquivo encontrado";
                            if (launcherWindow.effectiveMode === "wallpapers") return "Nenhum wallpaper encontrado";
                            if (launcherWindow.effectiveMode === "actions") return "Digite uma expressão ou comando após >";
                            return "Nenhum resultado encontrado";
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
                        text: launcherWindow.statusToast !== ""
                            ? launcherWindow.statusToast
                            : "↑↓ Navegar   ↵ Executar   Tab Modo   > Ações   = Calc"
                        color: launcherWindow.statusToast !== "" ? Colors.primary : Qt.rgba(1, 1, 1, 0.36)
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
