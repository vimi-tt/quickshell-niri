//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import QtQuick
import "services"
import "modules/island"
import "modules/globalmenu"
import "modules/dock"
import "modules/launcher"
import "modules/settings"
import "modules/wallpaper"
import "modules/lock"
import "modules/session"
import "modules/notifications"
import "modules/screenshot"

ShellRoot {
    id: root

    // Garante carregamento imediato da fonte Phosphor Icons mesmo antes do fc-cache
    FontLoader {
        source: Qt.resolvedUrl("assets/fonts/Phosphor.ttf")
    }

    property bool launcherOpen: false
    property string launcherMode: "apps"
    property bool settingsOpen: false
    property bool wallpaperOpen: false
    property bool sessionOpen: false
    property bool lockOpen: false
    property bool screenshotOpen: false
    property string screenshotMode: "region"
    signal islandCommand(string action)

    IpcHandler {
        target: "launcher"
        function toggle(): void {
            if (!root.launcherOpen) root.launcherMode = "apps";
            root.launcherOpen = !root.launcherOpen;
        }
        function open(): void {
            root.launcherMode = "apps";
            root.launcherOpen = true;
        }
        function clipboard(): void {
            root.launcherMode = "clipboard";
            root.launcherOpen = true;
        }
        function actions(): void {
            root.launcherMode = "actions";
            root.launcherOpen = true;
        }
        function close(): void { root.launcherOpen = false; }
    }

    IpcHandler {
        target: "settings"
        function toggle(): void { root.settingsOpen = !root.settingsOpen; }
        function open(): void { root.settingsOpen = true; }
        function close(): void { root.settingsOpen = false; }
    }

    IpcHandler {
        target: "wallpaper"
        function toggle(): void { root.wallpaperOpen = !root.wallpaperOpen; }
        function open(): void { root.wallpaperOpen = true; }
        function close(): void { root.wallpaperOpen = false; }
        function random(): void { Wallpaper.randomWallpaper(); }
    }

    IpcHandler {
        target: "session"
        function toggle(): void { root.sessionOpen = !root.sessionOpen; }
        function open(): void { root.sessionOpen = true; }
        function close(): void { root.sessionOpen = false; }
    }

    Timer {
        id: lockDelayTimer
        interval: 220
        repeat: false
        onTriggered: root.lockOpen = true
    }

    function _closeOverlays(): bool {
        const hadOverlay = root.launcherOpen || root.settingsOpen || root.wallpaperOpen || root.sessionOpen || root.screenshotOpen;
        root.launcherOpen = false;
        root.settingsOpen = false;
        root.wallpaperOpen = false;
        root.sessionOpen = false;
        root.screenshotOpen = false;
        return hadOverlay;
    }

    function lockSession(): void {
        const hadOverlay = _closeOverlays();
        if (root.lockOpen) return;
        if (hadOverlay) {
            lockDelayTimer.restart();
        } else {
            root.lockOpen = true;
        }
    }

    function lockImmediately(): void {
        _closeOverlays();
        lockDelayTimer.stop();
        root.lockOpen = true;
    }

    IpcHandler {
        target: "lock"
        function lock(): void {
            root.lockSession();
        }
    }

    LockScreen {
        id: lockScreen
        locked: root.lockOpen
        onLockSecureChanged: System.setLockSecure(lockScreen.lockSecure)
        onUnlocked: {
            lockDelayTimer.stop();
            System.cancelPendingSuspend();
            root.lockOpen = false;
        }
    }

    Connections {
        target: System
        function onRequestLock() {
            root.lockSession();
        }
        function onRequestLockForSuspend() {
            root.lockImmediately();
        }
    }

    IpcHandler {
        target: "island"
        function toggle(): void { root.islandCommand("toggle"); }
        function open(): void { root.islandCommand("open"); }
        function close(): void { root.islandCommand("close"); }
        function toggleRecord(): void { Activities.toggleRecording(); }
        function testToast(kind: string): void { System.triggerTestToast(kind); }
    }

    IpcHandler {
        target: "displays"
        function refresh(): void { Displays.refresh(); }
        function lidClosed(): void {
            Displays.notifyLidClosed();
            if (!Displays.clamshellInhibitActive) {
                root.lockImmediately();
            }
        }
        function lidOpened(): void { Displays.notifyLidOpened(); }
        function preset(name: string): void { Displays.applyLayoutPreset(name); }
    }

    IpcHandler {
        target: "notifications"
        function toggleDnd(): void { Notifications.toggleDnd(); }
        function clearAll(): void { Notifications.clearAll(); }
        function test(kind: string): void { Notifications.triggerTestNotification(kind); }
    }

    IpcHandler {
        target: "globalmenu"
        function toggle(): void {
            Settings.globalMenuEnabled = !Settings.globalMenuEnabled;
            Settings.save();
        }
        function enable(): void {
            Settings.globalMenuEnabled = true;
            Settings.save();
        }
        function disable(): void {
            Settings.globalMenuEnabled = false;
            Settings.save();
        }
    }

    IpcHandler {
        target: "screenshot"
        function open(): void {
            root.screenshotMode = "region";
            root.screenshotOpen = true;
        }
        function toggle(): void {
            if (!root.screenshotOpen) root.screenshotMode = "region";
            root.screenshotOpen = !root.screenshotOpen;
        }
        function region(): void {
            root.screenshotMode = "region";
            root.screenshotOpen = true;
        }
        function screen(): void {
            root.screenshotMode = "screen";
            root.screenshotOpen = true;
        }
        function close(): void { root.screenshotOpen = false; }
    }

    Connections {
        target: Niri
        function onRequestScreenshot(mode) {
            root.screenshotMode = mode || "region";
            root.screenshotOpen = true;
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            required property var modelData
            readonly property string targetOutput: Niri.focusedOutput !== "" ? Niri.focusedOutput : Displays.effectivePrimaryOutput
            readonly property bool isTargetScreen: targetOutput === "" || modelData.name === targetOutput

            WallpaperLayer {
                screen: modelData
            }

            TopBar {
                screen: modelData
                onOpenSettings: root.settingsOpen = true
                onOpenWallpaper: root.wallpaperOpen = true
                onOpenLauncher: {
                    root.launcherMode = "apps";
                    root.launcherOpen = true;
                }
                onOpenLock: root.lockSession()
                onOpenSession: root.sessionOpen = true
            }

            DynamicIsland {
                id: islandInstance
                screen: modelData
                onOpenSettings: root.settingsOpen = true
                onOpenSession: root.sessionOpen = true
            }

            NotificationOverlay {
                screen: modelData
            }

            Connections {
                target: root
                function onIslandCommand(action) {
                    if (action === "close") {
                        islandInstance.expanded = false;
                    } else if (action === "open" && isTargetScreen) {
                        islandInstance.expanded = true;
                    } else if (action === "toggle" && isTargetScreen) {
                        islandInstance.expanded = !islandInstance.expanded;
                    }
                }
            }

            Dock {
                screen: modelData
                onToggleLauncher: {
                    if (!root.launcherOpen) root.launcherMode = "apps";
                    root.launcherOpen = !root.launcherOpen;
                }
            }

            Launcher {
                screen: modelData
                initialMode: root.launcherMode
                active: root.launcherOpen && isTargetScreen
                onRequestClose: root.launcherOpen = false
                onOpenSettings: root.settingsOpen = true
                onOpenIsland: root.islandCommand("open")
                onOpenWallpaper: root.wallpaperOpen = true
                onOpenSession: root.sessionOpen = true
                onOpenLock: root.lockSession()
            }

            SettingsWindow {
                screen: modelData
                active: root.settingsOpen && isTargetScreen
                onRequestClose: root.settingsOpen = false
                onOpenWallpaper: {
                    root.settingsOpen = false;
                    root.wallpaperOpen = true;
                }
                onRequestLock: root.lockSession()
            }

            WallpaperPicker {
                screen: modelData
                active: root.wallpaperOpen && isTargetScreen
                onRequestClose: root.wallpaperOpen = false
            }

            SessionOverlay {
                screen: modelData
                active: root.sessionOpen && isTargetScreen
                onRequestClose: root.sessionOpen = false
                onRequestLock: root.lockSession()
            }

            ScreenshotOverlay {
                screen: modelData
                initialMode: root.screenshotMode
                active: root.screenshotOpen && isTargetScreen
                onRequestClose: root.screenshotOpen = false
            }
        }
    }
}
