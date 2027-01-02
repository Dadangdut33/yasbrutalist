pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "../.."
import "../../Model.js" as Model

// Per-monitor GPU-composited desktop wallpaper window parented behind desktop icons
// via shell_daemon (Progman/WorkerW). Uses ping-pong double buffering so transitions
// never flicker or re-decode, and frees the inactive texture's VRAM once idle.
Window {
    id: surface

    required property var targetScreen
    required property int displayIndex
    required property bool cachePreview
    readonly property string displayKey: screenName || ("screen-" + displayIndex)
    readonly property bool frontReady: (frontSlot === 0 ? imgA : imgB)?.status === Image.Ready
    readonly property bool previewReady: preview.status === Image.Ready
    property var failedPaths: []
    signal initialLoadFailed()
    property string fitMode: "cover" // "cover" | "contain" | "stretch"
    property string currentPath: ""

    signal transitionFinished(string screenName, string path)

    readonly property string screenName: targetScreen?.name || ""
    readonly property real dpr: Math.max(1, targetScreen?.devicePixelRatio ?? 1)
    readonly property int physX: Math.round(targetScreen?.virtualX ?? 0)
    readonly property int physY: Math.round(targetScreen?.virtualY ?? 0)
    readonly property int physW: Math.max(1, Math.round((targetScreen?.width ?? 1920) * dpr))
    readonly property int physH: Math.max(1, Math.round((targetScreen?.height ?? 1080) * dpr))
    readonly property int imgFillMode: fitMode === "contain"
        ? Image.PreserveAspectFit
        : fitMode === "stretch"
            ? Image.Stretch
            : Image.PreserveAspectCrop

    // Ping-pong slot state: frontSlot is the currently settled image; backSlot loads & animates in.
    property int frontSlot: 0
    property string pathA: ""
    property string pathB: ""
    property string pendingPath: ""
    property var paletteGate: null
    property string activeTransition: ""
    property int activeDuration: 800
    property bool animating: false
    property real progress: 1.0
    property bool attached: false

    title: "Yasbrutalist · Wallpaper · " + (screenName || "display")
    objectName: "wallpaper-layer-surface-" + (screenName || "display")
    screen: targetScreen ?? Qt.application.screens[0]
    transientParent: null
    flags: Qt.FramelessWindowHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput
    color: "transparent"
    x: targetScreen?.virtualX ?? 0
    y: targetScreen?.virtualY ?? 0
    width: targetScreen?.width ?? 1920
    height: targetScreen?.height ?? 1080
    visible: !!targetScreen && !Shell.shuttingDown && (frontReady || previewReady)

    // Leave the native desktop visible until there is something to paint.
    Rectangle { anchors.fill: parent; color: "black"; z: -2; visible: surface.frontReady || surface.previewReady }
    StartupPreview {
        id: preview
        displayIndex: surface.displayIndex
        displayName: surface.displayKey
        displaySize: Qt.size(surface.targetScreen?.width ?? 0, surface.targetScreen?.height ?? 0)
        fitMode: surface.fitMode
        cacheEnabled: surface.cachePreview
        currentPath: surface.currentPath
        wallpaper: surface.frontSlot === 0 ? slotA : slotB
        settled: surface.visible && surface.frontReady && !surface.pendingPath && !surface.animating
    }

    function seed(path) {
        if (currentPath || pendingPath || !path || failedPaths.includes(path)) return false
        preview.restore(path)
        return setWallpaper(path, "", 0)
    }

    function fileUrl(path) {
        return Model.photoUrl(path)
    }

    function requestAttach() {
        if (Shell.shuttingDown || !visible) return
        if (typeof Shell.attachWallpaperWindow === "function") {
            Shell.attachWallpaperWindow(title, physX, physY, physW, physH)
            attached = true
        }
    }

    onPhysXChanged: attachDebounce.restart()
    onPhysYChanged: attachDebounce.restart()
    onPhysWChanged: attachDebounce.restart()
    onPhysHChanged: attachDebounce.restart()

    onVisibleChanged: if (visible) {
        Qt.callLater(requestAttach)
        attachRetry.restart()
    }

    Component.onDestruction: {
        revealAnim.stop()
        if (attached && typeof Shell.detachWallpaperWindow === "function") {
            Shell.detachWallpaperWindow(title)
        }
    }

    Connections {
        target: Shell
        function onShellDaemonReadyChanged() {
            if (Shell.shellDaemonReady) surface.requestAttach()
        }
    }

    Timer {
        id: attachDebounce
        interval: 60
        onTriggered: surface.requestAttach()
    }

    // One delayed re-attach right after initial show so Qt's native HWND is guaranteed ready.
    Timer {
        id: attachRetry
        interval: 220
        onTriggered: surface.requestAttach()
    }

    function setWallpaper(path, transitionId, durationMs, gate) {
        const clean = String(path || "").trim()
        if (!clean) return false
        const dur = Math.max(0, Math.min(3000, Number(durationMs) || 0))
        const tr = dur <= 0 ? "" : String(transitionId || "")

        if (clean === currentPath && !animating && !pendingPath) {
            if (gate) gate.arrive(surface, true, null)
            transitionFinished(screenName, clean)
            return true
        }

        // If a previous transition is still mid-flight, settle it cleanly before starting the next.
        if (animating) {
            revealAnim.stop()
            finishTransition(false)
        }

        paletteGate = gate ?? null
        pendingPath = clean
        activeTransition = currentPath ? tr : ""
        activeDuration = currentPath ? dur : 0

        // Load into the inactive back slot; animation starts once Image.Ready fires.
        if (frontSlot === 0) pathB = clean
        else pathA = clean

        const backImg = frontSlot === 0 ? imgB : imgA
        if (!animating && pendingPath === clean && backImg.status === Image.Ready && backImg.source.toString() === fileUrl(clean)) {
            beginTransition()
        }
        return true
    }

    function onSlotStatus(slotIndex, status) {
        const backSlot = 1 - frontSlot
        if (slotIndex !== backSlot || !pendingPath) return
        if (status === Image.Ready) {
            beginTransition()
        } else if (status === Image.Error) {
            // An unreadable source must not recolor the shell or stall other screens.
            if (paletteGate) paletteGate.arrive(surface, false, null)
            paletteGate = null
            if (!currentPath) failedPaths = failedPaths.concat([pendingPath])
            pendingPath = ""
            if (backSlot === 0) pathA = ""
            else pathB = ""
            if (!currentPath && !previewReady) initialLoadFailed()
        }
    }

    function beginTransition() {
        if (!pendingPath || animating) return
        if (paletteGate) {
            const gate = paletteGate
            const path = pendingPath
            gate.arrive(surface, true, () => {
                if (!surface || surface.paletteGate !== gate || surface.pendingPath !== path) return
                surface.paletteGate = null
                surface.beginTransition()
            })
            return
        }
        if (!activeTransition || activeDuration <= 0) {
            finishTransition(true)
            return
        }
        animating = true
        progress = 0.0
        revealAnim.duration = activeDuration
        revealAnim.restart()
    }

    function finishTransition(emitSignal) {
        const finishedPath = pendingPath
        if (!finishedPath) {
            animating = false
            progress = 1.0
            return
        }
        const prevSlot = frontSlot
        frontSlot = 1 - frontSlot
        currentPath = finishedPath
        pendingPath = ""
        animating = false
        progress = 1.0
        // Release the old wallpaper's GPU texture right away so idle VRAM stays minimal.
        if (prevSlot === 0) pathA = ""
        else pathB = ""
        if (emitSignal) transitionFinished(screenName, finishedPath)
    }

    NumberAnimation {
        id: revealAnim
        target: surface
        property: "progress"
        from: 0.0
        to: 1.0
        duration: 800
        easing.type: Easing.OutCubic
        onFinished: surface.finishTransition(true)
    }

    readonly property real diag: Math.hypot(width, height)

    component WallpaperSlot: Item {
        id: slot
        required property int slotIndex
        required property string imagePath
        readonly property alias image: pic

        readonly property bool isFront: surface.frontSlot === slotIndex
        readonly property bool isIncoming: surface.animating && !isFront && imagePath !== ""
        readonly property bool isOutgoing: surface.animating && isFront
        readonly property string tr: surface.activeTransition
        readonly property real p: surface.progress
        readonly property bool isCircleReveal: isIncoming && (tr === "circle" || tr === "circle_top")

        anchors.fill: parent
        visible: imagePath !== ""
        z: isIncoming ? 2 : isFront ? 1 : 0
        clip: true

        // Outgoing motion (used by dive / hyperspeed); keep preloading back slot transparent until transition begins.
        scale: isOutgoing
            ? (tr === "dive" ? 1.0 - 0.12 * p : tr === "hyperspeed" ? 1.0 - 0.08 * p : 1.0)
            : 1.0
        opacity: (!isFront && !isIncoming) ? 0.0
            : (isOutgoing && tr === "dive" ? Math.max(0.15, 1.0 - 0.85 * p) : 1.0)

        // Shape/wipe clipper for rectangular & rotated incoming transitions (diamond, split, sweep, drops)
        Rectangle {
            id: maskClip
            color: "transparent"
            clip: slot.isIncoming && (slot.tr === "diamond" || slot.tr === "split" || slot.tr === "sweep" || slot.tr === "drops")

            readonly property real diamondSize: Math.max(2, (surface.width + surface.height) * 0.74 * slot.p)

            x: {
                if (!slot.isIncoming || slot.isCircleReveal) return 0
                if (slot.tr === "diamond") return (surface.width - diamondSize) / 2
                if (slot.tr === "split") return (surface.width - surface.width * slot.p) / 2
                return 0
            }
            y: {
                if (!slot.isIncoming || slot.isCircleReveal) return 0
                if (slot.tr === "diamond") return (surface.height - diamondSize) / 2
                return 0
            }
            width: {
                if (!slot.isIncoming || slot.isCircleReveal) return surface.width
                if (slot.tr === "diamond") return diamondSize
                if (slot.tr === "split" || slot.tr === "sweep") return Math.max(1, surface.width * slot.p)
                return surface.width
            }
            height: {
                if (!slot.isIncoming || slot.isCircleReveal) return surface.height
                if (slot.tr === "diamond") return diamondSize
                if (slot.tr === "drops") return Math.max(1, surface.height * slot.p)
                return surface.height
            }
            rotation: slot.isIncoming && slot.tr === "diamond" ? 45 : 0

            // Opacity/scale/slide effects for fade, zoom, hyperspeed, dive, transform
            opacity: {
                if (!slot.isIncoming) return 1.0
                if (slot.isCircleReveal || slot.tr === "diamond" || slot.tr === "split" || slot.tr === "sweep" || slot.tr === "drops") return 1.0
                return slot.p
            }

            // Counter-transform keeps the wallpaper image pixel-locked to the monitor inside any moving/rotated clip.
            Item {
                width: surface.width
                height: surface.height
                x: -maskClip.x + (slot.isIncoming && slot.tr === "transform" ? 36 * (1 - slot.p) : 0)
                y: -maskClip.y
                rotation: -maskClip.rotation
                transformOrigin: Item.Center
                scale: {
                    if (!slot.isIncoming) return 1.0
                    if (slot.tr === "zoom") return 1.12 - 0.12 * slot.p
                    if (slot.tr === "hyperspeed") return 1.28 - 0.28 * slot.p
                    if (slot.tr === "dive") return 1.14 - 0.14 * slot.p
                    if (slot.tr === "transform") return 1.06 - 0.06 * slot.p
                    return 1.0
                }

                Item {
                    id: picHost
                    anchors.fill: parent
                    clip: true
                    visible: !slot.isCircleReveal
                    layer.enabled: slot.isCircleReveal

                    Image {
                        id: pic
                        anchors.fill: parent
                        asynchronous: true
                        cache: false
                        smooth: true
                        mipmap: true
                        fillMode: surface.imgFillMode
                        sourceSize: Qt.size(surface.physW, surface.physH)
                        source: slot.imagePath ? surface.fileUrl(slot.imagePath) : ""
                        onStatusChanged: surface.onSlotStatus(slot.slotIndex, status)
                    }
                }

                // True GPU circular reveal for "circle" and "circle_top" (only active mid-transition).
                Shape {
                    id: circleMask
                    anchors.fill: parent
                    visible: slot.isCircleReveal
                    preferredRendererType: Shape.CurveRenderer
                    readonly property real diam: slot.tr === "circle_top"
                        ? Math.max(2, surface.diag * 2.05 * slot.p)
                        : Math.max(2, surface.diag * 1.04 * slot.p)

                    ShapePath {
                        strokeColor: "transparent"
                        fillItem: picHost
                        PathRectangle {
                            x: (surface.width - circleMask.diam) / 2
                            y: slot.tr === "circle_top" ? -circleMask.diam / 2 : (surface.height - circleMask.diam) / 2
                            width: circleMask.diam
                            height: circleMask.diam
                            radius: circleMask.diam / 2
                        }
                    }
                }
            }
        }
    }

    WallpaperSlot {
        id: slotA
        slotIndex: 0
        imagePath: surface.pathA
    }

    WallpaperSlot {
        id: slotB
        slotIndex: 1
        imagePath: surface.pathB
    }

    readonly property var imgA: slotA.image
    readonly property var imgB: slotB.image
}
