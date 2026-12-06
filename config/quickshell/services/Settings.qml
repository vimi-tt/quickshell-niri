pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string configFile: (Quickshell.env("HOME") || "/home/vimi") + "/.config/quickshell/settings.json"
    property bool _loaded: false

    // 1. Dynamic Island (Noctalia [bar] + [control_center])
    property bool islandEnabled: true
    property bool islandAutoHide: false
    property string islandHideMode: "always" // "always" | "smart" | "autohide"
    property bool hideInFullscreenOrGames: true
    property bool islandHoverExpand: true
    property bool islandScrollVolume: true
    property bool islandShowClockSeconds: false
    property bool use12HourClock: false
    property int islandTopMargin: 8
    property int islandExpandedWidth: 476
    property string islandSpringPreset: "ios" // "snappy" | "ios" | "gentle"
    property bool showTrayInHover: true
    property bool showCava: true
    property bool showSessionInControl: true
    property bool globalMenuEnabled: true

    readonly property string clockFormat: {
        if (use12HourClock) return islandShowClockSeconds ? "hh:mm:ss AP" : "hh:mm AP";
        return islandShowClockSeconds ? "HH:mm:ss" : "HH:mm";
    }

    readonly property real springStiffness: {
        if (islandSpringPreset === "snappy") return 6.2;
        if (islandSpringPreset === "gentle") return 3.2;
        return 4.6;
    }
    readonly property real springDamping: {
        if (islandSpringPreset === "snappy") return 0.48;
        if (islandSpringPreset === "gentle") return 0.34;
        return 0.38;
    }

    // 2. Dock (Dhruva + Noctalia [dock])
    property bool dockEnabled: true
    property bool dockAutoHide: true
    property string dockHideMode: "smart" // "always" | "smart" | "autohide"
    property bool dockMagnification: true
    property int dockIconSize: 42
    property int dockBottomMargin: 10
    property bool dockShowTrash: true
    property bool dockShowLauncher: true
    property bool dockShowOverview: true
    property bool dockWindowPreviews: true

    // 3. Aparência & Acessibilidade (Noctalia [shell] + [accessibility])
    property real surfaceOpacity: 0.96
    property real borderOpacity: 0.11
    property bool highContrast: false
    property real fontScale: 1.0
    property real cornerRadiusScale: 1.0

    readonly property real effectiveBorderOpacity: highContrast ? Math.max(borderOpacity, 0.28) : borderOpacity

    // 4. Launcher & Clipboard (Noctalia [launcher] + [shell].clipboard_*)
    property int launcherWidth: 620
    property bool launcherCalcEnabled: true
    property bool launcherShowRunningDot: true
    property int clipboardMaxEntries: 60
    property bool clipboardConfirmClear: true

    // 5. Tela de Bloqueio (Noctalia [lockscreen])
    property real lockDimIntensity: 0.62
    property bool lockShowMedia: true
    property bool lockShowPowerRail: true
    property bool lockShowStatusPill: true
    property bool lockPulseColon: true

    // 6. Áudio, Brilho & Luz Noturna (Noctalia [audio] + [brightness] + [nightlight])
    property bool audioOverdrive: false
    property int audioScrollStep: 5
    property int brightnessStep: 5
    property int nightLightTemp: 4200

    readonly property real maxVolume: audioOverdrive ? 1.5 : 1.0

    // 7. Notificações, OSD, Bateria & Bluetooth
    property bool osdEnabled: true
    property int osdDurationMs: 1800
    property bool toastEnabled: true
    property bool notifBannerEnabled: true
    property int notifDurationMs: 5000
    property string notifStyle: "island" // "island" | "cards" | "both"
    property string notifPosition: "top-right" // "top-right" | "top-center" | "top-left" | "bottom-right" | "bottom-left"
    property int notifMaxVisible: 4
    property bool notifPauseOnHover: true
    property bool notifCriticalBypassDnd: true
    property bool notifCriticalSticky: true
    property int batteryWarningThreshold: 20
    property bool bluetoothNotifyConnect: true

    // 7b. Monitores & Modo Clamshell (Tampa Fechada)
    property string primaryMonitor: ""
    property string islandMonitorMode: "all" // "all" | "primary" | "focused"
    property string dockMonitorMode: "all" // "all" | "primary" | "focused"
    property string notifMonitorMode: "focused" // "focused" | "primary" | "all"
    property bool clamshellMode: false
    property string clamshellInternalOutput: ""

    // 8. Monitoramento do Sistema (Noctalia [system.monitor])
    property int telemetryPollSeconds: 3
    property int cpuAlertThreshold: 85
    property int tempAlertThreshold: 80
    property int ramAlertThreshold: 85

    // 9. Ícones de Apps e Ícones de Sistema
    property string appIconTheme: "auto"
    property string systemIconFont: "Phosphor"
    property var customAppIcons: ({})
    property var customSystemIcons: ({})

    function setCustomAppIcon(appId, path) {
        if (!appId) return;
        const key = String(appId).trim().toLowerCase();
        if (!key) return;
        const next = Object.assign({}, customAppIcons || {});
        if (!path || String(path).trim() === "") delete next[key];
        else next[key] = String(path).trim();
        customAppIcons = next;
        save();
    }

    function setCustomSystemIcon(iconName, value) {
        if (!iconName) return;
        const key = String(iconName).trim();
        if (!key) return;
        const next = Object.assign({}, customSystemIcons || {});
        if (!value || String(value).trim() === "") delete next[key];
        else next[key] = String(value).trim();
        customSystemIcons = next;
        save();
    }

    Component.onCompleted: load()

    function load() {
        if (!loadProc.running) loadProc.running = true;
    }

    function save() {
        if (!_loaded) return;
        saveDebounce.restart();
    }

    function _writeNow() {
        const data = {
            islandEnabled: islandEnabled,
            islandAutoHide: islandAutoHide,
            islandHideMode: islandHideMode,
            hideInFullscreenOrGames: hideInFullscreenOrGames,
            islandHoverExpand: islandHoverExpand,
            islandScrollVolume: islandScrollVolume,
            islandShowClockSeconds: islandShowClockSeconds,
            use12HourClock: use12HourClock,
            islandTopMargin: islandTopMargin,
            islandExpandedWidth: islandExpandedWidth,
            islandSpringPreset: islandSpringPreset,
            showTrayInHover: showTrayInHover,
            showCava: showCava,
            showSessionInControl: showSessionInControl,
            globalMenuEnabled: globalMenuEnabled,

            dockEnabled: dockEnabled,
            dockAutoHide: dockAutoHide,
            dockHideMode: dockHideMode,
            dockMagnification: dockMagnification,
            dockIconSize: dockIconSize,
            dockBottomMargin: dockBottomMargin,
            dockShowTrash: dockShowTrash,
            dockShowLauncher: dockShowLauncher,
            dockShowOverview: dockShowOverview,
            dockWindowPreviews: dockWindowPreviews,

            surfaceOpacity: surfaceOpacity,
            borderOpacity: borderOpacity,
            highContrast: highContrast,
            fontScale: fontScale,
            cornerRadiusScale: cornerRadiusScale,

            launcherWidth: launcherWidth,
            launcherCalcEnabled: launcherCalcEnabled,
            launcherShowRunningDot: launcherShowRunningDot,
            clipboardMaxEntries: clipboardMaxEntries,
            clipboardConfirmClear: clipboardConfirmClear,

            lockDimIntensity: lockDimIntensity,
            lockShowMedia: lockShowMedia,
            lockShowPowerRail: lockShowPowerRail,
            lockShowStatusPill: lockShowStatusPill,
            lockPulseColon: lockPulseColon,

            audioOverdrive: audioOverdrive,
            audioScrollStep: audioScrollStep,
            brightnessStep: brightnessStep,
            nightLightTemp: nightLightTemp,

            osdEnabled: osdEnabled,
            osdDurationMs: osdDurationMs,
            toastEnabled: toastEnabled,
            notifBannerEnabled: notifBannerEnabled,
            notifDurationMs: notifDurationMs,
            notifStyle: notifStyle,
            notifPosition: notifPosition,
            notifMaxVisible: notifMaxVisible,
            notifPauseOnHover: notifPauseOnHover,
            notifCriticalBypassDnd: notifCriticalBypassDnd,
            notifCriticalSticky: notifCriticalSticky,
            batteryWarningThreshold: batteryWarningThreshold,
            bluetoothNotifyConnect: bluetoothNotifyConnect,

            primaryMonitor: primaryMonitor,
            islandMonitorMode: islandMonitorMode,
            dockMonitorMode: dockMonitorMode,
            notifMonitorMode: notifMonitorMode,
            clamshellMode: clamshellMode,
            clamshellInternalOutput: clamshellInternalOutput,

            telemetryPollSeconds: telemetryPollSeconds,
            cpuAlertThreshold: cpuAlertThreshold,
            tempAlertThreshold: tempAlertThreshold,
            ramAlertThreshold: ramAlertThreshold,

            appIconTheme: appIconTheme,
            systemIconFont: systemIconFont,
            customAppIcons: customAppIcons,
            customSystemIcons: customSystemIcons
        };
        Quickshell.execDetached([
            "sh", "-c",
            "printf '%s\\n' \"$1\" > \"$2\"",
            "_", JSON.stringify(data, null, 2), configFile
        ]);
    }

    function resetDefaults() {
        islandEnabled = true;
        islandAutoHide = false;
        islandHideMode = "always";
        hideInFullscreenOrGames = true;
        islandHoverExpand = true;
        islandScrollVolume = true;
        islandShowClockSeconds = false;
        use12HourClock = false;
        islandTopMargin = 8;
        islandExpandedWidth = 476;
        islandSpringPreset = "ios";
        showTrayInHover = true;
        showCava = true;
        showSessionInControl = true;
        globalMenuEnabled = true;

        dockEnabled = true;
        dockAutoHide = true;
        dockHideMode = "smart";
        dockMagnification = true;
        dockIconSize = 42;
        dockBottomMargin = 10;
        dockShowTrash = true;
        dockShowLauncher = true;
        dockShowOverview = true;
        dockWindowPreviews = true;

        surfaceOpacity = 0.96;
        borderOpacity = 0.11;
        highContrast = false;
        fontScale = 1.0;
        cornerRadiusScale = 1.0;

        launcherWidth = 620;
        launcherCalcEnabled = true;
        launcherShowRunningDot = true;
        clipboardMaxEntries = 60;
        clipboardConfirmClear = true;

        lockDimIntensity = 0.62;
        lockShowMedia = true;
        lockShowPowerRail = true;
        lockShowStatusPill = true;
        lockPulseColon = true;

        audioOverdrive = false;
        audioScrollStep = 5;
        brightnessStep = 5;
        nightLightTemp = 4200;

        osdEnabled = true;
        osdDurationMs = 1800;
        toastEnabled = true;
        notifBannerEnabled = true;
        notifDurationMs = 5000;
        notifStyle = "island";
        notifPosition = "top-right";
        notifMaxVisible = 4;
        notifPauseOnHover = true;
        notifCriticalBypassDnd = true;
        notifCriticalSticky = true;
        batteryWarningThreshold = 20;
        bluetoothNotifyConnect = true;

        primaryMonitor = "";
        islandMonitorMode = "all";
        dockMonitorMode = "all";
        notifMonitorMode = "focused";
        clamshellMode = false;
        clamshellInternalOutput = "";

        telemetryPollSeconds = 3;
        cpuAlertThreshold = 85;
        tempAlertThreshold = 80;
        ramAlertThreshold = 85;

        appIconTheme = "auto";
        systemIconFont = "Phosphor";
        customAppIcons = ({});
        customSystemIcons = ({});

        _writeNow();
    }

    Timer {
        id: saveDebounce
        interval: 250
        repeat: false
        onTriggered: root._writeNow()
    }

    Process {
        id: loadProc
        command: ["sh", "-c", "[ -r \"$1\" ] && cat \"$1\" || echo ''", "_", root.configFile]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim();
                if (raw) {
                    try {
                        const d = JSON.parse(raw);
                        if (typeof d.islandEnabled === "boolean") root.islandEnabled = d.islandEnabled;
                        if (typeof d.islandAutoHide === "boolean") root.islandAutoHide = d.islandAutoHide;
                        if (typeof d.islandHideMode === "string" && (d.islandHideMode === "always" || d.islandHideMode === "smart" || d.islandHideMode === "autohide")) {
                            root.islandHideMode = d.islandHideMode;
                        } else if (typeof d.islandAutoHide === "boolean") {
                            root.islandHideMode = d.islandAutoHide ? "autohide" : "always";
                        }
                        if (typeof d.hideInFullscreenOrGames === "boolean") root.hideInFullscreenOrGames = d.hideInFullscreenOrGames;
                        if (typeof d.islandHoverExpand === "boolean") root.islandHoverExpand = d.islandHoverExpand;
                        if (typeof d.islandScrollVolume === "boolean") root.islandScrollVolume = d.islandScrollVolume;
                        if (typeof d.islandShowClockSeconds === "boolean") root.islandShowClockSeconds = d.islandShowClockSeconds;
                        if (typeof d.use12HourClock === "boolean") root.use12HourClock = d.use12HourClock;
                        if (typeof d.islandTopMargin === "number") root.islandTopMargin = Math.max(0, Math.min(24, d.islandTopMargin));
                        if (typeof d.islandExpandedWidth === "number") root.islandExpandedWidth = Math.max(420, Math.min(560, d.islandExpandedWidth));
                        if (typeof d.islandSpringPreset === "string") root.islandSpringPreset = d.islandSpringPreset;
                        if (typeof d.showTrayInHover === "boolean") root.showTrayInHover = d.showTrayInHover;
                        if (typeof d.showCava === "boolean") root.showCava = d.showCava;
                        if (typeof d.showSessionInControl === "boolean") root.showSessionInControl = d.showSessionInControl;
                        if (typeof d.globalMenuEnabled === "boolean") root.globalMenuEnabled = d.globalMenuEnabled;

                        if (typeof d.dockEnabled === "boolean") root.dockEnabled = d.dockEnabled;
                        if (typeof d.dockAutoHide === "boolean") root.dockAutoHide = d.dockAutoHide;
                        if (typeof d.dockHideMode === "string" && (d.dockHideMode === "always" || d.dockHideMode === "smart" || d.dockHideMode === "autohide")) {
                            root.dockHideMode = d.dockHideMode;
                        } else if (typeof d.dockAutoHide === "boolean") {
                            root.dockHideMode = d.dockAutoHide ? "smart" : "always";
                        }
                        if (typeof d.dockMagnification === "boolean") root.dockMagnification = d.dockMagnification;
                        if (typeof d.dockIconSize === "number") root.dockIconSize = Math.max(34, Math.min(54, d.dockIconSize));
                        if (typeof d.dockBottomMargin === "number") root.dockBottomMargin = Math.max(4, Math.min(24, d.dockBottomMargin));
                        if (typeof d.dockShowTrash === "boolean") root.dockShowTrash = d.dockShowTrash;
                        if (typeof d.dockShowLauncher === "boolean") root.dockShowLauncher = d.dockShowLauncher;
                        if (typeof d.dockShowOverview === "boolean") root.dockShowOverview = d.dockShowOverview;
                        if (typeof d.dockWindowPreviews === "boolean") root.dockWindowPreviews = d.dockWindowPreviews;

                        if (typeof d.surfaceOpacity === "number") root.surfaceOpacity = Math.max(0.75, Math.min(1.0, d.surfaceOpacity));
                        if (typeof d.borderOpacity === "number") root.borderOpacity = Math.max(0.0, Math.min(0.25, d.borderOpacity));
                        if (typeof d.highContrast === "boolean") root.highContrast = d.highContrast;
                        if (typeof d.fontScale === "number") root.fontScale = Math.max(0.85, Math.min(1.25, d.fontScale));
                        if (typeof d.cornerRadiusScale === "number") root.cornerRadiusScale = Math.max(0.5, Math.min(1.5, d.cornerRadiusScale));

                        if (typeof d.launcherWidth === "number") root.launcherWidth = Math.max(520, Math.min(760, d.launcherWidth));
                        if (typeof d.launcherCalcEnabled === "boolean") root.launcherCalcEnabled = d.launcherCalcEnabled;
                        if (typeof d.launcherShowRunningDot === "boolean") root.launcherShowRunningDot = d.launcherShowRunningDot;
                        if (typeof d.clipboardMaxEntries === "number") root.clipboardMaxEntries = Math.max(20, Math.min(200, d.clipboardMaxEntries));
                        if (typeof d.clipboardConfirmClear === "boolean") root.clipboardConfirmClear = d.clipboardConfirmClear;

                        if (typeof d.lockDimIntensity === "number") root.lockDimIntensity = Math.max(0.30, Math.min(0.95, d.lockDimIntensity));
                        if (typeof d.lockShowMedia === "boolean") root.lockShowMedia = d.lockShowMedia;
                        if (typeof d.lockShowPowerRail === "boolean") root.lockShowPowerRail = d.lockShowPowerRail;
                        if (typeof d.lockShowStatusPill === "boolean") root.lockShowStatusPill = d.lockShowStatusPill;
                        if (typeof d.lockPulseColon === "boolean") root.lockPulseColon = d.lockPulseColon;

                        if (typeof d.audioOverdrive === "boolean") root.audioOverdrive = d.audioOverdrive;
                        if (typeof d.audioScrollStep === "number") root.audioScrollStep = Math.max(2, Math.min(10, d.audioScrollStep));
                        if (typeof d.brightnessStep === "number") root.brightnessStep = Math.max(5, Math.min(15, d.brightnessStep));
                        if (typeof d.nightLightTemp === "number") root.nightLightTemp = Math.max(2500, Math.min(6000, d.nightLightTemp));

                        if (typeof d.osdEnabled === "boolean") root.osdEnabled = d.osdEnabled;
                        if (typeof d.osdDurationMs === "number") root.osdDurationMs = Math.max(1000, Math.min(4000, d.osdDurationMs));
                        if (typeof d.toastEnabled === "boolean") root.toastEnabled = d.toastEnabled;
                        if (typeof d.notifBannerEnabled === "boolean") root.notifBannerEnabled = d.notifBannerEnabled;
                        if (typeof d.notifDurationMs === "number") root.notifDurationMs = Math.max(2000, Math.min(12000, d.notifDurationMs));
                        if (typeof d.notifStyle === "string" && (d.notifStyle === "cards" || d.notifStyle === "island" || d.notifStyle === "both")) root.notifStyle = d.notifStyle;
                        if (typeof d.notifPosition === "string" && (d.notifPosition === "top-right" || d.notifPosition === "top-center" || d.notifPosition === "top-left" || d.notifPosition === "bottom-right" || d.notifPosition === "bottom-left")) root.notifPosition = d.notifPosition;
                        if (typeof d.notifMaxVisible === "number") root.notifMaxVisible = Math.max(1, Math.min(6, Math.round(d.notifMaxVisible)));
                        if (typeof d.notifPauseOnHover === "boolean") root.notifPauseOnHover = d.notifPauseOnHover;
                        if (typeof d.notifCriticalBypassDnd === "boolean") root.notifCriticalBypassDnd = d.notifCriticalBypassDnd;
                        if (typeof d.notifCriticalSticky === "boolean") root.notifCriticalSticky = d.notifCriticalSticky;
                        if (typeof d.batteryWarningThreshold === "number") root.batteryWarningThreshold = Math.max(5, Math.min(30, d.batteryWarningThreshold));
                        if (typeof d.bluetoothNotifyConnect === "boolean") root.bluetoothNotifyConnect = d.bluetoothNotifyConnect;

                        if (typeof d.primaryMonitor === "string") root.primaryMonitor = d.primaryMonitor;
                        if (typeof d.islandMonitorMode === "string" && (d.islandMonitorMode === "all" || d.islandMonitorMode === "primary" || d.islandMonitorMode === "focused")) root.islandMonitorMode = d.islandMonitorMode;
                        if (typeof d.dockMonitorMode === "string" && (d.dockMonitorMode === "all" || d.dockMonitorMode === "primary" || d.dockMonitorMode === "focused")) root.dockMonitorMode = d.dockMonitorMode;
                        if (typeof d.notifMonitorMode === "string" && (d.notifMonitorMode === "focused" || d.notifMonitorMode === "primary" || d.notifMonitorMode === "all")) root.notifMonitorMode = d.notifMonitorMode;
                        if (typeof d.clamshellMode === "boolean") root.clamshellMode = d.clamshellMode;
                        if (typeof d.clamshellInternalOutput === "string") root.clamshellInternalOutput = d.clamshellInternalOutput;

                        if (typeof d.telemetryPollSeconds === "number") root.telemetryPollSeconds = Math.max(1, Math.min(10, d.telemetryPollSeconds));
                        if (typeof d.cpuAlertThreshold === "number") root.cpuAlertThreshold = Math.max(50, Math.min(95, d.cpuAlertThreshold));
                        if (typeof d.tempAlertThreshold === "number") root.tempAlertThreshold = Math.max(60, Math.min(95, d.tempAlertThreshold));
                        if (typeof d.ramAlertThreshold === "number") root.ramAlertThreshold = Math.max(60, Math.min(95, d.ramAlertThreshold));

                        if (typeof d.appIconTheme === "string") root.appIconTheme = d.appIconTheme;
                        if (typeof d.systemIconFont === "string") root.systemIconFont = d.systemIconFont;
                        if (d.customAppIcons && typeof d.customAppIcons === "object" && !Array.isArray(d.customAppIcons)) root.customAppIcons = d.customAppIcons;
                        if (d.customSystemIcons && typeof d.customSystemIcons === "object" && !Array.isArray(d.customSystemIcons)) root.customSystemIcons = d.customSystemIcons;
                    } catch (e) {
                        // Mantém padrões se JSON inválido
                    }
                }
                root._loaded = true;
            }
        }
    }
}
