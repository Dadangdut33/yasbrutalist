pragma ComponentBehavior: Bound
import QtQuick
import QtQml.Models
import Yasb
import "../BrutSkin"
import "../Pomodoro"
import "Model.js" as Model

Item {
    id: tile
    required property var spec
    readonly property var paletteSet: Skin.current
    readonly property real factor: spec.size / 100
    readonly property bool isWeather: spec.kind === "Weather"
    readonly property bool isPomodoro: spec.kind === "Pomodoro"
    readonly property bool isGallery: spec.kind === "Gallery"
    readonly property bool isCollage: spec.kind === "Collage"
    readonly property color fgColor: Model.resolvedColor(paletteSet, spec.foreground, isGallery ? "text" : "onFill")
    readonly property string mediaFolder: String(spec.folder ?? "").trim()
    Instantiator {
        id: folderHolder
        model: (tile.isGallery || tile.isCollage) && tile.mediaFolder !== "" ? 1 : 0
        delegate: WallpaperLibrary {
            folders: [tile.mediaFolder]
            transition: ""
        }
    }
    readonly property var folderLib: folderHolder.object
    readonly property var mediaImages: {
        const out = []
        const seen = {}
        const add = p => {
            if (!p) return
            const s = String(p)
            if (!seen[s]) { seen[s] = true; out.push(s) }
        }
        const manual = Array.isArray(spec.images) ? spec.images : (spec.imagePath ? [spec.imagePath] : [])
        for (const p of manual) add(p)
        const libImgs = folderLib?.images ?? []
        for (let i = 0; i < libImgs.length; ++i) {
            const it = libImgs[i]
            add(typeof it === "string" ? it : (it?.path ?? ""))
        }
        return out
    }
    property int galleryIndex: 0
    property int collageOffset: 0
    property var collageOrder: []
    property real mediaReveal: 1
    property int slideDir: 1
    property date now: new Date()

    function imgUrl(p) {
        if (!p) return ""
        const s = String(p).replace(/\\/g, "/")
        if (s.startsWith("file:///") || s.startsWith("qrc:/") || s.startsWith("http")) return s
        return "file:///" + s
    }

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

    function stepGallery(delta) {
        const n = mediaImages.length
        if (n <= 1) return
        if (spec.random) {
            let pick = Math.floor(Math.random() * n)
            if (pick === galleryIndex) pick = (pick + 1) % n
            galleryIndex = pick
        } else {
            galleryIndex = (galleryIndex + delta + n) % n
        }
        runMediaTransition(delta)
    }

    function stepCollage() {
        const n = mediaImages.length
        if (n <= 1) return
        if (spec.random) {
            const idxs = []
            for (let i = 0; i < n; ++i) idxs.push(i)
            for (let i = idxs.length - 1; i > 0; --i) {
                const j = Math.floor(Math.random() * (i + 1))
                const tmp = idxs[i]; idxs[i] = idxs[j]; idxs[j] = tmp
            }
            collageOrder = idxs
        } else {
            collageOrder = []
            collageOffset = (collageOffset + 1) % n
        }
        runMediaTransition(1)
    }

    function collageImageAt(slotIdx) {
        const n = mediaImages.length
        if (n === 0) return ""
        if (collageOrder.length === n) {
            if (slotIdx < n) return imgUrl(mediaImages[collageOrder[slotIdx]])
            return ""
        }
        if (slotIdx >= n) return ""
        return imgUrl(mediaImages[(collageOffset + slotIdx) % n])
    }

    onMediaImagesChanged: {
        if (galleryIndex >= mediaImages.length) galleryIndex = 0
        if (collageOffset >= mediaImages.length) collageOffset = 0
        collageOrder = []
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
        running: !tile.isWeather && !tile.isPomodoro && !tile.isGallery && !tile.isCollage && (tile.spec.kind !== "Note" || !!tile.spec.captionFormat)
        interval: 1000
        repeat: true
        onTriggered: tile.now = new Date()
    }

    Timer {
        running: (tile.isGallery || tile.isCollage) && tile.mediaImages.length > 1 && (tile.spec.interval ?? 0) > 0
        interval: Math.max(2, Number(tile.spec.interval ?? 10)) * 1000
        repeat: true
        onTriggered: {
            if (tile.isGallery) tile.stepGallery(1)
            else tile.stepCollage()
        }
    }

    Instantiator {
        id: weatherHolder
        model: tile.isWeather ? 1 : 0
        delegate: WeatherForecast {
            locationId: "weather"
            units: tile.spec.units === "imperial" ? "imperial" : "metric"
            hideDecimal: true
        }
    }
    readonly property var forecast: weatherHolder.object

    function weatherPicture(condition) {
        const files = {
            sunnyDay: "sunny-day", clearNight: "clear-night",
            cloudyDay: "cloudy-day", cloudyNight: "cloudy-night",
            foggyDay: "foggy", foggyNight: "foggy",
            drizzleDay: "drizzle", drizzleNight: "drizzle",
            rainyDay: "rainy-day", rainyNight: "rainy-night",
            snowyDay: "snowy", snowyNight: "snowy",
            thunderstormDay: "thunderstorm", thunderstormNight: "thunderstorm"
        }
        return Qt.resolvedUrl("../BrutClock/icons/" + (files[condition] ?? "sunny-day") + ".svg")
    }

    Rectangle {
        x: 6
        y: 6
        width: tile.width - 6
        height: tile.height - 6
        radius: 12
        color: tile.paletteSet.ink
    }
    Rectangle {
        width: tile.width - 6
        height: tile.height - 6
        radius: 12
        color: Model.resolvedColor(tile.paletteSet, tile.spec.fill, tile.isWeather ? "sky" : tile.isPomodoro ? "coral" : tile.isGallery ? "paper" : tile.isCollage ? "yellow" : "accent")
        border.color: tile.paletteSet.ink
        border.width: 3

        // Clock / Date / Note layout
        Item {
            anchors.fill: parent
            visible: !tile.isWeather && !tile.isPomodoro && !tile.isGallery && !tile.isCollage

            Text {
                id: caption
                x: 16
                y: 12
                objectName: "desktop-heading"
                width: parent.width - 32
                textFormat: Text.PlainText
                elide: Text.ElideRight
                visible: text !== ""
                text: Model.desktopCaption(tile.spec) ? Qt.formatDateTime(tile.now, Model.desktopCaption(tile.spec)) : ""
                font.pixelSize: 14 * tile.factor
                font.bold: true
                font.letterSpacing: 1
                color: tile.fgColor
            }
            Text {
                anchors { top: caption.visible ? caption.bottom : parent.top; bottom: parent.bottom; left: parent.left; right: parent.right; margins: 14 }
                objectName: "desktop-value"
                text: tile.spec.kind === "Note" ? tile.spec.text : Qt.formatDateTime(tile.now, Model.desktopFormat(tile.spec))
                textFormat: Text.PlainText
                wrapMode: tile.spec.kind === "Note" ? Text.Wrap : Text.NoWrap
                elide: Text.ElideRight
                font.pixelSize: (tile.spec.kind === "Note" ? 20 : 54) * tile.factor
                font.weight: Font.Black
                fontSizeMode: Text.Fit
                color: tile.fgColor
            }
        }

        // Weather card layout
        Item {
            anchors.fill: parent
            anchors.margins: 14
            visible: tile.isWeather

            Text {
                id: weatherCity
                objectName: "desktop-weather-heading"
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: {
                    const custom = Model.desktopCaption(tile.spec)
                    if (custom) return Qt.formatDateTime(tile.now, custom)
                    return tile.forecast?.location?.name || "Weather"
                }
                font.family: "Segoe UI"
                font.pixelSize: Math.max(11, Math.round(13 * tile.factor))
                font.weight: Font.Bold
                font.letterSpacing: 0.6
                color: tile.fgColor
            }

            Row {
                anchors { top: weatherCity.bottom; topMargin: 6; left: parent.left; right: parent.right }
                height: Math.round(56 * tile.factor)
                spacing: Math.round(10 * tile.factor)

                Image {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(46 * tile.factor)
                    height: Math.round(46 * tile.factor)
                    sourceSize: Qt.size(92, 92)
                    source: tile.weatherPicture(tile.forecast?.condition ?? "")
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - Math.round(56 * tile.factor)
                    spacing: 2

                    Text {
                        objectName: "desktop-weather-temp"
                        width: parent.width
                        elide: Text.ElideRight
                        text: tile.forecast?.ready ? (tile.forecast.values.temp ?? "--") : "--"
                        textFormat: Text.PlainText
                        font.family: "Segoe UI"
                        font.pixelSize: Math.max(22, Math.round(34 * tile.factor))
                        font.weight: Font.Black
                        color: tile.fgColor
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: tile.forecast?.ready
                            ? (tile.forecast.values.condition_text ?? "")
                            : (tile.forecast?.hasLocation ? "Loading forecast…" : "Right-click to set city")
                        textFormat: Text.PlainText
                        font.family: "Segoe UI"
                        font.pixelSize: Math.max(10, Math.round(12 * tile.factor))
                        font.weight: Font.Bold
                        color: tile.fgColor
                        opacity: 0.88
                    }
                }
            }

            Text {
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: tile.forecast?.ready
                    ? ("H " + (tile.forecast.values.max_temp ?? "") + " · L " + (tile.forecast.values.min_temp ?? "")
                        + "   |   " + (tile.forecast.values.humidity ?? ""))
                    : (tile.spec.units === "imperial" ? "Imperial (°F)" : "Metric (°C)")
                font.family: "Segoe UI"
                font.pixelSize: Math.max(10, Math.round(11 * tile.factor))
                font.weight: Font.Bold
                color: tile.fgColor
                opacity: 0.85
            }
        }

        // Pomodoro focus timer card layout
        Item {
            anchors.fill: parent
            anchors.margins: 14
            visible: tile.isPomodoro

            Item {
                id: pomoTop
                width: parent.width; height: Math.round(22 * tile.factor)
                Text {
                    objectName: "desktop-pomo-heading"
                    anchors.verticalCenter: parent.verticalCenter
                    text: PomodoroStore.modeLabel.toUpperCase() + (PomodoroStore.running ? " · LIVE" : "")
                    font.family: "Segoe UI"
                    font.pixelSize: Math.max(10, Math.round(12 * tile.factor))
                    font.weight: Font.Black
                    font.letterSpacing: 0.8
                    color: tile.fgColor
                }
                Text {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: "Done: " + PomodoroStore.completedSessions
                    font.family: "Segoe UI"
                    font.pixelSize: Math.max(10, Math.round(11 * tile.factor))
                    font.weight: Font.Bold
                    color: tile.fgColor
                    opacity: 0.85
                }
            }

            Text {
                objectName: "desktop-pomo-time"
                anchors { top: pomoTop.bottom; topMargin: 4; left: parent.left; right: parent.right }
                height: Math.round(52 * tile.factor)
                verticalAlignment: Text.AlignVCenter
                text: PomodoroStore.displayTime
                font.pixelSize: Math.max(26, Math.round(44 * tile.factor))
                font.weight: Font.Black
                fontSizeMode: Text.Fit
                color: tile.fgColor
            }

            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: pomoBtns.top; bottomMargin: 8 }
                height: Math.max(6, Math.round(8 * tile.factor))
                radius: height / 2
                color: tile.paletteSet.paper
                border.width: 2; border.color: tile.paletteSet.ink
                Rectangle {
                    x: 2; y: 2
                    height: Math.max(0, parent.height - 4)
                    width: Math.max(0, Math.round((parent.width - 4) * PomodoroStore.progress))
                    radius: height / 2
                    color: tile.paletteSet.ink
                }
            }

            Row {
                id: pomoBtns
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Math.round(28 * tile.factor)
                spacing: 8
                Rectangle {
                    width: (parent.width - 8) * 0.56; height: parent.height; radius: 7
                    color: PomodoroStore.running ? tile.paletteSet.yellow : tile.paletteSet.green
                    border.width: 2; border.color: tile.paletteSet.ink
                    Text {
                        anchors.centerIn: parent
                        text: PomodoroStore.running ? "Pause" : "Start"
                        font.family: "Segoe UI"; font.pixelSize: Math.max(10, Math.round(12 * tile.factor)); font.weight: Font.Bold
                        color: tile.paletteSet.onFill
                    }
                }
                Rectangle {
                    width: (parent.width - 8) * 0.44; height: parent.height; radius: 7
                    color: tile.paletteSet.paper
                    border.width: 2; border.color: tile.paletteSet.ink
                    Text {
                        anchors.centerIn: parent
                        text: "Reset"
                        font.family: "Segoe UI"; font.pixelSize: Math.max(10, Math.round(12 * tile.factor)); font.weight: Font.Bold
                        color: tile.paletteSet.text
                    }
                }
            }
        }

        // Gallery single-photo / slideshow layout
        Item {
            id: galleryBox
            objectName: "desktop-gallery"
            anchors.fill: parent
            anchors.margins: 10
            visible: tile.isGallery

            readonly property string currentSrc: tile.mediaImages.length > 0
                ? tile.imgUrl(tile.mediaImages[tile.galleryIndex % tile.mediaImages.length]) : ""
            readonly property string captionTxt: String(tile.spec.caption ?? "").trim()

            Rectangle {
                anchors {
                    top: parent.top; left: parent.left; right: parent.right
                    bottom: galleryCaption.visible ? galleryCaption.top : parent.bottom
                    bottomMargin: galleryCaption.visible ? 8 : 0
                }
                radius: 8
                color: tile.paletteSet.inset
                border.width: 2; border.color: tile.paletteSet.ink
                clip: true

                Image {
                    visible: galleryBox.currentSrc !== ""
                    anchors.fill: parent
                    source: galleryBox.currentSrc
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

                // Empty state placeholder
                Column {
                    visible: galleryBox.currentSrc === ""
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
                        text: "Right-click to add photo(s)"
                        font.family: "Segoe UI"; font.pixelSize: Math.max(10, Math.round(12 * tile.factor)); font.weight: Font.Bold
                        color: tile.paletteSet.secondary
                    }
                }

                // Photo counter pill for slideshows
                Rectangle {
                    visible: tile.mediaImages.length > 1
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
            }

            Text {
                id: galleryCaption
                visible: galleryBox.captionTxt !== ""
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

        // Collage Book multi-photo layout with 6 neo-brutalist presets
        Item {
            id: collageBox
            objectName: "desktop-collage"
            anchors.fill: parent
            anchors.margins: 10
            visible: tile.isCollage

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
                    anchors { left: parent.left; right: photoCountBadge.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    text: collageBox.captionTxt
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.family: "Segoe UI"
                    font.pixelSize: Math.max(11, Math.round(13 * tile.factor))
                    font.weight: Font.Black
                    color: tile.fgColor
                }
                Rectangle {
                    id: photoCountBadge
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    height: 18; width: cBadgeTxt.implicitWidth + 10; radius: 5
                    color: tile.paletteSet.paper
                    border.width: 1.5; border.color: tile.paletteSet.ink
                    Text {
                        id: cBadgeTxt; anchors.centerIn: parent
                        text: tile.mediaImages.length + "p"
                        font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                        color: tile.paletteSet.text
                    }
                }
            }

            // Photo slots canvas
            Item {
                id: collageCanvas
                anchors {
                    top: collageHead.visible ? collageHead.bottom : parent.top
                    topMargin: collageHead.visible ? 7 : 0
                    left: parent.left; right: parent.right; bottom: parent.bottom
                }

                readonly property var slotRects: {
                    const w = Math.max(40, width)
                    const h = Math.max(40, height)
                    const g = collageBox.gap
                    const p = collageBox.preset
                    if (p === "hero-left") {
                        const lw = Math.round((w - g) * 0.58)
                        const rw = w - g - lw
                        const rh = Math.round((h - g) / 2)
                        return [
                            { x: 0, y: 0, w: lw, h: h, rot: 0, polaroid: false },
                            { x: lw + g, y: 0, w: rw, h: rh, rot: 0, polaroid: false },
                            { x: lw + g, y: rh + g, w: rw, h: h - g - rh, rot: 0, polaroid: false }
                        ]
                    }
                    if (p === "hero-top") {
                        const th = Math.round((h - g) * 0.58)
                        const bh = h - g - th
                        const bw = Math.round((w - 2 * g) / 3)
                        return [
                            { x: 0, y: 0, w: w, h: th, rot: 0, polaroid: false },
                            { x: 0, y: th + g, w: bw, h: bh, rot: 0, polaroid: false },
                            { x: bw + g, y: th + g, w: bw, h: bh, rot: 0, polaroid: false },
                            { x: (bw + g) * 2, y: th + g, w: w - (bw + g) * 2, h: bh, rot: 0, polaroid: false }
                        ]
                    }
                    if (p === "triptych") {
                        const cw = Math.round((w - 2 * g) / 3)
                        return [
                            { x: 0, y: 0, w: cw, h: h, rot: 0, polaroid: false },
                            { x: cw + g, y: 0, w: cw, h: h, rot: 0, polaroid: false },
                            { x: (cw + g) * 2, y: 0, w: w - (cw + g) * 2, h: h, rot: 0, polaroid: false }
                        ]
                    }
                    if (p === "scrapbook") {
                        const cnt = Math.max(3, Math.min(6, Number(tile.spec.scrapbookCount ?? 4)))
                        const sc = Math.max(38, Math.min(72, Number(tile.spec.scrapbookScale ?? 52))) / 100.0
                        const tilt = Math.max(0, Math.min(12, Number(tile.spec.scrapbookTilt ?? 4)))
                        const pw = Math.round(w * sc)
                        const ph = Math.round(h * Math.min(0.84, sc * 1.08))
                        const anchorsByCount = {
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
                    if (p === "mosaic-6") {
                        const cw = Math.round((w - 2 * g) / 3)
                        const rh = Math.round((h - g) / 2)
                        return [
                            { x: 0, y: 0, w: cw, h: rh, rot: 0, polaroid: false },
                            { x: cw + g, y: 0, w: cw, h: rh, rot: 0, polaroid: false },
                            { x: (cw + g) * 2, y: 0, w: w - (cw + g) * 2, h: rh, rot: 0, polaroid: false },
                            { x: 0, y: rh + g, w: cw, h: h - g - rh, rot: 0, polaroid: false },
                            { x: cw + g, y: rh + g, w: cw, h: h - g - rh, rot: 0, polaroid: false },
                            { x: (cw + g) * 2, y: rh + g, w: w - (cw + g) * 2, h: h - g - rh, rot: 0, polaroid: false }
                        ]
                    }
                    // Default: grid-2x2
                    const hw = Math.round((w - g) / 2)
                    const hh = Math.round((h - g) / 2)
                    return [
                        { x: 0, y: 0, w: hw, h: hh, rot: 0, polaroid: false },
                        { x: hw + g, y: 0, w: w - g - hw, h: hh, rot: 0, polaroid: false },
                        { x: 0, y: hh + g, w: hw, h: h - g - hh, rot: 0, polaroid: false },
                        { x: hw + g, y: hh + g, w: w - g - hw, h: h - g - hh, rot: 0, polaroid: false }
                    ]
                }

                Repeater {
                    model: collageCanvas.slotRects
                    delegate: Item {
                        id: cSlot
                        required property var modelData
                        required property int index
                        readonly property string src: tile.collageImageAt(index)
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
                                    visible: cSlot.src !== ""
                                    anchors.fill: parent
                                    source: cSlot.src
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    smooth: true
                                    readonly property string trMode: tile.spec.transition || "fade"
                                    opacity: trMode === "none" ? 1 : (trMode === "fade" ? tile.mediaReveal : (0.4 + 0.6 * tile.mediaReveal))
                                    scale: trMode === "zoom" ? (1.07 - 0.07 * tile.mediaReveal) : 1
                                    transform: Translate {
                                        x: (tile.spec.transition || "fade") === "slide" ? (1 - tile.mediaReveal) * 18 : 0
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
