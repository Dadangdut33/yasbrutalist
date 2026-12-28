pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import "../BrutKit"
import "../BrutSkin"
import "Model.js" as Model

// Dedicated Global Hotkeys settings page (separated from Hotzones).
// Registers global Win32 shortcuts via YASB's native WidgetHotkeys engine (BrutHotkeys widget).
Column {
    id: page

    required property var win
    required property Look kit

    property string recordingAction: ""
    readonly property var hkConfig: Model.hotkeySettings(win.draft)
    readonly property int activeCount: Model.hotkeyActions.filter(a => hkConfig.items[a.id]?.enabled && hkConfig.items[a.id]?.keys).length

    spacing: 16

    function ensureHotkeys() {
        const cur = Model.hotkeySettings(win.draft)
        win.draft.hotkeys = { enabled: cur.enabled, screen: cur.screen, items: Model.copy(cur.items) }
        return win.draft.hotkeys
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
        if (event.modifiers & Qt.MetaModifier) parts.push("Win")
        let keyName = ""
        if (key >= Qt.Key_A && key <= Qt.Key_Z) keyName = String.fromCharCode(65 + (key - Qt.Key_A))
        else if (key >= Qt.Key_0 && key <= Qt.Key_9) keyName = String(key - Qt.Key_0)
        else if (key >= Qt.Key_F1 && key <= Qt.Key_F12) keyName = "F" + (key - Qt.Key_F1 + 1)
        else if (key === Qt.Key_Space) keyName = "Space"
        else if (key === Qt.Key_Tab) keyName = "Tab"
        else if (key === Qt.Key_Return || key === Qt.Key_Enter) keyName = "Enter"
        else if (key === Qt.Key_Backspace) keyName = "Backspace"
        else if (key === Qt.Key_Delete) keyName = "Delete"
        else if (key === Qt.Key_Up) keyName = "Up"
        else if (key === Qt.Key_Down) keyName = "Down"
        else if (key === Qt.Key_Left) keyName = "Left"
        else if (key === Qt.Key_Right) keyName = "Right"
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
            if (page.recordingAction !== "") event.accept()
        }
        Keys.onPressed: event => {
            if (!page.recordingAction) return
            event.accepted = true
            if (event.key === Qt.Key_Escape) {
                page.recordingAction = ""
                return
            }
            const combo = page.formatKeyEvent(event)
            if (combo) {
                page.setHotkey(page.recordingAction, combo, true)
                page.recordingAction = ""
            }
        }
    }

    // Native Qt Shortcut catchers for OS-reserved combinations (Windows intercepts Alt+Space before Keys.onPressed)
    Shortcut {
        sequences: ["Alt+Space"]
        enabled: page.recordingAction !== ""
        onActivated: {
            page.setHotkey(page.recordingAction, "Alt+Space", true)
            page.recordingAction = ""
        }
    }
    Shortcut {
        sequences: ["Ctrl+Space"]
        enabled: page.recordingAction !== ""
        onActivated: {
            page.setHotkey(page.recordingAction, "Ctrl+Space", true)
            page.recordingAction = ""
        }
    }
    Shortcut {
        sequences: ["Alt+Shift+Space"]
        enabled: page.recordingAction !== ""
        onActivated: {
            page.setHotkey(page.recordingAction, "Alt+Shift+Space", true)
            page.recordingAction = ""
        }
    }
    Shortcut {
        sequences: ["Ctrl+Alt+Space"]
        enabled: page.recordingAction !== ""
        onActivated: {
            page.setHotkey(page.recordingAction, "Ctrl+Alt+Space", true)
            page.recordingAction = ""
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
                            fill: page.hkConfig.enabled && page.activeCount > 0 ? page.kit.green : page.kit.inset
                            label: page.hkConfig.enabled ? (page.activeCount + " active") : "Off"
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
        subtitle: "Click any shortcut slot directly to record a new key combination (e.g. Alt+Shift+X for Clipboard+ or Alt+Shift+D for Dashboard). Press Esc to cancel."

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
                                    text: hkRow.recording ? "● Press keys… (Esc)" : "Click to set shortcut"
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
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Quick:"
                            font: page.kit.smallFont
                            color: page.kit.onFill
                        }
                        Repeater {
                            model: ["Alt+Space", "Ctrl+Space", "Alt+Shift+Space", "Win+Space"]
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
}
