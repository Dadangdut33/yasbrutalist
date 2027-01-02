pragma ComponentBehavior: Bound

import QtQuick
import ".."
import Yasb
import "../../BrutSkin"
import "../Model.js" as Model

// Runs matugen in the background for the configured source monitor and maps
// generated Material You colors into Skin. Queues rapid scheme changes cleanly.
QtObject {
    id: service

    readonly property string script: decodeURIComponent(Qt.resolvedUrl("../scripts/matugen.ps1").toString().replace("file:///", ""))
    property bool available: true
    property bool checked: false
    property bool busy: runner.running
    property string status: ""
    property string lastImage: ""
    property string currentWallpaper: ""
    property bool pendingSwitch: true
    property string lastMonitor: "primary"
    property var queuedRun: null

    function resolveMonitor(monitorChoice) {
        const screens = Qt.application.screens
        if (!screens || !screens.length) return { index: 0, x: 2147483647, y: 2147483647, name: "primary" }
        const choice = monitorChoice || Model.matugenSettings(Shell.state).monitor || "primary"
        let idx = 0
        if (choice !== "primary") {
            for (let i = 0; i < screens.length; ++i) {
                if (screens[i].name === choice) { idx = i; break }
            }
        }
        const scr = screens[idx] ?? screens[0]
        return {
            index: idx,
            x: scr ? Math.round(scr.virtualX) : 2147483647,
            y: scr ? Math.round(scr.virtualY) : 2147483647,
            name: scr?.name || "primary"
        }
    }

    function runQueued() {
        if (!queuedRun) return
        const q = queuedRun
        queuedRun = null
        generate(q.image, q.scheme, q.mode, q.sw, q.monitor)
    }

    readonly property Process checker: Process {
        id: checker
        format: "json"
        timeout: 8000
        onFinished: {
            service.checked = true
            if (data && data.ok) {
                service.available = !!data.available
                service.currentWallpaper = data.wallpaper ?? ""
                if (!service.available)
                    service.status = "Matugen not found. Install with: cargo install matugen"
            }
        }
        onFailed: {
            service.checked = true
        }
    }

    readonly property Process runner: Process {
        id: runner
        format: "json"
        timeout: 20000
        onFinished: {
            if (!data || !data.ok) {
                service.status = data?.error || "Matugen did not return a valid palette."
                service.runQueued()
                return
            }
            const built = Skin.buildMatugenTheme(data.matugen, data.mode || "dark", data.image || "")
            Skin.applyMatugen(built, service.pendingSwitch)
            // GDI+ may not decode WebP. Only use a palette for the latest Shell Layer selection.
            const wp = Shell.wallpapers
            const source = (wp.accentSource || "").replace(/\\/g, "/").toLowerCase()
            if (wp.useShellLayer && wp.config.syncWindows && built?.accent && source.endsWith(".webp")
                    && source === (data.image || "").replace(/\\/g, "/").toLowerCase()) {
                Shell.syncWindowsAccent("", built.accent)
            }
            service.lastImage = data.image || ""
            service.currentWallpaper = data.image || service.currentWallpaper
            const name = (data.image || "").replace(/\\/g, "/").split("/").pop() || "wallpaper"
            const schemeName = Model.matugenSchemes.find(s => s.id === data.scheme)?.name || data.scheme || ""
            service.status = "Applied " + (schemeName ? schemeName + " · " : "") + (data.mode || "dark")
                + " palette from " + name + " (" + service.lastMonitor + ")"
            service.runQueued()
        }
        onFailed: {
            service.status = "Failed to run matugen."
            service.runQueued()
        }
    }

    function check(monitorOverride) {
        if (checker.running) return
        const target = resolveMonitor(monitorOverride)
        checker.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", script, "-Check",
            "-MonitorIndex", String(target.index),
            "-MonitorX", String(target.x),
            "-MonitorY", String(target.y)
        ]
        if (typeof checker.run === "function") checker.run()
        else if (typeof checker.start === "function") checker.start()
    }

    function generate(imagePath, schemeOverride, modeOverride, switchOverride, monitorOverride) {
        const cfg = Model.matugenSettings(Shell.state)
        const scheme = schemeOverride || cfg.scheme
        const mode = modeOverride || cfg.mode
        const monChoice = monitorOverride || cfg.monitor || "primary"
        const sw = switchOverride !== undefined ? !!switchOverride : cfg.autoSwitch
        if (runner.running) {
            queuedRun = { image: imagePath || "", scheme: scheme, mode: mode, sw: sw, monitor: monChoice }
            status = "Queued " + scheme + "…"
            return
        }
        const target = resolveMonitor(monChoice)
        pendingSwitch = sw
        lastMonitor = monChoice === "primary" ? "Primary" : target.name
        status = "Generating " + (Model.matugenSchemes.find(s => s.id === scheme)?.name || scheme) + " palette…"
        const cmd = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", script, "-Scheme", scheme, "-Mode", mode,
            "-MonitorIndex", String(target.index),
            "-MonitorX", String(target.x),
            "-MonitorY", String(target.y)
        ]
        if (imagePath && imagePath.trim() !== "") cmd.push("-Image", imagePath)
        runner.command = cmd
        if (typeof runner.run === "function") runner.run()
        else if (typeof runner.start === "function") runner.start()
    }
}
