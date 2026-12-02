pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root

    property bool dnd: false
    property var items: []
    property var popups: []
    property var latestItem: null
    property int _testSeq: -1000
    property int clockTick: 0

    readonly property int count: items.length
    readonly property int popupCount: popups.length

    function countForApp(appId, friendlyName) {
        if (!appId || items.length === 0) return 0;
        const friendly = (friendlyName || "").trim().toLowerCase();
        let total = 0;
        for (let i = 0; i < items.length; i++) {
            const it = items[i];
            const de = (it.desktopEntry || "").trim();
            const an = (it.appName || "").trim();
            if ((de && Apps.matchesAppId(appId, de))
                || (an && Apps.matchesAppId(appId, an))
                || (friendly && an.toLowerCase() === friendly)) {
                total += 1;
            }
        }
        return total;
    }

    signal notificationArrived(var item)

    // Atualiza tempos relativos ("agora", "2 min") a cada 30s
    Timer {
        interval: 30000
        running: root.count > 0 || root.popupCount > 0
        repeat: true
        onTriggered: root.clockTick++
    }

    function relativeTime(timestamp, _tick) {
        if (!timestamp) return "";
        const diffSec = Math.max(0, Math.floor((Date.now() - timestamp) / 1000));
        if (diffSec < 45) return "agora";
        const diffMin = Math.floor(diffSec / 60);
        if (diffMin < 60) return diffMin + " min";
        const diffHour = Math.floor(diffMin / 60);
        if (diffHour < 24) return diffHour + " h";
        return Qt.formatTime(new Date(timestamp), "HH:mm");
    }

    function _resolveUrgency(rawUrgency) {
        if (rawUrgency === NotificationUrgency.Critical || rawUrgency === 2 || String(rawUrgency).toLowerCase() === "critical") {
            return "critical";
        }
        if (rawUrgency === NotificationUrgency.Low || rawUrgency === 0 || String(rawUrgency).toLowerCase() === "low") {
            return "low";
        }
        return "normal";
    }

    function _normalizeImageSource(rawPath) {
        if (!rawPath) return "";
        const s = String(rawPath).trim();
        if (!s) return "";
        if (s.startsWith("file://") || s.startsWith("image://") || s.startsWith("qrc:/")) return s;
        if (s.startsWith("/")) return "file://" + s;
        return "";
    }

    function _resolveIcon(appIcon, desktopEntry, appName) {
        const directImg = _normalizeImageSource(appIcon);
        if (directImg !== "") return directImg;
        const candidateId = desktopEntry || appName || "";
        const candidateIcon = (appIcon && !String(appIcon).startsWith("/")) ? String(appIcon) : "";
        if (!candidateIcon && !candidateId) return "";
        const resolved = Apps.resolveIconPath(candidateIcon, candidateId);
        // Evita ícone genérico de executável quando não há match real
        if (resolved && resolved.indexOf("application-x-executable") >= 0 && !candidateIcon) {
            return "";
        }
        return resolved || "";
    }

    function _extractActions(notification) {
        const out = [];
        let defAction = null;
        const rawList = notification && notification.actions ? notification.actions : [];
        for (let i = 0; i < rawList.length; i++) {
            const act = rawList[i];
            if (!act) continue;
            const ident = String(act.identifier || "");
            const label = String(act.text || "").trim();
            if (ident === "default") {
                defAction = act;
                if (label !== "") {
                    out.push({ identifier: ident, text: label, raw: act });
                }
            } else if (label !== "") {
                out.push({ identifier: ident, text: label, raw: act });
            }
        }
        return { list: out, defaultAction: defAction };
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: notification => {
            notification.tracked = true;

            const urgency = root._resolveUrgency(notification.urgency);
            const appName = (notification.appName || "").trim() || "Sistema";
            const desktopEntry = (notification.desktopEntry || "").trim();
            const appIcon = (notification.appIcon || "").trim();
            const imageSource = root._normalizeImageSource(notification.image);
            const iconSource = root._resolveIcon(appIcon, desktopEntry, appName);
            const parsedActions = root._extractActions(notification);

            const baseDuration = Settings.notifDurationMs || 5000;
            const rawExpire = Number(notification.expireTimeout);
            const durationMs = (rawExpire > 0 && rawExpire <= 30000)
                ? rawExpire
                : (urgency === "low" ? Math.max(2500, Math.round(baseDuration * 0.7)) : baseDuration);

            const sticky = (urgency === "critical" && Settings.notifCriticalSticky);

            const entry = {
                id: notification.id,
                appName: appName,
                desktopEntry: desktopEntry,
                appIcon: appIcon,
                iconSource: iconSource,
                imageSource: imageSource,
                summary: (notification.summary || "").trim(),
                body: (notification.body || "").trim(),
                urgency: urgency,
                actions: parsedActions.list,
                defaultAction: parsedActions.defaultAction,
                timestamp: Date.now(),
                time: Qt.formatTime(new Date(), "HH:mm"),
                durationMs: durationMs,
                sticky: sticky,
                isTest: false,
                raw: notification
            };

            // Sincroniza quando o app fecha a própria notificação
            notification.closed.connect(() => {
                root._removeEverywhere(entry.id);
            });

            root._ingest(entry);
        }
    }

    function _ingest(entry) {
        // Atualiza no lugar se o mesmo ID já existe; senão insere no topo
        const filteredItems = items.filter(i => i.id !== entry.id);
        items = [entry, ...filteredItems].slice(0, 50);
        latestItem = entry;

        const bypassDnd = (entry.urgency === "critical" && Settings.notifCriticalBypassDnd);
        if (!dnd || bypassDnd) {
            const filteredPopups = popups.filter(p => p.id !== entry.id);
            const maxVisible = Math.max(1, Math.min(6, Settings.notifMaxVisible || 4));
            popups = [entry, ...filteredPopups].slice(0, maxVisible);
            notificationArrived(entry);
        }
    }

    function _removeEverywhere(id) {
        popups = popups.filter(p => p.id !== id);
        items = items.filter(i => i.id !== id);
    }

    function dismissPopup(id) {
        popups = popups.filter(p => p.id !== id);
    }

    function dismiss(id) {
        const target = items.find(i => i.id === id) || popups.find(p => p.id === id);
        if (target && target.raw) {
            try { target.raw.dismiss(); } catch (e) {}
        }
        _removeEverywhere(id);
    }

    function dismissApp(appName) {
        if (!appName) return;
        for (const item of items) {
            if (item.appName === appName && item.raw) {
                try { item.raw.dismiss(); } catch (e) {}
            }
        }
        popups = popups.filter(p => p.appName !== appName);
        items = items.filter(i => i.appName !== appName);
    }

    function clearAll() {
        for (const item of items) {
            if (item.raw) {
                try { item.raw.dismiss(); } catch (e) {}
            }
        }
        popups = [];
        items = [];
    }

    function invokeAction(notifId, actionId) {
        const target = popups.find(p => p.id === notifId) || items.find(i => i.id === notifId);
        if (!target) return;
        const act = (target.actions || []).find(a => a.identifier === actionId);
        if (act && act.raw && typeof act.raw.invoke === "function") {
            try { act.raw.invoke(); } catch (e) {}
        }
        dismissPopup(notifId);
    }

    function activate(notifId) {
        const target = popups.find(p => p.id === notifId) || items.find(i => i.id === notifId);
        if (!target) return;

        let handled = false;
        if (target.defaultAction && typeof target.defaultAction.invoke === "function") {
            try {
                target.defaultAction.invoke();
                handled = true;
            } catch (e) {}
        }
        if (!handled) {
            const hint = target.desktopEntry || target.appName;
            if (hint) Niri.focusApp(hint);
        }
        dismissPopup(notifId);
    }

    function toggleDnd() {
        dnd = !dnd;
        if (dnd) {
            // Mantém apenas críticas se bypass estiver ativo
            popups = Settings.notifCriticalBypassDnd
                ? popups.filter(p => p.urgency === "critical")
                : [];
        }
    }

    // Notificações de teste para validar visual e comportamento nas Configurações
    function triggerTestNotification(kind) {
        _testSeq--;
        const k = String(kind || "normal");
        let entry;
        if (k === "critical") {
            entry = {
                id: _testSeq,
                appName: "Sistema",
                desktopEntry: "",
                appIcon: "",
                iconSource: "",
                imageSource: "",
                summary: "Bateria crítica (8%)",
                body: "Conecte o carregador imediatamente para evitar o desligamento automático.",
                urgency: "critical",
                actions: [
                    { identifier: "saver", text: "Modo Economia", raw: null },
                    { identifier: "dismiss", text: "Entendi", raw: null }
                ],
                defaultAction: null,
                timestamp: Date.now(),
                time: Qt.formatTime(new Date(), "HH:mm"),
                durationMs: Settings.notifDurationMs || 5000,
                sticky: Settings.notifCriticalSticky,
                isTest: true,
                raw: null
            };
        } else if (k === "actions") {
            entry = {
                id: _testSeq,
                appName: "Discord",
                desktopEntry: "discord",
                appIcon: "discord",
                iconSource: _resolveIcon("discord", "discord", "Discord"),
                imageSource: "",
                summary: "Nova mensagem em #design",
                body: "A nova configuração multi-monitor e os cartões de notificação ficaram super limpos!",
                urgency: "normal",
                actions: [
                    { identifier: "reply", text: "Responder", raw: null },
                    { identifier: "mute", text: "Silenciar", raw: null }
                ],
                defaultAction: null,
                timestamp: Date.now(),
                time: Qt.formatTime(new Date(), "HH:mm"),
                durationMs: Settings.notifDurationMs || 5000,
                sticky: false,
                isTest: true,
                raw: null
            };
        } else {
            entry = {
                id: _testSeq,
                appName: "Quickshell",
                desktopEntry: "",
                appIcon: "",
                iconSource: "",
                imageSource: "",
                summary: "Notificações aprimoradas",
                body: "Passe o mouse para pausar o temporizador, clique para abrir o app ou clique com o botão direito para dispensar.",
                urgency: "normal",
                actions: [],
                defaultAction: null,
                timestamp: Date.now(),
                time: Qt.formatTime(new Date(), "HH:mm"),
                durationMs: Settings.notifDurationMs || 5000,
                sticky: false,
                isTest: true,
                raw: null
            };
        }
        _ingest(entry);
    }
}
