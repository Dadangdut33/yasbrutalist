pragma ComponentBehavior: Bound

import QtQuick
import "../overlays"
import ".."
import QtQuick.Controls.Basic
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

// Dedicated Global Hotkeys settings page (separated from Hotzones).
// Shell sends the applied shortcuts to hotkey_daemon.ps1.
Column {
    id: page

    required property var win
    required property Look kit

    property string recordingAction: ""
    property bool includeWin: false
    onRecordingActionChanged: includeWin = false

    // Windows can consume Win combinations before the Qt window sees them.
    // Latch the modifier locally so only the other keys have to reach Qt.
    component WinModifier: Raised {
        look: page.kit
        label: page.includeWin ? "✓ Win" : "+ Win"
        height: 30; width: 76
        fill: page.includeWin ? page.kit.green : page.kit.paper
        Accessible.name: "Include Windows key in the next shortcut"
        ToolTip.visible: hovered
        ToolTip.text: "Select Win, then press the remaining keys without holding the Windows key."
        onClicked: {
            page.includeWin = !page.includeWin
            keyCatcher.forceActiveFocus()
        }
    }
    readonly property var hkConfig: Model.hotkeySettings(win.draft)
    readonly property int builtinActiveCount: Model.hotkeyActions.filter(a => hkConfig.items[a.id]?.enabled && hkConfig.items[a.id]?.keys).length
    readonly property int customActiveCount: hkConfig.custom.filter(c => c.enabled && c.keys && c.command.trim() !== "").length
    readonly property int blockedActiveCount: hkConfig.blocked.filter(b => b.enabled && b.keys).length
    readonly property int activeCount: builtinActiveCount + customActiveCount

    spacing: 16

    function ensureHotkeys() {
        const cur = Model.hotkeySettings(win.draft)
        win.draft.hotkeys = {
            enabled: cur.enabled,
            screen: cur.screen,
            items: Model.copy(cur.items),
            custom: Model.copy(cur.custom),
            blocked: Model.copy(cur.blocked)
        }
        return win.draft.hotkeys
    }

    function commitRecordedCombo(target, combo) {
        const clean = String(combo ?? "").trim()
        if (!target || !Model.normalizeHotkey(clean)) return
        if (target.startsWith("custom:")) {
            const cid = target.slice("custom:".length)
            setCustomProp(cid, "keys", clean, true)
        } else if (target === "block:new") {
            addOrEnableBlock(clean, clean)
        } else {
            setHotkey(target, clean, true)
        }
    }

    function addCustomShortcut(seed) {
        const hk = ensureHotkeys()
        if (!hk.enabled) hk.enabled = true
        const fresh = Model.newCustomHotkey(hk.custom, seed)
        hk.custom.push(fresh)
        win.refresh()
        return fresh.id
    }

    function setCustomProp(id, key, val, autoEnable) {
        const hk = ensureHotkeys()
        const idx = hk.custom.findIndex(c => c.id === id)
        if (idx < 0) return
        const next = Object.assign({}, hk.custom[idx])
        next[key] = val
        if (autoEnable && key === "keys") next.enabled = String(val ?? "").trim() !== ""
        hk.custom[idx] = next
        win.refresh()
    }

    function toggleCustomShortcut(id) {
        const hk = ensureHotkeys()
        const idx = hk.custom.findIndex(c => c.id === id)
        if (idx < 0) return
        const next = Object.assign({}, hk.custom[idx])
        next.enabled = !next.enabled && String(next.keys ?? "").trim() !== ""
        hk.custom[idx] = next
        win.refresh()
    }

    function requestRemoveCustom(id) {
        const item = hkConfig.custom.find(c => c.id === id)
        if (!item) return
        win.askConfirm(
            "Remove custom shortcut?",
            "Remove \"" + item.name + "\" (" + (item.keys || "unbound") + ") from your shell shortcuts?",
            "Remove",
            () => {
                const hk = ensureHotkeys()
                const idx = hk.custom.findIndex(c => c.id === id)
                if (idx >= 0) hk.custom.splice(idx, 1)
                for (const panel of ["dashboard", "launcher"]) {
                    if (panel === "dashboard" && win.draft.dashboardShortcuts)
                        win.draft.dashboardShortcuts = win.draft.dashboardShortcuts.filter(a => a.id !== "custom:" + id)
                    const ids = win.draft.quickMenus?.[panel]
                    if (Array.isArray(ids)) win.draft.quickMenus[panel] = ids.filter(a => a !== "custom:" + id)
                }
                if (recordingAction === "custom:" + id) recordingAction = ""
                win.refresh()
            }
        )
    }

    function isPresetBlocked(keys) {
        const norm = Model.normalizeHotkey(keys)
        return hkConfig.blocked.some(b => b.enabled && Model.normalizeHotkey(b.keys) === norm)
    }

    function toggleBlockedPreset(preset) {
        const hk = ensureHotkeys()
        if (!hk.enabled) hk.enabled = true
        const norm = Model.normalizeHotkey(preset.keys)
        const idx = hk.blocked.findIndex(b => Model.normalizeHotkey(b.keys) === norm)
        if (idx >= 0) {
            const next = Object.assign({}, hk.blocked[idx])
            next.enabled = !next.enabled
            hk.blocked[idx] = next
        } else {
            hk.blocked.push(Model.newBlockedHotkey(hk.blocked, preset.keys, preset.label))
        }
        win.refresh()
    }

    function addOrEnableBlock(keys, label) {
        const clean = String(keys ?? "").trim()
        const norm = Model.normalizeHotkey(clean)
        if (!norm) return
        const hk = ensureHotkeys()
        if (!hk.enabled) hk.enabled = true
        const idx = hk.blocked.findIndex(b => Model.normalizeHotkey(b.keys) === norm)
        if (idx >= 0) {
            const next = Object.assign({}, hk.blocked[idx])
            next.enabled = true
            hk.blocked[idx] = next
        } else {
            hk.blocked.push(Model.newBlockedHotkey(hk.blocked, clean, label || clean))
        }
        win.refresh()
    }

    function requestRemoveBlocked(id) {
        const item = hkConfig.blocked.find(b => b.id === id)
        if (!item) return
        win.askConfirm(
            "Remove blocked keybind?",
            "Stop blocking \"" + item.keys + "\" (" + item.label + ") and let Windows handle it again?",
            "Remove",
            () => {
                const hk = ensureHotkeys()
                const idx = hk.blocked.findIndex(b => b.id === id)
                if (idx >= 0) hk.blocked.splice(idx, 1)
                win.refresh()
            }
        )
    }

    function setHotkeysMaster(val) {
        const hk = ensureHotkeys()
        hk.enabled = !!val
        win.refresh()
    }

    function setHotkeysScreen(scr) {
        const hk = ensureHotkeys()
        hk.screen = scr
        win.refresh()
    }

    function setHotkey(actionId, combo, enableOverride) {
        const hk = ensureHotkeys()
        const clean = String(combo ?? "").trim()
        const cur = hk.items[actionId] ?? { enabled: false, keys: "" }
        const nextEnabled = enableOverride !== undefined ? !!enableOverride : (clean !== "")
        hk.items[actionId] = { enabled: nextEnabled && clean !== "", keys: clean }
        win.refresh()
    }

    function toggleHotkeyItem(actionId) {
        const hk = ensureHotkeys()
        const cur = hk.items[actionId] ?? { enabled: false, keys: "" }
        const suggested = Model.hotkeyActions.find(a => a.id === actionId)?.suggested ?? ""
        const keys = cur.keys || suggested
        hk.items[actionId] = { enabled: !cur.enabled && keys !== "", keys: keys }
        win.refresh()
    }

    function enableRecommended() {
        const hk = ensureHotkeys()
        hk.enabled = true
        for (const act of Model.hotkeyActions) {
            const cur = hk.items[act.id]
            hk.items[act.id] = { enabled: true, keys: (cur && cur.keys) ? cur.keys : act.suggested }
        }
        win.refresh()
    }

    function disableAll() {
        const hk = ensureHotkeys()
        for (const act of Model.hotkeyActions) {
            const cur = hk.items[act.id] ?? { enabled: false, keys: "" }
            hk.items[act.id] = { enabled: false, keys: cur.keys }
        }
        for (let i = 0; i < hk.custom.length; ++i) {
            hk.custom[i] = Object.assign({}, hk.custom[i], { enabled: false })
        }
        for (let i = 0; i < hk.blocked.length; ++i) {
            hk.blocked[i] = Object.assign({}, hk.blocked[i], { enabled: false })
        }
        win.refresh()
    }

    function formatKeyEvent(event) {
        const key = event.key
        if ([Qt.Key_Control, Qt.Key_Shift, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_AltGr, Qt.Key_Super_L, Qt.Key_Super_R].includes(key))
            return ""
        const parts = []
        if (event.modifiers & Qt.ControlModifier) parts.push("Ctrl")
        if (event.modifiers & Qt.AltModifier) parts.push("Alt")
        if (event.modifiers & Qt.ShiftModifier) parts.push("Shift")
        if (includeWin || (event.modifiers & Qt.MetaModifier)) parts.unshift("Win")
        let keyName = ""
        if (key >= Qt.Key_A && key <= Qt.Key_Z) keyName = String.fromCharCode(65 + (key - Qt.Key_A))
        else if (key >= Qt.Key_0 && key <= Qt.Key_9) keyName = String(key - Qt.Key_0)
        else if (key >= Qt.Key_F1 && key <= Qt.Key_F24) keyName = "F" + (key - Qt.Key_F1 + 1)
        else if (key === Qt.Key_Space) keyName = "Space"
        else if (key === Qt.Key_Tab) keyName = "Tab"
        else if (key === Qt.Key_Return || key === Qt.Key_Enter) keyName = "Enter"
        else if (key === Qt.Key_Backspace) keyName = "Backspace"
        else if (key === Qt.Key_Delete) keyName = "Delete"
        else if (key === Qt.Key_Up) keyName = "Up"
        else if (key === Qt.Key_Down) keyName = "Down"
        else if (key === Qt.Key_Left) keyName = "Left"
        else if (key === Qt.Key_Right) keyName = "Right"
        else if (key === Qt.Key_Backslash) keyName = "\\"
        else if (key === Qt.Key_Plus) keyName = "Plus"
        else if (key === Qt.Key_Home) keyName = "Home"
        else if (key === Qt.Key_End) keyName = "End"
        else if (key === Qt.Key_Insert) keyName = "Insert"
        else if (key === Qt.Key_PageUp) keyName = "PageUp"
        else if (key === Qt.Key_PageDown) keyName = "PageDown"
        else if (event.text && /^[!@#$%^&*()_+\-=\[\]{};':",.<>/?\\|`~]$/.test(event.text)) keyName = event.text
        if (!keyName) return ""
        parts.push(keyName)
        return parts.join("+")
    }

    // Active key-capture scope when recording a shortcut, including Windows-intercepted combos like Alt+Space
    Item {
        id: keyCatcher
        focus: page.recordingAction !== ""
        Keys.onShortcutOverride: event => {
            if (page.recordingAction !== "") event.accepted = true
        }
        Keys.onPressed: event => {
            if (!page.recordingAction) return
            event.accepted = true
            if (event.key === Qt.Key_Escape) {
                page.recordingAction = ""
                return
            }
            const combo = page.formatKeyEvent(event)
            if (Model.normalizeHotkey(combo)) {
                page.commitRecordedCombo(page.recordingAction, combo)
                page.recordingAction = ""
            }
        }
    }

    component CardBox: Rectangle {
        id: box
        default property alias content: inner.data
        property string heading: ""
        property string subtitle: ""
        width: page.width
        implicitHeight: inner.implicitHeight + 34
        color: page.kit.face
        border.width: 2
        border.color: page.kit.ink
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

    // ==================== 1. MASTER & TARGET DISPLAY CARD ====================
    CardBox {
        Item {
            width: parent.width; height: 42
            Row {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 210
                spacing: 12
                BrutSwitch {
                    objectName: "hk-master-enable"
                    look: page.kit; anchors.verticalCenter: parent.verticalCenter
                    checked: page.hkConfig.enabled
                    Accessible.name: "Enable global keyboard shortcuts"
                    onClicked: page.setHotkeysMaster(!checked)
                }
                Column {
                    width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Row {
                        spacing: 8
                        Text { text: "Enable global keyboard shortcuts"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                        Tag {
                            look: page.kit
                            fill: page.hkConfig.enabled && (page.activeCount > 0 || page.blockedActiveCount > 0) ? page.kit.green : page.kit.inset
                            label: page.hkConfig.enabled
                                ? (page.activeCount + " active" + (page.blockedActiveCount > 0 ? (" · " + page.blockedActiveCount + " blocked") : ""))
                                : "Off"
                        }
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: "Shortcuts update right away when you click Apply changes."
                        font: page.kit.smallFont; color: page.kit.secondary
                    }
                }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 6
                Raised {
                    objectName: "hk-enable-defaults"
                    look: page.kit; height: 30; label: "Defaults"; fill: page.kit.yellow
                    onClicked: page.enableRecommended()
                }
                Raised {
                    objectName: "hk-disable-all"
                    look: page.kit; height: 30; label: "Disable all"; fill: page.kit.paper
                    onClicked: page.disableAll()
                }
            }
        }

        Row {
            width: parent.width; height: 34; spacing: 12
            Text {
                width: 150; anchors.verticalCenter: parent.verticalCenter
                text: "Open on display"
                font: page.kit.strongFont; color: page.kit.text
            }
            Row {
                anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Repeater {
                    model: Model.hotkeyScreens
                    delegate: Raised {
                        required property var modelData
                        objectName: "hk-screen-" + modelData.id
                        look: page.kit; height: 30
                        label: modelData.name
                        fill: page.hkConfig.screen === modelData.id ? page.kit.yellow : page.kit.paper
                        onClicked: page.setHotkeysScreen(modelData.id)
                    }
                }
            }
        }
    }

    // ==================== 2. ACTION SHORTCUTS LIST ====================
    CardBox {
        heading: "Shell Shortcuts"
        subtitle: "Click a shortcut to record it. For Win shortcuts, select + Win and press the remaining keys. Esc cancels."

        Repeater {
            model: Model.hotkeyActions
            delegate: Rectangle {
                id: hkRow
                required property var modelData
                readonly property var entry: page.hkConfig.items[modelData.id] ?? { enabled: false, keys: "" }
                readonly property bool recording: page.recordingAction === modelData.id
                readonly property bool active: page.hkConfig.enabled && entry.enabled && entry.keys !== ""
                readonly property var keyParts: entry.keys ? entry.keys.split("+").map(s => s.trim()).filter(Boolean) : []

                width: parent.width
                height: recording ? 114 : 66; radius: 11
                color: recording ? page.kit.yellow : (active ? page.kit.paper : page.kit.inset)
                border.width: recording ? 3 : 2
                border.color: page.kit.ink

                Item {
                    id: mainRow
                    width: parent.width
                    height: 64

                    Row {
                        x: 12; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 338
                        spacing: 10

                        BrutSwitch {
                            objectName: "hk-enable-" + hkRow.modelData.id
                            look: page.kit; anchors.verticalCenter: parent.verticalCenter
                            enabled: page.hkConfig.enabled
                            checked: !!hkRow.entry.enabled
                            Accessible.name: "Enable hotkey for " + hkRow.modelData.name
                            onClicked: page.toggleHotkeyItem(hkRow.modelData.id)
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 34; height: 34; radius: 8
                            color: hkRow.active ? page.kit.accent : page.kit.face
                            border.width: 2; border.color: page.kit.ink
                            Text {
                                anchors.centerIn: parent
                                text: hkRow.modelData.icon
                                font.family: page.kit.iconFont.family; font.pixelSize: 15
                                color: hkRow.active ? page.kit.onFill : page.kit.text
                            }
                        }

                        Column {
                            width: Math.max(80, parent.width - 102)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: hkRow.modelData.name
                                font: page.kit.strongFont
                                color: hkRow.recording ? page.kit.onFill : page.kit.text
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: hkRow.modelData.desc
                                font: page.kit.smallFont
                                color: hkRow.recording ? page.kit.onFill : page.kit.secondary
                            }
                        }
                    }

                    // Right: ONE unified clickable shortcut slot + icon-only Reset, Clear, and Test buttons
                    Row {
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 6

                        // Single clickable keybind slot (shows assigned keycaps OR "Click to set"; clicking starts recording!)
                        AbstractButton {
                            id: bindSlot
                            objectName: "hk-record-" + hkRow.modelData.id
                            height: 36
                            width: 184
                            Accessible.name: hkRow.recording
                                ? "Recording shortcut for " + hkRow.modelData.name
                                : (hkRow.entry.keys ? ("Shortcut " + hkRow.entry.keys + ", click to rebind") : ("Set shortcut for " + hkRow.modelData.name))
                            ToolTip.visible: hovered
                            ToolTip.text: hkRow.recording
                                ? "Press any key combination now (Esc to cancel)"
                                : (hkRow.entry.keys ? "Click to record a new shortcut" : ("Click to record · Default: " + hkRow.modelData.suggested))
                            ToolTip.delay: 250
                            onClicked: {
                                if (hkRow.recording) {
                                    page.recordingAction = ""
                                } else {
                                    if (!page.hkConfig.enabled) page.setHotkeysMaster(true)
                                    page.recordingAction = hkRow.modelData.id
                                    keyCatcher.forceActiveFocus()
                                }
                            }

                            background: Rectangle {
                                radius: 9
                                color: hkRow.recording ? page.kit.coral
                                    : (bindSlot.hovered ? page.kit.highlight
                                        : (hkRow.keyParts.length > 0 ? page.kit.inset : page.kit.face))
                                border.width: 2
                                border.color: page.kit.ink
                            }

                            contentItem: Item {
                                anchors.fill: parent
                                Row {
                                    visible: !hkRow.recording && hkRow.keyParts.length > 0
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Repeater {
                                        model: hkRow.keyParts
                                        delegate: Rectangle {
                                            required property string modelData
                                            height: 24
                                            width: Math.max(24, capTxt.implicitWidth + 12)
                                            radius: 6
                                            color: hkRow.active ? page.kit.accent : page.kit.paper
                                            border.width: 1.5; border.color: page.kit.ink
                                            Text {
                                                id: capTxt
                                                anchors.centerIn: parent
                                                text: modelData
                                                font.family: "Cascadia Mono"; font.pixelSize: 11; font.bold: true
                                                color: hkRow.active ? page.kit.onFill : page.kit.text
                                            }
                                        }
                                    }
                                }
                                Text {
                                    visible: hkRow.recording || hkRow.keyParts.length === 0
                                    anchors.centerIn: parent
                                    text: hkRow.recording ? (page.includeWin ? "Win + press keys…" : "● Press keys… (Esc)") : "Click to set shortcut"
                                    font.family: "Segoe UI"
                                    font.pixelSize: 11
                                    font.weight: hkRow.recording ? Font.Black : Font.DemiBold
                                    color: hkRow.recording ? page.kit.onFill : page.kit.secondary
                                }
                            }
                        }

                        // Icon-only reset to suggested default (no confusing duplicate shortcut label!)
                        Raised {
                            objectName: "hk-suggest-" + hkRow.modelData.id
                            visible: !hkRow.recording && hkRow.entry.keys !== hkRow.modelData.suggested
                            look: page.kit; width: 32; height: 34
                            glyph: "\ue777"; glyphSize: 13
                            fill: page.kit.paper
                            Accessible.name: "Reset to default (" + hkRow.modelData.suggested + ")"
                            ToolTip.visible: hovered
                            ToolTip.text: "Use default: " + hkRow.modelData.suggested
                            ToolTip.delay: 200
                            onClicked: {
                                if (!page.hkConfig.enabled) page.setHotkeysMaster(true)
                                page.setHotkey(hkRow.modelData.id, hkRow.modelData.suggested, true)
                            }
                        }

                        // Icon-only clear button
                        Raised {
                            objectName: "hk-clear-" + hkRow.modelData.id
                            visible: !hkRow.recording && hkRow.entry.keys !== ""
                            look: page.kit; width: 30; height: 34
                            label: "×"; fill: page.kit.coral
                            Accessible.name: "Clear " + hkRow.modelData.name + " hotkey"
                            ToolTip.visible: hovered
                            ToolTip.text: "Clear shortcut"
                            ToolTip.delay: 200
                            onClicked: page.setHotkey(hkRow.modelData.id, "", false)
                        }

                        Raised {
                            objectName: "hk-test-" + hkRow.modelData.id
                            visible: !hkRow.recording
                            look: page.kit; height: 34
                            label: "Test"; fill: page.kit.green
                            onClicked: Shell.triggerAction(hkRow.modelData.id, Qt.application.screens[0]?.name ?? "")
                        }
                    }
                }

                // Inline OS-reserved combo chips (Alt+Space, Ctrl+Space, etc.) + manual entry while recording
                Item {
                    objectName: "hk-record-helper-" + hkRow.modelData.id
                    visible: hkRow.recording
                    x: 12; y: 66
                    width: parent.width - 24
                    height: 38

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        WinModifier { objectName: "hk-add-win-" + hkRow.modelData.id }
                        Repeater {
                            model: ["Alt+Space", "Win+Space"]
                            delegate: Raised {
                                required property string modelData
                                objectName: "hk-quick-" + hkRow.modelData.id + "-" + modelData.toLowerCase().replace(/\+/g, "-")
                                look: page.kit; height: 28
                                label: modelData
                                fill: page.kit.paper
                                onClicked: {
                                    page.setHotkey(hkRow.modelData.id, modelData, true)
                                    page.recordingAction = ""
                                }
                            }
                        }
                    }

                    Row {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        BrutField {
                            id: manualCombo
                            objectName: "hk-manual-" + hkRow.modelData.id
                            look: page.kit
                            width: 170; height: 30
                            placeholderText: "Type e.g. Alt+Space"
                            onAccepted: {
                                const norm = Model.normalizeHotkey(text)
                                if (norm) {
                                    page.setHotkey(hkRow.modelData.id, text.trim(), true)
                                    text = ""
                                    page.recordingAction = ""
                                }
                            }
                        }
                        Raised {
                            look: page.kit; height: 30
                            label: "Set"
                            fill: page.kit.green
                            enabled: Model.normalizeHotkey(manualCombo.text) !== ""
                            onClicked: {
                                page.setHotkey(hkRow.modelData.id, manualCombo.text.trim(), true)
                                manualCombo.text = ""
                                page.recordingAction = ""
                            }
                        }
                    }
                }
            }
        }
    }

    // ==================== 3. CUSTOM APP & COMMAND SHORTCUTS ====================
    CardBox {
        heading: "Custom App & Command Shortcuts"
        subtitle: "Bind your own global keybinds to launch any app, script, folder, URL, or ms-settings: page."

        // Quick-add bar + starter templates
        Flow {
            width: parent.width; spacing: 8
            Raised {
                objectName: "hk-add-custom"
                look: page.kit; height: 32
                glyph: "\ue710"; label: "Add custom shortcut"
                fill: page.kit.green
                onClicked: page.addCustomShortcut({ name: "New shortcut", command: "", keys: "" })
            }
            Repeater {
                model: Model.hotkeyCustomTemplates
                delegate: Raised {
                    required property var modelData
                    required property int index
                    objectName: "hk-custom-tpl-" + index
                    look: page.kit; height: 32
                    label: "+ " + modelData.name
                    fill: page.kit.paper
                    onClicked: page.addCustomShortcut(modelData)
                }
            }
        }

        // Empty state
        Rectangle {
            visible: page.hkConfig.custom.length === 0
            width: parent.width; height: 54; radius: 10
            color: page.kit.inset; border.width: 2; border.color: page.kit.ink
            Text {
                anchors.centerIn: parent
                text: "No custom shortcuts yet. Click \"Add custom shortcut\" or pick a starter above."
                font: page.kit.smallFont; color: page.kit.secondary
            }
        }

        Repeater {
            // refresh() replaces the draft on every edit. Keep the delegate and
            // its text selection alive while the row count stays the same.
            model: page.hkConfig.custom.length
            delegate: Rectangle {
                id: cRow
                required property int index
                readonly property var modelData: page.hkConfig.custom[index]
                readonly property string recKey: "custom:" + modelData.id
                readonly property bool recording: page.recordingAction === recKey
                readonly property bool active: page.hkConfig.enabled && modelData.enabled && modelData.keys !== "" && modelData.command.trim() !== ""
                readonly property var keyParts: modelData.keys ? modelData.keys.split("+").map(s => s.trim()).filter(Boolean) : []

                objectName: "hk-custom-row-" + index
                width: parent.width
                height: cCol.implicitHeight + 22
                radius: 11
                color: recording ? page.kit.yellow : (active ? page.kit.paper : page.kit.inset)
                border.width: recording ? 3 : 2
                border.color: page.kit.ink

                Column {
                    id: cCol
                    x: 12; y: 11
                    width: parent.width - 24
                    spacing: 8

                    // Row 1: Enable switch, Name field, Keybind recorder slot, Test, Remove
                    Item {
                        width: parent.width; height: 36

                        Row {
                            anchors { left: parent.left; right: cRightCtrls.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            spacing: 10

                            BrutSwitch {
                                objectName: "hk-custom-enable-" + cRow.index
                                look: page.kit; anchors.verticalCenter: parent.verticalCenter
                                enabled: page.hkConfig.enabled
                                checked: !!cRow.modelData.enabled
                                onClicked: page.toggleCustomShortcut(cRow.modelData.id)
                            }

                            BrutField {
                                objectName: "hk-custom-name-" + cRow.index
                                look: page.kit
                                width: Math.max(120, parent.width - 62); height: 34
                                placeholderText: "Shortcut name (e.g. Terminal)"
                                text: page.win.draft.hotkeys?.custom?.[cRow.index]?.name ?? cRow.modelData.name
                                onTextEdited: page.setCustomProp(cRow.modelData.id, "name", text, false)
                            }
                        }

                        Row {
                            id: cRightCtrls
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 6

                            AbstractButton {
                                id: cBindSlot
                                objectName: "hk-custom-record-" + cRow.index
                                height: 34; width: 170; padding: 0
                                onClicked: {
                                    if (cRow.recording) {
                                        page.recordingAction = ""
                                    } else {
                                        if (!page.hkConfig.enabled) page.setHotkeysMaster(true)
                                        page.recordingAction = cRow.recKey
                                        keyCatcher.forceActiveFocus()
                                    }
                                }
                                background: Rectangle {
                                    radius: 9
                                    color: cRow.recording ? page.kit.coral
                                        : (cBindSlot.hovered ? page.kit.highlight
                                            : (cRow.keyParts.length > 0 ? page.kit.inset : page.kit.face))
                                    border.width: 2; border.color: page.kit.ink
                                }
                                contentItem: Item {
                                    Row {
                                        visible: !cRow.recording && cRow.keyParts.length > 0
                                        anchors.centerIn: parent; spacing: 4
                                        Repeater {
                                            model: cRow.keyParts
                                            delegate: Rectangle {
                                                required property string modelData
                                                height: 22; width: Math.max(22, cCapTxt.implicitWidth + 10); radius: 6
                                                color: cRow.active ? page.kit.accent : page.kit.paper
                                                border.width: 1.5; border.color: page.kit.ink
                                                Text {
                                                    id: cCapTxt; anchors.centerIn: parent
                                                    text: modelData
                                                    font.family: "Cascadia Mono"; font.pixelSize: 11; font.bold: true
                                                    color: cRow.active ? page.kit.onFill : page.kit.text
                                                }
                                            }
                                        }
                                    }
                                    Text {
                                        visible: cRow.recording || cRow.keyParts.length === 0
                                        anchors.centerIn: parent
                                        text: cRow.recording ? (page.includeWin ? "Win + press keys…" : "● Press keys… (Esc)") : "Click to set shortcut"
                                        font.family: "Segoe UI"; font.pixelSize: 11
                                        font.weight: cRow.recording ? Font.Black : Font.DemiBold
                                        color: cRow.recording ? page.kit.onFill : page.kit.secondary
                                    }
                                }
                            }

                            Raised {
                                objectName: "hk-custom-test-" + cRow.index
                                look: page.kit; height: 34
                                label: "Run"; fill: page.kit.green
                                enabled: cRow.modelData.command.trim() !== ""
                                onClicked: Shell.runCustomCommand(cRow.modelData.command)
                            }

                            Raised {
                                objectName: "hk-custom-remove-" + cRow.index
                                look: page.kit; width: 32; height: 34
                                label: "×"; fill: page.kit.coral
                                Accessible.name: "Remove " + cRow.modelData.name
                                onClicked: page.requestRemoveCustom(cRow.modelData.id)
                            }
                        }
                    }

                    // Row 2: Command / App / URL input + optional manual combo while recording
                    Row {
                        width: parent.width; spacing: 8
                        Text {
                            width: 78; anchors.verticalCenter: parent.verticalCenter
                            text: "App / Cmd"
                            font: page.kit.smallFont
                            color: cRow.recording ? page.kit.onFill : page.kit.secondary
                        }
                        BrutField {
                            objectName: "hk-custom-cmd-" + cRow.index
                            look: page.kit
                            width: parent.width - 86; height: 32
                            placeholderText: "e.g. wt.exe, code, C:\\Apps\\tool.exe, https://..., ms-settings:"
                            text: cRow.modelData.command
                            onTextEdited: page.setCustomProp(cRow.modelData.id, "command", text, false)
                        }
                    }

                    Row {
                        visible: cRow.recording
                        width: parent.width; spacing: 6
                        WinModifier { objectName: "hk-custom-win-" + cRow.index }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Or type"; font: page.kit.smallFont; color: page.kit.onFill }
                        BrutField {
                            id: customManualCombo
                            look: page.kit; width: 170; height: 28
                            placeholderText: "e.g. Win+Shift+E"
                            onAccepted: {
                                if (Model.normalizeHotkey(text)) {
                                    page.setCustomProp(cRow.modelData.id, "keys", text.trim(), true)
                                    text = ""; page.recordingAction = ""
                                }
                            }
                        }
                        Raised {
                            look: page.kit; height: 28; label: "Set"; fill: page.kit.green
                            enabled: Model.normalizeHotkey(customManualCombo.text) !== ""
                            onClicked: {
                                page.setCustomProp(cRow.modelData.id, "keys", customManualCombo.text.trim(), true)
                                customManualCombo.text = ""; page.recordingAction = ""
                            }
                        }
                    }
                }
            }
        }
    }

    // ==================== 4. BLOCK DEFAULT WINDOWS KEYBINDS ====================
    CardBox {
        heading: "Block Default Windows Shortcuts"
        subtitle: "Block the Windows action while keeping your shell shortcut. For example, block Win+V here and assign it to Clipboard+ above. Protected shortcuts such as Win+L and Ctrl+Alt+Del stay with Windows."

        Rectangle {
            width: parent.width
            height: Math.max(72, adminInfo.implicitHeight + 24)
            radius: 10; color: page.kit.inset; border.width: 2; border.color: page.kit.ink
            Column {
                id: adminInfo
                x: 12; width: parent.width - adminActions.width - 38
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Text {
                    text: "Shortcuts in apps running as administrator"
                    width: parent.width; wrapMode: Text.WordWrap
                    font: page.kit.strongFont; color: page.kit.text
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    font: page.kit.smallFont; color: page.kit.secondary
                    text: Shell.clipboardHelperError || (!Shell.clipboardOwner || !Shell.adminKeys
                        ? "Assign a blocked or intercepted shortcut (for example Win+V for Clipboard+), then apply changes."
                        : Shell.clipboardAdmin
                        ? "Active until you stop it, restart YASB or change shortcuts. Handling " + Shell.adminKeyCount + (Shell.adminKeyCount === 1 ? " intercepted shortcut." : " intercepted shortcuts.")
                        : Shell.ignoreAdminPrompts
                        ? "Automatic prompts are paused for this session. Resume them or start the helper manually."
                        : Shell.hasAdminPromptOverrides
                        ? "Dismissed for one or more admin apps this session. Resume prompts or start the helper manually."
                        : "Use blocked or intercepted shortcuts in games and apps running as administrator. Automatic prompts appear when needed.")
                }
            }
            Row {
                id: adminActions
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                spacing: 8
                Raised {
                    objectName: "hk-admin-resume"
                    visible: Shell.hasAdminPromptOverrides && !Shell.clipboardAdmin
                    look: page.kit; height: 32; width: 132
                    label: "Resume prompts"
                    fill: page.kit.paper
                    Accessible.name: "Resume automatic administrator shortcut prompts"
                    onClicked: Shell.resumeAdminPrompts()
                }
                Raised {
                    id: adminButton
                    objectName: "hk-admin-clipboard"
                    look: page.kit; height: 32; width: 158
                    enabled: !!Shell.clipboardOwner && !!Shell.adminKeys && !Shell.clipboardHelperBusy
                    label: Shell.clipboardHelperBusy ? "Please wait…" : Shell.clipboardAdmin ? "Stop helper" : "Start for session"
                    fill: !enabled ? page.kit.paper : Shell.clipboardAdmin ? page.kit.green : page.kit.yellow
                    onClicked: {
                        if (Shell.clipboardAdmin) Shell.setClipboardHelper(false)
                        else adminPrompt.open()
                    }
                }
            }
            ClipboardAdminPrompt {
                id: adminPrompt
                look: page.kit
                onClosed: if (adminButton.enabled) adminButton.forceActiveFocus()
            }
        }

        // Common Windows shortcut preset toggles (1 click to block / unblock)
        Grid {
            width: parent.width; columns: 2; columnSpacing: 10; rowSpacing: 8
            Repeater {
                model: Model.blockedHotkeyPresets
                delegate: Rectangle {
                    id: blkCard
                    required property var modelData
                    required property int index
                    readonly property bool blocked: page.isPresetBlocked(modelData.keys)
                    readonly property bool live: page.hkConfig.enabled && blocked
                    objectName: "hk-block-preset-" + index
                    width: Math.floor((parent.width - 10) / 2)
                    height: 54; radius: 10
                    color: live ? page.kit.coral : (blocked ? page.kit.paper : page.kit.inset)
                    border.width: blocked ? 2.5 : 2; border.color: page.kit.ink

                    Row {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        spacing: 10

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            height: 26; width: Math.max(58, blkKeyTxt.implicitWidth + 14); radius: 6
                            color: blkCard.live ? page.kit.paper : page.kit.face
                            border.width: 1.5; border.color: page.kit.ink
                            Text {
                                id: blkKeyTxt; anchors.centerIn: parent
                                text: blkCard.modelData.keys
                                font.family: "Cascadia Mono"; font.pixelSize: 11; font.bold: true
                                color: page.kit.text
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - Math.max(58, blkKeyTxt.implicitWidth + 14) - 68
                            spacing: 1
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: blkCard.modelData.label
                                font: page.kit.strongFont
                                color: blkCard.live ? page.kit.onFill : page.kit.text
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: blkCard.modelData.desc
                                font: page.kit.smallFont
                                color: blkCard.live ? page.kit.onFill : page.kit.secondary
                                opacity: blkCard.live ? 0.9 : 1
                            }
                        }

                        BrutSwitch {
                            objectName: "hk-block-sw-" + blkCard.index
                            look: page.kit; anchors.verticalCenter: parent.verticalCenter
                            checked: blkCard.blocked
                            Accessible.name: "Block " + blkCard.modelData.keys + " (" + blkCard.modelData.label + ")"
                            onClicked: page.toggleBlockedPreset(blkCard.modelData)
                        }
                    }
                }
            }
        }

        // Custom combo blocker input + recorder
        Row {
            width: parent.width; spacing: 8
            BrutField {
                id: blockCustomInput
                objectName: "hk-block-custom-input"
                look: page.kit
                width: parent.width - (page.recordingAction === "block:new" ? 344 : 260); height: 34
                placeholderText: "Block another keybind (e.g. Win+F, Win+H, Ctrl+Esc)…"
                onAccepted: {
                    if (Model.normalizeHotkey(text)) {
                        page.addOrEnableBlock(text.trim(), text.trim())
                        text = ""
                    }
                }
            }
            WinModifier { visible: page.recordingAction === "block:new"; objectName: "hk-block-win" }
            Raised {
                objectName: "hk-block-record"
                look: page.kit; width: 120; height: 34
                label: page.recordingAction === "block:new" ? "● Press keys…" : "Record keys"
                fill: page.recordingAction === "block:new" ? page.kit.coral : page.kit.yellow
                onClicked: {
                    if (page.recordingAction === "block:new") {
                        page.recordingAction = ""
                    } else {
                        if (!page.hkConfig.enabled) page.setHotkeysMaster(true)
                        page.recordingAction = "block:new"
                        keyCatcher.forceActiveFocus()
                    }
                }
            }
            Raised {
                objectName: "hk-block-add"
                look: page.kit; width: 124; height: 34
                label: "+ Block combo"
                fill: page.kit.green
                enabled: Model.normalizeHotkey(blockCustomInput.text) !== ""
                onClicked: {
                    page.addOrEnableBlock(blockCustomInput.text.trim(), blockCustomInput.text.trim())
                    blockCustomInput.text = ""
                }
            }
        }

        // Active custom blocked combos (non-preset entries)
        Flow {
            visible: page.hkConfig.blocked.some(b => !Model.blockedHotkeyPresets.some(p => Model.normalizeHotkey(p.keys) === Model.normalizeHotkey(b.keys)))
            width: parent.width; spacing: 8
            Repeater {
                model: page.hkConfig.blocked.filter(b => !Model.blockedHotkeyPresets.some(p => Model.normalizeHotkey(p.keys) === Model.normalizeHotkey(b.keys)))
                delegate: Rectangle {
                    id: cBlkPill
                    required property var modelData
                    height: 30; width: cBlkRow.implicitWidth + 16; radius: 8
                    color: page.kit.coral; border.width: 2; border.color: page.kit.ink
                    Row {
                        id: cBlkRow; anchors.centerIn: parent; spacing: 8
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: cBlkPill.modelData.keys
                            font.family: "Cascadia Mono"; font.pixelSize: 11; font.bold: true
                            color: page.kit.onFill
                        }
                        AbstractButton {
                            width: 18; height: 18; padding: 0; anchors.verticalCenter: parent.verticalCenter
                            onClicked: page.requestRemoveBlocked(cBlkPill.modelData.id)
                            background: Rectangle { radius: 4; color: parent.hovered ? page.kit.paper : Qt.rgba(0,0,0,0.2) }
                            contentItem: Text { text: "×"; font.pixelSize: 12; font.bold: true; color: parent.hovered ? page.kit.text : page.kit.onFill; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        }
                    }
                }
            }
        }
    }
}
