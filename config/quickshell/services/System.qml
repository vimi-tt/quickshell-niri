pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Wi-Fi
    property bool wifiEnabled: false
    property bool wifiConnected: false
    property string wifiSsid: ""
    property var wifiNetworks: []
    property bool wifiScanning: false
    property string wifiConnectingSsid: ""
    property string wifiError: ""

    signal wifiConnectResult(bool ok, string ssid, string message)

    // Bluetooth
    property bool bluetoothAvailable: false
    property bool bluetoothEnabled: false
    property var connectedBluetoothDevices: []
    readonly property var primaryBluetoothDevice: connectedBluetoothDevices.length > 0 ? connectedBluetoothDevices[0] : null

    // Bateria
    property bool hasBattery: false
    property int batteryPercent: 100
    property bool batteryCharging: false

    // Perfil de Energia (powerprofilesctl)
    property bool powerProfileAvailable: false
    property string powerProfile: "balanced" // "power-saver" | "balanced" | "performance"

    // Cafeína (systemd-inhibit) & Luz Noturna (wlsunset)
    property bool caffeineEnabled: false
    property bool nightLightEnabled: false

    // Telemetria do Sistema (ativa apenas quando a aba Sistema está aberta)
    property bool telemetryActive: false
    property int cpuPercent: 0
    property int ramPercent: 0
    property string ramUsedGb: "0.0"
    property string ramTotalGb: "0.0"
    property int tempCelsius: 0
    property int gpuTempCelsius: 0
    property string tempSource: "CPU"
    property string uptimeText: ""
    property int diskPercent: 0
    property string diskText: ""
    property real netRxBps: 0
    property real netTxBps: 0
    property real _prevCpuTotal: 0
    property real _prevCpuIdle: 0
    property real _prevNetRx: 0
    property real _prevNetTx: 0
    property double _prevNetTs: 0

    function formatSpeed(bps) {
        if (bps >= 1048576) return (bps / 1048576).toFixed(1) + " MB/s";
        if (bps >= 1024) return Math.round(bps / 1024) + " KB/s";
        return Math.round(bps) + " B/s";
    }

    // Sinais para toasts transitórios na Dynamic Island
    signal chargingToast(bool charging, int percent)
    signal lowBatteryToast(int percent)
    signal bluetoothDeviceToast(bool connected, string deviceName, int batteryPercent)
    signal ocrToast(bool ok, string preview)

    property bool _batInitialized: false
    property bool _lowBatWarned: false
    property bool _btInitialized: false
    property var _prevBtMap: ({})

    function refresh() {
        if (!wifiProc.running) wifiProc.running = true;
        if (!btProc.running) btProc.running = true;
        if (!batProc.running) batProc.running = true;
        if (!powerProfileProc.running) powerProfileProc.running = true;
        if (!nightLightCheckProc.running) nightLightCheckProc.running = true;
    }

    function refreshTelemetry() {
        if (!telemetryProc.running) telemetryProc.running = true;
    }

    onTelemetryActiveChanged: {
        if (telemetryActive) refreshTelemetry();
    }

    Timer {
        interval: 2000
        running: root.telemetryActive
        repeat: true
        onTriggered: root.refreshTelemetry()
    }

    // Processo persistente de Cafeína (inibe suspensão/idle enquanto ativo)
    Process {
        id: caffeineProc
        running: root.caffeineEnabled
        command: ["systemd-inhibit", "--what=idle", "--who=Quickshell", "--why=Caffeine", "sleep", "infinity"]
    }

    // Checa perfil de energia atual
    Process {
        id: powerProfileProc
        command: ["sh", "-c", "powerprofilesctl get 2>/dev/null || echo 'none'"]
        stdout: SplitParser {
            onRead: data => {
                const s = (data || "").trim();
                if (s === "" || s === "none") {
                    root.powerProfileAvailable = false;
                } else {
                    root.powerProfileAvailable = true;
                    root.powerProfile = s;
                }
            }
        }
    }

    // Checa se wlsunset está ativo
    Process {
        id: nightLightCheckProc
        command: ["sh", "-c", "pgrep -x wlsunset >/dev/null 2>&1 && echo 'on' || echo 'off'"]
        stdout: SplitParser {
            onRead: data => {
                root.nightLightEnabled = ((data || "").trim() === "on");
            }
        }
    }

    // Coleta leve de CPU, RAM, Temperatura (hwmon + thermal_zone) e Uptime
    Process {
        id: telemetryProc
        command: [
            "sh", "-c",
            "cpu=$(awk '/^cpu /{t=$2+$3+$4+$5+$6+$7+$8; i=$5+$6; printf \"%.0f|%.0f\", t, i; exit}' /proc/stat); " +
            "ram=$(awk '/MemTotal:/{tot=$2} /MemAvailable:/{av=$2} END{used=tot-av; printf \"%.0f|%.1f|%.1f\", (tot>0?used*100/tot:0), used/1048576, tot/1048576}' /proc/meminfo); " +
            "cputemp=0; gputemp=0; src='CPU'; " +
            "for h in /sys/class/hwmon/hwmon*; do " +
            "  [ -r \"$h/name\" ] || continue; " +
            "  n=$(cat \"$h/name\" 2>/dev/null); " +
            "  if [ \"$cputemp\" = '0' ]; then " +
            "    case \"$n\" in k10temp|coretemp|zenpower|cpu_thermal|x86_pkg_temp|acpitz) " +
            "      [ -r \"$h/temp1_input\" ] && cputemp=$(( $(cat \"$h/temp1_input\") / 1000 )) && src=\"$n\";; " +
            "    esac; " +
            "  fi; " +
            "  if [ \"$gputemp\" = '0' ]; then " +
            "    case \"$n\" in amdgpu|nouveau|radeon) " +
            "      [ -r \"$h/temp1_input\" ] && gputemp=$(( $(cat \"$h/temp1_input\") / 1000 ));; " +
            "    esac; " +
            "  fi; " +
            "done; " +
            "if [ \"$cputemp\" = '0' ]; then " +
            "  for z in /sys/class/thermal/thermal_zone*/temp; do " +
            "    [ -r \"$z\" ] && cputemp=$(( $(cat \"$z\") / 1000 )) && break; " +
            "  done; " +
            "fi; " +
            "up=$(awk '{h=int($1/3600); m=int(($1%3600)/60); printf \"%dh %02dm\", h, m}' /proc/uptime); " +
            "dsk=$(df -BG / 2>/dev/null | awk 'NR==2{gsub(/G/,\"\",$3); gsub(/G/,\"\",$2); gsub(/%/,\"\",$5); printf \"%s|%s/%sG\", $5, $3, $2}'); " +
            "net=$(awk 'NR>2 && $1 !~ /^lo:/ {rx+=$2; tx+=$10} END{printf \"%.0f|%.0f\", rx, tx}' /proc/net/dev); " +
            "printf '%s|%s|%s|%s|%s|%s|%s|%s\\n' \"$cpu\" \"$ram\" \"$cputemp\" \"$gputemp\" \"$src\" \"$up\" \"$dsk\" \"$net\""
        ]
        stdout: SplitParser {
            onRead: data => {
                const parts = (data || "").trim().split("|");
                if (parts.length < 9) return;
                const total = parseFloat(parts[0]) || 0;
                const idle = parseFloat(parts[1]) || 0;
                if (root._prevCpuTotal > 0 && total > root._prevCpuTotal) {
                    const dt = total - root._prevCpuTotal;
                    const di = idle - root._prevCpuIdle;
                    root.cpuPercent = Math.max(0, Math.min(100, Math.round((1 - di / dt) * 100)));
                }
                root._prevCpuTotal = total;
                root._prevCpuIdle = idle;

                root.ramPercent = Math.max(0, Math.min(100, parseInt(parts[2], 10) || 0));
                root.ramUsedGb = parts[3] || "0.0";
                root.ramTotalGb = parts[4] || "0.0";
                root.tempCelsius = parseInt(parts[5], 10) || 0;
                root.gpuTempCelsius = parseInt(parts[6], 10) || 0;
                root.tempSource = parts[7] || "CPU";
                root.uptimeText = parts[8] || "";

                if (parts.length >= 11) {
                    root.diskPercent = Math.max(0, Math.min(100, parseInt(parts[9], 10) || 0));
                    root.diskText = parts[10] || "";
                }
                if (parts.length >= 13) {
                    const rx = parseFloat(parts[11]) || 0;
                    const tx = parseFloat(parts[12]) || 0;
                    const nowTs = Date.now();
                    if (root._prevNetTs > 0 && nowTs > root._prevNetTs) {
                        const dtSec = (nowTs - root._prevNetTs) / 1000.0;
                        root.netRxBps = Math.max(0, (rx - root._prevNetRx) / dtSec);
                        root.netTxBps = Math.max(0, (tx - root._prevNetTx) / dtSec);
                    }
                    root._prevNetRx = rx;
                    root._prevNetTx = tx;
                    root._prevNetTs = nowTs;
                }
            }
        }
    }

    function captureOcr() {
        if (ocrProc.running) return;
        ocrProc.running = true;
    }

    Process {
        id: ocrProc
        command: [
            "sh", "-c",
            "geom=$(slurp 2>/dev/null) || exit 0; " +
            "txt=$(grim -g \"$geom\" - 2>/dev/null | (tesseract stdin stdout -l por+eng 2>/dev/null || tesseract stdin stdout 2>/dev/null)); " +
            "clean=$(printf '%s' \"$txt\" | sed '/^[[:space:]]*$/d'); " +
            "if [ -n \"$clean\" ]; then " +
            "  printf '%s' \"$clean\" | wl-copy; " +
            "  printf 'OK|%s\\n' \"$(printf '%s' \"$clean\" | tr '\\n' ' ' | cut -c1-60)\"; " +
            "else " +
            "  echo 'EMPTY|'; " +
            "fi"
        ]
        stdout: SplitParser {
            onRead: data => {
                const raw = (data || "").trim();
                if (!raw) return;
                if (raw.startsWith("OK|")) {
                    root.ocrToast(true, raw.slice(3).trim());
                } else if (raw.startsWith("EMPTY|")) {
                    root.ocrToast(false, "Nenhum texto detectado");
                }
            }
        }
    }

    Timer {
        interval: 4000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // Checa estado do Wi-Fi via nmcli
    Process {
        id: wifiProc
        command: [
            "sh", "-c",
            "radio=$(nmcli -t -f WIFI g 2>/dev/null | head -n1); " +
            "ssid=$(nmcli -t -f ACTIVE,SSID dev wifi 2>/dev/null | awk -F: '$1==\"yes\"{print $2; exit}'); " +
            "printf '%s|%s\\n' \"$radio\" \"$ssid\""
        ]

        stdout: SplitParser {
            onRead: data => {
                if (!data) return;
                const parts = data.trim().split("|");
                root.wifiEnabled = (parts[0] || "").toLowerCase() === "enabled";
                root.wifiSsid = parts[1] || "";
                root.wifiConnected = root.wifiEnabled && root.wifiSsid !== "";
            }
        }
    }

    // Checa estado do Bluetooth e dispositivos conectados via bluetoothctl
    Process {
        id: btProc
        command: [
            "sh", "-c",
            "info=$(bluetoothctl show 2>/dev/null); " +
            "if [ -z \"$info\" ]; then echo 'none|'; exit 0; fi; " +
            "if echo \"$info\" | grep -q 'Powered: yes'; then st='on'; else st='off'; fi; " +
            "devs=''; " +
            "if [ \"$st\" = 'on' ]; then " +
            "  while read -r _ mac name; do " +
            "    [ -z \"$mac\" ] && continue; " +
            "    bat=$(bluetoothctl info \"$mac\" 2>/dev/null | sed -n 's/.*Battery Percentage:.*(\\([0-9]*\\)).*/\\1/p' | head -n1); " +
            "    [ -z \"$bat\" ] && bat='-1'; " +
            "    devs=\"${devs}${devs:+;;}${mac}::${name}::${bat}\"; " +
            "  done <<EOF\n$(bluetoothctl devices Connected 2>/dev/null)\nEOF\n" +
            "fi; " +
            "printf '%s|%s\\n' \"$st\" \"$devs\""
        ]

        stdout: SplitParser {
            onRead: data => {
                const raw = (data || "").trim();
                const pipeIdx = raw.indexOf("|");
                const st = pipeIdx >= 0 ? raw.slice(0, pipeIdx) : raw;
                const devStr = pipeIdx >= 0 ? raw.slice(pipeIdx + 1) : "";

                if (st === "none" || st === "") {
                    root.bluetoothAvailable = false;
                    root.bluetoothEnabled = false;
                    root.connectedBluetoothDevices = [];
                    return;
                }

                root.bluetoothAvailable = true;
                root.bluetoothEnabled = (st === "on");

                const nextList = [];
                const nextMap = {};
                if (devStr !== "") {
                    const entries = devStr.split(";;");
                    for (const entry of entries) {
                        const parts = entry.split("::");
                        if (parts.length < 2) continue;
                        const mac = parts[0];
                        const name = parts[1] || mac;
                        const bat = parseInt(parts[2], 10);
                        const obj = { mac: mac, name: name, battery: isNaN(bat) ? -1 : bat };
                        nextList.push(obj);
                        nextMap[mac] = obj;
                    }
                }

                if (root._btInitialized) {
                    for (const mac in nextMap) {
                        if (!root._prevBtMap[mac]) {
                            root.bluetoothDeviceToast(true, nextMap[mac].name, nextMap[mac].battery);
                        }
                    }
                    for (const mac in root._prevBtMap) {
                        if (!nextMap[mac]) {
                            root.bluetoothDeviceToast(false, root._prevBtMap[mac].name, -1);
                        }
                    }
                } else {
                    root._btInitialized = true;
                }

                root._prevBtMap = nextMap;
                root.connectedBluetoothDevices = nextList;
            }
        }
    }

    // Checa bateria via /sys/class/power_supply
    Process {
        id: batProc
        command: [
            "sh", "-c",
            "for b in /sys/class/power_supply/BAT*; do " +
            "  if [ -f \"$b/capacity\" ]; then " +
            "    printf '%s|%s\\n' \"$(cat \"$b/capacity\")\" \"$(cat \"$b/status\" 2>/dev/null)\"; exit 0; " +
            "  fi; " +
            "done; echo 'none'"
        ]

        stdout: SplitParser {
            onRead: data => {
                const s = (data || "").trim();
                if (s === "" || s === "none") {
                    root.hasBattery = false;
                    return;
                }
                const parts = s.split("|");
                const pct = parseInt(parts[0], 10);
                if (!isNaN(pct)) {
                    const clampedPct = Math.max(0, Math.min(100, pct));
                    const st = (parts[1] || "").toLowerCase();
                    const nextCharging = (st === "charging" || st === "full");

                    if (root._batInitialized) {
                        if (nextCharging !== root.batteryCharging) {
                            root.chargingToast(nextCharging, clampedPct);
                        }
                        if (!nextCharging && clampedPct <= 20 && !root._lowBatWarned) {
                            root._lowBatWarned = true;
                            root.lowBatteryToast(clampedPct);
                        } else if (nextCharging || clampedPct > 25) {
                            root._lowBatWarned = false;
                        }
                    } else {
                        root._batInitialized = true;
                    }

                    root.hasBattery = true;
                    root.batteryPercent = clampedPct;
                    root.batteryCharging = nextCharging;
                }
            }
        }
    }

    function toggleWifi() {
        const next = !wifiEnabled;
        wifiEnabled = next;
        if (!next) {
            wifiConnected = false;
            wifiSsid = "";
            wifiNetworks = [];
        }
        Quickshell.execDetached(["nmcli", "radio", "wifi", next ? "on" : "off"]);
        delayedRefresh.restart();
    }

    function scanWifi(rescan) {
        if (wifiScanProc.running) return;
        wifiError = "";
        wifiScanning = true;
        wifiScanProc.command = [
            "nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY",
            "dev", "wifi", "list", "--rescan", rescan ? "yes" : "auto"
        ];
        wifiScanProc.running = true;
    }

    function connectWifi(ssid, password) {
        if (!ssid || wifiConnectProc.running) return;
        wifiError = "";
        wifiConnectingSsid = ssid;
        if (password && password.length > 0) {
            wifiConnectProc.command = ["nmcli", "dev", "wifi", "connect", ssid, "password", password];
        } else {
            wifiConnectProc.command = ["nmcli", "dev", "wifi", "connect", ssid];
        }
        wifiConnectProc.running = true;
    }

    Process {
        id: wifiScanProc
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list"]

        stdout: StdioCollector {
            onStreamFinished: {
                root.wifiScanning = false;
                const lines = (text || "").split("\n");
                const bySsid = {};
                for (const line of lines) {
                    if (!line.trim()) continue;
                    // Formato nmcli -t escapando ':' internos como '\:'
                    const raw = line.replace(/\\:/g, "__COLON__");
                    const parts = raw.split(":");
                    if (parts.length < 4) continue;
                    const active = parts[0].trim() === "*";
                    const ssid = parts[1].replace(/__COLON__/g, ":").trim();
                    const signal = parseInt(parts[2], 10) || 0;
                    const security = parts.slice(3).join(":").replace(/__COLON__/g, ":").trim();
                    if (!ssid) continue;

                    const prev = bySsid[ssid];
                    if (!prev || active || (!prev.active && signal > prev.signal)) {
                        bySsid[ssid] = {
                            ssid: ssid,
                            signal: signal,
                            security: security,
                            secured: security !== "" && security !== "--",
                            active: active
                        };
                    }
                }
                const list = Object.values(bySsid);
                list.sort((a, b) => {
                    if (a.active !== b.active) return a.active ? -1 : 1;
                    return b.signal - a.signal;
                });
                root.wifiNetworks = list;
            }
        }
    }

    Process {
        id: wifiConnectProc
        property string _err: ""
        command: ["true"]

        stderr: StdioCollector {
            onStreamFinished: wifiConnectProc._err = (text || "").trim()
        }

        onExited: exitCode => {
            const target = root.wifiConnectingSsid;
            root.wifiConnectingSsid = "";
            if (exitCode === 0) {
                root.wifiError = "";
                root.wifiConnectResult(true, target, "");
                root.refresh();
                root.scanWifi(false);
            } else {
                const msg = wifiConnectProc._err || "Falha ao conectar (verifique a senha)";
                root.wifiError = msg;
                root.wifiConnectResult(false, target, msg);
            }
            wifiConnectProc._err = "";
        }
    }

    function toggleBluetooth() {
        if (!bluetoothAvailable) return;
        const next = !bluetoothEnabled;
        bluetoothEnabled = next;
        Quickshell.execDetached(["bluetoothctl", "power", next ? "on" : "off"]);
        delayedRefresh.restart();
    }

    function disconnectBluetooth(mac) {
        if (!mac) return;
        Quickshell.execDetached(["bluetoothctl", "disconnect", mac]);
        delayedRefresh.restart();
    }

    function cyclePowerProfile() {
        if (!powerProfileAvailable) return;
        const order = ["power-saver", "balanced", "performance"];
        const idx = order.indexOf(powerProfile);
        const next = order[(idx + 1) % order.length];
        powerProfile = next;
        Quickshell.execDetached(["powerprofilesctl", "set", next]);
        delayedRefresh.restart();
    }

    function toggleCaffeine() {
        caffeineEnabled = !caffeineEnabled;
    }

    function toggleNightLight() {
        const next = !nightLightEnabled;
        nightLightEnabled = next;
        if (next) {
            Quickshell.execDetached(["wlsunset", "-t", String(Settings.nightLightTemp), "-T", "6500"]);
        } else {
            Quickshell.execDetached(["pkill", "-x", "wlsunset"]);
        }
        delayedRefresh.restart();
    }

    signal requestLock()
    signal requestLockForSuspend()

    property bool lockSecure: false
    property bool _pendingSuspend: false
    property bool _pendingSleepInhibit: false
    readonly property string sleepInhibitScript: (Quickshell.env("HOME") || "/home/vimi") + "/.config/quickshell/scripts/sleep-inhibit.py"

    function setLockSecure(secure) {
        lockSecure = !!secure;
        if (lockSecure) {
            if (_pendingSleepInhibit) {
                _pendingSleepInhibit = false;
                if (sleepInhibitProc.running) {
                    sleepInhibitProc.write("ready\n");
                }
            }
            if (_pendingSuspend) {
                _pendingSuspend = false;
                Quickshell.execDetached(["systemctl", "suspend"]);
            }
        }
    }

    function cancelPendingSuspend() {
        _pendingSuspend = false;
        _pendingSleepInhibit = false;
    }

    function lockSession() {
        requestLock();
    }

    function suspendSession() {
        if (lockSecure) {
            _pendingSuspend = false;
            Quickshell.execDetached(["systemctl", "suspend"]);
            return;
        }
        _pendingSuspend = true;
        requestLockForSuspend();
    }

    function rebootSession() {
        Quickshell.execDetached(["systemctl", "reboot"]);
    }

    function poweroffSession() {
        Quickshell.execDetached(["systemctl", "poweroff"]);
    }

    function triggerTestToast(kind) {
        if (kind === "charging") {
            chargingToast(true, batteryPercent);
        } else if (kind === "unplugged") {
            chargingToast(false, batteryPercent);
        } else if (kind === "battery_low") {
            lowBatteryToast(15);
        } else if (kind === "bt_connected") {
            bluetoothDeviceToast(true, "AirPods Pro", 85);
        } else if (kind === "bt_disconnected") {
            bluetoothDeviceToast(false, "AirPods Pro", -1);
        }
    }

    Timer {
        id: delayedRefresh
        interval: 1200
        repeat: false
        onTriggered: root.refresh()
    }

    Process {
        id: sleepInhibitProc
        running: true
        stdinEnabled: true
        command: ["python3", "-u", root.sleepInhibitScript]

        stdout: SplitParser {
            onRead: data => {
                const line = (data || "").trim();
                if (line === "prepare_for_sleep") {
                    if (root.lockSecure) {
                        if (sleepInhibitProc.running) {
                            sleepInhibitProc.write("ready\n");
                        }
                    } else {
                        root._pendingSleepInhibit = true;
                        root.requestLockForSuspend();
                    }
                } else if (line === "resumed") {
                    root.refresh();
                }
            }
        }
    }
}
