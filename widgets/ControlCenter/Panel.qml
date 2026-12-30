pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import Yasb
import Yasb.Bar
import Yasb.Common
import "../BrutKit"
import "../BrutShell"
import "../BrutSkin"
import "../BrutShell/Model.js" as Model

// Clean single-view Neo-Brutalist Control Center popup (reverted from tabbed hub).
// Provides Speaker & Brightness sliders with inline device picker, customizable Quick Tiles,
// inline Palette chooser, Weather card, and Now Playing controls.
BackdropPopup {
    id: panel
    required property BarBase host
    readonly property Look kit: Look {
        theme: panel.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
        smallFont.pixelSize: 12
    }
    readonly property var display: Qt.application.screens.find(s => s.name === host?.screenName) ?? Qt.application.screens[0]
    readonly property bool connected: Skin.popupConnected
    readonly property int shadowSize: connected ? 0 : kit.shadow
    property string devices: ""
    property bool paletteOpen: false
    property bool weatherSearchOpen: false
    property bool editMode: false
    property bool powerOpen: false
    property string confirmPowerAction: ""
    property var tileOrderDraft: Model.tileOrder(Shell.state ?? {})
    property var tileSizesDraft: Model.copy(Shell.state?.tileSizes ?? {})
    readonly property var hiddenTiles: Model.quickTiles.filter(k => !tileOrderDraft.includes(k))
    readonly property var activeDevice: devices === "Microphone" ? mic : sound
    readonly property string weatherUnits: panel.host?.spec?.settings?.Weather?.units
        ?? panel.host?.spec?.settings?.BrutClock?.units ?? "metric"

    property bool flushLeft: false
    property bool flushRight: false
    property bool flushTop: false
    property bool flushBottom: false
    title: "Control center"
    property real reveal: 0
    enter: NumberAnimation { target: panel; property: "reveal"; from: 0; to: 1; duration: Motion.ms(155); easing.type: Easing.OutCubic }
    exit: NumberAnimation { target: panel; property: "reveal"; to: 0; duration: Motion.ms(100) }
    width: 428 + shadowSize
    height: Math.min(content.implicitHeight + 36, Math.max(340, (display?.height ?? 800) - (connected ? 48 : 110))) + shadowSize
    backdropItem: panelSurface

    function weatherIcon(condition) {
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

    function placeSelf() {
        Shell.placePopup(panel, anchor, host, anchor === host ? "right" : "center")
    }

    function syncTileDraft() {
        tileOrderDraft = Model.tileOrder(Shell.state ?? {})
        tileSizesDraft = Model.copy(Shell.state?.tileSizes ?? {})
    }
    function commitTileDraft() {
        Shell.saveQuickTiles(tileOrderDraft, tileSizesDraft)
    }
    function moveTile(key, delta) {
        const list = tileOrderDraft.slice()
        const idx = list.indexOf(key)
        const next = idx + delta
        if (idx < 0 || next < 0 || next >= list.length) return
        list.splice(idx, 1)
        list.splice(next, 0, key)
        tileOrderDraft = list
        commitTileDraft()
    }
    function setTileSize(key, sizeId) {
        const map = Object.assign({}, tileSizesDraft)
        map[key] = sizeId
        tileSizesDraft = map
        commitTileDraft()
    }
    function removeTile(key) {
        if (tileOrderDraft.length <= 1) return
        tileOrderDraft = tileOrderDraft.filter(k => k !== key)
        commitTileDraft()
    }
    function addTile(key) {
        if (tileOrderDraft.includes(key)) return
        tileOrderDraft = tileOrderDraft.concat([key])
        commitTileDraft()
    }
    function runPowerAction(actionId, destructive) {
        if (destructive && confirmPowerAction !== actionId) {
            confirmPowerAction = actionId
            return
        }
        confirmPowerAction = ""
        powerOpen = false
        hide()
        powerSession.run(actionId)
    }

    function showPanel() {
        devices = ""
        editMode = false
        powerOpen = false
        confirmPowerAction = ""
        syncTileDraft()
        refreshMediaArt(true)
        probePlayingSession()
        placeSelf()
        open()
        Qt.callLater(placeSelf)
    }
    function settings(page) {
        hide()
        Shell.open(host)
        if (Shell.editor) Shell.editor.page = page
    }
    function link(url) { hide(); Qt.openUrlExternally(url) }
    function action(key) {
        switch (key) {
        case "Wi-Fi": return wifi.available ? wifi.setEnabled(!wifi.enabled) : link("ms-settings:network-wifi")
        case "Bluetooth": return bt.setRadio(!bt.radioOn)
        case "Microphone": return mic.toggleMute()
        case "Do not disturb": return dnd.toggle("priority")
        case "Palette":
            panel.paletteOpen = !panel.paletteOpen
            return
        case "Screenshot": hide(); host.context.screenshot(); break
        case "Network": link("ms-settings:network-status"); break
        case "Display": link("ms-settings:display"); break
        }
    }

    AudioOutput { id: sound }
    AudioInput { id: mic }
    WifiNetworks { id: wifi; watching: panel.visible }
    NetworkConnections { id: net }
    BluetoothMonitor { id: bt; watching: panel.visible }
    DoNotDisturb { id: dnd }
    DisplayBrightness { id: light; window: panel.host?.Window.window; pollInterval: 5000 }
    NowPlaying {
        id: player
        objectName: "cc-media-source"
        positionInterval: panel.visible ? 1000 : 0
        onTitleChanged: panel.refreshMediaArt(false)
        onArtistChanged: panel.refreshMediaArt(false)
        onAppIdChanged: panel.refreshMediaArt(false)
    }
    readonly property bool hasMedia: player.available && !!(player.title || player.artist || player.playing)
    property bool mediaArtRefreshing: false
    property string lastMediaArtKey: ""
    property int mediaProbeRem: 0
    property int mediaProbeSteps: 0
    function refreshMediaArt(force) {
        const key = (player.title || "") + "|" + (player.artist || "") + "|" + (player.appId || "") + "|" + (player.thumbnail || "")
        if (!force && key === lastMediaArtKey) return
        lastMediaArtKey = key
        mediaArtRefreshing = true
        ccArtTimer.restart()
    }
    function probePlayingSession() {
        if (typeof player.switchSession !== "function") return
        const count = player.sessionCount ?? 0
        if (count <= 1 || (player.playing && (player.title || player.artist))) return
        mediaProbeRem = Math.min(count - 1, 6)
        mediaProbeSteps = 0
        ccSessionProbe.restart()
    }
    Timer { id: ccArtTimer; interval: 20; repeat: false; onTriggered: panel.mediaArtRefreshing = false }
    Timer {
        id: ccSessionProbe
        interval: 70
        repeat: false
        onTriggered: {
            if (typeof player.switchSession !== "function") return
            if (player.playing && (player.title || player.artist)) {
                panel.mediaProbeRem = 0; panel.mediaProbeSteps = 0; return
            }
            if (panel.mediaProbeRem > 0) {
                panel.mediaProbeRem -= 1; panel.mediaProbeSteps += 1
                player.switchSession(1); ccSessionProbe.restart()
            } else if (panel.mediaProbeSteps > 0) {
                const back = -panel.mediaProbeSteps; panel.mediaProbeSteps = 0
                if (player.title || player.artist) player.switchSession(back)
            }
        }
    }
    WeatherForecast { id: weather; locationId: "weather"; units: panel.weatherUnits; hideDecimal: true }
    PowerSession { id: powerSession }

    readonly property var quick: ({
        "Wi-Fi": ["\ue701", wifi.available ? (wifi.enabled ? net.primary.ssid || "On" : "Off") : "Settings", wifi.enabled],
        "Bluetooth": ["\ue702", bt.busy ? "Working…" : bt.radioOn ? "On" : "Off", bt.radioOn],
        "Microphone": ["\ue720", !mic.available ? "No input" : mic.muted ? "Muted" : "Live", mic.available && !mic.muted],
        "Do not disturb": ["\ue708", dnd.available ? dnd.active ? "On" : "Off" : "Unavailable", dnd.active],
        "Palette": ["\ue790", Skin.current.name, panel.paletteOpen],
        "Screenshot": ["\ue722", "Capture screen", false],
        "Network": ["\ue774", net.primary.name || "Connections", net.primary.connectivity === "internet"],
        "Display": ["\ue7f4", host?.screenName || "Primary", false]
    })

    component Key: Raised {
        look: panel.kit
        height: 32
    }
    component Level: Row {
        id: line
        required property string glyph
        required property string caption
        required property int level
        required property bool available
        property bool expanded: false
        signal adjust(int amount)
        signal toggle()
        signal expand()
        spacing: 10
        Key {
            width: 36; glyph: line.glyph; Accessible.name: line.caption
            enabled: line.available; onClicked: line.toggle()
        }
        BrutSlider {
            anchors.verticalCenter: parent.verticalCenter
            look: panel.kit; width: 224; enabled: line.available
            activeFocusOnTab: true; Accessible.name: line.caption
            from: 0; to: 100; stepSize: 1; value: line.level
            onMoved: line.adjust(Math.round(value))
        }
        Text {
            width: 46; anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignRight
            font: panel.kit.strongFont; color: panel.kit.text
            text: line.available ? line.level + "%" : "N/A"
        }
        Key {
            width: 34; glyph: line.expanded ? "\ue70e" : "\ue76c"
            fill: line.expanded ? panel.kit.yellow : panel.kit.face
            Accessible.name: line.caption + " options"
            onClicked: line.expand()
        }
    }

    // Offset shadow (floating mode only)
    Rectangle {
        visible: !panel.connected
        opacity: panel.reveal
        x: panel.kit.shadow; y: x
        width: 428
        height: panel.height - x
        radius: 16
        color: panel.kit.slab
        border.width: 2; border.color: panel.kit.ink
    }

    // Main surface (attaches flush to bar/frame edge when Skin.popupConnected)
    Rectangle {
        id: panelSurface
        opacity: panel.reveal
        width: 428
        height: panel.height - panel.shadowSize
        readonly property string edge: panel.host?.edge ?? "top"
        transform: Translate {
            x: panelSurface.edge === "left" ? (1 - panel.reveal) * -12 : panelSurface.edge === "right" ? (1 - panel.reveal) * 12 : 0
            y: panelSurface.edge === "top" ? (1 - panel.reveal) * -12 : panelSurface.edge === "bottom" ? (1 - panel.reveal) * 12 : 0
        }
        topLeftRadius: panel.connected && (edge === "top" || edge === "left" || panel.flushTop || panel.flushLeft) ? 0 : 16
        topRightRadius: panel.connected && (edge === "top" || edge === "right" || panel.flushTop || panel.flushRight) ? 0 : 16
        bottomLeftRadius: panel.connected && (edge === "bottom" || edge === "left" || panel.flushBottom || panel.flushLeft) ? 0 : 16
        bottomRightRadius: panel.connected && (edge === "bottom" || edge === "right" || panel.flushBottom || panel.flushRight) ? 0 : 16
        color: Qt.alpha(panel.kit.paper, Skin.popupOpacity)
        border.width: 2
        border.color: panel.kit.ink

        Rectangle {
            objectName: "card-connect-strip"
            visible: panel.connected
            color: panel.kit.accent
            x: panelSurface.edge === "right" ? panelSurface.width - 5 : 2
            y: panelSurface.edge === "bottom" ? panelSurface.height - 5 : 2
            width: (panelSurface.edge === "left" || panelSurface.edge === "right") ? 3 : Math.max(0, panelSurface.width - 4)
            height: (panelSurface.edge === "top" || panelSurface.edge === "bottom") ? 3 : Math.max(0, panelSurface.height - 4)
        }

        Flickable {
            id: ccScroll
            anchors.fill: parent
            anchors.margins: 14
            contentWidth: width
            contentHeight: content.implicitHeight + 8
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            ScrollBar.vertical: BrutScrollBar { look: panel.kit }
            SmoothWheel { flickable: ccScroll }

            Column {
                id: content
                x: 2; y: 2
                width: 380
                spacing: 12

                // Top header
                Item {
                    width: parent.width; height: 38
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 210
                        Text { text: "Control center"; font: panel.kit.titleFont; color: panel.kit.text }
                        Text {
                            width: parent.width
                            text: (panel.host?.screenName || "Primary") + "   /   " + (net.primary.ssid || net.primary.name || "Offline")
                            textFormat: Text.PlainText
                            font: panel.kit.smallFont; color: panel.kit.secondary; elide: Text.ElideRight
                        }
                    }
                    Row {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        Key {
                            objectName: "cc-power-btn"
                            width: 34; glyph: "\ue7e8"
                            fill: panel.powerOpen ? panel.kit.coral : panel.kit.face
                            Accessible.name: "Power options"
                            onClicked: {
                                panel.powerOpen = !panel.powerOpen
                                panel.confirmPowerAction = ""
                            }
                        }
                        Key {
                            objectName: "cc-edit-btn"
                            width: 34; glyph: panel.editMode ? "\ue73e" : "\ue70f"
                            fill: panel.editMode ? panel.kit.yellow : panel.kit.face
                            Accessible.name: panel.editMode ? "Finish editing tiles" : "Edit quick tiles inline"
                            onClicked: {
                                panel.editMode = !panel.editMode
                                if (panel.editMode) panel.syncTileDraft()
                            }
                        }
                        Key { width: 34; glyph: "\ue713"; Accessible.name: "Settings"; onClicked: panel.settings(0) }
                        Key { width: 34; glyph: "\ue711"; Accessible.name: "Close"; onClicked: panel.close() }
                    }
                }

                // Inline Power Actions Drawer
                Rectangle {
                    objectName: "cc-power-drawer"
                    visible: panel.powerOpen
                    width: parent.width
                    height: pwrCol.implicitHeight + 18
                    radius: 10
                    color: panel.kit.inset
                    border.width: 2; border.color: panel.kit.ink

                    Column {
                        id: pwrCol
                        x: 10; y: 9; width: parent.width - 20; spacing: 8

                        Item {
                            width: parent.width; height: 22
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Power actions"
                                font: panel.kit.strongFont; color: panel.kit.text
                            }
                            Text {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                text: panel.confirmPowerAction ? "Click again to confirm" : "Lock, sleep or restart"
                                font: panel.kit.smallFont
                                color: panel.confirmPowerAction ? panel.kit.coral : panel.kit.secondary
                            }
                        }

                        Flow {
                            width: parent.width; spacing: 6
                            Repeater {
                                model: [
                                    { id: "lock", label: "Lock", glyph: "\ue72e", color: "yellow", destructive: false },
                                    { id: "sleep", label: "Sleep", glyph: "\ue708", color: "sky", destructive: false },
                                    { id: "signout", label: "Sign out", glyph: "\uf3b1", color: "purple", destructive: true },
                                    { id: "restart", label: "Restart", glyph: "\ue777", color: "orange", destructive: true },
                                    { id: "shutdown", label: "Shut down", glyph: "\ue7e8", color: "coral", destructive: true }
                                ]
                                delegate: Key {
                                    required property var modelData
                                    objectName: "cc-power-" + modelData.id
                                    height: 30
                                    glyph: modelData.glyph; glyphSize: 13
                                    label: modelData.label
                                    fill: panel.confirmPowerAction === modelData.id
                                        ? panel.kit.danger
                                        : (panel.kit[modelData.color] ?? panel.kit.face)
                                    onClicked: panel.runPowerAction(modelData.id, modelData.destructive)
                                }
                            }
                        }

                        // Inline destructive action confirmation strip
                        Rectangle {
                            objectName: "cc-power-confirm"
                            visible: panel.confirmPowerAction !== ""
                            width: parent.width; height: 38; radius: 8
                            color: panel.kit.paper
                            border.width: 2; border.color: panel.kit.ink
                            Text {
                                x: 10; anchors.verticalCenter: parent.verticalCenter
                                text: "Confirm " + panel.confirmPowerAction + "?"
                                font: panel.kit.strongFont; color: panel.kit.text
                            }
                            Row {
                                anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                spacing: 6
                                Key {
                                    height: 26; label: "Cancel"
                                    onClicked: panel.confirmPowerAction = ""
                                }
                                Key {
                                    objectName: "cc-power-confirm-go"
                                    height: 26; label: "Confirm"
                                    fill: panel.kit.coral
                                    onClicked: panel.runPowerAction(panel.confirmPowerAction, false)
                                }
                            }
                        }
                    }
                }

                // Speaker slider + inline expandable output devices
                Level {
                    glyph: sound.muted ? "\ue74f" : "\ue767"
                    caption: "Speaker"
                    level: sound.volume
                    available: sound.available
                    expanded: panel.devices === "Speaker"
                    onToggle: sound.toggleMute()
                    onAdjust: amount => sound.setVolume(amount)
                    onExpand: panel.devices = panel.devices === "Speaker" ? "" : "Speaker"
                }

                Rectangle {
                    visible: panel.devices === "Speaker"
                    width: parent.width
                    height: devCol.implicitHeight + 16
                    radius: 10
                    color: panel.kit.inset
                    border.width: 2; border.color: panel.kit.ink
                    Column {
                        id: devCol
                        x: 10; y: 8; width: parent.width - 20; spacing: 6
                        Item {
                            width: parent.width; height: 22
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "Output devices"; font: panel.kit.smallFont; color: panel.kit.secondary }
                            Key {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                height: 22; label: "Sound settings"
                                onClicked: panel.link("ms-settings:sound")
                            }
                        }
                        Repeater {
                            model: sound.devices
                            delegate: Key {
                                required property var modelData
                                width: parent.width - 3; height: 30
                                label: (modelData.current ? "✓  " : "") + (modelData.name ?? "")
                                fill: modelData.current ? panel.kit.green : panel.kit.face
                                onClicked: sound.setDevice(modelData.id)
                            }
                        }
                    }
                }

                // Brightness slider
                Level {
                    glyph: "\ue706"
                    caption: "Brightness"
                    level: light.brightness
                    available: light.available
                    onToggle: panel.link("ms-settings:display")
                    onAdjust: amount => light.setBrightness(amount)
                    onExpand: panel.link("ms-settings:display")
                }

                // Direct Inline Tile Editor (shown when editMode is active)
                Rectangle {
                    objectName: "cc-inline-editor"
                    visible: panel.editMode
                    width: parent.width
                    height: edCol.implicitHeight + 20
                    radius: 10
                    color: panel.kit.inset
                    border.width: 2; border.color: panel.kit.ink

                    Column {
                        id: edCol
                        x: 10; y: 10; width: parent.width - 20; spacing: 8

                        Item {
                            width: parent.width; height: 28
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Text { text: "Edit quick tiles"; font: panel.kit.strongFont; color: panel.kit.text }
                                Text { text: "Reorder, resize (S / M / W), hide or add tiles directly"; font: panel.kit.smallFont; color: panel.kit.secondary }
                            }
                            Key {
                                objectName: "cc-edit-done"
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                height: 26; label: "Done"; fill: panel.kit.green
                                onClicked: panel.editMode = false
                            }
                        }

                        Column {
                            width: parent.width; spacing: 6
                            Repeater {
                                model: panel.tileOrderDraft
                                delegate: Rectangle {
                                    id: edRow
                                    required property string modelData
                                    required property int index
                                    readonly property string sz: panel.tileSizesDraft[modelData] || "standard"
                                    objectName: "cc-edit-row-" + modelData
                                    width: parent.width; height: 38; radius: 8
                                    color: panel.kit.face
                                    border.width: 2; border.color: panel.kit.ink

                                    Row {
                                        x: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                        Text {
                                            text: panel.quick[edRow.modelData]?.[0] ?? ""
                                            font.family: panel.kit.iconFont.family; font.pixelSize: 14
                                            color: panel.kit.text; anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Text {
                                            width: 112; elide: Text.ElideRight
                                            text: edRow.modelData
                                            font: panel.kit.strongFont; color: panel.kit.text
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    Row {
                                        anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                        spacing: 4
                                        Key {
                                            objectName: "cc-tile-up-" + edRow.modelData
                                            width: 26; height: 26; label: "↑"
                                            enabled: edRow.index > 0
                                            onClicked: panel.moveTile(edRow.modelData, -1)
                                        }
                                        Key {
                                            objectName: "cc-tile-down-" + edRow.modelData
                                            width: 26; height: 26; label: "↓"
                                            enabled: edRow.index < panel.tileOrderDraft.length - 1
                                            onClicked: panel.moveTile(edRow.modelData, 1)
                                        }
                                        Repeater {
                                            model: [
                                                { id: "compact", lbl: "S" },
                                                { id: "standard", lbl: "M" },
                                                { id: "wide", lbl: "W" }
                                            ]
                                            delegate: Key {
                                                required property var modelData
                                                objectName: "cc-tile-size-" + edRow.modelData + "-" + modelData.id
                                                width: 26; height: 26; label: modelData.lbl
                                                fill: edRow.sz === modelData.id ? panel.kit.yellow : panel.kit.paper
                                                onClicked: panel.setTileSize(edRow.modelData, modelData.id)
                                            }
                                        }
                                        Key {
                                            objectName: "cc-tile-remove-" + edRow.modelData
                                            width: 26; height: 26; label: "×"
                                            fill: panel.kit.coral
                                            enabled: panel.tileOrderDraft.length > 1
                                            onClicked: panel.removeTile(edRow.modelData)
                                        }
                                    }
                                }
                            }
                        }

                        // Add back hidden tiles
                        Column {
                            visible: panel.hiddenTiles.length > 0
                            width: parent.width; spacing: 6
                            Text { text: "Add tile"; font: panel.kit.smallFont; color: panel.kit.secondary }
                            Flow {
                                width: parent.width; spacing: 6
                                Repeater {
                                    model: panel.hiddenTiles
                                    delegate: Key {
                                        required property string modelData
                                        objectName: "cc-tile-add-" + modelData
                                        height: 28; label: "+ " + modelData
                                        fill: panel.kit.accent
                                        onClicked: panel.addTile(modelData)
                                    }
                                }
                            }
                        }
                    }
                }

                // Customizable Quick Tiles Grid
                Flow {
                    visible: !panel.editMode
                    width: parent.width
                    spacing: 10
                    Repeater {
                        model: panel.tileOrderDraft
                        delegate: AbstractButton {
                            id: tile
                            required property string modelData
                            readonly property var info: panel.quick[modelData]
                            readonly property string szName: panel.tileSizesDraft[modelData] || "standard"
                            readonly property int span: szName === "compact" ? 1 : szName === "wide" ? 4 : 2
                            objectName: "control-" + modelData
                            width: Math.floor((380 + 10) * span / 4) - 10
                            height: 58
                            ToolTip.visible: hovered && span === 1
                            ToolTip.text: Accessible.name
                            ToolTip.delay: 350
                            Accessible.name: modelData + " " + info[1]
                            enabled: modelData === "Microphone" ? mic.available : modelData === "Do not disturb" ? dnd.available : true
                            opacity: enabled ? 1 : 0.55
                            onClicked: panel.action(modelData)
                            background: Rectangle {
                                x: 3; y: 3; radius: 10; color: panel.kit.ink
                            }
                            contentItem: Rectangle {
                                radius: 10
                                color: tile.info[2] ? panel.kit.green : panel.kit.face
                                border.width: tile.hovered || tile.activeFocus ? 3 : 2
                                border.color: panel.kit.ink
                                transform: Translate {
                                    x: tile.down ? 2 : tile.hovered ? -1 : 0; y: x
                                    Behavior on x { NumberAnimation { duration: Motion.ms(85) } }
                                }
                                Behavior on color { ColorAnimation { duration: Motion.ms(120) } }
                                readonly property color ink: tile.info[2] ? panel.kit.onFill : panel.kit.text
                                Text {
                                    x: tile.span === 1 ? (parent.width - width) / 2 : 12
                                    y: tile.span === 1 ? 7 : (parent.height - height) / 2
                                    text: tile.info[0]; font.family: panel.kit.iconFont.family
                                    font.pixelSize: 18; color: parent.ink
                                }
                                Text {
                                    visible: tile.span === 1
                                    anchors.horizontalCenter: parent.horizontalCenter; y: 33
                                    text: tile.modelData === "Do not disturb" ? "DND" : tile.modelData === "Microphone" ? "Mic" : tile.modelData
                                    font: panel.kit.smallFont; color: parent.ink
                                }
                                Column {
                                    visible: tile.span > 1
                                    x: 42; anchors.verticalCenter: parent.verticalCenter
                                    Text { text: tile.modelData; color: parent.parent.ink; font: panel.kit.strongFont }
                                    Text { width: tile.width - 54; text: tile.info[1]; textFormat: Text.PlainText; elide: Text.ElideRight; color: parent.parent.ink; font: panel.kit.smallFont }
                                }
                            }
                        }
                    }
                }

                // Inline collapsible Palette chooser (opened by clicking the Palette tile)
                Rectangle {
                    objectName: "cc-palette-chooser"
                    visible: panel.paletteOpen
                    width: parent.width
                    height: palCol.implicitHeight + 20
                    radius: 10
                    color: panel.kit.inset
                    border.width: 2; border.color: panel.kit.ink

                    Column {
                        id: palCol
                        x: 10; y: 10; width: parent.width - 20; spacing: 8
                        Item {
                            width: parent.width; height: 26
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Palette  ·  " + Skin.current.name
                                font: panel.kit.strongFont; color: panel.kit.text
                            }
                            Row {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                spacing: 6
                                Key {
                                    height: 24; label: Shell.matugen.busy ? "Working…" : "Matugen"
                                    fill: panel.kit.purple; enabled: !Shell.matugen.busy
                                    onClicked: Shell.matugen.generate()
                                }
                                Key {
                                    height: 24; label: "Done"
                                    onClicked: panel.paletteOpen = false
                                }
                            }
                        }
                        Flow {
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: Skin.themes
                                delegate: AbstractButton {
                                    id: swatchBtn
                                    required property var modelData
                                    readonly property bool active: Skin.current.id === modelData.id
                                    objectName: "cc-palette-" + modelData.id
                                    width: 118
                                    height: 40; padding: 0
                                    Accessible.name: "Palette " + modelData.name
                                    onClicked: Skin.select(modelData.id)

                                    background: Rectangle {
                                        radius: 7
                                        color: swatchBtn.modelData.paper
                                        border.color: swatchBtn.active ? panel.kit.yellow : swatchBtn.modelData.ink
                                        border.width: swatchBtn.active || swatchBtn.hovered || swatchBtn.activeFocus ? 3 : 2
                                    }
                                    contentItem: Item {
                                        Column {
                                            anchors.fill: parent; anchors.margins: 5; spacing: 2
                                            Row {
                                                spacing: 4
                                                Repeater {
                                                    model: [swatchBtn.modelData.accent, swatchBtn.modelData.green, swatchBtn.modelData.pink, swatchBtn.modelData.yellow]
                                                    delegate: Rectangle {
                                                        required property color modelData
                                                        width: 9; height: 7; radius: 2
                                                        color: modelData
                                                        border.width: 1; border.color: swatchBtn.modelData.ink
                                                    }
                                                }
                                            }
                                            Text {
                                                width: parent.width; elide: Text.ElideRight
                                                text: swatchBtn.modelData.name; textFormat: Text.PlainText
                                                font.family: "Segoe UI"; font.pixelSize: 10
                                                font.weight: swatchBtn.active ? Font.Black : Font.Bold
                                                color: swatchBtn.modelData.text
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Weather card (adapts cleanly to dark / Matugen themes!)
                Rectangle {
                    id: ccWeatherCard
                    objectName: "cc-weather-card"
                    readonly property color cardFill: Skin.isDark ? Qt.tint(panel.kit.face, Qt.alpha(panel.kit.accent, 0.16)) : panel.kit.sky
                    readonly property color cardFg: Skin.isDark ? panel.kit.text : panel.kit.onFill
                    width: parent.width
                    height: ccWeatherCol.implicitHeight + 18
                    radius: 10
                    color: cardFill
                    border.width: 2; border.color: panel.kit.ink

                    Column {
                        id: ccWeatherCol
                        x: 12; y: 9; width: parent.width - 24; spacing: 8
                        Item {
                            width: parent.width; height: 48
                            Row {
                                anchors.verticalCenter: parent.verticalCenter; spacing: 10
                                Image {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 40; height: 40; sourceSize: Qt.size(80, 80)
                                    source: panel.weatherIcon(weather.condition)
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: weather.ready ? (weather.values.temp ?? "--") : "--"
                                    font.family: "Segoe UI"; font.pixelSize: 26; font.weight: Font.Black
                                    color: ccWeatherCard.cardFg
                                }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter; width: 164; spacing: 1
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: weather.hasLocation ? (weather.location.name || "Weather") : "Weather"
                                        textFormat: Text.PlainText; font: panel.kit.strongFont; color: ccWeatherCard.cardFg
                                    }
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: weather.ready
                                            ? ((weather.values.condition_text ?? "") + "  ·  H " + (weather.values.max_temp ?? "") + " L " + (weather.values.min_temp ?? ""))
                                            : (weather.hasLocation ? "Loading forecast…" : "Choose a city")
                                        textFormat: Text.PlainText; font: panel.kit.smallFont; color: ccWeatherCard.cardFg; opacity: 0.88
                                    }
                                }
                            }
                            Key {
                                objectName: "cc-weather-city-btn"
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                height: 28; label: panel.weatherSearchOpen ? "Done" : (weather.hasLocation ? "City" : "Set")
                                fill: panel.kit.face
                                onClicked: {
                                    panel.weatherSearchOpen = !panel.weatherSearchOpen
                                    if (panel.weatherSearchOpen) ccCityInput.forceActiveFocus()
                                }
                            }
                        }
                        Column {
                            visible: panel.weatherSearchOpen; width: parent.width; spacing: 6
                            BrutField {
                                id: ccCityInput; objectName: "cc-weather-input"
                                width: parent.width; look: panel.kit; placeholderText: "Type a city name…"
                                Accessible.name: "Weather city search"
                                onTextChanged: weather.search(text)
                            }
                            Repeater {
                                model: weather.searchResults.slice(0, 3)
                                delegate: Key {
                                    required property var modelData
                                    width: parent.width - 3; height: 28
                                    label: modelData.country ? modelData.name + ", " + modelData.country : modelData.name
                                    onClicked: { weather.setLocation(modelData); panel.weatherSearchOpen = false; ccCityInput.text = "" }
                                }
                            }
                        }
                    }
                }

                // Now Playing card (auto-adapts to dark/Matugen themes, live non-cached art, multi-session switcher)
                Rectangle {
                    id: ccMediaCard
                    objectName: "cc-media-card"
                    readonly property color cardBg: Skin.isDark ? panel.kit.face : panel.kit.pink
                    readonly property color cardFg: Skin.isDark ? panel.kit.text : panel.kit.onFill
                    readonly property color cardSub: Skin.isDark ? panel.kit.secondary : panel.kit.onFill
                    width: parent.width; height: (player.sessionCount ?? 0) > 1 ? 82 : 70; radius: 10
                    color: cardBg; border.width: 2; border.color: panel.kit.ink
                    visible: panel.hasMedia

                    WheelHandler {
                        onWheel: event => {
                            const delta = event.angleDelta.y || event.angleDelta.x
                            if (delta !== 0 && typeof player.switchSession === "function")
                                player.switchSession(delta > 0 ? -1 : 1)
                        }
                    }

                    Rectangle {
                        x: 10; anchors.verticalCenter: parent.verticalCenter
                        width: 52; height: 52; radius: 8
                        color: panel.kit.inset; border.width: 2; border.color: panel.kit.ink; clip: true
                        Image {
                            objectName: "cc-media-thumb"
                            anchors.fill: parent
                            cache: false
                            // Keep YASB media art on the GUI thread to avoid a Qt image lock / Python GIL deadlock.
                            asynchronous: false
                            source: panel.hasMedia && !panel.mediaArtRefreshing ? player.thumbnail : ""
                            fillMode: Image.PreserveAspectCrop
                            Text {
                                visible: parent.status !== Image.Ready; anchors.centerIn: parent
                                text: "\ue8d6"; font.family: panel.kit.iconFont.family; font.pixelSize: 22; color: panel.kit.text
                            }
                        }
                    }
                    Column {
                        x: 72; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                        Row {
                            visible: (player.sessionCount ?? 0) > 1
                            spacing: 6
                            Text {
                                text: (player.appName || "Media") + "  ·  " + (player.sessionCount ?? 1) + " sources"
                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                color: ccMediaCard.cardSub
                            }
                            Text {
                                objectName: "cc-media-switch"
                                text: "Switch ↻"
                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                color: panel.kit.accent
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: if (typeof player.switchSession === "function") player.switchSession(1)
                                }
                            }
                        }
                        Text { width: 166; text: player.title || player.appName || ""; textFormat: Text.PlainText; color: ccMediaCard.cardFg; elide: Text.ElideRight; font: panel.kit.strongFont }
                        Text { width: 166; text: player.artist || player.appName || ""; textFormat: Text.PlainText; color: ccMediaCard.cardSub; opacity: Skin.isDark ? 1 : 0.86; elide: Text.ElideRight; font: panel.kit.smallFont }
                    }
                    Row {
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 8
                        Key { width: 32; glyph: "\uf8ac"; enabled: player.canPrevious; Accessible.name: "Previous"; onClicked: player.previous() }
                        Key { width: 32; glyph: player.playing ? "\uf8ae" : "\uf5b0"; fill: player.playing ? panel.kit.accent : panel.kit.face; enabled: player.canPlayPause; Accessible.name: "Play or pause"; onClicked: player.playPause() }
                        Key { width: 32; glyph: "\uf8ad"; enabled: player.canNext; Accessible.name: "Next"; onClicked: player.next() }
                    }
                }
            }
        }
    }
    onHeightChanged: if (visible) placeSelf()
}
