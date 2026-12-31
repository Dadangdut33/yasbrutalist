pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import "../BrutKit"
import "../BrutSkin"
import "Model.js" as Model

// Keybind-openable Neo-Brutalist Quick Controls & Per-App Volume Mixer Deck.
// Triggered from any global hotkey, hotzone, dashboard shortcut, or bar menu.
// Gives instant 1-keybind access to Master/Mic/Brightness sliders, Output Device switching,
// full Per-App Volume Mixer, Media controls, and One-Tap System Toggles.
Window {
    id: deck

    required property var theme
    property var display: Qt.application.screens[0]
    property bool opening: false
    property bool devicesOpen: false
    property real reveal: 0

    readonly property Look kit: Look {
        theme: deck.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }
    readonly property var insets: Model.safeInsets(Shell.state, display?.name ?? "", Qt.application.screens[0]?.name ?? "")
    readonly property int cardWidth: Math.min(476, Math.max(360, (display?.width ?? 1280) - insets.left - insets.right - 48))
    readonly property int maxCardHeight: Math.max(320, (display?.height ?? 800) - insets.top - insets.bottom - 36)
    readonly property int cardHeight: Math.min(maxCardHeight, contentCol.implicitHeight + 30)
    readonly property int shadowSize: Skin.popupOpacity < 1 ? 0 : kit.shadow
    readonly property string backdrop: Skin.backdropMode === "none" && Skin.blurEnabled ? "blur" : Skin.backdropMode
    readonly property QtObject backdropBar: Shell.hostBar?.barWindow ?? null
    readonly property bool useNativeBackdrop: backdrop !== "none" && Skin.blurEnabled && !!backdropBar
    readonly property Backdrop nativeBackdrop: Backdrop {
        bar: deck.useNativeBackdrop ? deck.backdropBar : null
        item: deck.useNativeBackdrop ? deckSurface : null
    }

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
        if (m) return "\ue74f"
        if (v <= 0) return "\ue992"
        if (v < 35) return "\ue993"
        if (v < 70) return "\ue994"
        return "\ue995"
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

    function place() {
        const scr = display ?? Qt.application.screens[0]
        if (!scr) return
        if (deck.screen !== scr) deck.screen = scr
        const w = Math.max(360, cardWidth + shadowSize)
        const h = Math.max(240, cardHeight + shadowSize)
        const minX = scr.virtualX + insets.left + 14
        const maxX = Math.max(minX, scr.virtualX + scr.width - w - insets.right - 14)
        const minY = scr.virtualY + insets.top + 14
        const maxY = Math.max(minY, scr.virtualY + scr.height - h - insets.bottom - 14)
        x = Math.round(Math.max(minX, Math.min(scr.virtualX + (scr.width - w) / 2, maxX)))
        y = Math.round(Math.max(minY, Math.min(scr.virtualY + Math.round((scr.height - h) * 0.42), maxY)))
    }

    function openDeck(screenName) {
        const screens = Qt.application.screens
        const target = screens.find(s => s.name === screenName) ?? screens[0]
        if (target) display = target
        devicesOpen = false
        opening = true
        if (typeof audio.refreshApps === "function") audio.refreshApps()
        if (!PowerPlans.loading) PowerPlans.refresh()
        place()
        show()
        raise()
        requestActivate()
        Qt.callLater(place)
        if (Motion.ms(140) <= 0) reveal = 1
        else revealAnim.restart()
        openGuard.restart()
    }

    function closeDeck() {
        devicesOpen = false
        hide()
        reveal = 0
    }

    title: "Quick Controls"
    objectName: "quick-deck-overlay"
    screen: display ?? Qt.application.screens[0]
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
    color: "transparent"
    width: cardWidth + shadowSize
    height: cardHeight + shadowSize
    visible: false

    onCardHeightChanged: if (visible) { place(); Qt.callLater(place) }
    onCardWidthChanged: if (visible) { place(); Qt.callLater(place) }
    onActiveChanged: {
        if (!active && visible && !opening) {
            Qt.callLater(() => {
                if (deck.visible && !deck.active && !deck.opening) deck.closeDeck()
            })
        }
    }

    Timer { id: openGuard; interval: 180; onTriggered: deck.opening = false }
    NumberAnimation {
        id: revealAnim
        target: deck; property: "reveal"
        from: 0; to: 1; duration: Motion.popupMs(160); easing.type: Easing.OutCubic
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

    Item {
        anchors.fill: parent
        opacity: 0.15 + 0.85 * deck.reveal
        transform: Translate { y: (1 - deck.reveal) * -10 }

        // Colored neo-brutalist slab shadow
        Rectangle {
            visible: deck.shadowSize > 0
            x: deck.shadowSize
            y: deck.shadowSize
            width: deck.cardWidth
            height: deck.cardHeight
            radius: deck.kit.radius
            color: deck.kit.slab
            border.width: 2
            border.color: deck.kit.ink
        }

        // Main card surface
        Rectangle {
            id: deckSurface
            width: deck.cardWidth
            height: deck.cardHeight
            radius: deck.kit.radius
            color: Qt.alpha(deck.kit.paper, Skin.popupOpacity)
            border.width: 2.5
            border.color: deck.kit.ink
            clip: true

            Flickable {
                id: outerScroll
                anchors.fill: parent
                anchors.margins: 14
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
                    spacing: 10

                    // ==================== 1. HEADER BAR ====================
                    RowLayout {
                        width: parent.width
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            radius: 9
                            color: deck.kit.yellow
                            border.width: 2
                            border.color: deck.kit.ink
                            Text {
                                anchors.centerIn: parent
                                text: "\ue9e9"
                                font.family: deck.kit.iconFont.family
                                font.pixelSize: 17
                                color: Skin.readable(parent.color, deck.kit.onFill)
                            }
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                width: parent.width
                                text: "Quick Controls"
                                font: deck.kit.titleFont
                                color: deck.kit.text
                                elide: Text.ElideRight
                            }
                            Text {
                                width: parent.width
                                text: audio.deviceName || "Audio & System Deck"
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
                            height: 30
                            glyph: deck.devicesOpen ? "\ue70e" : "\ue7f5"
                            label: "Output"
                            fill: deck.devicesOpen ? deck.kit.accent : deck.kit.face
                            onClicked: deck.devicesOpen = !deck.devicesOpen
                        }

                        Raised {
                            objectName: "quick-deck-sound-settings"
                            look: deck.kit
                            width: 30; height: 30
                            glyph: "\ue713"
                            Accessible.name: "Windows sound settings"
                            onClicked: { deck.closeDeck(); Qt.openUrlExternally("ms-settings:sound") }
                        }

                        Raised {
                            objectName: "quick-deck-close"
                            look: deck.kit
                            width: 30; height: 30
                            glyph: "\ue8bb"; glyphSize: 11
                            fill: deck.kit.coral
                            Accessible.name: "Close Quick Controls"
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

                            Text {
                                text: "OUTPUT DEVICE"
                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.8
                                color: deck.kit.secondary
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

                                Raised {
                                    objectName: "quick-deck-master-mute"
                                    Layout.preferredWidth: 34; Layout.preferredHeight: 32
                                    look: deck.kit
                                    enabled: audio.available
                                    glyph: deck.speakerGlyph(audio.volume, audio.muted)
                                    glyphSize: 15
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
                                visible: mic.available
                                width: parent.width
                                spacing: 10

                                Raised {
                                    objectName: "quick-deck-mic-mute"
                                    Layout.preferredWidth: 34; Layout.preferredHeight: 32
                                    look: deck.kit
                                    glyph: mic.muted ? "\uf781" : "\ue720"
                                    glyphSize: 14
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
                                visible: brightness.available
                                width: parent.width
                                spacing: 10

                                Rectangle {
                                    Layout.preferredWidth: 34; Layout.preferredHeight: 32
                                    radius: 8
                                    color: deck.kit.yellow
                                    border.width: 2; border.color: deck.kit.ink
                                    Text {
                                        anchors.centerIn: parent
                                        text: "\ue706"
                                        font.family: deck.kit.iconFont.family; font.pixelSize: 15
                                        color: Skin.readable(parent.color, deck.kit.onFill)
                                    }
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

                    // ==================== 4. PER-APP VOLUME MIXER (HERO) ====================
                    Rectangle {
                        objectName: "quick-deck-mixer"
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
                                    height: 24
                                    label: deck.allAppsMuted ? "Unmute all" : "Mute all"
                                    fill: deck.allAppsMuted ? deck.kit.coral : deck.kit.paper
                                    onClicked: deck.toggleAllAppsMute()
                                }

                                Raised {
                                    objectName: "quick-deck-refresh-apps"
                                    look: deck.kit
                                    width: 26; height: 24
                                    glyph: "\ue72c"; glyphSize: 11
                                    Accessible.name: "Refresh audio apps"
                                    onClicked: if (typeof audio.refreshApps === "function") audio.refreshApps()
                                }
                            }

                            // Empty state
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

                            // Scrollable per-app volume list
                            Flickable {
                                id: appListScroll
                                visible: deck.audioApps.length > 0
                                width: parent.width
                                height: Math.min(220, appListCol.implicitHeight + 2)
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
                                            height: 48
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
                                                    glyphSize: 14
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
                        visible: media.available && !!(media.title || media.artist)
                        width: parent.width
                        height: 56
                        radius: 11
                        color: deck.kit.face
                        border.width: 2
                        border.color: deck.kit.ink

                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 36; Layout.preferredHeight: 36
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
                                    font.family: deck.kit.iconFont.family; font.pixelSize: 15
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
                                    look: deck.kit; width: 30; height: 30
                                    glyph: "\ue892"; glyphSize: 12
                                    Accessible.name: "Previous track"
                                    onClicked: media.previous()
                                }
                                Raised {
                                    objectName: "quick-deck-media-play"
                                    look: deck.kit; width: 34; height: 30
                                    glyph: media.playing ? "\ue769" : "\ue768"; glyphSize: 13
                                    fill: deck.kit.yellow
                                    Accessible.name: media.playing ? "Pause" : "Play"
                                    onClicked: media.playPause()
                                }
                                Raised {
                                    look: deck.kit; width: 30; height: 30
                                    glyph: "\ue893"; glyphSize: 12
                                    Accessible.name: "Next track"
                                    onClicked: media.next()
                                }
                            }
                        }
                    }

                    // ==================== 6. ONE-TAP QUICK TOGGLES GRID ====================
                    Column {
                        width: parent.width
                        spacing: 7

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

                            component DeckTile: AbstractButton {
                                id: tile
                                property string glyph: ""
                                property string title: ""
                                property string stateText: ""
                                property bool active: false
                                property color activeTone: deck.kit.yellow
                                readonly property color bg: active ? activeTone : (hovered ? deck.kit.highlight : deck.kit.face)
                                readonly property color fg: Skin.readable(bg, active ? deck.kit.onFill : deck.kit.text)

                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.preferredHeight: 50
                                padding: 0
                                activeFocusOnTab: true
                                Accessible.role: Accessible.Button
                                Accessible.name: title + (stateText ? (", " + stateText) : "")
                                Keys.onReturnPressed: clicked()
                                Keys.onSpacePressed: clicked()

                                background: Item {
                                    Rectangle {
                                        x: 2; y: 2
                                        width: parent.width; height: parent.height
                                        radius: 9; color: deck.kit.ink
                                    }
                                    Rectangle {
                                        x: tile.down ? 2 : tile.hovered ? -1 : 0
                                        y: x
                                        width: parent.width; height: parent.height
                                        radius: 9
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

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: tile.glyph
                                            font.family: deck.kit.iconFont.family; font.pixelSize: 15
                                            color: tile.fg
                                        }
                                        Text {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                            text: tile.title
                                            font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
                                            color: tile.fg
                                        }
                                        Text {
                                            visible: tile.stateText !== ""
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                            text: tile.stateText
                                            font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.DemiBold
                                            color: Qt.alpha(tile.fg, 0.78)
                                        }
                                    }
                                }
                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                            }

                            DeckTile {
                                objectName: "quick-deck-tile-dnd"
                                glyph: "\ue708"
                                title: "DND"
                                stateText: dnd.active ? "On" : "Off"
                                active: dnd.active
                                activeTone: deck.kit.purple
                                onClicked: dnd.toggle()
                            }

                            DeckTile {
                                objectName: "quick-deck-tile-wifi"
                                glyph: "\ue701"
                                title: "Wi-Fi"
                                stateText: wifi.enabled ? "On" : "Off"
                                active: wifi.enabled
                                activeTone: deck.kit.sky
                                onClicked: wifi.setEnabled(!wifi.enabled)
                            }

                            DeckTile {
                                objectName: "quick-deck-tile-bt"
                                glyph: "\ue702"
                                title: "Bluetooth"
                                stateText: bt.radioOn ? "On" : "Off"
                                active: bt.radioOn
                                activeTone: deck.kit.accent
                                onClicked: bt.setRadio(!bt.radioOn)
                            }

                            DeckTile {
                                objectName: "quick-deck-tile-power"
                                glyph: "\ue945"
                                title: "Power"
                                stateText: deck.activePowerName
                                active: true
                                activeTone: deck.kit.yellow
                                onClicked: deck.cyclePowerPlan()
                            }

                            DeckTile {
                                objectName: "quick-deck-tile-theme"
                                glyph: "\ue790"
                                title: "Theme"
                                stateText: Skin.isDark ? "Dark" : "Light"
                                active: false
                                activeTone: deck.kit.pink
                                onClicked: Skin.select(Skin.isDark ? "paper" : "night")
                            }

                            DeckTile {
                                objectName: "quick-deck-tile-snip"
                                glyph: "\ue722"
                                title: "Snip"
                                stateText: "Capture"
                                active: false
                                onClicked: { deck.closeDeck(); Qt.openUrlExternally("ms-screenclip:") }
                            }

                            DeckTile {
                                objectName: "quick-deck-tile-taskmgr"
                                glyph: "\ue9d9"
                                title: "Task Mgr"
                                stateText: "Monitor"
                                active: false
                                onClicked: { deck.closeDeck(); Shell.runCustomCommand("taskmgr") }
                            }

                            DeckTile {
                                objectName: "quick-deck-tile-settings"
                                glyph: "\ue713"
                                title: "Settings"
                                stateText: "Shell"
                                active: false
                                onClicked: { deck.closeDeck(); Shell.openSettingsPage(0) }
                            }
                        }
                    }
                }
            }
        }
    }
}
