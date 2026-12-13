import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../../components"

Scope {
    id: root

    property var screen: null
    property bool active: false
    property string initialMode: "region" // "region" | "screen" | "window"
    signal requestClose()

    property string mode: "region"
    property string saveAction: "both" // "copy" | "save" | "both"
    property string freezePath: ""
    property bool freezeReady: false
    property bool capturing: false

    // Seleção em coordenadas locais da tela (px lógicos)
    property bool hasSelection: false
    property bool dragging: false
    property real startX: 0
    property real startY: 0
    property real selX: 0
    property real selY: 0
    property real selW: 0
    property real selH: 0

    readonly property string outputName: root.screen ? root.screen.name : ""

    onActiveChanged: {
        if (active) {
            root.mode = root.initialMode || "region";
            root.hasSelection = false;
            root.dragging = false;
            root.freezeReady = false;
            root.capturing = false;
            root.selX = 0;
            root.selY = 0;
            root.selW = 0;
            root.selH = 0;
            startFreeze();
        } else {
            cleanupFreeze();
        }
    }

    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"

    function startFreeze() {
        const out = root.outputName || "default";
        const path = root.runtimeDir + "/qs_freeze_" + out.replace(/[^a-zA-Z0-9_-]/g, "_") + "_" + Date.now() + ".png";
        root.freezePath = path;
        const cmd = root.outputName
            ? ["grim", "-o", root.outputName, path]
            : ["grim", path];
        freezeProc.command = cmd;
        freezeProc.running = true;
    }

    function cleanupFreeze() {
        if (root.freezePath !== "") {
            Quickshell.execDetached(["rm", "-f", root.freezePath]);
            root.freezePath = "";
        }
        root.freezeReady = false;
    }

    Process {
        id: freezeProc
        onExited: (code) => {
            if (code === 0 && root.active) {
                root.freezeReady = true;
                if (root.mode === "screen") {
                    root.selX = 0;
                    root.selY = 0;
                    root.selW = root.screen ? root.screen.width : 1920;
                    root.selH = root.screen ? root.screen.height : 1080;
                    root.hasSelection = true;
                }
            } else if (root.active) {
                root.requestClose();
            }
        }
    }

    Process {
        id: exportProc
        onExited: (code) => {
            root.capturing = false;
            root.requestClose();
        }
    }

    function executeCapture() {
        if (!root.freezeReady || root.capturing) return;
        if (root.mode === "region" && (!root.hasSelection || root.selW < 4 || root.selH < 4)) return;

        root.capturing = true;

        const sw = root.screen ? root.screen.width : 1920;
        const sh = root.screen ? root.screen.height : 1080;
        const x = root.mode === "screen" ? 0 : Math.round(root.selX);
        const y = root.mode === "screen" ? 0 : Math.round(root.selY);
        const w = root.mode === "screen" ? sw : Math.round(root.selW);
        const h = root.mode === "screen" ? sh : Math.round(root.selH);

        const pyScript = `
import os, subprocess, sys
from datetime import datetime
from PIL import Image

freeze_path, mode, action = sys.argv[1], sys.argv[2], sys.argv[3]
x, y, w, h, sw, sh = map(int, sys.argv[4:10])

img = Image.open(freeze_path)
iw, ih = img.size

if mode == "region":
    sx = iw / max(1, sw)
    sy = ih / max(1, sh)
    left = max(0, int(round(x * sx)))
    top = max(0, int(round(y * sy)))
    right = min(iw, int(round((x + w) * sx)))
    bottom = min(ih, int(round((y + h) * sy)))
    if right > left and bottom > top:
        img = img.crop((left, top, right, bottom))

pic_dir = subprocess.check_output(["xdg-user-dir", "PICTURES"], text=True).strip() or os.path.expanduser("~/Pictures")
shot_dir = os.path.join(pic_dir, "Screenshots")
os.makedirs(shot_dir, exist_ok=True)
out_file = os.path.join(shot_dir, f"Screenshot_{datetime.now().strftime('%Y%m%d_%H%M%S')}.png")

if action in ("save", "both"):
    img.save(out_file, "PNG")
    target_for_clip = out_file
else:
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
    target_for_clip = os.path.join(runtime_dir, "qs_shot_clip.png")
    img.save(target_for_clip, "PNG")

if action in ("copy", "both"):
    with open(target_for_clip, "rb") as f:
        subprocess.run(["wl-copy", "--type", "image/png"], input=f.read(), check=False)

summary = "Captura salva e copiada" if action == "both" else ("Captura copiada" if action == "copy" else "Captura salva")
body = os.path.basename(out_file) if action in ("save", "both") else "Imagem na área de transferência"
subprocess.run(["notify-send", "-a", "Captura de Tela", "-i", target_for_clip, summary, body], check=False)

if action == "copy" and os.path.exists(target_for_clip):
    os.remove(target_for_clip)
`;

        exportProc.command = [
            "python3", "-c", pyScript,
            root.freezePath, root.mode, root.saveAction,
            String(x), String(y), String(w), String(h), String(sw), String(sh)
        ];
        exportProc.running = true;
    }

    Loader {
        active: root.active && root.freezeReady
        sourceComponent: Component {
            PanelWindow {
                id: overlayWin
                screen: root.screen

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }
                exclusiveZone: -1
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "quickshell:screenshot"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

                Item {
                    id: keyScope
                    anchors.fill: parent
                    focus: true

                    Keys.onEscapePressed: root.requestClose()
                    Keys.onReturnPressed: root.executeCapture()
                    Keys.onEnterPressed: root.executeCapture()
                }

                // Frame congelado da tela
                Image {
                    id: frozenImg
                    anchors.fill: parent
                    source: root.freezePath !== "" ? ("file://" + root.freezePath) : ""
                    fillMode: Image.Stretch
                    cache: false
                    smooth: false
                }

                // Scrim escuro fora da seleção (4 retângulos ao redor do recorte)
                Rectangle {
                    visible: root.hasSelection && root.selW > 1 && root.selH > 1
                    x: 0; y: 0; width: parent.width; height: Math.max(0, root.selY)
                    color: Colors.withAlpha(Colors.scrim, 0.50)
                }
                Rectangle {
                    visible: root.hasSelection && root.selW > 1 && root.selH > 1
                    x: 0; y: root.selY + root.selH; width: parent.width; height: Math.max(0, parent.height - (root.selY + root.selH))
                    color: Colors.withAlpha(Colors.scrim, 0.50)
                }
                Rectangle {
                    visible: root.hasSelection && root.selW > 1 && root.selH > 1
                    x: 0; y: root.selY; width: Math.max(0, root.selX); height: Math.max(0, root.selH)
                    color: Colors.withAlpha(Colors.scrim, 0.50)
                }
                Rectangle {
                    visible: root.hasSelection && root.selW > 1 && root.selH > 1
                    x: root.selX + root.selW; y: root.selY; width: Math.max(0, parent.width - (root.selX + root.selW)); height: Math.max(0, root.selH)
                    color: Colors.withAlpha(Colors.scrim, 0.50)
                }

                // Scrim total quando ainda não há seleção
                Rectangle {
                    visible: !root.hasSelection || root.selW <= 1 || root.selH <= 1
                    anchors.fill: parent
                    color: Colors.withAlpha(Colors.scrim, 0.45)
                }

                // Área de arrasto para seleção de região
                MouseArea {
                    id: dragArea
                    anchors.fill: parent
                    enabled: root.mode === "region"
                    cursorShape: Qt.CrossCursor

                    onPressed: (mouse) => {
                        root.dragging = true;
                        root.hasSelection = true;
                        root.startX = mouse.x;
                        root.startY = mouse.y;
                        root.selX = mouse.x;
                        root.selY = mouse.y;
                        root.selW = 0;
                        root.selH = 0;
                    }

                    onPositionChanged: (mouse) => {
                        if (!root.dragging) return;
                        const cx = Math.max(0, Math.min(parent.width, mouse.x));
                        const cy = Math.max(0, Math.min(parent.height, mouse.y));
                        root.selX = Math.min(root.startX, cx);
                        root.selY = Math.min(root.startY, cy);
                        root.selW = Math.abs(cx - root.startX);
                        root.selH = Math.abs(cy - root.startY);
                    }

                    onReleased: {
                        root.dragging = false;
                        if (root.selW < 6 || root.selH < 6) {
                            root.hasSelection = false;
                        }
                    }

                    onDoubleClicked: {
                        if (root.hasSelection && root.selW >= 6 && root.selH >= 6) {
                            root.executeCapture();
                        }
                    }
                }

                // Borda da seleção Material 3 + alças nos cantos
                Rectangle {
                    visible: root.hasSelection && root.selW > 2 && root.selH > 2
                    x: root.selX
                    y: root.selY
                    width: root.selW
                    height: root.selH
                    color: "transparent"
                    border.width: 2
                    border.color: Colors.primary
                    radius: 2

                    // Badge com dimensões (W × H)
                    Rectangle {
                        visible: root.mode === "region"
                        x: 0
                        y: root.selY > 34 ? -30 : (parent.height + 8)
                        width: dimText.implicitWidth + 16
                        height: 24
                        radius: 12
                        color: Colors.withAlpha(Tokens.islandBg, 0.92)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.14)

                        Text {
                            id: dimText
                            anchors.centerIn: parent
                            text: Math.round(root.selW) + " × " + Math.round(root.selH)
                            color: Tokens.islandText
                            font.family: Tokens.fontMono
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            renderType: Text.NativeRendering
                        }
                    }
                }

                // Barra flutuante estilo Dynamic Island / macOS na parte inferior
                Rectangle {
                    id: toolbar
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 28
                    width: toolbarRow.implicitWidth + 20
                    height: 46
                    radius: 23
                    color: Colors.withAlpha(Tokens.islandBg, 0.94)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.14)

                    // Bloqueia cliques da barra de iniciar seleção por trás
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {}
                    }

                    RowLayout {
                        id: toolbarRow
                        anchors.centerIn: parent
                        spacing: 6

                        // Modos: Região / Tela Inteira
                        Repeater {
                            model: [
                                { id: "region", label: "Região", icon: "screenshot" },
                                { id: "screen", label: "Tela Inteira", icon: "monitor" }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool selected: root.mode === modelData.id
                                implicitWidth: modeContent.implicitWidth + 18
                                implicitHeight: 32
                                radius: 16
                                color: selected
                                    ? Colors.primaryContainer
                                    : (modeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent")

                                Behavior on color { ColorAnimation { duration: Tokens.animInstant } }

                                RowLayout {
                                    id: modeContent
                                    anchors.centerIn: parent
                                    spacing: 6

                                    M3Icon {
                                        name: modelData.icon
                                        size: 14
                                        color: selected ? Colors.onPrimaryContainerColor : Tokens.islandText
                                    }
                                    Text {
                                        text: modelData.label
                                        color: selected ? Colors.onPrimaryContainerColor : Tokens.islandText
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: 12
                                        font.weight: selected ? Font.DemiBold : Font.Normal
                                        renderType: Text.NativeRendering
                                    }
                                }

                                MouseArea {
                                    id: modeMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.mode = modelData.id;
                                        if (modelData.id === "screen") {
                                            root.selX = 0;
                                            root.selY = 0;
                                            root.selW = overlayWin.width;
                                            root.selH = overlayWin.height;
                                            root.hasSelection = true;
                                        } else {
                                            root.hasSelection = false;
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            implicitWidth: 1
                            implicitHeight: 20
                            color: Qt.rgba(1, 1, 1, 0.16)
                        }

                        // Ação de saída: Copiar / Salvar / Ambos
                        Repeater {
                            model: [
                                { id: "copy", label: "Copiar", icon: "copy" },
                                { id: "save", label: "Salvar", icon: "download" },
                                { id: "both", label: "Ambos", icon: "check" }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool selected: root.saveAction === modelData.id
                                implicitWidth: actContent.implicitWidth + 16
                                implicitHeight: 32
                                radius: 16
                                color: selected
                                    ? Qt.rgba(1, 1, 1, 0.16)
                                    : (actMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")

                                Behavior on color { ColorAnimation { duration: Tokens.animInstant } }

                                RowLayout {
                                    id: actContent
                                    anchors.centerIn: parent
                                    spacing: 5

                                    M3Icon {
                                        name: modelData.icon
                                        size: 13
                                        color: selected ? Colors.primary : Tokens.islandSubtext
                                    }
                                    Text {
                                        text: modelData.label
                                        color: selected ? Tokens.islandText : Tokens.islandSubtext
                                        font.family: Tokens.fontFamily
                                        font.pixelSize: 12
                                        font.weight: selected ? Font.Medium : Font.Normal
                                        renderType: Text.NativeRendering
                                    }
                                }

                                MouseArea {
                                    id: actMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.saveAction = modelData.id
                                }
                            }
                        }

                        Rectangle {
                            implicitWidth: 1
                            implicitHeight: 20
                            color: Qt.rgba(1, 1, 1, 0.16)
                        }

                        // Botão Capturar
                        Rectangle {
                            readonly property bool canCapture: root.mode === "screen" || (root.hasSelection && root.selW >= 6 && root.selH >= 6)
                            implicitWidth: capRow.implicitWidth + 20
                            implicitHeight: 32
                            radius: 16
                            color: canCapture ? Colors.primary : Colors.withAlpha(Colors.surfaceContainerHighest, 0.5)
                            opacity: canCapture ? 1.0 : 0.45

                            RowLayout {
                                id: capRow
                                anchors.centerIn: parent
                                spacing: 6

                                M3Icon {
                                    name: "screenshot"
                                    size: 14
                                    color: parent.parent.canCapture ? Colors.onPrimaryColor : Tokens.islandSubtext
                                }
                                Text {
                                    text: "Capturar"
                                    color: parent.parent.canCapture ? Colors.onPrimaryColor : Tokens.islandSubtext
                                    font.family: Tokens.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    renderType: Text.NativeRendering
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: parent.canCapture
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.executeCapture()
                            }
                        }

                        // Botão Fechar (Esc)
                        Rectangle {
                            implicitWidth: 32
                            implicitHeight: 32
                            radius: 16
                            color: closeMouse.containsMouse ? Colors.withAlpha(Colors.error, 0.22) : "transparent"

                            M3Icon {
                                anchors.centerIn: parent
                                name: "close"
                                size: 14
                                color: closeMouse.containsMouse ? Colors.error : Tokens.islandSubtext
                            }

                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.requestClose()
                            }
                        }
                    }
                }
            }
        }
    }
}
