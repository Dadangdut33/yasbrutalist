pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import QtQuick.Layouts
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

// Revamped neo-brutalist Wallpapers settings page:
// - Compact live status banner with Next Wallpaper & Chooser actions
// - Clean 3-tab structure (Schedule & Folder · Transitions · Monitors)
// - Uniform aligned grids and clear visual hierarchy for effortless readability
Column {
    id: page

    required property var win
    required property Look kit

    property int subTab: 0 // 0 = Schedule & Folder, 1 = Transitions, 2 = Monitors
    readonly property var wpConfig: Model.wallpaperSettings(win.draft)
    readonly property var monitors: {
        const names = []
        const screens = Qt.application.screens
        for (let i = 0; i < screens.length; ++i) {
            names.push({
                index: i,
                name: screens[i].name,
                size: screens[i].width + "×" + screens[i].height,
                connected: true
            })
        }
        for (const savedName of Object.keys(wpConfig.monitors)) {
            if (!names.some(n => n.name === savedName))
                names.push({ index: -1, name: savedName, size: "Disconnected", connected: false })
        }
        return names
    }
    readonly property int customMonitorCount: monitors.filter(m => !!wpConfig.monitors[m.name]?.custom).length
    readonly property string sharedFolderLabel: {
        const f = String(wpConfig.shared.folder || "").trim()
        if (!f) return "Pictures (default)"
        const parts = f.replace(/[\\/]+$/, "").split(/[\\/]/)
        return parts[parts.length - 1] || f
    }
    readonly property string sharedTransitionLabel: {
        const tr = wpConfig.shared.transition ?? "random"
        if (tr === "random") return "Random (" + (wpConfig.shared.randomPool?.length ?? Model.allTransitionIds.length) + "/" + Model.allTransitionIds.length + ")"
        const meta = Model.wallpaperTransitionChoices.find(t => t.id === tr)
        return meta ? meta.name : "None"
    }

    spacing: 16

    function ensureWallpaper() {
        if (!win.draft.wallpaper) win.draft.wallpaper = Model.wallpaperSettings(win.draft)
        if (!win.draft.wallpaper.shared) win.draft.wallpaper.shared = Model.defaultWallpaperProfile()
        if (!win.draft.wallpaper.monitors) win.draft.wallpaper.monitors = {}
        return win.draft.wallpaper
    }

    function updateShared(patch) {
        const w = ensureWallpaper()
        w.shared = Object.assign({}, w.shared, patch)
        win.refresh()
    }

    function updateWallpaperRoot(patch) {
        const w = ensureWallpaper()
        Object.assign(w, patch)
        win.refresh()
    }

    function updateMonitor(screenName, patch) {
        const w = ensureWallpaper()
        const base = w.monitors[screenName] ?? Object.assign({ custom: false }, Model.copy(w.shared))
        w.monitors[screenName] = Object.assign({}, base, patch)
        win.refresh()
    }

    function setAllCustom(isCustom) {
        const w = ensureWallpaper()
        for (const m of monitors) {
            const base = w.monitors[m.name] ?? Object.assign({ custom: false }, Model.copy(w.shared))
            w.monitors[m.name] = Object.assign({}, base, { custom: isCustom })
        }
        win.refresh()
    }

    function togglePoolItem(currentPool, trId) {
        const list = Array.isArray(currentPool) ? currentPool.slice() : Model.allTransitionIds.slice()
        const idx = list.indexOf(trId)
        if (idx >= 0) {
            if (list.length <= 1) return list
            list.splice(idx, 1)
        } else {
            list.push(trId)
        }
        return list
    }

    function formatInterval(mins) {
        const m = Number(mins) || 15
        if (m >= 60 && m % 60 === 0) return (m / 60) + (m === 60 ? " hr" : " hrs")
        return m + " min"
    }

    property string dialogTargetMonitor: ""
    FolderDialog {
        id: folderPicker
        title: "Choose wallpaper folder"
        onAccepted: {
            const folder = decodeURIComponent(selectedFolder.toString().replace("file:///", "")).replace(/\//g, "\\")
            if (page.dialogTargetMonitor === "__shared__") page.updateShared({ folder: folder })
            else if (page.dialogTargetMonitor) page.updateMonitor(page.dialogTargetMonitor, { folder: folder })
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
                width: parent.width
                spacing: 3
                Text { text: box.heading; font: page.kit.titleFont; color: page.kit.text }
                Text {
                    visible: box.subtitle !== ""
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: box.subtitle
                    font: page.kit.smallFont
                    color: page.kit.secondary
                }
            }
        }
    }

    component SectionLabel: Text {
        font.family: "Segoe UI"
        font.pixelSize: 10
        font.weight: Font.Black
        font.letterSpacing: 0.8
        color: page.kit.secondary
    }

    component SettingRow: Rectangle {
        id: sr
        property string title: ""
        property string detail: ""
        property bool checked: false
        property bool switchEnabled: true
        property string switchObjectName: ""
        signal toggled()
        width: parent.width
        height: Math.max(54, srCol.implicitHeight + 20)
        radius: 10
        color: page.kit.inset
        border.width: 2
        border.color: page.kit.ink
        opacity: switchEnabled ? 1 : 0.55

        Column {
            id: srCol
            x: 14
            width: parent.width - 82
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: sr.title
                font: page.kit.strongFont
                color: page.kit.text
            }
            Text {
                visible: sr.detail !== ""
                width: parent.width
                wrapMode: Text.WordWrap
                text: sr.detail
                font: page.kit.smallFont
                color: page.kit.secondary
            }
        }
        BrutSwitch {
            objectName: sr.switchObjectName
            look: page.kit
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            enabled: sr.switchEnabled
            activeFocusOnTab: true
            Accessible.name: sr.title
            checked: sr.checked
            Keys.onSpacePressed: if (enabled) sr.toggled()
            onClicked: sr.toggled()
        }
    }

    // Compact per-monitor custom profile editor used inside expanded Monitor cards
    component CompactMonitorEditor: Column {
        id: ed
        required property var profile
        required property string scopeKey
        required property string monitorTarget
        signal patch(var changes)
        signal triggerNow()

        width: parent.width
        spacing: 12

        // Row 1: Auto-change toggle + Change now
        RowLayout {
            width: parent.width
            spacing: 12

            BrutSwitch {
                objectName: "wp-enable-" + ed.scopeKey
                look: page.kit
                checked: !!ed.profile.enabled
                Accessible.name: "Enable auto-change for this monitor"
                onClicked: ed.patch({ enabled: !checked })
            }
            Column {
                Layout.fillWidth: true
                spacing: 1
                Text { text: "Auto-change on this display"; font: page.kit.strongFont; color: page.kit.text }
                Text {
                    text: ed.profile.enabled ? ("Every " + page.formatInterval(ed.profile.interval)) : "Manual only"
                    font: page.kit.smallFont; color: page.kit.secondary
                }
            }
            Raised {
                objectName: "wp-now-" + ed.scopeKey
                look: page.kit; height: 32
                glyph: "\ue895"; label: "Change now"
                fill: page.kit.green
                onClicked: ed.triggerNow()
            }
        }

        // Row 2: Folder
        Column {
            width: parent.width; spacing: 6
            SectionLabel { text: "FOLDER" }
            RowLayout {
                width: parent.width; spacing: 8
                BrutField {
                    objectName: "wp-folder-" + ed.scopeKey
                    Layout.fillWidth: true
                    look: page.kit
                    placeholderText: "Default: Pictures folder"
                    text: ed.profile.folder ?? ""
                    onTextEdited: ed.patch({ folder: text })
                }
                Raised {
                    look: page.kit; Layout.preferredWidth: 88; height: 34
                    label: "Browse…"
                    fill: page.kit.accent
                    onClicked: {
                        page.dialogTargetMonitor = ed.monitorTarget
                        folderPicker.open()
                    }
                }
                Raised {
                    visible: !!(ed.profile.folder)
                    look: page.kit; Layout.preferredWidth: 58; height: 34
                    label: "Clear"
                    fill: page.kit.face
                    onClicked: ed.patch({ folder: "" })
                }
            }
        }

        // Row 3: Interval presets
        Column {
            width: parent.width; spacing: 6
            RowLayout {
                width: parent.width
                SectionLabel { text: "INTERVAL" }
                Item { Layout.fillWidth: true }
                Tag { look: page.kit; fill: page.kit.yellow; label: page.formatInterval(ed.profile.interval) }
            }
            Flow {
                width: parent.width; spacing: 6
                Repeater {
                    model: Model.intervalPresets
                    delegate: Raised {
                        required property int modelData
                        objectName: "wp-int-" + ed.scopeKey + "-" + modelData
                        look: page.kit; height: 28
                        label: modelData >= 60 ? (modelData / 60) + " h" : modelData + " min"
                        fill: (ed.profile.interval ?? 15) === modelData ? page.kit.yellow : page.kit.face
                        onClicked: ed.patch({ interval: modelData })
                    }
                }
            }
        }

        // Row 4: Transition & Duration side by side
        RowLayout {
            width: parent.width; spacing: 12
            Column {
                Layout.fillWidth: true; spacing: 6
                SectionLabel { text: "TRANSITION" }
                BrutCombo {
                    objectName: "wp-tr-combo-" + ed.scopeKey
                    look: page.kit
                    width: parent.width; height: 34
                    model: Model.wallpaperTransitionChoices.map(t => t.name)
                    currentIndex: Math.max(0, Model.wallpaperTransitionChoices.findIndex(t => t.id === (ed.profile.transition ?? "random")))
                    onActivated: idx => ed.patch({ transition: Model.wallpaperTransitionChoices[idx].id })
                }
            }
            Column {
                visible: ed.profile.transition !== ""
                Layout.preferredWidth: 168; spacing: 6
                SectionLabel { text: "DURATION (MS)" }
                BrutField {
                    look: page.kit; width: parent.width
                    text: String(ed.profile.duration ?? 800)
                    validator: IntValidator { bottom: 0; top: 3000 }
                    onTextEdited: if (acceptableInput) ed.patch({ duration: Number(text) })
                    onEditingFinished: text = Qt.binding(() => String(ed.profile.duration ?? 800))
                }
            }
        }
    }

    // ==================== TOP STATUS HERO BANNER ====================
    CardBox {
        RowLayout {
            width: parent.width
            spacing: 14

            Rectangle {
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                radius: 10
                color: page.wpConfig.shared.enabled ? page.kit.green : page.kit.inset
                border.width: 2; border.color: page.kit.ink
                Text {
                    anchors.centerIn: parent
                    text: "\ue91b"
                    font.family: page.kit.iconFont.family
                    font.pixelSize: 20
                    color: Skin.readable(parent.color, page.kit.onFill)
                }
            }

            Column {
                Layout.fillWidth: true
                spacing: 5

                Row {
                    spacing: 8
                    Text {
                        text: page.wpConfig.shared.enabled ? "Wallpaper rotation active" : "Manual wallpaper mode"
                        font: page.kit.titleFont
                        color: page.kit.text
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Tag {
                        anchors.verticalCenter: parent.verticalCenter
                        look: page.kit
                        fill: page.wpConfig.shared.enabled ? page.kit.green : page.kit.inset
                        label: page.wpConfig.shared.enabled ? page.formatInterval(page.wpConfig.shared.interval) : "Paused"
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 8
                    Tag {
                        look: page.kit
                        fill: page.wpConfig.engine === "shell" ? page.kit.teal : page.kit.yellow
                        label: page.wpConfig.engine === "shell" ? "Shell Layer" : "Windows Native"
                    }
                    Tag { look: page.kit; fill: page.kit.inset; label: "Folder: " + page.sharedFolderLabel }
                    Tag { look: page.kit; fill: page.kit.inset; label: "Effect: " + page.sharedTransitionLabel }
                    Tag {
                        look: page.kit; fill: page.kit.inset
                        label: page.monitors.length + (page.monitors.length === 1 ? " display" : " displays")
                            + (page.customMonitorCount > 0 ? (" · " + page.customMonitorCount + " custom") : " · Shared")
                    }
                }
            }

            Row {
                spacing: 8
                Raised {
                    objectName: "wp-now-shared"
                    look: page.kit; height: 36
                    glyph: "\ue895"; label: "Next now"
                    fill: page.kit.green
                    onClicked: Shell.wallpapers.nextShared(page.wpConfig.shared)
                }
                Raised {
                    objectName: "wp-open-chooser"
                    look: page.kit; height: 36
                    glyph: "\ue91b"; label: "Chooser"
                    fill: page.kit.yellow
                    onClicked: Shell.openWallpaperPicker("", "")
                }
            }
        }

        Text {
            visible: Shell.wallpapers.status !== ""
            width: parent.width
            text: Shell.wallpapers.status
            font: page.kit.smallFont
            color: page.kit.secondary
        }
    }

    // ==================== 3-TAB SUB-NAVIGATION ====================
    Row {
        width: parent.width
        spacing: 10
        Raised {
            objectName: "wp-tab-general"
            look: page.kit; height: 38
            glyph: "\ue8b7"; label: "Schedule & Folder"
            fill: page.subTab === 0 ? page.kit.yellow : page.kit.face
            onClicked: page.subTab = 0
        }
        Raised {
            objectName: "wp-tab-transitions"
            look: page.kit; height: 38
            glyph: "\ue945"; label: "Transitions"
            fill: page.subTab === 1 ? page.kit.yellow : page.kit.face
            onClicked: page.subTab = 1
        }
        Raised {
            objectName: "wp-tab-monitors"
            look: page.kit; height: 38
            glyph: "\ue7f4"; label: "Monitors (" + page.monitors.length + ")"
            fill: page.subTab === 2 ? page.kit.yellow : page.kit.face
            onClicked: page.subTab = 2
        }
    }

    // ==================== TAB 0: SCHEDULE & FOLDER ====================
    Column {
        visible: page.subTab === 0
        width: parent.width
        spacing: 16

        CardBox {
            heading: "Wallpaper Engine"
            subtitle: "Choose how wallpapers are rendered and transitioned across your displays."

            RowLayout {
                width: parent.width
                spacing: 12

                Repeater {
                    model: Model.wallpaperEngines
                    delegate: Item {
                        id: wpEngWrap
                        required property var modelData
                        readonly property bool selected: page.wpConfig.engine === modelData.id
                        readonly property bool isShell: modelData.id === "shell"
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        implicitHeight: wpEngInner.implicitHeight + 30

                        // Crisp offset neo-brutalist shadow on the active engine card
                        Rectangle {
                            visible: wpEngWrap.selected
                            x: 4; y: 4
                            width: parent.width - 4
                            height: parent.height - 4
                            radius: 12
                            color: page.kit.ink
                        }

                        AbstractButton {
                            id: wpEngCard
                            objectName: "wp-engine-" + wpEngWrap.modelData.id
                            x: 0; y: 0
                            width: parent.width - (wpEngWrap.selected ? 4 : 0)
                            height: parent.height - (wpEngWrap.selected ? 4 : 0)
                            padding: 0
                            activeFocusOnTab: true
                            Accessible.name: wpEngWrap.modelData.name + ", " + wpEngWrap.modelData.tag
                            Keys.onSpacePressed: clicked()
                            onClicked: page.updateWallpaperRoot({ engine: wpEngWrap.modelData.id })

                            background: Rectangle {
                                radius: 12
                                color: wpEngWrap.selected ? page.kit.paper : (wpEngCard.hovered ? page.kit.highlight : page.kit.inset)
                                border.width: wpEngWrap.selected || wpEngCard.visualFocus ? 3 : 2
                                border.color: wpEngCard.visualFocus ? page.kit.accent : page.kit.ink
                            }

                            contentItem: Column {
                                id: wpEngInner
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                                spacing: 10

                                // Header: icon badge + title + Active/tag pill
                                RowLayout {
                                    width: parent.width
                                    spacing: 10

                                    Rectangle {
                                        Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 8
                                        color: wpEngWrap.isShell ? page.kit.teal : page.kit.yellow
                                        border.width: 2; border.color: page.kit.ink
                                        Text {
                                            anchors.centerIn: parent
                                            text: wpEngWrap.modelData.icon || "\ue91b"
                                            font.family: page.kit.iconFont.family; font.pixelSize: 16
                                            color: Skin.readable(parent.color, page.kit.onFill)
                                        }
                                    }

                                    Column {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text {
                                            width: parent.width; elide: Text.ElideRight
                                            text: wpEngWrap.modelData.name
                                            font: page.kit.strongFont; color: page.kit.text
                                        }
                                        Text {
                                            width: parent.width; elide: Text.ElideRight
                                            text: wpEngWrap.modelData.tag
                                            font: page.kit.smallFont; color: page.kit.secondary
                                        }
                                    }

                                    Tag {
                                        look: page.kit
                                        fill: wpEngWrap.selected ? page.kit.green : page.kit.face
                                        label: wpEngWrap.selected ? "✓ Active" : "Select"
                                    }
                                }

                                Rectangle { width: parent.width; height: 1.5; color: page.kit.ink; opacity: 0.16 }

                                Text {
                                    width: parent.width
                                    wrapMode: Text.WordWrap
                                    text: wpEngWrap.modelData.summary || wpEngWrap.modelData.desc
                                    font: page.kit.smallFont
                                    color: page.kit.text
                                }

                                Column {
                                    width: parent.width
                                    spacing: 5
                                    Repeater {
                                        model: wpEngWrap.modelData.bullets || []
                                        delegate: RowLayout {
                                            required property string modelData
                                            width: parent.width
                                            spacing: 7
                                            Rectangle {
                                                Layout.preferredWidth: 6; Layout.preferredHeight: 6; radius: 3
                                                Layout.alignment: Qt.AlignTop; Layout.topMargin: 5
                                                color: wpEngWrap.isShell ? page.kit.teal : page.kit.accent
                                                border.width: 1; border.color: page.kit.ink
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                wrapMode: Text.WordWrap
                                                text: modelData
                                                font: page.kit.smallFont
                                                color: page.kit.secondary
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Shell Layer options strip (clean inset container)
            Rectangle {
                visible: page.wpConfig.engine === "shell"
                width: parent.width
                height: shellOptsCol.implicitHeight + 24
                radius: 10
                color: page.kit.inset
                border.width: 2; border.color: page.kit.ink

                Column {
                    id: shellOptsCol
                    x: 14; y: 12
                    width: parent.width - 28
                    spacing: 12

                    RowLayout {
                        width: parent.width
                        spacing: 12
                        Column {
                            Layout.fillWidth: true; spacing: 2
                            Text { text: "Sync Windows wallpaper silently"; font: page.kit.strongFont; color: page.kit.text }
                            Text {
                                width: parent.width; wrapMode: Text.WordWrap
                                text: "Updates Windows' underlying wallpaper behind the Shell Layer after each transition so Mica, Task View, and restarts stay in sync."
                                font: page.kit.smallFont; color: page.kit.secondary
                            }
                        }
                        BrutSwitch {
                            objectName: "wp-sync-windows"
                            look: page.kit
                            activeFocusOnTab: true
                            Accessible.name: "Sync Windows wallpaper silently"
                            checked: page.wpConfig.syncWindows
                            Keys.onSpacePressed: clicked()
                            onClicked: page.updateWallpaperRoot({ syncWindows: !page.wpConfig.syncWindows })
                        }
                    }

                    Rectangle { width: parent.width; height: 1.5; color: page.kit.ink; opacity: 0.16 }

                    RowLayout {
                        width: parent.width
                        spacing: 10
                        Text { text: "Image fit"; font: page.kit.strongFont; color: page.kit.text; Layout.fillWidth: true }
                        Row {
                            spacing: 8
                            Repeater {
                                model: Model.wallpaperFillModes
                                delegate: Raised {
                                    required property var modelData
                                    objectName: "wp-fit-" + modelData.id
                                    look: page.kit; height: 30
                                    label: modelData.name
                                    fill: page.wpConfig.fillMode === modelData.id ? page.kit.yellow : page.kit.paper
                                    onClicked: page.updateWallpaperRoot({ fillMode: modelData.id })
                                }
                            }
                        }
                    }
                }
            }
        }

        CardBox {
            heading: "Wallpaper Source & Timer"
            subtitle: "Shared defaults applied to every monitor set to Follow shared."

            // Source Folder (always shown first — used by Wallpaper Chooser, Next Wallpaper & auto-rotation)
            Column {
                width: parent.width
                spacing: 6
                SectionLabel { text: "SOURCE FOLDER" }
                RowLayout {
                    width: parent.width
                    spacing: 8
                    BrutField {
                        objectName: "wp-folder-shared"
                        Layout.fillWidth: true
                        look: page.kit
                        placeholderText: "Default: Pictures folder"
                        Accessible.name: "Wallpaper folder path"
                        text: page.wpConfig.shared.folder ?? ""
                        onTextEdited: page.updateShared({ folder: text })
                    }
                    Raised {
                        look: page.kit; Layout.preferredWidth: 96; height: 34
                        label: "Browse…"
                        fill: page.kit.accent
                        onClicked: {
                            page.dialogTargetMonitor = "__shared__"
                            folderPicker.open()
                        }
                    }
                    Raised {
                        visible: !!(page.wpConfig.shared.folder)
                        look: page.kit; Layout.preferredWidth: 62; height: 34
                        label: "Clear"
                        fill: page.kit.paper
                        onClicked: page.updateShared({ folder: "" })
                    }
                }
            }

            SettingRow {
                switchObjectName: "wp-enable-shared"
                title: "Auto-change wallpaper"
                detail: page.wpConfig.shared.enabled
                    ? ("Automatically picks a new wallpaper every " + page.formatInterval(page.wpConfig.shared.interval) + ".")
                    : "Manual only — switch wallpapers from the Chooser, bar menu, or hotkey."
                checked: !!page.wpConfig.shared.enabled
                onToggled: page.updateShared({ enabled: !page.wpConfig.shared.enabled })
            }

            // Rotation Interval (shown only when Auto-change wallpaper is enabled)
            Column {
                objectName: "wp-interval-section-shared"
                visible: !!page.wpConfig.shared.enabled
                width: parent.width
                spacing: 8
                RowLayout {
                    width: parent.width
                    SectionLabel { text: "ROTATION INTERVAL" }
                    Item { Layout.fillWidth: true }
                    Tag { look: page.kit; fill: page.kit.yellow; label: page.formatInterval(page.wpConfig.shared.interval) }
                }

                Flow {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: Model.intervalPresets
                        delegate: Raised {
                            required property int modelData
                            objectName: "wp-int-shared-" + modelData
                            look: page.kit; height: 30
                            label: modelData >= 60 ? (modelData / 60) + " h" : modelData + " min"
                            fill: (page.wpConfig.shared.interval ?? 15) === modelData ? page.kit.yellow : page.kit.paper
                            onClicked: page.updateShared({ interval: modelData })
                        }
                    }
                }

                RowLayout {
                    width: parent.width
                    spacing: 10
                    BrutSlider {
                        objectName: "wp-interval-slider-shared"
                        Layout.fillWidth: true
                        look: page.kit
                        from: 1; to: 240; stepSize: 1
                        value: Math.min(240, page.wpConfig.shared.interval ?? 15)
                        Accessible.name: "Wallpaper interval in minutes"
                        onMoved: page.updateShared({ interval: Math.round(value) })
                    }
                    BrutField {
                        objectName: "wp-interval-shared"
                        Layout.preferredWidth: 68
                        horizontalAlignment: TextInput.AlignHCenter
                        leftPadding: 6; rightPadding: 6
                        look: page.kit
                        Accessible.name: "Interval minutes"
                        text: String(page.wpConfig.shared.interval ?? 15)
                        validator: IntValidator { bottom: 1; top: 1440 }
                        onTextEdited: if (acceptableInput) page.updateShared({ interval: Number(text) })
                        onEditingFinished: text = Qt.binding(() => String(page.wpConfig.shared.interval ?? 15))
                    }
                }
            }
        }

        CardBox {
            heading: "Shortcuts & Theme Sync"
            subtitle: "Control hotkey animation behavior and automatic wallpaper-derived shell colors."

            SettingRow {
                switchObjectName: "wp-shortcut-effects"
                title: "Animate Next Wallpaper shortcut"
                detail: "Play your chosen transition when pressing the Next Wallpaper hotkey or bar menu item."
                checked: page.wpConfig.shortcutEffects
                onToggled: {
                    page.ensureWallpaper().shortcutEffects = !page.wpConfig.shortcutEffects
                    page.win.refresh()
                }
            }

            Rectangle {
                width: parent.width
                height: Math.max(60, matCol.implicitHeight + 22)
                radius: 10
                color: page.kit.inset
                border.width: 2; border.color: page.kit.ink

                RowLayout {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    spacing: 12

                    Column {
                        id: matCol
                        Layout.fillWidth: true
                        spacing: 2
                        Text { text: "Sync shell colors with Matugen"; font: page.kit.strongFont; color: page.kit.text }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Re-generates your shell palette whenever "
                                + (Model.matugenSettings(win.draft).monitor === "primary" ? "the primary display" : Model.matugenSettings(win.draft).monitor)
                                + " changes wallpaper."
                            font: page.kit.smallFont; color: page.kit.secondary
                        }
                    }

                    BrutSwitch {
                        objectName: "wp-matugen-toggle"
                        look: page.kit
                        activeFocusOnTab: true
                        Accessible.name: "Auto-theme from wallpaper with Matugen"
                        checked: Model.matugenSettings(win.draft).enabled
                        Keys.onSpacePressed: clicked()
                        onClicked: {
                            const cur = Model.matugenSettings(win.draft)
                            win.setValue(win.draft, "matugen", Object.assign({}, cur, { enabled: !cur.enabled }))
                        }
                    }

                    Raised {
                        look: page.kit; height: 32
                        label: "Matugen →"
                        fill: page.kit.purple
                        onClicked: {
                            win.pendingSubTab = 1
                            win.page = 4
                        }
                    }
                }
            }
        }
    }

    // ==================== TAB 1: TRANSITIONS ====================
    Column {
        visible: page.subTab === 1
        width: parent.width
        spacing: 16

        CardBox {
            heading: "Transition Style"
            subtitle: "Choose a single animation or Random to cycle from your selected pool below."

            Grid {
                width: parent.width
                columns: 4
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: Model.wallpaperTransitionChoices
                    delegate: Raised {
                        required property var modelData
                        readonly property bool active: page.wpConfig.shared.transition === modelData.id
                        objectName: "wp-tr-shared-" + (modelData.id || "none")
                        look: page.kit
                        width: Math.floor((parent.width - 24) / 4)
                        height: 36
                        glyph: active ? "\ue73e" : ""
                        label: modelData.name
                        fill: active
                            ? (modelData.id === "random" ? page.kit.pink : page.kit.yellow)
                            : page.kit.paper
                        onClicked: page.updateShared({ transition: modelData.id })
                    }
                }
            }

            Column {
                visible: page.wpConfig.shared.transition !== ""
                width: parent.width
                spacing: 6
                RowLayout {
                    width: parent.width
                    SectionLabel { text: "ANIMATION DURATION" }
                    Item { Layout.fillWidth: true }
                    Tag { look: page.kit; fill: page.kit.inset; label: (page.wpConfig.shared.duration ?? 800) + " ms" }
                }
                RowLayout {
                    width: parent.width
                    spacing: 10
                    BrutSlider {
                        Layout.fillWidth: true
                        look: page.kit
                        from: 0; to: 3000; stepSize: 50
                        value: page.wpConfig.shared.duration ?? 800
                        Accessible.name: "Transition duration in milliseconds"
                        onMoved: page.updateShared({ duration: Math.round(value) })
                    }
                    BrutField {
                        Layout.preferredWidth: 68
                        horizontalAlignment: TextInput.AlignHCenter
                        leftPadding: 6; rightPadding: 6
                        look: page.kit
                        Accessible.name: "Transition duration ms"
                        text: String(page.wpConfig.shared.duration ?? 800)
                        validator: IntValidator { bottom: 0; top: 3000 }
                        onTextEdited: if (acceptableInput) page.updateShared({ duration: Number(text) })
                        onEditingFinished: text = Qt.binding(() => String(page.wpConfig.shared.duration ?? 800))
                    }
                }
            }
        }

        // Clean separate card for Random Transition Pool (only shown when Random is selected)
        CardBox {
            visible: page.wpConfig.shared.transition === "random"

            RowLayout {
                width: parent.width
                spacing: 10
                Column {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: "Random Transition Pool"
                        font: page.kit.titleFont; color: page.kit.text
                    }
                    Text {
                        text: (page.wpConfig.shared.randomPool?.length ?? 0) + " of " + Model.allTransitionIds.length + " effects included when picking a random transition."
                        font: page.kit.smallFont; color: page.kit.secondary
                    }
                }
                Raised {
                    look: page.kit; height: 30
                    label: "Select all"
                    fill: page.kit.paper
                    onClicked: page.updateShared({ randomPool: Model.allTransitionIds.slice() })
                }
                Raised {
                    look: page.kit; height: 30
                    label: "Only 1"
                    fill: page.kit.paper
                    onClicked: page.updateShared({ randomPool: [Model.allTransitionIds[0]] })
                }
            }

            Grid {
                width: parent.width
                columns: 4
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: Model.wallpaperTransitions
                    delegate: Raised {
                        required property var modelData
                        readonly property bool included: (page.wpConfig.shared.randomPool ?? Model.allTransitionIds).includes(modelData.id)
                        objectName: "wp-pool-shared-" + modelData.id
                        look: page.kit
                        width: Math.floor((parent.width - 24) / 4)
                        height: 34
                        glyph: included ? "\ue73e" : ""
                        label: modelData.name
                        fill: included ? page.kit.green : page.kit.inset
                        onClicked: page.updateShared({ randomPool: page.togglePoolItem(page.wpConfig.shared.randomPool, modelData.id) })
                    }
                }
            }
        }
    }

    // ==================== TAB 2: MONITORS ====================
    Column {
        visible: page.subTab === 2
        width: parent.width
        spacing: 16

        CardBox {
            heading: "Multi-Monitor Randomization"
            subtitle: "Applies to all displays set to Follow shared below."

            SettingRow {
                switchObjectName: "wp-shared-diff-img"
                title: "Different random wallpaper on each monitor"
                detail: "Each Follow shared monitor picks its own distinct image from the shared folder."
                checked: !!page.wpConfig.shared.differentImagePerMonitor
                onToggled: page.updateShared({ differentImagePerMonitor: !page.wpConfig.shared.differentImagePerMonitor })
            }

            SettingRow {
                switchObjectName: "wp-shared-diff-tr"
                switchEnabled: page.wpConfig.shared.transition === "random"
                title: "Different random transition on each monitor"
                detail: page.wpConfig.shared.transition === "random"
                    ? "Each Follow shared monitor plays its own random effect from the pool."
                    : "Choose Random in the Transitions tab to vary effects per display."
                checked: !!page.wpConfig.shared.differentTransitionPerMonitor
                onToggled: page.updateShared({ differentTransitionPerMonitor: !page.wpConfig.shared.differentTransitionPerMonitor })
            }
        }

        CardBox {
            RowLayout {
                width: parent.width
                spacing: 10
                Column {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: "Display Assignments (" + page.monitors.length + ")"
                        font: page.kit.titleFont; color: page.kit.text
                    }
                    Text {
                        text: "Follow the shared profile or switch any display to its own folder and timer."
                        font: page.kit.smallFont; color: page.kit.secondary
                    }
                }
                Raised {
                    objectName: "wp-all-shared"
                    look: page.kit; height: 30
                    label: "All shared"
                    fill: page.kit.paper
                    onClicked: page.setAllCustom(false)
                }
                Raised {
                    objectName: "wp-all-custom"
                    look: page.kit; height: 30
                    label: "All custom"
                    fill: page.kit.accent
                    onClicked: page.setAllCustom(true)
                }
            }

            Repeater {
                model: page.monitors
                delegate: Rectangle {
                    id: monCard
                    required property var modelData
                    required property int index
                    readonly property var monEntry: page.wpConfig.monitors[modelData.name]
                    readonly property bool isCustom: !!monEntry?.custom
                    readonly property var activeProfile: isCustom ? monEntry : page.wpConfig.shared

                    width: parent.width
                    height: monInner.implicitHeight + 28
                    radius: 12
                    color: isCustom ? page.kit.paper : page.kit.inset
                    border.width: 2
                    border.color: page.kit.ink

                    Column {
                        id: monInner
                        x: 16; y: 14
                        width: parent.width - 32
                        spacing: 12

                        RowLayout {
                            width: parent.width
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                radius: 8
                                color: monCard.isCustom ? page.kit.yellow : page.kit.accent
                                border.width: 2; border.color: page.kit.ink
                                Text {
                                    anchors.centerIn: parent
                                    text: monCard.modelData.index >= 0 ? String(monCard.modelData.index + 1) : "?"
                                    font: page.kit.strongFont
                                    color: Skin.readable(parent.color, page.kit.onFill)
                                }
                            }

                            Column {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    text: monCard.modelData.name || ("Display " + (monCard.index + 1))
                                    font: page.kit.strongFont; color: page.kit.text
                                }
                                Text {
                                    width: parent.width; elide: Text.ElideMiddle
                                    text: monCard.modelData.size + "  ·  "
                                        + (monCard.isCustom
                                            ? ("Custom · " + page.formatInterval(monCard.activeProfile.interval))
                                            : "Following shared settings")
                                    font: page.kit.smallFont; color: page.kit.secondary
                                }
                            }

                            Row {
                                spacing: 6
                                Raised {
                                    objectName: "wp-mon-shared-" + monCard.index
                                    look: page.kit; height: 30
                                    label: "Follow shared"
                                    fill: !monCard.isCustom ? page.kit.yellow : page.kit.face
                                    onClicked: page.updateMonitor(monCard.modelData.name, { custom: false })
                                }
                                Raised {
                                    objectName: "wp-mon-custom-" + monCard.index
                                    look: page.kit; height: 30
                                    label: "Custom"
                                    fill: monCard.isCustom ? page.kit.yellow : page.kit.face
                                    onClicked: page.updateMonitor(monCard.modelData.name, { custom: true })
                                }
                            }
                        }

                        Rectangle {
                            visible: monCard.isCustom
                            width: parent.width; height: 2
                            color: page.kit.ink; opacity: 0.14
                        }

                        CompactMonitorEditor {
                            visible: monCard.isCustom
                            profile: monCard.activeProfile
                            scopeKey: "mon-" + monCard.index
                            monitorTarget: monCard.modelData.name
                            onPatch: changes => page.updateMonitor(monCard.modelData.name, Object.assign({ custom: true }, changes))
                            onTriggerNow: Shell.wallpapers.nextForMonitor(monCard.modelData.name, monCard.activeProfile)
                        }
                    }
                }
            }
        }
    }
}
