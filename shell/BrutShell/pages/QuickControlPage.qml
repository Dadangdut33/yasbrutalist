pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../components"
import ".."
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

// Dedicated Quick Control settings page in Shell Settings.
// Controls overlay backdrop/dismissal, width, visible sections, app mixer height,
// and the customizable Quick Actions tile grid.
Column {
    id: page
    objectName: "quick-control-page"

    required property var win
    required property Look kit

    readonly property var cfg: Model.quickControlSettings(win.draft)
    readonly property var resolvedActions: Model.quickControlResolvedActions(win.draft)
    readonly property var panelTiles: Model.tileOrder(win.draft)
    readonly property var availableActions: Model.quickControlActions.concat(Model.customControls(win.draft)
        .map(s => ({ id: s.id, glyph: s.icon || "\ue8a7", title: s.name }))).filter(a => !cfg.actions.includes(a.id))
    readonly property var hk: Model.hotkeySettings(win.draft)
    readonly property var qcHotkey: hk.items?.quickDeck ?? ({ enabled: false, keys: "Alt+Shift+Q" })

    spacing: 16

    function updateQuickControl(patch) {
        const next = Object.assign({}, Model.quickControlSettings(win.draft), patch)
        win.draft.quickControl = next
        win.refresh()
    }

    function toggleAction(id) {
        const list = cfg.actions.slice()
        const idx = list.indexOf(id)
        let shortcuts = cfg.shortcuts.slice()
        if (idx >= 0) {
            if (list.length <= 1) return
            list.splice(idx, 1)
            shortcuts = shortcuts.filter(s => list.includes(s.id) || s.id.startsWith("launch:"))
        } else {
            list.push(id)
        }
        updateQuickControl({ actions: list, shortcuts: shortcuts })
    }

    function moveAction(idx, delta) {
        const nextIdx = idx + delta
        if (nextIdx < 0 || nextIdx >= cfg.actions.length) return
        const list = cfg.actions.slice()
        const moved = list.splice(idx, 1)[0]
        list.splice(nextIdx, 0, moved)
        updateQuickControl({ actions: list })
    }

    DashboardShortcutEditor {
        id: shortcutEditor
        kit: page.kit
        headingPrefix: "Quick Control action"
        onSaved: entry => {
            const cur = Model.quickControlSettings(page.win.draft)
            const list = cur.actions.slice()
            const creating = !list.includes(entry.id)
            if (creating) list.push(entry.id)
            const edits = cur.shortcuts.filter(s => s.id !== entry.id)
            if (entry.command || entry.image || entry.icon) edits.push(entry)
            page.updateQuickControl({ actions: list, shortcuts: edits })
        }
    }

    component CardBox: Rectangle {
        id: box
        default property alias content: inner.data
        property string heading: ""
        property string badge: ""
        property color badgeFill: page.kit.purple
        width: page.width
        implicitHeight: inner.implicitHeight + 36
        color: page.kit.face
        border.width: 2
        border.color: page.kit.ink
        radius: 14
        Column {
            id: inner
            x: 20; y: 16
            width: parent.width - 40
            spacing: 12
            Item {
                visible: box.heading !== ""
                width: parent.width; height: 28
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: box.heading
                    font: page.kit.titleFont
                    color: page.kit.text
                }
                Tag {
                    visible: box.badge !== ""
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    look: page.kit
                    fill: box.badgeFill
                    label: box.badge
                }
            }
        }
    }

    // 1. OVERVIEW & QUICK LAUNCH BAR
    CardBox {
        heading: "Quick Control"
        badge: page.qcHotkey.enabled ? ("Hotkey: " + page.qcHotkey.keys) : "Hotkey off"
        badgeFill: page.qcHotkey.enabled ? page.kit.green : page.kit.yellow

        Text {
            width: parent.width; wrapMode: Text.WordWrap
            text: "Customize the keyboard shortcut overlay. Screenshot settings and shared commands are on the Bar panel tab."
            font: page.kit.smallFont; color: page.kit.secondary
        }

        Flow {
            width: parent.width; spacing: 10
            Raised {
                objectName: "qc-test-open"
                look: page.kit; height: 36
                glyph: "\ue9e9"
                label: "Open Quick Control"
                fill: page.kit.yellow
                onClicked: Shell.openQuickDeck(Qt.application.screens[0]?.name ?? "")
            }
            Raised {
                objectName: "qc-goto-hotkeys"
                look: page.kit; height: 36
                glyph: "\ue765"
                label: "Configure hotkey →"
                fill: page.kit.paper
                onClicked: page.win.page = 9
            }
            Raised {
                objectName: "qc-reset-defaults"
                look: page.kit; height: 36
                label: "Reset defaults"
                fill: page.kit.paper
                onClicked: {
                    const shared = Model.customControls(page.win.draft).filter(s => page.panelTiles.includes(s.id))
                    if (shared.length) page.win.draft.quickControl = { shortcuts: shared }
                    else delete page.win.draft.quickControl
                    page.win.refresh()
                }
            }
        }
    }

    // 2. OVERLAY & BACKDROP BEHAVIOR
    CardBox {
        heading: "Overlay & backdrop"
        badge: page.cfg.width + " px"
        badgeFill: page.kit.sky

        Grid {
            width: parent.width; columns: 2; columnSpacing: 12; rowSpacing: 10

            Rectangle {
                width: Math.floor((parent.width - 12) / 2); height: 58; radius: 10
                color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                Column {
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 74; spacing: 2
                    Text { text: "Dimmed backdrop"; font: page.kit.strongFont; color: page.kit.text }
                    Text { width: parent.width; elide: Text.ElideRight; text: "Launcher-style translucent backdrop"; font: page.kit.smallFont; color: page.kit.secondary }
                }
                BrutSwitch {
                    objectName: "qc-backdrop-scrim"
                    look: page.kit; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    checked: page.cfg.backdropScrim
                    onClicked: page.updateQuickControl({ backdropScrim: !checked })
                }
            }

            Rectangle {
                width: Math.floor((parent.width - 12) / 2); height: 58; radius: 10
                color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                Column {
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 74; spacing: 2
                    Text { text: "Click outside to close"; font: page.kit.strongFont; color: page.kit.text }
                    Text { width: parent.width; elide: Text.ElideRight; text: "Dismiss when clicking the backdrop"; font: page.kit.smallFont; color: page.kit.secondary }
                }
                BrutSwitch {
                    objectName: "qc-click-outside"
                    look: page.kit; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    checked: page.cfg.clickOutsideClose
                    onClicked: page.updateQuickControl({ clickOutsideClose: !checked })
                }
            }
        }

        Column {
            width: parent.width; spacing: 6
            Item {
                width: parent.width; height: 20
                Text { text: "Overlay width"; font: page.kit.strongFont; color: page.kit.text }
                Text { anchors.right: parent.right; text: page.cfg.width + " px"; font: page.kit.strongFont; color: page.kit.text }
            }
            BrutSlider {
                objectName: "qc-width-slider"
                look: page.kit; width: parent.width
                from: 380; to: 620; stepSize: 16
                value: page.cfg.width
                onMoved: page.updateQuickControl({ width: Math.round(value / 16) * 16 })
            }
        }
    }

    // 3. VISIBLE SECTIONS
    CardBox {
        heading: "Sections"
        badge: "Layout"
        badgeFill: page.kit.accent

        Grid {
            width: parent.width; columns: 2; columnSpacing: 12; rowSpacing: 10

            Repeater {
                model: [
                    { key: "showSliders", label: "System sliders", sub: "Master volume, mic & brightness" },
                    { key: "showMic", label: "Microphone slider", sub: "Input gain & mute toggle" },
                    { key: "showBrightness", label: "Brightness slider", sub: "Display brightness control" },
                    { key: "showMixer", label: "App volume mixer", sub: "Per-app audio volume & mute" },
                    { key: "showMedia", label: "Now Playing strip", sub: "Current track artwork & controls" },
                    { key: "showActions", label: "Quick Actions grid", sub: "One-tap toggles & shortcuts" }
                ]
                delegate: Rectangle {
                    id: secTile
                    required property var modelData
                    readonly property bool enabledVal: !!page.cfg[modelData.key]
                    width: Math.floor((parent.width - 12) / 2); height: 56; radius: 10
                    color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                    Column {
                        x: 12; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 74; spacing: 2
                        Text { text: secTile.modelData.label; font: page.kit.strongFont; color: page.kit.text }
                        Text { width: parent.width; elide: Text.ElideRight; text: secTile.modelData.sub; font: page.kit.smallFont; color: page.kit.secondary }
                    }
                    BrutSwitch {
                        objectName: "qc-section-" + secTile.modelData.key
                        look: page.kit; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        checked: secTile.enabledVal
                        onClicked: page.updateQuickControl({ [secTile.modelData.key]: !checked })
                    }
                }
            }
        }

        Column {
            visible: page.cfg.showSliders
            width: parent.width; spacing: 6
            Item {
                width: parent.width; height: 20
                Text { text: "Slider scroll step"; font: page.kit.strongFont; color: page.kit.text }
                Text { anchors.right: parent.right; text: page.cfg.scrollStep + "%"; font: page.kit.strongFont; color: page.kit.text }
            }
            BrutSlider {
                objectName: "qc-scroll-step-slider"
                look: page.kit; width: parent.width
                from: 1; to: 20; stepSize: 1
                value: page.cfg.scrollStep
                Accessible.name: "Quick Control slider scroll step"
                onMoved: page.updateQuickControl({ scrollStep: Math.round(value) })
            }
            Text {
                width: parent.width; wrapMode: Text.WordWrap
                text: "Amount changed per mouse-wheel tick on master volume, microphone, and brightness sliders."
                font: page.kit.smallFont; color: page.kit.secondary
            }
        }

        Column {
            visible: page.cfg.showMixer
            width: parent.width; spacing: 6
            Item {
                width: parent.width; height: 20
                Text { text: "App mixer list max height"; font: page.kit.strongFont; color: page.kit.text }
                Text { anchors.right: parent.right; text: page.cfg.mixerMaxHeight + " px"; font: page.kit.strongFont; color: page.kit.text }
            }
            BrutSlider {
                objectName: "qc-mixer-height-slider"
                look: page.kit; width: parent.width
                from: 140; to: 420; stepSize: 20
                value: page.cfg.mixerMaxHeight
                onMoved: page.updateQuickControl({ mixerMaxHeight: Math.round(value / 20) * 20 })
            }
        }
    }

    // 4. QUICK ACTIONS GRID CUSTOMIZER (WITH CUSTOM ICONS & CUSTOM LAUNCH ENTRIES)
    CardBox {
        visible: page.cfg.showActions
        heading: "Quick Actions tiles"
        badge: page.resolvedActions.length + " active"
        badgeFill: page.kit.green

        Item {
            width: parent.width; height: Math.max(34, hintRowTxt.implicitHeight)
            Text {
                id: hintRowTxt
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(120, parent.width - addCustomBtn.width - 12)
                wrapMode: Text.WordWrap
                text: "Custom entries can also be added to the Control Center grid."
                font: page.kit.smallFont; color: page.kit.secondary
            }
            Raised {
                id: addCustomBtn
                objectName: "qc-new-custom"
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                look: page.kit; height: 32; fill: page.kit.green
                label: "+ Custom entry"
                onClicked: shortcutEditor.edit(null)
            }
        }

        Column {
            width: parent.width; spacing: 8
            Repeater {
                model: page.resolvedActions
                delegate: Rectangle {
                    id: actRow
                    required property var modelData
                    required property int index
                    width: parent.width
                    height: 52; radius: 10
                    color: page.kit.inset; border.width: 2; border.color: page.kit.ink

                    Row {
                        x: 10; anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(80, parent.width - actControls.width - 24)
                        spacing: 10

                        Raised {
                            objectName: "qc-action-edit-" + actRow.modelData.id
                            look: page.kit; width: 84; height: 32
                            image: actRow.modelData.image
                            glyph: image ? "" : actRow.modelData.icon
                            label: actRow.modelData.command ? "Edit" : "Icon"
                            fill: actRow.modelData.command ? page.kit.sky : page.kit.yellow
                            Accessible.name: "Edit " + actRow.modelData.name
                            onClicked: shortcutEditor.edit({
                                id: actRow.modelData.id,
                                name: actRow.modelData.name,
                                command: actRow.modelData.command,
                                defaultIcon: actRow.modelData.defaultIcon,
                                icon: actRow.modelData.icon === actRow.modelData.defaultIcon ? "" : actRow.modelData.icon,
                                image: actRow.modelData.rawImage
                            })
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(60, parent.width - 96)
                            spacing: 1
                            Text {
                                width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                                text: actRow.modelData.name
                                font: page.kit.strongFont; color: page.kit.text
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                                text: actRow.modelData.desc
                                font: page.kit.smallFont; color: page.kit.secondary
                            }
                        }
                    }

                    Row {
                        id: actControls
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        spacing: 4
                        Raised {
                            look: page.kit; width: 30; height: 30; label: "↑"
                            Accessible.name: "Move up"
                            enabled: actRow.index > 0
                            onClicked: page.moveAction(actRow.index, -1)
                        }
                        Raised {
                            look: page.kit; width: 30; height: 30; label: "↓"
                            Accessible.name: "Move down"
                            enabled: actRow.index < page.resolvedActions.length - 1
                            onClicked: page.moveAction(actRow.index, 1)
                        }
                        Raised {
                            objectName: "qc-action-remove-" + actRow.modelData.id
                            look: page.kit; width: 30; height: 30; label: "×"
                            fill: page.kit.coral
                            Accessible.name: "Remove " + actRow.modelData.name
                            enabled: page.resolvedActions.length > 1
                            onClicked: page.toggleAction(actRow.modelData.id)
                        }
                    }
                }
            }
        }

        Column {
            visible: page.availableActions.length > 0
            width: parent.width; spacing: 8
            Text { text: "Available actions"; font: page.kit.strongFont; color: page.kit.text }
            Flow {
                width: parent.width; spacing: 8
                Repeater {
                    model: page.availableActions
                    delegate: Raised {
                        required property var modelData
                        objectName: "qc-action-add-" + modelData.id
                        look: page.kit; height: 32
                        glyph: modelData.glyph
                        label: "+ " + modelData.title
                        fill: page.kit.paper
                        onClicked: page.toggleAction(modelData.id)
                    }
                }
            }
        }
    }
}
