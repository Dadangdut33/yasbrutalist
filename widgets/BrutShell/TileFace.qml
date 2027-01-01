pragma ComponentBehavior: Bound
import QtQuick
import QtQml.Models
import Yasb
import "../BrutSkin"
import "../Pomodoro"
import "../Visualizer"
import "../Media"
import "Model.js" as Model

Item {
    id: tile
    required property var spec
    readonly property var paletteSet: Skin.current
    readonly property real factor: spec.size / 100
    property bool dashboardPreview: false
    readonly property bool isDashboard: spec.kind === "Dashboard"
    readonly property alias dashboard: dashboardLoader.item
    readonly property bool isWeather: spec.kind === "Weather"
    readonly property bool isPomodoro: spec.kind === "Pomodoro"
    readonly property bool isGitHub: spec.kind === "GitHub"
    readonly property bool isGallery: spec.kind === "Gallery"
    readonly property bool isCollage: spec.kind === "Collage"
    Loader {
        id: desktopMediaLoader
        active: tile.isVisualizer && !!tile.spec.hideNoMedia
        sourceComponent: NowPlaying {
            objectName: "desktop-visualizer-media"
            positionInterval: 0
        }
    }
    readonly property bool hasPlayingMedia: !!(desktopMediaLoader.item?.available && desktopMediaLoader.item?.playing
        && (desktopMediaLoader.item?.title || desktopMediaLoader.item?.artist || desktopMediaLoader.item?.playing))
    readonly property bool silent: isVisualizer && ((!!spec.hideIdle && !spectrumLoader.item?.playing)
        || (!!spec.hideNoMedia && !hasPlayingMedia))
    readonly property bool isVisualizer: spec.kind === "Visualizer"
    readonly property bool isFrameless: (isGallery || isCollage || isVisualizer) && !!spec.frameless
    readonly property string weatherStyle: isWeather && Model.desktopWeatherStyleIds.includes(spec.weatherStyle) ? spec.weatherStyle : "classic"
    readonly property color fgColor: {
        const chosen = Qt.color(Model.resolvedColor(paletteSet, spec.foreground, isGallery || spec.kind === "Music" || isGitHub ? "text" : "onFill"))
        if (!isWeather) return chosen
        return Skin.readable(Model.resolvedColor(paletteSet, spec.fill, "sky"), chosen)
    }
    readonly property string mediaFolder: (isGallery || isCollage)
        ? Model.photoPath(spec.folder).replace(/%(\w+)%/g, (match, key) => Environment.value(key) || match).replace(/\//g, "\\") : ""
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
        if (!isGallery && !isCollage) return []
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
        ? Math.max(1, collageCanvas.slotCount)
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
    property date now: new Date()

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
        const next = (galleryIndex + delta + n) % n
        if (shuffle && isCollage) {
            deck = Model.shuffledPhotos(mediaImages, playback)
        } else {
            if (shuffle && (delta > 0 ? next === 0 : next === n-1)) {
                const previous = mediaImages.map((_, i) => playback[(i + galleryIndex - next + n) % n])
                deck = Model.shuffledPhotos(mediaImages, previous)
            }
            galleryIndex = next
        }
        if (isMultiFrame) seedSlotPhotos()
        runMediaTransition(delta)
        schedulePhoto()
    }
    function collageImageAt(slotIdx) {
        if (perImageMode && slotIdx >= 0 && slotIdx < slotPhotos.length && slotPhotos[slotIdx])
            return Model.photoUrl(slotPhotos[slotIdx])
        return slotIdx >= playback.length ? "" : Model.photoUrl(playback[(galleryIndex + slotIdx) % playback.length])
    }
    function triggerMusicControl(index) {
        const m = musicLoader.item
        if (!m) return
        if (index === 0 && typeof m.previous === "function") m.previous()
        else if (index === 2 && typeof m.next === "function") m.next()
        else if (typeof m.playPause === "function") m.playPause()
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
        running: !tile.isDashboard && !tile.isWeather && !tile.isPomodoro && !tile.isGallery && !tile.isCollage && (tile.spec.kind !== "Note" || !!tile.spec.captionFormat)
        interval: 1000
        repeat: true
        onTriggered: tile.now = new Date()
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

    Loader {
        id: dashboardLoader
        active: tile.isDashboard
        enabled: !tile.dashboardPreview
        scale: tile.factor
        transformOrigin: Item.TopLeft
        sourceComponent: DashboardPanel {
            objectName: "desktop-dashboard"
            desktop: true
            theme: Shell.activeTheme
            display: tile.Window.window?.screen ?? Qt.application.screens[0]
            cardWidth: Model.tileBaseWidth("Dashboard") - shadowSize
            availableHeight: Model.tileBaseHeight("Dashboard") - shadowSize
            shadowSize: 6
            compactTabs: tile.spec.compactTabs !== false
            startTab: tile.spec.startTab ?? "overview"
        }
    }
    Rectangle {
        visible: !tile.isDashboard && !tile.isFrameless
        x: 6
        y: 6
        width: tile.width - 6
        height: tile.height - 6
        radius: 12
        color: tile.paletteSet.ink
    }
    Rectangle {
        visible: !tile.isDashboard
        width: tile.isFrameless ? tile.width : (tile.width - 6)
        height: tile.isFrameless ? tile.height : (tile.height - 6)
        radius: 12
        color: tile.isFrameless ? "transparent" : Model.resolvedColor(tile.paletteSet, tile.spec.fill, tile.isWeather ? "sky" : tile.isPomodoro ? "coral" : tile.isGallery || tile.isGitHub ? "paper" : tile.isCollage ? "yellow" : "accent")
        border.color: tile.paletteSet.ink
        border.width: tile.isFrameless ? 0 : 3

        Loader {
            id: spectrumLoader
            active: tile.isVisualizer
            anchors.fill: parent
            anchors.margins: tile.isFrameless ? 0 : 12 * tile.factor
            sourceComponent: Spectrum {
                objectName: "desktop-spectrum"
                options: tile.spec
                ink: tile.fgColor
            }
        }

        Loader {
            id: musicLoader
            active: tile.spec.kind === "Music"
            width: 392; height: tile.spec.showLyrics ? 294 : 152
            scale: tile.factor; transformOrigin: Item.TopLeft
            sourceComponent: MusicTile {
                ink: tile.fgColor
                showLyrics: !!tile.spec.showLyrics
            }
        }

        // GitHub Desktop Contribution Board
        Item {
            id: githubRoot
            objectName: "desktop-github"
            anchors.fill: parent
            anchors.margins: Math.max(10, Math.round(13 * tile.factor))
            visible: tile.isGitHub
            readonly property var svc: Shell.github
            readonly property bool compactLook: tile.spec.githubStyle === "compact"
            readonly property bool hasData: !!svc.username && svc.days.length > 0
            readonly property var sampleLevels: [
                0,1,2,0,3,2,1, 1,2,3,1,0,2,1, 0,0,1,2,3,4,2, 1,2,2,3,1,0,1,
                2,3,1,0,2,3,4, 1,1,2,2,3,1,0, 0,2,3,4,2,1,1, 1,0,1,2,2,3,2,
                2,3,4,2,1,0,1, 0,1,2,3,2,1,2, 1,2,3,4,3,2,1, 2,1,0,2,3,2,1,
                1,2,2,3,4,2,1, 0,1,2,3,2,3,4, 2,1,2,3,3,2,1, 1,2,3,4,2,3,4
            ]
            function cellFill(lv) {
                if (lv <= 0) return tile.paletteSet.inset
                if (lv === 1) return Qt.alpha(tile.paletteSet.green, Skin.isDark ? 0.42 : 0.36)
                if (lv === 2) return Qt.alpha(tile.paletteSet.green, Skin.isDark ? 0.72 : 0.68)
                if (lv === 3) return tile.paletteSet.green
                return tile.paletteSet.yellow
            }

            // Header row: GitHub mark + @handle + Streak pill
            Item {
                id: ghHead
                width: parent.width
                height: Math.max(22, Math.round(26 * tile.factor))
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.round(6 * tile.factor)
                    Rectangle {
                        width: Math.max(18, Math.round(22 * tile.factor))
                        height: width; radius: Math.round(5 * tile.factor)
                        color: tile.paletteSet.green
                        border.width: Math.max(1, Math.round(1.5 * tile.factor)); border.color: tile.paletteSet.ink
                        Text {
                            anchors.centerIn: parent
                            text: "\ue943"
                            font.family: "Segoe Fluent Icons"
                            font.pixelSize: Math.max(10, Math.round(12 * tile.factor))
                            color: Skin.chipText(tile.paletteSet.green)
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: githubRoot.svc.username ? ("@" + (githubRoot.svc.profile.login || githubRoot.svc.username)) : "GitHub"
                        font.family: "Segoe UI"
                        font.pixelSize: Math.max(11, Math.round(13 * tile.factor))
                        font.weight: Font.Black
                        color: tile.fgColor
                    }
                }
                Rectangle {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    height: Math.max(18, Math.round(22 * tile.factor))
                    width: streakTxt.implicitWidth + Math.round(14 * tile.factor)
                    radius: Math.round(6 * tile.factor)
                    color: tile.paletteSet.yellow
                    border.width: Math.max(1, Math.round(1.5 * tile.factor)); border.color: tile.paletteSet.ink
                    Text {
                        id: streakTxt
                        anchors.centerIn: parent
                        text: githubRoot.svc.username
                            ? (githubRoot.svc.currentStreak + "d streak · +" + githubRoot.svc.todayCount)
                            : "Set username"
                        font.family: "Segoe UI"
                        font.pixelSize: Math.max(9, Math.round(10 * tile.factor))
                        font.weight: Font.Black
                        color: Skin.chipText(tile.paletteSet.yellow)
                    }
                }
            }

            // Full 16-week contribution heatmap grid
            Grid {
                id: ghGrid
                visible: !githubRoot.compactLook
                anchors { top: ghHead.bottom; topMargin: Math.round(8 * tile.factor); left: parent.left; right: parent.right }
                rows: 7
                flow: Grid.TopToBottom
                readonly property int gap: Math.max(2, Math.round(3 * tile.factor))
                columnSpacing: gap
                rowSpacing: gap
                readonly property int cell: Math.max(7, Math.floor((width - 15 * gap) / 16))
                Repeater {
                    model: githubRoot.hasData ? githubRoot.svc.days : githubRoot.sampleLevels
                    delegate: Rectangle {
                        required property var modelData
                        readonly property int lv: typeof modelData === "object" ? (Number(modelData.level) || 0) : Number(modelData)
                        width: ghGrid.cell; height: ghGrid.cell
                        radius: Math.max(2, Math.round(2.5 * tile.factor))
                        color: githubRoot.cellFill(lv)
                        border.width: 1; border.color: tile.paletteSet.ink
                    }
                }
            }

            // Compact look: oversized streak + 7-day pixel strip
            Row {
                visible: githubRoot.compactLook
                anchors { top: ghHead.bottom; topMargin: Math.round(10 * tile.factor); left: parent.left; right: parent.right }
                spacing: Math.round(12 * tile.factor)
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: githubRoot.svc.username ? (githubRoot.svc.currentStreak + "d") : "14d"
                    font.family: "Segoe UI"
                    font.pixelSize: Math.max(22, Math.round(34 * tile.factor))
                    font.weight: Font.Black
                    color: tile.fgColor
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.round(5 * tile.factor)
                    Row {
                        spacing: Math.max(2, Math.round(3 * tile.factor))
                        Repeater {
                            model: githubRoot.hasData ? githubRoot.svc.recent7 : [1, 2, 0, 3, 2, 4, 3]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property int lv: typeof modelData === "object" ? (Number(modelData.level) || 0) : Number(modelData)
                                width: Math.max(10, Math.round(14 * tile.factor))
                                height: width; radius: Math.round(3 * tile.factor)
                                color: githubRoot.cellFill(lv)
                                border.width: 1; border.color: tile.paletteSet.ink
                            }
                        }
                    }
                    Text {
                        text: githubRoot.svc.username
                            ? (githubRoot.svc.weekCount + " this week · " + githubRoot.svc.totalYear + " / yr")
                            : "Configure in Settings → GitHub"
                        font.family: "Segoe UI"
                        font.pixelSize: Math.max(9, Math.round(11 * tile.factor))
                        font.weight: Font.Bold
                        color: tile.fgColor; opacity: 0.78
                    }
                }
            }

            // Footer totals (heatmap look)
            Item {
                visible: !githubRoot.compactLook
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Math.max(16, Math.round(18 * tile.factor))
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: githubRoot.svc.username
                        ? (githubRoot.svc.totalYear + " contributions this year  ·  Best " + githubRoot.svc.longestStreak + "d")
                        : "Sample preview · Configure username in Settings → GitHub"
                    font.family: "Segoe UI"
                    font.pixelSize: Math.max(9, Math.round(10 * tile.factor))
                    font.weight: Font.Bold
                    color: tile.fgColor; opacity: 0.75
                    elide: Text.ElideRight; width: parent.width - Math.round(52 * tile.factor)
                }
                Text {
                    visible: githubRoot.svc.username !== ""
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: "★ " + (githubRoot.svc.profile.totalStars || 0)
                    font.family: "Segoe UI"
                    font.pixelSize: Math.max(9, Math.round(10 * tile.factor))
                    font.weight: Font.Black
                    color: tile.fgColor
                }
            }
        }

        // Clock / Date / Note layout
        Item {
            anchors.fill: parent
            visible: tile.spec.kind !== "Music" && !tile.isVisualizer && !tile.isWeather && !tile.isPomodoro && !tile.isGitHub && !tile.isGallery && !tile.isCollage

            Text {
                id: caption
                x: 16
                y: 12
                objectName: "desktop-heading"
                width: parent.width - 32
                textFormat: Text.PlainText
                elide: Text.ElideRight
                visible: text !== ""
                text: {
                    const cap = Model.desktopCaption(tile.spec)
                    if (!cap) return ""
                    if (tile.spec.kind === "Note") return String(cap).replace(/^'(.*)'$/, "$1")
                    return Qt.formatDateTime(tile.now, cap)
                }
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

        // Weather card layout (Classic / Hourly Graph / 5-Day Outlook / Minimal)
        Item {
            id: weatherRoot
            anchors.fill: parent
            anchors.margins: Math.max(10, Math.round(14 * tile.factor))
            visible: tile.isWeather

            readonly property string cityText: {
                const custom = String(Model.desktopCaption(tile.spec) ?? "").trim()
                if (custom) return custom.replace(/^'(.*)'$/, "$1")
                return tile.forecast?.location?.name || "Weather"
            }
            readonly property string tempText: tile.forecast?.ready ? (tile.forecast.values.temp ?? "--") : "--"
            component Temperature: Column {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: -3 * tile.factor
                Text {
                    anchors.right: parent.right
                    text: weatherRoot.tempText
                    font.family: "Segoe UI"; font.pixelSize: Math.max(18, Math.round(26 * tile.factor)); font.weight: Font.Black
                    color: tile.fgColor
                }
                Text {
                    objectName: "desktop-feels-like"
                    anchors.right: parent.right
                    visible: !!weatherRoot.feels
                    text: "Feels like " + weatherRoot.feels
                    font.family: "Segoe UI"; font.pixelSize: Math.max(9, Math.round(11 * tile.factor)); font.weight: Font.DemiBold
                    color: tile.fgColor
                }
            }
            readonly property string feels: tile.forecast?.ready ? String(tile.forecast.values.feelslike ?? tile.forecast.values.apparent_temperature ?? "") : ""
            readonly property string condText: tile.forecast?.ready
                ? (tile.forecast.values.condition_text ?? "")
                : (tile.forecast?.hasLocation ? "Loading forecast…" : "Right-click to set city")
            readonly property var hourlySlice: {
                const up = Array.from(tile.forecast?.upcoming ?? [])
                const d0 = Array.from(tile.forecast?.hours?.[0] ?? [])
                const src = up.length >= d0.length ? up : d0
                return src.slice(0, 6)
            }
            readonly property var daySlice: Array.from(tile.forecast?.days ?? []).slice(0, 4)

            function hourTemp(item) {
                if (!item) return NaN
                if (typeof item.temperature === "number" && isFinite(item.temperature)) return item.temperature
                const p = parseFloat(String(item.temperatureText ?? "").replace(/[^\d.\-]/g, ""))
                return isFinite(p) ? p : NaN
            }

            // ---- LOOK 1: CLASSIC ----
            Item {
                objectName: "desktop-weather-classic"
                anchors.fill: parent
                visible: tile.weatherStyle === "classic"

                Text {
                    id: weatherCity
                    objectName: "desktop-weather-heading"
                    width: parent.width
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: weatherRoot.cityText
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
                            text: weatherRoot.tempText
                            textFormat: Text.PlainText
                            font.family: "Segoe UI"
                            font.pixelSize: Math.max(22, Math.round(34 * tile.factor))
                            font.weight: Font.Black
                            color: tile.fgColor
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: weatherRoot.condText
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
                            + (weatherRoot.feels ? "   ·   Feels " + weatherRoot.feels : "   ·   " + (tile.forecast.values.humidity ?? "")))
                        : (tile.spec.units === "imperial" ? "Imperial (°F)" : "Metric (°C)")
                    font.family: "Segoe UI"
                    font.pixelSize: Math.max(10, Math.round(11 * tile.factor))
                    font.weight: Font.Bold
                    color: tile.fgColor
                    opacity: 0.85
                }
            }

            // ---- LOOK 2: HOURLY GRAPH ----
            Item {
                id: graphLook
                objectName: "desktop-weather-graph"
                anchors.fill: parent
                visible: tile.weatherStyle === "graph"

                // Keep the condition separate from the temperature readout.
                Item {
                    id: graphTop
                    width: parent.width
                    height: Math.round(44 * tile.factor)

                    Row {
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        spacing: Math.round(8 * tile.factor)
                        Image {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.round(34 * tile.factor); height: Math.round(34 * tile.factor)
                            sourceSize: Qt.size(68, 68)
                            source: tile.weatherPicture(tile.forecast?.condition ?? "")
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 0
                            Text {
                                width: Math.max(1, graphTop.width - graphTopTemp.width - Math.round(50 * tile.factor)); elide: Text.ElideRight; text: weatherRoot.cityText
                                font.family: "Segoe UI"; font.pixelSize: Math.max(10, Math.round(11 * tile.factor)); font.weight: Font.Bold
                                color: tile.fgColor
                            }
                            Text {
                                width: Math.max(1, graphTop.width - graphTopTemp.width - Math.round(50 * tile.factor)); elide: Text.ElideRight; text: weatherRoot.condText
                                font.family: "Segoe UI"; font.pixelSize: Math.max(9, Math.round(11 * tile.factor)); font.weight: Font.DemiBold
                                color: tile.fgColor
                            }
                        }
                    }
                    Temperature { id: graphTopTemp }
                }

                // Neo-brutalist inset chart card with Catmull-Rom temperature curve
                Rectangle {
                    id: graphFrame
                    anchors { top: graphTop.bottom; topMargin: 8; left: parent.left; right: parent.right; bottom: parent.bottom }
                    radius: 9
                    color: tile.paletteSet.paper
                    border.width: 2; border.color: tile.paletteSet.ink
                    clip: true

                    readonly property var pts: {
                        if (weatherRoot.hourlySlice.length >= 2) {
                            return weatherRoot.hourlySlice.map((h, i) => ({
                                temp: weatherRoot.hourTemp(h),
                                tempLabel: h.temperatureText ?? (isFinite(weatherRoot.hourTemp(h)) ? (Math.round(weatherRoot.hourTemp(h)) + "°") : "--"),
                                timeLabel: h.now ? "Now" : String(h.timeText ?? ("+" + i + "h")).replace(/:00\s*/g, "")
                            }))
                        }
                        return [
                            { temp: 22, tempLabel: "22°", timeLabel: "Now" },
                            { temp: 24, tempLabel: "24°", timeLabel: "+2h" },
                            { temp: 26, tempLabel: "26°", timeLabel: "+4h" },
                            { temp: 25, tempLabel: "25°", timeLabel: "+6h" },
                            { temp: 23, tempLabel: "23°", timeLabel: "+8h" },
                            { temp: 21, tempLabel: "21°", timeLabel: "+10h" }
                        ]
                    }

                    Canvas {
                        id: wGraphCanvas
                        anchors { fill: parent; topMargin: Math.round(18 * tile.factor); bottomMargin: Math.round(18 * tile.factor); leftMargin: 8; rightMargin: 8 }
                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            const arr = graphFrame.pts
                            if (!arr || arr.length < 2 || width < 20 || height < 14) return
                            const nums = arr.map(p => p.temp).filter(Number.isFinite)
                            const lo = nums.length ? Math.min(...nums) : 0
                            const hi = nums.length ? Math.max(...nums) : 30
                            const span = Math.max(2, hi - lo)
                            const topY = 8
                            const botY = Math.max(topY + 8, height - 8)
                            const stepX = width / Math.max(1, arr.length)
                            const coords = []
                            for (let i = 0; i < arr.length; ++i) {
                                const v = Number.isFinite(arr[i].temp) ? arr[i].temp : (lo + span / 2)
                                const norm = (v - lo) / span
                                coords.push({ x: stepX * (i + 0.5), y: botY - norm * (botY - topY) })
                            }
                            const strokeCol = String(tile.paletteSet.accent)
                            const inkCol = String(tile.paletteSet.ink)
                            const hiCol = String(tile.paletteSet.yellow)
                            // Shaded area fill
                            ctx.beginPath()
                            ctx.moveTo(coords[0].x, height)
                            ctx.lineTo(coords[0].x, coords[0].y)
                            for (let i = 0; i < coords.length - 1; ++i) {
                                const p0 = coords[Math.max(0, i - 1)]
                                const p1 = coords[i]
                                const p2 = coords[i + 1]
                                const p3 = coords[Math.min(coords.length - 1, i + 2)]
                                ctx.bezierCurveTo(
                                    p1.x + (p2.x - p0.x) * 0.18, Math.max(topY - 3, Math.min(botY + 3, p1.y + (p2.y - p0.y) * 0.18)),
                                    p2.x - (p3.x - p1.x) * 0.18, Math.max(topY - 3, Math.min(botY + 3, p2.y - (p3.y - p1.y) * 0.18)),
                                    p2.x, p2.y
                                )
                            }
                            ctx.lineTo(coords[coords.length - 1].x, height)
                            ctx.closePath()
                            const grad = ctx.createLinearGradient(0, topY, 0, height)
                            grad.addColorStop(0, Qt.alpha(tile.paletteSet.accent, 0.38))
                            grad.addColorStop(1, Qt.alpha(tile.paletteSet.accent, 0.04))
                            ctx.fillStyle = grad
                            ctx.fill()
                            // Curve stroke
                            ctx.beginPath()
                            ctx.moveTo(coords[0].x, coords[0].y)
                            for (let i = 0; i < coords.length - 1; ++i) {
                                const p0 = coords[Math.max(0, i - 1)]
                                const p1 = coords[i]
                                const p2 = coords[i + 1]
                                const p3 = coords[Math.min(coords.length - 1, i + 2)]
                                ctx.bezierCurveTo(
                                    p1.x + (p2.x - p0.x) * 0.18, Math.max(topY - 3, Math.min(botY + 3, p1.y + (p2.y - p0.y) * 0.18)),
                                    p2.x - (p3.x - p1.x) * 0.18, Math.max(topY - 3, Math.min(botY + 3, p2.y - (p3.y - p1.y) * 0.18)),
                                    p2.x, p2.y
                                )
                            }
                            ctx.strokeStyle = strokeCol
                            ctx.lineWidth = 2.5
                            ctx.lineCap = "round"
                            ctx.stroke()
                            // Nodes
                            for (let i = 0; i < coords.length; ++i) {
                                ctx.beginPath()
                                ctx.arc(coords[i].x, coords[i].y, i === 0 ? 4.5 : 3, 0, Math.PI * 2)
                                ctx.fillStyle = i === 0 ? hiCol : strokeCol
                                ctx.fill()
                                ctx.lineWidth = 1.5
                                ctx.strokeStyle = inkCol
                                ctx.stroke()
                            }
                        }
                        Connections {
                            target: tile
                            function onWeatherStyleChanged() { wGraphCanvas.requestPaint() }
                            function onPaletteSetChanged() { wGraphCanvas.requestPaint() }
                            function onWidthChanged() { wGraphCanvas.requestPaint() }
                            function onHeightChanged() { wGraphCanvas.requestPaint() }
                        }
                        Connections {
                            target: weatherRoot
                            function onHourlySliceChanged() { wGraphCanvas.requestPaint() }
                        }
                    }

                    // Top temperature labels + bottom hour labels
                    Row {
                        id: graphTopLabels
                        anchors { top: parent.top; topMargin: 3; left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8 }
                        Repeater {
                            model: graphFrame.pts
                            delegate: Text {
                                required property var modelData
                                required property int index
                                width: graphTopLabels.width / Math.max(1, graphFrame.pts.length)
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData.tempLabel
                                font.family: "Segoe UI"; font.pixelSize: Math.max(9, Math.round(10 * tile.factor))
                                font.weight: index === 0 ? Font.Black : Font.Bold
                                color: tile.paletteSet.text
                            }
                        }
                    }
                    Row {
                        id: graphBotLabels
                        anchors { bottom: parent.bottom; bottomMargin: 3; left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8 }
                        Repeater {
                            model: graphFrame.pts
                            delegate: Text {
                                required property var modelData
                                required property int index
                                width: graphBotLabels.width / Math.max(1, graphFrame.pts.length)
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData.timeLabel
                                font.family: "Segoe UI"; font.pixelSize: Math.max(8, Math.round(9 * tile.factor))
                                font.weight: index === 0 ? Font.Black : Font.Medium
                                color: index === 0 ? tile.paletteSet.text : tile.paletteSet.secondary
                            }
                        }
                    }
                }
            }

            // ---- LOOK 3: 5-DAY OUTLOOK ----
            Item {
                objectName: "desktop-weather-forecast"
                anchors.fill: parent
                visible: tile.weatherStyle === "forecast"

                Item {
                    id: fcTop
                    width: parent.width; height: Math.round(44 * tile.factor)
                    Row {
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        spacing: Math.round(8 * tile.factor)
                        Image {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.round(34 * tile.factor); height: Math.round(34 * tile.factor)
                            sourceSize: Qt.size(68, 68)
                            source: tile.weatherPicture(tile.forecast?.condition ?? "")
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text { width: Math.max(1, fcTop.width - fcTopTemp.width - Math.round(50 * tile.factor)); elide: Text.ElideRight; text: weatherRoot.cityText; font.family: "Segoe UI"; font.pixelSize: Math.max(10, Math.round(12 * tile.factor)); font.weight: Font.Black; color: tile.fgColor }
                            Text { width: Math.max(1, fcTop.width - fcTopTemp.width - Math.round(50 * tile.factor)); elide: Text.ElideRight; text: weatherRoot.condText; font.family: "Segoe UI"; font.pixelSize: Math.max(9, Math.round(10 * tile.factor)); font.weight: Font.Bold; color: tile.fgColor }
                        }
                    }
                    Temperature { id: fcTopTemp }
                }

                Rectangle {
                    id: fcCard
                    anchors { top: fcTop.bottom; topMargin: 8; left: parent.left; right: parent.right; bottom: parent.bottom }
                    radius: 9
                    color: tile.paletteSet.paper
                    border.width: 2; border.color: tile.paletteSet.ink

                    readonly property var rows: weatherRoot.daySlice.length > 0 ? weatherRoot.daySlice : [
                        { label: "Today", condition: "sunnyDay", lowText: "24°", highText: "30°", low: 24, high: 30 },
                        { label: "Thu", condition: "cloudyDay", lowText: "23°", highText: "29°", low: 23, high: 29 },
                        { label: "Fri", condition: "rainyDay", lowText: "22°", highText: "27°", low: 22, high: 27 },
                        { label: "Sat", condition: "sunnyDay", lowText: "24°", highText: "31°", low: 24, high: 31 }
                    ]
                    readonly property real wLo: {
                        const ns = rows.map(r => Number(r.low)).filter(Number.isFinite)
                        return ns.length ? Math.min(...ns) : 0
                    }
                    readonly property real wHi: {
                        const ns = rows.map(r => Number(r.high)).filter(Number.isFinite)
                        return ns.length ? Math.max(...ns) : 30
                    }

                    Column {
                        id: fcCol
                        anchors { fill: parent; margins: 8 }
                        spacing: Math.max(3, Math.round(4 * tile.factor))
                        Repeater {
                            model: fcCard.rows
                            delegate: Item {
                                id: fRow
                                required property var modelData
                                required property int index
                                readonly property real span: Math.max(1, fcCard.wHi - fcCard.wLo)
                                readonly property real sF: Number.isFinite(Number(modelData.low)) ? Math.max(0, Math.min(1, (Number(modelData.low) - fcCard.wLo) / span)) : 0
                                readonly property real eF: Number.isFinite(Number(modelData.high)) ? Math.max(sF + 0.12, Math.min(1, (Number(modelData.high) - fcCard.wLo) / span)) : 1
                                width: fcCol.width
                                height: Math.max(20, Math.floor((fcCol.height - 12) / 4))

                                Text {
                                    x: 0; width: Math.round(42 * tile.factor); anchors.verticalCenter: parent.verticalCenter
                                    text: fRow.index === 0 ? "Today"
                                        : (typeof fRow.modelData.weekday === "number"
                                            ? Qt.locale().dayName(fRow.modelData.weekday, Locale.ShortFormat)
                                            : (fRow.modelData.label || fRow.modelData.dayName || ("D+" + fRow.index)))
                                    font.family: "Segoe UI"; font.pixelSize: Math.max(9, Math.round(11 * tile.factor))
                                    font.weight: fRow.index === 0 ? Font.Black : Font.Bold
                                    color: tile.paletteSet.text
                                }
                                Image {
                                    x: Math.round(46 * tile.factor); anchors.verticalCenter: parent.verticalCenter
                                    width: Math.round(18 * tile.factor); height: Math.round(18 * tile.factor)
                                    sourceSize: Qt.size(36, 36)
                                    source: tile.weatherPicture(fRow.modelData.condition ?? "")
                                }
                                Text {
                                    x: Math.round(68 * tile.factor); width: Math.round(28 * tile.factor); anchors.verticalCenter: parent.verticalCenter
                                    horizontalAlignment: Text.AlignRight
                                    text: fRow.modelData.lowText ?? (Number.isFinite(Number(fRow.modelData.low)) ? (Math.round(Number(fRow.modelData.low)) + "°") : "--")
                                    font.family: "Segoe UI"; font.pixelSize: Math.max(9, Math.round(10 * tile.factor)); font.weight: Font.Bold
                                    color: tile.paletteSet.secondary
                                }
                                Rectangle {
                                    x: Math.round(102 * tile.factor)
                                    width: Math.max(24, parent.width - Math.round(140 * tile.factor))
                                    height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter
                                    color: tile.paletteSet.inset; border.width: 1; border.color: tile.paletteSet.ink
                                    Rectangle {
                                        x: 1 + Math.round((parent.width - 2) * fRow.sF); y: 1
                                        width: Math.max(6, Math.round((parent.width - 2) * (fRow.eF - fRow.sF)))
                                        height: parent.height - 2; radius: 2
                                        color: fRow.index === 0 ? tile.paletteSet.accent : tile.paletteSet.sky
                                    }
                                }
                                Text {
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    width: Math.round(30 * tile.factor); horizontalAlignment: Text.AlignRight
                                    text: fRow.modelData.highText ?? (Number.isFinite(Number(fRow.modelData.high)) ? (Math.round(Number(fRow.modelData.high)) + "°") : "--")
                                    font.family: "Segoe UI"; font.pixelSize: Math.max(9, Math.round(11 * tile.factor)); font.weight: Font.Black
                                    color: tile.paletteSet.text
                                }
                            }
                        }
                    }
                }
            }

            // ---- LOOK 4: MINIMAL ----
            Item {
                objectName: "desktop-weather-minimal"
                anchors.fill: parent
                visible: tile.weatherStyle === "minimal"

                Row {
                    anchors.centerIn: parent
                    spacing: Math.round(10 * tile.factor)

                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(44 * tile.factor); height: Math.round(44 * tile.factor)
                        sourceSize: Qt.size(88, 88)
                        source: tile.weatherPicture(tile.forecast?.condition ?? "")
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0
                        Text {
                            text: weatherRoot.tempText
                            font.family: "Segoe UI"; font.pixelSize: Math.max(26, Math.round(38 * tile.factor)); font.weight: Font.Black
                            color: tile.fgColor
                        }
                        Text {
                            text: weatherRoot.cityText
                            font.family: "Segoe UI"; font.pixelSize: Math.max(10, Math.round(11 * tile.factor)); font.weight: Font.Bold
                            color: tile.fgColor; opacity: 0.85
                        }
                    }
                }
            }
        }

        // Pomodoro focus timer card layout
        Item {
            anchors.fill: parent
            anchors.margins: Math.max(10, Math.round(14 * tile.factor))
            visible: tile.isPomodoro

            Item {
                id: pomoTop
                width: parent.width; height: Math.max(18, Math.round(22 * tile.factor))
                Text {
                    id: pomoHead
                    objectName: "desktop-pomo-heading"
                    anchors { left: parent.left; right: pomoDone.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: {
                        const custom = String(Model.desktopCaption(tile.spec) ?? "").trim().replace(/^'(.*)'$/, "$1")
                        return custom !== "" ? custom : (PomodoroStore.modeLabel.toUpperCase() + (PomodoroStore.running ? " · LIVE" : ""))
                    }
                    font.family: "Segoe UI"
                    font.pixelSize: Math.max(10, Math.round(12 * tile.factor))
                    font.weight: Font.Black
                    font.letterSpacing: 0.8
                    color: tile.fgColor
                }
                Text {
                    id: pomoDone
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
                anchors {
                    top: pomoTop.bottom; topMargin: 2
                    bottom: pomoBar.top; bottomMargin: Math.max(4, Math.round(6 * tile.factor))
                    left: parent.left; right: parent.right
                }
                verticalAlignment: Text.AlignVCenter
                text: PomodoroStore.displayTime
                textFormat: Text.PlainText
                font.pixelSize: Math.max(22, Math.round(44 * tile.factor))
                minimumPixelSize: 16
                font.weight: Font.Black
                fontSizeMode: Text.Fit
                elide: Text.ElideRight
                color: tile.fgColor
            }

            Rectangle {
                id: pomoBar
                anchors { left: parent.left; right: parent.right; bottom: pomoBtns.top; bottomMargin: Math.max(6, Math.round(8 * tile.factor)) }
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
                height: Math.max(24, Math.round(28 * tile.factor))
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

        // Gallery single-photo / slideshow layout (supports bordered card OR pure Frameless mode)
        Item {
            id: galleryBox
            objectName: "desktop-gallery"
            anchors.fill: parent
            anchors.margins: tile.isFrameless ? 0 : 10
            visible: tile.isGallery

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

        // Collage Book presets and custom rows or columns
        Item {
            id: collageBox
            objectName: "desktop-collage"
            anchors.fill: parent
            anchors.margins: tile.isFrameless && preset !== "scrapbook" ? 0 : 10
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
                    if (!tile.isCollage) return []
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
