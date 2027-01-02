pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import "../.."
import "../../Model.js" as Model

// Hosts one GPU-composited WallpaperSurface per connected monitor when
// wallpaper.engine === "shell". Persists the active path per monitor in
// ShellData so restarts restore each display immediately without touching config.yaml.
Item {
    id: host
    visible: false

    signal wallpaperApplied(string screenName, string path, bool allScreens)

    readonly property var config: Model.wallpaperSettings(Shell.state)
    readonly property ShellData store: ShellData { scope: "BrutShell" }
    readonly property string stateFile: store.file("wallpaper-layer.json")
    property var savedPaths: ({})
    property string systemFallbackPath: ""
    property bool initialized: false

    readonly property var screens: {
        const list = []
        const raw = Qt.application.screens
        for (let i = 0; i < raw.length; ++i) list.push(raw[i])
        return list
    }

    function loadSaved() {
        try {
            const raw = FileStore.read(stateFile)
            if (raw) {
                const parsed = JSON.parse(raw)
                if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
                    savedPaths = parsed
                    return
                }
            }
        } catch (_) {}
        savedPaths = ({})
    }

    function savePath(screenName, path) {
        if (!screenName || !path || savedPaths[screenName] === path) return
        const next = Object.assign({}, savedPaths)
        next[screenName] = path
        savedPaths = next
        FileStore.write(stateFile, JSON.stringify(next))
    }

    function currentPathFor(screenName) {
        const surf = surfaceForName(screenName)
        if (surf?.currentPath) return surf.currentPath
        if (screenName && savedPaths[screenName]) return savedPaths[screenName]
        return systemFallbackPath || ""
    }

    function surfaceForIndex(idx) {
        if (idx < 0 || idx >= surfaces.count) return null
        return surfaces.objectAt(idx)
    }

    function surfaceForName(name) {
        if (!name) return surfaceForIndex(0)
        for (let i = 0; i < surfaces.count; ++i) {
            const s = surfaces.objectAt(i)
            if (s && s.screenName === name) return s
        }
        return null
    }

    function seedSurface(surf) {
        if (!initialized || !surf || surf.currentPath || surf.pendingPath) return
        const name = surf.screenName
        if (surf.seed(savedPaths[surf.displayKey])) return
        if (Shell.wallpapers?.sharedLib) {
            const lib = Shell.wallpapers.sharedLib
            const imgs = lib.images ?? []
            const idx = (name && typeof lib.currentIndex === "function") ? lib.currentIndex(name) : -1
            if (idx >= 0 && idx < imgs.length && surf.seed(imgs[idx]?.path)) return
        }
        surf.seed(systemFallbackPath)
    }

    function seedAll() {
        for (let i = 0; i < surfaces.count; ++i) seedSurface(surfaces.objectAt(i))
    }

    function applyStep(screenIndex, path, transitionId, durationMs, gate) {
        if (!path) return false
        if (screenIndex < 0) {
            let any = false
            for (let i = 0; i < surfaces.count; ++i) {
                const s = surfaces.objectAt(i)
                if (!s) continue
                if (s.setWallpaper(path, transitionId, durationMs, gate)) {
                    any = true
                }
            }
            return any
        }
        const surf = surfaceForIndex(screenIndex)
        if (!surf) return false
        return surf.setWallpaper(path, transitionId, durationMs, gate)
    }

    Component.onCompleted: {
        loadSaved()
        initialized = true
        seedAll()
        if (typeof Shell.requestSystemWallpaper === "function") Shell.requestSystemWallpaper()
    }

    function ensureAttached() {
        for (let i = 0; i < surfaces.count; ++i) {
            surfaces.objectAt(i)?.requestAttach()
        }
    }

    Connections {
        target: Shell
        function onShellDaemonReadyChanged() {
            if (Shell.shellDaemonReady) {
                if (typeof Shell.requestSystemWallpaper === "function") Shell.requestSystemWallpaper()
                host.ensureAttached()
            }
        }
        function onSystemWallpaperReceived(path) {
            if (path) {
                host.systemFallbackPath = path
                host.seedAll()
            }
        }
    }

    readonly property Instantiator surfaces: Instantiator {
        id: surfaces
        model: host.screens
        delegate: WallpaperSurface {
            id: surf
            required property var modelData
            required property int index
            displayIndex: index
            cachePreview: host.config.cachePreview
            targetScreen: modelData
            fitMode: host.config.fillMode
            Component.onCompleted: host.seedSurface(surf)
            onInitialLoadFailed: Qt.callLater(() => host.seedSurface(surf))
            onTransitionFinished: (screenName, path) => {
                host.savePath(surf.displayKey, path)
                host.wallpaperApplied(screenName, path, false)
            }
        }
    }
}
