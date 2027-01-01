pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import Yasb
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

// Redesigned neo-brutalist Bar Widgets editor:
// 1. Live interactive bar layout strip with drag-and-drop across sections and group connectors.
// 2. Searchable visual Widget Catalog drawer to add widgets straight into any section.
// 3. Dedicated Widget Inspector with typed controls (switches, segmented pills, swatches, live chip preview).
Column {
    id: page
    objectName: "widgets-page"

    required property var win
    required property Look kit

    property bool catalogOpen: win.openWidget === ""
    property bool catalogVertical: page.vertical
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
    Connections { target: page.win; function onPendingCatalogQueryChanged() { if (page.win.page === 1) page.consumePendingCatalog() } }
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

    function resolvedChipBg(widgetName) {
        if (bar.style !== "frame") widgetName = Model.groupOf(bar, widgetName)?.[0] ?? widgetName
        const base = Model.widgetType(widgetName)
        const custom = bar.paint?.[widgetName]?.background
        if (custom) return Model.resolvedColor(Skin.current, custom, "face")
        const vivid = win.draft.colorfulWidgets && Model.colorfulTone(base)
        if (vivid && Skin.current[vivid]) return Skin.current[vivid]
        // Mirror layouts/neobrutal.qml's real chip colors (including dark/Matugen neutral faces)
        if (base === "Divider") return Skin.current.inset
        if (base === "ControlCenter" || base === "Performance") return Skin.current.face
        const darkNeutral = ["Clipboard", "ClipboardPlus", "Notes", "Tasks", "Weather",
            "WallpaperChooser", "NetworkTraffic", "PowerPlan", "RecycleBin", "VolumeBrightness",
            "KomorebiControl", "GlazeWmControl", "MotionWmControl", "MotionWmKeybinds"]
        if (Skin.isDark && darkNeutral.includes(base)) return Skin.current.face
        const tone = Model.meta(base).tone
        return Skin.current[tone] ?? kit.face
    }

    function resolvedChipFg(widgetName) {
        const custom = bar.paint?.[widgetName]?.foreground
        if (custom) return Model.resolvedColor(Skin.current, custom, "text")
        return contrastFor(resolvedChipBg(widgetName))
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
        for (let si = 0; si < laneRepeater.count; ++si) {
            const lane = laneRepeater.itemAt(si)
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

    component CardBox: Rectangle {
        id: box
        default property alias content: innerCol.data
        width: page.width
        implicitHeight: innerCol.implicitHeight + 32
        color: page.kit.face
        border.width: 2
        border.color: page.kit.ink
        radius: 14
        Column {
            id: innerCol
            x: 18; y: 16
            width: parent.width - 36
            spacing: 14
        }
    }

    component SegmentedPills: Flow {
        id: seg
        required property var values
        required property var currentValue
        required property string optionKey
        required property string widgetName
        signal picked(var val)
        width: parent.width
        spacing: 8
        Repeater {
            model: seg.values
            delegate: Raised {
                required property var modelData
                objectName: "pill-" + seg.widgetName + "-" + seg.optionKey + "-" + String(modelData)
                look: page.kit
                height: 32
                label: Model.formatOptionValue(seg.optionKey, modelData)
                fill: seg.currentValue === modelData ? page.kit.yellow : page.kit.paper
                onClicked: seg.picked(modelData)
            }
        }
    }

    // 0. Unmistakable Selected Bar Switcher Banner
    CardBox {
        Row {
            width: parent.width
            spacing: 10
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Editing widgets on"
                font: page.kit.strongFont
                color: page.kit.secondary
            }
            Tag {
                objectName: "widgets-active-bar-tag"
                anchors.verticalCenter: parent.verticalCenter
                look: page.kit
                fill: page.kit.yellow
                label: "#" + (page.win.selected + 1) + "  " + Model.title(page.bar) + "  ·  " + page.win.friendly(page.bar.edge) + "  ·  " + page.placed.length + " widgets"
            }
        }

        Flow {
            width: parent.width
            spacing: 10
            Repeater {
                model: page.win.draft.bars.length
                delegate: AbstractButton {
                    id: barPick
                    required property int index
                    readonly property var entry: page.win.draft.bars[index] ?? page.bar
                    readonly property bool active: page.win.selected === index
                    readonly property int widgetCount: Model.placed(entry).length
                    objectName: "widgets-bar-card-" + entry.id
                    width: Math.min(284, Math.max(198, Math.floor((parent.width - 10 * Math.max(0, Math.min(2, page.win.draft.bars.length - 1))) / Math.min(3, Math.max(1, page.win.draft.bars.length)))))
                    height: 62
                    onClicked: {
                        page.catalogOpen = false
                        page.win.grouping = false
                        page.win.selectBar(barPick.index)
                    }
                    background: Rectangle {
                        radius: 11
                        color: barPick.active ? page.kit.yellow : barPick.hovered ? page.kit.highlight : page.kit.paper
                        border.width: barPick.active ? 3 : 2
                        border.color: page.kit.ink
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
                                color: page.kit.paper
                                border.width: 2; border.color: page.kit.ink
                                Rectangle {
                                    radius: 2
                                    color: barPick.active ? page.kit.accent : page.kit.secondary
                                    border.width: 1; border.color: page.kit.ink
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
                                        font: page.kit.strongFont
                                        color: barPick.active ? page.kit.onFill : page.kit.text
                                        elide: Text.ElideRight
                                        width: Math.min(implicitWidth, parent.width - (barPick.active ? 54 : 0))
                                    }
                                    Rectangle {
                                        visible: barPick.active
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 48; height: 17; radius: 5
                                        color: page.kit.ink
                                        Text {
                                            anchors.centerIn: parent
                                            text: "ACTIVE"
                                            font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                                            color: page.kit.yellow
                                        }
                                    }
                                }
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    text: page.win.friendly(barPick.entry.edge) + " · " + page.win.pretty(barPick.entry.screen) + " · " + barPick.widgetCount + "w"
                                    font: page.kit.smallFont
                                    color: barPick.active ? page.kit.onFill : page.kit.secondary
                                    opacity: barPick.active ? 0.88 : 1
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // 1. Live Interactive Bar Layout Strip
    CardBox {
        Row {
            width: parent.width
            spacing: 12
            Column {
                width: parent.width - 140
                spacing: 2
                Text {
                    text: "Bar layout  ·  " + Model.title(page.bar)
                    font: page.kit.titleFont
                    color: page.kit.text
                }
                Text {
                    width: parent.width
                    text: "Click any widget chip below to customize it, or drag chips to reorder across sections."
                    font: page.kit.smallFont
                    color: page.kit.secondary
                    wrapMode: Text.WordWrap
                }
            }
            Row {
                spacing: 10
                anchors.verticalCenter: parent.verticalCenter
                Raised {
                    objectName: "group-builder"
                    look: page.kit
                    height: 36
                    width: 124
                    glyph: "\ue71b"
                    label: win.grouping ? "Close group" : "Group..."
                    fill: win.grouping ? page.kit.yellow : page.kit.paper
                    onClicked: {
                        win.grouping = !win.grouping
                    }
                }
            }
        }

        // Group builder inline tray
        Rectangle {
            visible: win.grouping
            width: parent.width
            height: groupCol.implicitHeight + 24
            radius: 10
            color: page.kit.inset
            border.width: 2
            border.color: page.kit.ink
            Column {
                id: groupCol
                x: 14; y: 12; width: parent.width - 28; spacing: 10
                Text {
                    text: "Combine widgets into one shared chip"
                    font: page.kit.strongFont
                    color: page.kit.text
                }
                Text {
                    width: parent.width
                    text: "The second widget moves beside the first. Both keep independent settings and clicks. Missing widgets are added automatically."
                    font: page.kit.smallFont
                    color: page.kit.secondary
                    wrapMode: Text.WordWrap
                }
                Row {
                    spacing: 10
                    ComboBox {
                        id: primaryPick
                        width: 196; height: 36
                        model: Object.keys(Model.options)
                        currentIndex: model.indexOf(win.primaryWidget)
                        onActivated: idx => win.primaryWidget = model[idx]
                        background: Rectangle { color: primaryPick.hovered ? page.kit.highlight : page.kit.face; radius: 7; border.width: 2; border.color: page.kit.ink }
                        contentItem: Text { text: Model.label(win.primaryWidget); color: page.kit.text; font: page.kit.strongFont; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; leftPadding: 10; rightPadding: 24; elide: Text.ElideRight }
                        indicator: Text { x: primaryPick.width - 22; anchors.verticalCenter: parent.verticalCenter; text: "▾"; color: page.kit.text }
                        delegate: ItemDelegate {
                            required property var modelData
                            width: primaryPick.width - 8; height: 32
                            contentItem: Text { text: Model.label(parent.modelData); color: page.kit.text; font: page.kit.strongFont; verticalAlignment: Text.AlignVCenter; leftPadding: 10 }
                            background: Rectangle { radius: 5; color: parent.hovered || parent.highlighted ? page.kit.highlight : page.kit.face }
                        }
                        popup: Popup {
                            y: primaryPick.height + 4; width: primaryPick.width
                            height: Math.min(228, primaryList.contentHeight + 10); padding: 4
                            contentItem: ListView {
                                id: primaryList; clip: true; implicitHeight: contentHeight
                                model: primaryPick.popup.visible ? primaryPick.delegateModel : null
                                currentIndex: primaryPick.highlightedIndex; boundsBehavior: Flickable.StopAtBounds
                                ScrollBar.vertical: BrutScrollBar { look: page.kit }
                                SmoothWheel { flickable: primaryList; step: 84 }
                            }
                            background: Rectangle { radius: 8; color: page.kit.face; border.width: 2; border.color: page.kit.ink }
                        }
                    }
                    Text { text: "+"; font: page.kit.titleFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                    ComboBox {
                        id: secondaryPick
                        width: 196; height: 36
                        model: Object.keys(Model.options)
                        currentIndex: model.indexOf(win.secondaryWidget)
                        onActivated: idx => win.secondaryWidget = model[idx]
                        background: Rectangle { color: secondaryPick.hovered ? page.kit.highlight : page.kit.face; radius: 7; border.width: 2; border.color: page.kit.ink }
                        contentItem: Text { text: Model.label(win.secondaryWidget); color: page.kit.text; font: page.kit.strongFont; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; leftPadding: 10; rightPadding: 24; elide: Text.ElideRight }
                        indicator: Text { x: secondaryPick.width - 22; anchors.verticalCenter: parent.verticalCenter; text: "▾"; color: page.kit.text }
                        delegate: ItemDelegate {
                            required property var modelData
                            width: secondaryPick.width - 8; height: 32
                            contentItem: Text { text: Model.label(parent.modelData); color: page.kit.text; font: page.kit.strongFont; verticalAlignment: Text.AlignVCenter; leftPadding: 10 }
                            background: Rectangle { radius: 5; color: parent.hovered || parent.highlighted ? page.kit.highlight : page.kit.face }
                        }
                        popup: Popup {
                            y: secondaryPick.height + 4; width: secondaryPick.width
                            height: Math.min(228, secondaryList.contentHeight + 10); padding: 4
                            contentItem: ListView {
                                id: secondaryList; clip: true; implicitHeight: contentHeight
                                model: secondaryPick.popup.visible ? secondaryPick.delegateModel : null
                                currentIndex: secondaryPick.highlightedIndex; boundsBehavior: Flickable.StopAtBounds
                                ScrollBar.vertical: BrutScrollBar { look: page.kit }
                                SmoothWheel { flickable: secondaryList; step: 84 }
                            }
                            background: Rectangle { radius: 8; color: page.kit.face; border.width: 2; border.color: page.kit.ink }
                        }
                    }
                    Raised {
                        objectName: "combine"
                        look: page.kit
                        height: 36
                        fill: page.kit.accent
                        label: "Combine"
                        enabled: win.primaryWidget !== win.secondaryWidget
                        onClicked: {
                            if (!Model.placed(page.bar).includes(win.primaryWidget)) page.bar.center.push(win.primaryWidget)
                            Model.combine(page.bar, win.primaryWidget, win.secondaryWidget)
                            win.openWidget = win.primaryWidget
                            win.refresh()
                            win.grouping = false
                        }
                    }
                }
            }
        }

        // Visual 3-section slot lanes
        Column {
            width: parent.width
            spacing: 10

            Repeater {
                id: laneRepeater
                model: Model.slots
                delegate: Rectangle {
                    id: lane
                    required property string modelData
                    required property int index
                    readonly property string slotName: modelData
                    readonly property alias chipContainer: chipFlow
                    readonly property bool dropTarget: page.dragWidget !== "" && page.dropSlot === slotName

                    width: parent.width
                    height: Math.max(58, chipFlow.implicitHeight + 22)
                    radius: 11
                    color: dropTarget ? page.kit.highlight : page.kit.inset
                    border.width: dropTarget ? 3 : 2
                    border.color: page.kit.ink
                    Behavior on color { ColorAnimation { duration: Motion.ms(100) } }

                    // Section header pill on the left
                    Item {
                        id: laneBadge
                        x: 10; y: 11
                        width: 108; height: 36

                        Rectangle {
                            readonly property color pillBg: [page.kit.yellow, page.kit.pink, page.kit.accent][lane.index]
                            readonly property color pillFg: page.contrastFor(pillBg)
                            anchors.fill: parent
                            radius: 8
                            color: pillBg
                            border.width: 2
                            border.color: page.kit.ink
                            Row {
                                anchors.centerIn: parent
                                spacing: 5
                                Text {
                                    text: page.slotLabels[lane.index].toUpperCase()
                                    font.family: "Segoe UI"
                                    font.pixelSize: 11
                                    font.weight: Font.Black
                                    color: parent.parent.pillFg
                                }
                                Text {
                                    text: "· " + page.bar[lane.slotName].length
                                    font.family: "Segoe UI"
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                    color: parent.parent.pillFg
                                }
                            }
                        }
                    }

                    // Chips flow
                    Flow {
                        id: chipFlow
                        x: 128; y: 11
                        width: lane.width - 178
                        spacing: 8

                        Text {
                            visible: page.bar[lane.slotName].length === 0
                            height: 36
                            verticalAlignment: Text.AlignVCenter
                            text: "Empty section — drag a chip here or click +"
                            font: page.kit.smallFont
                            color: page.kit.secondary
                        }

                        Repeater {
                            model: page.bar[lane.slotName]
                            delegate: Item {
                                id: chipWrap
                                required property string modelData
                                required property int index
                                readonly property string widgetKey: modelData
                                readonly property int chipIndex: index
                                readonly property bool selected: page.activeWidget === modelData
                                readonly property var grp: Model.groupOf(page.bar, modelData)
                                readonly property bool groupedNext: !!grp && index + 1 < page.bar[lane.slotName].length
                                    && grp.includes(page.bar[lane.slotName][index + 1])
                                readonly property bool isDisabled: Model.isWidgetDisabled(page.bar, modelData)
                                readonly property bool isDragging: page.dragWidget === modelData
                                readonly property bool isDropSlot: page.dragWidget !== "" && page.dragWidget !== modelData
                                    && page.dropSlot === lane.slotName && page.dropIndex === index

                                width: chipRow.implicitWidth + 24 + (groupedNext ? 14 : 0)
                                height: 36
                                opacity: isDragging ? 0.35 : isDisabled ? 0.48 : 1
                                scale: chipArea.pressed ? 0.96 : chipArea.containsMouse ? 1.02 : 1
                                Behavior on scale { NumberAnimation { duration: Motion.ms(85); easing.type: Easing.OutCubic } }

                                // Drop indicator bar
                                Rectangle {
                                    visible: chipWrap.isDropSlot
                                    x: -5; y: 2
                                    width: 4; height: parent.height - 4
                                    radius: 2
                                    color: page.kit.slab
                                }

                                // Group connector bridge to next chip
                                Rectangle {
                                    visible: chipWrap.groupedNext
                                    x: chipBody.width - 2
                                    y: (parent.height - 10) / 2
                                    width: 18
                                    height: 10
                                    color: page.kit.yellow
                                    border.width: 2
                                    border.color: page.kit.ink
                                }

                                // Hard shadow
                                Rectangle {
                                    x: chipWrap.selected ? 3 : 2
                                    y: chipWrap.selected ? 3 : 2
                                    width: chipBody.width
                                    height: chipBody.height
                                    radius: 8
                                    color: page.kit.ink
                                }

                                // Chip face using the widget's real resolved colors
                                Rectangle {
                                    id: chipBody
                                    width: chipRow.implicitWidth + 24
                                    height: 36
                                    radius: 8
                                    color: page.resolvedChipBg(chipWrap.modelData)
                                    border.width: chipWrap.selected ? 3 : 2
                                    border.color: page.kit.ink

                                    Row {
                                        id: chipRow
                                        anchors.centerIn: parent
                                        spacing: 6

                                        Text {
                                            text: "⠿"
                                            font.pixelSize: 13
                                            color: page.resolvedChipFg(chipWrap.modelData)
                                            opacity: 0.65
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        IconGlyph {
                                            glyph: Model.meta(chipWrap.modelData).icon
                                            font.family: page.kit.iconFont.family
                                            font.pixelSize: 14
                                            color: page.resolvedChipFg(chipWrap.modelData)
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Text {
                                            text: Model.label(chipWrap.modelData)
                                            font: page.kit.strongFont
                                            color: page.resolvedChipFg(chipWrap.modelData)
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }
                                }

                                // Active selection corner badge
                                Rectangle {
                                    visible: chipWrap.selected
                                    x: chipBody.width - 10
                                    y: -4
                                    width: 14; height: 14; radius: 7
                                    color: page.kit.yellow
                                    border.width: 2; border.color: page.kit.ink
                                }

                                MouseArea {
                                    id: chipArea
                                    objectName: "widget-" + chipWrap.modelData
                                    anchors.fill: chipBody
                                    hoverEnabled: true
                                    preventStealing: true
                                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                    property point pressPos
                                    property bool dragged
                                    onPressed: mouse => {
                                        pressPos = Qt.point(mouse.x, mouse.y)
                                        dragged = false
                                    }
                                    onPositionChanged: mouse => {
                                        if (!pressed) return
                                        if (!dragged && Math.abs(mouse.x - pressPos.x) + Math.abs(mouse.y - pressPos.y) > 8) {
                                            dragged = true
                                            page.startDrag(chipWrap.modelData, lane.slotName, chipWrap.index)
                                        }
                                        if (dragged) page.updateDrop(chipArea, mouse.x, mouse.y)
                                    }
                                    onCanceled: page.cancelDrag()
                                    onReleased: {
                                        if (dragged) page.finishDrag()
                                        else page.selectWidget(chipWrap.modelData)
                                        dragged = false
                                    }
                                }
                            }
                        }
                    }

                    // Quick + button on the right of each lane
                    Raised {
                        objectName: "add-slot-" + lane.slotName
                        look: page.kit
                        x: lane.width - 42
                        y: 11
                        width: 32
                        height: 36
                        label: "+"
                        fill: page.kit.green
                        Accessible.name: "Add widget to " + page.slotLabels[lane.index]
                        onClicked: {
                            page.catalogSlot = lane.slotName
                            page.catalogOpen = true
                            win.grouping = false
                        }
                    }
                }
            }
        }
    }

    // 2. Clear 2-Tab Workspace Switcher (Widget Catalogue vs Customize Widget)
    Rectangle {
        width: page.width
        height: 54
        radius: 12
        color: page.kit.inset
        border.width: 2
        border.color: page.kit.ink

        Row {
            anchors { fill: parent; margins: 7 }
            spacing: 10

            Raised {
                objectName: "open-catalog"
                look: page.kit
                width: Math.floor((parent.width - 10) / 2)
                height: parent.height
                glyph: "\ueca5"
                label: "Widget Catalogue  (" + page.allCatalogWidgets.length + ")"
                fill: page.catalogOpen ? page.kit.yellow : page.kit.face
                onClicked: {
                    page.catalogOpen = true
                    win.grouping = false
                }
            }

            Raised {
                objectName: "open-customize"
                look: page.kit
                width: parent.width - Math.floor((parent.width - 10) / 2) - 10
                height: parent.height
                glyph: "\ue713"
                enabled: page.activeWidget !== ""
                label: page.activeWidget !== "" ? ("Customize  ·  " + Model.label(page.activeWidget)) : "Customize Widget"
                fill: !page.catalogOpen ? page.kit.yellow : page.kit.face
                onClicked: {
                    if (page.activeWidget !== "") {
                        page.catalogOpen = false
                        win.grouping = false
                    }
                }
            }
        }
    }

    // 3. Visual Widget Catalogue with Live Previews of Real Options
    CardBox {
        objectName: "widget-catalog-card"
        visible: page.catalogOpen

        Row {
            width: parent.width
            spacing: 12
            Column {
                width: parent.width - 396
                spacing: 2
                Text { text: "Widget catalogue"; font: page.kit.titleFont; color: page.kit.text }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "Every card renders a live preview using your bar's real theme and widget options. Pick a section and click + Add."
                    font: page.kit.smallFont; color: page.kit.secondary
                }
            }
            Row {
                spacing: 6
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Add to"
                    font: page.kit.smallFont; color: page.kit.secondary
                }
                Repeater {
                    model: Model.slots
                    delegate: Raised {
                        required property string modelData
                        required property int index
                        look: page.kit
                        height: 32
                        label: page.slotLabels[index]
                        fill: page.catalogSlot === modelData ? page.kit.yellow : page.kit.paper
                        onClicked: page.catalogSlot = modelData
                    }
                }
            }
            BrutField {
                objectName: "catalog-search"
                look: page.kit
                width: 170
                anchors.verticalCenter: parent.verticalCenter
                placeholderText: "Search widgets…"
                text: page.catalogQuery
                onTextEdited: {
                    page.catalogQuery = text
                    const q = text.trim().toLowerCase()
                    if (q) {
                        const hit = page.placed.find(n => (Model.label(n) + " " + n + " " + Model.meta(n).desc).toLowerCase().includes(q))
                        if (hit) page.win.openWidget = hit
                    }
                }
            }
        }

        // Category filter pills + Horizontal/Vertical preview toggle
        Item {
            width: parent.width
            height: Math.max(catFlow.implicitHeight, orientRow.implicitHeight)

            Flow {
                id: catFlow
                width: Math.max(160, parent.width - orientRow.width - 12)
                spacing: 8
                Repeater {
                    model: page.catalogCategories
                    delegate: Raised {
                        required property var modelData
                        objectName: "catalog-cat-" + modelData.id
                        look: page.kit
                        height: 30
                        label: modelData.id === "active"
                            ? (modelData.label + " (" + page.placed.length + ")")
                            : modelData.label
                        fill: page.catalogCategory === modelData.id ? page.kit.accent : page.kit.paper
                        onClicked: page.catalogCategory = modelData.id
                    }
                }
            }

            Row {
                id: orientRow
                anchors.right: parent.right
                spacing: 6
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Preview"
                    font: page.kit.smallFont; color: page.kit.secondary
                }
                Raised {
                    objectName: "catalog-orient-horizontal"
                    look: page.kit; height: 30
                    label: "Horiz"
                    fill: !page.catalogVertical ? page.kit.yellow : page.kit.paper
                    onClicked: page.catalogVertical = false
                }
                Raised {
                    objectName: "catalog-orient-vertical"
                    look: page.kit; height: 30
                    label: "Vert"
                    fill: page.catalogVertical ? page.kit.yellow : page.kit.paper
                    onClicked: page.catalogVertical = true
                }
            }
        }

        // Empty search/filter state
        Rectangle {
            visible: page.filteredCatalogWidgets.length === 0
            width: parent.width; height: 78; radius: 10
            color: page.kit.inset; border.width: 2; border.color: page.kit.ink
            Text {
                anchors.centerIn: parent
                text: "No widgets match \"" + page.catalogQuery + "\" in this category."
                font: page.kit.strongFont; color: page.kit.secondary
            }
        }

        // 2-Column Live Widget Catalogue Grid
        Grid {
            width: parent.width
            columns: 2
            columnSpacing: 12
            rowSpacing: 12

            Repeater {
                model: page.filteredCatalogWidgets
                delegate: Rectangle {
                    id: catItem
                    required property string modelData
                    readonly property bool repeatable: Model.isRepeatable(modelData)
                    readonly property int placedCount: Model.countWidget(page.bar, modelData)
                    readonly property string placedKey: Model.firstWidgetKey(page.bar, modelData)
                    readonly property string placedIn: Model.slots.find(s => page.bar[s].includes(placedKey)) ?? ""
                    readonly property int placedIdx: placedIn ? page.bar[placedIn].indexOf(placedKey) : -1
                    readonly property bool alreadyOnBar: placedCount > 0
                    readonly property var info: Model.meta(modelData)

                    width: Math.floor((parent.width - 12) / 2)
                    height: page.catalogVertical ? 214 : 158
                    radius: 12
                    color: alreadyOnBar ? page.kit.inset : page.kit.paper
                    border.width: alreadyOnBar ? 2.5 : 2
                    border.color: page.kit.ink

                    Column {
                        anchors { fill: parent; margins: 12 }
                        spacing: 9

                        // Live bar-chip preview stage
                        Rectangle {
                            width: parent.width
                            height: page.catalogVertical ? 110 : 54
                            radius: 9
                            color: page.kit.face
                            border.width: 1.5
                            border.color: page.kit.ink
                            clip: true

                            WidgetLivePreview {
                                objectName: "catalog-preview-" + catItem.modelData
                                anchors.centerIn: parent
                                widgetName: catItem.modelData
                                kit: page.kit
                                bar: page.bar
                                draft: page.win.draft
                                vertical: page.catalogVertical
                                compact: true
                            }

                            // Subtle section badge in top-right corner when placed
                            Rectangle {
                                visible: catItem.alreadyOnBar
                                anchors { top: parent.top; right: parent.right; margins: 6 }
                                height: 19; width: placedLbl.implicitWidth + 12; radius: 5
                                color: page.kit.green
                                border.width: 1; border.color: page.kit.ink
                                Text {
                                    id: placedLbl
                                    anchors.centerIn: parent
                                    text: catItem.placedCount > 1
                                        ? (catItem.placedCount + " on bar")
                                        : ("In " + (page.slotLabels[Model.slots.indexOf(catItem.placedIn)] ?? ""))
                                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                    color: Skin.readable(parent.color, page.kit.onFill)
                                }
                            }
                        }

                        // Name + 1-line description
                        Column {
                            width: parent.width
                            spacing: 2
                            Text {
                                width: parent.width
                                text: Model.label(catItem.modelData)
                                font: page.kit.strongFont
                                color: page.kit.text
                                elide: Text.ElideRight
                            }
                            Text {
                                width: parent.width
                                text: catItem.info.desc
                                font: page.kit.smallFont
                                color: page.kit.secondary
                                elide: Text.ElideRight
                            }
                        }

                        // Action footer
                        Item {
                            width: parent.width
                            height: 30

                            Raised {
                                objectName: "catalog-add-" + catItem.modelData
                                look: page.kit
                                width: catItem.alreadyOnBar && !catItem.repeatable ? parent.width - 38 : parent.width
                                height: 30
                                glyph: catItem.alreadyOnBar && !catItem.repeatable ? "\ue713" : "\ue710"
                                glyphSize: 11
                                label: catItem.alreadyOnBar && !catItem.repeatable
                                    ? "Customize options"
                                    : catItem.alreadyOnBar && catItem.repeatable
                                        ? ("Add another to " + (page.slotLabels[Model.slots.indexOf(page.catalogSlot)] ?? "Center"))
                                        : ("Add to " + (page.slotLabels[Model.slots.indexOf(page.catalogSlot)] ?? "Center"))
                                fill: catItem.alreadyOnBar && !catItem.repeatable ? page.kit.yellow : page.kit.green
                                onClicked: {
                                    if (catItem.alreadyOnBar && !catItem.repeatable) {
                                        page.selectWidget(catItem.placedKey)
                                        page.catalogOpen = false
                                        return
                                    }
                                    const nextKey = catItem.repeatable
                                        ? Model.nextWidgetKey(page.bar, catItem.modelData)
                                        : catItem.modelData
                                    page.bar[page.catalogSlot].push(nextKey)
                                    win.openWidget = nextKey
                                    win.refresh()
                                    page.catalogOpen = false
                                }
                            }

                            Raised {
                                visible: catItem.alreadyOnBar && !catItem.repeatable
                                objectName: "catalog-remove-" + catItem.modelData
                                look: page.kit
                                anchors.right: parent.right
                                width: 32; height: 30
                                label: "×"
                                fill: page.kit.coral
                                Accessible.name: "Remove " + Model.label(catItem.placedKey)
                                onClicked: page.requestRemove(catItem.placedKey, catItem.placedIn, catItem.placedIdx)
                            }
                        }
                    }
                }
            }
        }
    }

    // 4. Dedicated Widget Inspector Card
    CardBox {
        visible: !page.catalogOpen && page.activeWidget !== ""

        // Inspector header strip with live widget preview stage & toolbar
        Rectangle {
            width: parent.width
            height: headerCol.implicitHeight + 24
            radius: 11
            color: page.kit.inset
            border.width: 2
            border.color: page.kit.ink

            Column {
                id: headerCol
                x: 14; y: 12
                width: parent.width - 28
                spacing: 12

                // Dedicated Live Preview Stage reflecting real widget options & colors
                Rectangle {
                    width: parent.width
                    height: Math.max(66, liveStagePreview.height + 24)
                    radius: 10
                    color: page.kit.face
                    border.width: 2
                    border.color: page.kit.ink

                    Text {
                        anchors { left: parent.left; top: parent.top; leftMargin: 10; topMargin: 6 }
                        text: "LIVE PREVIEW · " + (page.vertical ? "VERTICAL BAR" : "HORIZONTAL BAR")
                        font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black; font.letterSpacing: 0.9
                        color: page.kit.secondary
                    }

                    WidgetLivePreview {
                        id: liveStagePreview
                        objectName: "inspector-live-preview"
                        meterObjectName: "inspector-meter-preview"
                        anchors.centerIn: parent
                        widgetName: page.activeWidget
                        kit: page.kit
                        bar: page.bar
                        draft: page.win.draft
                        vertical: page.vertical
                        compact: false
                    }
                }

                Item {
                    width: parent.width
                    height: Math.max(40, inspectorMeta.implicitHeight)

                    Column {
                        id: inspectorMeta
                        width: Math.max(120, parent.width - inspectorActions.width - 16)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        Row {
                            spacing: 8
                            Text {
                                text: Model.label(page.activeWidget)
                                font: page.kit.titleFont
                                color: page.kit.text
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Tag {
                                visible: Model.isWidgetDisabled(page.bar, page.activeWidget)
                                anchors.verticalCenter: parent.verticalCenter
                                look: page.kit; fill: page.kit.coral
                                label: "Disabled"
                            }
                        }
                        Text {
                            width: parent.width
                            text: Model.meta(page.activeWidget).desc
                            font: page.kit.smallFont
                            color: page.kit.secondary
                            wrapMode: Text.WordWrap
                        }
                    }

                    Row {
                        id: inspectorActions
                        anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter }
                        spacing: 10

                        BrutSwitch {
                            objectName: "widget-enabled-" + page.activeWidget
                            look: page.kit
                            anchors.verticalCenter: parent.verticalCenter
                            checked: !Model.isWidgetDisabled(page.bar, page.activeWidget)
                            Accessible.name: "Enable " + Model.label(page.activeWidget)
                            ToolTip.visible: hovered
                            ToolTip.text: checked ? "Shown on bar (click to disable without losing settings)" : "Hidden from bar (click to re-enable)"
                            ToolTip.delay: 200
                            onClicked: {
                                Model.setWidgetDisabled(page.bar, page.activeWidget, checked)
                                win.refresh()
                            }
                        }

                        Raised {
                            visible: Model.isRepeatable(page.activeWidget)
                            objectName: "duplicate-active-widget"
                            look: page.kit
                            height: 34
                            glyph: "\ue8c8"
                            glyphSize: 12
                            label: "Add copy"
                            fill: page.kit.green
                            ToolTip.visible: hovered
                            ToolTip.text: "Add another " + Model.label(Model.widgetType(page.activeWidget)) + " right after this one"
                            ToolTip.delay: 200
                            onClicked: page.duplicateWidget(page.activeWidget, page.activeSlot, page.activeIndex)
                        }

                        Raised {
                            id: removeActiveBtn
                            objectName: "remove-active-widget"
                            look: page.kit
                            height: 34
                            width: 92
                            label: "Remove"
                            fill: page.kit.coral
                            onClicked: page.requestRemove(page.activeWidget, page.activeSlot, page.activeIndex)
                        }
                    }
                }

                // Placement, order & grouping toolbar
                Flow {
                    width: parent.width
                    spacing: 10

                    Row {
                        spacing: 6
                        Text {
                            text: "Section"
                            font: page.kit.smallFont
                            color: page.kit.secondary
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Repeater {
                            model: Model.slots
                            delegate: Raised {
                                required property string modelData
                                required property int index
                                objectName: "move-slot-" + modelData
                                look: page.kit
                                height: 30
                                label: page.slotLabels[index]
                                fill: page.activeSlot === modelData ? page.kit.yellow : page.kit.face
                                onClicked: {
                                    if (page.activeSlot === modelData || !page.activeSlot) return
                                    Model.move(page.bar, page.activeSlot, page.activeIndex, modelData, page.bar[modelData].length)
                                    win.refresh()
                                }
                            }
                        }
                    }

                    Row {
                        spacing: 6
                        Text {
                            text: "Order"
                            font: page.kit.smallFont
                            color: page.kit.secondary
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Raised {
                            objectName: "move-earlier"
                            look: page.kit
                            height: 30; width: 34
                            label: page.vertical ? "↑" : "←"
                            Accessible.name: "Move earlier"
                            enabled: page.activeIndex > 0
                            onClicked: {
                                Model.move(page.bar, page.activeSlot, page.activeIndex, page.activeSlot, page.activeIndex - 1)
                                win.refresh()
                            }
                        }
                        Raised {
                            objectName: "move-later"
                            look: page.kit
                            height: 30; width: 34
                            label: page.vertical ? "↓" : "→"
                            Accessible.name: "Move later"
                            enabled: page.activeSlot !== "" && page.activeIndex >= 0 && page.activeIndex < page.bar[page.activeSlot].length - 1
                            onClicked: {
                                Model.move(page.bar, page.activeSlot, page.activeIndex, page.activeSlot, page.activeIndex + 1)
                                win.refresh()
                            }
                        }
                    }

                    Row {
                        spacing: 8
                        visible: !!page.activeGroup || page.neighborToGroup(page.activeWidget, page.activeSlot, page.activeIndex) !== ""
                        Raised {
                            visible: !!page.activeGroup
                            objectName: "ungroup-widget"
                            look: page.kit
                            height: 30
                            glyph: "\ue71b"
                            label: "Ungroup (" + (page.activeGroup ?? []).map(Model.label).join(" + ") + ")"
                            fill: page.kit.pink
                            onClicked: { Model.detach(page.bar, page.activeWidget); win.refresh() }
                        }
                        Raised {
                            visible: !page.activeGroup && page.neighborToGroup(page.activeWidget, page.activeSlot, page.activeIndex) !== ""
                            objectName: "quick-group-neighbor"
                            look: page.kit
                            height: 30
                            glyph: "\ue71b"
                            label: "Group with " + Model.label(page.neighborToGroup(page.activeWidget, page.activeSlot, page.activeIndex))
                            fill: page.kit.paper
                            onClicked: {
                                const other = page.neighborToGroup(page.activeWidget, page.activeSlot, page.activeIndex)
                                if (other) {
                                    Model.combine(page.bar, page.activeWidget, other)
                                    win.refresh()
                                }
                            }
                        }
                    }
                }
            }
        }

        // Special rich editor: Clock
        Column {
            visible: page.activeWidget === "BrutClock"
            width: parent.width
            spacing: 14

            Text { text: "Clock & date format"; font: page.kit.strongFont; color: page.kit.text }

            Row {
                width: parent.width
                spacing: 14
                Repeater {
                    model: [
                        { key: "format", caption: "Bar & popup time format", fallback: Model.options.BrutClock.format[0], presets: Model.options.BrutClock.format },
                        { key: "dateFormat", caption: "Popup date format", fallback: Model.options.BrutClock.dateFormat[0], presets: Model.options.BrutClock.dateFormat }
                    ]
                    delegate: Column {
                        id: clkField
                        required property var modelData
                        readonly property string currentText: page.bar.settings.BrutClock?.[modelData.key] ?? modelData.fallback
                        width: (parent.width - 14) / 2
                        spacing: 6

                        Text { text: clkField.modelData.caption; font: page.kit.smallFont; color: page.kit.secondary }
                        BrutField {
                            objectName: "custom-" + clkField.modelData.key
                            look: page.kit
                            width: parent.width
                            maximumLength: 96
                            Accessible.name: clkField.modelData.caption
                            text: clkField.currentText
                            onTextEdited: page.setWidgetOption("BrutClock", clkField.modelData.key, text)
                            onEditingFinished: if (!text.trim()) page.setWidgetOption("BrutClock", clkField.modelData.key, clkField.modelData.fallback)
                        }
                        Rectangle {
                            width: parent.width; height: 28; radius: 7
                            color: page.kit.inset; border.width: 1; border.color: page.kit.ink
                            Text {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight; textFormat: Text.PlainText
                                text: "Preview:  " + Qt.formatDateTime(new Date(), clkField.currentText || clkField.modelData.fallback)
                                font: page.kit.smallFont; color: page.kit.text
                            }
                        }
                        Flow {
                            width: parent.width; spacing: 6
                            Repeater {
                                model: clkField.modelData.presets
                                delegate: Raised {
                                    required property string modelData
                                    look: page.kit; height: 28
                                    label: modelData
                                    fill: clkField.currentText === modelData ? page.kit.yellow : page.kit.paper
                                    onClicked: page.setWidgetOption("BrutClock", clkField.modelData.key, modelData)
                                }
                            }
                        }
                    }
                }
            }

            Column {
                width: parent.width; spacing: 8
                Text { text: "Popup orientation"; font: page.kit.strongFont; color: page.kit.text }
                Row {
                    spacing: 8
                    Repeater {
                        model: [
                            { id: "vertical", label: "Vertical (Stacked)" },
                            { id: "horizontal", label: "Horizontal (Wide)" },
                            { id: "auto", label: "Auto (match bar)" }
                        ]
                        delegate: Raised {
                            required property var modelData
                            objectName: "pill-BrutClock-orientation-" + modelData.id
                            look: page.kit; height: 32
                            label: modelData.label
                            fill: (page.bar.settings.BrutClock?.orientation ?? "vertical") === modelData.id ? page.kit.yellow : page.kit.paper
                            onClicked: page.setWidgetOption("BrutClock", "orientation", modelData.id)
                        }
                    }
                }
            }

            Column {
                width: parent.width; spacing: 8
                Text { text: "Left-click action"; font: page.kit.strongFont; color: page.kit.text }
                Row {
                    spacing: 10
                    Repeater {
                        model: [
                            { id: "dashboard", label: "Open Dashboard" },
                            { id: "popup", label: "Open Clock & Calendar popup" }
                        ]
                        delegate: Raised {
                            required property var modelData
                            objectName: "pill-BrutClock-clickAction-" + modelData.id
                            look: page.kit; height: 32
                            label: modelData.label
                            fill: (page.bar.settings.BrutClock?.clickAction ?? "dashboard") === modelData.id ? page.kit.yellow : page.kit.paper
                            onClicked: page.setWidgetOption("BrutClock", "clickAction", modelData.id)
                        }
                    }
                }
            }

            Column {
                width: parent.width; spacing: 8
                Text { text: "Popup sections"; font: page.kit.strongFont; color: page.kit.text }
                Grid {
                    width: parent.width; columns: 2; columnSpacing: 12; rowSpacing: 10
                    Repeater {
                        model: [
                            { key: "showAnalog", label: "Show analog clock dial", def: true },
                            { key: "showCalendar", label: "Show interactive calendar", def: true },
                            { key: "showPopupWeather", label: "Show weather card", def: true },
                            { key: "showWorldClocks", label: "Show world clocks strip", def: false }
                        ]
                        delegate: Rectangle {
                            id: clkSw
                            required property var modelData
                            readonly property bool val: page.bar.settings.BrutClock?.[modelData.key] ?? modelData.def
                            width: Math.floor((parent.width - 12) / 2); height: 44; radius: 9
                            color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                            Text {
                                x: 12; width: parent.width - 72; anchors.verticalCenter: parent.verticalCenter
                                text: clkSw.modelData.label; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight
                            }
                            BrutSwitch {
                                objectName: "setting-BrutClock-" + clkSw.modelData.key
                                look: page.kit; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                checked: clkSw.val
                                onClicked: page.setWidgetOption("BrutClock", clkSw.modelData.key, !checked)
                            }
                        }
                    }
                }
            }

            Column {
                width: parent.width; spacing: 6
                Text { text: "Weather units"; font: page.kit.smallFont; color: page.kit.secondary }
                SegmentedPills {
                    widgetName: "BrutClock"
                    optionKey: "units"
                    values: Model.options.BrutClock.units
                    currentValue: page.bar.settings.BrutClock?.units ?? Model.options.BrutClock.units[0]
                    onPicked: val => page.setWidgetOption("BrutClock", "units", val)
                }
            }
        }

        Loader {
            objectName: "performance-editor-loader"
            active: page.activeWidget === "Performance"
            visible: active
            width: parent.width
            sourceComponent: PerformanceEditor {
                kit: page.kit
                perfOpts: page.bar.settings.Performance ?? ({})
                barVertical: page.vertical
                chipBg: page.resolvedChipBg("Performance")
                chipFg: page.resolvedChipFg("Performance")
                onEdited: patch => page.patchWidgetOptions("Performance", patch)
            }
        }

        Loader {
            active: ["Performance", "Cpu", "Gpu", "Memory", "Disk"].includes(page.activeWidget)
            visible: active
            width: parent.width
            sourceComponent: SensorEditor {
                kit: page.kit
                widget: page.activeWidget
                options: page.bar.settings[widget] ?? ({})
                onEdited: sensors => page.setWidgetOption(widget, "sensors", sensors)
            }
        }

        // Custom placeholder editor for Active Window (text + icon when nothing is focused)
        Column {
            visible: page.activeWidget === "ActiveWindow"
            width: parent.width
            spacing: 10

            Rectangle {
                width: parent.width
                height: awCol.implicitHeight + 22
                radius: 10
                color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                Column {
                    id: awCol
                    x: 14; y: 11; width: parent.width - 28; spacing: 10
                    Text { text: "Idle placeholder (when no window is active)"; font: page.kit.strongFont; color: page.kit.text }
                    Row {
                        width: parent.width; spacing: 10
                        Column {
                            width: Math.floor((parent.width - 10) * 0.62); spacing: 4
                            Text { text: "Placeholder text"; font: page.kit.smallFont; color: page.kit.secondary }
                            BrutField {
                                objectName: "aw-empty-text"
                                look: page.kit; width: parent.width
                                placeholderText: "e.g. Desktop"
                                text: page.bar.settings.ActiveWindow?.emptyText ?? "Desktop"
                                onTextEdited: page.setWidgetOption("ActiveWindow", "emptyText", text)
                            }
                        }
                        Column {
                            width: parent.width - Math.floor((parent.width - 10) * 0.62) - 10; spacing: 4
                            Text { text: "Placeholder icon"; font: page.kit.smallFont; color: page.kit.secondary }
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
                                        look: page.kit; width: 34; height: 34
                                        glyph: modelData.g
                                        Accessible.name: modelData.l
                                        fill: (page.bar.settings.ActiveWindow?.emptyIcon ?? "\ue7f4") === modelData.g ? page.kit.yellow : page.kit.face
                                        onClicked: page.setWidgetOption("ActiveWindow", "emptyIcon", modelData.g)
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
            visible: page.activeWidget === "Visualizer"
            kit: page.kit
            options: page.bar.settings.Visualizer ?? ({})
            vertical: page.vertical
            onEdited: (field, value) => page.setWidgetOption("Visualizer", field, value)
        }

        // Smart typed options for all other widgets
        Column {
            visible: page.activeWidget !== "Visualizer" && page.activeWidget !== "" && page.activeWidget !== "BrutClock" && page.activeWidget !== "Performance"
            width: parent.width
            spacing: 14

            readonly property string activeType: Model.widgetType(page.activeWidget)
            readonly property var wsColorKeys: ["focusedTone", "activeTone", "populatedTone", "emptyTone", "borderTone"]
            readonly property var ntColorKeys: ["downloadColor", "uploadColor"]
            readonly property var allKeys: activeType === "Visualizer" ? [] : Object.keys(Model.options[activeType] ?? {}).filter(k =>
                !(activeType === "GitHub" && k === "heatmapDays" && (page.bar.settings.GitHub?.viewMode ?? "sparkline") !== "sparkline") &&
                !(activeType === "ActiveWindow" && (k === "emptyText" || k === "emptyIcon"))
                && !wsColorKeys.includes(k) && !ntColorKeys.includes(k))
            readonly property var boolKeys: allKeys.filter(k => typeof Model.options[activeType][k][0] === "boolean")
            readonly property var choiceKeys: allKeys.filter(k => typeof Model.options[activeType][k][0] !== "boolean")

            Text {
                visible: page.activeWidget === "Media" || page.activeWidget === "Lyrics"
                width: parent.width; wrapMode: Text.WordWrap
                font: page.kit.smallFont; color: page.kit.secondary
                text: page.activeWidget === "Lyrics"
                    ? "Hide when empty hides the widget when there’s no track. Choose what appears during playback under No lyrics. Manage providers and manual search in Settings → Lyrics."
                    : "Manage lyric providers, caching and manual search in Settings → Lyrics."
            }
            Text {
                visible: page.activeWidget === "GlazewmWorkspaces" || page.activeWidget === "GlazeWmControl"
                    || page.activeWidget === "MotionWmWorkspaces" || page.activeWidget === "MotionWmControl"
                width: parent.width; wrapMode: Text.WordWrap
                font: page.kit.smallFont; color: page.kit.secondary
                text: "Detects GlazeWM or MotionWM on the configured WebSocket. For MotionWM, trust the full path to yasb.exe under bar_compat and restart MotionWM."
            }
            Text {
                visible: page.activeWidget === "KomorebiWorkspaces" || page.activeWidget === "KomorebiControl"
                width: parent.width; wrapMode: Text.WordWrap
                font: page.kit.smallFont; color: page.kit.secondary
                text: "Connects to Komorebi via YASB's live state model and komorebic commands. Middle-click Komorebi control on the bar to toggle Monocle mode."
            }

            Text {
                visible: page.activeWidget === "GitHub"
                width: parent.width
                wrapMode: Text.WordWrap
                font: page.kit.smallFont
                color: page.kit.secondary
                text: "Set your account and heatmap colors in Shell Settings → GitHub. The heatmap shows the latest days on this bar. Enable the label to show their total, or enter custom text."
            }

            // OBS WebSocket setup guide card for Recording · OBS
            Rectangle {
                id: obsGuideCard
                objectName: "obs-setup-guide"
                visible: page.activeWidget === "Recording"
                width: parent.width
                implicitHeight: obsGuideCol.implicitHeight + 24
                radius: 10
                color: page.kit.inset
                border.width: 2
                border.color: page.kit.ink

                Column {
                    id: obsGuideCol
                    x: 14; y: 12
                    width: parent.width - 28
                    spacing: 8

                    Row {
                        spacing: 8
                        Tag {
                            look: page.kit
                            fill: page.kit.coral
                            label: "OBS 28+"
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "How to enable OBS WebSocket"
                            font: page.kit.strongFont
                            color: page.kit.text
                        }
                    }

                    Repeater {
                        model: [
                            "1. Open OBS Studio and go to Tools → WebSocket Server Settings.",
                            "2. Check Enable WebSocket server and verify Server Port (default 4455) matches below.",
                            "3. If Enable Authentication is on, click Show Connect Info, copy Server Password, and paste it into OBS WebSocket password below (or leave it blank to use the OBS_PASSWORD environment variable).",
                            "4. Click Apply / OK in OBS, then click Apply in Shell Settings."
                        ]
                        delegate: Text {
                            required property string modelData
                            width: obsGuideCol.width
                            wrapMode: Text.WordWrap
                            text: modelData
                            font: page.kit.smallFont
                            color: page.kit.text
                        }
                    }

                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: "Note: A password entered here is stored in your local config.yaml. If you share your config, leave this blank and set OBS_PASSWORD in Windows Environment Variables instead."
                        font: page.kit.smallFont
                        color: page.kit.secondary
                    }
                }
            }

            // Boolean options as a clean 2-column switch grid
            Grid {
                visible: parent.boolKeys.length > 0
                width: parent.width
                columns: 2
                columnSpacing: 12
                rowSpacing: 10
                Repeater {
                    model: parent.parent.boolKeys
                    delegate: Rectangle {
                        id: swRow
                        required property string modelData
                        readonly property bool current: page.bar.settings[page.activeWidget]?.[modelData]
                            ?? Model.options[Model.widgetType(page.activeWidget)][modelData][0]
                        width: Math.floor((parent.width - 12) / 2)
                        height: 46
                        radius: 9
                        color: page.kit.inset
                        border.width: 2
                        border.color: page.kit.ink

                        Text {
                            x: 12
                            width: parent.width - 74
                            anchors.verticalCenter: parent.verticalCenter
                            text: Model.optionLabel(swRow.modelData)
                            font: page.kit.strongFont
                            color: page.kit.text
                            elide: Text.ElideRight
                        }
                        BrutSwitch {
                            objectName: "setting-" + page.activeWidget + "-" + swRow.modelData
                            look: page.kit
                            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            activeFocusOnTab: true
                            Accessible.name: Model.optionLabel(swRow.modelData)
                            checked: swRow.current
                            Keys.onSpacePressed: clicked()
                            onClicked: page.setWidgetOption(page.activeWidget, swRow.modelData, !checked)
                        }
                    }
                }
            }

            // Typed numeric, dropdown, and segmented options driven by Model.optionControlSpec
            Flow {
                visible: parent.choiceKeys.length > 0
                width: parent.width
                spacing: 16
                Repeater {
                    model: parent.parent.choiceKeys
                    delegate: Column {
                        id: optCol
                        required property string modelData
                        readonly property var vals: Model.options[Model.widgetType(page.activeWidget)]?.[modelData] ?? []
                        readonly property var spec: Model.optionControlSpec(page.activeWidget, optCol.modelData, optCol.vals)
                        readonly property var cur: page.bar.settings[page.activeWidget]?.[modelData] ?? spec.fallback
                        property bool secretShown: false
                        width: spec.control === "text" || spec.control === "password"
                            ? parent.width
                            : spec.control === "slider"
                            ? Math.min(parent.width, Math.max(260, Math.floor((parent.width - 16) / 2)))
                            : spec.control === "pills"
                                ? Math.max(220, Math.min(parent.width, spec.values.length * 102))
                                : 220
                        spacing: 6
                        Connections {
                            target: page
                            function onActiveWidgetChanged() { optCol.secretShown = false }
                        }

                        Item {
                            width: parent.width
                            height: optLbl.implicitHeight
                            Text {
                                id: optLbl
                                text: Model.optionLabel(optCol.modelData)
                                font: page.kit.smallFont
                                color: page.kit.secondary
                            }
                            Text {
                                visible: optCol.spec.control === "slider"
                                anchors.right: parent.right
                                text: Model.formatOptionValue(optCol.modelData, optCol.cur)
                                font: page.kit.strongFont
                                color: page.kit.text
                            }
                        }

                        Row {
                            visible: optCol.spec.control === "slider"
                            width: parent.width
                            spacing: 8
                            BrutSlider {
                                id: optSlider
                                objectName: "slider-" + page.activeWidget + "-" + optCol.modelData
                                look: page.kit
                                width: parent.width
                                anchors.verticalCenter: parent.verticalCenter
                                from: optCol.spec.min
                                to: optCol.spec.max
                                stepSize: optCol.spec.step
                                value: Math.max(optCol.spec.min, Math.min(optCol.spec.max, Number(optCol.cur ?? optCol.spec.fallback ?? optCol.spec.min)))
                                Accessible.name: Model.optionLabel(optCol.modelData)
                                onMoved: page.setWidgetOption(page.activeWidget, optCol.modelData, Math.round(value / optCol.spec.step) * optCol.spec.step)
                            }
                        }

                        BrutField {
                            id: optText
                            objectName: "text-" + page.activeWidget + "-" + optCol.modelData
                            visible: optCol.spec.control === "text"
                            look: page.kit
                            width: Math.min(parent.width, 360)
                            placeholderText: optCol.spec.placeholder || String(optCol.spec.fallback ?? "")
                            text: String(optCol.cur ?? optCol.spec.fallback ?? "")
                            Accessible.name: Model.optionLabel(optCol.modelData)
                            onTextEdited: page.setWidgetOption(page.activeWidget, optCol.modelData, text.trim())
                            onEditingFinished: if (!text.trim() && optCol.spec.fallback) page.setWidgetOption(page.activeWidget, optCol.modelData, optCol.spec.fallback)
                        }

                        Row {
                            visible: optCol.spec.control === "password"
                            width: parent.width
                            spacing: 8

                            BrutField {
                                id: optPassword
                                objectName: "password-" + page.activeWidget + "-" + optCol.modelData
                                look: page.kit
                                width: Math.min(Math.max(200, parent.width - revealBtn.width - (clearSecretBtn.visible ? clearSecretBtn.width + 16 : 8)), 380)
                                echoMode: optCol.secretShown ? TextInput.Normal : TextInput.Password
                                passwordCharacter: "•"
                                placeholderText: optCol.spec.placeholder || "Enter password"
                                text: String(optCol.cur ?? "")
                                Accessible.name: Model.optionLabel(optCol.modelData)
                                onTextEdited: page.setWidgetOption(page.activeWidget, optCol.modelData, text)
                            }

                            Raised {
                                id: revealBtn
                                objectName: "password-reveal-" + page.activeWidget + "-" + optCol.modelData
                                look: page.kit
                                height: optPassword.implicitHeight
                                glyph: optCol.secretShown ? "\ued1a" : "\ue7b3"
                                label: optCol.secretShown ? "Hide" : "Show"
                                fill: optCol.secretShown ? page.kit.yellow : page.kit.paper
                                Accessible.name: (optCol.secretShown ? "Hide " : "Show ") + Model.optionLabel(optCol.modelData)
                                onClicked: optCol.secretShown = !optCol.secretShown
                            }

                            Raised {
                                id: clearSecretBtn
                                objectName: "password-clear-" + page.activeWidget + "-" + optCol.modelData
                                visible: String(optCol.cur ?? "") !== ""
                                look: page.kit
                                height: optPassword.implicitHeight
                                label: "Clear"
                                fill: page.kit.face
                                Accessible.name: "Clear " + Model.optionLabel(optCol.modelData)
                                onClicked: {
                                    optCol.secretShown = false
                                    page.setWidgetOption(page.activeWidget, optCol.modelData, "")
                                }
                            }
                        }

                        Flow {
                            visible: optCol.spec.control === "text" && page.activeWidget === "GitHub" && optCol.modelData === "barFormat"
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: [
                                    { label: "Streak + Today", val: "{streak}d · +{today}" },
                                    { label: "Today", val: "+{today} today" },
                                    { label: "Week", val: "+{week} wk" },
                                    { label: "User + Streak", val: "@{user} · {streak}d" },
                                    { label: "Stars", val: "★ {stars}" },
                                    { label: "Year", val: "{year}/yr" },
                                    { label: "Reset default", val: "" }
                                ]
                                delegate: Raised {
                                    required property var modelData
                                    look: page.kit; height: 24
                                    label: modelData.label
                                    fill: String(optCol.cur ?? "") === modelData.val && modelData.val !== "" ? page.kit.yellow : page.kit.face
                                    onClicked: page.setWidgetOption("GitHub", "barFormat", modelData.val)
                                }
                            }
                        }

                        Text {
                            visible: optCol.spec.control === "text" && page.activeWidget === "GitHub" && optCol.modelData === "barFormat"
                            width: parent.width; wrapMode: Text.WordWrap
                            text: "Tokens: {streak} {longest} {today} {week} {year} {unread} {stars} {repos} {followers} {user}"
                            font: page.kit.smallFont; color: page.kit.secondary
                        }

                        BrutField {
                            id: optNum
                            objectName: "number-" + page.activeWidget + "-" + optCol.modelData
                            visible: optCol.spec.control === "number"
                            look: page.kit
                            width: 140
                            text: String(optCol.cur ?? optCol.spec.fallback ?? "")
                            validator: IntValidator { bottom: optCol.spec.min; top: optCol.spec.max }
                            Accessible.name: Model.optionLabel(optCol.modelData)
                            onEditingFinished: {
                                if (acceptableInput) page.setWidgetOption(page.activeWidget, optCol.modelData, parseInt(text, 10))
                                else text = String(optCol.cur ?? optCol.spec.fallback ?? "")
                            }
                        }

                        SegmentedPills {
                            visible: optCol.spec.control === "pills"
                            widgetName: page.activeWidget
                            optionKey: optCol.modelData
                            values: optCol.spec.values
                            currentValue: optCol.cur
                            onPicked: val => page.setWidgetOption(page.activeWidget, optCol.modelData, val)
                        }

                        BrutCombo {
                            id: optDrop
                            objectName: "setting-" + page.activeWidget + "-" + optCol.modelData
                            visible: optCol.spec.control === "combo"
                            look: page.kit
                            width: 210; height: 36
                            model: optCol.spec.values
                            currentIndex: Math.max(0, model.indexOf(optCol.cur))
                            labelFormatter: v => Model.formatOptionValue(optCol.modelData, v)
                            Accessible.name: Model.optionLabel(optCol.modelData)
                            onActivated: idx => page.setWidgetOption(page.activeWidget, optCol.modelData, model[idx])
                        }
                    }
                }
            }
        }

        // Network traffic per-direction speed colors (Download / Upload)
        Column {
            id: ntColorsSec
            objectName: "network-speed-colors"
            visible: Model.widgetType(page.activeWidget) === "NetworkTraffic"
            width: parent.width
            spacing: 10

            Rectangle { width: parent.width; height: 2; color: page.kit.ink; opacity: 0.15 }

            Text {
                text: "Speed colors"
                font: page.kit.strongFont
                color: page.kit.text
            }

            Repeater {
                model: [
                    { key: "downloadColor", label: "Download speed (↓)", fallback: "green" },
                    { key: "uploadColor", label: "Upload speed (↑)", fallback: "coral" }
                ]
                delegate: Column {
                    id: ntRow
                    required property var modelData
                    readonly property string chosen: String(page.bar.settings[page.activeWidget]?.[modelData.key] ?? "")
                    width: ntColorsSec.width
                    spacing: 6

                    Row {
                        width: parent.width
                        spacing: 8
                        Text {
                            width: Math.max(110, parent.width - 230)
                            anchors.verticalCenter: parent.verticalCenter
                            text: ntRow.modelData.label
                            font: page.kit.smallFont
                            color: page.kit.secondary
                        }
                        Raised {
                            objectName: "nt-auto-" + ntRow.modelData.key
                            look: page.kit
                            height: 28; width: 64
                            label: "Auto"
                            fill: ntRow.chosen === "" ? page.kit.yellow : page.kit.paper
                            onClicked: page.setWidgetOption(page.activeWidget, ntRow.modelData.key, "")
                        }
                        BrutField {
                            objectName: "nt-color-" + ntRow.modelData.key
                            look: page.kit
                            width: 96
                            leftPadding: 8; rightPadding: 8
                            placeholderText: "#RRGGBB"
                            Accessible.name: ntRow.modelData.label + " hex"
                            text: ntRow.chosen ? String(Model.resolvedColor(Skin.current, ntRow.chosen, ntRow.modelData.fallback)) : ""
                            validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                            onTextEdited: if (acceptableInput) page.setWidgetOption(page.activeWidget, ntRow.modelData.key, text)
                        }
                        ColorPickButton {
                            look: page.kit
                            swatchSize: 28
                            currentColor: ntRow.chosen
                                ? Model.resolvedColor(Skin.current, ntRow.chosen, ntRow.modelData.fallback)
                                : Model.resolvedColor(Skin.current, ntRow.modelData.fallback, "text")
                            dialogTitle: "Pick " + ntRow.modelData.label.toLowerCase()
                            onPicked: hex => page.setWidgetOption(page.activeWidget, ntRow.modelData.key, hex)
                        }
                    }

                    Flow {
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: Model.colors
                            delegate: Item {
                                id: ntSw
                                required property string modelData
                                readonly property bool picked: ntRow.chosen === modelData
                                width: 22; height: 22
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 5
                                    color: Model.resolvedColor(Skin.current, ntSw.modelData, "face")
                                    border.width: ntSw.picked ? 3 : 1.5
                                    border.color: ntSw.picked ? page.kit.accent : page.kit.ink
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: page.setWidgetOption(page.activeWidget, ntRow.modelData.key, ntSw.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Workspace tile colors (Focused, Displayed, Populated, Empty, Border) for all 4 workspace widgets
        Column {
            id: wsColorsSec
            objectName: "workspace-tile-colors"
            visible: ["WindowsDesktops", "KomorebiWorkspaces", "GlazewmWorkspaces", "MotionWmWorkspaces"].includes(page.activeWidget)
            width: parent.width
            spacing: 10

            Rectangle { width: parent.width; height: 2; color: page.kit.ink; opacity: 0.15 }

            Text {
                text: "Workspace tile colors"
                font: page.kit.strongFont
                color: page.kit.text
            }

            readonly property var wsRows: {
                const list = [
                    { key: "focusedTone", label: "Focused / Active tile", fallback: "slab" }
                ]
                if (page.activeWidget === "GlazewmWorkspaces" || page.activeWidget === "MotionWmWorkspaces")
                    list.push({ key: "activeTone", label: "Displayed (other monitor)", fallback: "sky" })
                list.push({ key: "populatedTone", label: "Populated (has windows)", fallback: "yellow" })
                list.push({ key: "emptyTone", label: "Empty workspace", fallback: "face" })
                list.push({ key: "borderTone", label: "Tile outline & shadow", fallback: "ink" })
                return list
            }

            Repeater {
                model: wsColorsSec.wsRows
                delegate: Column {
                    id: wsRow
                    required property var modelData
                    readonly property string chosen: String(page.bar.settings[page.activeWidget]?.[modelData.key] ?? "")
                    width: wsColorsSec.width
                    spacing: 6

                    Row {
                        width: parent.width
                        spacing: 8
                        Text {
                            width: Math.max(110, parent.width - 230)
                            anchors.verticalCenter: parent.verticalCenter
                            text: wsRow.modelData.label
                            font: page.kit.smallFont
                            color: page.kit.secondary
                        }
                        Raised {
                            look: page.kit
                            height: 28; width: 64
                            label: "Auto"
                            fill: wsRow.chosen === "" ? page.kit.yellow : page.kit.paper
                            onClicked: page.setWidgetOption(page.activeWidget, wsRow.modelData.key, "")
                        }
                        BrutField {
                            objectName: "ws-tone-" + wsRow.modelData.key
                            look: page.kit
                            width: 96
                            leftPadding: 8; rightPadding: 8
                            placeholderText: "#RRGGBB"
                            text: wsRow.chosen ? String(Model.resolvedColor(Skin.current, wsRow.chosen, wsRow.modelData.fallback)) : ""
                            validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                            onTextEdited: if (acceptableInput) page.setWidgetOption(page.activeWidget, wsRow.modelData.key, text)
                        }
                        ColorPickButton {
                            look: page.kit
                            swatchSize: 28
                            currentColor: wsRow.chosen
                                ? Model.resolvedColor(Skin.current, wsRow.chosen, wsRow.modelData.fallback)
                                : Model.resolvedColor(Skin.current, wsRow.modelData.fallback, "accent")
                            dialogTitle: "Pick " + wsRow.modelData.label.toLowerCase()
                            onPicked: hex => page.setWidgetOption(page.activeWidget, wsRow.modelData.key, hex)
                        }
                    }

                    Flow {
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: Model.colors
                            delegate: Item {
                                id: wsSw
                                required property string modelData
                                readonly property bool picked: wsRow.chosen === modelData
                                width: 22; height: 22
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 5
                                    color: Model.resolvedColor(Skin.current, wsSw.modelData, "face")
                                    border.width: wsSw.picked ? 3 : 1.5
                                    border.color: wsSw.picked ? page.kit.accent : page.kit.ink
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: page.setWidgetOption(page.activeWidget, wsRow.modelData.key, wsSw.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Divider before colors
        Rectangle { width: parent.width; height: 2; color: page.kit.ink; opacity: 0.15 }

        // Visual swatch color customizer
        Column {
            width: parent.width
            spacing: 12

            Row {
                width: parent.width
                Text {
                    width: parent.width - 150
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Colors for " + Model.label(page.activeWidget) + " on this bar"
                    font: page.kit.strongFont
                    color: page.kit.text
                }
                Raised {
                    objectName: "reset-widget-colors"
                    look: page.kit
                    height: 30; width: 150
                    visible: !!(page.bar.paint?.[page.activeWidget] || page.bar.settings?.[page.activeWidget])
                    label: "Reset to defaults"
                    fill: page.kit.paper
                    onClicked: {
                        if (page.bar.paint) {
                            delete page.bar.paint[page.activeWidget]
                            if (!Object.keys(page.bar.paint).length) delete page.bar.paint
                        }
                        delete page.bar.settings[page.activeWidget]
                        win.refresh()
                    }
                }
            }

            Repeater {
                model: [
                    { key: "background", label: "Chip background", fallback: "face" },
                    { key: "foreground", label: "Text & icon", fallback: "text" }
                ]
                delegate: Column {
                    id: colorRow
                    required property var modelData
                    readonly property string chosen: page.bar.paint?.[page.activeWidget]?.[modelData.key] ?? ""
                    width: parent.width
                    spacing: 8

                    Row {
                        width: parent.width
                        spacing: 10
                        Text {
                            width: parent.width - 230
                            anchors.verticalCenter: parent.verticalCenter
                            text: colorRow.modelData.label
                            font: page.kit.smallFont
                            color: page.kit.secondary
                        }
                        Raised {
                            look: page.kit
                            height: 30; width: 68
                            label: "Auto"
                            fill: colorRow.chosen === "" ? page.kit.yellow : page.kit.paper
                            onClicked: page.setWidgetColor(page.activeWidget, colorRow.modelData.key, "")
                        }
                        BrutField {
                            objectName: "paint-" + page.activeWidget + "-" + colorRow.modelData.key
                            look: page.kit
                            width: 100
                            leftPadding: 10; rightPadding: 8
                            placeholderText: "#RRGGBB"
                            Accessible.name: colorRow.modelData.label + " hex"
                            text: colorRow.chosen ? String(Model.resolvedColor(Skin.current, colorRow.chosen, colorRow.modelData.fallback)) : ""
                            validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                            onTextEdited: if (acceptableInput) page.setWidgetColor(page.activeWidget, colorRow.modelData.key, text)
                            onEditingFinished: if (!acceptableInput) text = Qt.binding(() => colorRow.chosen
                                ? String(Model.resolvedColor(Skin.current, colorRow.chosen, colorRow.modelData.fallback)) : "")
                        }
                        ColorPickButton {
                            objectName: "picker-" + page.activeWidget + "-" + colorRow.modelData.key
                            look: page.kit
                            swatchSize: 30
                            anchors.verticalCenter: parent.verticalCenter
                            dialogTitle: Model.label(page.activeWidget) + " " + colorRow.modelData.label
                            currentColor: colorRow.modelData.key === "background"
                                ? page.resolvedChipBg(page.activeWidget)
                                : page.resolvedChipFg(page.activeWidget)
                            onPicked: hex => page.setWidgetColor(page.activeWidget, colorRow.modelData.key, hex)
                        }
                    }
                    Flow {
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: Model.colors
                            delegate: AbstractButton {
                                id: sw
                                required property string modelData
                                width: 26; height: 26
                                Accessible.name: colorRow.modelData.label + " " + modelData
                                ToolTip.visible: hovered
                                ToolTip.text: modelData
                                ToolTip.delay: 250
                                onClicked: page.setWidgetColor(page.activeWidget, colorRow.modelData.key, modelData)
                                background: Rectangle {
                                    radius: 6
                                    color: Model.resolvedColor(Skin.current, sw.modelData, colorRow.modelData.fallback)
                                    border.color: page.kit.ink
                                    border.width: colorRow.chosen === sw.modelData ? 3 : sw.hovered ? 2 : 1
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
