pragma ComponentBehavior: Bound

import QtQuick
import ".."
import "../components"
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

// Keybind-openable Neo-Brutalist Quick Control overlay.
// Matches Launcher's fullscreen translucent backdrop scrim, click-outside dismissal,
// and centered neo-brutalist card with audio sliders, app mixer, media, and quick toggles.
Window {
    id: deck
    ThemeReveal {}

    required property var theme
    property var display: Qt.application.screens[0]
    property bool opening: false
    property bool paletteOpen: false
    readonly property int paletteRow: Math.floor(resolvedActions.findIndex(a => a.id === "palette") / 4) + 1
    property bool devicesOpen: false
    property real reveal: 0

    readonly property Look kit: Look {
        theme: deck.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }
    readonly property var cfg: Model.quickControlSettings(Shell.state)
    readonly property var resolvedActions: Model.quickControlResolvedActions(Shell.state)
    readonly property var insets: Model.safeInsets(Shell.state, display?.name ?? "", Qt.application.screens[0]?.name ?? "")
    readonly property int cardWidth: Math.min(cfg.width, Math.max(360, (display?.width ?? 1280) - insets.left - insets.right - 48))
    readonly property int maxCardHeight: Math.max(320, (display?.height ?? 800) - insets.top - insets.bottom - 56)
    readonly property int cardHeight: Math.min(maxCardHeight, contentCol.implicitHeight + 32)
    readonly property int shadowSize: 8

    readonly property var audioApps: {
        const raw = audio.apps
        if (!raw || typeof raw.length !== "number") return []
        const out = []
        for (let i = 0; i < raw.length; ++i) {
            if (raw[i]) out.push(raw[i])
        }
        return out
    }
    readonly property bool allAppsMuted: audioApps.length > 0 && audioApps.every(a => !!a.muted)
    readonly property string activePowerName: {
        const list = PowerPlans.plans ?? []
        const cur = list.find(p => p.id === PowerPlans.activeId)
        const n = String(cur?.name || "Power").toLowerCase()
        if (n.includes("ultimate")) return "Ultimate"
        if (n.includes("high") || n.includes("perf")) return "High Perf"
        if (n.includes("saver") || n.includes("eco")) return "Saver"
        if (n.includes("balanced")) return "Balanced"
        return cur?.name || "Power"
    }

    function appKeyOf(appObj) {
        return appObj.key !== undefined ? appObj.key : appObj.pid
    }

    function speakerGlyph(v, m) {
        if (m || v <= 0) return "\ue74f"
        return "\ue767"
    }

    function stepPercent(current, delta, step) {
        return Math.max(0, Math.min(100, Math.round(current + (delta > 0 ? step : -step))))
    }

    function toggleAllAppsMute() {
        const nextMute = !allAppsMuted
        for (const a of audioApps) {
            audio.setAppMuted(appKeyOf(a), nextMute)
        }
    }

    function cyclePowerPlan() {
        const list = PowerPlans.plans ?? []
        if (list.length < 2) {
            if (!PowerPlans.loading) PowerPlans.refresh()
            return
        }
        const idx = list.findIndex(p => p.id === PowerPlans.activeId)
        const next = list[(idx + 1) % list.length]
        if (next && next.id) PowerPlans.selectPlan(next.id)
    }

    function tileMeta(entry) {
        const actionId = entry.id
        let base
        switch (actionId) {
        case "dnd":
            base = { glyph: "\ue708", title: "DND", stateText: dnd.active ? "On" : "Off", active: dnd.active, activeTone: kit.purple }
            break
        case "wifi":
            base = { glyph: "\ue701", title: "Wi-Fi", stateText: wifi.enabled ? "On" : "Off", active: wifi.enabled, activeTone: kit.sky }
            break
        case "bt":
            base = { glyph: "\ue702", title: "Bluetooth", stateText: bt.radioOn ? "On" : "Off", active: bt.radioOn, activeTone: kit.accent }
            break
        case "power":
            base = { glyph: "\ue945", title: "Power", stateText: activePowerName, active: true, activeTone: kit.yellow }
            break
        case "theme":
            base = { glyph: "\ue790", title: "Theme", stateText: Skin.isDark ? "Dark" : "Light", active: false, activeTone: kit.pink }
            break
        case "palette":
            base = { glyph: "\ue790", title: "Palette", stateText: Skin.current.name, active: paletteOpen, activeTone: kit.yellow }
            break
        case "snip":
            base = { glyph: "\ue722", title: "Screenshot", stateText: Model.screenshotSettings(Shell.state).label, active: false, activeTone: kit.accent }
            break
        case "taskmgr":
            base = { glyph: "\ue9d9", title: "Task Mgr", stateText: "Monitor", active: false, activeTone: kit.orange }
            break
        case "settings":
            base = { glyph: "\ue713", title: "Settings", stateText: "Shell", active: false, activeTone: kit.yellow }
            break
        case "soundSettings":
            base = { glyph: "\ue767", title: "Sound", stateText: "Windows", active: false, activeTone: kit.sky }
            break
        case "lock":
            base = { glyph: "\ue72e", title: "Lock PC", stateText: "Session", active: false, activeTone: kit.coral }
            break
        case "clipboardPlus":
            base = { glyph: "\uf0e3", title: "Clip+", stateText: "History", active: false, activeTone: kit.sky }
            break
        case "wallpapers":
            base = { glyph: "\ue91b", title: "Walls", stateText: "Gallery", active: false, activeTone: kit.teal }
            break
        case "display":
            base = { glyph: "\ue7f4", title: "Display", stateText: Shell.systemQuick.displayModeLabel(), active: false, activeTone: kit.sky }
            break
        case "accessibility":
            base = { glyph: "\ue776", title: "Access", stateText: Shell.systemQuick.activeAccessibilityCount() > 0 ? (Shell.systemQuick.activeAccessibilityCount() + " on") : "Settings", active: Shell.systemQuick.activeAccessibilityCount() > 0, activeTone: kit.purple }
            break
        case "airplane":
            base = { glyph: "\ue709", title: "Airplane", stateText: (Shell.systemQuick.airplaneActive || Shell.systemQuick.airplaneOs) ? "On" : "Off", active: Shell.systemQuick.airplaneActive || Shell.systemQuick.airplaneOs, activeTone: kit.yellow }
            break
        default:
            base = { glyph: "\ue8a7", title: entry.title || actionId, stateText: entry.command ? "Launch" : "", active: false, activeTone: kit.sky }
            break
        }
        base.glyph = entry.icon || base.glyph
        base.image = entry.rawImage && FileStore.exists(entry.rawImage) ? entry.image : ""
        return base
    }

    function runTileAction(entry) {
        const actionId = entry.id
        if (entry.command) {
            closeDeck()
            Shell.runCustomCommand(entry.command)
            return
        }
        switch (actionId) {
        case "dnd": dnd.toggle(); break
        case "wifi": wifi.setEnabled(!wifi.enabled); break
        case "bt": bt.setRadio(!bt.radioOn); break
        case "power": cyclePowerPlan(); break
        case "theme": Shell.toggleThemeMode(); break
        case "palette":
            paletteOpen = !paletteOpen
            if (paletteOpen) Qt.callLater(() => {
                if (paletteOpen) {
                    const bottom = paletteLoader.mapToItem(contentCol, 0, paletteLoader.height).y
                    outerScroll.contentY = Math.max(0, bottom - outerScroll.height)
                }
            })
            break
        case "snip": closeDeck(); Shell.captureScreenshot(Shell.screenshotBar(display)); break
        case "taskmgr": closeDeck(); Shell.runCustomCommand("taskmgr"); break
        case "settings": closeDeck(); Shell.openSettingsPage(0); break
        case "soundSettings": closeDeck(); Qt.openUrlExternally("ms-settings:sound"); break
        case "lock": closeDeck(); Shell.runCustomCommand("rundll32.exe user32.dll,LockWorkStation"); break
        case "clipboardPlus": closeDeck(); Shell.openClipboardPlus(display?.name ?? ""); break
        case "wallpapers": closeDeck(); Shell.openWallpaperPicker(display?.name ?? ""); break
        case "display": closeDeck(); Qt.openUrlExternally("ms-settings:display"); break
        case "accessibility": closeDeck(); Qt.openUrlExternally("ms-settings:easeofaccess"); break
        case "airplane": Shell.systemQuick.toggleAirplane(wifi, bt); break
        }
    }

    function openDeck(screenName) {
        const screens = Qt.application.screens
        const target = screens.find(s => s.name === screenName) ?? screens[0]
        if (target) display = target
        devicesOpen = false
        paletteOpen = false
        outerScroll.contentY = 0
        opening = true
        if (typeof audio.refreshApps === "function") audio.refreshApps()
        if (!PowerPlans.loading) PowerPlans.refresh()
        show()
        raise()
        requestActivate()
        if (Motion.ms(140) <= 0) reveal = 1
        else revealAnim.restart()
        openGuard.restart()
    }

    function closeDeck() {
        if (!visible) return
        devicesOpen = false
        paletteOpen = false
        hide()
        reveal = 0
    }

    title: "Quick Control"
    objectName: "quick-deck-overlay"
    screen: display ?? Qt.application.screens[0]
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
    color: "transparent"
    x: display?.virtualX ?? 0
    y: display?.virtualY ?? 0
    width: display?.width ?? 1280
    height: display?.height ?? 720
    visible: false

    onActiveChanged: {
        if (!active && visible && !opening && cfg.clickOutsideClose) {
            Qt.callLater(() => {
                if (deck.visible && !deck.active && !deck.opening) deck.closeDeck()
            })
        }
    }

    Timer { id: openGuard; interval: 180; onTriggered: deck.opening = false }
    NumberAnimation {
        id: revealAnim
        target: deck; property: "reveal"
        from: 0; to: 1; duration: Motion.popupMs(185); easing.type: Easing.OutCubic
    }

    Shortcut {
        sequence: "Escape"
        enabled: deck.visible
        onActivated: deck.closeDeck()
    }

    AudioOutput { id: audio }
    AudioInput { id: mic }
    DisplayBrightness { id: brightness; window: deck; pollInterval: 0 }
    NowPlaying { id: media }
    WifiNetworks { id: wifi; watching: deck.visible }
    BluetoothMonitor { id: bt; watching: deck.visible }
    DoNotDisturb { id: dnd }

    // Unified crisp icon badge/button for the System Sliders row (zero shadow misalignment, dead-center glyphs)
    component SliderIconButton: AbstractButton {
        id: sBtn
        property string glyph: ""
        property int glyphSize: 16
        property color fill: deck.kit.accent
        property bool interactiveBtn: true
        readonly property color bg: (interactiveBtn && hovered) ? deck.kit.highlight : fill
        readonly property color fg: Skin.readable(bg, deck.kit.onFill)

        Layout.preferredWidth: 36
        Layout.preferredHeight: 34
        padding: 0
        enabled: interactiveBtn
        activeFocusOnTab: interactiveBtn
        Accessible.role: interactiveBtn ? Accessible.Button : Accessible.StaticText
        Keys.onReturnPressed: if (interactiveBtn) clicked()
        Keys.onSpacePressed: if (interactiveBtn) clicked()

        background: Rectangle {
            radius: 8
            color: sBtn.bg
            border.width: sBtn.visualFocus ? 3 : 2
            border.color: deck.kit.ink
            scale: (sBtn.interactiveBtn && sBtn.down) ? 0.94 : 1
            Behavior on scale { NumberAnimation { duration: Motion.ms(70) } }
            Behavior on color { ColorAnimation { duration: Motion.ms(90) } }
        }
        contentItem: Item {
            anchors.fill: parent
            Text {
                anchors.centerIn: parent
                text: sBtn.glyph
                font.family: deck.kit.iconFont.family
                font.pixelSize: sBtn.glyphSize
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                color: sBtn.fg
            }
        }
        HoverHandler { cursorShape: sBtn.interactiveBtn ? Qt.PointingHandCursor : Qt.ArrowCursor }
    }

    // Translucent backdrop scrim matching Launcher — clicking outside closes Quick Control
    Rectangle {
        anchors.fill: parent
        opacity: deck.reveal
        color: deck.cfg.backdropScrim
            ? (Skin.isDark ? Qt.rgba(0.04, 0.04, 0.07, 0.62) : Qt.rgba(0.10, 0.09, 0.07, 0.36))
            : "transparent"

        MouseArea {
            objectName: "quick-deck-scrim"
            anchors.fill: parent
            onClicked: if (deck.cfg.clickOutsideClose) deck.closeDeck()
        }

        // Centered neo-brutalist Quick Control card
        Item {
            id: cardHost
            width: deck.cardWidth
            height: deck.cardHeight
            anchors.centerIn: parent
            scale: Motion.zoom(deck.reveal)
            transform: Translate { y: -Motion.slide(deck.reveal) }

            // Hard offset ink shadow (matches LauncherOverlay)
            Rectangle {
                x: deck.shadowSize
                y: deck.shadowSize
                width: parent.width
                height: parent.height
                radius: 16
                color: deck.kit.ink
            }

            // Main card surface
            Rectangle {
                id: deckSurface
                anchors.fill: parent
                radius: 16
                color: Qt.alpha(deck.kit.paper, Math.max(0.94, Skin.popupOpacity))
                border.width: 3
                border.color: deck.kit.ink
                clip: true

                // Absorb clicks inside the card so they never fall through to the backdrop scrim
                MouseArea { anchors.fill: parent }

                Flickable {
                    id: outerScroll
                    anchors.fill: parent
                    anchors.margins: 15
                    contentWidth: width
                    contentHeight: contentCol.implicitHeight
                    interactive: contentHeight > height + 1
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    ScrollBar.vertical: BrutScrollBar { look: deck.kit; visible: outerScroll.interactive }
                    SmoothWheel { flickable: outerScroll; step: 92 }

                    Column {
                        id: contentCol
                        width: outerScroll.width - (outerScroll.interactive ? 12 : 0)
                        spacing: 11

                        // ==================== 1. HEADER BAR ====================
                        RowLayout {
                            width: parent.width
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 38
                                Layout.preferredHeight: 38
                                radius: 9
                                color: deck.kit.yellow
                                border.width: 2
                                border.color: deck.kit.ink
                                Text {
                                    anchors.centerIn: parent
                                    text: "\ue9e9"
                                    font.family: deck.kit.iconFont.family
                                    font.pixelSize: 18
                                    color: Skin.readable(parent.color, deck.kit.onFill)
                                }
                            }

                            Column {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    width: parent.width
                                    text: "Quick Control"
                                    font: deck.kit.titleFont
                                    color: deck.kit.text
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: audio.deviceName || "Audio & System Controls"
                                    textFormat: Text.PlainText
                                    font: deck.kit.smallFont
                                    color: deck.kit.secondary
                                    elide: Text.ElideRight
                                }
                            }

                            Raised {
                                objectName: "quick-deck-devices-btn"
                                visible: audio.devices.length > 1
                                look: deck.kit
                                height: 32
                                glyph: deck.devicesOpen ? "\ue70e" : "\ue7f5"
                                glyphSize: 13
                                label: "Output"
                                fill: deck.devicesOpen ? deck.kit.accent : deck.kit.face
                                onClicked: deck.devicesOpen = !deck.devicesOpen
                            }

                            Raised {
                                objectName: "quick-deck-settings"
                                look: deck.kit
                                width: 32; height: 32
                                glyph: "\ue713"
                                glyphSize: 14
                                Accessible.name: "Quick Control settings"
                                onClicked: { deck.closeDeck(); Shell.openSettingsPage(23) }
                            }

                            Raised {
                                objectName: "quick-deck-close"
                                look: deck.kit
                                width: 32; height: 32
                                glyph: "\ue8bb"; glyphSize: 11
                                fill: deck.kit.coral
                                Accessible.name: "Close Quick Control"
                                onClicked: deck.closeDeck()
                            }
                        }

                        // ==================== 2. INLINE OUTPUT DEVICE PICKER ====================
                        Rectangle {
                            objectName: "quick-deck-devices-panel"
                            visible: deck.devicesOpen && audio.devices.length > 1
                            width: parent.width
                            height: devCol.implicitHeight + 20
                            radius: 10
                            color: deck.kit.inset
                            border.width: 2
                            border.color: deck.kit.ink

                            Column {
                                id: devCol
                                x: 10; y: 10
                                width: parent.width - 20
                                spacing: 6

                                RowLayout {
                                    width: parent.width
                                    Text {
                                        text: "OUTPUT DEVICE"
                                        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.8
                                        color: deck.kit.secondary
                                    }
                                    Item { Layout.fillWidth: true }
                                    Raised {
                                        look: deck.kit; height: 22
                                        label: "Sound settings"
                                        onClicked: { deck.closeDeck(); Qt.openUrlExternally("ms-settings:sound") }
                                    }
                                }

                                Repeater {
                                    model: audio.devices
                                    delegate: Raised {
                                        required property var modelData
                                        required property int index
                                        objectName: "quick-deck-device-" + index
                                        look: deck.kit
                                        width: parent.width
                                        height: 32
                                        glyph: modelData.current ? "\ue73e" : "\ue7f5"
                                        label: modelData.name
                                        fill: modelData.current ? deck.kit.accent : deck.kit.face
                                        onClicked: {
                                            audio.setDevice(modelData.id)
                                            deck.devicesOpen = false
                                        }
                                    }
                                }
                            }
                        }

                        // ==================== 3. MASTER AUDIO, MIC & BRIGHTNESS ====================
                        Rectangle {
                            visible: deck.cfg.showSliders
                            width: parent.width
                            height: slidersCol.implicitHeight + 22
                            radius: 11
                            color: deck.kit.face
                            border.width: 2
                            border.color: deck.kit.ink

                            Column {
                                id: slidersCol
                                x: 12; y: 11
                                width: parent.width - 24
                                spacing: 10

                                // Master volume
                                RowLayout {
                                    width: parent.width
                                    spacing: 10

                                    WheelHandler {
                                        enabled: audio.available
                                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                        onWheel: event => {
                                            const delta = event.angleDelta.y || event.angleDelta.x
                                            if (delta === 0) { event.accepted = false; return }
                                            audio.setVolume(deck.stepPercent(audio.volume, delta, deck.cfg.scrollStep))
                                            event.accepted = true
                                        }
                                    }

                                    SliderIconButton {
                                        objectName: "quick-deck-master-mute"
                                        enabled: audio.available
                                        glyph: deck.speakerGlyph(audio.volume, audio.muted)
                                        glyphSize: 16
                                        fill: audio.muted ? deck.kit.coral : deck.kit.accent
                                        Accessible.name: audio.muted ? "Unmute master volume" : "Mute master volume"
                                        onClicked: audio.toggleMute()
                                    }

                                    BrutSlider {
                                        objectName: "quick-deck-master-slider"
                                        Layout.fillWidth: true
                                        look: deck.kit
                                        fill: deck.kit.accent
                                        from: 0; to: 100
                                        value: audio.volume
                                        enabled: audio.available
                                        opacity: audio.muted ? 0.5 : 1
                                        Accessible.name: "Master volume"
                                        onMoved: audio.setVolume(Math.round(value))
                                    }

                                    Text {
                                        Layout.preferredWidth: 42
                                        horizontalAlignment: Text.AlignRight
                                        text: audio.muted ? "Mute" : (Math.round(audio.volume) + "%")
                                        font: deck.kit.strongFont
                                        color: audio.muted ? deck.kit.danger : deck.kit.text
                                    }
                                }

                                // Microphone input gain & mute
                                RowLayout {
                                    visible: deck.cfg.showMic && mic.available
                                    width: parent.width
                                    spacing: 10

                                    WheelHandler {
                                        enabled: mic.available
                                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                        onWheel: event => {
                                            const delta = event.angleDelta.y || event.angleDelta.x
                                            if (delta === 0) { event.accepted = false; return }
                                            mic.setVolume(deck.stepPercent(mic.volume, delta, deck.cfg.scrollStep))
                                            event.accepted = true
                                        }
                                    }

                                    SliderIconButton {
                                        objectName: "quick-deck-mic-mute"
                                        glyph: mic.muted ? "\uf781" : "\ue720"
                                        glyphSize: 15
                                        fill: mic.muted ? deck.kit.coral : deck.kit.green
                                        Accessible.name: mic.muted ? "Unmute microphone" : "Mute microphone"
                                        onClicked: mic.toggleMute()
                                    }

                                    BrutSlider {
                                        objectName: "quick-deck-mic-slider"
                                        Layout.fillWidth: true
                                        look: deck.kit
                                        fill: deck.kit.green
                                        from: 0; to: 100
                                        value: mic.volume
                                        opacity: mic.muted ? 0.5 : 1
                                        Accessible.name: "Microphone volume"
                                        onMoved: mic.setVolume(Math.round(value))
                                    }

                                    Text {
                                        Layout.preferredWidth: 42
                                        horizontalAlignment: Text.AlignRight
                                        text: mic.muted ? "Mute" : (Math.round(mic.volume) + "%")
                                        font: deck.kit.strongFont
                                        color: mic.muted ? deck.kit.danger : deck.kit.text
                                    }
                                }

                                // Display brightness
                                RowLayout {
                                    visible: deck.cfg.showBrightness && brightness.available
                                    width: parent.width
                                    spacing: 10

                                    WheelHandler {
                                        enabled: brightness.available
                                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                        onWheel: event => {
                                            const delta = event.angleDelta.y || event.angleDelta.x
                                            if (delta === 0) { event.accepted = false; return }
                                            brightness.setBrightness(deck.stepPercent(brightness.brightness, delta, deck.cfg.scrollStep))
                                            event.accepted = true
                                        }
                                    }

                                    SliderIconButton {
                                        glyph: "\ue706"
                                        glyphSize: 16
                                        fill: deck.kit.yellow
                                        interactiveBtn: true
                                        Accessible.name: "Display settings"
                                        onClicked: { deck.closeDeck(); Qt.openUrlExternally("ms-settings:display") }
                                    }

                                    BrutSlider {
                                        objectName: "quick-deck-brightness-slider"
                                        Layout.fillWidth: true
                                        look: deck.kit
                                        fill: deck.kit.yellow
                                        from: 0; to: 100
                                        value: brightness.brightness
                                        Accessible.name: "Display brightness"
                                        onMoved: brightness.setBrightness(Math.round(value))
                                    }

                                    Text {
                                        Layout.preferredWidth: 42
                                        horizontalAlignment: Text.AlignRight
                                        text: Math.round(brightness.brightness) + "%"
                                        font: deck.kit.strongFont
                                        color: deck.kit.text
                                    }
                                }
                            }
                        }

                        // ==================== 4. PER-APP VOLUME MIXER ====================
                        Rectangle {
                            objectName: "quick-deck-mixer"
                            visible: deck.cfg.showMixer
                            width: parent.width
                            height: mixerCol.implicitHeight + 22
                            radius: 11
                            color: deck.kit.face
                            border.width: 2
                            border.color: deck.kit.ink

                            Column {
                                id: mixerCol
                                x: 12; y: 11
                                width: parent.width - 24
                                spacing: 10

                                RowLayout {
                                    width: parent.width
                                    spacing: 8

                                    Text {
                                        text: "APP VOLUME MIXER"
                                        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.8
                                        color: deck.kit.secondary
                                    }

                                    Tag {
                                        look: deck.kit
                                        fill: deck.audioApps.length > 0 ? deck.kit.purple : deck.kit.inset
                                        label: deck.audioApps.length + (deck.audioApps.length === 1 ? " app" : " apps")
                                    }

                                    Item { Layout.fillWidth: true }

                                    Raised {
                                        objectName: "quick-deck-mute-all"
                                        visible: deck.audioApps.length > 0
                                        look: deck.kit
                                        height: 26
                                        label: deck.allAppsMuted ? "Unmute all" : "Mute all"
                                        fill: deck.allAppsMuted ? deck.kit.coral : deck.kit.paper
                                        onClicked: deck.toggleAllAppsMute()
                                    }

                                    Raised {
                                        objectName: "quick-deck-refresh-apps"
                                        look: deck.kit
                                        width: 28; height: 26
                                        glyph: "\ue72c"; glyphSize: 12
                                        Accessible.name: "Refresh audio apps"
                                        onClicked: if (typeof audio.refreshApps === "function") audio.refreshApps()
                                    }
                                }

                                Rectangle {
                                    visible: deck.audioApps.length === 0
                                    width: parent.width
                                    height: 54
                                    radius: 9
                                    color: deck.kit.inset
                                    border.width: 1.5; border.color: deck.kit.ink
                                    Text {
                                        anchors.centerIn: parent
                                        width: parent.width - 24
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.WordWrap
                                        text: "No active audio apps right now. Play audio in any app to mix its volume here."
                                        font: deck.kit.smallFont
                                        color: deck.kit.secondary
                                    }
                                }

                                Flickable {
                                    id: appListScroll
                                    visible: deck.audioApps.length > 0
                                    width: parent.width
                                    height: Math.min(deck.cfg.mixerMaxHeight, appListCol.implicitHeight + 2)
                                    contentWidth: width
                                    contentHeight: appListCol.implicitHeight + 2
                                    interactive: contentHeight > height + 1
                                    boundsBehavior: Flickable.StopAtBounds
                                    clip: true
                                    ScrollBar.vertical: BrutScrollBar { look: deck.kit; visible: appListScroll.interactive }
                                    SmoothWheel { flickable: appListScroll; step: 80 }

                                    Column {
                                        id: appListCol
                                        width: appListScroll.width - (appListScroll.interactive ? 12 : 0)
                                        spacing: 8

                                        Repeater {
                                            model: deck.audioApps
                                            delegate: Rectangle {
                                                id: appRow
                                                required property var modelData
                                                required property int index
                                                readonly property var appKey: deck.appKeyOf(modelData)
                                                objectName: "quick-deck-app-" + index
                                                width: appListCol.width
                                                height: 50
                                                radius: 9
                                                color: deck.kit.inset
                                                border.width: 1.5
                                                border.color: deck.kit.ink

                                                RowLayout {
                                                    anchors { fill: parent; leftMargin: 8; rightMargin: 10 }
                                                    spacing: 10

                                                    Raised {
                                                        objectName: "quick-deck-app-mute-" + appRow.index
                                                        Layout.preferredWidth: 34; Layout.preferredHeight: 34
                                                        look: deck.kit
                                                        image: appRow.modelData.icon ?? ""
                                                        glyph: (appRow.modelData.icon ?? "") === "" ? (appRow.modelData.muted ? "\ue74f" : "\ue8d6") : ""
                                                        glyphSize: 15
                                                        fill: appRow.modelData.muted ? deck.kit.coral : deck.kit.face
                                                        Accessible.name: (appRow.modelData.muted ? "Unmute " : "Mute ") + appRow.modelData.name
                                                        onClicked: audio.setAppMuted(appRow.appKey, !appRow.modelData.muted)
                                                    }

                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 3

                                                        RowLayout {
                                                            Layout.fillWidth: true
                                                            Text {
                                                                Layout.fillWidth: true
                                                                text: appRow.modelData.name || "App"
                                                                textFormat: Text.PlainText
                                                                elide: Text.ElideRight
                                                                font: deck.kit.strongFont
                                                                color: deck.kit.text
                                                            }
                                                            Text {
                                                                text: appRow.modelData.muted ? "Muted" : (Math.round(appSlider.value) + "%")
                                                                font.family: "Segoe UI"
                                                                font.pixelSize: 11
                                                                font.weight: Font.Bold
                                                                color: appRow.modelData.muted ? deck.kit.danger : deck.kit.secondary
                                                            }
                                                        }

                                                        BrutSlider {
                                                            id: appSlider
                                                            objectName: "quick-deck-app-slider-" + appRow.index
                                                            Layout.fillWidth: true
                                                            look: deck.kit
                                                            fill: deck.kit.purple
                                                            from: 0; to: 100
                                                            value: appRow.modelData.volume ?? 100
                                                            opacity: appRow.modelData.muted ? 0.45 : 1
                                                            Accessible.name: appRow.modelData.name + " volume"
                                                            onMoved: audio.setAppVolume(appRow.appKey, Math.round(value))
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==================== 5. NOW PLAYING MEDIA STRIP ====================
                        Rectangle {
                            objectName: "quick-deck-media"
                            visible: deck.cfg.showMedia && media.available && !!(media.title || media.artist)
                            width: parent.width
                            height: 58
                            radius: 11
                            color: deck.kit.face
                            border.width: 2
                            border.color: deck.kit.ink

                            RowLayout {
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                spacing: 10

                                Rectangle {
                                    Layout.preferredWidth: 38; Layout.preferredHeight: 38
                                    radius: 8
                                    color: deck.kit.pink
                                    border.width: 1.5; border.color: deck.kit.ink
                                    clip: true
                                    Image {
                                        anchors.fill: parent
                                        visible: !!media.thumbnail
                                        source: media.thumbnail || ""
                                        fillMode: Image.PreserveAspectCrop
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        visible: !media.thumbnail
                                        text: "\ue8d6"
                                        font.family: deck.kit.iconFont.family; font.pixelSize: 16
                                        color: Skin.readable(parent.color, deck.kit.onFill)
                                    }
                                }

                                Column {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Text {
                                        width: parent.width
                                        text: media.title || "Now playing"
                                        textFormat: Text.PlainText; elide: Text.ElideRight
                                        font: deck.kit.strongFont; color: deck.kit.text
                                    }
                                    Text {
                                        width: parent.width
                                        text: media.artist || media.appName || ""
                                        textFormat: Text.PlainText; elide: Text.ElideRight
                                        font: deck.kit.smallFont; color: deck.kit.secondary
                                    }
                                }

                                Row {
                                    spacing: 6
                                    Raised {
                                        look: deck.kit; width: 32; height: 32
                                        glyph: "\ue892"; glyphSize: 12
                                        Accessible.name: "Previous track"
                                        onClicked: media.previous()
                                    }
                                    Raised {
                                        objectName: "quick-deck-media-play"
                                        look: deck.kit; width: 36; height: 32
                                        glyph: media.playing ? "\ue769" : "\ue768"; glyphSize: 13
                                        fill: deck.kit.yellow
                                        Accessible.name: media.playing ? "Pause" : "Play"
                                        onClicked: media.playPause()
                                    }
                                    Raised {
                                        look: deck.kit; width: 32; height: 32
                                        glyph: "\ue893"; glyphSize: 12
                                        Accessible.name: "Next track"
                                        onClicked: media.next()
                                    }
                                }
                            }
                        }

                        // ==================== 6. ONE-TAP QUICK ACTIONS GRID ====================
                        Column {
                            visible: deck.cfg.showActions && deck.resolvedActions.length > 0
                            width: parent.width
                            spacing: 8

                            Text {
                                text: "QUICK ACTIONS"
                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.8
                                color: deck.kit.secondary
                            }

                            GridLayout {
                                width: parent.width
                                columns: 4
                                columnSpacing: 8
                                rowSpacing: 8

                                Repeater {
                                    model: deck.resolvedActions
                                    delegate: AbstractButton {
                                        id: tile
                                        required property int index
                                        required property var modelData
                                        readonly property int row: Math.floor(index / 4)
                                        Layout.column: index % 4
                                        Layout.row: row + (deck.paletteOpen && row >= deck.paletteRow ? 1 : 0)
                                        readonly property var info: deck.tileMeta(modelData)
                                        readonly property color bg: info.active ? info.activeTone : (hovered ? deck.kit.highlight : deck.kit.face)
                                        readonly property color fg: Skin.readable(bg, info.active ? deck.kit.onFill : deck.kit.text)

                                        objectName: "quick-deck-tile-" + modelData.id
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        Layout.preferredHeight: 66
                                        padding: 0
                                        activeFocusOnTab: true
                                        Accessible.role: Accessible.Button
                                        Accessible.name: info.title + (info.stateText ? (", " + info.stateText) : "")
                                        Keys.onReturnPressed: clicked()
                                        Keys.onSpacePressed: clicked()
                                        onClicked: deck.runTileAction(modelData)

                                        background: Item {
                                            Rectangle {
                                                x: 2; y: 2
                                                width: parent.width; height: parent.height
                                                radius: 10; color: deck.kit.ink
                                            }
                                            Rectangle {
                                                x: tile.down ? 2 : tile.hovered ? -1 : 0
                                                y: x
                                                width: parent.width; height: parent.height
                                                radius: 10
                                                color: tile.bg
                                                border.width: tile.visualFocus ? 3 : 2
                                                border.color: deck.kit.ink
                                                Behavior on x { NumberAnimation { duration: Motion.ms(75); easing.type: Easing.OutCubic } }
                                                Behavior on color { ColorAnimation { duration: Motion.ms(100) } }
                                            }
                                        }

                                        contentItem: Item {
                                            readonly property real off: tile.down ? 2 : tile.hovered ? -1 : 0
                                            Column {
                                                anchors.centerIn: parent
                                                anchors.horizontalCenterOffset: parent.off
                                                anchors.verticalCenterOffset: parent.off
                                                width: parent.width - 10
                                                spacing: 2

                                                Item {
                                                    width: parent.width
                                                    height: 22
                                                    Image {
                                                        visible: !!tile.info.image
                                                        anchors.centerIn: parent
                                                        width: 18; height: 18
                                                        source: tile.info.image
                                                        sourceSize: Qt.size(36, 36)
                                                        fillMode: Image.PreserveAspectFit
                                                        smooth: true
                                                    }
                                                    Text {
                                                        visible: !tile.info.image
                                                        anchors.centerIn: parent
                                                        text: tile.info.glyph
                                                        font.family: deck.kit.iconFont.family
                                                        font.pixelSize: 16
                                                        horizontalAlignment: Text.AlignHCenter
                                                        verticalAlignment: Text.AlignVCenter
                                                        color: tile.fg
                                                    }
                                                }
                                                Text {
                                                    width: parent.width
                                                    horizontalAlignment: Text.AlignHCenter
                                                    elide: Text.ElideRight
                                                    text: tile.info.title
                                                    font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
                                                    color: tile.fg
                                                }
                                                Text {
                                                    visible: tile.info.stateText !== ""
                                                    width: parent.width
                                                    horizontalAlignment: Text.AlignHCenter
                                                    elide: Text.ElideRight
                                                    text: tile.info.stateText
                                                    font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.DemiBold
                                                    color: Qt.alpha(tile.fg, 0.78)
                                                }
                                            }
                                        }
                                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    }
                                }
                                Loader {
                                    id: paletteLoader
                                    Layout.column: 0
                                    Layout.columnSpan: 4
                                    Layout.row: deck.paletteRow
                                    Layout.fillWidth: true
                                    active: deck.paletteOpen
                                    visible: active
                                    sourceComponent: QuickPalettePicker {
                                        kit: deck.kit
                                        prefix: "quick-deck"
                                        onCloseRequested: deck.paletteOpen = false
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
