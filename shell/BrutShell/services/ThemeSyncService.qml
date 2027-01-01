pragma ComponentBehavior: Bound

import QtQuick
import ".."
import Yasb
import "../../BrutSkin"
import "../Model.js" as Model
import "../ProcessData.js" as ProcessData

// Exports the active Yasbrutalist theme palette to installed Windows apps
// (Windows Terminal, Vencord/Equicord/Vesktop/BetterDiscord, VS Code, Cursor, Spicetify, WezTerm, Alacritty, Obsidian, CSS/JSON).
QtObject {
    id: service

    readonly property string script: decodeURIComponent(Qt.resolvedUrl("../scripts/theme_export.ps1").toString().replace("file:///", ""))
    readonly property var config: Model.themeSyncSettings(Shell.state)
    property var apps: []
    property string exportDir: ""
    property bool busy: detectProc.running || exportProc.running
    property var lastResults: []
    property string statusMessage: ""
    property bool statusError: false
    property bool detectedOnce: false

    function detect(customPaths) {
        if (Shell.shuttingDown || detectProc.running) return
        const args = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", script, "-Action", "detect"
        ]
        const map = (customPaths && typeof customPaths === "object") ? customPaths : (config.paths || {})
        if (Object.keys(map).length > 0) args.push("-CustomPathsBase64", ProcessData.toBase64Utf8(JSON.stringify(map)))
        detectProc.command = args
        if (typeof detectProc.run === "function") detectProc.run()
        else if (typeof detectProc.start === "function") detectProc.start()
    }

    function exportTheme(themeObj, targets, setTerminalDefault, customPaths, colors) {
        if (Shell.shuttingDown) return
        const list = ProcessData.toList(targets !== undefined ? targets : config.targets)
        if (!list.length) {
            statusError = true
            statusMessage = "Select at least one app to export."
            return
        }
        if (exportProc.running) return
        statusError = false
        statusMessage = "Exporting " + (themeObj?.name || Skin.current.name) + " to " + list.length + " target(s)…"
        const palette = Object.assign({}, themeObj || Skin.current)
        const overrides = colors ?? config.colors
        palette.exportColors = {}
        for (const id of list) {
            if (overrides[id]) palette.exportColors[id] = overrides[id]
        }
        const payload = ProcessData.toBase64Utf8(JSON.stringify(palette))
        const args = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", script, "-Action", "export",
            "-ThemeBase64", payload,
            "-Targets", list.join(",")
        ]
        const setDef = setTerminalDefault !== undefined ? !!setTerminalDefault : !!config.setTerminalDefault
        if (setDef) args.push("-SetTerminalDefault")
        const map = (customPaths && typeof customPaths === "object") ? customPaths : (config.paths || {})
        if (Object.keys(map).length > 0) args.push("-CustomPathsBase64", ProcessData.toBase64Utf8(JSON.stringify(map)))
        exportProc.command = args
        if (typeof exportProc.run === "function") exportProc.run()
        else if (typeof exportProc.start === "function") exportProc.start()
    }

    function revertTargets(targets, customPaths) {
        if (Shell.shuttingDown || exportProc.running) return
        const list = ProcessData.toList(targets !== undefined ? targets : config.targets)
        if (!list.length) {
            statusError = true
            statusMessage = "Select at least one app to revert."
            return
        }
        statusError = false
        statusMessage = "Reverting Yasbrutalist theme from " + list.length + " target(s)…"
        const args = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", script, "-Action", "revert",
            "-Targets", list.join(",")
        ]
        const map = (customPaths && typeof customPaths === "object") ? customPaths : (config.paths || {})
        if (Object.keys(map).length > 0) args.push("-CustomPathsBase64", ProcessData.toBase64Utf8(JSON.stringify(map)))
        exportProc.command = args
        if (typeof exportProc.run === "function") exportProc.run()
        else if (typeof exportProc.start === "function") exportProc.start()
    }

    // Debounced auto-sync when theme switches (including Matugen & Custom themes)
    readonly property Timer autoSyncTimer: Timer {
        interval: 450
        repeat: false
        onTriggered: {
            if (!Shell.shuttingDown && service.config.autoSync && service.config.targets.length > 0)
                service.exportTheme(Skin.current, service.config.targets, service.config.setTerminalDefault, service.config.paths)
        }
    }

    readonly property Connections skinWatcher: Connections {
        target: Skin
        function onCurrentChanged() {
            if (!Shell.shuttingDown && service.config.autoSync && service.config.targets.length > 0)
                service.autoSyncTimer.restart()
        }
    }

    readonly property Process detectProc: Process {
        id: detectProc
        format: "json"
        timeout: 10000
        onFinished: {
            if (data && data.ok) {
                service.apps = ProcessData.toList(data.apps)
                service.exportDir = String(data.exportDir || "")
                service.detectedOnce = true
            }
        }
    }

    readonly property Process exportProc: Process {
        id: exportProc
        format: "json"
        timeout: 15000
        onFinished: {
            if (data && data.ok) {
                const res = ProcessData.toList(data.results)
                service.lastResults = res
                if (data.exportDir) service.exportDir = String(data.exportDir)
                const okCount = res.filter(r => r && r.ok).length
                const failCount = res.length - okCount
                service.statusError = failCount > 0 && okCount === 0
                if (data.action === "revert") {
                    service.statusMessage = "Reverted " + okCount + " of " + res.length + " target(s)."
                } else {
                    service.statusMessage = "Exported '" + (data.theme || Skin.current.name) + "' to " + okCount + " of " + res.length + " app(s)"
                        + (failCount > 0 ? (" (" + failCount + " skipped/failed).") : ".")
                }
            } else {
                service.statusError = true
                service.statusMessage = data?.error || "Theme export failed."
            }
        }
        onFailed: err => {
            service.statusError = true
            service.statusMessage = err || "Theme export process failed."
        }
    }
}
