pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import Yasb
import Yasb.Bar
import Yasb.Common
import "../../shell/BrutKit"
import "../../shell/BrutShell"
import "../../shell/BrutShell/components"
import "../../shell/BrutSkin"
import "../../shell/BrutShell/Model.js" as Model
import "../Media"
import "../Weather/WeatherIcons.js" as WeatherIcons

// Clean single-view Neo-Brutalist Control Center popup (reverted from tabbed hub).
// Provides Speaker & Brightness sliders with inline device picker, customizable Quick Tiles,
// inline Palette chooser, Weather card, and Now Playing controls.
MotionPopup {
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
    property string expandedTile: ""
    property bool paletteOpen: false
    property bool weatherSearchOpen: false
    property string editError: ""
    property bool editMode: false
    property string dragTileKey: ""
    property int dragSourceIndex: -1
    property int dragTargetIndex: -1
    property real dragCursorX: 0
    property real dragCursorY: 0
    property real dragGrabX: 0
    property real dragGrabY: 0
    property real dragTileW: 186
    property real dragTileH: 76
    property var tileOrderDraft: Model.tileOrder(Shell.state ?? {})
    property var tileSizesDraft: Model.copy(Shell.state?.tileSizes ?? {})
    readonly property var hiddenTiles: Model.quickTiles.filter(k => !tileOrderDraft.includes(k))
    readonly property var tileRows: {
        const rows = []
        let cur = []
        let used = 0
        for (let i = 0; i < tileOrderDraft.length; ++i) {
            const key = tileOrderDraft[i]
            const span = Model.tileSpan({tileSizes: tileSizesDraft}, key)
            if (cur.length > 0 && used + span > 4) {
                rows.push(cur)
                cur = []
                used = 0
            }
            cur.push({ key: key, span: span, index: i })
            used += span
            if (used >= 4) {
                rows.push(cur)
                cur = []
                used = 0
            }
        }
        if (cur.length > 0) rows.push(cur)
        return rows
    }
    readonly property var activeDevice: devices === "Microphone" ? mic : sound
    readonly property string weatherUnits: panel.host?.spec?.settings?.Weather?.units
        ?? panel.host?.spec?.settings?.BrutClock?.units ?? "metric"
    readonly property var menuCfg: (panel.anchor && panel.anchor.settings) ? panel.anchor.settings : null
    readonly property bool showMenuPower: menuCfg?.menuPower !== false
    readonly property bool showMenuSpeaker: menuCfg?.menuSpeaker !== false
    readonly property bool showMenuBrightness: menuCfg?.menuBrightness !== false
    readonly property bool showMenuTiles: menuCfg?.menuTiles !== false
    readonly property bool showMenuWeather: menuCfg?.menuWeather !== false
    readonly property bool showMenuMedia: menuCfg?.menuMedia !== false

    property bool flushLeft: false
    property bool flushRight: false
    property bool flushTop: false
    property bool flushBottom: false
    title: "Control center"
    width: 414 + shadowSize
    height: Math.min(content.implicitHeight + 36, Math.max(340, (display?.height ?? 800) - (connected ? 48 : 110))) + shadowSize
    backdropItem: panelSurface

    function placeSelf() {
        Shell.placePopup(panel, anchor, host, anchor === host ? "right" : "center")
    }

    function syncTileDraft() {
        tileOrderDraft = Model.tileOrder(Shell.state ?? {})
        tileSizesDraft = Model.copy(Shell.state?.tileSizes ?? {})
    }
    function commitTileDraft() {
        const error = Shell.saveQuickTiles(tileOrderDraft, tileSizesDraft)
        if (error) {
            syncTileDraft()
            editError = error
        } else {
            editError = ""
        }
    }
    function reorderTile(key, targetIndex) {
        const list = tileOrderDraft.slice()
        const from = list.indexOf(key)
        const to = Math.max(0, Math.min(list.length - 1, Math.round(targetIndex)))
        if (from < 0 || from === to) return false
        list.splice(from, 1)
        list.splice(to, 0, key)
        tileOrderDraft = list
        commitTileDraft()
        return true
    }
    function moveFocusedTile(key, index) {
        if (!reorderTile(key, index)) return
        Qt.callLater(() => {
            for (let i = 0; i < rowRepeater.count; ++i) {
                const row = rowRepeater.itemAt(i)
                const pos = row.rowKeys.indexOf(key)
                if (pos >= 0) row.buttons.itemAt(pos).forceActiveFocus()
            }
        })
    }
    function cancelDrag() {
        dragTileKey = ""
        dragSourceIndex = -1
        dragTargetIndex = -1
    }
    function hitTestTileIndex(gx, gy) {
        let closest = dragSourceIndex
        let distance = Infinity
        for (let i = 0; i < rowRepeater.count; ++i) {
            const buttons = rowRepeater.itemAt(i).buttons
            for (let j = 0; j < buttons.count; ++j) {
                const button = buttons.itemAt(j)
                const pos = button.mapFromItem(tileGrid, gx, gy)
                const dx = Math.max(0, -pos.x, pos.x - button.width)
                const dy = Math.max(0, -pos.y, pos.y - button.height)
                if (dx === 0 && dy === 0) return button.tileIndex
                if (dx * dx + dy * dy < distance) {
                    closest = button.tileIndex
                    distance = dx * dx + dy * dy
                }
            }
        }
        return closest
    }

    // Keep the grabbed point under the cursor while scrolling a tall grid.
    Timer {
        interval: 16
        repeat: true
        running: panel.dragTileKey !== ""
        onTriggered: {
            const y = tileGrid.mapToItem(ccScroll, panel.dragCursorX, panel.dragCursorY).y
            const delta = y < 32 ? -8 : y > ccScroll.height - 32 ? 8 : 0
            if (!delta) return
            const before = ccScroll.contentY
            ccScroll.contentY = Math.max(0, Math.min(ccScroll.contentHeight - ccScroll.height, before + delta))
            panel.dragCursorY += ccScroll.contentY - before
            panel.dragTargetIndex = panel.hitTestTileIndex(panel.dragCursorX, panel.dragCursorY)
        }
    }
    onEditModeChanged: {
        cancelDrag()
        if (editMode) {
            editError = ""
            expandedTile = ""
            paletteOpen = false
            devices = ""
            syncTileDraft()
        }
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

    function showPanel() {
        devices = ""
        expandedTile = ""
        paletteOpen = false
        editMode = false
        cancelDrag()
        syncTileDraft()
        refreshMediaArt(true)
        probePlayingSession()
        placeSelf()
        open()
        Qt.callLater(placeSelf)
    }
    function toggleExpandTile(key) {
        paletteOpen = false
        expandedTile = expandedTile === key ? "" : key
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
            panel.expandedTile = ""
            panel.paletteOpen = !panel.paletteOpen
            return
        case "Screenshot": hide(); Shell.captureScreenshot(host); break
        case "Network": link("ms-settings:network-status"); break
        case "Display": toggleExpandTile("Display"); break
        case "Accessibility": toggleExpandTile("Accessibility"); break
        case "Airplane mode": Shell.systemQuick.toggleAirplane(wifi, bt); break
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
        readonly property PreferredPlayer selection: PreferredPlayer { sourcePlayer: player }
        objectName: "cc-media-source"
        positionInterval: panel.visible ? 1000 : 0
        onTitleChanged: panel.refreshMediaArt(false)
        onArtistChanged: panel.refreshMediaArt(false)
        onAppIdChanged: panel.refreshMediaArt(false)
    }
    readonly property bool hasMedia: player.available && player.selection.allowPlayback && !!(player.title || player.artist || player.playing)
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
        if (player.selection.preferred || typeof player.switchSession !== "function") return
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
            if (player.selection.preferred || typeof player.switchSession !== "function") return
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

    readonly property var quick: ({
        "Wi-Fi": ["\ue701", wifi.available ? (wifi.enabled ? net.primary.ssid || "On" : "Off") : "Settings", wifi.enabled],
        "Bluetooth": ["\ue702", bt.busy ? "Working…" : bt.radioOn ? "On" : "Off", bt.radioOn],
        "Microphone": ["\ue720", !mic.available ? "No input" : mic.muted ? "Muted" : "Live", mic.available && !mic.muted],
        "Do not disturb": ["\ue708", dnd.available ? dnd.active ? "On" : "Off" : "Unavailable", dnd.active],
        "Palette": ["\ue790", Skin.current.name, panel.paletteOpen],
        "Screenshot": ["\ue722", Model.screenshotSettings(Shell.state).label, false],
        "Network": ["\ue774", net.primary.name || "Connections", net.primary.connectivity === "internet"],
        "Display": ["\ue7f4", Shell.systemQuick.displayModeLabel(), panel.expandedTile === "Display"],
        "Accessibility": ["\ue776", Shell.systemQuick.activeAccessibilityCount() > 0 ? (Shell.systemQuick.activeAccessibilityCount() + " active") : "Windows Accessibility tools", panel.expandedTile === "Accessibility" || Shell.systemQuick.activeAccessibilityCount() > 0],
        "Airplane mode": ["\ue709", (Shell.systemQuick.airplaneActive || Shell.systemQuick.airplaneOs) ? "On" : "Off", Shell.systemQuick.airplaneActive || Shell.systemQuick.airplaneOs]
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
        width: parent.width
        spacing: 10
        Key {
            width: 36; glyph: line.glyph; Accessible.name: line.caption
            enabled: line.available; onClicked: line.toggle()
        }
        BrutSlider {
            anchors.verticalCenter: parent.verticalCenter
            look: panel.kit; width: Math.max(80, line.width - 36 - 46 - 34 - 30 - 3); enabled: line.available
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
        x: panel.kit.shadow; y: x
        width: 414
        height: panel.height - x
        radius: 16
        color: panel.kit.slab
        border.width: 2; border.color: panel.kit.ink
    }

    // Main surface (attaches flush to bar/frame edge when Skin.popupConnected)
    Rectangle {
        id: panelSurface
        width: 414
        height: panel.height - panel.shadowSize
        radius: 16
        readonly property string edge: panel.host?.edge ?? "top"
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
            objectName: "cc-scroll"
            anchors.fill: parent
            anchors.margins: 14
            contentWidth: width
            contentHeight: content.implicitHeight + 8
            boundsBehavior: Flickable.StopAtBounds
            interactive: panel.dragTileKey === ""
            clip: true
            ScrollBar.vertical: BrutScrollBar {
                look: panel.kit
                parent: panelSurface
                anchors { right: parent.right; top: ccScroll.top; bottom: ccScroll.bottom; rightMargin: 2 }
                width: 12
            }
            SmoothWheel { flickable: ccScroll }

            Column {
                id: content
                x: 2; y: 2
                width: ccScroll.width - 2 * x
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
                        anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        Key {
                            objectName: "cc-power-btn"
                            visible: panel.showMenuPower
                            width: 34; glyph: "\ue7e8"
                            fill: panel.kit.coral
                            Accessible.name: "Power menu"
                            onClicked: {
                                const targetBar = panel.host
                                panel.hide()
                                Shell.openPowerMenu(targetBar)
                            }
                        }
                        Key {
                            objectName: "cc-edit-btn"
                            visible: panel.showMenuTiles
                            width: 34; glyph: panel.editMode ? "\ue73e" : "\ue70f"
                            fill: panel.editMode ? panel.kit.yellow : panel.kit.face
                            Accessible.name: panel.editMode ? "Finish editing tiles" : "Edit quick tiles inline"
                            onClicked: {
                                panel.editMode = !panel.editMode
                            }
                        }
                        Key { width: 34; glyph: "\ue713"; Accessible.name: "Settings"; onClicked: panel.settings(0) }
                        Key { width: 34; glyph: "\ue711"; Accessible.name: "Close"; onClicked: panel.close() }
                    }
                }

                // Speaker slider + smooth inline collapsible output devices
                Column {
                    visible: panel.showMenuSpeaker
                    width: parent.width
                    spacing: 0

                    Level {
                        objectName: "cc-speaker-row"
                        glyph: sound.muted ? "\ue74f" : "\ue767"
                        caption: "Speaker"
                        level: sound.volume
                        available: sound.available
                        expanded: panel.devices === "Speaker"
                        onToggle: sound.toggleMute()
                        onAdjust: amount => sound.setVolume(amount)
                        onExpand: panel.devices = panel.devices === "Speaker" ? "" : "Speaker"
                    }

                    Item {
                        id: speakerDevWrap
                        readonly property bool isOpen: panel.showMenuSpeaker && panel.devices === "Speaker"
                        width: parent.width
                        height: isOpen ? (speakerDevBox.implicitHeight + 10) : 0
                        opacity: isOpen ? 1.0 : 0.0
                        visible: isOpen || height > 0.5
                        clip: true
                        Behavior on height { NumberAnimation { duration: Motion.ms(210); easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: Motion.ms(160); easing.type: Easing.OutCubic } }

                        Rectangle {
                            id: speakerDevBox
                            y: 10
                            width: parent.width
                            implicitHeight: devCol.implicitHeight + 16
                            height: implicitHeight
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
                                    model: speakerDevWrap.visible ? sound.devices : []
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
                    }
                }

                // Brightness slider
                Level {
                    objectName: "cc-brightness-row"
                    visible: panel.showMenuBrightness
                    glyph: "\ue706"
                    caption: "Brightness"
                    level: light.brightness
                    available: light.available
                    onToggle: panel.link("ms-settings:display")
                    onAdjust: amount => light.setBrightness(amount)
                    onExpand: panel.link("ms-settings:display")
                }

                // Compact collapsible Edit Mode banner (tiles stay directly draggable & resizable on the live grid below)
                Item {
                    id: editBannerWrap
                    readonly property bool isOpen: panel.showMenuTiles && panel.editMode
                    width: parent.width
                    height: isOpen ? editBanner.implicitHeight : 0
                    opacity: isOpen ? 1.0 : 0.0
                    visible: isOpen || height > 0.5
                    clip: true
                    Behavior on height { NumberAnimation { duration: Motion.ms(180); easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Motion.ms(140); easing.type: Easing.OutCubic } }

                    Rectangle {
                        id: editBanner
                        objectName: "cc-inline-editor"
                        width: parent.width
                        implicitHeight: edHeader.implicitHeight + 16
                        height: implicitHeight
                        radius: 10
                        color: panel.kit.inset
                        border.width: 2; border.color: panel.kit.ink

                        Item {
                            id: edHeader
                            x: 12; y: 8
                            width: parent.width - 24
                            implicitHeight: Math.max(edHintCol.implicitHeight, 28)
                            height: implicitHeight

                            Column {
                                id: edHintCol
                                width: parent.width - 68
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Text { text: "Edit quick tiles"; font: panel.kit.strongFont; color: panel.kit.text }
                                Text {
                                    width: parent.width; wrapMode: Text.WordWrap
                                    text: panel.editError || "Drag or use ← → to reorder · Pick S, M or W to resize"
                                    font: panel.kit.smallFont; color: panel.kit.secondary
                                }
                            }
                            Key {
                                objectName: "cc-edit-done"
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                height: 26; label: "Done"; fill: panel.kit.green
                                onClicked: panel.editMode = false
                            }
                        }
                    }
                }

                // Customizable Quick Tiles Grid (row-based for inline drawers + direct WYSIWYG drag & resize in edit mode)
                Item {
                    id: tileGridHost
                    visible: panel.showMenuTiles
                    width: parent.width
                    implicitHeight: tileGrid.implicitHeight
                    height: implicitHeight

                    Column {
                        id: tileGrid
                        objectName: "cc-tiles-grid"
                        width: parent.width
                        spacing: 10

                        Repeater {
                            id: rowRepeater
                            model: panel.tileRows
                            delegate: Column {
                                id: tileRowBox
                                property alias buttons: tileRepeater
                                required property var modelData
                                readonly property var rowKeys: modelData.map(it => it.key)
                                width: tileGrid.width
                                spacing: 0

                                Row {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        id: tileRepeater
                                        model: tileRowBox.modelData
                                        delegate: AbstractButton {
                                            id: tile
                                            required property var modelData
                                            readonly property string tileKey: modelData.key
                                            readonly property int span: modelData.span
                                            readonly property int tileIndex: modelData.index
                                            readonly property string szName: Model.tileSize({tileSizes: panel.tileSizesDraft}, tileKey)
                                            readonly property var info: panel.quick[tileKey]
                                            readonly property bool isDragged: panel.editMode && panel.dragTileKey === tileKey
                                            readonly property bool isDropTarget: panel.editMode && panel.dragTileKey !== "" && panel.dragTileKey !== tileKey && panel.dragTargetIndex === tileIndex
                                            readonly property bool dropAfter: isDropTarget && panel.dragSourceIndex < tileIndex
                                            readonly property string shortTitle: tileKey === "Do not disturb" ? "DND"
                                                : tileKey === "Microphone" ? "Mic"
                                                : tileKey === "Accessibility" ? "Access"
                                                : tileKey === "Airplane mode" ? "Plane"
                                                : tileKey === "Screenshot" ? "Shot"
                                                : tileKey === "Bluetooth" ? "BT"
                                                : tileKey
                                            objectName: "control-" + tileKey
                                            width: Math.floor((tileGrid.width + 10) * span / 4) - 10
                                            height: panel.editMode ? 76 : 58
                                            Behavior on height { NumberAnimation { duration: Motion.ms(180); easing.type: Easing.OutCubic } }
                                            ToolTip.visible: !panel.editMode && hovered && span === 1
                                            ToolTip.text: Accessible.name
                                            ToolTip.delay: 350
                                            Accessible.name: tileKey + " " + info[1]
                                            enabled: panel.editMode ? true : (tileKey === "Microphone" ? mic.available : tileKey === "Do not disturb" ? dnd.available : true)
                                            opacity: isDragged ? 0.35 : (enabled ? 1 : 0.55)
                                            Keys.onLeftPressed: event => {
                                                event.accepted = panel.editMode
                                                if (event.accepted) panel.moveFocusedTile(tileKey, tileIndex - 1)
                                            }
                                            Keys.onRightPressed: event => {
                                                event.accepted = panel.editMode
                                                if (event.accepted) panel.moveFocusedTile(tileKey, tileIndex + 1)
                                            }
                                            onClicked: if (!panel.editMode) panel.action(tileKey)

                                            background: Rectangle {
                                                visible: !tile.isDragged
                                                x: 3; y: 3; radius: 10; color: panel.kit.ink
                                            }

                                            contentItem: Rectangle {
                                                radius: 10
                                                color: tile.isDragged
                                                    ? panel.kit.inset
                                                    : tile.isDropTarget
                                                        ? panel.kit.highlight
                                                        : (panel.editMode ? panel.kit.face : (tile.info[2] ? panel.kit.green : panel.kit.face))
                                                border.width: tile.isDropTarget ? 3 : ((tile.hovered || tile.activeFocus) && !tile.isDragged ? 3 : 2)
                                                border.color: tile.isDropTarget ? panel.kit.accent : panel.kit.ink
                                                transform: Translate {
                                                    x: !panel.editMode && tile.down ? 2 : !panel.editMode && tile.hovered ? -1 : 0; y: x
                                                    Behavior on x { NumberAnimation { duration: Motion.ms(85) } }
                                                }
                                                Behavior on color { ColorAnimation { duration: Motion.ms(120) } }
                                                readonly property color ink: !panel.editMode && tile.info[2] ? panel.kit.onFill : panel.kit.text
                                                readonly property bool expandable: tile.tileKey === "Wi-Fi" || tile.tileKey === "Bluetooth" || tile.tileKey === "Display" || tile.tileKey === "Accessibility"
                                                readonly property bool isExpanded: panel.expandedTile === tile.tileKey

                                                // Insertion indicator bar on the exact landing edge during drag
                                                Rectangle {
                                                    visible: tile.isDropTarget
                                                    z: 10
                                                    x: tile.dropAfter ? parent.width - 5 : 1
                                                    y: 6; width: 4; height: parent.height - 12; radius: 2
                                                    color: panel.kit.accent
                                                }

                                                // ---- NORMAL MODE CONTENT ----
                                                Item {
                                                    anchors.fill: parent
                                                    visible: !panel.editMode

                                                    Text {
                                                        x: tile.span === 1 ? (parent.width - width) / 2 : 12
                                                        y: tile.span === 1 ? 7 : (parent.height - height) / 2
                                                        text: tile.info[0]; font.family: panel.kit.iconFont.family
                                                        font.pixelSize: 18; color: parent.parent.ink
                                                    }
                                                    Text {
                                                        visible: tile.span === 1
                                                        anchors.horizontalCenter: parent.horizontalCenter; y: 33
                                                        text: tile.shortTitle
                                                        font: panel.kit.smallFont; color: parent.parent.ink
                                                    }
                                                    Column {
                                                        visible: tile.span > 1
                                                        x: 42; anchors.verticalCenter: parent.verticalCenter
                                                        Text { text: tile.tileKey; color: parent.parent.parent.ink; font: panel.kit.strongFont }
                                                        Text {
                                                            width: tile.width - (parent.parent.parent.expandable ? 78 : 54)
                                                            text: tile.info[1]; textFormat: Text.PlainText; elide: Text.ElideRight
                                                            color: parent.parent.parent.ink; font: panel.kit.smallFont
                                                        }
                                                    }
                                                    Rectangle {
                                                        objectName: "control-expand-" + tile.tileKey
                                                        visible: parent.parent.expandable
                                                        anchors { right: parent.right; rightMargin: tile.span === 1 ? 3 : 6; verticalCenter: parent.verticalCenter; verticalCenterOffset: tile.span === 1 ? -11 : 0 }
                                                        width: 24; height: tile.span === 1 ? 24 : 32; radius: 7
                                                        color: parent.parent.isExpanded ? panel.kit.yellow : (expArea.containsMouse ? Qt.alpha(panel.kit.ink, 0.14) : "transparent")
                                                        border.width: activeFocus || parent.parent.isExpanded ? 1.5 : 0; border.color: panel.kit.ink
                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: parent.parent.parent.isExpanded ? "\ue70e" : "\ue76c"
                                                            font.family: panel.kit.iconFont.family; font.pixelSize: 11
                                                            color: parent.parent.parent.isExpanded ? Skin.readable(panel.kit.yellow, panel.kit.onFill) : parent.parent.parent.ink
                                                        }
                                                        Accessible.role: Accessible.Button
                                                        Accessible.name: "Show " + tile.tileKey + " options"
                                                        Accessible.onPressAction: panel.toggleExpandTile(tile.tileKey)
                                                        activeFocusOnTab: true
                                                        Keys.onSpacePressed: panel.toggleExpandTile(tile.tileKey)
                                                        Keys.onReturnPressed: panel.toggleExpandTile(tile.tileKey)
                                                        MouseArea {
                                                            id: expArea
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: panel.toggleExpandTile(tile.tileKey)
                                                        }
                                                    }
                                                }

                                                // ---- WYSIWYG EDIT MODE CONTENT (direct drag + inline S/M/W resize + remove) ----
                                                Item {
                                                    anchors.fill: parent
                                                    visible: panel.editMode

                                                    // Full-tile drag surface (sits below S/M/W and Remove buttons)
                                                    MouseArea {
                                                        id: dragArea
                                                        objectName: "cc-tile-drag-" + tile.tileKey
                                                        anchors.fill: parent
                                                        enabled: panel.editMode
                                                        preventStealing: true
                                                        cursorShape: tile.isDragged ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                                        property real pressX: 0
                                                        property real pressY: 0
                                                        property bool dragging: false
                                                        onPressed: mouse => {
                                                            pressX = mouse.x
                                                            pressY = mouse.y
                                                            dragging = false
                                                        }
                                                        onPositionChanged: mouse => {
                                                            if (!dragging && Math.hypot(mouse.x - pressX, mouse.y - pressY) >= 5) {
                                                                dragging = true
                                                                panel.dragTileKey = tile.tileKey
                                                                panel.dragSourceIndex = tile.tileIndex
                                                                panel.dragTargetIndex = tile.tileIndex
                                                                panel.dragTileW = tile.width
                                                                panel.dragTileH = tile.height
                                                                panel.dragGrabX = pressX
                                                                panel.dragGrabY = pressY
                                                            }
                                                            if (dragging) {
                                                                const pt = mapToItem(tileGrid, mouse.x, mouse.y)
                                                                panel.dragCursorX = pt.x
                                                                panel.dragCursorY = pt.y
                                                                panel.dragTargetIndex = panel.hitTestTileIndex(pt.x, pt.y)
                                                            }
                                                        }
                                                        onReleased: {
                                                            if (dragging && panel.dragTileKey === tile.tileKey) {
                                                                panel.reorderTile(tile.tileKey, panel.dragTargetIndex)
                                                            }
                                                            dragging = false
                                                            panel.cancelDrag()
                                                        }
                                                        onCanceled: {
                                                            dragging = false
                                                            panel.cancelDrag()
                                                        }
                                                    }

                                                    // Top row: drag grip dots + icon + label + remove button
                                                    Item {
                                                        x: tile.span === 1 ? 6 : 9
                                                        y: 7
                                                        width: parent.width - (tile.span === 1 ? 12 : 16)
                                                        height: 26

                                                        Row {
                                                            anchors { left: parent.left; right: removePill.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
                                                            spacing: tile.span === 1 ? 4 : 6

                                                            // Crisp 2x3 neo-brutalist drag grip dots
                                                            Grid {
                                                                visible: tile.span > 1
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                columns: 2; spacing: 2.5
                                                                Repeater {
                                                                    model: 6
                                                                    delegate: Rectangle {
                                                                        width: 2.5; height: 2.5; radius: 1.5
                                                                        color: panel.kit.secondary
                                                                    }
                                                                }
                                                            }

                                                            Text {
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                text: tile.info[0]
                                                                font.family: panel.kit.iconFont.family
                                                                font.pixelSize: tile.span === 1 ? 13 : 15
                                                                color: panel.kit.text
                                                            }

                                                            Text {
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                width: Math.max(18, parent.width - (tile.span === 1 ? 18 : 34))
                                                                elide: Text.ElideRight
                                                                text: tile.span === 1 ? tile.shortTitle : tile.tileKey
                                                                font: tile.span === 1 ? panel.kit.smallFont : panel.kit.strongFont
                                                                color: panel.kit.text
                                                            }
                                                        }

                                                        AbstractButton {
                                                            id: removePill
                                                            objectName: "cc-tile-remove-" + tile.tileKey
                                                            z: 5
                                                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                                            width: 20; height: 20; padding: 0
                                                            enabled: panel.tileOrderDraft.length > 1
                                                            opacity: enabled ? 1 : 0.4
                                                            Accessible.name: "Remove " + tile.tileKey
                                                            onClicked: panel.removeTile(tile.tileKey)
                                                            background: Rectangle {
                                                                radius: 5
                                                                color: removePill.hovered ? panel.kit.danger : panel.kit.coral
                                                                border.width: 1.5; border.color: panel.kit.ink
                                                            }
                                                            contentItem: Text {
                                                                text: "×"
                                                                horizontalAlignment: Text.AlignHCenter
                                                                verticalAlignment: Text.AlignVCenter
                                                                font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                                                                color: Skin.readable(panel.kit.coral, panel.kit.onFill)
                                                            }
                                                        }
                                                    }

                                                    // Bottom row: inline S / M / W size buttons directly on the tile
                                                    Row {
                                                        z: 5
                                                        anchors {
                                                            horizontalCenter: tile.span === 1 ? parent.horizontalCenter : undefined
                                                            left: tile.span > 1 ? parent.left : undefined
                                                            leftMargin: tile.span > 1 ? 9 : 0
                                                            bottom: parent.bottom; bottomMargin: 8
                                                        }
                                                        spacing: tile.span === 1 ? 3 : 5

                                                        Repeater {
                                                            model: [
                                                                { id: "Compact", lbl: "S" },
                                                                { id: "Standard", lbl: "M" },
                                                                { id: "Wide", lbl: "W" }
                                                            ]
                                                            delegate: AbstractButton {
                                                                id: szPill
                                                                required property var modelData
                                                                readonly property bool activeSz: tile.szName === modelData.id
                                                                objectName: "cc-tile-size-" + tile.tileKey + "-" + modelData.id.toLowerCase()
                                                                width: tile.span === 1 ? 22 : (tile.span === 4 ? 38 : 28)
                                                                height: 22; padding: 0
                                                                Accessible.name: tile.tileKey + " size " + modelData.id
                                                                onClicked: panel.setTileSize(tile.tileKey, modelData.id)
                                                                background: Rectangle {
                                                                    radius: 5
                                                                    color: szPill.activeSz ? panel.kit.yellow : (szPill.hovered ? panel.kit.highlight : panel.kit.paper)
                                                                    border.width: szPill.activeSz ? 2 : 1.5
                                                                    border.color: panel.kit.ink
                                                                }
                                                                contentItem: Text {
                                                                    text: szPill.modelData.lbl
                                                                    horizontalAlignment: Text.AlignHCenter
                                                                    verticalAlignment: Text.AlignVCenter
                                                                    font.family: "Segoe UI"; font.pixelSize: 10
                                                                    font.weight: szPill.activeSz ? Font.Black : Font.Bold
                                                                    color: szPill.activeSz ? Skin.readable(panel.kit.yellow, panel.kit.onFill) : panel.kit.text
                                                                }
                                                            }
                                                        }
                                                    }

                                                    // Subtle drag hint on standard/wide tiles
                                                    Text {
                                                        visible: tile.span > 1
                                                        anchors { right: parent.right; rightMargin: 10; bottom: parent.bottom; bottomMargin: 11 }
                                                        text: tile.span === 4 ? "Drag to move" : "Drag"
                                                        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.DemiBold
                                                        color: panel.kit.secondary
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                QuickTileExpansion {
                                    id: rowDrawerWrap
                                    width: parent.width
                                    kit: panel.kit
                                    keys: tileRowBox.rowKeys
                                    selected: panel.editMode ? "" : panel.paletteOpen ? "Palette" : panel.expandedTile
                                    gap: 10
                                    networks: wifi
                                    bluetooth: bt
                                    prefix: "cc"
                                    onCloseRequested: panel.expandedTile = ""
                                    onOpenExternal: url => panel.link(url)
                                    palettePicker: Component {
                                        Rectangle {
                                            objectName: "cc-palette-chooser"
                                            width: rowDrawerWrap.width
                                            implicitHeight: palCol.implicitHeight + 20
                                            height: implicitHeight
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
                                                            width: 116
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
                                    }
                                }
                            }
                        }
                    }

                    // Lifted floating drag ghost following the pointer over the live grid
                    Item {
                        objectName: "cc-drag-ghost"
                        visible: panel.editMode && panel.dragTileKey !== ""
                        z: 50
                        x: Math.max(-8, Math.min(tileGrid.width - width + 8, panel.dragCursorX - panel.dragGrabX))
                        y: Math.max(-12, Math.min(tileGrid.height - height + 12, panel.dragCursorY - panel.dragGrabY))
                        width: panel.dragTileW
                        height: panel.dragTileH
                        scale: 1.03

                        Rectangle {
                            x: 5; y: 5; width: parent.width; height: parent.height
                            radius: 10; color: panel.kit.ink; opacity: 0.9
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: 10
                            color: panel.kit.yellow
                            border.width: 3; border.color: panel.kit.ink
                            readonly property var ghostInfo: panel.quick[panel.dragTileKey] ?? ["\ue9e9", "", false]
                            readonly property color ghostFg: Skin.readable(panel.kit.yellow, panel.kit.onFill)
                            Row {
                                anchors { fill: parent; margins: 10 }
                                spacing: 8
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: parent.parent.ghostInfo[0]
                                    font.family: panel.kit.iconFont.family; font.pixelSize: 18
                                    color: parent.parent.ghostFg
                                }
                                Column {
                                    width: Math.max(20, parent.width - 30)
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: panel.dragTileKey
                                        font: panel.kit.strongFont; color: parent.parent.parent.ghostFg
                                    }
                                    Text {
                                        visible: panel.dragTileW > 120
                                        text: "Drop to place"
                                        font: panel.kit.smallFont; color: Qt.alpha(parent.parent.parent.ghostFg, 0.8)
                                    }
                                }
                            }
                        }
                    }
                }

                // Collapsible hidden-tile tray below the grid while in edit mode
                Item {
                    id: hiddenTrayWrap
                    readonly property bool isOpen: panel.showMenuTiles && panel.editMode && panel.hiddenTiles.length > 0
                    width: parent.width
                    height: isOpen ? hiddenTrayBox.implicitHeight : 0
                    opacity: isOpen ? 1.0 : 0.0
                    visible: isOpen || height > 0.5
                    clip: true
                    Behavior on height { NumberAnimation { duration: Motion.ms(180); easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Motion.ms(140); easing.type: Easing.OutCubic } }

                    Rectangle {
                        id: hiddenTrayBox
                        width: parent.width
                        implicitHeight: hiddenTrayCol.implicitHeight + 18
                        height: implicitHeight
                        radius: 10
                        color: panel.kit.inset
                        border.width: 2; border.color: panel.kit.ink

                        Column {
                            id: hiddenTrayCol
                            x: 10; y: 9; width: parent.width - 20; spacing: 6
                            Text { text: "Add hidden tiles"; font: panel.kit.smallFont; color: panel.kit.secondary }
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

                // Weather card (adapts cleanly to dark / Matugen themes!)
                Rectangle {
                    id: ccWeatherCard
                    objectName: "cc-weather-card"
                    visible: panel.showMenuWeather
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
                                    source: WeatherIcons.picture(weather.condition)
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
                    visible: panel.showMenuMedia && panel.hasMedia

                    WheelHandler {
                        onWheel: event => {
                            const delta = event.angleDelta.y || event.angleDelta.x
                            if (delta !== 0 && typeof player.switchSession === "function")
                                player.selection.choose(delta > 0 ? -1 : 1)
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
                                    onClicked: if (typeof player.switchSession === "function") player.selection.choose(1)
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
