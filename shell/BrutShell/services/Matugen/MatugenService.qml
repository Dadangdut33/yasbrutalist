pragma ComponentBehavior: Bound

import QtQuick
import "../.."
import Yasb
import "../../../BrutSkin"
import "../../Model.js" as Model
import "../../ProcessData.js" as ProcessData

// Runs matugen in the background for the configured source monitor and maps
// generated Material You colors into Skin. Queues rapid scheme changes cleanly.
QtObject {
    id: service

    readonly property string script: decodeURIComponent(Qt.resolvedUrl("../../scripts/matugen.ps1").toString().replace("file:///", ""))
    property bool available: true
    property bool checked: false
    property bool busy: runner.running
    property string status: ""
    property string lastImage: ""
    property string currentWallpaper: ""
    readonly property PaletteCache cache: PaletteCache {
        limit: Model.matugenSettings(Shell.state).cacheLimit
    }
    property var activeRun: null
    property int serial: 0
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

    readonly property Process checker: Process {
        id: checker
        format: "json"
        timeout: 8000
        onFinished: {
            service.checked = true
            if (data && data.ok) {
                service.available = !!data.available
                if (!service.currentWallpaper) service.currentWallpaper = data.wallpaper ?? ""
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
        onFinished: service.complete(data)
        onFailed: service.complete(null)
    }

    function complete(data) {
        const job = activeRun
        if (!job) return
        activeRun = null
        let theme = null
        if (data?.ok && data.matugen?.colors && data.image) {
            theme = Skin.buildMatugenTheme(data.matugen, data.mode || "dark", data.image)
            cache.put(theme, job.scheme, job.mode)
        }
        if (job.id === serial) {
            if (!theme) status = data?.error || "Matugen could not generate a palette."
            else status = ""
            job.done(theme)
        }
        Qt.callLater(service.runQueued)
    }

    function runQueued() {
        if (runner.running || !queuedRun || Shell.shuttingDown) return
        const job = queuedRun
        queuedRun = null
        start(job)
    }

    function apply(theme, cfg, duration, cached) {
        if (!theme || Shell.shuttingDown) return
        Skin.applyMatugen(theme, cfg.autoSwitch, duration)
        const wp = Shell.wallpapers
        const source = (wp.accentSource || "").replace(/\\/g, "/").toLowerCase()
        if (wp.useShellLayer && wp.config.syncWindows && theme.accent && source.endsWith(".webp")
                && source === theme.source.replace(/\\/g, "/").toLowerCase())
            wp.scheduleAccentColor(theme.source, theme.accent)
        lastImage = theme.source
        currentWallpaper = theme.source
        const name = theme.source.replace(/\\/g, "/").split("/").pop()
        const scheme = Model.matugenSchemes.find(s => s.id === cfg.scheme)?.name || cfg.scheme
        status = (cached ? "Cached " : "Generated ") + scheme + " · " + theme.mode + " palette from " + name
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

    // Manual generation always refreshes the cache, including files replaced in place.
    function generate(imagePath, schemeOverride, modeOverride, switchOverride, monitorOverride) {
        const cfg = Model.matugenSettings(Shell.state)
        cfg.scheme = schemeOverride || cfg.scheme
        cfg.mode = modeOverride || cfg.mode
        cfg.monitor = monitorOverride || cfg.monitor
        if (switchOverride !== undefined) cfg.autoSwitch = !!switchOverride
        const target = resolveMonitor(cfg.monitor)
        const layer = Shell.wallpapers.useShellLayer ? Shell.wallpaperLayer : null
        const path = imagePath || layer?.currentPathFor(target.name) || ""
        request(path, cfg, false, theme => service.apply(theme, cfg))
    }

    function request(path, cfg, allowCache, done) {
        const id = ++serial
        const old = queuedRun || activeRun
        queuedRun = null
        if (old && old.id === id - 1) old.done(null)
        const hit = allowCache ? cache.lookup(path, cfg.scheme, cfg.mode) : null
        if (hit) {
            done(hit, true)
            return
        }
        const job = { id, image: path, scheme: cfg.scheme, mode: cfg.mode, monitor: cfg.monitor, done }
        if (runner.running || activeRun) {
            queuedRun = job
            status = "Queued " + cfg.scheme + "…"
            return
        }
        start(job)
    }

    function start(job) {
        activeRun = job
        const target = resolveMonitor(job.monitor)
        lastMonitor = job.monitor === "primary" ? "Primary" : target.name
        status = "Generating " + (Model.matugenSchemes.find(s => s.id === job.scheme)?.name || job.scheme) + " palette…"
        const cmd = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", script, "-Scheme", job.scheme, "-Mode", job.mode,
            "-MonitorIndex", String(target.index),
            "-MonitorX", String(target.x),
            "-MonitorY", String(target.y)
        ]
        if (job.image) cmd.push("-ImageBase64", ProcessData.toBase64Utf8(job.image))
        runner.command = cmd
        if (typeof runner.run === "function") runner.run()
        else runner.start()
    }
}
