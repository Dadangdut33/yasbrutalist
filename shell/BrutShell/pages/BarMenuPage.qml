pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Controls.Basic
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

// Revamped 2-column Interactive Bar Right-Click Menu Studio:
// - Left: Live clickable neo-brutalist menu canvas (click to select/edit, instant scroll & highlight on add)
// - Right: Focused Inspector for the selected item + Add Item catalog with instant insertion & templates
// - Top: Compact toolbar with quick add buttons, live action feedback banner, and collapsible sizing panel
Column {
    id: page
    objectName: "bar-menu-page"

    required property var win
    required property Look kit

    property string selectedId: ""
    property string justAddedId: ""
    property string statusNote: ""
    property int rightTab: 0         // 0 = Edit Selected, 1 = Add Item
    property bool showHidden: true   // In live canvas: dim disabled items vs hide completely
    property bool sizingOpen: false
    property bool insertAfterSelected: true
    property string builtinQuery: ""

    readonly property var cfg: Model.barMenuSettings(win.draft)
    readonly property var items: cfg.items
    readonly property int selectedIndex: {
        if (!items.length) return -1
        const idx = items.findIndex(it => it.id === selectedId)
        return idx >= 0 ? idx : 0
    }
    readonly property var selectedItem: selectedIndex >= 0 ? items[selectedIndex] : null
    readonly property int enabledActionCount: items.filter(it => it.enabled && (it.type === "builtin" || it.type === "custom")).length
    readonly property int customCount: items.filter(it => it.type === "custom").length
    readonly property var presentBuiltins: {
        const s = {}
        for (const it of items) if (it.type === "builtin") s[it.action] = true
        return s
    }
    readonly property var filteredBuiltins: {
        const q = builtinQuery.trim().toLowerCase()
        return Model.barMenuActions.filter(a => {
            if (!q) return true
            return (a.label + " " + a.group + " " + a.desc).toLowerCase().includes(q)
        })
    }

    spacing: 14

    Timer {
        id: flashTimer
        interval: 3200
        onTriggered: {
            page.justAddedId = ""
            page.statusNote = ""
        }
    }

    function ensureMenu() {
        if (!win.draft.barMenu) {
            win.draft.barMenu = Model.barMenuSettings(win.draft)
        } else if (!Array.isArray(win.draft.barMenu.items)) {
            win.draft.barMenu.items = Model.defaultBarMenuItems()
        }
        return win.draft.barMenu
    }

    function setMenuProp(key, val) {
        const bm = ensureMenu()
        bm[key] = val
        win.refresh()
    }

    function setItemProp(index, key, val) {
        const bm = ensureMenu()
        if (index < 0 || index >= bm.items.length) return
        const next = Object.assign({}, bm.items[index])
        if (val === undefined) delete next[key]
        else next[key] = val
        bm.items[index] = next
        win.refresh()
    }

    function setCustomKind(index, kind) {
        const bm = ensureMenu()
        if (index < 0 || index >= bm.items.length) return
        const next = Object.assign({}, bm.items[index], { kind: kind })
        if (kind === "command") {
            if (!next.command) next.command = "wt.exe"
            delete next.url; delete next.action
        } else if (kind === "url") {
            if (!next.url) next.url = "ms-settings:"
            delete next.command; delete next.action
        } else {
            if (!next.action) next.action = "launcher"
            delete next.command; delete next.url
        }
        bm.items[index] = next
        win.refresh()
    }

    function moveItem(index, delta) {
        const bm = ensureMenu()
        const target = index + delta
        if (target < 0 || target >= bm.items.length) return
        const row = bm.items.splice(index, 1)[0]
        bm.items.splice(target, 0, row)
        selectedId = row.id
        win.refresh()
        Qt.callLater(() => menuCanvasList.positionViewAtIndex(target, ListView.Contain))
    }

    function addEntry(entryType, seed, focusInspector) {
        const bm = ensureMenu()
        const entry = Model.newBarMenuEntry(bm.items, entryType, seed)
        let targetIdx = bm.items.length
        if (insertAfterSelected && selectedIndex >= 0 && selectedIndex < bm.items.length) {
            targetIdx = selectedIndex + 1
            bm.items.splice(targetIdx, 0, entry)
        } else {
            bm.items.push(entry)
        }
        selectedId = entry.id
        justAddedId = entry.id
        statusNote = "Added \"" + displayLabel(entry) + "\" at #" + (targetIdx + 1) + " — edit details on the right"
        flashTimer.restart()
        if (focusInspector !== false) rightTab = 0
        win.refresh()
        Qt.callLater(() => menuCanvasList.positionViewAtIndex(targetIdx, ListView.Center))
    }

    function duplicateSelected() {
        const it = selectedItem
        if (!it || it.type === "builtin") return
        addEntry(it.type, it, true)
    }

    function requestRemove(index) {
        const item = items[index]
        if (!item) return
        const title = displayLabel(item)
        win.askConfirm(
            "Remove menu entry?",
            "Remove \"" + title + "\" from the bar right-click menu?",
            "Remove entry",
            () => {
                const bm = ensureMenu()
                const removedId = bm.items[index]?.id
                bm.items.splice(index, 1)
                if (selectedId === removedId) {
                    const nextIdx = Math.min(index, bm.items.length - 1)
                    selectedId = nextIdx >= 0 ? bm.items[nextIdx].id : ""
                }
                statusNote = "Removed \"" + title + "\""
                flashTimer.restart()
                win.refresh()
            }
        )
    }

    function resetDefaults() {
        win.askConfirm(
            "Reset bar right-click menu?",
            "Restore the default menu sections, built-in entries, width, and height? Any custom entries will be removed.",
            "Reset menu",
            () => {
                selectedId = ""
                justAddedId = ""
                delete win.draft.barMenu
                statusNote = "Restored default bar menu"
                flashTimer.restart()
                win.refresh()
            }
        )
    }

    function displayLabel(item) {
        if (!item) return ""
        if (item.type === "header") return item.label || "Section"
        if (item.type === "separator") return "Divider line"
        if (item.type === "builtin") {
            if (item.label) return item.label
            return Model.barMenuActionMeta(item.action)?.label ?? item.action
        }
        return item.label || "Custom action"
    }

    function displayGlyph(item) {
        if (!item) return ""
        if (item.type === "header") return "\ue8fd"
        if (item.type === "separator") return "\ue949"
        if (item.type === "builtin") {
            if (item.glyph) return item.glyph
            return Model.barMenuActionMeta(item.action)?.glyph ?? "\ue713"
        }
        return item.glyph || "\ue756"
    }

    function displaySub(item) {
        if (!item) return ""
        if (item.type === "header") return "Section header"
        if (item.type === "separator") return "Horizontal divider"
        if (item.type === "builtin") return Model.barMenuActionMeta(item.action)?.desc ?? item.action
        if (item.kind === "command") return "Run · " + (item.command || "(empty)")
        if (item.kind === "url") return "Open · " + (item.url || "(empty)")
        return "Action · " + (Model.barMenuActionMeta(item.action)?.label ?? item.action)
    }

    // ==================== 1. COMPACT TOP ACTION BAR & COLLAPSIBLE SIZING ====================
    Rectangle {
        width: page.width
        height: topBarCol.implicitHeight + 24
        radius: 14
        color: page.kit.face
        border.width: 2; border.color: page.kit.ink

        Column {
            id: topBarCol
            x: 16; y: 12
            width: parent.width - 32
            spacing: 10

            Item {
                width: parent.width
                height: 36

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "ADD:"
                        font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black; font.letterSpacing: 0.8
                        color: page.kit.secondary
                    }
                    Raised {
                        objectName: "bm-add-custom"
                        look: page.kit; height: 32
                        glyph: "\ue710"; label: "Custom App / Link"
                        fill: page.kit.green
                        onClicked: page.addEntry("custom", { label: "Custom shortcut", glyph: "\ue756", kind: "command", command: "wt.exe" }, true)
                    }
                    Raised {
                        objectName: "bm-add-header"
                        look: page.kit; height: 32
                        glyph: "\ue710"; label: "Section"
                        fill: page.kit.yellow
                        onClicked: page.addEntry("header", { label: "Custom" }, true)
                    }
                    Raised {
                        objectName: "bm-add-sep"
                        look: page.kit; height: 32
                        glyph: "\ue710"; label: "Divider"
                        fill: page.kit.paper
                        onClicked: page.addEntry("separator", null, true)
                    }
                }

                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 8
                    Raised {
                        objectName: "bm-toggle-sizing"
                        look: page.kit; height: 32
                        glyph: "\ue713"; label: "Menu Size & Style"
                        fill: page.sizingOpen ? page.kit.yellow : page.kit.paper
                        onClicked: page.sizingOpen = !page.sizingOpen
                    }
                    Raised {
                        objectName: "bm-reset"
                        look: page.kit; height: 32
                        glyph: "\ue777"; label: "Reset Defaults"
                        fill: page.kit.paper
                        onClicked: page.resetDefaults()
                    }
                }
            }

            // Instant feedback banner whenever an item is added/removed/reset
            Rectangle {
                objectName: "bm-status-banner"
                visible: page.statusNote !== ""
                width: parent.width; height: 30; radius: 8
                color: page.kit.green; border.width: 1.5; border.color: page.kit.ink
                Row {
                    anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 10 }
                    spacing: 7
                    Text { text: "\ue73e"; font.family: page.kit.iconFont.family; font.pixelSize: 13; color: page.kit.onFill; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: page.statusNote; font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Bold; color: page.kit.onFill; anchors.verticalCenter: parent.verticalCenter }
                }
            }

            // Collapsible Menu Size & Display drawer
            Rectangle {
                visible: page.sizingOpen
                width: parent.width
                height: sizingGrid.implicitHeight + 20
                radius: 10
                color: page.kit.inset
                border.width: 2; border.color: page.kit.ink

                Column {
                    id: sizingGrid
                    x: 14; y: 10
                    width: parent.width - 28
                    spacing: 10

                    Row {
                        width: parent.width; spacing: 18
                        Column {
                            width: Math.floor((parent.width - 18) / 2); spacing: 4
                            Text { text: "Menu width · " + page.cfg.width + " px"; font: page.kit.strongFont; color: page.kit.text }
                            BrutSlider {
                                objectName: "bm-slider-width"
                                width: parent.width; look: page.kit
                                from: 200; to: 360; stepSize: 4
                                value: page.cfg.width
                                onMoved: page.setMenuProp("width", Math.round(value))
                            }
                        }
                        Column {
                            width: Math.floor((parent.width - 18) / 2); spacing: 4
                            Text { text: "Max height before scroll · " + page.cfg.maxHeight + " px"; font: page.kit.strongFont; color: page.kit.text }
                            BrutSlider {
                                objectName: "bm-slider-maxHeight"
                                width: parent.width; look: page.kit
                                from: 240; to: 720; stepSize: 10
                                value: page.cfg.maxHeight
                                onMoved: page.setMenuProp("maxHeight", Math.round(value))
                            }
                        }
                    }

                    Row {
                        width: parent.width; spacing: 20
                        Row {
                            spacing: 10; height: 30
                            BrutSwitch {
                                objectName: "bm-toggle-headers"
                                look: page.kit; anchors.verticalCenter: parent.verticalCenter
                                checked: page.cfg.showHeaders
                                onClicked: page.setMenuProp("showHeaders", !page.cfg.showHeaders)
                            }
                            Text { text: "Show section headers"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                        }
                        Row {
                            spacing: 10; height: 30
                            BrutSwitch {
                                objectName: "bm-toggle-icons"
                                look: page.kit; anchors.verticalCenter: parent.verticalCenter
                                checked: page.cfg.showIcons
                                onClicked: page.setMenuProp("showIcons", !page.cfg.showIcons)
                            }
                            Text { text: "Show menu icons"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }

                    Row {
                        spacing: 10; height: 30
                        BrutSwitch {
                            objectName: "bm-toggle-widgetMenu"
                            look: page.kit; anchors.verticalCenter: parent.verticalCenter
                            checked: page.cfg.widgetContextMenu
                            onClicked: page.setMenuProp("widgetContextMenu", !page.cfg.widgetContextMenu)
                        }
                        Text { text: "Right-clicking a bar widget opens Widget Settings menu"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
        }
    }

    // ==================== 2. 2-COLUMN LIVE MENU BUILDER ====================
    Row {
        id: studioRow
        width: page.width
        spacing: 14

        readonly property int leftW: Math.max(264, Math.min(318, Math.round(page.width * 0.40)))
        readonly property int rightW: page.width - leftW - 14

        // ---------- LEFT COLUMN: INTERACTIVE MENU CANVAS ----------
        Rectangle {
            id: leftPane
            width: studioRow.leftW
            height: 538
            radius: 14
            color: page.kit.face
            border.width: 2; border.color: page.kit.ink

            Column {
                anchors { fill: parent; margins: 12 }
                spacing: 8

                // Mini canvas header
                Item {
                    width: parent.width; height: 26
                    Row {
                        anchors.verticalCenter: parent.verticalCenter; spacing: 6
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Menu layout"
                            font: page.kit.strongFont; color: page.kit.text
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "· " + page.enabledActionCount + " shown"
                            font: page.kit.smallFont; color: page.kit.secondary
                        }
                    }
                    Raised {
                        objectName: "bm-show-hidden-toggle"
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: page.kit; height: 26
                        glyph: page.showHidden ? "\ue7b3" : "\ued1a"
                        label: page.showHidden ? "Hidden: Shown" : "Final Preview"
                        fill: page.showHidden ? page.kit.paper : page.kit.teal
                        onClicked: page.showHidden = !page.showHidden
                    }
                }

                // Neo-brutalist real menu surface (with hard offset slab shadow!)
                Item {
                    width: parent.width
                    height: parent.height - 52

                    Rectangle {
                        x: 5; y: 5
                        width: parent.width - 5; height: parent.height - 5
                        radius: 10
                        color: page.kit.slab
                        border.width: 2; border.color: page.kit.ink
                    }

                    Rectangle {
                        width: parent.width - 5; height: parent.height - 5
                        radius: 10
                        color: page.kit.paper
                        border.width: 2; border.color: page.kit.ink
                        clip: true

                        ListView {
                            id: menuCanvasList
                            objectName: "bm-live-list"
                            anchors { fill: parent; margins: 7 }
                            model: page.items
                            spacing: 2
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: BrutScrollBar { look: page.kit }
                            SmoothWheel { flickable: menuCanvasList; step: 84 }

                            delegate: Item {
                                id: canvasRow
                                required property var modelData
                                required property int index
                                readonly property bool isSel: index === page.selectedIndex
                                readonly property bool isNew: modelData.id === page.justAddedId
                                readonly property bool isHeader: modelData.type === "header"
                                readonly property bool isSep: modelData.type === "separator"
                                readonly property bool isCustom: modelData.type === "custom"
                                readonly property bool hiddenInFinal: !modelData.enabled || (isHeader && !page.cfg.showHeaders)
                                readonly property bool collapsed: !page.showHidden && hiddenInFinal

                                objectName: "bm-row-" + index
                                width: menuCanvasList.width - (menuCanvasList.contentHeight > menuCanvasList.height ? 12 : 0)
                                height: collapsed ? 0 : (isSep ? 22 : isHeader ? 26 : 34)
                                visible: !collapsed

                                // Selection / hover highlight pill
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 7
                                    color: canvasRow.isSel ? page.kit.yellow
                                        : canvasRow.isNew ? Qt.alpha(page.kit.green, 0.35)
                                        : rowMa.containsMouse ? page.kit.highlight
                                        : "transparent"
                                    border.width: canvasRow.isSel ? 2 : canvasRow.isNew ? 1.5 : 0
                                    border.color: page.kit.ink
                                    opacity: canvasRow.hiddenInFinal && !canvasRow.isSel ? 0.45 : 1.0

                                    // Separator preview
                                    Rectangle {
                                        visible: canvasRow.isSep
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: 8; width: parent.width - (canvasRow.isSel ? 82 : 16)
                                        height: 2; radius: 1
                                        color: canvasRow.isSel ? page.kit.onFill : page.kit.ink
                                        opacity: canvasRow.isSel ? 0.7 : 0.25
                                    }

                                    // Header preview
                                    Row {
                                        visible: canvasRow.isHeader
                                        anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 8 }
                                        width: parent.width - (canvasRow.isSel ? 88 : 16)
                                        spacing: 6
                                        Text {
                                            width: parent.width - (canvasRow.isNew ? 38 : 0)
                                            elide: Text.ElideRight
                                            text: page.displayLabel(canvasRow.modelData).toUpperCase()
                                            font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 1.0
                                            color: canvasRow.isSel ? page.kit.onFill : page.kit.secondary
                                            font.strikeout: canvasRow.hiddenInFinal
                                        }
                                    }

                                    // Action item (built-in or custom)
                                    Row {
                                        visible: !canvasRow.isHeader && !canvasRow.isSep
                                        anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 8 }
                                        width: parent.width - (canvasRow.isSel ? 88 : (canvasRow.isCustom ? 46 : 16))
                                        spacing: 8

                                        Text {
                                            visible: page.cfg.showIcons
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: page.displayGlyph(canvasRow.modelData)
                                            font.family: page.kit.iconFont.family; font.pixelSize: 13
                                            color: canvasRow.isSel ? page.kit.onFill : page.kit.text
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - (page.cfg.showIcons ? 22 : 0)
                                            elide: Text.ElideRight
                                            text: page.displayLabel(canvasRow.modelData)
                                            font.family: "Segoe UI"; font.pixelSize: 12
                                            font.weight: canvasRow.isSel ? Font.Black : Font.DemiBold
                                            font.strikeout: canvasRow.hiddenInFinal
                                            color: canvasRow.isSel ? page.kit.onFill : page.kit.text
                                        }
                                    }

                                    // Unmistakable HIDDEN / NEW / CUSTOM badge when not selected
                                    Rectangle {
                                        visible: !canvasRow.isSel && (canvasRow.hiddenInFinal || canvasRow.isNew || canvasRow.isCustom)
                                        anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                        width: miniTagTxt.implicitWidth + 10; height: 17; radius: 4
                                        color: canvasRow.hiddenInFinal ? page.kit.coral : canvasRow.isNew ? page.kit.green : page.kit.teal
                                        border.width: 1; border.color: page.kit.ink
                                        Text {
                                            id: miniTagTxt
                                            anchors.centerIn: parent
                                            text: canvasRow.hiddenInFinal ? "HIDDEN" : canvasRow.isNew ? "NEW" : "CUSTOM"
                                            font.family: "Segoe UI"; font.pixelSize: 8; font.weight: Font.Black
                                            color: page.kit.onFill
                                        }
                                    }

                                    MouseArea {
                                        id: rowMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            page.selectedId = canvasRow.modelData.id
                                            page.rightTab = 0
                                        }
                                    }

                                    // Quick inline Up / Down / Remove controls on selected row
                                    Row {
                                        visible: canvasRow.isSel
                                        z: 2
                                        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                                        spacing: 4

                                        AbstractButton {
                                            objectName: "bm-up-" + canvasRow.index
                                            width: 24; height: 24; padding: 0
                                            enabled: canvasRow.index > 0
                                            opacity: enabled ? 1 : 0.35
                                            ToolTip.visible: hovered; ToolTip.text: "Move up"; ToolTip.delay: 300
                                            onClicked: page.moveItem(canvasRow.index, -1)
                                            background: Rectangle { radius: 6; color: parent.hovered ? page.kit.highlight : page.kit.face; border.width: 1.5; border.color: page.kit.ink }
                                            contentItem: Text { text: "\ue70e"; font.family: page.kit.iconFont.family; font.pixelSize: 10; color: page.kit.text; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                        }
                                        AbstractButton {
                                            objectName: "bm-down-" + canvasRow.index
                                            width: 24; height: 24; padding: 0
                                            enabled: canvasRow.index < page.items.length - 1
                                            opacity: enabled ? 1 : 0.35
                                            ToolTip.visible: hovered; ToolTip.text: "Move down"; ToolTip.delay: 300
                                            onClicked: page.moveItem(canvasRow.index, 1)
                                            background: Rectangle { radius: 6; color: parent.hovered ? page.kit.highlight : page.kit.face; border.width: 1.5; border.color: page.kit.ink }
                                            contentItem: Text { text: "\ue70d"; font.family: page.kit.iconFont.family; font.pixelSize: 10; color: page.kit.text; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                        }
                                        AbstractButton {
                                            objectName: "bm-remove-" + canvasRow.index
                                            width: 24; height: 24; padding: 0
                                            ToolTip.visible: hovered; ToolTip.text: "Remove entry"; ToolTip.delay: 300
                                            onClicked: page.requestRemove(canvasRow.index)
                                            background: Rectangle { radius: 6; color: page.kit.coral; border.width: 1.5; border.color: page.kit.ink }
                                            contentItem: Text { text: "\ue8bb"; font.family: page.kit.iconFont.family; font.pixelSize: 9; color: page.kit.onFill; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: "Click any row to edit · ↑↓ reorder · " + page.items.length + " total (" + page.customCount + " custom)"
                    font: page.kit.smallFont; color: page.kit.secondary
                }
            }
        }

        // ---------- RIGHT COLUMN: STICKY INSPECTOR + ADD CATALOG ----------
        Rectangle {
            id: rightPane
            width: studioRow.rightW
            height: Math.max(538, rightContent.implicitHeight + 28)
            radius: 14
            color: page.kit.face
            border.width: 2; border.color: page.kit.ink

            Column {
                id: rightContent
                x: 16; y: 14
                width: parent.width - 32
                spacing: 12

                // Right-panel mode switcher: Edit Selected | + Add Items
                Rectangle {
                    width: parent.width; height: 40; radius: 10
                    color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                    Row {
                        anchors { fill: parent; margins: 4 }
                        spacing: 6
                        Repeater {
                            model: [
                                { icon: "\ue70f", label: "Edit Selected Item" },
                                { icon: "\ue710", label: "Built-in Actions Catalog" }
                            ]
                            delegate: AbstractButton {
                                id: rtBtn
                                required property var modelData
                                required property int index
                                readonly property bool active: page.rightTab === index
                                objectName: "bm-right-tab-" + index
                                width: Math.floor((parent.width - 6) / 2); height: parent.height; padding: 0
                                onClicked: page.rightTab = index
                                background: Rectangle {
                                    radius: 7
                                    color: rtBtn.active ? page.kit.yellow : rtBtn.hovered ? page.kit.highlight : "transparent"
                                    border.width: rtBtn.active ? 2 : 0; border.color: page.kit.ink
                                }
                                contentItem: Item {
                                    Row {
                                        anchors.centerIn: parent; spacing: 6
                                        Text { anchors.verticalCenter: parent.verticalCenter; text: rtBtn.modelData.icon; font.family: page.kit.iconFont.family; font.pixelSize: 12; color: rtBtn.active ? page.kit.onFill : page.kit.text }
                                        Text { anchors.verticalCenter: parent.verticalCenter; text: rtBtn.modelData.label; font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black; color: rtBtn.active ? page.kit.onFill : page.kit.text }
                                    }
                                }
                            }
                        }
                    }
                }

                // ==================== TAB 0: SELECTED ITEM INSPECTOR ====================
                Column {
                    visible: page.rightTab === 0
                    width: parent.width
                    spacing: 12

                    readonly property var item: page.selectedItem
                    readonly property int idx: page.selectedIndex
                    readonly property bool isHeader: item?.type === "header"
                    readonly property bool isSep: item?.type === "separator"
                    readonly property bool isCustom: item?.type === "custom"
                    readonly property bool isBuiltin: item?.type === "builtin"

                    // Selected item summary header + explicit Visibility row
                    Rectangle {
                        visible: !!parent.item
                        width: parent.width; height: selHeadCol.implicitHeight + 20; radius: 10
                        color: page.kit.inset; border.width: 2; border.color: page.kit.ink

                        Column {
                            id: selHeadCol
                            x: 12; y: 10
                            width: parent.width - 24
                            spacing: 10

                            Row {
                                width: parent.width; spacing: 10
                                Rectangle {
                                    width: 40; height: 40; radius: 9; anchors.verticalCenter: parent.verticalCenter
                                    color: page.selectedItem?.type === "custom" ? page.kit.teal : page.selectedItem?.type === "header" ? page.kit.yellow : page.kit.paper
                                    border.width: 2; border.color: page.kit.ink
                                    Text {
                                        anchors.centerIn: parent
                                        text: page.displayGlyph(page.selectedItem)
                                        font.family: page.kit.iconFont.family; font.pixelSize: 17
                                        color: (page.selectedItem?.type === "custom" || page.selectedItem?.type === "header") ? page.kit.onFill : page.kit.text
                                    }
                                }
                                Column {
                                    width: parent.width - 52; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                                    Row {
                                        width: parent.width; spacing: 6
                                        Text {
                                            width: Math.min(implicitWidth, parent.width - 96)
                                            elide: Text.ElideRight
                                            text: page.displayLabel(page.selectedItem)
                                            font: page.kit.titleFont; color: page.kit.text
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Tag {
                                            look: page.kit
                                            label: "#" + (page.selectedIndex + 1) + " · " + (page.selectedItem?.type === "custom" ? "Custom" : page.selectedItem?.type === "header" ? "Header" : page.selectedItem?.type === "separator" ? "Divider" : "Built-in")
                                            fill: page.selectedItem?.type === "custom" ? page.kit.teal : page.kit.yellow
                                        }
                                    }
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: page.displaySub(page.selectedItem)
                                        font: page.kit.smallFont; color: page.kit.secondary
                                    }
                                }
                            }

                            Rectangle { width: parent.width; height: 1.5; color: page.kit.ink; opacity: 0.2 }

                            // Explicit Visibility toggle row with unmistakable VISIBLE / HIDDEN pill
                            Item {
                                width: parent.width; height: 28
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter; spacing: 8
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Show in right-click menu"
                                        font: page.kit.strongFont; color: page.kit.text
                                    }
                                    Tag {
                                        objectName: "bm-selected-vis-tag"
                                        look: page.kit
                                        label: page.selectedItem?.enabled ? "VISIBLE" : "HIDDEN"
                                        fill: page.selectedItem?.enabled ? page.kit.green : page.kit.coral
                                    }
                                }
                                BrutSwitch {
                                    objectName: "bm-selected-enable"
                                    look: page.kit
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    checked: !!page.selectedItem?.enabled
                                    onClicked: if (page.selectedIndex >= 0) page.setItemProp(page.selectedIndex, "enabled", !page.selectedItem.enabled)
                                }
                            }
                        }
                    }

                    // Clearly labeled item actions row
                    Flow {
                        visible: !!page.selectedItem
                        width: parent.width; spacing: 8
                        Raised {
                            look: page.kit; height: 30; glyph: "\ue70e"; label: "Move Up"
                            enabled: page.selectedIndex > 0; opacity: enabled ? 1 : 0.4
                            fill: page.kit.paper
                            onClicked: page.moveItem(page.selectedIndex, -1)
                        }
                        Raised {
                            look: page.kit; height: 30; glyph: "\ue70d"; label: "Move Down"
                            enabled: page.selectedIndex >= 0 && page.selectedIndex < page.items.length - 1; opacity: enabled ? 1 : 0.4
                            fill: page.kit.paper
                            onClicked: page.moveItem(page.selectedIndex, 1)
                        }
                        Raised {
                            visible: page.selectedItem?.type === "custom" || page.selectedItem?.type === "header"
                            look: page.kit; height: 30; glyph: "\ue8c8"; label: "Duplicate"
                            fill: page.kit.paper
                            onClicked: page.duplicateSelected()
                        }
                        Raised {
                            objectName: "bm-inspector-remove"
                            look: page.kit; height: 30; glyph: "\ue74d"; label: "Delete Item"
                            fill: page.kit.coral
                            onClicked: page.requestRemove(page.selectedIndex)
                        }
                    }

                    // Label editor (Header / Built-in override / Custom label)
                    Column {
                        visible: !!page.selectedItem && page.selectedItem.type !== "separator"
                        width: parent.width; spacing: 5
                        Row {
                            width: parent.width; spacing: 8
                            Text {
                                text: page.selectedItem?.type === "header" ? "Section title"
                                    : page.selectedItem?.type === "builtin" ? "Display label (leave blank for default)"
                                    : "Entry label"
                                font: page.kit.strongFont; color: page.kit.text
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Raised {
                                visible: page.selectedItem?.type === "builtin" && !!page.selectedItem?.label
                                look: page.kit; height: 22; label: "Reset label"; fill: page.kit.paper
                                onClicked: page.setItemProp(page.selectedIndex, "label", undefined)
                            }
                        }
                        BrutField {
                            objectName: "bm-edit-label"
                            width: parent.width
                            look: page.kit
                            placeholderText: page.selectedItem?.type === "builtin"
                                ? (Model.barMenuActionMeta(page.selectedItem.action)?.label ?? "Default label")
                                : "Label shown in menu"
                            text: page.selectedItem?.label ?? ""
                            onTextEdited: {
                                if (page.selectedIndex < 0) return
                                const isB = page.selectedItem?.type === "builtin"
                                page.setItemProp(page.selectedIndex, "label", isB && !text.trim() ? undefined : text)
                            }
                        }
                    }

                    // Custom entry Action Type + Target
                    Column {
                        visible: page.selectedItem?.type === "custom"
                        width: parent.width; spacing: 8

                        Text { text: "What happens when clicked"; font: page.kit.strongFont; color: page.kit.text }
                        Flow {
                            width: parent.width; spacing: 6
                            Repeater {
                                model: [
                                    { id: "command", label: "Run Command / App" },
                                    { id: "url", label: "Open URL / Win Settings" },
                                    { id: "shell", label: "Shell Action" }
                                ]
                                delegate: Raised {
                                    required property var modelData
                                    objectName: "bm-kind-" + modelData.id
                                    look: page.kit; height: 28
                                    label: modelData.label
                                    fill: page.selectedItem?.kind === modelData.id ? page.kit.yellow : page.kit.paper
                                    onClicked: page.setCustomKind(page.selectedIndex, modelData.id)
                                }
                            }
                        }

                        // Command input
                        Row {
                            visible: page.selectedItem?.kind === "command"
                            width: parent.width; spacing: 8
                            BrutField {
                                objectName: "bm-edit-cmd"
                                width: parent.width - 78
                                look: page.kit
                                placeholderText: "e.g. wt.exe, explorer.exe, code, calc.exe"
                                text: page.selectedItem?.command ?? ""
                                onTextEdited: page.setItemProp(page.selectedIndex, "command", text)
                            }
                            Raised {
                                look: page.kit; width: 70; height: 34
                                label: "Test"; fill: page.kit.green
                                onClicked: Shell.runCustomCommand(page.selectedItem?.command ?? "")
                            }
                        }

                        // URL / URI input
                        Row {
                            visible: page.selectedItem?.kind === "url"
                            width: parent.width; spacing: 8
                            BrutField {
                                objectName: "bm-edit-url"
                                width: parent.width - 78
                                look: page.kit
                                placeholderText: "https://... or ms-settings:display"
                                text: page.selectedItem?.url ?? ""
                                onTextEdited: page.setItemProp(page.selectedIndex, "url", text)
                            }
                            Raised {
                                look: page.kit; width: 70; height: 34
                                label: "Open"; fill: page.kit.green
                                onClicked: if (page.selectedItem?.url) Qt.openUrlExternally(page.selectedItem.url)
                            }
                        }

                        // Built-in Shell Action picker
                        Flow {
                            visible: page.selectedItem?.kind === "shell"
                            width: parent.width; spacing: 6
                            Repeater {
                                model: Model.barMenuActions
                                delegate: Raised {
                                    required property var modelData
                                    look: page.kit; height: 26
                                    glyph: modelData.glyph; label: modelData.label
                                    fill: page.selectedItem?.action === modelData.id ? page.kit.yellow : page.kit.paper
                                    onClicked: page.setItemProp(page.selectedIndex, "action", modelData.id)
                                }
                            }
                        }
                    }

                    // Icon glyph picker
                    Column {
                        visible: page.selectedItem?.type === "custom" || page.selectedItem?.type === "builtin"
                        width: parent.width; spacing: 6
                        Row {
                            spacing: 8
                            Text { text: "Icon"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                            Raised {
                                visible: page.selectedItem?.type === "builtin" && !!page.selectedItem?.glyph
                                look: page.kit; height: 22; label: "Use default icon"; fill: page.kit.paper
                                onClicked: page.setItemProp(page.selectedIndex, "glyph", undefined)
                            }
                        }
                        Flow {
                            width: parent.width; spacing: 5
                            Repeater {
                                model: Model.barMenuIcons
                                delegate: AbstractButton {
                                    id: icoBtn
                                    required property string modelData
                                    readonly property bool picked: page.displayGlyph(page.selectedItem) === modelData
                                    width: 30; height: 30; padding: 0
                                    onClicked: page.setItemProp(page.selectedIndex, "glyph", modelData)
                                    background: Rectangle {
                                        radius: 6
                                        color: icoBtn.picked ? page.kit.yellow : icoBtn.hovered ? page.kit.highlight : page.kit.paper
                                        border.width: icoBtn.picked ? 2 : 1; border.color: page.kit.ink
                                    }
                                    contentItem: Text {
                                        text: icoBtn.modelData
                                        font.family: page.kit.iconFont.family; font.pixelSize: 14
                                        color: icoBtn.picked ? page.kit.onFill : page.kit.text
                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    }
                                }
                            }
                        }
                    }

                    // Quick starter templates strip right inside Inspector so adding common shortcuts is 1 click away!
                    Rectangle {
                        width: parent.width; height: 2; color: page.kit.ink; opacity: 0.16
                    }
                    Column {
                        width: parent.width; spacing: 6
                        Text { text: "Quick-add custom shortcuts"; font: page.kit.strongFont; color: page.kit.text }
                        Flow {
                            width: parent.width; spacing: 6
                            Repeater {
                                model: Model.barMenuTemplates
                                delegate: Raised {
                                    required property var modelData
                                    required property int index
                                    objectName: "bm-tpl-" + index
                                    look: page.kit; height: 28
                                    glyph: modelData.glyph
                                    label: "+ " + modelData.label
                                    fill: page.kit.paper
                                    onClicked: page.addEntry("custom", modelData, true)
                                }
                            }
                        }
                    }
                }

                // ==================== TAB 1: ADD ITEMS & BUILT-INS CATALOG ====================
                Column {
                    visible: page.rightTab === 1
                    width: parent.width
                    spacing: 12

                    Row {
                        width: parent.width; spacing: 8
                        Text { text: "Insert new items:"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                        Raised {
                            look: page.kit; height: 26; label: "Below selected"
                            fill: page.insertAfterSelected ? page.kit.yellow : page.kit.paper
                            onClicked: page.insertAfterSelected = true
                        }
                        Raised {
                            look: page.kit; height: 26; label: "At bottom"
                            fill: !page.insertAfterSelected ? page.kit.yellow : page.kit.paper
                            onClicked: page.insertAfterSelected = false
                        }
                    }

                    BrutField {
                        width: parent.width; look: page.kit
                        placeholderText: "Filter built-in shell actions..."
                        text: page.builtinQuery
                        onTextEdited: page.builtinQuery = text
                    }

                    Column {
                        width: parent.width; spacing: 6
                        Repeater {
                            model: page.filteredBuiltins
                            delegate: Rectangle {
                                id: catRow
                                required property var modelData
                                readonly property bool alreadyIn: !!page.presentBuiltins[modelData.id]
                                width: parent.width; height: 44; radius: 9
                                color: page.kit.inset; border.width: 1.5; border.color: page.kit.ink

                                Row {
                                    anchors { verticalCenter: parent.verticalCenter; left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 8 }
                                    spacing: 8
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: catRow.modelData.glyph
                                        font.family: page.kit.iconFont.family; font.pixelSize: 15; color: page.kit.text
                                    }
                                    Column {
                                        width: parent.width - 110; anchors.verticalCenter: parent.verticalCenter
                                        Text { width: parent.width; elide: Text.ElideRight; text: catRow.modelData.label; font: page.kit.strongFont; color: page.kit.text }
                                        Text { width: parent.width; elide: Text.ElideRight; text: catRow.modelData.desc; font: page.kit.smallFont; color: page.kit.secondary }
                                    }
                                    Raised {
                                        objectName: "bm-add-builtin-" + catRow.modelData.id
                                        anchors.verticalCenter: parent.verticalCenter
                                        look: page.kit; width: 78; height: 26
                                        label: catRow.alreadyIn ? "In menu" : "+ Add"
                                        fill: catRow.alreadyIn ? page.kit.paper : page.kit.green
                                        onClicked: {
                                            if (catRow.alreadyIn) {
                                                const ex = page.items.find(it => it.type === "builtin" && it.action === catRow.modelData.id)
                                                if (ex) {
                                                    page.selectedId = ex.id
                                                    page.rightTab = 0
                                                    const ix = page.items.indexOf(ex)
                                                    if (ix >= 0) Qt.callLater(() => menuCanvasList.positionViewAtIndex(ix, ListView.Center))
                                                }
                                            } else {
                                                page.addEntry("builtin", { action: catRow.modelData.id }, true)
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
