pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../modules/globalmenu/data"

Singleton {
    id: root

    property string hostname: "Niri"

    readonly property var currentWindow: Niri.focusedWindow
    readonly property bool hasWindow: currentWindow !== null
    readonly property string appId: currentWindow ? (currentWindow.app_id || "") : ""
    readonly property string title: currentWindow ? (currentWindow.title || "") : ""
    readonly property string appName: formatName(appId, title)
    readonly property string category: classify(appId)
    readonly property var menus: menusFor(category)

    Process {
        id: hostnameProc
        command: ["hostname", "-s"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                const t = data.trim();
                if (t) root.hostname = t;
            }
        }
    }

    function _findCommonWord(classStr, titleStr) {
        if (!classStr || !titleStr) return null;
        const classWords = classStr.toLowerCase().split(/[\s_.-]+/);
        const titleWords = titleStr.toLowerCase().split(/[\s_.-]+/);
        const common = classWords.filter(w => w.length > 1 && titleWords.indexOf(w) !== -1);
        return common.length > 0 ? common[0] : null;
    }

    function formatName(winClass, winTitle) {
        if (!winClass && !winTitle) return root.hostname;

        const commonWord = _findCommonWord(winClass, winTitle);
        if (commonWord) {
            return commonWord.charAt(0).toUpperCase() + commonWord.slice(1);
        }

        let targetName = "";
        if (winClass && winClass !== "") {
            const parts = winClass.split(".");
            const base = parts.length > 1 ? parts[parts.length - 1] : winClass;
            targetName = base.charAt(0).toUpperCase() + base.slice(1);
        } else if (winTitle && winTitle !== "") {
            const segments = winTitle.split(/[-·—]/);
            targetName = segments[segments.length - 1].trim();
        }

        return targetName === "" ? root.hostname : targetName;
    }

    function classify(id) {
        if (!id) return "fallback";
        for (let i = 0; i < Categories.matchers.length; i++) {
            const m = Categories.matchers[i];
            const re = new RegExp(m.pattern, "i");
            if (re.test(id)) return m.category;
        }
        return "fallback";
    }

    function menusFor(cat) {
        switch (cat) {
        case "browser": return Browser.menus;
        case "vscode": return VsCode.menus;
        case "ide": return Ide.menus;
        case "terminal": return Terminal.menus;
        case "filemanager": return FileManager.menus;
        case "chat": return Chat.menus;
        case "office": return Office.menus;
        case "design": return Design.menus;
        case "media": return Media.menus;
        case "pdf": return Pdf.menus;
        case "zathura": return Zathura.menus;
        case "mail": return Mail.menus;
        case "texteditor": return TextEditor.menus;
        case "imageviewer": return ImageViewer.menus;
        default: return Fallback.menus;
        }
    }

    function _mapMod(mod) {
        switch (mod.toUpperCase()) {
        case "CTRL": return "ctrl";
        case "SHIFT": return "shift";
        case "ALT": return "alt";
        case "SUPER": return "logo";
        default: return "";
        }
    }

    function _normalizeKey(key) {
        if (!key) return "";
        if (key.length === 1 && key >= "A" && key <= "Z") {
            return key.toLowerCase();
        }
        return key;
    }

    function _buildWtypeArgs(mods, key) {
        const k = _normalizeKey(key);
        if (!k) return [];
        const args = [];
        const modList = (mods || "").trim().split(/\s+/).map(_mapMod).filter(m => m !== "");
        for (let i = 0; i < modList.length; i++) {
            args.push("-M", modList[i]);
        }
        args.push("-k", k);
        for (let i = modList.length - 1; i >= 0; i--) {
            args.push("-m", modList[i]);
        }
        return args;
    }

    function _shellQuote(arg) {
        return "'" + String(arg).replace(/'/g, "'\\''") + "'";
    }

    function triggerItem(item) {
        if (!item) return false;
        if (item.chord && item.chord.length > 0) {
            const cmds = [];
            for (let i = 0; i < item.chord.length; i++) {
                const step = item.chord[i];
                const args = _buildWtypeArgs(step.mods, step.key);
                if (args.length > 0) {
                    cmds.push("wtype " + args.map(_shellQuote).join(" "));
                }
            }
            if (cmds.length === 0) return false;
            Quickshell.execDetached(["sh", "-c", "sleep 0.04 && " + cmds.join(" && sleep 0.05 && ")]);
            return true;
        }
        if (item.key && item.key !== "") {
            const args = _buildWtypeArgs(item.mods, item.key);
            if (args.length === 0) return false;
            Quickshell.execDetached(["sh", "-c", "sleep 0.04 && wtype " + args.map(_shellQuote).join(" ")]);
            return true;
        }
        return false;
    }
}
