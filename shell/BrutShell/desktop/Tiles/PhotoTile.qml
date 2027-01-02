pragma ComponentBehavior: Bound
import QtQuick
import QtQml.Models
import Yasb
import "../../components"
import "../../../BrutSkin"
import "../.."
import "../../Model.js" as Model

TileContent {
    id: tile
    readonly property bool isGallery: spec.kind === "Gallery"
    readonly property bool isCollage: spec.kind === "Collage"
    readonly property bool isFrameless: !!spec.frameless
    readonly property string mediaFolder: Model.photoPath(spec.folder).replace(/%(\w+)%/g, (match, key) => Environment.value(key) || match).replace(/\//g, "\\")
    property string scannedFolder: ""
    readonly property var folderLib: scannedFolder === mediaFolder ? folderHolder.object : null
    readonly property bool scanningFolder: !!mediaFolder && (!folderLib || folderLib.scanning)
    readonly property int folderCount: folderLib?.images?.length ?? 0
    onMediaFolderChanged: {
        scanDelay.stop()
        scannedFolder = ""
        if (mediaFolder) scanDelay.start()
    }
    Timer {
        id: scanDelay
        interval: 250
        onTriggered: tile.scannedFolder = tile.mediaFolder
    }
    Instantiator {
        id: folderHolder
        model: tile.scannedFolder ? 1 : 0
        delegate: WallpaperLibrary {
            folders: [tile.scannedFolder]
            transition: ""
            // Assigning folders alone does not request a scan from YASB.
            Component.onCompleted: refresh()
        }
    }
    readonly property var mediaImages: {
        const out = []
        const seen = new Set()
        const add = p => {
            const path = Model.photoPath(p)
            const key = path.toLowerCase()
            if (path && !seen.has(key)) { seen.add(key); out.push(path) }
        }
        if (spec.images?.length) {
            for (const image of spec.images) add(image)
        } else if (spec.imagePath) {
            add(spec.imagePath)
        }
        for (const image of folderLib?.images ?? [])
            add(typeof image === "string" ? image : image?.path)
        return out
    }
    property int galleryIndex: 0
    property var deck: []
    property var slotPhotos: []
    property int slotCursor: 0
    readonly property bool shuffle: !!spec.random
    readonly property bool isCanvasGallery: isGallery && spec.galleryLayout === "canvas"
    readonly property bool isMultiFrame: isCollage || isCanvasGallery
    readonly property int activeSlotCount: isCollage
        ? Math.max(1, collageLoader.item?.slotCount ?? 0)
        : isCanvasGallery ? Math.max(1, Model.galleryFrames(spec).length) : 1
    // Per-image independent scheduling for multi-frame Collages & Gallery Canvases when random delay is enabled
    readonly property bool perImageMode: isMultiFrame && !!spec.randomInterval && (spec.interval ?? 0) > 0 && mediaImages.length >= 2
    readonly property string photoSet: JSON.stringify(mediaImages)
    readonly property string timing: [spec.interval, spec.randomInterval, spec.minInterval, isMultiFrame, activeSlotCount].join("/")
    readonly property var playback: shuffle && deck.length === mediaImages.length ? deck : mediaImages
    onPhotoSetChanged: resetPhotos()
    onShuffleChanged: resetPhotos()
    onTimingChanged: {
        if (perImageMode && slotPhotos.length !== activeSlotCount) seedSlotPhotos()
        schedulePhoto()
        for (let i = 0; i < slotTimerPool.count; ++i) slotTimerPool.objectAt(i)?.arm()
    }
    function seedSlotPhotos() {
        const list = playback
        if (!list || !list.length) { slotPhotos = []; slotCursor = 0; return }
        const count = Math.max(1, activeSlotCount)
        const seeded = []
        for (let i = 0; i < count; ++i) {
            const baseIdx = isCanvasGallery ? (Model.galleryFrames(spec)[i]?.photo ?? i) : i
            seeded.push(list[(galleryIndex + baseIdx) % list.length])
        }
        slotPhotos = seeded
        slotCursor = count % list.length
    }
    function resetPhotos() {
        galleryIndex = 0
        deck = shuffle ? Model.shuffledPhotos(mediaImages) : []
        seedSlotPhotos()
        schedulePhoto()
    }
    function schedulePhoto() {
        if (!photoTimer) return
        photoTimer.stop()
        if (!(isGallery || isCollage) || mediaImages.length < 2 || !spec.interval) return
        if (perImageMode) return
        photoTimer.interval = Model.photoDelay(spec)
        photoTimer.start()
    }
    function advanceSlot(slotIdx) {
        const list = playback
        if (list.length < 2) return
        const cur = slotPhotos.length === activeSlotCount ? slotPhotos.slice() : []
        while (cur.length < activeSlotCount) cur.push(list[cur.length % list.length])
        const prev = cur[slotIdx]
        let chosen = ""
        if (shuffle) {
            // Prefer photos not currently visible in any slot; fall back to any photo other than this slot's current photo
            const occupied = new Set(cur)
            const fresh = list.filter(p => !occupied.has(p))
            const pool = fresh.length ? fresh : list.filter(p => p !== prev)
            chosen = pool.length ? pool[Math.floor(Math.random() * pool.length)] : list[0]
        } else {
            for (let step = 0; step < list.length; ++step) {
                const cand = list[(slotCursor + step) % list.length]
                if (cand !== prev && (list.length <= activeSlotCount || !cur.includes(cand))) {
                    chosen = cand
                    slotCursor = (slotCursor + step + 1) % list.length
                    break
                }
            }
            if (!chosen) {
                const idx = list.indexOf(prev)
                chosen = list[(Math.max(0, idx) + 1) % list.length]
            }
        }
        cur[slotIdx] = chosen
        slotPhotos = cur
    }
    property real mediaReveal: 1
    property int slideDir: 1

    function runMediaTransition(dir) {
        const tr = spec.transition || "fade"
        if (tr === "none" || Motion.speed <= 0) {
            mediaReveal = 1
            return
        }
        slideDir = dir >= 0 ? 1 : -1
        mediaRevealAnim.stop()
        mediaReveal = 0
        mediaRevealAnim.start()
    }

    function advancePhoto(delta) {
        const n = mediaImages.length
        if (n < 2) return
        const step = shuffle ? 1 : delta
        const next = (galleryIndex + step + n) % n
        if (shuffle && isMultiFrame) {
            deck = Model.shuffledPhotos(mediaImages, playback)
        } else {
            if (shuffle && next === 0) {
                const previous = mediaImages.map((_, i) => playback[(i + galleryIndex - next + n) % n])
                deck = Model.shuffledPhotos(mediaImages, previous)
            }
            galleryIndex = next
        }
        if (isMultiFrame) seedSlotPhotos()
        runMediaTransition(step)
        schedulePhoto()
    }
    function collageImageAt(slotIdx) {
        if (perImageMode && slotIdx >= 0 && slotIdx < slotPhotos.length && slotPhotos[slotIdx])
            return Model.photoUrl(slotPhotos[slotIdx])
        return slotIdx >= playback.length ? "" : Model.photoUrl(playback[(galleryIndex + slotIdx) % playback.length])
    }
    NumberAnimation {
        id: mediaRevealAnim
        target: tile
        property: "mediaReveal"
        from: 0; to: 1
        duration: Motion.ms(280)
        easing.type: Easing.OutCubic
    }

    Timer {
        id: photoTimer
        objectName: "photo-timer"
        onTriggered: tile.advancePhoto(1)
        Component.onCompleted: tile.schedulePhoto()
    }

    // Independent per-image timers when Random per image is active on Collage / Gallery Canvas
    Instantiator {
        id: slotTimerPool
        model: tile.perImageMode ? tile.activeSlotCount : 0
        delegate: Timer {
            id: sTimer
            required property int index
            objectName: "slot-photo-timer-" + index
            repeat: false
            function arm() {
                stop()
                if (!tile.perImageMode) return
                interval = Math.max(250, Model.photoDelay(tile.spec))
                start()
            }
            Component.onCompleted: arm()
            onTriggered: {
                tile.advanceSlot(index)
                arm()
            }
        }
    }

    Loader {
        id: galleryLoader
        active: tile.isGallery
        anchors.fill: parent
        anchors.margins: tile.isFrameless ? 0 : 10
        sourceComponent: Item {
            id: galleryBox
            objectName: "desktop-gallery"

            readonly property bool canvas: tile.isGallery && tile.spec.galleryLayout === "canvas"
            readonly property string currentSrc: tile.isGallery && !canvas && tile.mediaImages.length > 0
                ? Model.photoUrl(tile.playback[tile.galleryIndex % tile.mediaImages.length]) : ""
            readonly property string captionTxt: String(tile.spec.caption ?? "").trim()

            Rectangle {
                anchors {
                    top: parent.top; left: parent.left; right: parent.right
                    bottom: (!tile.isFrameless && galleryCaption.visible) ? galleryCaption.top : parent.bottom
                    bottomMargin: (!tile.isFrameless && galleryCaption.visible) ? 8 : 0
                }
                radius: tile.isFrameless ? 12 : 8
                color: galleryBox.canvas || (tile.isFrameless && galleryBox.currentSrc !== "") ? "transparent" : tile.paletteSet.inset
                border.width: galleryBox.canvas ? 0 : tile.isFrameless ? (galleryBox.currentSrc === "" ? 2 : 0) : 2
                border.color: tile.paletteSet.ink
                clip: true

                Image {
                    objectName: "gallery-photo"
                    visible: galleryBox.currentSrc !== ""
                    anchors.fill: parent
                    source: galleryBox.currentSrc
                    retainWhileLoading: true
                    autoTransform: true
                    fillMode: tile.spec.fit === "contain" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    readonly property string trMode: tile.spec.transition || "fade"
                    opacity: trMode === "none" ? 1 : (trMode === "fade" ? tile.mediaReveal : (0.35 + 0.65 * tile.mediaReveal))
                    scale: trMode === "zoom" ? (1.08 - 0.08 * tile.mediaReveal) : 1
                    transform: Translate {
                        x: (tile.spec.transition || "fade") === "slide" ? (1 - tile.mediaReveal) * 28 * tile.slideDir : 0
                    }
                }

                GalleryArt {
                    anchors.fill: parent
                    visible: galleryBox.canvas
                    frames: visible ? Model.galleryFrames(tile.spec) : []
                    spec: tile.spec; photos: tile.playback
                    slotPhotos: tile.perImageMode ? tile.slotPhotos : []
                    perSlotReveal: tile.perImageMode
                    offset: tile.galleryIndex; reveal: tile.mediaReveal; direction: tile.slideDir
                }
                // Empty state placeholder
                Column {
                    visible: !galleryBox.canvas && galleryBox.currentSrc === ""
                    anchors.centerIn: parent
                    spacing: 6
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "\ue91b"
                        font.family: "Segoe MDL2 Assets"; font.pixelSize: Math.round(28 * tile.factor)
                        color: tile.paletteSet.secondary
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tile.scanningFolder ? "Looking for photos…" : tile.mediaFolder ? "No photos found in folder" : "Right-click to add photo(s)"
                        font.family: "Segoe UI"; font.pixelSize: Math.max(10, Math.round(12 * tile.factor)); font.weight: Font.Bold
                        color: tile.paletteSet.secondary
                    }
                }

                // Photo counter pill for slideshows
                Rectangle {
                    objectName: "gallery-counter"
                    visible: tile.spec.showCounter !== false && tile.mediaImages.length > 1
                    anchors { right: parent.right; top: parent.top; margins: 6 }
                    height: 20; width: gCntTxt.implicitWidth + 12; radius: 6
                    color: tile.paletteSet.yellow
                    border.width: 1.5; border.color: tile.paletteSet.ink
                    Text {
                        id: gCntTxt
                        anchors.centerIn: parent
                        text: ((tile.galleryIndex % Math.max(1, tile.mediaImages.length)) + 1) + " / " + tile.mediaImages.length
                        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                        color: tile.paletteSet.onFill
                    }
                }

                // Optional floating caption pill when Frameless is active and user supplied caption text
                Rectangle {
                    objectName: "gallery-frameless-caption"
                    visible: tile.isFrameless && galleryBox.captionTxt !== ""
                    anchors { left: parent.left; bottom: parent.bottom; margins: 8 }
                    height: Math.max(22, Math.round(24 * tile.factor))
                    width: Math.min(parent.width - 16, flCapTxt.implicitWidth + 16)
                    radius: 7
                    color: Qt.alpha(tile.paletteSet.paper, 0.88)
                    border.width: 1.5; border.color: tile.paletteSet.ink
                    Text {
                        id: flCapTxt
                        anchors { verticalCenter: parent.verticalCenter; left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8 }
                        text: galleryBox.captionTxt; textFormat: Text.PlainText; elide: Text.ElideRight
                        font.family: "Segoe UI"; font.pixelSize: Math.max(10, Math.round(12 * tile.factor)); font.weight: Font.Black
                        color: tile.paletteSet.text
                    }
                }
            }

            Text {
                id: galleryCaption
                visible: !tile.isFrameless && galleryBox.captionTxt !== ""
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                text: galleryBox.captionTxt
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: "Segoe UI"
                font.pixelSize: Math.max(11, Math.round(13 * tile.factor))
                font.weight: Font.Black
                color: tile.fgColor
            }
        }
    }

    Loader {
        id: collageLoader
        active: tile.isCollage
        anchors.fill: parent
        anchors.margins: tile.isFrameless && tile.spec.preset !== "scrapbook" ? 0 : 10
        sourceComponent: Item {
            id: collageBox
            readonly property alias slotCount: collageCanvas.slotCount
            objectName: "desktop-collage"

            readonly property string preset: tile.spec.preset || "grid-2x2"
            readonly property int gap: Math.max(0, Math.min(16, Number(tile.spec.gap ?? 6)))
            readonly property string captionTxt: String(tile.spec.caption ?? "").trim()
            readonly property var slotTones: [
                tile.paletteSet.pink, tile.paletteSet.sky, tile.paletteSet.green,
                tile.paletteSet.purple, tile.paletteSet.coral, tile.paletteSet.teal
            ]

            // Header bar with collage book title & preset tag
            Item {
                id: collageHead
                visible: collageBox.captionTxt !== ""
                anchors { top: parent.top; left: parent.left; right: parent.right }
                height: Math.round(22 * tile.factor)
                Text {
                    anchors { left: parent.left; right: photoCountBadge.visible ? photoCountBadge.left : parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    text: collageBox.captionTxt
                    style: tile.isFrameless ? Text.Outline : Text.Normal
                    styleColor: tile.fgColor.hslLightness > 0.5 ? "#171717" : "#FFFAF3"
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.family: "Segoe UI"
                    font.pixelSize: Math.max(11, Math.round(13 * tile.factor))
                    font.weight: Font.Black
                    color: tile.fgColor
                }
                Rectangle {
                    id: photoCountBadge
                    visible: !tile.isFrameless
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    height: 18; width: cBadgeTxt.implicitWidth + 10; radius: 5
                    color: tile.paletteSet.paper
                    border.width: 1.5; border.color: tile.paletteSet.ink
                    Text {
                        id: cBadgeTxt; anchors.centerIn: parent
                        text: Math.min(tile.mediaImages.length, collageCanvas.slotRects.length) + "p"
                        font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                        color: tile.paletteSet.text
                    }
                }
            }

            // Photo slots canvas
            Item {
                id: collageCanvas
                objectName: "collage-canvas"
                anchors {
                    top: collageHead.visible ? collageHead.bottom : parent.top
                    topMargin: collageHead.visible ? 7 : 0
                    left: parent.left; right: parent.right; bottom: parent.bottom
                }

                readonly property int slotCount: slotRects.length
                readonly property var slotRects: {
                    const w = Math.max(40, width)
                    const h = Math.max(40, height)
                    const g = collageBox.gap
                    const p = collageBox.preset
                    if (p !== "scrapbook")
                        return Model.collageRects(tile.spec, w, h, g, tile.mediaImages.length)
                    const cnt = Model.collageLimit(tile.spec)
                    const sc = Math.max(38, Math.min(72, Number(tile.spec.scrapbookScale ?? 52))) / 100.0
                    const tilt = Math.max(0, Math.min(12, Number(tile.spec.scrapbookTilt ?? 4)))
                    const pw = Math.round(w * sc)
                    const ph = Math.round(h * Math.min(0.84, sc * 1.08))
                    const anchorsByCount = {
                        1: [[(1 - sc) / 2, (1 - sc * 1.08) / 2, -0.5]],
                        2: [[0.02, 0.04, -1], [0.98 - sc, 0.96 - sc * 1.08, 1]],
                        3: [
                            [0.02, 0.08, -1.0],
                            [0.50 - sc / 2, 0.04, 0.4],
                            [Math.max(0, 0.98 - sc), 0.14, 0.9]
                        ],
                        4: [
                            [0.02, 0.04, -1.0],
                            [Math.max(0, 0.98 - sc), 0.02, 0.85],
                            [0.06, Math.max(0, 0.96 - Math.min(0.84, sc * 1.08)), 0.65],
                            [Math.max(0, 0.96 - sc), Math.max(0, 0.94 - Math.min(0.84, sc * 1.08)), -0.8]
                        ],
                        5: [
                            [0.02, 0.03, -1.0],
                            [Math.max(0, 0.98 - sc), 0.03, 0.85],
                            [0.03, Math.max(0, 0.97 - Math.min(0.84, sc * 1.08)), 0.65],
                            [Math.max(0, 0.97 - sc), Math.max(0, 0.96 - Math.min(0.84, sc * 1.08)), -0.75],
                            [Math.max(0, 0.50 - sc / 2), Math.max(0, 0.50 - Math.min(0.84, sc * 1.08) / 2), 0.35]
                        ],
                        6: [
                            [0.01, 0.03, -1.0],
                            [Math.max(0, 0.50 - sc / 2), 0.01, 0.45],
                            [Math.max(0, 0.99 - sc), 0.04, 0.9],
                            [0.02, Math.max(0, 0.97 - Math.min(0.84, sc * 1.08)), 0.7],
                            [Math.max(0, 0.50 - sc / 2), Math.max(0, 0.98 - Math.min(0.84, sc * 1.08)), -0.4],
                            [Math.max(0, 0.98 - sc), Math.max(0, 0.96 - Math.min(0.84, sc * 1.08)), -0.85]
                        ]
                    }
                    const pts = anchorsByCount[cnt] ?? anchorsByCount[4]
                    return pts.map(pt => ({
                        x: Math.round(w * pt[0]),
                        y: Math.round(h * pt[1]),
                        w: pw, h: ph,
                        rot: Math.round(tilt * pt[2] * 10) / 10,
                        polaroid: true
                    }))
                }

                Repeater {
                    model: collageCanvas.slotRects
                    delegate: Item {
                        id: cSlot
                        required property var modelData
                        required property int index
                        readonly property string src: tile.collageImageAt(index)
                        visible: !tile.isFrameless || src !== "" || tile.mediaImages.length === 0
                        readonly property int pFrame: Math.max(2, Math.min(14, Number(tile.spec.scrapbookFrame ?? 6)))
                        readonly property bool showTape: tile.spec.scrapbookTape !== false
                        x: modelData.x; y: modelData.y
                        width: Math.max(12, modelData.w)
                        height: Math.max(12, modelData.h)
                        rotation: modelData.rot ?? 0
                        z: index + 1

                        // Polaroid hard drop shadow in Scrapbook mode
                        Rectangle {
                            visible: !!cSlot.modelData.polaroid
                            x: 3; y: 3
                            width: parent.width; height: parent.height
                            radius: 5
                            color: tile.paletteSet.ink
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: cSlot.modelData.polaroid ? 5 : 7
                            color: cSlot.modelData.polaroid
                                ? "#FFFDF7"
                                : (cSlot.src ? tile.paletteSet.inset : collageBox.slotTones[cSlot.index % collageBox.slotTones.length])
                            border.width: 2; border.color: tile.paletteSet.ink
                            clip: true

                            // Inner photo frame (Polaroid scales frame & bottom chin cleanly with scrapbookFrame)
                            Rectangle {
                                anchors {
                                    fill: parent
                                    leftMargin: cSlot.modelData.polaroid ? cSlot.pFrame : 2
                                    rightMargin: cSlot.modelData.polaroid ? cSlot.pFrame : 2
                                    topMargin: cSlot.modelData.polaroid ? cSlot.pFrame : 2
                                    bottomMargin: cSlot.modelData.polaroid ? Math.round(cSlot.pFrame * 2.4) : 2
                                }
                                radius: cSlot.modelData.polaroid ? 2 : 5
                                color: cSlot.src ? tile.paletteSet.inset : collageBox.slotTones[cSlot.index % collageBox.slotTones.length]
                                clip: true

                                Image {
                                    id: colImg
                                    objectName: "collage-photo-" + cSlot.index
                                    visible: cSlot.src !== ""
                                    anchors.fill: parent
                                    source: cSlot.src
                                    retainWhileLoading: true
                                    autoTransform: true
                                    sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    smooth: true
                                    property real slotReveal: 1
                                    NumberAnimation {
                                        id: slotAnim
                                        target: colImg; property: "slotReveal"
                                        from: 0; to: 1; duration: Motion.ms(280); easing.type: Easing.OutCubic
                                    }
                                    onSourceChanged: {
                                        if (tile.perImageMode && (tile.spec.transition || "fade") !== "none" && Motion.speed > 0) {
                                            slotAnim.stop()
                                            slotReveal = 0
                                            slotAnim.start()
                                        } else {
                                            slotReveal = 1
                                        }
                                    }
                                    readonly property real effReveal: tile.perImageMode ? slotReveal : tile.mediaReveal
                                    readonly property string trMode: tile.spec.transition || "fade"
                                    opacity: trMode === "none" ? 1 : (trMode === "fade" ? effReveal : (0.4 + 0.6 * effReveal))
                                    scale: trMode === "zoom" ? (1.07 - 0.07 * effReveal) : 1
                                    transform: Translate {
                                        x: (tile.spec.transition || "fade") === "slide" ? (1 - colImg.effReveal) * 18 : 0
                                    }
                                }

                                // Subtle slot number placeholder before photos are added
                                Text {
                                    visible: cSlot.src === ""
                                    anchors.centerIn: parent
                                    text: "#" + (cSlot.index + 1)
                                    font.family: "Segoe UI"
                                    font.pixelSize: Math.max(11, Math.round(14 * tile.factor))
                                    font.weight: Font.Black
                                    color: tile.paletteSet.onFill
                                    opacity: 0.72
                                }
                            }
                        }

                        // Decorative masking tape strip on Scrapbook Polaroids (toggleable)
                        Rectangle {
                            visible: !!cSlot.modelData.polaroid && cSlot.showTape
                            anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: -4 }
                            width: Math.min(34, parent.width * 0.34); height: 8; radius: 2
                            color: tile.paletteSet.accent
                            border.width: 1; border.color: tile.paletteSet.ink
                            opacity: 0.92
                        }
                    }
                }
            }
        }
    }
}
