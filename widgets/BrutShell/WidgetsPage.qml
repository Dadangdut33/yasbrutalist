pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import Yasb
import "../BrutKit"
import "../BrutSkin"
import "Model.js" as Model

// Redesigned neo-brutalist Bar Widgets editor:
// 1. Live interactive bar layout strip with drag-and-drop across sections and group connectors.
// 2. Searchable visual Widget Catalog drawer to add widgets straight into any section.
// 3. Dedicated Widget Inspector with typed controls (switches, segmented pills, swatches, live chip preview).
Column {
    id: page
    objectName: "widgets-page"

    required property var win
    required property Look kit

    property bool catalogOpen: false
    property string catalogSlot: "center"
    property string catalogQuery: ""
    function consumePendingCatalog() {
        if (win.pendingCatalogQuery) {
            catalogOpen = true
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

    DiskMonitor { id: detectedDisks; updateInterval: 30000 }
    readonly property var availableDriveLetters: {
        const list = []
        for (const d of (detectedDisks.drives ?? [])) {
            const ltr = String(d.letter || "").trim().toUpperCase().replace(/:$/, "")
            if (/^[A-Z]$/.test(ltr) && !list.includes(ltr)) list.push(ltr)
        }
        for (const d of Model.selectedDrives(bar.settings.Performance)) {
            if (!list.includes(d)) list.push(d)
        }
        if (!list.length) list.push("C")
        return list
    }

    spacing: 16

    function selectWidget(name) {
        win.openWidget = name
        catalogOpen = false
        win.grouping = false
    }

    function setWidgetOption(widgetName, key, value) {
        if (!bar.settings[widgetName]) bar.settings[widgetName] = {}
        bar.settings[widgetName][key] = value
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
        const custom = bar.paint?.[widgetName]?.background
        if (custom) return Model.resolvedColor(Skin.current, custom, "face")
        const vivid = win.draft.colorfulWidgets && Model.colorfulTone(widgetName)
        if (vivid && Skin.current[vivid]) return Skin.current[vivid]
        // Mirror layouts/neobrutal.qml's real chip colors (including dark/Matugen neutral faces)
        if (widgetName === "Divider") return Skin.current.inset
        if (widgetName === "ControlCenter" || widgetName === "Performance") return Skin.current.face
        const darkNeutral = ["Clipboard", "ClipboardPlus", "Notes", "Tasks", "Weather",
            "WallpaperChooser", "NetworkTraffic", "PowerPlan", "RecycleBin", "VolumeBrightness"]
        if (Skin.isDark && darkNeutral.includes(widgetName)) return Skin.current.face
        const tone = Model.meta(widgetName).tone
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
                bar[slotName].splice(idx, 1)
                if (win.openWidget === widgetName) win.openWidget = Model.placed(bar)[0] ?? ""
                win.refresh()
            }
        )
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
                width: parent.width - 270
                spacing: 2
                Text {
                    text: "Bar layout  ·  " + Model.title(page.bar)
                    font: page.kit.titleFont
                    color: page.kit.text
                }
                Text {
                    width: parent.width
                    text: "Click any chip to customize it. Drag chips to reorder or move across sections."
                    font: page.kit.smallFont
                    color: page.kit.secondary
                    wrapMode: Text.WordWrap
                }
            }
            Row {
                spacing: 10
                anchors.verticalCenter: parent.verticalCenter
                Raised {
                    objectName: "open-catalog"
                    look: page.kit
                    height: 36
                    width: 128
                    glyph: page.catalogOpen ? "\ue711" : "\ue710"
                    label: page.catalogOpen ? "Close catalog" : "Add widget"
                    fill: page.catalogOpen ? page.kit.yellow : page.kit.green
                    onClicked: {
                        page.catalogOpen = !page.catalogOpen
                        if (page.catalogOpen) win.grouping = false
                    }
                }
                Raised {
                    objectName: "group-builder"
                    look: page.kit
                    height: 36
                    width: 120
                    glyph: "\ue71b"
                    label: win.grouping ? "Close group" : "Group..."
                    fill: win.grouping ? page.kit.yellow : page.kit.paper
                    onClicked: {
                        win.grouping = !win.grouping
                        if (win.grouping) page.catalogOpen = false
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
                                readonly property bool isDragging: page.dragWidget === modelData
                                readonly property bool isDropSlot: page.dragWidget !== "" && page.dragWidget !== modelData
                                    && page.dropSlot === lane.slotName && page.dropIndex === index

                                width: chipRow.implicitWidth + 24 + (groupedNext ? 14 : 0)
                                height: 36
                                opacity: isDragging ? 0.45 : 1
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
                                        Text {
                                            text: Model.meta(chipWrap.modelData).icon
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

    // 2. Searchable Visual Widget Catalog
    CardBox {
        visible: page.catalogOpen

        Row {
            width: parent.width
            spacing: 12
            Column {
                width: parent.width - 390
                spacing: 2
                Text { text: "Widget catalog"; font: page.kit.titleFont; color: page.kit.text }
                Text { text: "Choose a section and click any widget to add it to this bar."; font: page.kit.smallFont; color: page.kit.secondary }
            }
            Row {
                spacing: 6
                anchors.verticalCenter: parent.verticalCenter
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
                placeholderText: "Filter..."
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

        Grid {
            width: parent.width
            columns: 3
            columnSpacing: 12
            rowSpacing: 12

            Repeater {
                model: Object.keys(Model.options).filter(n => {
                    if (n === "Taskbar") return false
                    const q = page.catalogQuery.trim().toLowerCase()
                    if (!q) return true
                    return (Model.label(n) + " " + n + " " + Model.meta(n).desc).toLowerCase().includes(q)
                })
                delegate: Rectangle {
                    id: catItem
                    required property string modelData
                    readonly property string placedIn: Model.slots.find(s => page.bar[s].includes(modelData)) ?? ""
                    readonly property bool alreadyOnBar: placedIn !== ""
                    readonly property var info: Model.meta(modelData)

                    width: Math.floor((parent.width - 24) / 3)
                    height: 82
                    radius: 10
                    color: catArea.containsMouse ? page.kit.highlight : (alreadyOnBar ? page.kit.inset : page.kit.paper)
                    border.width: 2
                    border.color: page.kit.ink
                    Behavior on color { ColorAnimation { duration: Motion.ms(90) } }

                    Rectangle {
                        readonly property color tileBg: page.resolvedChipBg(catItem.modelData)
                        x: 10; y: 12
                        width: 34; height: 34; radius: 8
                        color: tileBg
                        border.width: 2; border.color: page.kit.ink
                        Text {
                            anchors.centerIn: parent
                            text: catItem.info.icon
                            font.family: page.kit.iconFont.family
                            font.pixelSize: 16
                            color: page.contrastFor(parent.tileBg)
                        }
                    }

                    Column {
                        x: 54; y: 10
                        width: parent.width - 64
                        spacing: 3
                        Row {
                            width: parent.width
                            spacing: 6
                            Text {
                                width: parent.width - (catBadge.visible ? catBadge.width + 6 : 0)
                                text: Model.label(catItem.modelData)
                                font: page.kit.strongFont
                                color: page.kit.text
                                elide: Text.ElideRight
                            }
                            Rectangle {
                                id: catBadge
                                visible: catItem.alreadyOnBar
                                width: badgeTxt.implicitWidth + 10
                                height: 18
                                radius: 5
                                color: page.kit.accent
                                border.width: 1; border.color: page.kit.ink
                                Text {
                                    id: badgeTxt
                                    anchors.centerIn: parent
                                    text: page.slotLabels[Model.slots.indexOf(catItem.placedIn)] ?? ""
                                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Bold
                                    color: page.kit.onFill
                                }
                            }
                        }
                        Text {
                            width: parent.width
                            text: catItem.info.desc
                            font: page.kit.smallFont
                            color: page.kit.secondary
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: catArea
                        objectName: "catalog-add-" + catItem.modelData
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (catItem.alreadyOnBar) {
                                page.selectWidget(catItem.modelData)
                                page.catalogOpen = false
                                return
                            }
                            page.bar[page.catalogSlot].push(catItem.modelData)
                            win.openWidget = catItem.modelData
                            win.refresh()
                            page.catalogOpen = false
                        }
                    }
                }
            }
        }
    }

    // 3. Dedicated Widget Inspector Card
    CardBox {
        visible: page.activeWidget !== ""

        // Inspector header strip with live chip preview & toolbar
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

                Item {
                    width: parent.width
                    height: Math.max(44, inspectorMeta.implicitHeight)

                    // Live neo-brutalist chip preview
                    Item {
                        id: previewChip
                        width: Math.max(90, previewContent.implicitWidth + 24) + 3
                        height: 44
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle {
                            x: 3; y: 3
                            width: parent.width - 3; height: parent.height - 3
                            radius: 8; color: page.kit.ink
                        }
                        Rectangle {
                            width: parent.width - 3; height: parent.height - 3
                            radius: 8
                            color: page.resolvedChipBg(page.activeWidget)
                            border.width: 2; border.color: page.kit.ink
                            Row {
                                id: previewContent
                                anchors.centerIn: parent
                                spacing: 7
                                Text {
                                    text: Model.meta(page.activeWidget).icon
                                    font.family: page.kit.iconFont.family
                                    font.pixelSize: 16
                                    color: page.resolvedChipFg(page.activeWidget)
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: Model.label(page.activeWidget)
                                    font: page.kit.strongFont
                                    color: page.resolvedChipFg(page.activeWidget)
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }

                    Column {
                        id: inspectorMeta
                        x: previewChip.width + 14
                        width: Math.max(120, parent.width - previewChip.width - removeActiveBtn.width - 28)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        Text {
                            text: Model.label(page.activeWidget)
                            font: page.kit.titleFont
                            color: page.kit.text
                        }
                        Text {
                            width: parent.width
                            text: Model.meta(page.activeWidget).desc
                            font: page.kit.smallFont
                            color: page.kit.secondary
                            wrapMode: Text.WordWrap
                        }
                    }

                    Raised {
                        id: removeActiveBtn
                        objectName: "remove-active-widget"
                        look: page.kit
                        height: 34
                        width: 92
                        anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter }
                        label: "Remove"
                        fill: page.kit.coral
                        onClicked: page.requestRemove(page.activeWidget, page.activeSlot, page.activeIndex)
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
                            { id: "popup", label: "Open Clock & Calendar popup" },
                            { id: "dashboard", label: "Open Dashboard" }
                        ]
                        delegate: Raised {
                            required property var modelData
                            objectName: "pill-BrutClock-clickAction-" + modelData.id
                            look: page.kit; height: 32
                            label: modelData.label
                            fill: (page.bar.settings.BrutClock?.clickAction ?? "popup") === modelData.id ? page.kit.yellow : page.kit.paper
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

        // Special rich editor: System monitor (Performance)
        Column {
            visible: page.activeWidget === "Performance"
            width: parent.width
            spacing: 14

            Row {
                width: parent.width
                spacing: 16
                Column {
                    width: 250; spacing: 6
                    Text { text: "Default meter style"; font: page.kit.smallFont; color: page.kit.secondary }
                    ComboBox {
                        id: perfDisplay
                        objectName: "setting-Performance-display"
                        width: parent.width; height: 36
                        model: Model.options.Performance.display
                        currentIndex: model.indexOf(page.bar.settings.Performance?.display ?? model[0])
                        onActivated: idx => page.setWidgetOption("Performance", "display", model[idx])
                        background: Rectangle { color: perfDisplay.hovered ? page.kit.highlight : page.kit.face; radius: 7; border.width: 2; border.color: page.kit.ink }
                        contentItem: Text { text: page.bar.settings.Performance?.display ?? Model.options.Performance.display[0]; color: page.kit.text; font: page.kit.strongFont; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; leftPadding: 10; rightPadding: 24 }
                        indicator: Text { x: perfDisplay.width - 22; anchors.verticalCenter: parent.verticalCenter; text: "▾"; color: page.kit.text }
                        delegate: ItemDelegate {
                            required property var modelData
                            width: perfDisplay.width - 8; height: 32
                            contentItem: Text { text: String(parent.modelData); color: page.kit.text; font: page.kit.strongFont; verticalAlignment: Text.AlignVCenter; leftPadding: 10 }
                            background: Rectangle { radius: 5; color: parent.hovered || parent.highlighted ? page.kit.highlight : page.kit.face }
                        }
                        popup: Popup {
                            y: perfDisplay.height + 4; width: perfDisplay.width
                            height: Math.min(228, perfList.contentHeight + 10); padding: 4
                            contentItem: ListView {
                                id: perfList; clip: true; implicitHeight: contentHeight
                                model: perfDisplay.popup.visible ? perfDisplay.delegateModel : null
                                currentIndex: perfDisplay.highlightedIndex; boundsBehavior: Flickable.StopAtBounds
                                ScrollBar.vertical: BrutScrollBar { look: page.kit }
                                SmoothWheel { flickable: perfList; step: 84 }
                            }
                            background: Rectangle { radius: 8; color: page.kit.face; border.width: 2; border.color: page.kit.ink }
                        }
                    }
                }
                Column {
                    width: parent.width - 266; spacing: 6
                    Text { text: "Refresh interval"; font: page.kit.smallFont; color: page.kit.secondary }
                    BrutCombo {
                        objectName: "setting-Performance-updateInterval"
                        look: page.kit
                        width: 220; height: 36
                        model: Model.sortedOptionValues("updateInterval", Model.options.Performance.updateInterval)
                        currentIndex: Math.max(0, model.indexOf(page.bar.settings.Performance?.updateInterval ?? Model.options.Performance.updateInterval[0]))
                        labelFormatter: v => Model.formatOptionValue("updateInterval", v)
                        Accessible.name: "Performance refresh interval"
                        onActivated: idx => page.setWidgetOption("Performance", "updateInterval", model[idx])
                    }
                }
            }

            Text { text: "Meters, multi-GPU selection & per-metric colors"; font: page.kit.strongFont; color: page.kit.text }

            Column {
                width: parent.width
                spacing: 8
                Repeater {
                    model: [
                        { key: "cpu", modeKey: "cpuMode", colorKey: "cpuColor", defTone: "green", label: "CPU", def: true },
                        { key: "memory", modeKey: "memoryMode", colorKey: "memoryColor", defTone: "purple", label: "Memory", def: true },
                        { key: "gpu", modeKey: "gpuMode", colorKey: "gpuColor", defTone: "accent", label: "GPU (multi-GPU)", def: false, extra: "gpuIndex" },
                        { key: "vram", modeKey: "vramMode", colorKey: "vramColor", defTone: "pink", label: "Video memory (VRAM)", def: false },
                        { key: "disk", modeKey: "diskMode", colorKey: "diskColor", defTone: "yellow", label: "Storage", def: false, extra: "drive" }
                    ]
                    delegate: Rectangle {
                        id: meterRow
                        required property var modelData
                        readonly property bool on: page.bar.settings.Performance?.[modelData.key] ?? modelData.def
                        readonly property string curColor: page.bar.settings.Performance?.[modelData.colorKey] ?? ""
                        width: parent.width
                        height: on ? 88 : 48
                        radius: 9
                        color: on ? page.kit.inset : page.kit.paper
                        border.width: 2
                        border.color: page.kit.ink

                        Column {
                            anchors { fill: parent; leftMargin: 12; rightMargin: 12; topMargin: 8; bottomMargin: 8 }
                            spacing: 8

                            Row {
                                width: parent.width
                                height: 32
                                spacing: 12

                                BrutSwitch {
                                    objectName: "setting-Performance-" + meterRow.modelData.key
                                    look: page.kit
                                    anchors.verticalCenter: parent.verticalCenter
                                    activeFocusOnTab: true
                                    Accessible.name: meterRow.modelData.label
                                    checked: meterRow.on
                                    Keys.onSpacePressed: clicked()
                                    onClicked: page.setWidgetOption("Performance", meterRow.modelData.key, !checked)
                                }
                                Text {
                                    width: 175
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: meterRow.modelData.label
                                    font: page.kit.strongFont
                                    color: page.kit.text
                                }
                                ComboBox {
                                    id: mStyle
                                    width: 158; height: 32
                                    anchors.verticalCenter: parent.verticalCenter
                                    enabled: meterRow.on
                                    opacity: enabled ? 1 : 0.45
                                    model: Model.meterModes
                                    currentIndex: model.indexOf(page.bar.settings.Performance?.[meterRow.modelData.modeKey] ?? "inherit")
                                    onActivated: idx => page.setWidgetOption("Performance", meterRow.modelData.modeKey, model[idx])
                                    background: Rectangle { color: mStyle.hovered ? page.kit.highlight : page.kit.face; radius: 7; border.width: 2; border.color: page.kit.ink }
                                    contentItem: Text { text: page.bar.settings.Performance?.[meterRow.modelData.modeKey] ?? "inherit"; color: page.kit.text; font: page.kit.smallFont; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; leftPadding: 8; rightPadding: 20 }
                                    indicator: Text { x: mStyle.width - 18; anchors.verticalCenter: parent.verticalCenter; text: "▾"; color: page.kit.text }
                                    delegate: ItemDelegate {
                                        required property var modelData
                                        width: mStyle.width - 8; height: 30
                                        contentItem: Text { text: String(parent.modelData); color: page.kit.text; font: page.kit.smallFont; verticalAlignment: Text.AlignVCenter; leftPadding: 10 }
                                        background: Rectangle { radius: 5; color: parent.hovered || parent.highlighted ? page.kit.highlight : page.kit.face }
                                    }
                                    popup: Popup {
                                        y: mStyle.height + 4; width: mStyle.width
                                        height: Math.min(228, mStyleList.contentHeight + 10); padding: 4
                                        contentItem: ListView {
                                            id: mStyleList; clip: true; implicitHeight: contentHeight
                                            model: mStyle.popup.visible ? mStyle.delegateModel : null
                                            currentIndex: mStyle.highlightedIndex; boundsBehavior: Flickable.StopAtBounds
                                            ScrollBar.vertical: BrutScrollBar { look: page.kit }
                                            SmoothWheel { flickable: mStyleList; step: 84 }
                                        }
                                        background: Rectangle { radius: 8; color: page.kit.face; border.width: 2; border.color: page.kit.ink }
                                    }
                                }
                                Row {
                                    visible: meterRow.modelData.extra === "gpuIndex"
                                    spacing: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    Text { text: "GPUs:"; font: page.kit.smallFont; color: page.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                                    Repeater {
                                        model: Model.options.Performance.gpuIndex
                                        delegate: Raised {
                                            required property int modelData
                                            readonly property var selectedList: Model.selectedGpus(page.bar.settings.Performance)
                                            readonly property bool picked: selectedList.includes(modelData)
                                            objectName: "perf-gpu-" + modelData
                                            look: page.kit; height: 28; width: 40
                                            label: "#" + modelData
                                            Accessible.name: "Toggle GPU " + modelData
                                            fill: picked ? page.kit.yellow : page.kit.face
                                            onClicked: {
                                                const cur = selectedList.slice()
                                                const idx = cur.indexOf(modelData)
                                                if (idx >= 0) {
                                                    if (cur.length <= 1) return
                                                    cur.splice(idx, 1)
                                                } else {
                                                    cur.push(modelData)
                                                    cur.sort((a, b) => a - b)
                                                }
                                                page.setWidgetOption("Performance", "gpus", cur)
                                                page.setWidgetOption("Performance", "gpuIndex", cur[0])
                                            }
                                        }
                                    }
                                }
                                Flow {
                                    visible: meterRow.modelData.extra === "drive"
                                    width: Math.max(120, parent.width - 420)
                                    spacing: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    Text { text: "Drives:"; height: 28; verticalAlignment: Text.AlignVCenter; font: page.kit.smallFont; color: page.kit.secondary }
                                    Repeater {
                                        model: page.availableDriveLetters
                                        delegate: Raised {
                                            required property string modelData
                                            readonly property var selectedList: Model.selectedDrives(page.bar.settings.Performance)
                                            readonly property bool picked: selectedList.includes(modelData)
                                            objectName: "perf-drive-" + modelData
                                            look: page.kit; height: 28; width: 42
                                            label: modelData + ":"
                                            Accessible.name: "Toggle drive " + modelData
                                            fill: picked ? page.kit.yellow : page.kit.face
                                            onClicked: {
                                                const cur = selectedList.slice()
                                                const idx = cur.indexOf(modelData)
                                                if (idx >= 0) {
                                                    if (cur.length <= 1) return
                                                    cur.splice(idx, 1)
                                                } else {
                                                    cur.push(modelData)
                                                }
                                                page.setWidgetOption("Performance", "drives", cur)
                                                page.setWidgetOption("Performance", "drive", cur[0])
                                            }
                                        }
                                    }
                                    ComboBox {
                                        id: driveAddPick
                                        width: 72; height: 28
                                        model: ["+"].concat(Model.drives.filter(l => !page.availableDriveLetters.includes(l)))
                                        currentIndex: 0
                                        onActivated: idx => {
                                            if (idx <= 0) return
                                            const ltr = model[idx]
                                            const cur = Model.selectedDrives(page.bar.settings.Performance).slice()
                                            if (!cur.includes(ltr)) {
                                                cur.push(ltr)
                                                page.setWidgetOption("Performance", "drives", cur)
                                                page.setWidgetOption("Performance", "drive", cur[0])
                                            }
                                            currentIndex = 0
                                        }
                                        background: Rectangle { color: driveAddPick.hovered ? page.kit.highlight : page.kit.face; radius: 7; border.width: 2; border.color: page.kit.ink }
                                        contentItem: Text { text: "+ Drive"; color: page.kit.text; font: page.kit.smallFont; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; rightPadding: 12 }
                                        indicator: Text { x: driveAddPick.width - 14; anchors.verticalCenter: parent.verticalCenter; text: "▾"; color: page.kit.text; font.pixelSize: 10 }
                                        delegate: ItemDelegate {
                                            required property var modelData
                                            width: driveAddPick.width - 8; height: 28
                                            contentItem: Text { text: parent.modelData === "+" ? "Add…" : (parent.modelData + ":"); color: page.kit.text; font: page.kit.smallFont; verticalAlignment: Text.AlignVCenter; leftPadding: 8 }
                                            background: Rectangle { radius: 5; color: parent.hovered || parent.highlighted ? page.kit.highlight : page.kit.face }
                                        }
                                        popup: Popup {
                                            y: driveAddPick.height + 4; width: 88
                                            height: Math.min(200, driveList.contentHeight + 10); padding: 4
                                            contentItem: ListView {
                                                id: driveList; clip: true; implicitHeight: contentHeight
                                                model: driveAddPick.popup.visible ? driveAddPick.delegateModel : null
                                                currentIndex: driveAddPick.highlightedIndex; boundsBehavior: Flickable.StopAtBounds
                                                ScrollBar.vertical: BrutScrollBar { look: page.kit }
                                                SmoothWheel { flickable: driveList; step: 84 }
                                            }
                                            background: Rectangle { radius: 8; color: page.kit.face; border.width: 2; border.color: page.kit.ink }
                                        }
                                    }
                                }
                            }

                            // Per-metric color swatch strip
                            Row {
                                visible: meterRow.on
                                width: parent.width; height: 28; spacing: 6
                                Text { text: "Color:"; font: page.kit.smallFont; color: page.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                                Raised {
                                    objectName: "perf-color-" + meterRow.modelData.key + "-auto"
                                    look: page.kit; height: 24
                                    label: "Auto"
                                    fill: meterRow.curColor === "" ? page.kit.yellow : page.kit.face
                                    onClicked: page.setWidgetOption("Performance", meterRow.modelData.colorKey, "")
                                }
                                Repeater {
                                    model: ["accent", "green", "sky", "teal", "yellow", "orange", "coral", "pink", "purple", "text"]
                                    delegate: AbstractButton {
                                        id: pSw
                                        required property string modelData
                                        objectName: "perf-color-" + meterRow.modelData.key + "-" + modelData
                                        width: 22; height: 22; anchors.verticalCenter: parent.verticalCenter
                                        onClicked: page.setWidgetOption("Performance", meterRow.modelData.colorKey, modelData)
                                        background: Rectangle {
                                            radius: 5
                                            color: Model.resolvedColor(Skin.current, pSw.modelData, meterRow.modelData.defTone)
                                            border.color: page.kit.ink
                                            border.width: meterRow.curColor === pSw.modelData || pSw.hovered ? 3 : 1.5
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Secondary GPU (#1) distinct color picker when 2+ GPUs are selected
            Row {
                visible: (page.bar.settings.Performance?.gpu ?? false) && Model.selectedGpus(page.bar.settings.Performance).length > 1
                width: parent.width; height: 30; spacing: 6
                Text { text: "2nd GPU color:"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                Raised {
                    objectName: "perf-color-gpu1-auto"
                    look: page.kit; height: 24; label: "Auto"
                    fill: !(page.bar.settings.Performance?.gpu1Color) ? page.kit.yellow : page.kit.face
                    onClicked: page.setWidgetOption("Performance", "gpu1Color", "")
                }
                Repeater {
                    model: ["teal", "sky", "green", "yellow", "orange", "coral", "pink", "purple"]
                    delegate: AbstractButton {
                        id: g2Sw
                        required property string modelData
                        objectName: "perf-color-gpu1-" + modelData
                        width: 22; height: 22; anchors.verticalCenter: parent.verticalCenter
                        onClicked: page.setWidgetOption("Performance", "gpu1Color", modelData)
                        background: Rectangle {
                            radius: 5
                            color: Model.resolvedColor(Skin.current, g2Sw.modelData, "teal")
                            border.color: page.kit.ink
                            border.width: (page.bar.settings.Performance?.gpu1Color ?? "") === g2Sw.modelData || g2Sw.hovered ? 3 : 1.5
                        }
                    }
                }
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

            readonly property var allKeys: page.activeWidget === "Visualizer" ? [] : Object.keys(Model.options[page.activeWidget] ?? {}).filter(k => !(page.activeWidget === "ActiveWindow" && (k === "emptyText" || k === "emptyIcon")))
            readonly property var boolKeys: allKeys.filter(k => typeof Model.options[page.activeWidget][k][0] === "boolean")
            readonly property var choiceKeys: allKeys.filter(k => typeof Model.options[page.activeWidget][k][0] !== "boolean")

            Text {
                visible: page.activeWidget === "Media" || page.activeWidget === "Lyrics"
                width: parent.width; wrapMode: Text.WordWrap
                font: page.kit.smallFont; color: page.kit.secondary
                text: "Lyrics use the provider priority list, caching, underline mode, and manual-search rules in Shell Settings → Lyrics."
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
                            ?? Model.options[page.activeWidget][modelData][0]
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
                        readonly property var vals: Model.options[page.activeWidget]?.[modelData] ?? []
                        readonly property var spec: Model.optionControlSpec(page.activeWidget, optCol.modelData, optCol.vals)
                        readonly property var cur: page.bar.settings[page.activeWidget]?.[modelData] ?? spec.fallback
                        width: spec.control === "slider"
                            ? Math.min(parent.width, Math.max(260, Math.floor((parent.width - 16) / 2)))
                            : spec.control === "pills"
                                ? Math.max(220, Math.min(parent.width, spec.values.length * 102))
                                : 220
                        spacing: 6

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
                        Rectangle {
                            width: 28; height: 28; radius: 7
                            anchors.verticalCenter: parent.verticalCenter
                            color: colorRow.modelData.key === "background"
                                ? page.resolvedChipBg(page.activeWidget)
                                : page.resolvedChipFg(page.activeWidget)
                            border.width: 2; border.color: page.kit.ink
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
