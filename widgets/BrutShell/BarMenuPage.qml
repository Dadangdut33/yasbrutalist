pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import "../BrutKit"
import "../BrutSkin"
import "Model.js" as Model

// Bar Right-Click Context Menu customizer page:
// - Live neo-brutalist menu preview + width/max-height/header/icon toggles
// - Add custom entries (Run Command / App, Open URL / Windows Settings, or Shell Action),
//   custom section headers, divider lines, 1-click starter templates, or extra built-ins
// - Toggle visibility, reorder up/down, inline-edit label/icon/action, or remove with confirmation
Column {
    id: page
    objectName: "bar-menu-page"

    required property var win
    required property Look kit

    property string editingId: ""

    readonly property var cfg: Model.barMenuSettings(win.draft)
    readonly property var items: cfg.items
    readonly property int enabledActionCount: items.filter(it => it.enabled && (it.type === "builtin" || it.type === "custom")).length
    readonly property var missingBuiltins: {
        const present = new Set(items.filter(it => it.type === "builtin").map(it => it.action))
        return Model.barMenuActions.filter(a => !present.has(a.id))
    }

    spacing: 16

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
        win.refresh()
    }

    function addEntry(entryType, seed, autoEdit) {
        const bm = ensureMenu()
        const entry = Model.newBarMenuEntry(bm.items, entryType, seed)
        bm.items.push(entry)
        win.refresh()
        if (autoEdit) editingId = entry.id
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
                if (editingId === bm.items[index]?.id) editingId = ""
                bm.items.splice(index, 1)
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
                editingId = ""
                delete win.draft.barMenu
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
        if (item.type === "separator") return "Horizontal hairline separator"
        if (item.type === "builtin") return Model.barMenuActionMeta(item.action)?.desc ?? item.action
        if (item.kind === "command") return "Command · " + (item.command || "(empty)")
        if (item.kind === "url") return "URL / URI · " + (item.url || "(empty)")
        return "Shell action · " + (Model.barMenuActionMeta(item.action)?.label ?? item.action)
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
                width: parent.width
                spacing: 2
                Text { text: box.heading; font: page.kit.titleFont; color: page.kit.text }
                Text { visible: box.subtitle !== ""; width: parent.width; wrapMode: Text.WordWrap; text: box.subtitle; font: page.kit.smallFont; color: page.kit.secondary }
            }
        }
    }

    component ToggleRow: Row {
        id: tr
        required property string title
        property string desc: ""
        required property bool checked
        property string objName: ""
        signal toggled(bool next)
        width: parent.width; height: desc ? 42 : 34; spacing: 12
        Column {
            width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter; spacing: 1
            Text { text: tr.title; font: page.kit.strongFont; color: page.kit.text }
            Text { visible: tr.desc !== ""; width: parent.width; elide: Text.ElideRight; text: tr.desc; font: page.kit.smallFont; color: page.kit.secondary }
        }
        BrutSwitch {
            objectName: tr.objName
            look: page.kit; anchors.verticalCenter: parent.verticalCenter
            checked: tr.checked
            onClicked: tr.toggled(!tr.checked)
        }
    }

    // ==================== 1. LIVE PREVIEW & MENU DIMENSIONS ====================
    CardBox {
        heading: "Bar Right-Click Menu"
        subtitle: "Choose what appears when you right-click a bar gap, reorder entries, rename labels, or add custom apps, commands, URLs and Windows settings."

        Row {
            width: parent.width
            spacing: 18

            // Live menu preview card
            Item {
                id: previewWrap
                width: Math.min(246, Math.max(204, Math.round(page.cfg.width * 0.92)))
                height: Math.min(296, Math.max(180, previewCol.implicitHeight + 22))

                // Hard offset slab shadow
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

                    Column {
                        id: previewCol
                        x: 8; y: 8
                        width: parent.width - 16
                        spacing: 2

                        Repeater {
                            model: page.items.filter(it => it.enabled && (page.cfg.showHeaders || it.type !== "header")).slice(0, 9)
                            delegate: Item {
                                id: pvRow
                                required property var modelData
                                required property int index
                                width: previewCol.width
                                height: modelData.type === "separator" ? 10 : modelData.type === "header" ? (index === 0 ? 18 : 24) : 26

                                Rectangle {
                                    visible: pvRow.modelData.type === "separator" || (pvRow.modelData.type === "header" && pvRow.index > 0)
                                    x: 4; y: pvRow.modelData.type === "separator" ? 4 : 2
                                    width: parent.width - 8; height: 2; radius: 1
                                    color: page.kit.ink; opacity: 0.16
                                }

                                Text {
                                    visible: pvRow.modelData.type === "header"
                                    x: 8; y: pvRow.index === 0 ? 2 : 8
                                    text: page.displayLabel(pvRow.modelData).toUpperCase()
                                    font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black; font.letterSpacing: 1.0
                                    color: page.kit.secondary
                                }

                                Rectangle {
                                    visible: pvRow.modelData.type === "builtin" || pvRow.modelData.type === "custom"
                                    anchors.fill: parent
                                    radius: 6
                                    color: pvRow.index === 1 ? page.kit.yellow : "transparent"
                                    border.width: pvRow.index === 1 ? 1.5 : 0; border.color: page.kit.ink

                                    Row {
                                        anchors { verticalCenter: parent.verticalCenter; left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8 }
                                        spacing: 8
                                        Text {
                                            visible: page.cfg.showIcons
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: page.displayGlyph(pvRow.modelData)
                                            font.family: page.kit.iconFont.family; font.pixelSize: 12
                                            color: pvRow.index === 1 ? page.kit.onFill : page.kit.text
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - (page.cfg.showIcons ? 20 : 0)
                                            elide: Text.ElideRight
                                            text: page.displayLabel(pvRow.modelData)
                                            font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.DemiBold
                                            color: pvRow.index === 1 ? page.kit.onFill : page.kit.text
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            visible: page.items.filter(it => it.enabled && (page.cfg.showHeaders || it.type !== "header")).length > 9
                            leftPadding: 8; topPadding: 2
                            text: "+ " + (page.items.filter(it => it.enabled && (page.cfg.showHeaders || it.type !== "header")).length - 9) + " more scrollable items…"
                            font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Bold
                            color: page.kit.secondary
                        }
                    }
                }
            }

            // Right column: sizing, toggles & quick summary
            Column {
                width: parent.width - previewWrap.width - 18
                spacing: 12

                Flow {
                    width: parent.width; spacing: 8
                    Tag { look: page.kit; label: page.enabledActionCount + " active actions"; fill: page.kit.yellow }
                    Tag { look: page.kit; label: page.items.filter(it => it.type === "custom").length + " custom"; fill: page.kit.teal }
                }

                Column {
                    width: parent.width; spacing: 4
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
                    width: parent.width; spacing: 4
                    Text { text: "Max height before scrolling · " + page.cfg.maxHeight + " px"; font: page.kit.strongFont; color: page.kit.text }
                    BrutSlider {
                        objectName: "bm-slider-maxHeight"
                        width: parent.width; look: page.kit
                        from: 240; to: 720; stepSize: 10
                        value: page.cfg.maxHeight
                        onMoved: page.setMenuProp("maxHeight", Math.round(value))
                    }
                }

                ToggleRow {
                    objName: "bm-toggle-headers"
                    title: "Show section headers"
                    checked: page.cfg.showHeaders
                    onToggled: v => page.setMenuProp("showHeaders", v)
                }

                ToggleRow {
                    objName: "bm-toggle-icons"
                    title: "Show menu icons"
                    checked: page.cfg.showIcons
                    onToggled: v => page.setMenuProp("showIcons", v)
                }

                Raised {
                    objectName: "bm-reset"
                    look: page.kit; height: 30
                    glyph: "\ue777"; label: "Reset to default menu"
                    fill: page.kit.paper
                    onClicked: page.resetDefaults()
                }
            }
        }
    }

    // ==================== 2. ADD CUSTOM ENTRIES, HEADERS & BUILT-INS ====================
    CardBox {
        heading: "Add to Menu"
        subtitle: "Add custom commands, apps, URLs, Windows Settings pages, section headers, dividers, or extra built-in shell actions."

        Flow {
            width: parent.width; spacing: 8
            Raised {
                objectName: "bm-add-custom"
                look: page.kit; height: 32
                glyph: "\ue710"; label: "Add Custom Entry"
                fill: page.kit.green
                onClicked: page.addEntry("custom", { label: "Custom shortcut", glyph: "\ue756", kind: "command", command: "wt.exe" }, true)
            }
            Raised {
                objectName: "bm-add-header"
                look: page.kit; height: 32
                glyph: "\ue8fd"; label: "Add Section Header"
                fill: page.kit.yellow
                onClicked: page.addEntry("header", { label: "Custom" }, true)
            }
            Raised {
                objectName: "bm-add-sep"
                look: page.kit; height: 32
                glyph: "\ue949"; label: "Add Divider"
                fill: page.kit.paper
                onClicked: page.addEntry("separator", null, false)
            }
        }

        Column {
            width: parent.width; spacing: 6
            Text { text: "Quick custom templates"; font: page.kit.strongFont; color: page.kit.text }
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

        Column {
            visible: page.missingBuiltins.length > 0
            width: parent.width; spacing: 6
            Text { text: "Extra built-in actions"; font: page.kit.strongFont; color: page.kit.text }
            Flow {
                width: parent.width; spacing: 6
                Repeater {
                    model: page.missingBuiltins
                    delegate: Raised {
                        required property var modelData
                        objectName: "bm-add-builtin-" + modelData.id
                        look: page.kit; height: 28
                        glyph: modelData.glyph
                        label: "+ " + modelData.label
                        fill: page.kit.inset
                        onClicked: page.addEntry("builtin", { action: modelData.id }, false)
                    }
                }
            }
        }
    }

    // ==================== 3. MENU ENTRIES & ORDER ====================
    CardBox {
        heading: "Menu Structure (" + page.items.length + ")"
        subtitle: "Toggle visibility, move entries up or down, or click Edit to customize labels, icons, commands and URLs."

        Column {
            width: parent.width
            spacing: 8

            Repeater {
                model: page.items
                delegate: Rectangle {
                    id: rowCard
                    required property var modelData
                    required property int index
                    readonly property bool isEditing: page.editingId === modelData.id
                    readonly property bool isHeader: modelData.type === "header"
                    readonly property bool isSep: modelData.type === "separator"
                    readonly property bool isCustom: modelData.type === "custom"
                    readonly property bool isBuiltin: modelData.type === "builtin"

                    objectName: "bm-row-" + index
                    width: parent.width
                    height: rowCol.implicitHeight + 18
                    radius: 11
                    color: isEditing ? page.kit.highlight : isHeader ? page.kit.inset : page.kit.paper
                    border.width: isEditing ? 2.5 : 2
                    border.color: page.kit.ink
                    opacity: modelData.enabled ? 1.0 : 0.56

                    Column {
                        id: rowCol
                        x: 12; y: 9
                        width: parent.width - 24
                        spacing: 10

                        // Main summary row
                        Row {
                            width: parent.width
                            height: 36
                            spacing: 8

                            // Icon badge
                            Rectangle {
                                width: 32; height: 32; radius: 8
                                anchors.verticalCenter: parent.verticalCenter
                                color: rowCard.isCustom ? page.kit.teal : rowCard.isHeader ? page.kit.yellow : rowCard.isSep ? page.kit.inset : page.kit.face
                                border.width: 1.5; border.color: page.kit.ink
                                Text {
                                    anchors.centerIn: parent
                                    text: page.displayGlyph(rowCard.modelData)
                                    font.family: page.kit.iconFont.family; font.pixelSize: 14
                                    color: (rowCard.isCustom || rowCard.isHeader) ? page.kit.onFill : page.kit.text
                                }
                            }

                            // Title + type pill + subtitle
                            Column {
                                width: parent.width - 252
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1

                                Row {
                                    width: parent.width; spacing: 6
                                    Text {
                                        width: Math.min(implicitWidth, parent.width - 74)
                                        elide: Text.ElideRight
                                        text: page.displayLabel(rowCard.modelData)
                                        font: page.kit.strongFont
                                        color: page.kit.text
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Rectangle {
                                        width: badgeTxt.implicitWidth + 10; height: 17; radius: 4
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: rowCard.isCustom ? page.kit.teal : rowCard.isHeader ? page.kit.yellow : rowCard.isSep ? page.kit.inset : page.kit.accent
                                        border.width: 1; border.color: page.kit.ink
                                        Text {
                                            id: badgeTxt
                                            anchors.centerIn: parent
                                            text: rowCard.isCustom ? "CUSTOM" : rowCard.isHeader ? "HEADER" : rowCard.isSep ? "DIVIDER" : "BUILT-IN"
                                            font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                                            color: rowCard.isSep ? page.kit.text : page.kit.onFill
                                        }
                                    }
                                }
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    text: page.displaySub(rowCard.modelData)
                                    font: page.kit.smallFont
                                    color: page.kit.secondary
                                }
                            }

                            // Controls: Switch, Up, Down, Edit, Delete
                            BrutSwitch {
                                objectName: "bm-enable-" + rowCard.index
                                look: page.kit
                                anchors.verticalCenter: parent.verticalCenter
                                checked: !!rowCard.modelData.enabled
                                onClicked: page.setItemProp(rowCard.index, "enabled", !rowCard.modelData.enabled)
                            }
                            Raised {
                                objectName: "bm-up-" + rowCard.index
                                look: page.kit; width: 28; height: 28
                                anchors.verticalCenter: parent.verticalCenter
                                glyph: "\ue70e"
                                enabled: rowCard.index > 0
                                opacity: enabled ? 1 : 0.35
                                fill: page.kit.face
                                onClicked: page.moveItem(rowCard.index, -1)
                            }
                            Raised {
                                objectName: "bm-down-" + rowCard.index
                                look: page.kit; width: 28; height: 28
                                anchors.verticalCenter: parent.verticalCenter
                                glyph: "\ue70d"
                                enabled: rowCard.index < page.items.length - 1
                                opacity: enabled ? 1 : 0.35
                                fill: page.kit.face
                                onClicked: page.moveItem(rowCard.index, 1)
                            }
                            Raised {
                                objectName: "bm-edit-" + rowCard.index
                                visible: !rowCard.isSep
                                look: page.kit; width: 52; height: 28
                                anchors.verticalCenter: parent.verticalCenter
                                label: rowCard.isEditing ? "Done" : "Edit"
                                fill: rowCard.isEditing ? page.kit.yellow : page.kit.face
                                onClicked: page.editingId = rowCard.isEditing ? "" : rowCard.modelData.id
                            }
                            Item { visible: rowCard.isSep; width: 52; height: 1 }
                            Raised {
                                objectName: "bm-remove-" + rowCard.index
                                look: page.kit; width: 28; height: 28
                                anchors.verticalCenter: parent.verticalCenter
                                glyph: "\ue8bb"
                                fill: page.kit.coral
                                onClicked: page.requestRemove(rowCard.index)
                            }
                        }

                        // ==================== INLINE EXPANDED EDITOR ====================
                        Rectangle {
                            visible: rowCard.isEditing && !rowCard.isSep
                            width: parent.width
                            height: editInner.implicitHeight + 22
                            radius: 9
                            color: page.kit.face
                            border.width: 2; border.color: page.kit.ink

                            Column {
                                id: editInner
                                x: 12; y: 11
                                width: parent.width - 24
                                spacing: 10

                                // Label input (header / builtin override / custom label)
                                Row {
                                    width: parent.width; height: 34; spacing: 10
                                    Text {
                                        width: 112; anchors.verticalCenter: parent.verticalCenter
                                        text: rowCard.isHeader ? "Header title" : rowCard.isBuiltin ? "Custom label" : "Entry label"
                                        font: page.kit.strongFont; color: page.kit.text
                                    }
                                    BrutField {
                                        objectName: "bm-edit-label-" + rowCard.index
                                        width: parent.width - (rowCard.isBuiltin ? 196 : 122)
                                        look: page.kit
                                        placeholderText: rowCard.isBuiltin ? (Model.barMenuActionMeta(rowCard.modelData.action)?.label ?? "Default") : "Label"
                                        text: rowCard.modelData.label ?? ""
                                        onTextEdited: page.setItemProp(rowCard.index, "label", rowCard.isBuiltin && !text.trim() ? undefined : text)
                                    }
                                    Raised {
                                        visible: rowCard.isBuiltin
                                        look: page.kit; width: 64; height: 30; anchors.verticalCenter: parent.verticalCenter
                                        label: "Reset"; fill: page.kit.paper
                                        onClicked: page.setItemProp(rowCard.index, "label", undefined)
                                    }
                                }

                                // Custom entry kind picker
                                Row {
                                    visible: rowCard.isCustom
                                    width: parent.width; height: 34; spacing: 10
                                    Text { width: 112; anchors.verticalCenter: parent.verticalCenter; text: "Action type"; font: page.kit.strongFont; color: page.kit.text }
                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                        Repeater {
                                            model: [
                                                { id: "command", label: "Run Command / App" },
                                                { id: "url", label: "URL / Win Settings" },
                                                { id: "shell", label: "Shell Action" }
                                            ]
                                            delegate: Raised {
                                                required property var modelData
                                                objectName: "bm-kind-" + rowCard.index + "-" + modelData.id
                                                look: page.kit; height: 28
                                                label: modelData.label
                                                fill: rowCard.modelData.kind === modelData.id ? page.kit.yellow : page.kit.paper
                                                onClicked: page.setCustomKind(rowCard.index, modelData.id)
                                            }
                                        }
                                    }
                                }

                                // Command input
                                Row {
                                    visible: rowCard.isCustom && rowCard.modelData.kind === "command"
                                    width: parent.width; height: 34; spacing: 10
                                    Text { width: 112; anchors.verticalCenter: parent.verticalCenter; text: "Command"; font: page.kit.strongFont; color: page.kit.text }
                                    BrutField {
                                        objectName: "bm-edit-cmd-" + rowCard.index
                                        width: parent.width - 196
                                        look: page.kit
                                        placeholderText: "e.g. wt.exe, notepad.exe, code, powershell ..."
                                        text: rowCard.modelData.command ?? ""
                                        onTextEdited: page.setItemProp(rowCard.index, "command", text)
                                    }
                                    Raised {
                                        look: page.kit; width: 64; height: 30; anchors.verticalCenter: parent.verticalCenter
                                        label: "Test"; fill: page.kit.green
                                        onClicked: Shell.runCustomCommand(rowCard.modelData.command ?? "")
                                    }
                                }

                                // URL / ms-settings URI input
                                Row {
                                    visible: rowCard.isCustom && rowCard.modelData.kind === "url"
                                    width: parent.width; height: 34; spacing: 10
                                    Text { width: 112; anchors.verticalCenter: parent.verticalCenter; text: "URL / URI"; font: page.kit.strongFont; color: page.kit.text }
                                    BrutField {
                                        objectName: "bm-edit-url-" + rowCard.index
                                        width: parent.width - 196
                                        look: page.kit
                                        placeholderText: "https://... or ms-settings:display"
                                        text: rowCard.modelData.url ?? ""
                                        onTextEdited: page.setItemProp(rowCard.index, "url", text)
                                    }
                                    Raised {
                                        look: page.kit; width: 64; height: 30; anchors.verticalCenter: parent.verticalCenter
                                        label: "Open"; fill: page.kit.green
                                        onClicked: if (rowCard.modelData.url) Qt.openUrlExternally(rowCard.modelData.url)
                                    }
                                }

                                // Shell action picker (for custom kind === "shell")
                                Column {
                                    visible: rowCard.isCustom && rowCard.modelData.kind === "shell"
                                    width: parent.width; spacing: 6
                                    Text { text: "Built-in shell action to run"; font: page.kit.strongFont; color: page.kit.text }
                                    Flow {
                                        width: parent.width; spacing: 6
                                        Repeater {
                                            model: Model.barMenuActions
                                            delegate: Raised {
                                                required property var modelData
                                                look: page.kit; height: 26
                                                glyph: modelData.glyph; label: modelData.label
                                                fill: rowCard.modelData.action === modelData.id ? page.kit.yellow : page.kit.paper
                                                onClicked: page.setItemProp(rowCard.index, "action", modelData.id)
                                            }
                                        }
                                    }
                                }

                                // Icon glyph picker (for built-in override or custom entry)
                                Column {
                                    visible: rowCard.isCustom || rowCard.isBuiltin
                                    width: parent.width; spacing: 6
                                    Row {
                                        spacing: 8
                                        Text { text: "Icon glyph"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                                        Raised {
                                            visible: rowCard.isBuiltin && !!rowCard.modelData.glyph
                                            look: page.kit; height: 24; label: "Use default icon"; fill: page.kit.paper
                                            onClicked: page.setItemProp(rowCard.index, "glyph", undefined)
                                        }
                                    }
                                    Flow {
                                        width: parent.width; spacing: 5
                                        Repeater {
                                            model: Model.barMenuIcons
                                            delegate: AbstractButton {
                                                id: icoBtn
                                                required property string modelData
                                                readonly property bool picked: page.displayGlyph(rowCard.modelData) === modelData
                                                width: 30; height: 30
                                                onClicked: page.setItemProp(rowCard.index, "glyph", modelData)
                                                background: Rectangle {
                                                    radius: 6
                                                    color: icoBtn.picked ? page.kit.yellow : icoBtn.hovered ? page.kit.highlight : page.kit.paper
                                                    border.width: icoBtn.picked ? 2 : 1; border.color: page.kit.ink
                                                }
                                                contentItem: Text {
                                                    anchors.centerIn: parent
                                                    text: icoBtn.modelData
                                                    font.family: page.kit.iconFont.family; font.pixelSize: 14
                                                    color: icoBtn.picked ? page.kit.onFill : page.kit.text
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
