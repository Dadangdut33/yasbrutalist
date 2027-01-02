pragma ComponentBehavior: Bound
import QtQuick
import "../.."
import "../../../BrutSkin"
import "../../Model.js" as Model

QtObject {
    id: sync
    required property var engine

    // Prepare the source palette and decode the wallpaper concurrently. The shell
    // layer waits for the source image and theme snapshot before starting both.
    property var preparing: null
    property var capturing: null
    readonly property Connections themeReady: Connections {
        target: Skin
        function onShowTheme(revision) {
            const job = sync.capturing
            sync.capturing = null
            if (job) job.release()
        }
    }
    readonly property Timer paletteTimeout: Timer {
        interval: 3000
        onTriggered: {
            const job = sync.preparing
            if (!job) return
            // A slow or missing generator must never block the desktop. Its
            // eventual result can still warm the cache for the next visit.
            if (!job.paletteReady)
                Shell.matugen.status = "Matugen took too long. Keeping the current colors."
            sync.preparing = null
            job.release()
        }
    }

    function prepare(step, source, submit) {
        const cfg = Model.matugenSettings(Shell.state)
        if (!cfg.enabled || !step || !source) return null
        const job = {
            cfg: cfg, screen: source,
            duration: step.transition ? (step.duration ?? 800) : 0,
            paletteReady: false, imageReady: !!submit, theme: null,
            submit: submit, onRelease: null, starts: [], released: false,
            arrive: function(surface, ok, start) {
                if (job.released) { if (start) start(); return }
                if (start) job.starts.push(start)
                if (surface.targetScreen !== source) return
                job.imageReady = true
                if (!ok) { job.theme = null; job.paletteReady = true }
                sync.tryStart(job)
            },
            release: function() {
                if (job.released) return
                job.released = true
                if (job.submit) job.submit(job)
                for (const start of job.starts) start()
                job.starts = []
                if (job.onRelease) job.onRelease()
            }
        }
        const previous = preparing
        preparing = job
        // New selections replace the pending surface slots synchronously. Release
        // only those old callbacks whose screen was not replaced.
        if (previous) Qt.callLater(previous.release)
        paletteTimeout.restart()
        Shell.matugen.request(step.path, cfg, true, (theme, cached) => {
            if (sync.preparing !== job) return
            job.theme = theme
            job.cached = !!cached
            job.paletteReady = true
            sync.tryStart(job)
        })
        return job
    }

    function tryStart(job) {
        if (preparing !== job || !job.imageReady || !job.paletteReady) return
        preparing = null
        paletteTimeout.stop()
        if (job.submit) {
            job.release()
            return
        }
        if (capturing) {
            const previous = capturing
            capturing = null
            previous.release()
        }
        if (engine.useShellLayer && applyPalette(job) && Skin.capturingTheme) capturing = job
        else job.release()
    }

    function applyPalette(job) {
        if (!job?.theme || Shell.shuttingDown || engine.screens[engine.matugenMonitorIndex()] !== job.screen) return false
        const cfg = Model.matugenSettings(Shell.state)
        if (!cfg.enabled || cfg.scheme !== job.cfg.scheme || cfg.mode !== job.cfg.mode) return false
        Shell.matugen.apply(job.theme, cfg, job.duration, job.cached)
        return true
    }
}
