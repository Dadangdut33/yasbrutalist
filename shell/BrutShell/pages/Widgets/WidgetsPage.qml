pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import "../../components"
import "../../../BrutKit"
import "../../../BrutSkin"
import "../../Model.js" as Model
import "Chip.js" as Chip

// Horizontal 2-Column Neo-Brutalist Bar Widgets Studio (matches Bar Menu Studio):
// - Top: Compact bar switcher strip, quick stats, Group Builder toggle, and live feedback banner.
// - Left: Sticky live bar layout rail with Left/Center/Right (or Top/Center/Bottom) lanes,
//   drag-and-drop reordering, group chains, and inline Up/Down/Remove controls.
// - Right: Focused 2-tab Workshop switching seamlessly between the Live Widget Catalogue
//   and the Selected Widget Inspector without losing sight of the bar.
Column {
    id: pageRoot
    objectName: "widgets-page"

    required property var win
    required property Look kit
    property var scrollView: null
    readonly property alias lanesView: layoutEditor

    property bool catalogOpen: true
    property bool stayInCatalog: false
    property bool catalogVertical: pageRoot.vertical
    property string catalogSlot: "center"
    property string catalogQuery: ""
    property string catalogCategory: "all"
    property string justAddedKey: ""
    property string statusNote: ""

    readonly property var catalogCategories: [
        { id: "all", label: "All" },
        { id: "active", label: "On bar" },
        { id: "system", label: "System" },
        { id: "media", label: "Media" },
        { id: "workspaces", label: "Workspaces" },
        { id: "productivity", label: "Productivity" },
        { id: "tools", label: "Tools" }
    ]
    readonly property var allCatalogWidgets: Object.keys(Model.options).filter(n => n !== "Taskbar")
    readonly property var filteredCatalogWidgets: {
        const q = catalogQuery.trim().toLowerCase()
        const cat = catalogCategory
        return allCatalogWidgets.filter(n => {
            if (cat === "active" && !placed.some(w => Model.widgetType(w) === n)) return false
            if (cat !== "all" && cat !== "active" && widgetCategory(n) !== cat) return false
            if (!q) return true
            return (Model.label(n) + " " + n + " " + Model.meta(n).desc).toLowerCase().includes(q)
        })
    }

    function widgetCategory(name) {
        if (["Cpu", "Memory", "Gpu", "Disk", "Performance", "AiUsage", "Battery", "Network", "Bluetooth", "Display", "Accessibility", "AirplaneMode", "NetworkTraffic", "PowerPlan", "Privacy", "Systray", "ActiveKeys", "KeyboardInput"].includes(name))
            return "system"
        if (["Media", "Lyrics", "Visualizer", "Volume", "VolumeBrightness", "Recording"].includes(name))
            return "media"
        if (["WindowsDesktops", "KomorebiWorkspaces", "KomorebiControl", "GlazewmWorkspaces", "GlazeWmControl", "MotionWmWorkspaces", "MotionWmControl", "MotionWmKeybinds", "ActiveWindow"].includes(name))
            return "workspaces"
        if (["BrutClock", "Weather", "Agenda", "Reminder", "Notes", "Tasks", "Pomodoro", "ScreenTime", "FileShelf", "Clipboard", "ClipboardPlus", "Notifications", "GitHub"].includes(name))
            return "productivity"
        return "tools"
    }

    function notify(text, addedKey) {
        statusNote = text
        justAddedKey = addedKey || ""
        flashTimer.restart()
    }

    Timer {
        id: flashTimer
        interval: 3000
        onTriggered: {
            pageRoot.statusNote = ""
            pageRoot.justAddedKey = ""
        }
    }

    function consumePendingCatalog() {
        if (win.pendingCatalogQuery) {
            catalogOpen = true
            catalogCategory = "all"
            catalogQuery = win.pendingCatalogQuery
            win.pendingCatalogQuery = ""
        }
    }
    Component.onCompleted: {
        catalogOpen = win.openWidget === ""
        consumePendingCatalog()
    }
    Connections { target: pageRoot.win; function onPendingCatalogQueryChanged() { if (pageRoot.win.page === 1) pageRoot.consumePendingCatalog() } }

    property string dragWidget: ""
    property string dragSlot: ""
    property int dragIndex: -1
    property bool dragFromCatalog: false
    property real dragGhostX: 0
    property real dragGhostY: 0
    property bool dragGhostVisible: false
    property real _dragRailAutoScrollDir: 0
    property string dropSlot: ""
    property int dropIndex: -1

    Timer {
        id: dragAutoScrollTimer
        interval: 24
        repeat: true
        running: pageRoot.dragWidget !== "" && pageRoot._dragRailAutoScrollDir !== 0
        onTriggered: {
            const flick = layoutEditor.railFlickable
            if (!flick) return
            const maxY = Math.max(0, flick.contentHeight - flick.height)
            if (maxY <= 0) return
            flick.contentY = Math.max(0, Math.min(maxY, flick.contentY + pageRoot._dragRailAutoScrollDir * 8))
        }
    }

    readonly property var bar: win.bar
    readonly property bool vertical: win.vertical
    readonly property var slotLabels: vertical ? ["Top", "Center", "Bottom"] : ["Left", "Center", "Right"]
    readonly property var placed: Model.placed(bar)
    readonly property string activeWidget: placed.includes(win.openWidget) ? win.openWidget : (placed[0] ?? "")
    readonly property string activeSlot: Model.slots.find(s => bar[s].includes(activeWidget)) ?? ""
    readonly property int activeIndex: activeSlot ? bar[activeSlot].indexOf(activeWidget) : -1
    readonly property var activeGroup: activeWidget ? Model.groupOf(bar, activeWidget) : null

    spacing: 14

    function selectWidget(name) {
        win.openWidget = name
        catalogOpen = false
        win.grouping = false
    }

    function addFromCatalog(widgetTypeName, openInspector) {
        const repeatable = Model.isRepeatable(widgetTypeName)
        const nextKey = repeatable ? Model.nextWidgetKey(bar, widgetTypeName) : widgetTypeName
        const slot = Model.slots.includes(catalogSlot) ? catalogSlot : "center"
        bar[slot].push(nextKey)
        win.openWidget = nextKey
        win.refresh()
        const slotLabel = slotLabels[Model.slots.indexOf(slot)] ?? "Center"
        const shouldInspect = openInspector !== undefined ? openInspector : !stayInCatalog
        notify("Added \"" + Model.label(nextKey) + "\" to " + slotLabel + (shouldInspect ? "" : " — keep adding or click on the left to customize"), nextKey)
        if (shouldInspect) catalogOpen = false
    }

    function setWidgetOption(widgetName, key, value) {
        patchWidgetOptions(widgetName, {[key]: value})
    }

    function patchWidgetOptions(widgetName, patch) {
        bar.settings[widgetName] = Object.assign({}, bar.settings[widgetName], patch)
        win.refresh()
    }

    function setWidgetColor(widgetName, toneKey, value) {
        if (!bar.paint) bar.paint = {}
        const next = Object.assign({}, bar.paint[widgetName] ?? {})
        if (!value) delete next[toneKey]
        else next[toneKey] = value
        if (Object.keys(next).length) bar.paint[widgetName] = next
        else delete bar.paint[widgetName]
        if (!Object.keys(bar.paint).length) delete bar.paint
        win.refresh()
    }

    function contrastFor(col) {
        return Skin.chipText(col)
    }

    function resolvedChipBg(name) {
        return Chip.background(bar, name, win.draft, Skin)
    }

    function resolvedChipFg(name) {
        return Chip.foreground(bar, name, resolvedChipBg(name), Skin)
    }

    function moveInSlot(slotName, idx, delta) {
        const arr = bar[slotName]
        if (!arr) return
        const target = idx + delta
        if (target < 0 || target >= arr.length) return
        const moving = arr[idx]
        Model.move(bar, slotName, idx, slotName, target)
        win.openWidget = moving
        win.refresh()
    }

    function updateDragGhost(sourceItem, localX, localY) {
        if (!sourceItem) return
        const sp = sourceItem.mapToItem(studioRow, localX, localY)
        dragGhostX = Math.max(0, Math.min(studioRow.width - 140, sp.x + 14))
        dragGhostY = Math.max(0, Math.min(studioRow.height - 40, sp.y - 18))
        dragGhostVisible = true
    }

    function startDrag(widgetName, slotName, idx, sourceItem, localX, localY) {
        dragWidget = widgetName
        dragSlot = slotName
        dragIndex = idx
        dragFromCatalog = false
        dropSlot = slotName
        dropIndex = idx
        _dragRailAutoScrollDir = 0
        if (sourceItem) updateDragGhost(sourceItem, localX, localY)
        else dragGhostVisible = false
    }

    function startCatalogDrag(widgetTypeName, sourceItem, localX, localY) {
        dragWidget = widgetTypeName
        dragSlot = ""
        dragIndex = -1
        dragFromCatalog = true
        dropSlot = ""
        dropIndex = -1
        _dragRailAutoScrollDir = 0
        updateDragGhost(sourceItem, localX, localY)
        updateDrop(sourceItem, localX, localY)
    }

    function ungroupAll(keys) {
        if (!Array.isArray(keys) || !keys.length) return
        const names = keys.map(Model.label)
        for (const k of keys) Model.detach(bar, k)
        notify("Ungrouped " + names.join(" + "), "")
        win.refresh()
    }

    function collectDropRows(container, out) {
        if (!container) return
        for (let ci = 0; ci < container.children.length; ++ci) {
            const child = container.children[ci]
            if (!child) continue
            if (child.widgetKey !== undefined) out.push(child)
            else if (child.rowsContainer) collectDropRows(child.rowsContainer, out)
        }
    }

    function updateDrop(globalItem, localX, localY) {
        updateDragGhost(globalItem, localX, localY)
        const flick = layoutEditor.railFlickable
        let overRail = true
        _dragRailAutoScrollDir = 0
        if (flick) {
            const rp = globalItem.mapToItem(flick, localX, localY)
            overRail = rp.x >= -20 && rp.x <= flick.width + 20 && rp.y >= -14 && rp.y <= flick.height + 14
            if (overRail) {
                if (rp.y < 28) _dragRailAutoScrollDir = -1
                else if (rp.y > flick.height - 28) _dragRailAutoScrollDir = 1
            }
        }
        let bestSlot = ""
        let bestIndex = -1
        if (overRail) {
            for (let si = 0; si < layoutEditor.lanes.count; ++si) {
                const lane = layoutEditor.lanes.itemAt(si)
                if (!lane) continue
                const pt = globalItem.mapToItem(lane, localX, localY)
                if (pt.x < -16 || pt.x > lane.width + 16 || pt.y < -4 || pt.y > lane.height + 4) continue
                bestSlot = lane.slotName
                const rows = []
                collectDropRows(lane.chipContainer, rows)
                const count = bar[bestSlot].length
                bestIndex = count
                for (let ci = 0; ci < rows.length; ++ci) {
                    const child = rows[ci]
                    const cp = globalItem.mapToItem(child, localX, localY)
                    if (cp.y >= -4 && cp.y <= child.height + 4) {
                        bestIndex = cp.y > child.height * 0.65 ? Math.min(count, child.chipIndex + 1) : child.chipIndex
                        break
                    }
                }
                break
            }
        }
        dropSlot = bestSlot
        dropIndex = bestIndex
    }

    function finishDrag() {
        const fromCatalog = dragFromCatalog
        const srcSlot = dragSlot
        const srcIdx = dragIndex
        const dstSlot = dropSlot
        let dstIdx = dropIndex
        const moving = dragWidget
        dragWidget = ""
        dragSlot = ""
        dragIndex = -1
        dragFromCatalog = false
        dragGhostVisible = false
        _dragRailAutoScrollDir = 0
        dropSlot = ""
        dropIndex = -1
        if (!moving || !dstSlot) return
        if (fromCatalog) {
            const repeatable = Model.isRepeatable(moving)
            const existingKey = Model.firstWidgetKey(bar, moving)
            const existingSlot = existingKey ? (Model.slots.find(s => bar[s].includes(existingKey)) ?? "") : ""
            const existingIdx = existingSlot ? bar[existingSlot].indexOf(existingKey) : -1
            const slotLabel = slotLabels[Model.slots.indexOf(dstSlot)] ?? "Center"
            if (!repeatable && existingSlot !== "" && existingIdx >= 0) {
                if (dstIdx < 0 || dstIdx > bar[dstSlot].length) dstIdx = bar[dstSlot].length
                if (existingSlot === dstSlot && dstIdx >= bar[dstSlot].length) dstIdx = bar[dstSlot].length - 1
                if (existingSlot !== dstSlot || dstIdx !== existingIdx) {
                    Model.move(bar, existingSlot, existingIdx, dstSlot, dstIdx)
                    win.openWidget = existingKey
                    win.refresh()
                    notify("Moved \"" + Model.label(existingKey) + "\" to " + slotLabel, existingKey)
                }
                return
            }
            const nextKey = repeatable ? Model.nextWidgetKey(bar, moving) : moving
            if (dstIdx < 0 || dstIdx > bar[dstSlot].length) dstIdx = bar[dstSlot].length
            bar[dstSlot].splice(dstIdx, 0, nextKey)
            win.openWidget = nextKey
            win.refresh()
            notify("Added \"" + Model.label(nextKey) + "\" to " + slotLabel + " — click on the left to customize", nextKey)
            return
        }
        if (!srcSlot || srcIdx < 0) return
        if (srcSlot === dstSlot && (dstIdx === srcIdx || dstIdx < 0)) return
        if (dstIdx < 0 || dstIdx > bar[dstSlot].length) dstIdx = bar[dstSlot].length
        if (srcSlot === dstSlot && dstIdx >= bar[dstSlot].length) dstIdx = bar[dstSlot].length - 1
        Model.move(bar, srcSlot, srcIdx, dstSlot, dstIdx)
        win.openWidget = moving
        win.refresh()
    }

    function cancelDrag() {
        dragWidget = ""
        dragSlot = ""
        dragIndex = -1
        dragFromCatalog = false
        dragGhostVisible = false
        _dragRailAutoScrollDir = 0
        dropSlot = ""
        dropIndex = -1
    }

    function requestRemove(widgetName, slotName, idx) {
        const label = Model.label(widgetName)
        win.askConfirm(
            "Remove widget?",
            "Remove \"" + label + "\" from " + Model.title(bar) + "?",
            "Remove",
            () => {
                Model.detach(bar, widgetName)
                Model.setWidgetDisabled(bar, widgetName, false)
                bar[slotName].splice(idx, 1)
                if (Model.widgetInstanceIndex(widgetName) >= 2) {
                    if (bar.settings?.[widgetName]) delete bar.settings[widgetName]
                    if (bar.paint?.[widgetName]) {
                        delete bar.paint[widgetName]
                        if (!Object.keys(bar.paint).length) delete bar.paint
                    }
                }
                if (win.openWidget === widgetName) win.openWidget = Model.placed(bar)[0] ?? ""
                notify("Removed \"" + label + "\" from " + Model.title(bar), "")
                win.refresh()
            }
        )
    }

    function duplicateWidget(widgetName, slotName, idx) {
        if (!Model.isRepeatable(widgetName)) return
        const nextKey = Model.nextWidgetKey(bar, widgetName)
        if (bar.settings?.[widgetName]) bar.settings[nextKey] = Model.copy(bar.settings[widgetName])
        if (bar.paint?.[widgetName]) {
            if (!bar.paint) bar.paint = {}
            bar.paint[nextKey] = Model.copy(bar.paint[widgetName])
        }
        const targetSlot = slotName || "center"
        const insertAt = idx >= 0 ? idx + 1 : bar[targetSlot].length
        bar[targetSlot].splice(insertAt, 0, nextKey)
        win.openWidget = nextKey
        catalogOpen = false
        notify("Added copy \"" + Model.label(nextKey) + "\"", nextKey)
        win.refresh()
    }

    function neighborToGroup(widgetName, slotName, idx) {
        if (!slotName || idx < 0) return ""
        const arr = bar[slotName]
        if (idx + 1 < arr.length) return arr[idx + 1]
        if (idx - 1 >= 0) return arr[idx - 1]
        return ""
    }

    // ==================== 1. COMPACT TOP STUDIO TOOLBAR ====================
    Rectangle {
        id: topBarCard
        width: pageRoot.width
        height: topBarCol.implicitHeight + 24
        radius: 14
        color: pageRoot.kit.face
        border.width: 2; border.color: pageRoot.kit.ink

        Column {
            id: topBarCol
            x: 16; y: 12
            width: parent.width - 32
            spacing: 10

            Item {
                width: parent.width
                height: Math.max(36, barSwitcherFlow.implicitHeight)

                // Compact bar switcher pills + active bar summary badge
                Flow {
                    id: barSwitcherFlow
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(200, parent.width - topRightTools.width - 12)
                    spacing: 8

                    Text {
                        height: 34; verticalAlignment: Text.AlignVCenter
                        text: "BAR:"
                        font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black; font.letterSpacing: 0.8
                        color: pageRoot.kit.secondary
                    }

                    Repeater {
                        model: pageRoot.win.draft.bars.length
                        delegate: AbstractButton {
                            id: barPick
                            required property int index
                            readonly property var entry: pageRoot.win.draft.bars[index] ?? pageRoot.bar
                            readonly property bool active: pageRoot.win.selected === index
                            readonly property bool barOn: entry.enabled !== false
                            readonly property int widgetCount: Model.placed(entry).length
                            objectName: "widgets-bar-card-" + entry.id
                            height: 34
                            width: barPickRow.implicitWidth + 18
                            padding: 0
                            opacity: barOn ? 1 : (active ? 0.90 : 0.64)
                            ToolTip.visible: hovered && !barOn
                            ToolTip.text: "This bar is disabled in Bars settings"
                            ToolTip.delay: 250
                            onClicked: {
                                pageRoot.win.grouping = false
                                pageRoot.win.selectBar(barPick.index)
                            }
                            background: Rectangle {
                                radius: 9
                                color: barPick.active ? pageRoot.kit.yellow : barPick.hovered ? pageRoot.kit.highlight : pageRoot.kit.paper
                                border.width: barPick.active ? 2.5 : 2
                                border.color: pageRoot.kit.ink
                            }
                            contentItem: Item {
                                anchors.fill: parent
                                Row {
                                    id: barPickRow
                                    anchors.centerIn: parent
                                    spacing: 7

                                    // Mini monitor-edge glyph
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 22; height: 16; radius: 3
                                        color: pageRoot.kit.paper
                                        border.width: 1.5; border.color: pageRoot.kit.ink
                                        Rectangle {
                                            radius: 1
                                            color: !barPick.barOn ? pageRoot.kit.coral : (barPick.active ? pageRoot.kit.accent : pageRoot.kit.secondary)
                                            x: barPick.entry.edge === "right" ? parent.width - 6 : 2
                                            y: barPick.entry.edge === "bottom" ? parent.height - 6 : 2
                                            width: barPick.entry.edge === "left" || barPick.entry.edge === "right" ? 4 : parent.width - 4
                                            height: barPick.entry.edge === "top" || barPick.entry.edge === "bottom" ? 4 : parent.height - 4
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "#" + (barPick.index + 1) + " " + Model.title(barPick.entry) + " · " + pageRoot.win.friendly(barPick.entry.edge)
                                        font.family: "Segoe UI"; font.pixelSize: 12
                                        font.weight: barPick.active ? Font.Black : Font.Bold
                                        color: barPick.active ? Skin.readable(pageRoot.kit.yellow, pageRoot.kit.onFill) : pageRoot.kit.text
                                    }

                                    Rectangle {
                                        objectName: "widgets-bar-disabled-" + barPick.entry.id
                                        visible: !barPick.barOn
                                        anchors.verticalCenter: parent.verticalCenter
                                        height: 18; width: offLbl.implicitWidth + 10; radius: 5
                                        color: pageRoot.kit.coral
                                        border.width: 1; border.color: pageRoot.kit.ink
                                        Text {
                                            id: offLbl
                                            anchors.centerIn: parent
                                            text: "OFF"
                                            font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                                            color: Skin.readable(pageRoot.kit.coral, pageRoot.kit.onFill)
                                        }
                                    }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        height: 18; width: cntLbl.implicitWidth + 10; radius: 5
                                        color: barPick.active ? pageRoot.kit.ink : pageRoot.kit.inset
                                        Text {
                                            id: cntLbl
                                            anchors.centerIn: parent
                                            text: barPick.widgetCount + "w"
                                            font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                            color: barPick.active ? pageRoot.kit.yellow : pageRoot.kit.secondary
                                        }
                                    }
                                }
                            }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                        }
                    }

                    Item {
                        height: 34; width: activeBarTag.implicitWidth
                        Tag {
                            id: activeBarTag
                            objectName: "widgets-active-bar-tag"
                            anchors.verticalCenter: parent.verticalCenter
                            look: pageRoot.kit
                            fill: pageRoot.kit.sky
                            label: pageRoot.win.pretty(pageRoot.bar.screen)
                        }
                    }

                    Item {
                        visible: pageRoot.bar.enabled === false
                        height: 34; width: activeBarDisabledTag.implicitWidth
                        Tag {
                            id: activeBarDisabledTag
                            objectName: "widgets-active-bar-disabled-tag"
                            anchors.verticalCenter: parent.verticalCenter
                            look: pageRoot.kit
                            fill: pageRoot.kit.coral
                            label: "Disabled"
                        }
                    }
                }

                // Right toolbar controls
                Row {
                    id: topRightTools
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 8

                    Raised {
                        objectName: "group-builder"
                        look: pageRoot.kit
                        height: 34
                        glyph: "\ue71b"
                        label: pageRoot.win.grouping ? "Close group" : "Group…"
                        fill: pageRoot.win.grouping ? pageRoot.kit.yellow : pageRoot.kit.paper
                        onClicked: pageRoot.win.grouping = !pageRoot.win.grouping
                    }
                }
            }

            // Instant green feedback toast whenever a widget is added / removed / grouped
            Rectangle {
                objectName: "widgets-status-banner"
                visible: pageRoot.statusNote !== ""
                width: parent.width; height: 30; radius: 8
                color: pageRoot.kit.green; border.width: 1.5; border.color: pageRoot.kit.ink
                Row {
                    anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10 }
                    spacing: 7
                    Text {
                        text: "\ue73e"
                        font.family: pageRoot.kit.iconFont.family; font.pixelSize: 13
                        color: Skin.readable(pageRoot.kit.green, pageRoot.kit.onFill)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        width: parent.width - 24; elide: Text.ElideRight
                        text: pageRoot.statusNote
                        font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Bold
                        color: Skin.readable(pageRoot.kit.green, pageRoot.kit.onFill)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // Collapsible inline Group Builder tray (matches Bar Menu Studio's collapsible sizing tray)
            Rectangle {
                visible: pageRoot.win.grouping
                width: parent.width
                height: groupCol.implicitHeight + 22
                radius: 10
                color: pageRoot.kit.inset
                border.width: 2
                border.color: pageRoot.kit.ink

                Column {
                    id: groupCol
                    x: 14; y: 11; width: parent.width - 28; spacing: 10

                    Column {
                        width: parent.width; spacing: 2
                        Text {
                            text: "Combine widgets into one shared chip"
                            font: pageRoot.kit.strongFont
                            color: pageRoot.kit.text
                        }
                        Text {
                            width: parent.width
                            text: "The second widget moves beside the first. Both keep independent settings and clicks. Missing widgets are added automatically."
                            font: pageRoot.kit.smallFont
                            color: pageRoot.kit.secondary
                            wrapMode: Text.WordWrap
                        }
                    }

                    Flow {
                        width: parent.width
                        spacing: 10

                        BrutCombo {
                            look: pageRoot.kit
                            width: 196; height: 34
                            model: Object.keys(Model.options)
                            currentIndex: Math.max(0, model.indexOf(pageRoot.win.primaryWidget))
                            labelFormatter: id => Model.label(id)
                            Accessible.name: "First widget to group"
                            onActivated: idx => pageRoot.win.primaryWidget = model[idx]
                        }

                        Text {
                            height: 34; verticalAlignment: Text.AlignVCenter
                            text: "+"; font: pageRoot.kit.titleFont; color: pageRoot.kit.text
                        }

                        BrutCombo {
                            look: pageRoot.kit
                            width: 196; height: 34
                            model: Object.keys(Model.options)
                            currentIndex: Math.max(0, model.indexOf(pageRoot.win.secondaryWidget))
                            labelFormatter: id => Model.label(id)
                            Accessible.name: "Second widget to group"
                            onActivated: idx => pageRoot.win.secondaryWidget = model[idx]
                        }

                        Raised {
                            objectName: "combine"
                            look: pageRoot.kit
                            height: 34
                            fill: pageRoot.kit.accent
                            label: "Combine"
                            enabled: pageRoot.win.primaryWidget !== pageRoot.win.secondaryWidget
                            onClicked: {
                                if (!Model.placed(pageRoot.bar).includes(pageRoot.win.primaryWidget))
                                    pageRoot.bar.center.push(pageRoot.win.primaryWidget)
                                Model.combine(pageRoot.bar, pageRoot.win.primaryWidget, pageRoot.win.secondaryWidget)
                                pageRoot.win.openWidget = pageRoot.win.primaryWidget
                                pageRoot.catalogOpen = false
                                pageRoot.win.grouping = false
                                pageRoot.notify("Grouped " + Model.label(pageRoot.win.primaryWidget) + " + " + Model.label(pageRoot.win.secondaryWidget), pageRoot.win.primaryWidget)
                                pageRoot.win.refresh()
                            }
                        }
                    }
                }
            }
        }
    }

    // ==================== 2. HORIZONTAL 2-COLUMN WIDGET STUDIO ====================
    Item {
        id: studioRow
        width: pageRoot.width
        readonly property int gap: 14
        readonly property int leftW: Math.max(256, Math.min(340, Math.round(pageRoot.width * 0.37)))
        readonly property int rightW: Math.max(320, pageRoot.width - leftW - gap)
        readonly property int viewportH: pageRoot.scrollView ? pageRoot.scrollView.height : Math.max(520, pageRoot.win.height - 210)
        readonly property int leftPaneH: Math.max(480, Math.min(640, viewportH - 18))
        readonly property real scrollY: pageRoot.scrollView ? pageRoot.scrollView.contentY : 0
        readonly property real maxStickyY: Math.max(0, height - leftPaneH)
        readonly property real stickyLeftY: Math.max(0, Math.min(maxStickyY, scrollY - y))

        height: Math.max(leftPaneH, rightPane.height)

        // ---------- LEFT COLUMN: STICKY LIVE BAR LAYOUT RAIL ----------
        WidgetLanes {
            id: layoutEditor
            page: pageRoot
            x: 0
            y: studioRow.stickyLeftY
            width: studioRow.leftW
            height: studioRow.leftPaneH
        }

        // ---------- RIGHT COLUMN: CATALOGUE & INSPECTOR WORKSHOP ----------
        Rectangle {
            id: rightPane
            x: studioRow.leftW + studioRow.gap
            y: 0
            width: studioRow.rightW
            height: Math.max(studioRow.leftPaneH, rightContent.implicitHeight + 28)
            radius: 14
            color: pageRoot.kit.face
            border.width: 2; border.color: pageRoot.kit.ink

            Column {
                id: rightContent
                x: 16; y: 14
                width: parent.width - 32
                spacing: 14

                // Segmented 2-Tab Studio Mode Switcher (Catalogue | Customize Selected)
                Rectangle {
                    width: parent.width; height: 42; radius: 10
                    color: pageRoot.kit.inset; border.width: 2; border.color: pageRoot.kit.ink

                    Row {
                        anchors { fill: parent; margins: 4 }
                        spacing: 6

                        AbstractButton {
                            id: tabCatalog
                            objectName: "open-catalog"
                            readonly property bool active: pageRoot.catalogOpen
                            width: Math.floor((parent.width - 6) / 2); height: parent.height; padding: 0
                            Accessible.name: "Widget Catalogue"
                            onClicked: {
                                pageRoot.catalogOpen = true
                                pageRoot.win.grouping = false
                            }
                            background: Rectangle {
                                radius: 7
                                color: tabCatalog.active ? pageRoot.kit.yellow : tabCatalog.hovered ? pageRoot.kit.highlight : "transparent"
                                border.width: tabCatalog.active ? 2 : 0; border.color: pageRoot.kit.ink
                            }
                            contentItem: Item {
                                Row {
                                    anchors.centerIn: parent; spacing: 6
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "\ueca5"; font.family: pageRoot.kit.iconFont.family; font.pixelSize: 12
                                        color: tabCatalog.active ? Skin.readable(pageRoot.kit.yellow, pageRoot.kit.onFill) : pageRoot.kit.text
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Catalogue (" + pageRoot.allCatalogWidgets.length + ")"
                                        font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                                        color: tabCatalog.active ? Skin.readable(pageRoot.kit.yellow, pageRoot.kit.onFill) : pageRoot.kit.text
                                    }
                                }
                            }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                        }

                        AbstractButton {
                            id: tabCustomize
                            objectName: "open-customize"
                            readonly property bool active: !pageRoot.catalogOpen
                            enabled: pageRoot.activeWidget !== ""
                            opacity: enabled ? 1 : 0.45
                            width: parent.width - Math.floor((parent.width - 6) / 2) - 6; height: parent.height; padding: 0
                            Accessible.name: pageRoot.activeWidget !== "" ? ("Customize " + Model.label(pageRoot.activeWidget)) : "Customize Widget"
                            onClicked: {
                                if (pageRoot.activeWidget !== "") {
                                    pageRoot.catalogOpen = false
                                    pageRoot.win.grouping = false
                                }
                            }
                            background: Rectangle {
                                radius: 7
                                color: tabCustomize.active ? pageRoot.kit.yellow : tabCustomize.hovered ? pageRoot.kit.highlight : "transparent"
                                border.width: tabCustomize.active ? 2 : 0; border.color: pageRoot.kit.ink
                            }
                            contentItem: Item {
                                RowLayout {
                                    anchors.centerIn: parent
                                    width: Math.min(implicitWidth, Math.max(40, tabCustomize.width - 16))
                                    spacing: 6
                                    Text {
                                        Layout.alignment: Qt.AlignVCenter
                                        text: "\ue70f"; font.family: pageRoot.kit.iconFont.family; font.pixelSize: 12
                                        color: tabCustomize.active ? Skin.readable(pageRoot.kit.yellow, pageRoot.kit.onFill) : pageRoot.kit.text
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        elide: Text.ElideRight
                                        text: pageRoot.activeWidget !== "" ? ("Customize · " + Model.label(pageRoot.activeWidget)) : "Customize"
                                        font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                                        color: tabCustomize.active ? Skin.readable(pageRoot.kit.yellow, pageRoot.kit.onFill) : pageRoot.kit.text
                                    }
                                }
                            }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                        }
                    }
                }

                // ---- TAB 0: LIVE WIDGET CATALOGUE ----
                Loader {
                    width: parent.width
                    active: pageRoot.catalogOpen
                    visible: active
                    sourceComponent: WidgetCatalog { page: pageRoot }
                }

                // ---- TAB 1: SELECTED WIDGET INSPECTOR ----
                Column {
                    visible: !pageRoot.catalogOpen && pageRoot.activeWidget !== ""
                    width: parent.width
                    spacing: 14

                    WidgetInspectorHeader { page: pageRoot }

                    Loader {
                        width: parent.width
                        active: pageRoot.activeWidget === "BrutClock"
                        visible: active
                        sourceComponent: WidgetClockOptions { page: pageRoot }
                    }

                    Raised {
                        visible: ["Performance", "Cpu", "Gpu", "Memory", "Disk"].includes(pageRoot.activeWidget)
                        look: pageRoot.kit
                        label: "Hardware sensors & setup ↗"
                        fill: pageRoot.kit.sky
                        onClicked: pageRoot.win.showSettingsPage(27)
                    }

                    Loader {
                        objectName: "performance-editor-loader"
                        active: pageRoot.activeWidget === "Performance"
                        visible: active
                        width: parent.width
                        sourceComponent: PerformanceEditor {
                            kit: pageRoot.kit
                            perfOpts: pageRoot.bar.settings.Performance ?? ({})
                            onEdited: patch => pageRoot.patchWidgetOptions("Performance", patch)
                        }
                    }

                    Loader {
                        active: ["Cpu", "Gpu", "Memory", "Disk"].includes(pageRoot.activeWidget)
                        visible: active
                        width: parent.width
                        sourceComponent: SensorEditor {
                            kit: pageRoot.kit
                            widget: pageRoot.activeWidget
                            options: pageRoot.bar.settings[widget] ?? ({})
                            onEdited: sensors => pageRoot.setWidgetOption(widget, "sensors", sensors)
                        }
                    }

                    // Custom placeholder editor for Active Window (text + icon when nothing is focused)
                    Column {
                        visible: pageRoot.activeWidget === "ActiveWindow"
                        width: parent.width
                        spacing: 10

                        Rectangle {
                            width: parent.width
                            height: awCol.implicitHeight + 22
                            radius: 10
                            color: pageRoot.kit.inset; border.width: 2; border.color: pageRoot.kit.ink
                            Column {
                                id: awCol
                                x: 14; y: 11; width: parent.width - 28; spacing: 10
                                Text { text: "Idle placeholder (when no window is active)"; font: pageRoot.kit.strongFont; color: pageRoot.kit.text }
                                Flow {
                                    width: parent.width; spacing: 10
                                    Column {
                                        width: Math.max(180, parent.width >= 380 ? Math.floor((parent.width - 10) * 0.56) : parent.width)
                                        spacing: 4
                                        Text { text: "Placeholder text"; font: pageRoot.kit.smallFont; color: pageRoot.kit.secondary }
                                        BrutField {
                                            objectName: "aw-empty-text"
                                            look: pageRoot.kit; width: parent.width
                                            placeholderText: "e.g. Desktop"
                                            text: pageRoot.bar.settings.ActiveWindow?.emptyText ?? "Desktop"
                                            onTextEdited: pageRoot.setWidgetOption("ActiveWindow", "emptyText", text)
                                        }
                                    }
                                    Column {
                                        width: Math.max(152, parent.width >= 380 ? (parent.width - Math.floor((parent.width - 10) * 0.56) - 10) : parent.width)
                                        spacing: 4
                                        Text { text: "Placeholder icon"; font: pageRoot.kit.smallFont; color: pageRoot.kit.secondary }
                                        Row {
                                            spacing: 6
                                            Repeater {
                                                model: [
                                                    { g: "\ue7f4", l: "Monitor" },
                                                    { g: "\ue80f", l: "Home" },
                                                    { g: "\ue737", l: "Window" },
                                                    { g: "\ue734", l: "Star" }
                                                ]
                                                delegate: Raised {
                                                    required property var modelData
                                                    objectName: "aw-empty-icon-" + modelData.l.toLowerCase()
                                                    look: pageRoot.kit; width: 34; height: 34
                                                    glyph: modelData.g
                                                    Accessible.name: modelData.l
                                                    fill: (pageRoot.bar.settings.ActiveWindow?.emptyIcon ?? "\ue7f4") === modelData.g ? pageRoot.kit.yellow : pageRoot.kit.face
                                                    onClicked: pageRoot.setWidgetOption("ActiveWindow", "emptyIcon", modelData.g)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    SpectrumControls {
                        width: parent.width
                        visible: pageRoot.activeWidget === "Visualizer"
                        kit: pageRoot.kit
                        options: pageRoot.bar.settings.Visualizer ?? ({})
                        vertical: pageRoot.vertical
                        onEdited: (field, value) => pageRoot.setWidgetOption("Visualizer", field, value)
                    }

                    Loader {
                        width: parent.width
                        active: pageRoot.activeWidget !== "" && !["Visualizer", "BrutClock", "Performance"].includes(pageRoot.activeWidget)
                        visible: active
                        sourceComponent: WidgetOptionFields { page: pageRoot }
                    }

                    WidgetColors { page: pageRoot }
                }

                // Empty bar fallback when all widgets are removed and Customize is somehow active
                Rectangle {
                    visible: !pageRoot.catalogOpen && pageRoot.activeWidget === ""
                    width: parent.width; height: 120; radius: 12
                    color: pageRoot.kit.inset; border.width: 2; border.color: pageRoot.kit.ink
                    Column {
                        anchors.centerIn: parent; spacing: 8
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "No widgets on this bar yet"
                            font: pageRoot.kit.titleFont; color: pageRoot.kit.text
                        }
                        Raised {
                            anchors.horizontalCenter: parent.horizontalCenter
                            look: pageRoot.kit; height: 32; fill: pageRoot.kit.green
                            glyph: "\ue710"; label: "Browse Widget Catalogue"
                            onClicked: pageRoot.catalogOpen = true
                        }
                    }
                }
            }
        }

        // Floating neo-brutalist drag ghost badge following the pointer across Catalogue -> Bar Lanes
        Item {
            id: dragGhost
            objectName: "widgets-drag-ghost"
            visible: pageRoot.dragWidget !== "" && pageRoot.dragGhostVisible
            enabled: false
            z: 200
            x: Math.round(pageRoot.dragGhostX)
            y: Math.round(pageRoot.dragGhostY)
            width: ghostRow.implicitWidth + 20
            height: 34

            Rectangle {
                x: 3; y: 3
                width: parent.width; height: parent.height
                radius: 9
                color: pageRoot.kit.ink
            }

            Rectangle {
                width: parent.width; height: parent.height
                radius: 9
                color: pageRoot.dropSlot !== "" ? pageRoot.kit.yellow : pageRoot.kit.paper
                border.width: 2; border.color: pageRoot.kit.ink

                Row {
                    id: ghostRow
                    anchors.centerIn: parent
                    spacing: 7

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22; height: 22; radius: 5
                        color: pageRoot.dragWidget ? pageRoot.resolvedChipBg(pageRoot.dragWidget) : pageRoot.kit.face
                        border.width: 1.5; border.color: pageRoot.kit.ink
                        IconGlyph {
                            anchors.centerIn: parent
                            glyph: pageRoot.dragWidget ? Model.meta(pageRoot.dragWidget).icon : ""
                            font.family: pageRoot.kit.iconFont.family
                            font.pixelSize: 11
                            color: pageRoot.dragWidget ? pageRoot.resolvedChipFg(pageRoot.dragWidget) : pageRoot.kit.text
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: pageRoot.dragWidget ? Model.label(pageRoot.dragWidget) : ""
                        font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                        color: pageRoot.dropSlot !== ""
                            ? Skin.readable(pageRoot.kit.yellow, pageRoot.kit.onFill)
                            : pageRoot.kit.text
                    }

                    Rectangle {
                        visible: pageRoot.dragFromCatalog
                        anchors.verticalCenter: parent.verticalCenter
                        height: 18; width: ghostHint.implicitWidth + 10; radius: 5
                        color: pageRoot.dropSlot !== "" ? pageRoot.kit.green : pageRoot.kit.inset
                        border.width: 1; border.color: pageRoot.kit.ink
                        Text {
                            id: ghostHint
                            anchors.centerIn: parent
                            text: pageRoot.dropSlot !== ""
                                ? ("→ " + (pageRoot.slotLabels[Model.slots.indexOf(pageRoot.dropSlot)] ?? "Bar"))
                                : "Drop on bar"
                            font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                            color: pageRoot.dropSlot !== ""
                                ? Skin.readable(pageRoot.kit.green, pageRoot.kit.onFill)
                                : pageRoot.kit.secondary
                        }
                    }
                }
            }
        }
    }
}
