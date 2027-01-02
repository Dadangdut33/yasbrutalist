pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import "../../BrutKit"
import "../../BrutSkin"
import "../components"
import "../../../widgets/Notes"
import "../../../widgets/Tasks"
import "../Model.js" as Model

// Neo-brutalist edge overlay drawer triggered by mouse hotzones, global hotkeys,
// or the bar context menu. Volume & Brightness render as compact vertical pill sliders;
// supports both floating and connected-to-bar/frame attachment modes.
Window {
    id: drawer
    ThemeReveal {}

    required property var theme
    property var display: Qt.application.screens[0]
    property string kind: "volume"
    property string edge: "right"
    property string align: "center"
    property bool pinned: false
    property bool opening: false
    property bool devicesOpen: false
    property bool ccDevicesOpen: false
    property bool ccPaletteOpen: false
    property string ccExpandedTile: ""
    property real reveal: 0
    property rect triggerRect: Qt.rect(0, 0, 0, 0)
    property int closeDelay: 280
    property int outsideCount: 0
    property var zoneOptions: ({})
    readonly property var popupOpts: Model.hotzonePopupOptions(kind, zoneOptions)

    readonly property bool isCompactOsd: kind === "volume" || kind === "brightness" || kind === "volumeBrightness"
    readonly property bool connected: Skin.popupConnected
    readonly property string cursorScript: decodeURIComponent(Qt.resolvedUrl("../scripts/cursor_watch.ps1").toString().replace("file:///", ""))
    readonly property string effectiveEdge: {
        if (edge === "top-left" || edge === "top-right") return "top"
        if (edge === "bottom-left" || edge === "bottom-right") return "bottom"
        return edge || "right"
    }
    readonly property string effectiveAlign: {
        if (edge === "top-left" || edge === "bottom-left") return "start"
        if (edge === "top-right" || edge === "bottom-right") return "end"
        return align || "center"
    }
    readonly property Look kit: Look {
        theme: drawer.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }
    readonly property var insets: Model.safeInsets(Shell.state, display?.name ?? "", Qt.application.screens[0]?.name ?? "")
    readonly property int cardWidth: kind === "volumeBrightness"
        ? (devicesOpen ? 276 : 136)
        : isCompactOsd ? (devicesOpen && kind === "volume" ? 218 : 74)
        : kind === "controlCenter" ? 392 : 368
    readonly property int cardHeight: isCompactOsd
        ? Math.max(256, osdCol.implicitHeight + 24)
        : Math.min(Math.max(180, innerCol.implicitHeight + 34),
            Math.max(260, (display?.height ?? 800) - insets.top - insets.bottom - (connected ? 12 : 48)))
    readonly property int shadowSize: connected || Skin.popupOpacity < 1 ? 0 : kit.shadow
    readonly property string backdrop: Skin.backdropMode === "none" && Skin.blurEnabled ? "blur" : Skin.backdropMode
    readonly property QtObject backdropBar: Shell.hostBar?.barWindow ?? null
    readonly property bool useNativeBackdrop: backdrop !== "none" && Skin.blurEnabled && !!backdropBar
    readonly property Backdrop nativeBackdrop: Backdrop {
        bar: drawer.useNativeBackdrop ? drawer.backdropBar : null
        item: drawer.useNativeBackdrop ? drawerSurface : null
    }
    readonly property bool hovered: bodyHover.hovered
    readonly property string heading: ({
        volume: "Volume",
        brightness: "Brightness",
        volumeBrightness: "Volume & Brightness",
        controlCenter: "Control center",
        notes: "Quick notes",
        tasks: "Quick tasks"
    })[kind] ?? "Quick panel"

    title: "Quick overlay · " + heading
    objectName: "quick-overlay-drawer"
    screen: display ?? Qt.application.screens[0]
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
        | (pinned ? 0 : Qt.WindowDoesNotAcceptFocus)
    color: "transparent"
    width: cardWidth + shadowSize
    height: cardHeight + shadowSize
    visible: false

    function place() {
        const scr = display ?? Qt.application.screens[0]
        if (!scr) return
        if (drawer.screen !== scr) drawer.screen = scr
        // Compute target size directly from cardWidth/cardHeight so expanding Volume devices or switching
        // drawer kinds NEVER places the window using stale width/height (prevents right/bottom edge clipping!).
        const w = Math.max(48, cardWidth + shadowSize)
        const h = Math.max(48, cardHeight + shadowSize)
        const pad = connected ? 0 : 12
        const minX = scr.virtualX + insets.left + pad
        const maxX = Math.max(minX, scr.virtualX + scr.width - w - insets.right - pad)
        const minY = scr.virtualY + insets.top + pad
        const maxY = Math.max(minY, scr.virtualY + scr.height - h - insets.bottom - pad)
        let tx = Math.round((minX + maxX) / 2)
        let ty = Math.round((minY + maxY) / 2)
        if (effectiveEdge === "left") {
            tx = minX
            ty = triggerRect.height > 0
                ? Math.round(triggerRect.y + (triggerRect.height - h) / 2)
                : (effectiveAlign === "start" ? minY : effectiveAlign === "end" ? maxY : Math.round((minY + maxY) / 2))
        } else if (effectiveEdge === "right") {
            tx = maxX
            ty = triggerRect.height > 0
                ? Math.round(triggerRect.y + (triggerRect.height - h) / 2)
                : (effectiveAlign === "start" ? minY : effectiveAlign === "end" ? maxY : Math.round((minY + maxY) / 2))
        } else if (effectiveEdge === "top") {
            ty = minY
            tx = triggerRect.width > 0
                ? Math.round(triggerRect.x + (triggerRect.width - w) / 2)
                : (effectiveAlign === "start" ? minX : effectiveAlign === "end" ? maxX : Math.round((minX + maxX) / 2))
        } else if (effectiveEdge === "bottom") {
            ty = maxY
            tx = triggerRect.width > 0
                ? Math.round(triggerRect.x + (triggerRect.width - w) / 2)
                : (effectiveAlign === "start" ? minX : effectiveAlign === "end" ? maxX : Math.round((minX + maxX) / 2))
        }
        x = Math.round(Math.max(minX, Math.min(tx, maxX)))
        y = Math.round(Math.max(minY, Math.min(ty, maxY)))
    }

    function openDrawer(newKind, targetScreen, newEdge, newAlign, shouldPin, trigRect, customCloseDelay, options) {
        closeTimer.stop()
        graceTimer.stop()
        outsideCount = 0
        kind = newKind || "volume"
        zoneOptions = (options && typeof options === "object") ? options : ({})
        devicesOpen = false
        ccDevicesOpen = false
        ccPaletteOpen = false
        if (kind === "tasks") {
            const df = popupOpts.defaultFilter || "all"
            taskFilter = df === "active" ? 1 : df === "done" ? 2 : 0
        }
        if (targetScreen) display = targetScreen
        edge = newEdge || "right"
        align = newAlign || "center"
        triggerRect = trigRect ?? Qt.rect(0, 0, 0, 0)
        closeDelay = customCloseDelay ?? 280
        pinned = !!shouldPin
        opening = true
        place()
        show()
        raise()
        Qt.callLater(place)
        if (pinned) {
            stopCursorWatch()
            requestActivate()
        } else {
            startCursorWatch()
            graceTimer.restart()
        }
        if (Motion.ms(150) <= 0) reveal = 1
        else revealAnim.restart()
        openGuard.restart()
    }

    function pinForInput() {
        if (!pinned) {
            pinned = true
            stopCursorWatch()
            closeTimer.stop()
            graceTimer.stop()
            requestActivate()
        }
    }

    function closeDrawer() {
        closeTimer.stop()
        graceTimer.stop()
        stopCursorWatch()
        hide()
        reveal = 0
        pinned = false
        devicesOpen = false
        ccDevicesOpen = false
        ccPaletteOpen = false
    }

    function maybeRelease() {
        if (!pinned && visible && !hovered && !Shell.hotzoneHovered)
            closeTimer.restart()
    }

    function pointInRect(px, py, r, pad) {
        if (!r || r.width <= 0 || r.height <= 0) return false
        return px >= r.x - pad && px <= r.x + r.width + pad
            && py >= r.y - pad && py <= r.y + r.height + pad
    }

    function handleCursorPoint(line) {
        if (!visible || pinned) { stopCursorWatch(); return }
        const parts = String(line || "").trim().split(/\s+/)
        if (parts.length < 2) return
        const px = Number(parts[0])
        const py = Number(parts[1])
        if (Number.isNaN(px) || Number.isNaN(py)) return
        const overDrawer = pointInRect(px, py, Qt.rect(drawer.x, drawer.y, drawer.width, drawer.height), 18)
        const overTrig = pointInRect(px, py, drawer.triggerRect, 14)
        let overBridge = false
        if (drawer.triggerRect.width > 0 && drawer.triggerRect.height > 0) {
            const bx1 = Math.min(drawer.x, drawer.triggerRect.x) - 10
            const by1 = Math.min(drawer.y, drawer.triggerRect.y) - 10
            const bx2 = Math.max(drawer.x + drawer.width, drawer.triggerRect.x + drawer.triggerRect.width) + 10
            const by2 = Math.max(drawer.y + drawer.height, drawer.triggerRect.y + drawer.triggerRect.height) + 10
            if (effectiveEdge === "top" || effectiveEdge === "bottom")
                overBridge = px >= Math.min(drawer.x, drawer.triggerRect.x) && px <= Math.max(drawer.x + drawer.width, drawer.triggerRect.x + drawer.triggerRect.width) && py >= by1 && py <= by2
            else
                overBridge = py >= Math.min(drawer.y, drawer.triggerRect.y) && py <= Math.max(drawer.y + drawer.height, drawer.triggerRect.y + drawer.triggerRect.height) && px >= bx1 && px <= bx2
        }
        if (overDrawer || overTrig || overBridge) {
            outsideCount = 0
            closeTimer.stop()
        } else {
            outsideCount += 1
            if (outsideCount >= 3) {
                Shell.clearAllHotzoneHovers()
                closeDrawer()
            }
        }
    }

    function startCursorWatch() {
        if (cursorWatch.running) return
        cursorWatch.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", cursorScript
        ]
        if (typeof cursorWatch.run === "function") cursorWatch.run()
        else if (typeof cursorWatch.start === "function") cursorWatch.start()
    }

    function stopCursorWatch() {
        if (cursorWatch.running && typeof cursorWatch.kill === "function")
            cursorWatch.kill()
    }

    Process {
        id: cursorWatch
        format: "lines"
        timeout: 0
        onReceived: line => drawer.handleCursorPoint(line)
    }

    Component.onDestruction: stopCursorWatch()

    onCardHeightChanged: if (visible) { place(); Qt.callLater(place) }
    onCardWidthChanged: if (visible) { place(); Qt.callLater(place) }
    onDevicesOpenChanged: if (visible) { place(); Qt.callLater(place) }
    onWidthChanged: if (visible) place()
    onHeightChanged: if (visible) place()
    onActiveChanged: {
        if (!active && pinned && visible && !opening) {
            Qt.callLater(() => {
                if (drawer.visible && drawer.pinned && !drawer.active && !drawer.opening)
                    drawer.closeDrawer()
            })
        }
    }

    Connections {
        target: Shell
        function onHotzoneHoveredChanged() {
            if (!Shell.hotzoneHovered) drawer.maybeRelease()
            else closeTimer.stop()
        }
    }

    Timer { id: openGuard; interval: 180; onTriggered: drawer.opening = false }
    Timer {
        id: graceTimer
        interval: 950
        onTriggered: {
            if (!drawer.pinned && drawer.visible && !drawer.hovered && !Shell.hotzoneHovered)
                drawer.closeDrawer()
        }
    }
    Timer {
        id: closeTimer
        interval: Math.max(100, drawer.closeDelay)
        onTriggered: {
            if (!drawer.pinned && !drawer.hovered && !Shell.hotzoneHovered)
                drawer.closeDrawer()
        }
    }

    NumberAnimation {
        id: revealAnim
        target: drawer; property: "reveal"
        from: 0; to: 1; duration: Motion.popupMs(195); easing.type: Easing.OutCubic
    }

    Shortcut {
        sequence: "Escape"
        enabled: drawer.visible
        onActivated: drawer.closeDrawer()
    }

    AudioOutput { id: audio }
    AudioInput { id: mic }
    DisplayBrightness { id: brightness; window: drawer; pollInterval: 0 }

    function setVolumeWithFeedback(v) {
        if (!audio.available) return
        const next = Math.max(0, Math.min(100, Math.round(v)))
        const changed = next !== audio.volume
        Shell.suppressOsd("volume", 900)
        audio.setVolume(next)
        if (changed) Shell.playOsdFeedbackSound("volume", next)
    }

    function toggleMuteWithFeedback() {
        if (!audio.available) return
        const nextMuted = !audio.muted
        Shell.suppressOsd("volume", 900)
        audio.toggleMute()
        Shell.playOsdFeedbackSound("volume", nextMuted ? 0 : audio.volume)
    }

    function setBrightnessWithFeedback(v) {
        if (!brightness.available) return
        const next = Math.max(0, Math.min(100, Math.round(v)))
        const changed = next !== brightness.brightness
        Shell.suppressOsd("brightness", 1500)
        brightness.setBrightness(next)
        if (changed) Shell.playOsdFeedbackSound("brightness", next)
    }
    WifiNetworks { id: wifi; watching: drawer.visible && drawer.kind === "controlCenter" }
    NetworkConnections { id: net }
    BluetoothMonitor { id: bt; watching: drawer.visible && drawer.kind === "controlCenter" }
    DoNotDisturb { id: dnd }
    NowPlaying {
        id: ccPlayer
        positionInterval: drawer.visible && drawer.kind === "controlCenter" ? 1000 : 0
    }
    WeatherForecast { id: weather; locationId: "weather"; units: "metric"; hideDecimal: true }

    readonly property var ccTiles: Array.isArray(popupOpts.tiles) ? popupOpts.tiles : Model.hotzoneDefaultControlCenterTiles
    readonly property var ccTileRows: {
        const rows = []
        const list = ccTiles ?? []
        for (let i = 0; i < list.length; i += 2) rows.push(list.slice(i, i + 2))
        return rows
    }
    readonly property bool ccHasMedia: ccPlayer.available && !!(ccPlayer.title || ccPlayer.artist || ccPlayer.playing)

    function ccTileMeta(key) {
        switch (key) {
        case "Wi-Fi": return { glyph: "\ue701", sub: wifi.available ? (wifi.enabled ? (net.primary.ssid || "On") : "Off") : "Settings", active: wifi.enabled, enabled: true }
        case "Bluetooth": return { glyph: "\ue702", sub: bt.busy ? "Working…" : (bt.radioOn ? "On" : "Off"), active: bt.radioOn, enabled: true }
        case "Microphone": return { glyph: "\ue720", sub: !mic.available ? "No input" : (mic.muted ? "Muted" : "Live"), active: mic.available && !mic.muted, enabled: mic.available }
        case "Do not disturb": return { glyph: "\ue708", sub: dnd.available ? (dnd.active ? "On" : "Off") : "Unavailable", active: dnd.active, enabled: dnd.available }
        case "Palette": return { glyph: "\ue790", sub: Skin.current.name, active: drawer.ccPaletteOpen, enabled: true }
        case "Screenshot": return { glyph: "\ue722", sub: "Capture screen", active: false, enabled: true }
        case "Wallpapers": return { glyph: "\ue91b", sub: "Gallery", active: false, enabled: true }
        case "Network": return { glyph: "\ue774", sub: net.primary.name || "Connections", active: net.primary.connectivity === "internet", enabled: true }
        case "Display": return { glyph: "\ue7f4", sub: Shell.systemQuick.displayModeLabel(), active: drawer.ccExpandedTile === "Display", enabled: true }
        case "Accessibility": return { glyph: "\ue776", sub: Shell.systemQuick.activeAccessibilityCount() > 0 ? (Shell.systemQuick.activeAccessibilityCount() + " active") : "Windows Accessibility tools", active: drawer.ccExpandedTile === "Accessibility" || Shell.systemQuick.activeAccessibilityCount() > 0, enabled: true }
        case "Airplane mode": return { glyph: "\ue709", sub: (Shell.systemQuick.airplaneActive || Shell.systemQuick.airplaneOs) ? "On" : "Off", active: Shell.systemQuick.airplaneActive || Shell.systemQuick.airplaneOs, enabled: true }
        default: return { glyph: "\ue9e9", sub: "", active: false, enabled: true }
        }
    }

    function toggleCcExpand(key) {
        drawer.ccPaletteOpen = false
        drawer.ccExpandedTile = drawer.ccExpandedTile === key ? "" : key
    }

    function runCcTile(key) {
        switch (key) {
        case "Wi-Fi":
            if (wifi.available) wifi.setEnabled(!wifi.enabled)
            else { closeDrawer(); Qt.openUrlExternally("ms-settings:network-wifi") }
            break
        case "Bluetooth": bt.setRadio(!bt.radioOn); break
        case "Microphone": mic.toggleMute(); break
        case "Do not disturb": dnd.toggle("priority"); break
        case "Palette": drawer.ccExpandedTile = ""; drawer.ccPaletteOpen = !drawer.ccPaletteOpen; break
        case "Screenshot":
            closeDrawer()
            if (Shell.hostBar?.context && typeof Shell.hostBar.context.screenshot === "function")
                Shell.hostBar.context.screenshot()
            else Qt.openUrlExternally("ms-screenclip:")
            break
        case "Wallpapers":
            closeDrawer()
            Shell.openWallpaperPicker(drawer.display?.name ?? "", drawer.effectiveEdge)
            break
        case "Network": closeDrawer(); Qt.openUrlExternally("ms-settings:network-status"); break
        case "Display": toggleCcExpand("Display"); break
        case "Accessibility": toggleCcExpand("Accessibility"); break
        case "Airplane mode": Shell.systemQuick.toggleAirplane(wifi, bt); break
        }
    }

    TextEdit { id: clipHelper; visible: false }
    property int taskFilter: 0
    readonly property var filteredTasks: TasksStore.tasks.filter(t => taskFilter === 0 || !!t.done === (taskFilter === 2))
    readonly property bool showPomodoro: {
        const sn = drawer.display?.name ?? ""
        const primary = Qt.application.screens[0]?.name ?? ""
        const bars = Shell.bars.filter(b => b.screen === "**" || b.screen === sn || (b.screen === "primary" && (!primary || sn === primary)))
        const taskBar = bars.find(b => [...(b.left ?? []), ...(b.center ?? []), ...(b.right ?? [])].includes("Tasks")) ?? bars[0]
        return !!taskBar?.settings?.Tasks?.showPomodoro
    }
    property int newTaskPriority: 0

    // Compact tall vertical pill slider (yasbelestia-inspired, neo-brutalist finish)
    component VerticalPillSlider: Column {
        id: vp
        required property int value
        required property string glyph
        required property color fillColor
        property bool available: true
        property bool dimmed: false
        property int scrollStep: 4
        property bool invertWheel: false
        readonly property color activeFill: !available || dimmed ? drawer.kit.tertiary : fillColor
        signal moved(int next)
        signal iconClicked()
        spacing: 8
        width: 46

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: vp.available ? (vp.value + "%") : "N/A"
            font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
            color: drawer.kit.text
        }

        Rectangle {
            id: track
            width: 44; height: 186
            anchors.horizontalCenter: parent.horizontalCenter
            radius: 14
            color: drawer.kit.inset
            border.width: 2; border.color: drawer.kit.ink
            clip: true

            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 2 }
                height: vp.available ? Math.max(36, Math.round((parent.height - 4) * Math.max(0, Math.min(100, vp.value)) / 100)) : 36
                radius: 11
                color: vp.activeFill
                Behavior on height {
                    enabled: !dragArea.pressed
                    NumberAnimation { duration: Motion.ms(110); easing.type: Easing.OutCubic }
                }
            }

            MouseArea {
                id: dragArea
                anchors.fill: parent
                enabled: vp.available
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                function applyY(py) {
                    const ratio = Math.max(0, Math.min(1, 1 - py / height))
                    vp.moved(Math.round(ratio * 100))
                }
                onPressed: mouse => applyY(mouse.y)
                onPositionChanged: mouse => { if (pressed) applyY(mouse.y) }
                onWheel: wheel => {
                    const delta = wheel.angleDelta.y || wheel.angleDelta.x
                    if (delta !== 0) {
                        const step = ((delta > 0) !== vp.invertWheel) ? vp.scrollStep : -vp.scrollStep
                        vp.moved(Math.max(0, Math.min(100, vp.value + step)))
                    }
                }
            }

            Rectangle {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 }
                width: 30; height: 30; radius: 9
                color: iconHover.hovered ? Qt.alpha(drawer.kit.paper, 0.35) : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: vp.glyph
                    font.family: drawer.kit.iconFont.family; font.pixelSize: 16
                    color: Skin.readable(vp.activeFill, drawer.kit.onFill)
                }
                HoverHandler { id: iconHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: vp.iconClicked() }
            }
        }
    }

    Item {
        id: frame
        width: drawer.cardWidth + drawer.shadowSize
        height: drawer.cardHeight + drawer.shadowSize
        opacity: drawer.reveal
        scale: Motion.zoom(drawer.reveal)
        transform: Translate {
            x: drawer.effectiveEdge === "left" ? -Motion.slide(drawer.reveal) : drawer.effectiveEdge === "right" ? Motion.slide(drawer.reveal) : 0
            y: drawer.effectiveEdge === "top" ? -Motion.slide(drawer.reveal) : drawer.effectiveEdge === "bottom" ? Motion.slide(drawer.reveal) : 0
        }


        HoverHandler {
            id: bodyHover
            onHoveredChanged: {
                if (hovered) { closeTimer.stop(); graceTimer.stop(); drawer.outsideCount = 0 }
                else drawer.maybeRelease()
            }
        }

        // Offset shadow (floating mode only)
        Rectangle {
            visible: drawer.shadowSize > 0
            x: drawer.kit.shadow; y: drawer.kit.shadow
            width: drawer.cardWidth; height: drawer.cardHeight
            radius: drawer.isCompactOsd ? 18 : 14
            color: drawer.kit.slab
            border.width: 2; border.color: drawer.kit.ink
        }

        // Main surface (flattens corners touching the bar/frame when connected)
        Rectangle {
            id: drawerSurface
            width: drawer.cardWidth; height: drawer.cardHeight
            readonly property real baseR: drawer.isCompactOsd ? 18 : 14
            radius: baseR
            topLeftRadius: drawer.connected && (drawer.effectiveEdge === "top" || drawer.effectiveEdge === "left") ? 0 : baseR
            topRightRadius: drawer.connected && (drawer.effectiveEdge === "top" || drawer.effectiveEdge === "right") ? 0 : baseR
            bottomLeftRadius: drawer.connected && (drawer.effectiveEdge === "bottom" || drawer.effectiveEdge === "left") ? 0 : baseR
            bottomRightRadius: drawer.connected && (drawer.effectiveEdge === "bottom" || drawer.effectiveEdge === "right") ? 0 : baseR
            color: Qt.alpha(drawer.kit.paper, Skin.popupOpacity)
            border.width: 2; border.color: drawer.kit.ink

            // COMPACT VERTICAL OSD (Volume or Brightness)
            Column {
                id: osdCol
                visible: drawer.isCompactOsd
                x: 14; y: 12
                width: parent.width - 28
                spacing: 10

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10

                    VerticalPillSlider {
                        visible: drawer.kind === "volume" || drawer.kind === "volumeBrightness"
                        objectName: "drawer-vol-slider"
                        value: audio.volume
                        glyph: audio.muted ? "\ue74f" : "\ue767"
                        fillColor: drawer.kit.accent
                        available: audio.available
                        dimmed: audio.muted
                        scrollStep: drawer.popupOpts.volumeStep ?? 4
                        invertWheel: !!drawer.popupOpts.invertWheel
                        onMoved: v => drawer.setVolumeWithFeedback(v)
                        onIconClicked: drawer.toggleMuteWithFeedback()
                    }

                    VerticalPillSlider {
                        visible: drawer.kind === "brightness" || drawer.kind === "volumeBrightness"
                        objectName: "drawer-bri-slider"
                        value: Math.max(0, brightness.brightness)
                        glyph: "\ue706"
                        fillColor: drawer.kit.yellow
                        available: brightness.available
                        scrollStep: drawer.popupOpts.brightnessStep ?? 4
                        invertWheel: !!drawer.popupOpts.invertWheel
                        onMoved: v => drawer.setBrightnessWithFeedback(v)
                        onIconClicked: Qt.openUrlExternally("ms-settings:display")
                    }

                    // Optional expandable device selector beside the vertical pill(s)
                    Column {
                        visible: (drawer.kind === "volume" || drawer.kind === "volumeBrightness") && drawer.popupOpts.showDevices !== false && drawer.devicesOpen
                        width: 132
                        spacing: 6
                        Text { text: "Output"; font: drawer.kit.smallFont; color: drawer.kit.secondary }
                        Repeater {
                            model: audio.devices.slice(0, 5)
                            delegate: Raised {
                                required property var modelData
                                look: drawer.kit
                                width: 128; height: 30
                                label: modelData.name ?? ""
                                fill: modelData.current ? drawer.kit.green : drawer.kit.face
                                onClicked: audio.setDevice(modelData.id)
                            }
                        }
                    }
                }

                Raised {
                    visible: (drawer.kind === "volume" || drawer.kind === "volumeBrightness") && drawer.popupOpts.showDevices !== false && audio.devices.length > 0
                    objectName: "drawer-vol-devices"
                    anchors.horizontalCenter: parent.horizontalCenter
                    look: drawer.kit
                    width: drawer.kind === "volumeBrightness" ? 102 : 44; height: 24
                    glyph: drawer.devicesOpen ? "\ue76b" : "\ue7f5"
                    label: drawer.kind === "volumeBrightness" ? "Devices" : ""
                    fill: drawer.devicesOpen ? drawer.kit.yellow : drawer.kit.face
                    Accessible.name: "Audio output devices"
                    onClicked: { drawer.pinForInput(); drawer.devicesOpen = !drawer.devicesOpen }
                }
            }

            // RICH PANELS (Control Center, Notes, Tasks)
            Column {
                id: innerCol
                visible: !drawer.isCompactOsd
                x: 16; y: 14
                width: parent.width - 32
                spacing: 12

                // Drawer header
                Item {
                    width: parent.width
                    height: 30
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Rectangle {
                            width: 26; height: 26; radius: 7
                            color: drawer.kind === "notes" ? drawer.kit.yellow
                                : drawer.kind === "tasks" ? drawer.kit.teal : drawer.kit.green
                            border.width: 2; border.color: drawer.kit.ink
                            Text {
                                anchors.centerIn: parent
                                font.family: drawer.kit.iconFont.family; font.pixelSize: 13
                                color: Skin.readable(parent.color, drawer.kit.onFill)
                                text: ({ controlCenter: "\ue9e9", notes: "\ue70b", tasks: "\ue73a" })[drawer.kind] ?? "\ue9e9"
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: drawer.heading
                            font: drawer.kit.titleFont
                            color: drawer.kit.text
                        }
                    }
                    Row {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        Raised {
                            objectName: "drawer-cc-power"
                            visible: drawer.kind === "controlCenter" && drawer.popupOpts.showPower !== false
                            look: drawer.kit
                            width: 30; height: 28
                            glyph: "\ue7e8"
                            fill: drawer.kit.coral
                            Accessible.name: "Power menu"
                            onClicked: {
                                drawer.closeDrawer()
                                Shell.openPowerMenu({ screenName: drawer.display?.name })
                            }
                        }
                        Raised {
                            objectName: "drawer-cc-settings"
                            visible: drawer.kind === "controlCenter"
                            look: drawer.kit
                            width: 30; height: 28
                            glyph: "\ue713"
                            Accessible.name: "Shell settings"
                            onClicked: {
                                drawer.closeDrawer()
                                Shell.openSettingsPage(0)
                            }
                        }
                        Raised {
                            objectName: "drawer-pin"
                            visible: drawer.kind !== "controlCenter"
                            look: drawer.kit
                            width: 30; height: 28
                            glyph: "\ue718"
                            fill: drawer.pinned ? drawer.kit.yellow : drawer.kit.face
                            Accessible.name: drawer.pinned ? "Unpin drawer" : "Pin drawer"
                            onClicked: {
                                drawer.pinned = !drawer.pinned
                                if (drawer.pinned) drawer.requestActivate()
                            }
                        }
                        Raised {
                            objectName: "drawer-close"
                            look: drawer.kit
                            width: 30; height: 28
                            glyph: "\ue711"
                            Accessible.name: "Close drawer"
                            onClicked: drawer.closeDrawer()
                        }
                    }
                }

                // COMPACT CONTROL CENTER PANEL (mirrors Control Center bar widget with per-hotzone customization)
                Column {
                    visible: drawer.kind === "controlCenter"
                    width: parent.width
                    spacing: 10

                    Column {
                        visible: drawer.popupOpts.showVolume !== false
                        width: parent.width
                        spacing: 0

                        Row {
                            objectName: "drawer-cc-volume-row"
                            width: parent.width; spacing: 8
                            Raised {
                                look: drawer.kit; width: 34; height: 30
                                glyph: audio.muted ? "\ue74f" : "\ue767"
                                onClicked: drawer.toggleMuteWithFeedback()
                            }
                            Item {
                                width: parent.width - (audio.devices.length > 0 ? 128 : 92); height: 30
                                BrutSlider {
                                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                                    look: drawer.kit
                                    from: 0; to: 100; stepSize: 1; value: audio.volume
                                    onMoved: drawer.setVolumeWithFeedback(Math.round(value))
                                }
                                WheelHandler {
                                    onWheel: wheel => {
                                        const d = wheel.angleDelta.y || wheel.angleDelta.x
                                        if (d === 0) return
                                        const s = drawer.popupOpts.volumeStep ?? 4
                                        const step = ((d > 0) !== !!drawer.popupOpts.invertWheel) ? s : -s
                                        drawer.setVolumeWithFeedback(audio.volume + step)
                                    }
                                }
                            }
                            Text {
                                width: 40; anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: Text.AlignRight
                                text: audio.volume + "%"; font: drawer.kit.strongFont; color: drawer.kit.text
                            }
                            Raised {
                                objectName: "drawer-cc-devices-btn"
                                visible: audio.devices.length > 0
                                look: drawer.kit; width: 30; height: 30
                                glyph: drawer.ccDevicesOpen ? "\ue70e" : "\ue76c"
                                fill: drawer.ccDevicesOpen ? drawer.kit.yellow : drawer.kit.face
                                Accessible.name: "Audio output devices"
                                onClicked: drawer.ccDevicesOpen = !drawer.ccDevicesOpen
                            }
                        }

                        Item {
                            id: ccDevWrap
                            readonly property bool isOpen: drawer.popupOpts.showVolume !== false && drawer.ccDevicesOpen && audio.devices.length > 0
                            width: parent.width
                            height: isOpen ? (ccDevBox.implicitHeight + 8) : 0
                            opacity: isOpen ? 1.0 : 0.0
                            visible: isOpen || height > 0.5
                            clip: true
                            Behavior on height { NumberAnimation { duration: Motion.ms(210); easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: Motion.ms(160); easing.type: Easing.OutCubic } }

                            Rectangle {
                                id: ccDevBox
                                y: 8
                                width: parent.width
                                implicitHeight: ccDevCol.implicitHeight + 14
                                height: implicitHeight
                                radius: 9
                                color: drawer.kit.inset
                                border.width: 2; border.color: drawer.kit.ink
                                Column {
                                    id: ccDevCol
                                    x: 8; y: 7; width: parent.width - 16; spacing: 5
                                    Text { text: "Output devices"; font: drawer.kit.smallFont; color: drawer.kit.secondary }
                                    Repeater {
                                        model: ccDevWrap.visible ? audio.devices.slice(0, 5) : []
                                        delegate: Raised {
                                            required property var modelData
                                            look: drawer.kit; width: parent.width - 3; height: 28
                                            label: (modelData.current ? "✓  " : "") + (modelData.name ?? "")
                                            fill: modelData.current ? drawer.kit.green : drawer.kit.face
                                            onClicked: { audio.setDevice(modelData.id); drawer.ccDevicesOpen = false }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Row {
                        objectName: "drawer-cc-brightness-row"
                        visible: brightness.available && drawer.popupOpts.showBrightness !== false
                        width: parent.width; spacing: 8
                        Raised {
                            look: drawer.kit; width: 34; height: 30
                            glyph: "\ue706"
                            onClicked: Qt.openUrlExternally("ms-settings:display")
                        }
                        Item {
                            width: parent.width - 92; height: 30
                            BrutSlider {
                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                                look: drawer.kit
                                from: 0; to: 100; stepSize: 1; value: Math.max(0, brightness.brightness)
                                onMoved: drawer.setBrightnessWithFeedback(Math.round(value))
                            }
                            WheelHandler {
                                onWheel: wheel => {
                                    const d = wheel.angleDelta.y || wheel.angleDelta.x
                                    if (d === 0) return
                                    const s = drawer.popupOpts.brightnessStep ?? 4
                                    const step = ((d > 0) !== !!drawer.popupOpts.invertWheel) ? s : -s
                                    drawer.setBrightnessWithFeedback(brightness.brightness + step)
                                }
                            }
                        }
                        Text {
                            width: 42; anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            text: brightness.brightness + "%"; font: drawer.kit.strongFont; color: drawer.kit.text
                        }
                    }

                    // Row-based quick tiles so collapsible drawers expand directly underneath the clicked tile's row
                    Column {
                        id: drawerTileCol
                        objectName: "drawer-cc-tiles"
                        visible: drawer.popupOpts.showTiles !== false && drawer.ccTiles.length > 0
                        width: parent.width
                        spacing: 8

                        Repeater {
                            model: drawer.ccTileRows
                            delegate: Column {
                                id: dTileRowBox
                                required property var modelData
                                width: drawerTileCol.width
                                spacing: 0

                                Row {
                                    width: parent.width
                                    spacing: 8
                                    Repeater {
                                        model: dTileRowBox.modelData
                                        delegate: AbstractButton {
                                            id: ccTile
                                            required property string modelData
                                            readonly property var meta: drawer.ccTileMeta(modelData)
                                            readonly property color bg: meta.active ? drawer.kit.green : (hovered ? drawer.kit.highlight : drawer.kit.face)
                                            readonly property color fg: meta.active ? Skin.readable(drawer.kit.green, drawer.kit.onFill) : drawer.kit.text
                                            objectName: "drawer-cc-tile-" + modelData
                                            width: Math.floor((dTileRowBox.width - 8) / 2); height: 50; padding: 0
                                            enabled: meta.enabled
                                            opacity: enabled ? 1 : 0.55
                                            Accessible.name: modelData + " " + meta.sub
                                            onClicked: drawer.runCcTile(modelData)
                                            background: Rectangle {
                                                radius: 9
                                                color: ccTile.bg
                                                border.width: ccTile.hovered || ccTile.activeFocus ? 3 : 2
                                                border.color: drawer.kit.ink
                                            }
                                            contentItem: Item {
                                                readonly property bool expandable: ccTile.modelData === "Wi-Fi" || ccTile.modelData === "Bluetooth" || ccTile.modelData === "Display" || ccTile.modelData === "Accessibility"
                                                readonly property bool isExpanded: drawer.ccExpandedTile === ccTile.modelData
                                                Row {
                                                    anchors { fill: parent; leftMargin: 10; rightMargin: parent.expandable ? 30 : 8 }
                                                    spacing: 8
                                                    Text {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        text: ccTile.meta.glyph
                                                        font.family: drawer.kit.iconFont.family; font.pixelSize: 16
                                                        color: ccTile.fg
                                                    }
                                                    Column {
                                                        width: parent.width - 28
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        Text {
                                                            width: parent.width; elide: Text.ElideRight
                                                            text: ccTile.modelData; font: drawer.kit.strongFont; color: ccTile.fg
                                                        }
                                                        Text {
                                                            width: parent.width; elide: Text.ElideRight
                                                            text: ccTile.meta.sub; font: drawer.kit.smallFont
                                                            color: ccTile.meta.active ? Qt.alpha(ccTile.fg, 0.86) : drawer.kit.secondary
                                                        }
                                                    }
                                                }
                                                Rectangle {
                                                    objectName: "drawer-cc-expand-" + ccTile.modelData
                                                    visible: parent.expandable
                                                    anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                                                    width: 22; height: 30; radius: 6
                                                    color: parent.isExpanded ? drawer.kit.yellow : (dExpArea.containsMouse ? Qt.alpha(drawer.kit.ink, 0.14) : "transparent")
                                                    border.width: parent.isExpanded ? 1.5 : 0; border.color: drawer.kit.ink
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: parent.parent.isExpanded ? "\ue70e" : "\ue76c"
                                                        font.family: drawer.kit.iconFont.family; font.pixelSize: 10
                                                        color: parent.parent.isExpanded ? Skin.readable(drawer.kit.yellow, drawer.kit.onFill) : ccTile.fg
                                                    }
                                                    MouseArea {
                                                        id: dExpArea
                                                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                        onClicked: drawer.toggleCcExpand(ccTile.modelData)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                QuickTileExpansion {
                                    id: dRowDrawerWrap
                                    width: parent.width
                                    kit: drawer.kit
                                    keys: dTileRowBox.modelData
                                    selected: drawer.ccPaletteOpen ? "Palette" : drawer.ccExpandedTile
                                    gap: 8
                                    networks: wifi
                                    bluetooth: bt
                                    prefix: "drawer-cc"
                                    onCloseRequested: drawer.ccExpandedTile = ""
                                    onOpenExternal: url => { drawer.closeDrawer(); Qt.openUrlExternally(url) }
                                    palettePicker: Component {
                                        Rectangle {
                                            width: dRowDrawerWrap.width
                                            implicitHeight: ccPalCol.implicitHeight + 16
                                            height: implicitHeight
                                            radius: 9
                                            color: drawer.kit.inset
                                            border.width: 2; border.color: drawer.kit.ink
                                            Column {
                                                id: ccPalCol
                                                x: 8; y: 8; width: parent.width - 16; spacing: 6
                                                Item {
                                                    width: parent.width; height: 22
                                                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Palette · " + Skin.current.name; font: drawer.kit.strongFont; color: drawer.kit.text }
                                                    Raised { anchors { right: parent.right; verticalCenter: parent.verticalCenter } look: drawer.kit; height: 22; label: "Done"; onClicked: drawer.ccPaletteOpen = false }
                                                }
                                                Flow {
                                                    width: parent.width; spacing: 6
                                                    Repeater {
                                                        model: Skin.themes
                                                        delegate: Raised {
                                                            required property var modelData
                                                            look: drawer.kit; height: 26
                                                            label: modelData.name
                                                            fill: Skin.current.id === modelData.id ? drawer.kit.yellow : drawer.kit.paper
                                                            onClicked: Skin.select(modelData.id)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: ccWeatherCard
                        objectName: "drawer-cc-weather"
                        visible: drawer.popupOpts.showWeather !== false
                        readonly property color weatherFill: Skin.isDark ? Qt.tint(drawer.kit.face, Qt.alpha(drawer.kit.accent, 0.16)) : drawer.kit.sky
                        readonly property color weatherFg: Skin.readable(weatherFill, drawer.kit.onFill)
                        width: parent.width; height: 48; radius: 8
                        color: weatherFill; border.width: 2; border.color: drawer.kit.ink
                        Row {
                            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                            spacing: 10
                            Text {
                                objectName: "drawer-cc-weather-temp"
                                anchors.verticalCenter: parent.verticalCenter
                                text: weather.ready ? (weather.values.temp ?? "--") : "--"
                                font.family: "Segoe UI"; font.pixelSize: 22; font.weight: Font.Black
                                color: ccWeatherCard.weatherFg
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    objectName: "drawer-cc-weather-loc"
                                    text: weather.hasLocation ? (weather.location.name || "Weather") : "Weather"
                                    font: drawer.kit.strongFont; color: ccWeatherCard.weatherFg
                                }
                                Text {
                                    text: weather.ready ? (weather.values.condition_text ?? "") : "Set location in Weather widget"
                                    font: drawer.kit.smallFont; color: Qt.alpha(ccWeatherCard.weatherFg, 0.86)
                                }
                            }
                        }
                    }

                    // Compact Now Playing bar matching Control Center widget
                    Rectangle {
                        id: ccMediaRow
                        objectName: "drawer-cc-media"
                        visible: drawer.popupOpts.showMedia !== false && drawer.ccHasMedia
                        readonly property color mediaBg: Skin.isDark ? drawer.kit.face : drawer.kit.pink
                        readonly property color mediaFg: Skin.readable(mediaBg, drawer.kit.onFill)
                        width: parent.width; height: 58; radius: 9
                        color: mediaBg; border.width: 2; border.color: drawer.kit.ink

                        Rectangle {
                            x: 8; anchors.verticalCenter: parent.verticalCenter
                            width: 42; height: 42; radius: 7
                            color: drawer.kit.inset; border.width: 2; border.color: drawer.kit.ink; clip: true
                            Image {
                                anchors.fill: parent; cache: false; asynchronous: false
                                source: drawer.ccHasMedia ? ccPlayer.thumbnail : ""
                                fillMode: Image.PreserveAspectCrop
                                Text {
                                    visible: parent.status !== Image.Ready; anchors.centerIn: parent
                                    text: "\ue8d6"; font.family: drawer.kit.iconFont.family; font.pixelSize: 18; color: drawer.kit.text
                                }
                            }
                        }
                        Column {
                            x: 58; width: parent.width - 174; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                            Text { width: parent.width; elide: Text.ElideRight; text: ccPlayer.title || ccPlayer.appName || ""; textFormat: Text.PlainText; font: drawer.kit.strongFont; color: ccMediaRow.mediaFg }
                            Text { width: parent.width; elide: Text.ElideRight; text: ccPlayer.artist || ccPlayer.appName || ""; textFormat: Text.PlainText; font: drawer.kit.smallFont; color: Qt.alpha(ccMediaRow.mediaFg, 0.82) }
                        }
                        Row {
                            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            spacing: 6
                            Raised { look: drawer.kit; width: 28; height: 28; glyph: "\uf8ac"; enabled: ccPlayer.canPrevious; onClicked: ccPlayer.previous() }
                            Raised { look: drawer.kit; width: 28; height: 28; glyph: ccPlayer.playing ? "\uf8ae" : "\uf5b0"; fill: ccPlayer.playing ? drawer.kit.accent : drawer.kit.face; enabled: ccPlayer.canPlayPause; onClicked: ccPlayer.playPause() }
                            Raised { look: drawer.kit; width: 28; height: 28; glyph: "\uf8ad"; enabled: ccPlayer.canNext; onClicked: ccPlayer.next() }
                        }
                    }
                }

                // QUICK NOTES PANEL
                Column {
                    visible: drawer.kind === "notes"
                    width: parent.width
                    spacing: 10

                    Row {
                        width: parent.width; spacing: 8
                        BrutField {
                            id: quickNoteInput
                            objectName: "drawer-note-input"
                            look: drawer.kit
                            width: parent.width - 66
                            placeholderText: "Type a quick note and press Enter…"
                            Accessible.name: "New quick note"
                            onActiveFocusChanged: if (activeFocus) drawer.pinForInput()
                            onAccepted: {
                                const t = text.trim()
                                if (!t) return
                                NotesStore.add(t, drawer.popupOpts.defaultTone || "yellow")
                                text = ""
                            }
                        }
                        Raised {
                            look: drawer.kit; width: 58; height: 34
                            label: "Add"; fill: drawer.kit.green
                            onClicked: {
                                const t = quickNoteInput.text.trim()
                                if (!t) return
                                NotesStore.add(t, drawer.popupOpts.defaultTone || "yellow")
                                quickNoteInput.text = ""
                            }
                        }
                    }

                    Flickable {
                        id: drawerNotesScroll
                        width: parent.width
                        height: Math.min(280, Math.max(76, noteListCol.implicitHeight + 4))
                        contentWidth: width
                        contentHeight: noteListCol.implicitHeight + 4
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: BrutScrollBar { look: drawer.kit }
                        SmoothWheel { flickable: drawerNotesScroll; step: 88 }

                        Column {
                            id: noteListCol
                            width: parent.width
                            spacing: 8

                            Text {
                                visible: NotesStore.count === 0
                                width: parent.width; topPadding: 20
                                horizontalAlignment: Text.AlignHCenter
                                text: "No sticky notes yet."
                                font: drawer.kit.smallFont; color: drawer.kit.secondary
                            }

                            Repeater {
                                model: NotesStore.notes
                                delegate: Rectangle {
                                    id: nRow
                                    required property var modelData
                                    width: noteListCol.width
                                    height: Math.max(44, nText.implicitHeight + 20)
                                    radius: 8
                                    color: Model.resolvedColor(Skin.live, modelData.tone, "yellow")
                                    border.width: 2; border.color: drawer.kit.ink

                                    Text {
                                        id: nText
                                        x: 10; y: 10
                                        width: parent.width - 88
                                        wrapMode: Text.Wrap
                                        text: nRow.modelData.text ?? ""
                                        textFormat: Text.PlainText
                                        font: drawer.kit.strongFont
                                        color: Skin.readable(nRow.color, drawer.kit.onFill)
                                    }

                                    Row {
                                        anchors { right: parent.right; rightMargin: 6; top: parent.top; topMargin: 6 }
                                        spacing: 4
                                        Raised {
                                            look: drawer.kit; width: 24; height: 24; glyph: "\ue8c8"
                                            Accessible.name: "Copy note"
                                            onClicked: {
                                                clipHelper.text = nRow.modelData.text ?? ""
                                                clipHelper.selectAll(); clipHelper.copy()
                                            }
                                        }
                                        Raised {
                                            look: drawer.kit; width: 24; height: 24; glyph: "\ue718"
                                            fill: nRow.modelData.pinned ? drawer.kit.accent : drawer.kit.face
                                            Accessible.name: "Pin note"
                                            onClicked: NotesStore.togglePin(nRow.modelData.uid)
                                        }
                                        Raised {
                                            look: drawer.kit; width: 24; height: 24; glyph: "\ue74d"
                                            fill: drawer.kit.coral
                                            Accessible.name: "Delete note"
                                            onClicked: NotesStore.remove(nRow.modelData.uid)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // QUICK TASKS PANEL
                Column {
                    visible: drawer.kind === "tasks"
                    width: parent.width
                    spacing: 10

                    Row {
                        spacing: 7; width: parent.width
                        Repeater {
                            model: ["All", "Active", "Done"]
                            delegate: Raised {
                                required property string modelData
                                required property int index
                                width: (parent.width-18)/3; height: 26; look: drawer.kit
                                label: modelData; fill: drawer.taskFilter === index ? drawer.kit.sky : drawer.kit.face
                                onClicked: drawer.taskFilter = index
                            }
                        }
                    }
                    Row {
                        width: parent.width; spacing: 6
                        BrutField {
                            id: quickTaskInput
                            objectName: "drawer-task-input"
                            look: drawer.kit
                            width: parent.width - 102
                            placeholderText: "Add a task and press Enter…"
                            Accessible.name: "New quick task"
                            onActiveFocusChanged: if (activeFocus) drawer.pinForInput()
                            onAccepted: {
                                const t = text.trim()
                                if (!t) return
                                if (drawer.taskFilter === 2) drawer.taskFilter = 1
                                TasksStore.add(t, drawer.newTaskPriority, "")
                                text = ""
                            }
                        }
                        Raised {
                            look: drawer.kit; width: 34; height: 34
                            label: drawer.newTaskPriority === 2 ? "!!" : drawer.newTaskPriority === 1 ? "!" : "·"
                            fill: drawer.newTaskPriority === 2 ? drawer.kit.coral : drawer.newTaskPriority === 1 ? drawer.kit.yellow : drawer.kit.face
                            Accessible.name: "Cycle priority"
                            onClicked: drawer.newTaskPriority = (drawer.newTaskPriority + 1) % 3
                        }
                        Raised {
                            look: drawer.kit; width: 56; height: 34
                            label: "Add"; fill: drawer.kit.green
                            onClicked: {
                                const t = quickTaskInput.text.trim()
                                if (!t) return
                                if (drawer.taskFilter === 2) drawer.taskFilter = 1
                                TasksStore.add(t, drawer.newTaskPriority, "")
                                quickTaskInput.text = ""
                            }
                        }
                    }

                    Flickable {
                        id: drawerTasksScroll
                        width: parent.width
                        height: Math.min(208, Math.max(65, (drawer.display?.height ?? 800) - drawer.insets.top - drawer.insets.bottom - (drawer.showPomodoro ? 470 : 327)), taskListCol.implicitHeight + 4)
                        contentWidth: width
                        contentHeight: taskListCol.implicitHeight + 4
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: BrutScrollBar { look: drawer.kit }
                        SmoothWheel { flickable: drawerTasksScroll; step: 88 }

                        Column {
                            id: taskListCol
                            width: parent.width
                            spacing: 6

                            EmptyTasks {
                                visible: drawer.filteredTasks.length === 0
                                width: parent.width; kit: drawer.kit; input: quickTaskInput; completed: drawer.taskFilter === 2
                                showPomodoro: drawer.showPomodoro
                            }

                            Repeater {
                                model: drawer.filteredTasks
                                delegate: Rectangle {
                                    id: tRow
                                    required property var modelData
                                    width: taskListCol.width
                                    height: 38
                                    radius: 8
                                    color: tRow.modelData.done ? drawer.kit.inset : drawer.kit.face
                                    border.width: 2; border.color: drawer.kit.ink
                                    opacity: tRow.modelData.done ? 0.65 : 1

                                    Row {
                                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                        spacing: 8
                                        Raised {
                                            anchors.verticalCenter: parent.verticalCenter
                                            look: drawer.kit; width: 24; height: 24
                                            glyph: tRow.modelData.done ? "\ue73e" : ""
                                            fill: tRow.modelData.done ? drawer.kit.green : drawer.kit.paper
                                            onClicked: TasksStore.toggleDone(tRow.modelData.uid)
                                        }
                                        Text {
                                            width: parent.width - 92
                                            anchors.verticalCenter: parent.verticalCenter
                                            elide: Text.ElideRight
                                            text: tRow.modelData.text ?? ""
                                            textFormat: Text.PlainText
                                            font.family: "Segoe UI"; font.pixelSize: 13; font.weight: Font.Bold
                                            font.strikeout: !!tRow.modelData.done
                                            color: drawer.kit.text
                                        }
                                        Raised {
                                            anchors.verticalCenter: parent.verticalCenter
                                            look: drawer.kit; width: 24; height: 24
                                            label: tRow.modelData.priority === 2 ? "!" : tRow.modelData.priority === 1 ? "·" : ""
                                            fill: tRow.modelData.priority === 2 ? drawer.kit.coral : tRow.modelData.priority === 1 ? drawer.kit.yellow : drawer.kit.paper
                                            onClicked: TasksStore.cyclePriority(tRow.modelData.uid)
                                        }
                                        Raised {
                                            anchors.verticalCenter: parent.verticalCenter
                                            look: drawer.kit; width: 24; height: 24; glyph: "\ue74d"
                                            fill: drawer.kit.coral
                                            onClicked: TasksStore.remove(tRow.modelData.uid)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    FocusCard { visible: drawer.showPomodoro; width: parent.width; kit: drawer.kit }
                    Item {
                        visible: TasksStore.doneCount > 0
                        width: parent.width; height: 28
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: TasksStore.openCount + " open  ·  " + TasksStore.doneCount + " done"
                            font: drawer.kit.smallFont; color: drawer.kit.secondary
                        }
                        Raised {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            look: drawer.kit; height: 26
                            label: "Clear done"
                            onClicked: TasksStore.clearDone()
                        }
                    }
                }
            }
        }
    }
}
