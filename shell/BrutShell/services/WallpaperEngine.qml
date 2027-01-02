pragma ComponentBehavior: Bound

import QtQuick
import ".."
import Yasb
import "../../BrutSkin"
import "Matugen" as Matugen
import "../Model.js" as Model

// Global wallpaper auto-changer owned once by Shell. Supports shared settings
// (including per-monitor random images and transitions) and independent per-monitor schedules.
QtObject {
    id: engine

    readonly property var config: Model.wallpaperSettings(Shell.state)
    readonly property var screens: {
        const list = []
        const raw = Qt.application.screens
        for (let i = 0; i < raw.length; ++i) list.push(raw[i])
        return list
    }
    readonly property var sharedIndices: {
        const out = []
        for (let i = 0; i < screens.length; ++i) {
            if (!config.monitors[screens[i].name]?.custom) out.push(i)
        }
        return out
    }
    readonly property var customMonitors: {
        const out = []
        for (let i = 0; i < screens.length; ++i) {
            const name = screens[i].name
            const entry = config.monitors[name]
            if (entry?.custom) out.push({ index: i, name: name, profile: entry })
        }
        return out
    }

    readonly property Matugen.PaletteSync paletteSync: Matugen.PaletteSync { engine: engine }
    property string accentSource: ""
    property string accentColor: ""
    property bool accentAwaitingLayer: false
    property string lastSharedPath: ""
    property var lastSharedByMonitor: ({})
    property string status: ""
    property var pendingQueue: []

    function matugenMonitorIndex() {
        const m = Model.matugenSettings(Shell.state)
        if (!m.monitor || m.monitor === "primary") return 0
        const idx = screens.findIndex(s => s.name === m.monitor)
        return idx >= 0 ? idx : 0
    }

    function pickImage(images, previousPath, excludePaths) {
        if (!images || !images.length) return ""
        const excluded = Array.isArray(excludePaths) ? excludePaths : []
        let pool = Array.from(images).filter(img => img.path !== previousPath && !excluded.includes(img.path))
        if (!pool.length) pool = Array.from(images).filter(img => img.path !== previousPath)
        if (!pool.length) pool = images
        return pool[Math.floor(Math.random() * pool.length)].path ?? ""
    }

    function pickDistinctTransition(profile, previousTr) {
        if (!profile || profile.transition !== "random") return Model.pickTransition(profile)
        const pool = Array.isArray(profile.randomPool) && profile.randomPool.length
            ? profile.randomPool.filter(id => Model.allTransitionIds.includes(id))
            : Model.allTransitionIds
        if (!pool.length) return ""
        if (pool.length === 1 || !previousTr) return pool[Math.floor(Math.random() * pool.length)]
        const alt = pool.filter(id => id !== previousTr)
        const list = alt.length ? alt : pool
        return list[Math.floor(Math.random() * list.length)]
    }

    // YASB owns one transition engine for all WallpaperLibrary instances.
    // Image decoding and Windows' desktop update are outside transitionDuration.
    // When wallpaper.engine === "shell", Shell.wallpaperLayer renders GPU transitions
    // directly behind desktop icons simultaneously across monitors, and optionally
    // syncs Windows' system accent color directly without touching the native wallpaper.
    readonly property bool useShellLayer: config.engine === "shell" && !!Shell.wallpaperLayer
    property var activeStep: null
    readonly property Connections completion: Connections {
        target: engine.activeStep?.lib ?? null
        function onWallpaperSet(path) { engine.committed(path) }
    }

    function anyLayerSurfaceAnimating() {
        const layer = Shell.wallpaperLayer
        if (!layer?.surfaces) return false
        for (let i = 0; i < layer.surfaces.count; ++i) {
            const s = layer.surfaces.objectAt(i)
            if (s && (s.animating || s.pendingPath)) return true
        }
        return false
    }

    function onLayerWallpaperApplied(path) {
        if (!config.syncWindows || !accentSource) return
        if (anyLayerSurfaceAnimating()) return
        if (accentAwaitingLayer || path === accentSource) {
            accentAwaitingLayer = false
            accentSyncTimer.pendingPath = accentSource
            accentSyncTimer.pendingColor = accentColor
            accentSyncTimer.interval = 280
            accentSyncTimer.restart()
        }
    }

    function scheduleAccentColor(path, hexColor) {
        if (!useShellLayer || !config.syncWindows || !hexColor) return
        const normSource = (accentSource || "").replace(/\\/g, "/").toLowerCase()
        const normPath = String(path || "").replace(/\\/g, "/").toLowerCase()
        if (!normSource || normSource !== normPath) return
        accentColor = String(hexColor)
        accentSyncTimer.pendingPath = accentSource
        accentSyncTimer.pendingColor = accentColor
        if (!anyLayerSurfaceAnimating() && !accentAwaitingLayer) {
            accentSyncTimer.interval = 280
            accentSyncTimer.restart()
        }
    }

    readonly property Connections layerCompletion: Connections {
        target: Shell.wallpaperLayer
        function onWallpaperApplied(screenName, path, allScreens) {
            engine.onLayerWallpaperApplied(path)
        }
    }

    function applyViaShellLayer(steps) {
        const layer = Shell.wallpaperLayer
        if (!layer || !steps?.length) return false
        const byMonitor = Object.assign({}, lastSharedByMonitor)
        let anyOk = false
        let lastFile = ""
        let touchesMatugen = false
        let matugenPath = ""
        const mIdx = matugenMonitorIndex()

        const source = steps.find(step => step.screen === -1 || step.screen === mIdx)
        const plannedAccent = config.syncWindows ? (source?.path || steps[steps.length - 1]?.path || "") : ""
        accentSource = plannedAccent
        accentColor = ""
        accentAwaitingLayer = !!plannedAccent
        accentSyncTimer.pendingPath = plannedAccent
        accentSyncTimer.pendingColor = ""
        accentSyncTimer.stop()

        const gate = paletteSync.prepare(source, screens[mIdx], null)
        for (const step of steps) {
            const all = step.screen === -1
            const ok = layer.applyStep(all ? -1 : step.screen, step.path, step.transition ?? "", step.duration ?? 800, gate)
            if (!ok) continue
            anyOk = true
            lastFile = step.path
            for (const i of sharedIndices)
                if (all || i === step.screen) byMonitor[String(i)] = step.path
            if (all || step.screen === mIdx) {
                touchesMatugen = true
                matugenPath = step.path
            }
        }
        if (!anyOk) {
            accentSource = ""
            accentColor = ""
            accentAwaitingLayer = false
            accentSyncTimer.pendingPath = ""
            accentSyncTimer.pendingColor = ""
            accentSyncTimer.stop()
            status = "Wallpaper change failed"
            return false
        }
        lastSharedByMonitor = byMonitor
        status = steps.length > 1
            ? ("Set " + steps.length + " wallpapers on Shell Layer")
            : ("Set " + lastFile.replace(/\\/g, "/").split("/").pop() + (steps[0].screen === -1 ? " on all monitors" : ""))
        const accentPath = touchesMatugen && matugenPath ? matugenPath : lastFile
        if (config.syncWindows && accentPath) {
            accentSource = accentPath
            accentSyncTimer.pendingPath = accentPath
            if (!anyLayerSurfaceAnimating() && accentAwaitingLayer) {
                accentAwaitingLayer = false
                accentSyncTimer.interval = 280
                accentSyncTimer.restart()
            }
        }
        return true
    }

    readonly property Timer accentSyncTimer: Timer {
        id: accentSyncTimer
        property string pendingPath: ""
        property string pendingColor: ""
        interval: 280
        onTriggered: {
            if (Shell.shuttingDown || !engine.useShellLayer || !engine.config.syncWindows) {
                pendingPath = ""
                pendingColor = ""
                return
            }
            if (engine.anyLayerSurfaceAnimating() || Skin.capturingTheme || Skin.reveal < 1) {
                interval = 180
                restart()
                return
            }
            const p = pendingPath
            const c = pendingColor
            pendingPath = ""
            pendingColor = ""
            if (!p && !c) return
            Shell.syncWindowsAccent(c ? "" : p, c)
        }
    }

    function enqueueSteps(steps) {
        if (!steps?.length || Shell.shuttingDown) return false
        if (config.engine === "shell") return applyViaShellLayer(steps)
        return enqueueWindowsSteps(steps)
    }

    function enqueueWindowsSteps(steps) {
        if (!steps?.length || Shell.shuttingDown) return false
        let queue = pendingQueue.slice()
        for (const step of steps) {
            const all = step.screen === -1
            const display = all ? null : screens[step.screen]
            if (!all && !display) continue
            // Replace pending selections for the same display, never the in-flight one.
            queue = all ? [] : queue.filter(item => item.display !== display)
            queue.push(Object.assign({}, step, { display: display }))
        }
        pendingQueue = queue
        if (activeStep || queueTimer.running) return queue.length > 0
        return startNext()
    }

    function startNext() {
        if (Shell.shuttingDown || activeStep) return false
        if (config.engine === "shell") {
            pendingQueue = []
            return false
        }
        while (pendingQueue.length) {
            const step = pendingQueue[0]
            pendingQueue = pendingQueue.slice(1)
            // Never send a disconnected monitor's queued image to its replacement.
            const index = step.screen === -1 ? -1 : screens.indexOf(step.display)
            if (!step.lib || (step.screen !== -1 && index < 0)) continue
            activeStep = step
            const idx = matugenMonitorIndex()
            if ((index < 0 || index === idx) && paletteSync.prepare(step, screens[idx], job => engine.submitWindows(step, job)))
                return true
            return submitWindows(step, null)
        }
        return false
    }

    function committed(path) {
        const step = activeStep
        if (!step || path !== step.path) return
        watchdog.stop()
        const all = step.screen === -1
        const byMonitor = Object.assign({}, lastSharedByMonitor)
        for (const i of sharedIndices)
            if (all || screens[i] === step.display) byMonitor[String(i)] = path
        lastSharedByMonitor = byMonitor
        status = "Set " + path.replace(/\\/g, "/").split("/").pop() + (all ? " on all monitors" : "")
        // wallpaperSet means Windows accepted the path. The compositor may
        // still be presenting the last frame when this signal arrives.
        queueTimer.restart()
        activeStep = null
    }

    function applyToScreens(lib, path, targetIndices, durationMs, transitionId) {
        if (!path || targetIndices?.some(i => !screens[i])) return false
        const targets = !targetIndices?.length || targetIndices.length === screens.length ? [-1] : targetIndices
        return enqueueSteps(targets.map(idx => ({
            lib: lib, path: path, screen: idx, transition: transitionId ?? lib.transition,
            duration: durationMs ?? 800
        })))
    }

    function submitWindows(step, job) {
        if (activeStep !== step || Shell.shuttingDown) return false
        const index = step.screen === -1 ? -1 : screens.indexOf(step.display)
        if (config.engine !== "shell" && step.lib && (step.screen === -1 || index >= 0)) {
            step.lib.transition = step.transition ?? ""
            step.lib.transitionDuration = step.duration ?? 800
            watchdog.interval = (step.duration ?? 800) + 10000
            watchdog.restart()
            // YASB exposes wallpaperSet only after the native operation. Start
            // the theme as soon as the request is accepted, before that signal.
            const ok = index < 0 ? step.lib.setWallpaper(step.path) : step.lib.setWallpaperOn(step.path, index)
            if (ok) {
                paletteSync.applyPalette(job)
                return true
            }
        }
        watchdog.stop()
        activeStep = null
        status = "Wallpaper change failed"
        Qt.callLater(engine.startNext)
        return false
    }

    readonly property Timer queueTimer: Timer {
        id: queueTimer
        interval: 1500
        onTriggered: engine.startNext()
    }

    readonly property Timer watchdog: Timer {
        id: watchdog
        onTriggered: {
            engine.status = "Wallpaper change timed out"
            engine.activeStep = null
            queueTimer.restart()
        }
    }

    readonly property WallpaperLibrary sharedLib: WallpaperLibrary {
        id: sharedLib
        folders: engine.config.shared.folder ? [engine.config.shared.folder] : []
        transition: ""
        transitionDuration: engine.config.shared.duration
    }

    readonly property Timer sharedTimer: Timer {
        id: sharedTimer
        interval: Math.max(1, engine.config.shared.interval) * 60000
        repeat: true
        running: engine.config.shared.enabled && engine.sharedIndices.length > 0
        onTriggered: engine.nextShared()
    }

    function nextShared(profileOverride) {
        const prof = profileOverride ?? config.shared
        const desiredFolders = prof.folder ? [prof.folder] : []
        if (JSON.stringify(sharedLib.folders) !== JSON.stringify(desiredFolders)) {
            sharedLib.folders = desiredFolders
            sharedLib.refresh()
        }
        if (!sharedLib.images || sharedLib.images.length === 0) {
            sharedLib.refresh()
            status = "No wallpapers found in " + (prof.folder || "Pictures")
            return false
        }
        const targets = sharedIndices.length ? sharedIndices : (screens.length ? [0] : [])
        const dur = prof.duration ?? 800
        const diffImg = !!prof.differentImagePerMonitor && targets.length > 1
        const diffTr = !!prof.differentTransitionPerMonitor && prof.transition === "random" && targets.length > 1

        if (!diffImg && !diffTr) {
            const chosen = pickImage(sharedLib.images, lastSharedPath)
            if (!chosen) return false
            lastSharedPath = chosen
            const tr = Model.pickTransition(prof)
            return applyToScreens(sharedLib, chosen, targets, dur, tr)
        }

        // Per-monitor randomized image and/or transition while following shared folder & schedule.
        const sharedChoice = diffImg ? "" : pickImage(sharedLib.images, lastSharedPath)
        if (!diffImg && !sharedChoice) return false
        if (!diffImg) lastSharedPath = sharedChoice
        const sharedTr = diffTr ? "" : Model.pickTransition(prof)
        const usedImages = []
        let prevTr = ""
        const nextMap = Object.assign({}, lastSharedByMonitor)
        const steps = []

        for (const idx of targets) {
            const img = diffImg ? pickImage(sharedLib.images, nextMap[String(idx)] ?? "", usedImages) : sharedChoice
            if (!img) continue
            usedImages.push(img)
            nextMap[String(idx)] = img
            const tr = diffTr ? pickDistinctTransition(prof, prevTr) : sharedTr
            prevTr = tr
            steps.push({ lib: sharedLib, path: img, screen: idx, transition: tr, duration: dur })
        }
        if (!steps.length) return false
        const ok = enqueueSteps(steps)
        if (ok) {
            status = diffImg
                ? ("Set " + steps.length + " different wallpapers across shared monitors")
                : ("Set " + sharedChoice.replace(/\\/g, "/").split("/").pop()
                    + (diffTr ? " with varied transitions" : ""))
        }
        return ok
    }

    // Match the picker's monitor targeting and let Windows release the shortcut
    // before changing the desktop. Collapse auto-repeat into one change.
    readonly property Timer shortcutDelay: Timer {
        property string screenName: ""
        interval: 160
        property var library: null
        property bool scanned: false
        onTriggered: {
            const lib = library
            if (!lib || Shell.shuttingDown) return
            if (engine.activeStep || engine.queueTimer.running || lib.scanning) { restart(); return }
            if (!scanned) {
                scanned = true
                lib.refresh()
                restart()
                return
            }
            library = null
            engine.nextForMonitor(screenName, null, !engine.config.shortcutEffects)
        }
    }

    // Refresh the library as the picker does. setWallpaperOn does not update
    // currentIndex, and other changes can have come from outside the shell.
    function nextFromShortcut(screenName) {
        shortcutDelay.screenName = screenName || screens[0]?.name || ""
        let lib = sharedLib
        for (let i = 0; i < monitorWorkers.count; ++i) {
            const worker = monitorWorkers.objectAt(i)
            if (worker?.screenName === shortcutDelay.screenName) lib = worker.lib
        }
        shortcutDelay.library = lib
        shortcutDelay.scanned = !activeStep && !queueTimer.running && !lib.scanning
        if (shortcutDelay.scanned) lib.refresh()
        shortcutDelay.restart()
    }

    function nextForMonitor(screenName, profileOverride, direct) {
        const idx = screens.findIndex(s => s.name === screenName)
        if (idx < 0) return false
        for (let i = 0; i < monitorWorkers.count; ++i) {
            const w = monitorWorkers.objectAt(i)
            if (w && w.screenName === screenName) return w.trigger(profileOverride, direct)
        }
        if (!profileOverride) {
            const prof = config.shared
            const list = Array.from(sharedLib.images ?? [])
            if (!list.length) {
                sharedLib.refresh()
                status = "No wallpapers found in " + (prof.folder || "Pictures")
                return false
            }
            const current = sharedLib.currentIndex(screenName)
            const previous = lastSharedByMonitor[String(idx)] || ""
            const chosen = pickImage(list, list[current]?.path || previous, [previous])
            return applyToScreens(sharedLib, chosen, [idx], direct ? 0 : prof.duration, direct ? "" : Model.pickTransition(prof))
        }
        // Previewing a monitor whose custom config hasn't been Applied yet
        const prof = profileOverride ?? Model.monitorWallpaper(Shell.state, screenName)
        const desiredFolders = prof.folder ? [prof.folder] : []
        if (JSON.stringify(previewLib.folders) !== JSON.stringify(desiredFolders)) {
            previewLib.folders = desiredFolders
            previewLib.refresh()
        }
        if (!previewLib.images || !previewLib.images.length) {
            previewLib.refresh()
            status = "No wallpapers found in " + (prof.folder || "Pictures")
            return false
        }
        const chosen = pickImage(previewLib.images, "")
        if (!chosen) return false
        const tr = Model.pickTransition(prof)
        return applyToScreens(previewLib, chosen, [idx], prof.duration ?? 800, tr)
    }

    function nextAny() {
        if (sharedIndices.length > 0) nextShared()
        for (let i = 0; i < monitorWorkers.count; ++i) {
            monitorWorkers.objectAt(i)?.trigger()
        }
    }

    readonly property WallpaperLibrary previewLib: WallpaperLibrary {
        id: previewLib
        folders: []
    }

    readonly property Instantiator monitorWorkers: Instantiator {
        id: monitorWorkers
        model: engine.customMonitors
        delegate: QtObject {
            id: worker
            required property var modelData
            readonly property int monitorIndex: modelData.index
            readonly property string screenName: modelData.name
            readonly property var profile: modelData.profile
            property string lastPath: ""

            readonly property WallpaperLibrary lib: WallpaperLibrary {
                id: mLib
                folders: worker.profile.folder ? [worker.profile.folder] : []
                transition: ""
                transitionDuration: worker.profile.duration ?? 800
            }

            readonly property Timer timer: Timer {
                interval: Math.max(1, worker.profile.interval ?? 15) * 60000
                repeat: true
                running: !!worker.profile.enabled
                onTriggered: worker.trigger()
            }

            function trigger(overrideProf, direct) {
                const prof = overrideProf ?? worker.profile
                const desiredFolders = prof.folder ? [prof.folder] : []
                if (JSON.stringify(mLib.folders) !== JSON.stringify(desiredFolders)) {
                    mLib.folders = desiredFolders
                    mLib.refresh()
                }
                if (!mLib.images || mLib.images.length === 0) {
                    mLib.refresh()
                    engine.status = "No wallpapers found for " + worker.screenName
                    return false
                }
                const current = mLib.images[mLib.currentIndex(worker.screenName)]?.path
                const chosen = engine.pickImage(mLib.images, current || worker.lastPath, [worker.lastPath])
                if (!chosen) return false
                worker.lastPath = chosen
                const tr = direct ? "" : Model.pickTransition(prof)
                return engine.applyToScreens(mLib, chosen, [worker.monitorIndex], direct ? 0 : (prof.duration ?? 800), tr)
            }
        }
    }
}
