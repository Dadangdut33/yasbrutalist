pragma ComponentBehavior: Bound

import QtQuick
import ".."
import "../components"
import QtQuick.Controls.Basic
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

Column {
    id: page

    required property var win
    required property Look kit

    property int subTab: 0
    property int quickMonitor: -1
    onSubTabChanged: quickMonitor = -1
    property string addTargetScreen: "primary"
    function consumePendingSubTab() {
        if (win.pendingSubTab >= 0 && win.pendingSubTab <= 2) {
            subTab = win.pendingSubTab
            win.pendingSubTab = -1
        }
    }
    Component.onCompleted: consumePendingSubTab()
    Connections { target: page.win; function onPendingSubTabChanged() { if (page.win.page === 2) page.consumePendingSubTab() } }

    readonly property var primaryScreen: Qt.application.screens[0] ?? null
    readonly property var screenList: {
        const list = []
        const scrs = Qt.application.screens
        for (let i = 0; i < scrs.length; ++i) {
            const s = scrs[i]
            list.push({
                id: s.name,
                label: s.name || ("Display " + (i + 1)),
                isPrimary: i === 0,
                width: Math.max(640, s.width || 1920),
                height: Math.max(480, s.height || 1080),
                screenObj: s
            })
        }
        return list
    }

    readonly property var categories: ["All", ...new Set(Model.desktopCatalog.map(item => item.category))]
    property string category: "All"
    readonly property var results: {
        const term = search.text.trim().toLowerCase()
        return Model.desktopCatalog.filter(item => (category === "All" || item.category === category)
            && (Model.desktopLabel(item.kind) + " " + item.desc).toLowerCase().includes(term))
    }
    spacing: 16

    function previewInk(tile, fill) {
        return Skin.readable(fill, Model.resolvedColor(Skin.current, tile.foreground, "onFill"))
    }

    function kindIcon(kind) {
        return Model.desktopCatalog.find(item => item.kind === kind)?.icon ?? "\ue823"
    }

    function widgetSummary(tile) {
        if (!tile) return ""
        if (tile.kind === "Dashboard") return "Interactive dashboard · " + (tile.compactTabs !== false ? "Compact tabs" : "Automatic tabs")
        if (tile.kind === "Visualizer") return (tile.style || "spectrum") + " · " + (tile.barCount ?? 40) + " bands"
        if (tile.kind === "Gallery" || tile.kind === "Collage") {
            const count = tile.images?.length || (tile.imagePath ? 1 : 0)
            const folder = !!String(tile.folder ?? "").trim()
            const source = folder ? (count ? count + " + folder" : "Folder") : count + (count === 1 ? " photo" : " photos")
            const timer = tile.interval > 0 ? " · " + Model.formatPhotoInterval(tile.interval) : ""
            if (tile.kind === "Gallery") return source + (tile.fit === "contain" ? " · Fit" : " · Cover") + timer
            const name = Model.collagePresets.find(c => c.id === tile.preset)?.name ?? "2×2 Grid"
            return name + " · " + Model.collageLimit(tile) + " slots · " + source + timer
        }
        if (tile.kind === "Note") return tile.text ? ("\"" + tile.text.slice(0, 32) + "\"") : "Empty note"
        if (tile.kind === "Weather") return tile.units === "imperial" ? "Imperial (°F)" : "Metric (°C)"
        if (tile.kind === "Pomodoro") return "Interactive focus timer"
        if (["NetworkHistory", "ScreenTime"].includes(tile.kind)) return (tile.historyDays ?? 7) + " days of local history"
        if (tile.kind === "GitHub") return (tile.githubStyle === "compact" ? "Compact streak" : "16-week heatmap") + (Shell.github.username ? (" · @" + Shell.github.username) : "")
        return Model.desktopFormat(tile)
    }

    function widgetsForMonitor(mon) {
        const out = []
        const all = win.draft.desktop ?? []
        for (let i = 0; i < all.length; ++i) {
            const w = all[i]
            const shared = w.screen === "**"
            const direct = w.screen === mon.id || (mon.isPrimary && w.screen === "primary")
            if (direct || shared) out.push({ index: i, tile: w, shared: shared })
        }
        return out
    }

    function launchAdd(kind, targetScreen) {
        const scrName = targetScreen || addTargetScreen || "primary"
        const scrObj = scrName === "**" || scrName === "primary"
            ? (Qt.application.screens[0] ?? null)
            : (Qt.application.screens.find(s => s.name === scrName) ?? Qt.application.screens[0])
        Shell.editWidget(-1, scrObj, kind, scrName)
    }

    component CardBox: Rectangle {
        id: box
        default property alias content: inner.data
        property string heading: ""
        property string subtitle: ""
        width: page.width
        implicitHeight: inner.implicitHeight + 34
        color: page.kit.face
        border.color: page.kit.ink
        border.width: 2
        radius: 14
        Column {
            id: inner
            x: 20; y: 16
            width: parent.width - 40
            spacing: 14
            Column {
                visible: box.heading !== ""
                width: parent.width; spacing: 2
                Text { text: box.heading; font: page.kit.titleFont; color: page.kit.text }
                Text { visible: box.subtitle !== ""; width: parent.width; wrapMode: Text.WordWrap; text: box.subtitle; font: page.kit.smallFont; color: page.kit.secondary }
            }
        }
    }

    // ==================== 1. SEGMENTED SUB-TABS ====================
    Rectangle {
        width: parent.width; height: 46; radius: 12
        color: page.kit.inset; border.width: 2; border.color: page.kit.ink
        Row {
            anchors { fill: parent; margins: 5 }
            spacing: 6
            Repeater {
                model: [
                    { icon: "\ue7f4", label: "Monitors & Widgets (" + page.win.draft.desktop.length + ")" },
                    { icon: "\ue710", label: "Add Widget" },
                    { icon: "\uf0e2", label: "Grid & Snapping" }
                ]
                delegate: AbstractButton {
                    id: dtTab
                    required property var modelData
                    required property int index
                    readonly property bool active: page.subTab === index
                    objectName: "desktop-subtab-" + index
                    width: Math.floor((parent.width - 12) / 3)
                    height: parent.height
                    onClicked: page.subTab = index
                    background: Rectangle {
                        radius: 8
                        color: dtTab.active ? page.kit.yellow : dtTab.hovered ? page.kit.highlight : "transparent"
                        border.width: dtTab.active ? 2 : 0; border.color: page.kit.ink
                    }
                    contentItem: Item {
                        anchors.fill: parent
                        Row {
                            anchors.centerIn: parent; spacing: 6
                            Text { anchors.verticalCenter: parent.verticalCenter; text: dtTab.modelData.icon; font.family: page.kit.iconFont.family; font.pixelSize: 13; color: dtTab.active ? Skin.chipText(page.kit.yellow) : page.kit.text }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: dtTab.modelData.label; font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black; color: dtTab.active ? Skin.chipText(page.kit.yellow) : page.kit.text }
                        }
                    }
                }
            }
        }
    }

    // ==================== SUB-TAB 0: MONITORS & WIDGETS ====================
    Column {
        visible: page.subTab === 0
        width: parent.width; spacing: 16

        Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: "Drag a widget to move it, drag its corner to resize, or right-click to edit. Click a note to write."
            color: page.kit.secondary
            font: page.kit.smallFont
        }

        // Per-Monitor Breakdown Cards
        Repeater {
            model: page.screenList
            delegate: CardBox {
                id: monCard
                required property var modelData
                required property int index
                readonly property var items: page.widgetsForMonitor(modelData)
                objectName: "desktop-monitor-" + index
                readonly property string targetScreen: modelData.isPrimary ? "primary" : modelData.id
                readonly property bool adding: page.quickMonitor === index

                // Monitor card header
                Item {
                    width: parent.width; height: 36
                    Row {
                        anchors.verticalCenter: parent.verticalCenter; spacing: 10
                        Rectangle {
                            width: 34; height: 34; radius: 8
                            color: monCard.modelData.isPrimary ? page.kit.yellow : page.kit.accent
                            border.width: 2; border.color: page.kit.ink
                            Text {
                                anchors.centerIn: parent
                                text: "\ue7f4"
                                font.family: page.kit.iconFont.family; font.pixelSize: 16
                                color: Skin.chipText(parent.color)
                            }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter; spacing: 1
                            Row {
                                spacing: 8
                                Text {
                                    text: monCard.modelData.label
                                    font: page.kit.titleFont; color: page.kit.text
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Tag {
                                    visible: monCard.modelData.isPrimary
                                    anchors.verticalCenter: parent.verticalCenter
                                    look: page.kit; fill: page.kit.yellow; label: "Primary"
                                }
                                Tag {
                                    anchors.verticalCenter: parent.verticalCenter
                                    look: page.kit; fill: monCard.items.length > 0 ? page.kit.green : page.kit.inset
                                    label: monCard.items.length + (monCard.items.length === 1 ? " widget" : " widgets")
                                }
                            }
                            Text {
                                text: monCard.modelData.width + " × " + monCard.modelData.height
                                font: page.kit.smallFont; color: page.kit.secondary
                            }
                        }
                    }

                    Raised {
                        objectName: "desktop-mon-add-" + monCard.index
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: page.kit; height: 32
                        glyph: monCard.adding ? "\ue711" : "\ue710"
                        label: monCard.adding ? "Close" : "Quick add"
                        fill: monCard.adding ? page.kit.paper : page.kit.green
                        Accessible.name: label + " · " + monCard.modelData.label
                        onClicked: page.quickMonitor = monCard.adding ? -1 : monCard.index
                    }
                }

                Loader {
                    active: monCard.adding
                    visible: active
                    width: parent.width
                    sourceComponent: DesktopQuickAdd {
                        kit: page.kit
                        onSelected: kind => {
                            page.launchAdd(kind, monCard.targetScreen)
                            page.quickMonitor = -1
                        }
                        onDismiss: page.quickMonitor = -1
                        onBrowse: {
                            page.addTargetScreen = monCard.targetScreen
                            page.category = "All"
                            search.text = ""
                            page.subTab = 1
                        }
                    }
                }

                // Visual Mini-Monitor Map + Widget List Side-by-Side
                Row {
                    width: parent.width; spacing: 16

                    // Proportional Mini-Monitor Layout Map
                    Column {
                        width: 238; spacing: 6
                        Rectangle {
                            id: miniScreen
                            width: 238
                            height: Math.max(116, Math.min(162, Math.round(238 * monCard.modelData.height / Math.max(1, monCard.modelData.width))))
                            radius: 10
                            color: page.kit.paper
                            border.width: 3; border.color: page.kit.ink
                            clip: true

                            // Subtle wallpaper grid hints
                            Rectangle { anchors { fill: parent; margins: 6 } radius: 6; color: page.kit.inset; opacity: 0.45 }

                            Text {
                                visible: monCard.items.length === 0
                                anchors.centerIn: parent
                                text: "Empty desktop"
                                font: page.kit.smallFont; color: page.kit.secondary
                            }

                            Repeater {
                                model: monCard.items
                                delegate: Rectangle {
                                    id: miniTile
                                    required property var modelData
                                    readonly property var t: modelData.tile
                                    readonly property real sx: (miniScreen.width - 12) / Math.max(1, monCard.modelData.width)
                                    readonly property real sy: (miniScreen.height - 12) / Math.max(1, monCard.modelData.height)
                                    readonly property real sc: (t.size ?? 100) / 100
                                    x: 6 + Math.round((t.x ?? 0) * sx)
                                    y: 6 + Math.round((t.y ?? 0) * sy)
                                    width: Math.max(24, Math.round(Model.tileBaseWidth(t.kind, t) * sc * sx))
                                    height: Math.max(18, Math.round(Model.tileBaseHeight(t.kind, t) * sc * sy))
                                    radius: 4
                                    color: Model.resolvedColor(Skin.current, t.fill, "accent")
                                    opacity: t.enabled === false ? 0.35 : 1
                                    border.width: miniArea.containsMouse ? 2 : 1.5
                                    border.color: page.kit.ink

                                    IconGlyph {
                                        anchors.centerIn: parent
                                        glyph: page.kindIcon(miniTile.t.kind)
                                        font.family: page.kit.iconFont.family
                                        font.pixelSize: Math.max(9, Math.min(14, Math.min(parent.width, parent.height) - 6))
                                        objectName: "desktop-map-icon-" + miniTile.modelData.index
                                        color: page.previewInk(miniTile.t, miniTile.color)
                                    }

                                    MouseArea {
                                        id: miniArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        ToolTip.visible: containsMouse
                                        ToolTip.text: miniTile.t.kind + " (" + miniTile.t.x + ", " + miniTile.t.y + ") — Click to edit"
                                        ToolTip.delay: 200
                                        onClicked: page.win.launchDesktop(miniTile.modelData.index)
                                    }
                                }
                            }
                        }
                        Text {
                            width: parent.width; horizontalAlignment: Text.AlignHCenter
                            text: "Click any widget preview to edit"
                            font: page.kit.smallFont; color: page.kit.secondary
                        }
                    }

                    // Monitor's Widget Rows
                    Column {
                        width: parent.width - 254
                        spacing: 8

                        Rectangle {
                            visible: monCard.items.length === 0
                            width: parent.width; height: 92; radius: 10
                            color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                            Column {
                                anchors.centerIn: parent; spacing: 6
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "No widgets on " + monCard.modelData.label
                                    font: page.kit.strongFont; color: page.kit.text
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "Use Quick add to choose a widget for this display."
                                    font: page.kit.smallFont; color: page.kit.secondary
                                }
                            }
                        }

                        Repeater {
                            model: monCard.items
                            delegate: Rectangle {
                                id: wRow
                                required property var modelData
                                readonly property var t: modelData.tile
                                readonly property string widgetName: Model.desktopLabel(t.kind)
                                readonly property int wIdx: modelData.index
                                readonly property bool wEnabled: t.enabled !== false
                                width: parent.width
                                height: 74; radius: 10
                                color: page.kit.inset
                                opacity: wEnabled ? 1 : 0.62
                                border.width: 2; border.color: page.kit.ink

                                // Swatch + Icon
                                Rectangle {
                                    x: 10; anchors.verticalCenter: parent.verticalCenter
                                    width: 46; height: 46; radius: 9
                                    color: Model.resolvedColor(Skin.current, wRow.t.fill, "accent")
                                    border.width: 2; border.color: page.kit.ink
                                    IconGlyph {
                                        anchors.centerIn: parent
                                        glyph: page.kindIcon(wRow.t.kind)
                                        font.family: page.kit.iconFont.family; font.pixelSize: 20
                                        objectName: "desktop-list-icon-" + wRow.wIdx
                                        color: page.previewInk(wRow.t, parent.color)
                                    }
                                }

                                // Details
                                Column {
                                    x: 66; anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(90, parent.width - 338)
                                    spacing: 2
                                    Row {
                                        spacing: 6
                                        Text {
                                            text: wRow.widgetName
                                            font: page.kit.strongFont; color: page.kit.text
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Tag {
                                            visible: !wRow.wEnabled
                                            anchors.verticalCenter: parent.verticalCenter
                                            look: page.kit; fill: page.kit.coral; label: "Disabled"
                                        }
                                        Tag {
                                            visible: wRow.modelData.shared
                                            anchors.verticalCenter: parent.verticalCenter
                                            look: page.kit; fill: page.kit.sky; label: "All displays"
                                        }
                                        Tag {
                                            visible: !!wRow.t.clickThrough
                                            anchors.verticalCenter: parent.verticalCenter
                                            look: page.kit; fill: page.kit.yellow
                                            label: !wRow.t.interactiveControls ? "Locked" : wRow.t.kind === "Note" ? "Locked · Editable" : "Locked · Controls"
                                        }
                                    }
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: page.widgetSummary(wRow.t)
                                        font: page.kit.smallFont; color: page.kit.text
                                    }
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: "Pos (" + wRow.t.x + ", " + wRow.t.y + ")  ·  Scale " + wRow.t.size + "%"
                                        font: page.kit.smallFont; color: page.kit.secondary
                                    }
                                }

                                // Actions
                                Row {
                                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                    spacing: 8

                                    BrutSwitch {
                                        objectName: "desktop-enabled-" + wRow.wIdx
                                        look: page.kit; anchors.verticalCenter: parent.verticalCenter
                                        checked: wRow.wEnabled
                                        Accessible.name: "Enable " + wRow.widgetName
                                        ToolTip.visible: hovered
                                        ToolTip.text: checked ? "Shown on desktop (click to disable)" : "Hidden from desktop (click to enable)"
                                        ToolTip.delay: 200
                                        onClicked: {
                                            const nextOn = !checked
                                            const err = Shell.patchWidget(wRow.wIdx, nextOn ? { enabled: undefined } : { enabled: false })
                                            if (err) page.win.message = err
                                        }
                                    }

                                    BrutSwitch {
                                        objectName: "desktop-lock-" + wRow.wIdx
                                        look: page.kit; anchors.verticalCenter: parent.verticalCenter
                                        checked: !!wRow.t.clickThrough
                                        Accessible.name: "Click-through " + wRow.widgetName
                                        ToolTip.visible: hovered
                                        ToolTip.text: checked ? "Click-through ON (click to unlock)" : "Enable click-through"
                                        ToolTip.delay: 200
                                        onClicked: {
                                            const nextVal = !checked
                                            const err = Shell.patchWidget(wRow.wIdx, nextVal ? { clickThrough: true } : { clickThrough: undefined })
                                            if (err) page.win.message = err
                                        }
                                    }
                                    Raised {
                                        objectName: "desktop-edit-" + wRow.wIdx
                                        look: page.kit; height: 32
                                        glyph: "\ue70f"; label: "Edit"
                                        onClicked: page.win.launchDesktop(wRow.wIdx)
                                    }
                                    Raised {
                                        objectName: "desktop-remove-" + wRow.wIdx
                                        look: page.kit; width: 32; height: 32
                                        glyph: "\ue74d"; fill: page.kit.coral
                                        Accessible.name: "Remove " + wRow.widgetName
                                        ToolTip.visible: hovered; ToolTip.text: "Remove widget"; ToolTip.delay: 200
                                        onClicked: {
                                            const idx = wRow.wIdx
                                            page.win.askConfirm(
                                                "Remove desktop widget?",
                                                "Remove this " + wRow.widgetName + " widget from your desktop?",
                                                "Remove",
                                                () => {
                                                    const err = Shell.removeWidget(idx)
                                                    if (err) page.win.message = err
                                                }
                                            )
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

    // ==================== SUB-TAB 1: ADD WIDGET GALLERY ====================
    Column {
        visible: page.subTab === 1
        width: parent.width; spacing: 16

        CardBox {
            heading: "Widget gallery"
            subtitle: "Choose a display, then select a widget to preview and customize."
            Row {
                width: parent.width; spacing: 12
                BrutField {
                    id: search
                    objectName: "desktop-search"
                    width: parent.width - target.width - 12
                    look: page.kit
                    placeholderText: "Search desktop widgets"
                    Accessible.name: placeholderText
                    onAccepted: if (page.results.length === 1) page.launchAdd(page.results[0].kind)
                }
                BrutCombo {
                    id: target
                    objectName: "desktop-target"
                    width: Math.min(254, parent.width * 0.43)
                    look: page.kit
                    Accessible.name: "Target display"
                    model: page.win.monitors
                    labelFormatter: name => page.win.pretty(name)
                    currentIndex: model.indexOf(page.addTargetScreen)
                    onActivated: i => page.addTargetScreen = model[i]
                }
            }
            Flow {
                width: parent.width; spacing: 8
                Repeater {
                    model: page.categories
                    delegate: Raised {
                        required property string modelData
                        look: page.kit; height: 30
                        objectName: "desktop-category-" + modelData
                        label: modelData
                        fill: page.category === modelData ? page.kit.yellow : page.kit.paper
                        onClicked: page.category = modelData
                    }
                }
            }
            Text {
                visible: !page.results.length
                text: "No matches. Try another search or choose All."
                font: page.kit.strongFont; color: page.kit.text
            }

            Grid {
                width: parent.width
                id: gallery
                columns: width >= 1000 ? 3 : width >= 630 ? 2 : 1
                columnSpacing: 12
                rowSpacing: 12

                Repeater {
                    model: page.subTab === 1 ? page.results : []
                    delegate: Rectangle {
                        id: catCard
                        required property var modelData
                        width: Math.floor((gallery.width + 12) / gallery.columns) - 12
                        height: 102; radius: 12
                        color: page.kit.inset
                        border.width: 2; border.color: page.kit.ink

                        Rectangle {
                            x: 12; anchors.verticalCenter: parent.verticalCenter
                            width: 58; height: 58; radius: 11
                            color: Model.resolvedColor(Skin.current, catCard.modelData.tone, "accent")
                            border.width: 2; border.color: page.kit.ink
                            IconGlyph {
                                anchors.centerIn: parent
                                glyph: catCard.modelData.icon
                                font.family: page.kit.iconFont.family; font.pixelSize: 24
                                color: Skin.chipText(parent.color)
                            }
                        }

                        Column {
                            x: 82; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 172
                            spacing: 4
                            Text { text: Model.desktopLabel(catCard.modelData.kind); font: page.kit.strongFont; color: page.kit.text }
                            Text {
                                width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                                text: catCard.modelData.desc
                                font: page.kit.smallFont; color: page.kit.secondary
                            }
                        }

                        Raised {
                            objectName: "desktop-gallery-add-" + catCard.modelData.kind
                            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            look: page.kit; height: 34; width: 70
                            Accessible.name: "Add " + Model.desktopLabel(catCard.modelData.kind)
                            label: "+ Add"
                            fill: page.kit.green
                            onClicked: page.launchAdd(catCard.modelData.kind, page.addTargetScreen)
                        }
                    }
                }
            }
        }
    }

    // ==================== SUB-TAB 2: GRID & SNAPPING ====================
    Column {
        visible: page.subTab === 2
        width: parent.width; spacing: 16

        CardBox {
            heading: "Desktop Grid & Snapping"
            subtitle: "Align desktop widgets cleanly to a configurable pixel grid while dragging."

            Row {
                width: parent.width; height: 38; spacing: 12
                Column {
                    width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { text: "Auto-show grid while dragging"; font: page.kit.strongFont; color: page.kit.text }
                    Text { text: "Displays the grid and size controls automatically while moving a desktop widget."; font: page.kit.smallFont; color: page.kit.secondary; elide: Text.ElideRight; width: parent.width }
                }
                BrutSwitch {
                    objectName: "toggle-grid-autoshow"
                    look: page.kit; anchors.verticalCenter: parent.verticalCenter
                    checked: Shell.gridAutoShow
                    onClicked: {
                        const err = Shell.saveGrid(Shell.gridEnabled, Shell.gridSize, !Shell.gridAutoShow)
                        if (err) page.win.message = err
                    }
                }
            }

            Row {
                width: parent.width; height: 38; spacing: 12
                Column {
                    width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { text: "Snap widgets to grid"; font: page.kit.strongFont; color: page.kit.text }
                    Text { text: "Locks widget positions to grid intersections on drop."; font: page.kit.smallFont; color: page.kit.secondary }
                }
                BrutSwitch {
                    objectName: "toggle-desktop-grid"
                    look: page.kit; anchors.verticalCenter: parent.verticalCenter
                    checked: Shell.gridEnabled
                    onClicked: {
                        const err = Shell.saveGrid(!Shell.gridEnabled, Shell.gridSize, Shell.gridAutoShow)
                        if (err) page.win.message = err
                    }
                }
            }

            Row {
                width: parent.width; height: 34; spacing: 12
                Text { width: 170; text: "Grid cell size · px"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    objectName: "slider-grid-size"
                    width: parent.width - 258; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit
                    from: Model.minGridSize; to: Model.maxGridSize; stepSize: 1
                    value: Shell.gridSize
                    onMoved: Shell.previewGrid(Shell.gridEnabled, Math.round(value), Shell.gridAutoShow)
                    onPressedChanged: if (!pressed) {
                        const err = Shell.saveGrid(Shell.gridEnabled, Math.round(value), Shell.gridAutoShow)
                        if (err) page.win.message = err
                    }
                }
                BrutField {
                    objectName: "input-grid-size"
                    width: 64; horizontalAlignment: TextInput.AlignHCenter
                    leftPadding: 6; rightPadding: 6
                    look: page.kit
                    text: String(Shell.gridSize)
                    validator: IntValidator { bottom: Model.minGridSize; top: Model.maxGridSize }
                    onTextEdited: if (acceptableInput) Shell.previewGrid(Shell.gridEnabled, Number(text), Shell.gridAutoShow)
                    onEditingFinished: {
                        if (acceptableInput) {
                            const err = Shell.saveGrid(Shell.gridEnabled, Number(text), Shell.gridAutoShow)
                            if (err) page.win.message = err
                        }
                        text = Qt.binding(() => String(Shell.gridSize))
                    }
                }
            }

            Flow {
                width: parent.width; spacing: 8
                Repeater {
                    model: Model.gridPresets
                    delegate: Raised {
                        required property int modelData
                        objectName: "grid-preset-" + modelData
                        look: page.kit; height: 30
                        label: modelData + " px"
                        fill: Shell.gridSize === modelData ? page.kit.yellow : page.kit.paper
                        onClicked: {
                            const err = Shell.saveGrid(Shell.gridEnabled, modelData, Shell.gridAutoShow)
                            if (err) page.win.message = err
                        }
                    }
                }
                Raised {
                    objectName: "toggle-grid-preview"
                    look: page.kit; height: 30
                    label: Shell.gridVisible ? "Hide grid overlay" : "Preview grid"
                    fill: Shell.gridVisible ? page.kit.green : page.kit.paper
                    onClicked: Shell.toggleGridOverlay()
                }
                Raised {
                    objectName: "snap-all-grid"
                    visible: page.win.draft.desktop.length > 0
                    look: page.kit; height: 30
                    label: "Snap all to grid"
                    fill: page.kit.accent
                    onClicked: {
                        const err = Shell.snapAllToGrid()
                        if (err) page.win.message = err
                    }
                }
            }
        }
    }
}
