pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import "Model.js" as Model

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
        let pool = images.filter(img => img.path !== previousPath && !excluded.includes(img.path))
        if (!pool.length) pool = images.filter(img => img.path !== previousPath)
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

    function enqueueSteps(steps) {
        if (!steps || !steps.length) return false
        const first = steps[0]
        first.lib.transition = first.transition ?? ""
        first.lib.transitionDuration = first.duration ?? 800
        const ok = first.lib.setWallpaperOn(first.path, first.screen)
        const targetMon = matugenMonitorIndex()
        if (ok && first.screen === targetMon) maybeMatugen(first.path, true, first.duration)
        for (let i = 1; i < steps.length; ++i) {
            pendingQueue = pendingQueue.concat([Object.assign({}, steps[i], {
                delay: Math.max(200, (steps[i - 1].duration ?? 800) + 150)
            })])
        }
        if (pendingQueue.length && !queueTimer.running) {
            queueTimer.interval = pendingQueue[0].delay
            queueTimer.restart()
        }
        return ok
    }

    function applyToScreens(lib, path, targetIndices, durationMs, transitionId) {
        if (!path) return false
        const count = screens.length
        const tr = transitionId !== undefined ? transitionId : lib.transition
        lib.transition = tr
        lib.transitionDuration = durationMs ?? 800
        if (!targetIndices || targetIndices.length === 0 || targetIndices.length >= count || count <= 1) {
            const ok = lib.setWallpaper(path)
            if (ok) {
                status = "Set " + path.replace(/\\/g, "/").split("/").pop() + " on all monitors"
                maybeMatugen(path, true, durationMs)
            }
            return ok
        }
        const steps = targetIndices.map(idx => ({
            lib: lib,
            path: path,
            screen: idx,
            transition: tr,
            duration: durationMs ?? 800
        }))
        const ok = enqueueSteps(steps)
        if (ok) status = "Set " + path.replace(/\\/g, "/").split("/").pop()
        return ok
    }

    function maybeMatugen(path, touchesTarget, durationMs) {
        if (!touchesTarget || !path) return
        const m = Model.matugenSettings(Shell.state)
        if (!m.enabled) return
        matugenDelay.pendingPath = path
        matugenDelay.interval = Math.max(150, (durationMs ?? 0) + 120)
        matugenDelay.restart()
    }

    readonly property Timer matugenDelay: Timer {
        id: matugenDelay
        property string pendingPath: ""
        interval: 900
        onTriggered: {
            if (pendingPath) Shell.matugen.generate(pendingPath)
            pendingPath = ""
        }
    }

    readonly property Timer queueTimer: Timer {
        id: queueTimer
        interval: 950
        onTriggered: {
            if (!engine.pendingQueue.length) return
            const next = engine.pendingQueue[0]
            engine.pendingQueue = engine.pendingQueue.slice(1)
            next.lib.transition = next.transition ?? ""
            next.lib.transitionDuration = next.duration ?? 800
            const ok = next.lib.setWallpaperOn(next.path, next.screen)
            if (ok && next.screen === engine.matugenMonitorIndex()) engine.maybeMatugen(next.path, true, 0)
            if (engine.pendingQueue.length) {
                queueTimer.interval = engine.pendingQueue[0].delay
                queueTimer.restart()
            }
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
        lastSharedByMonitor = nextMap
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

    function nextForMonitor(screenName, profileOverride) {
        const idx = screens.findIndex(s => s.name === screenName)
        if (idx < 0) return nextShared(profileOverride)
        for (let i = 0; i < monitorWorkers.count; ++i) {
            const w = monitorWorkers.objectAt(i)
            if (w && w.screenName === screenName) return w.trigger(profileOverride)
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

            function trigger(overrideProf) {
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
                const chosen = engine.pickImage(mLib.images, worker.lastPath)
                if (!chosen) return false
                worker.lastPath = chosen
                const tr = Model.pickTransition(prof)
                return engine.applyToScreens(mLib, chosen, [worker.monitorIndex], prof.duration ?? 800, tr)
            }
        }
    }
}
