pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import "../BrutKit"
import "../BrutSkin"
import "../Clipboard"
import "Model.js" as Model

// Dedicated Clipboard & Clipboard+ Workspace settings page:
// - History limits, retention duration, max text/image sizes & auto-capture
// - Clipboard+ overlay backdrop/blur, opacity, cover-bars, max dimensions & click-outside auto-close
Column {
    id: page

    required property var win
    required property Look kit

    readonly property var cfg: Model.clipboardSettings(win.draft)

    spacing: 16

    function ensureClip() {
        const cur = Model.clipboardSettings(win.draft)
        win.draft.clipboard = Object.assign({}, cur)
        return win.draft.clipboard
    }

    function setClip(key, val) {
        const c = ensureClip()
        c[key] = val
        ClipboardStore.applyConfig(Model.clipboardSettings(win.draft))
        win.refresh()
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
            Accessible.name: tr.title
            activeFocusOnTab: true
            Keys.onSpacePressed: clicked()
            onClicked: tr.toggled(!tr.checked)
        }
    }

    // ==================== 1. HISTORY & RETENTION ====================
    CardBox {
        heading: "Clipboard History & Limits"
        subtitle: "Control how many items are stored, how long unpinned entries remain, and size limits for text and images."

        // Live status strip
        Rectangle {
            width: parent.width; height: 50; radius: 10
            color: page.kit.inset; border.width: 2; border.color: page.kit.ink
            Row {
                x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                Tag {
                    look: page.kit; fill: page.kit.sky
                    label: ClipboardStore.count + " / " + page.cfg.maxItems + " stored"
                }
                Tag {
                    look: page.kit; fill: page.kit.yellow
                    label: ClipboardStore.pinnedCount + " pinned"
                }
            }
            Row {
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                spacing: 8
                Raised {
                    objectName: "clip-page-open-plus"
                    look: page.kit; height: 30
                    glyph: "\ue740"; label: "Open Clipboard+"
                    fill: page.kit.accent
                    onClicked: Shell.openClipboardPlus(Qt.application.screens[0]?.name ?? "")
                }
                Raised {
                    objectName: "clip-page-clear"
                    look: page.kit; height: 30
                    glyph: "\ue74d"; label: "Clear unpinned"
                    fill: page.kit.coral
                    enabled: ClipboardStore.entries.some(e => !e.pinned)
                    onClicked: page.win.askConfirm(
                        "Clear unpinned clipboard history?",
                        "Remove all unpinned clipboard items? Pinned items and sticky notes stay untouched.",
                        "Clear history",
                        () => ClipboardStore.clearUnpinned()
                    )
                }
            }
        }

        ToggleRow {
            objName: "clip-auto-capture"
            title: "Auto-capture Windows clipboard"
            desc: "Automatically records copied text, links, code, colors, images, and file drops in the background."
            checked: !!page.cfg.autoCapture
            onToggled: v => page.setClip("autoCapture", v)
        }

        ToggleRow {
            objName: "clip-paste-on-select"
            title: "Paste on click or Enter"
            desc: "Close Clipboard+ and paste into the previous window. Turn off to copy and stay open."
            checked: page.cfg.pasteOnSelect
            onToggled: v => page.setClip("pasteOnSelect", v)
        }

        Column {
            visible: page.cfg.pasteOnSelect
            width: parent.width; spacing: 8
            Row {
                width: parent.width; height: 34; spacing: 12
                Text {
                    width: 196
                    text: "Paste delay · " + page.cfg.pasteDelayMs + " ms"
                    font: page.kit.strongFont; color: page.kit.text
                    anchors.verticalCenter: parent.verticalCenter
                }
                BrutSlider {
                    objectName: "clip-paste-delay-slider"
                    width: parent.width - 210; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 0; to: 1000; stepSize: 25
                    value: page.cfg.pasteDelayMs
                    Accessible.name: "Paste delay in milliseconds"
                    onMoved: page.setClip("pasteDelayMs", Math.round(value))
                }
            }
            Row {
                spacing: 6
                Text { text: "Quick:"; font: page.kit.smallFont; color: page.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                Repeater {
                    model: [0, 25, 50, 100, 200, 350, 500]
                    delegate: Raised {
                        required property int modelData
                        look: page.kit; height: 26
                        label: modelData + " ms"
                        fill: page.cfg.pasteDelayMs === modelData ? page.kit.yellow : page.kit.face
                        onClicked: page.setClip("pasteDelayMs", modelData)
                    }
                }
            }
        }

        // Max stored entries
        Column {
            width: parent.width; spacing: 8
            Row {
                width: parent.width; height: 34; spacing: 12
                Text { width: 196; text: "Max stored entries · " + page.cfg.maxItems; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    objectName: "clip-max-items-slider"
                    width: parent.width - 210; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 10; to: 500; stepSize: 5
                    value: page.cfg.maxItems
                    onMoved: page.setClip("maxItems", Math.round(value))
                }
            }
            Row {
                spacing: 6
                Text { text: "Quick:"; font: page.kit.smallFont; color: page.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                Repeater {
                    model: [25, 50, 100, 200, 500]
                    delegate: Raised {
                        required property int modelData
                        objectName: "clip-max-items-" + modelData
                        look: page.kit; height: 26
                        label: String(modelData)
                        fill: page.cfg.maxItems === modelData ? page.kit.yellow : page.kit.paper
                        onClicked: page.setClip("maxItems", modelData)
                    }
                }
            }
        }

        // Retention duration (days)
        Column {
            width: parent.width; spacing: 8
            Text {
                text: "Retention duration · " + (page.cfg.maxAgeDays === 0 ? "Keep forever" : ("Expire unpinned after " + page.cfg.maxAgeDays + (page.cfg.maxAgeDays === 1 ? " day" : " days")))
                font: page.kit.strongFont; color: page.kit.text
            }
            Flow {
                width: parent.width; spacing: 6
                Repeater {
                    model: [
                        { d: 0, label: "Forever" },
                        { d: 1, label: "1 day" },
                        { d: 3, label: "3 days" },
                        { d: 7, label: "7 days" },
                        { d: 14, label: "14 days" },
                        { d: 30, label: "30 days" },
                        { d: 90, label: "90 days" }
                    ]
                    delegate: Raised {
                        required property var modelData
                        objectName: "clip-age-" + modelData.d
                        look: page.kit; height: 28
                        label: modelData.label
                        fill: page.cfg.maxAgeDays === modelData.d ? page.kit.yellow : page.kit.paper
                        onClicked: page.setClip("maxAgeDays", modelData.d)
                    }
                }
            }
        }

        // Max text size (KB)
        Row {
            width: parent.width; height: 34; spacing: 12
            Text { width: 196; text: "Max text size · " + page.cfg.maxTextKb + " KB"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
            BrutSlider {
                objectName: "clip-max-text-slider"
                width: parent.width - 210; anchors.verticalCenter: parent.verticalCenter
                look: page.kit; from: 16; to: 1024; stepSize: 16
                value: Math.min(1024, page.cfg.maxTextKb)
                onMoved: page.setClip("maxTextKb", Math.round(value))
            }
        }

        // Max image size (MB)
        Row {
            width: parent.width; height: 34; spacing: 12
            Text { width: 196; text: "Max image size · " + page.cfg.maxImageMb + " MB"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
            BrutSlider {
                objectName: "clip-max-image-slider"
                width: parent.width - 210; anchors.verticalCenter: parent.verticalCenter
                look: page.kit; from: 1; to: 50; stepSize: 1
                value: page.cfg.maxImageMb
                onMoved: page.setClip("maxImageMb", Math.round(value))
            }
        }
    }

    // ==================== 2. CLIPBOARD+ BACKDROP & OVERLAY APPEARANCE ====================
    CardBox {
        heading: "Clipboard+ Backdrop & Blur"
        subtitle: "Configure native Windows DWM backdrop blur, scrim transparency, and card surface opacity for Clipboard+."

        Column {
            width: parent.width; spacing: 8
            Text { text: "Window backdrop material"; font: page.kit.strongFont; color: page.kit.text }
            Flow {
                width: parent.width; spacing: 8
                Repeater {
                    model: Model.backdropModes
                    delegate: Raised {
                        required property var modelData
                        objectName: "clip-backdrop-" + modelData.id
                        look: page.kit; height: 32
                        label: modelData.name
                        fill: page.cfg.backdrop === modelData.id ? page.kit.yellow : page.kit.paper
                        onClicked: page.setClip("backdrop", modelData.id)
                    }
                }
            }
        }

        Row {
            width: parent.width; height: 34; spacing: 12
            Text { width: 210; text: "Backdrop scrim opacity · " + page.cfg.scrimOpacity + "%"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
            BrutSlider {
                objectName: "clip-scrim-opacity"
                width: parent.width - 224; anchors.verticalCenter: parent.verticalCenter
                look: page.kit; from: 0; to: 95; stepSize: 5
                value: page.cfg.scrimOpacity
                onMoved: page.setClip("scrimOpacity", Math.round(value))
            }
        }

        Row {
            width: parent.width; height: 34; spacing: 12
            Text { width: 210; text: "Panel card opacity · " + page.cfg.panelOpacity + "%"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
            BrutSlider {
                objectName: "clip-panel-opacity"
                width: parent.width - 224; anchors.verticalCenter: parent.verticalCenter
                look: page.kit; from: 50; to: 100; stepSize: 5
                value: page.cfg.panelOpacity
                onMoved: page.setClip("panelOpacity", Math.round(value))
            }
        }
    }

    // ==================== 3. CLIPBOARD+ WINDOW LAYOUT & BEHAVIOR ====================
    CardBox {
        heading: "Clipboard+ Size, Layering & Behavior"
        subtitle: "Show Clipboard+ full-bleed over your bars, optionally cap its max dimensions, or auto-close when clicking empty canvas space."

        ToggleRow {
            objName: "clip-cover-bars"
            title: "Show Clipboard+ on top of bars"
            desc: "Uses the full monitor bounds instead of shrinking inward around bars and docks."
            checked: !!page.cfg.coverBars
            onToggled: v => page.setClip("coverBars", v)
        }

        ToggleRow {
            objName: "clip-click-outside"
            title: "Click empty space to auto-close"
            desc: "Clicking empty canvas or backdrop space around notes & panels immediately dismisses Clipboard+."
            checked: !!page.cfg.clickOutsideToClose
            onToggled: v => page.setClip("clickOutsideToClose", v)
        }

        Rectangle { width: parent.width; height: 2; color: page.kit.ink; opacity: 0.18 }

        // Max width (0 = full monitor)
        Row {
            width: parent.width; height: 34; spacing: 10
            Text {
                width: 210
                text: "Max width · " + (page.cfg.maxWidth > 0 ? (page.cfg.maxWidth + " px") : "Full screen")
                font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter
            }
            BrutSlider {
                objectName: "clip-max-width"
                width: parent.width - 306; anchors.verticalCenter: parent.verticalCenter
                look: page.kit; from: 760; to: 2560; stepSize: 40
                value: page.cfg.maxWidth > 0 ? page.cfg.maxWidth : 1920
                onMoved: page.setClip("maxWidth", Math.round(value))
            }
            Raised {
                objectName: "clip-max-width-auto"
                look: page.kit; height: 28; width: 76
                label: "Full"
                fill: page.cfg.maxWidth === 0 ? page.kit.yellow : page.kit.paper
                onClicked: page.setClip("maxWidth", 0)
            }
        }

        // Max height (0 = full monitor)
        Row {
            width: parent.width; height: 34; spacing: 10
            Text {
                width: 210
                text: "Max height · " + (page.cfg.maxHeight > 0 ? (page.cfg.maxHeight + " px") : "Full screen")
                font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter
            }
            BrutSlider {
                objectName: "clip-max-height"
                width: parent.width - 306; anchors.verticalCenter: parent.verticalCenter
                look: page.kit; from: 520; to: 1440; stepSize: 20
                value: page.cfg.maxHeight > 0 ? page.cfg.maxHeight : 1080
                onMoved: page.setClip("maxHeight", Math.round(value))
            }
            Raised {
                objectName: "clip-max-height-auto"
                look: page.kit; height: 28; width: 76
                label: "Full"
                fill: page.cfg.maxHeight === 0 ? page.kit.yellow : page.kit.paper
                onClicked: page.setClip("maxHeight", 0)
            }
        }
    }

    // ==================== 4. KEYBOARD TAB NAVIGATION FLOW ====================
    CardBox {
        heading: "Keyboard navigation"
        subtitle: "Choose where focus starts. Reorder the list below to change the Tab sequence."
        Flow {
            width: parent.width
            spacing: 8
            Repeater {
                model: Model.clipboardTabZones
                delegate: Raised {
                    required property var modelData
                    look: page.kit
                    label: modelData.name
                    fill: page.cfg.initialFocus === modelData.id ? page.kit.yellow : page.kit.face
                    onClicked: page.setClip("initialFocus", modelData.id)
                }
            }
        }

        Column {
            width: parent.width; spacing: 8

            Repeater {
                model: page.cfg.tabOrder
                delegate: Rectangle {
                    id: tabRow
                    required property string modelData
                    required property int index
                    readonly property var meta: Model.clipboardTabZones.find(z => z.id === modelData) ?? { name: modelData, icon: "\ue721" }
                    width: parent.width
                    height: 44; radius: 9
                    color: page.kit.inset
                    border.width: 2; border.color: page.kit.ink

                    Row {
                        x: 12; anchors.verticalCenter: parent.verticalCenter
                        spacing: 10
                        Rectangle {
                            width: 24; height: 24; radius: 6
                            color: page.kit.yellow; border.width: 1.5; border.color: page.kit.ink
                            Text {
                                anchors.centerIn: parent
                                text: String(tabRow.index + 1)
                                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                                color: page.kit.onFill
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: tabRow.meta.icon
                            font.family: page.kit.iconFont.family; font.pixelSize: 14
                            color: page.kit.text
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: tabRow.meta.name
                            font: page.kit.strongFont; color: page.kit.text
                        }
                    }

                    Row {
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        Raised {
                            objectName: "clip-tab-up-" + tabRow.index
                            look: page.kit; width: 32; height: 28
                            label: "↑"
                            enabled: tabRow.index > 0
                            onClicked: {
                                const ord = page.cfg.tabOrder.slice()
                                const tmp = ord[tabRow.index - 1]
                                ord[tabRow.index - 1] = ord[tabRow.index]
                                ord[tabRow.index] = tmp
                                page.setClip("tabOrder", ord)
                            }
                        }
                        Raised {
                            objectName: "clip-tab-down-" + tabRow.index
                            look: page.kit; width: 32; height: 28
                            label: "↓"
                            enabled: tabRow.index < page.cfg.tabOrder.length - 1
                            onClicked: {
                                const ord = page.cfg.tabOrder.slice()
                                const tmp = ord[tabRow.index + 1]
                                ord[tabRow.index + 1] = ord[tabRow.index]
                                ord[tabRow.index] = tmp
                                page.setClip("tabOrder", ord)
                            }
                        }
                    }
                }
            }

            Row {
                width: parent.width; spacing: 8
                Text {
                    width: parent.width - 134
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Arrow keys navigate cards inside History & Pinned; Enter copies; P pins; Del removes."
                    font: page.kit.smallFont; color: page.kit.secondary
                    elide: Text.ElideRight
                }
                Raised {
                    objectName: "clip-tab-reset"
                    look: page.kit; height: 28; width: 124
                    label: "Reset order"
                    fill: page.kit.paper
                    onClicked: page.setClip("tabOrder", Model.clipboardTabZoneIds.slice())
                }
            }
        }
    }
}
