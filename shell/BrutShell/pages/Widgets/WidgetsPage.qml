pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Yasb
import "../../components"
import "../../../BrutKit"
import "../../../BrutSkin"
import "../../Model.js" as Model
import "Chip.js" as Chip

// Redesigned neo-brutalist Bar Widgets editor:
// 1. Live interactive bar layout strip with drag-and-drop across sections and group connectors.
// 2. Searchable visual Widget Catalog drawer to add widgets straight into any section.
// 3. Dedicated Widget Inspector with typed controls (switches, segmented pills, swatches, live chip preview).
Column {
    id: pageRoot
    objectName: "widgets-page"

    required property var win
    required property Look kit

    property bool catalogOpen: win.openWidget === ""
    property bool catalogVertical: pageRoot.vertical
    property string catalogSlot: "center"
    property string catalogQuery: ""
    property string catalogCategory: "all"
    readonly property var catalogCategories: [
        { id: "all", label: "All" },
        { id: "active", label: "On this bar" },
        { id: "system", label: "System & Hardware" },
        { id: "media", label: "Media & Audio" },
        { id: "workspaces", label: "Workspaces & WM" },
        { id: "productivity", label: "Productivity" },
        { id: "tools", label: "Quick Tools" }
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
        if (["Cpu", "Memory", "Gpu", "Disk", "Performance", "AiUsage", "Battery", "Network", "NetworkTraffic", "PowerPlan", "Privacy", "Systray", "ActiveKeys", "KeyboardInput"].includes(name))
            return "system"
        if (["Media", "Lyrics", "Visualizer", "Volume", "VolumeBrightness", "Recording"].includes(name))
            return "media"
        if (["WindowsDesktops", "KomorebiWorkspaces", "KomorebiControl", "GlazewmWorkspaces", "GlazeWmControl", "MotionWmWorkspaces", "MotionWmControl", "MotionWmKeybinds", "ActiveWindow"].includes(name))
            return "workspaces"
        if (["BrutClock", "Weather", "Agenda", "Reminder", "Notes", "Tasks", "Pomodoro", "ScreenTime", "FileShelf", "Clipboard", "ClipboardPlus", "Notifications", "GitHub"].includes(name))
            return "productivity"
        return "tools"
    }

    function consumePendingCatalog() {
        if (win.pendingCatalogQuery) {
            catalogOpen = true
            catalogCategory = "all"
            catalogQuery = win.pendingCatalogQuery
            win.pendingCatalogQuery = ""
        }
    }
    Component.onCompleted: consumePendingCatalog()
    Connections { target: pageRoot.win; function onPendingCatalogQueryChanged() { if (pageRoot.win.page === 1) pageRoot.consumePendingCatalog() } }
    property string dragWidget: ""
    property string dragSlot: ""
    property int dragIndex: -1
    property string dropSlot: ""
    property int dropIndex: -1

    readonly property var bar: win.bar
    readonly property bool vertical: win.vertical
    readonly property var slotLabels: vertical ? ["Top", "Center", "Bottom"] : ["Left", "Center", "Right"]
    readonly property var placed: Model.placed(bar)
    readonly property string activeWidget: placed.includes(win.openWidget) ? win.openWidget : (placed[0] ?? "")
    readonly property string activeSlot: Model.slots.find(s => bar[s].includes(activeWidget)) ?? ""
    readonly property int activeIndex: activeSlot ? bar[activeSlot].indexOf(activeWidget) : -1
    readonly property var activeGroup: activeWidget ? Model.groupOf(bar, activeWidget) : null

    spacing: 16

    function selectWidget(name) {
        win.openWidget = name
        catalogOpen = false
        win.grouping = false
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

    function startDrag(widgetName, slotName, idx) {
        dragWidget = widgetName
        dragSlot = slotName
        dragIndex = idx
        dropSlot = slotName
        dropIndex = idx
    }

    function updateDrop(globalItem, localX, localY) {
        let bestSlot = ""
        let bestIndex = -1
        for (let si = 0; si < layoutEditor.lanes.count; ++si) {
            const lane = layoutEditor.lanes.itemAt(si)
            if (!lane) continue
            const pt = globalItem.mapToItem(lane, localX, localY)
            if (pt.x < 0 || pt.x > lane.width || pt.y < 0 || pt.y > lane.height) continue
            bestSlot = lane.slotName
            const chips = lane.chipContainer
            const count = bar[bestSlot].length
            bestIndex = count
            for (let ci = 0; ci < chips.children.length; ++ci) {
                const child = chips.children[ci]
                if (!child || child.widgetKey === undefined) continue
                const cp = globalItem.mapToItem(child, localX, localY)
                if (cp.x >= -6 && cp.x <= child.width + 6 && cp.y >= -6 && cp.y <= child.height + 6) {
                    bestIndex = child.chipIndex
                    break
                }
            }
            break
        }
        dropSlot = bestSlot
        dropIndex = bestIndex
    }

    function finishDrag() {
        const srcSlot = dragSlot
        const srcIdx = dragIndex
        const dstSlot = dropSlot
        let dstIdx = dropIndex
        const moving = dragWidget
        dragWidget = ""
        dragSlot = ""
        dragIndex = -1
        dropSlot = ""
        dropIndex = -1
        if (!moving || !srcSlot || !dstSlot || srcIdx < 0) return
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
        dropSlot = ""
        dropIndex = -1
    }

    function requestRemove(widgetName, slotName, idx) {
        win.askConfirm(
            "Remove widget?",
            "Remove \"" + Model.label(widgetName) + "\" from " + Model.title(bar) + "?",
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
        win.refresh()
    }

    function neighborToGroup(widgetName, slotName, idx) {
        if (!slotName || idx < 0) return ""
        const arr = bar[slotName]
        if (idx + 1 < arr.length) return arr[idx + 1]
        if (idx - 1 >= 0) return arr[idx - 1]
        return ""
    }

    // 0. Unmistakable Selected Bar Switcher Banner
    WidgetCard {
        page: pageRoot
        Row {
            width: parent.width
            spacing: 10
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Editing widgets on"
                font: pageRoot.kit.strongFont
                color: pageRoot.kit.secondary
            }
            Tag {
                objectName: "widgets-active-bar-tag"
                anchors.verticalCenter: parent.verticalCenter
                look: pageRoot.kit
                fill: pageRoot.kit.yellow
                label: "#" + (pageRoot.win.selected + 1) + "  " + Model.title(pageRoot.bar) + "  ·  " + pageRoot.win.friendly(pageRoot.bar.edge) + "  ·  " + pageRoot.placed.length + " widgets"
            }
        }

        Flow {
            width: parent.width
            spacing: 10
            Repeater {
                model: pageRoot.win.draft.bars.length
                delegate: AbstractButton {
                    id: barPick
                    required property int index
                    readonly property var entry: pageRoot.win.draft.bars[index] ?? pageRoot.bar
                    readonly property bool active: pageRoot.win.selected === index
                    readonly property int widgetCount: Model.placed(entry).length
                    objectName: "widgets-bar-card-" + entry.id
                    width: Math.min(284, Math.max(198, Math.floor((parent.width - 10 * Math.max(0, Math.min(2, pageRoot.win.draft.bars.length - 1))) / Math.min(3, Math.max(1, pageRoot.win.draft.bars.length)))))
                    height: 62
                    onClicked: {
                        pageRoot.catalogOpen = false
                        pageRoot.win.grouping = false
                        pageRoot.win.selectBar(barPick.index)
                    }
                    background: Rectangle {
                        radius: 11
                        color: barPick.active ? pageRoot.kit.yellow : barPick.hovered ? pageRoot.kit.highlight : pageRoot.kit.paper
                        border.width: barPick.active ? 3 : 2
                        border.color: pageRoot.kit.ink
                    }
                    contentItem: Item {
                        anchors.fill: parent
                        Row {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            spacing: 10

                            // Mini edge-location icon with high contrast in both Paper & Night
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 34; height: 24; radius: 4
                                color: pageRoot.kit.paper
                                border.width: 2; border.color: pageRoot.kit.ink
                                Rectangle {
                                    radius: 2
                                    color: barPick.active ? pageRoot.kit.accent : pageRoot.kit.secondary
                                    border.width: 1; border.color: pageRoot.kit.ink
                                    x: barPick.entry.edge === "right" ? parent.width - 8 : 2
                                    y: barPick.entry.edge === "bottom" ? parent.height - 8 : 2
                                    width: barPick.entry.edge === "left" || barPick.entry.edge === "right" ? 6 : parent.width - 4
                                    height: barPick.entry.edge === "top" || barPick.entry.edge === "bottom" ? 6 : parent.height - 4
                                }
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 48
                                spacing: 2
                                Row {
                                    width: parent.width; spacing: 6
                                    Text {
                                        text: "#" + (barPick.index + 1) + " " + Model.title(barPick.entry)
                                        font: pageRoot.kit.strongFont
                                        color: barPick.active ? pageRoot.kit.onFill : pageRoot.kit.text
                                        elide: Text.ElideRight
                                        width: Math.min(implicitWidth, parent.width - (barPick.active ? 54 : 0))
                                    }
                                    Rectangle {
                                        visible: barPick.active
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 48; height: 17; radius: 5
                                        color: pageRoot.kit.ink
                                        Text {
                                            anchors.centerIn: parent
                                            text: "ACTIVE"
                                            font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                                            color: pageRoot.kit.yellow
                                        }
                                    }
                                }
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    text: pageRoot.win.friendly(barPick.entry.edge) + " · " + pageRoot.win.pretty(barPick.entry.screen) + " · " + barPick.widgetCount + "w"
                                    font: pageRoot.kit.smallFont
                                    color: barPick.active ? pageRoot.kit.onFill : pageRoot.kit.secondary
                                    opacity: barPick.active ? 0.88 : 1
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    WidgetLanes { id: layoutEditor; page: pageRoot }

    // 2. Clear 2-Tab Workspace Switcher (Widget Catalogue vs Customize Widget)
    Rectangle {
        width: pageRoot.width
        height: 54
        radius: 12
        color: pageRoot.kit.inset
        border.width: 2
        border.color: pageRoot.kit.ink

        Row {
            anchors { fill: parent; margins: 7 }
            spacing: 10

            Raised {
                objectName: "open-catalog"
                look: pageRoot.kit
                width: Math.floor((parent.width - 10) / 2)
                height: parent.height
                glyph: "\ueca5"
                label: "Widget Catalogue  (" + pageRoot.allCatalogWidgets.length + ")"
                fill: pageRoot.catalogOpen ? pageRoot.kit.yellow : pageRoot.kit.face
                onClicked: {
                    pageRoot.catalogOpen = true
                    win.grouping = false
                }
            }

            Raised {
                objectName: "open-customize"
                look: pageRoot.kit
                width: parent.width - Math.floor((parent.width - 10) / 2) - 10
                height: parent.height
                glyph: "\ue713"
                enabled: pageRoot.activeWidget !== ""
                label: pageRoot.activeWidget !== "" ? ("Customize  ·  " + Model.label(pageRoot.activeWidget)) : "Customize Widget"
                fill: !pageRoot.catalogOpen ? pageRoot.kit.yellow : pageRoot.kit.face
                onClicked: {
                    if (pageRoot.activeWidget !== "") {
                        pageRoot.catalogOpen = false
                        win.grouping = false
                    }
                }
            }
        }
    }

    Loader {
        width: pageRoot.width
        active: pageRoot.catalogOpen
        visible: active
        sourceComponent: WidgetCatalog { page: pageRoot }
    }

    WidgetCard {
        page: pageRoot
        visible: !pageRoot.catalogOpen && pageRoot.activeWidget !== ""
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
                    Row {
                        width: parent.width; spacing: 10
                        Column {
                            width: Math.floor((parent.width - 10) * 0.62); spacing: 4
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
                            width: parent.width - Math.floor((parent.width - 10) * 0.62) - 10; spacing: 4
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
}
