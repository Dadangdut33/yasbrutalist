pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import Yasb
import Yasb.Common
import "../.."
import "../../../BrutKit"
import "../../../BrutSkin"
import "../../Model.js" as Model

// DMS-inspired neo-brutalist Appearance settings page:
// - Live active palette summary banner
// - Clean sub-tabs: Themes | Wallpaper Colors (Matugen) | Backdrop & Popups | Motion
Column {
    id: page

    required property var win
    required property Look kit

    property int subTab: 0
    property string themeFilter: "all"
    property bool customEditorOpen: false
    property string editingThemeId: ""
    property var customDraft: ({})
    property string colorPickerKey: ""

    function openCustomEditor(sourceTheme, isEdit) {
        const base = sourceTheme ?? Skin.current
        editingThemeId = isEdit && base.custom ? base.id : ""
        customDraft = Object.assign({}, base, {
            id: editingThemeId,
            name: isEdit && base.custom ? base.name : (base.name + " Custom").slice(0, 32),
            custom: true,
            group: "custom"
        })
        customEditorOpen = true
    }

    function patchCustomDraft(key, val) {
        const next = Object.assign({}, customDraft)
        next[key] = val
        if (key === "paper") next.dark = Skin.luminance(val) < 0.24
        customDraft = next
    }

    function autoFixDraftContrast() {
        const paper = customDraft.paper || "#F8EEE2"
        const dark = Skin.luminance(paper) < 0.24
        const next = Object.assign({}, customDraft, {
            dark: dark,
            text: dark ? "#F7F1E8" : "#15110E",
            secondary: dark ? "#D2CBD9" : "#453D36",
            onFill: "#15110E",
            ink: dark ? "#0C0B10" : "#15110E",
            trayText: Skin.luminance(customDraft.tray || "#1E1C25") > 0.179 ? "#15110E" : "#F8EEE2"
        })
        customDraft = next
    }

    ColorDialog {
        id: customColorDialog
        title: "Choose color for " + page.colorPickerKey
        onAccepted: {
            if (page.colorPickerKey) {
                const c = selectedColor
                const hex = "#" + [c.r, c.g, c.b].map(v => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).padStart(2, "0")).join("").toUpperCase()
                page.patchCustomDraft(page.colorPickerKey, hex)
            }
        }
    }
    function consumePendingSubTab() {
        if (win.pendingSubTab >= 0 && win.pendingSubTab <= 4) {
            subTab = win.pendingSubTab
            win.pendingSubTab = -1
        }
    }
    Component.onCompleted: consumePendingSubTab()
    onSubTabChanged: if (subTab === 4 && !Shell.themeSync.detectedOnce) Shell.themeSync.detect(tsCfg.paths)
    Connections { target: page.win; function onPendingSubTabChanged() { if (page.win.page === 4) page.consumePendingSubTab() } }

    readonly property var mCfg: Model.matugenSettings(win.draft)
    readonly property var bCfg: Model.backdropSettings(win.draft)
    readonly property var tsCfg: Model.themeSyncSettings(win.draft)
    property string expandedSyncApp: ""
    property string syncPathPickerTarget: ""
    function setThemeSync(patch) {
        win.setValue(win.draft, "themeSync", Object.assign({}, tsCfg, patch))
    }
    function setAppSyncPath(appId, customPath) {
        const nextPaths = Object.assign({}, tsCfg.paths || {})
        const clean = String(customPath || "").trim()
        if (clean) nextPaths[appId] = clean
        else delete nextPaths[appId]
        const patch = { paths: nextPaths }
        if (appId === "obsidian") patch.obsidianVault = clean
        setThemeSync(patch)
        Shell.themeSync.detect(nextPaths)
    }
    function toggleSyncTarget(id) {
        const cur = tsCfg.targets.slice()
        const idx = cur.indexOf(id)
        if (idx >= 0) cur.splice(idx, 1)
        else cur.push(id)
        setThemeSync({ targets: cur })
    }
    readonly property var monitorChoices: {
        const list = [{ id: "primary", label: "Primary" }]
        const screens = Qt.application.screens
        for (let i = 0; i < screens.length; ++i) {
            const name = screens[i].name
            if (name && !list.some(item => item.id === name))
                list.push({ id: name, label: (i + 1) + " · " + name })
        }
        if (mCfg.monitor && mCfg.monitor !== "primary" && !list.some(item => item.id === mCfg.monitor))
            list.push({ id: mCfg.monitor, label: mCfg.monitor })
        return list
    }

    spacing: 16

    function setMatugen(patch, autoRegen) {
        const next = Object.assign({}, mCfg, patch)
        win.setValue(win.draft, "matugen", next)
        if (autoRegen) Shell.matugen.generate("", next.scheme, next.mode, true, next.monitor)
    }

    function setBackdrop(patch) {
        const next = Object.assign({}, bCfg, patch)
        win.setValue(win.draft, "backdrop", next)
        Shell.applyWindowBackdrop(win.title, next.mode)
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

    // ==================== 1. LIVE APPEARANCE HERO BANNER ====================
    Rectangle {
        width: parent.width; height: 84; radius: 14
        color: page.kit.face; border.width: 2; border.color: page.kit.ink

        Row {
            x: 18; anchors.verticalCenter: parent.verticalCenter
            spacing: 14
            Rectangle {
                width: 48; height: 48; radius: 11
                color: Skin.live.accent; border.width: 2; border.color: page.kit.ink
                Text { anchors.centerIn: parent; text: "\ue790"; font.family: page.kit.iconFont.family; font.pixelSize: 22; color: page.kit.onFill }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Row {
                    spacing: 8
                    Text { text: Skin.live.name; font: page.kit.titleFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                    Tag { look: page.kit; fill: page.kit.yellow; label: Skin.live.dark ? "Dark" : "Light" }
                    Tag { look: page.kit; fill: page.kit.sky; label: Model.backdropModes.find(m => m.id === page.bCfg.mode)?.name ?? "Solid" }
                    Tag { look: page.kit; fill: page.kit.green; label: Model.popupStyle(page.win.draft) === "connected" ? "Connected popups" : "Floating popups" }
                }
                Row {
                    spacing: 5
                    Repeater {
                        model: ["paper", "ink", "slab", "accent", "yellow", "green", "pink", "purple", "teal", "coral"]
                        delegate: Rectangle {
                            required property string modelData
                            width: 22; height: 14; radius: 4
                            color: Skin.live[modelData] ?? Skin.live.accent
                            border.width: 1.5; border.color: page.kit.ink
                        }
                    }
                }
            }
        }
    }

    // ==================== 2. SEGMENTED SUB-TABS ====================
    Rectangle {
        width: parent.width; height: 46; radius: 12
        color: page.kit.inset; border.width: 2; border.color: page.kit.ink
        Row {
            anchors { fill: parent; margins: 5 }
            spacing: 6
            Repeater {
                model: [
                    { icon: "\ue790", label: "Themes" },
                    { icon: "\ue91b", label: "Matugen" },
                    { icon: "\ue74c", label: "Backdrop" },
                    { icon: "\ue945", label: "Motion" },
                    { icon: "\ue895", label: "App Sync" }
                ]
                delegate: AbstractButton {
                    id: aTab
                    required property var modelData
                    required property int index
                    readonly property bool active: page.subTab === index
                    objectName: "appearance-subtab-" + index
                    width: Math.floor((parent.width - 24) / 5)
                    height: parent.height
                    onClicked: page.subTab = index
                    background: Rectangle {
                        radius: 8
                        color: aTab.active ? page.kit.yellow : aTab.hovered ? page.kit.highlight : "transparent"
                        border.width: aTab.active ? 2 : 0; border.color: page.kit.ink
                    }
                    contentItem: Item {
                        anchors.fill: parent
                        Row {
                            anchors.centerIn: parent; spacing: 6
                            Text { anchors.verticalCenter: parent.verticalCenter; text: aTab.modelData.icon; font.family: page.kit.iconFont.family; font.pixelSize: 13; color: aTab.active ? page.kit.onFill : page.kit.text }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: aTab.modelData.label; font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black; color: aTab.active ? page.kit.onFill : page.kit.text }
                        }
                    }
                }
            }
        }
    }

    // ==================== SUB-TAB 0: COLOR PALETTES ====================
    CardBox {
        visible: page.subTab === 0
        heading: "Light and dark themes"
        subtitle: "Choose the palettes used by the Theme button in Control Center, Quick Control and the bar menu."

        Row {
            width: parent.width
            spacing: 14
            Repeater {
                model: ["light", "dark"]
                delegate: Column {
                    id: modeChoice
                    required property string modelData
                    readonly property bool dark: modelData === "dark"
                    readonly property string title: dark ? "Dark theme" : "Light theme"
                    readonly property string preferred: Model.themeSwitchSettings(page.win.draft)[modelData]
                    width: (parent.width - 14) / 2
                    spacing: 6
                    Text { text: modeChoice.title; font: page.kit.strongFont; color: page.kit.text }
                    BrutCombo {
                        objectName: "theme-switch-" + modeChoice.modelData
                        width: parent.width
                        look: page.kit
                        Accessible.name: modeChoice.title
                        model: Skin.palettesForMode(modeChoice.dark)
                        labelFormatter: entry => entry.name
                        currentIndex: Math.max(0, model.findIndex(t => t.id === modeChoice.preferred))
                        onActivated: i => page.win.setValue(page.win.draft, "themeSwitch",
                            Object.assign({}, Model.themeSwitchSettings(page.win.draft), { [modeChoice.modelData]: model[i].id }))
                    }
                }
            }
        }
    }

    CardBox {
        visible: page.subTab === 0
        heading: "Color Palettes (" + Skin.themes.length + ")"
        subtitle: "Applies immediately across all displays, bars, widgets and popups."

        Row {
            width: parent.width; spacing: 12
            Column {
                width: parent.width - 66; spacing: 4
                Text { text: "Colorful bar widgets"; font: page.kit.strongFont; color: page.kit.text }
                Text {
                    width: parent.width; wrapMode: Text.Wrap
                    text: "Use more colors from the active palette. Custom colors and groups take priority."
                    font: page.kit.smallFont; color: page.kit.secondary
                }
            }
            BrutSwitch {
                objectName: "colorful-widgets"; anchors.verticalCenter: parent.verticalCenter
                look: page.kit; checked: !!page.win.draft.colorfulWidgets
                Accessible.name: "Colorful bar widgets"; activeFocusOnTab: true
                Keys.onSpacePressed: clicked()
                Keys.onReturnPressed: clicked()
                onClicked: page.win.setValue(page.win.draft, "colorfulWidgets", !checked)
            }
        }

        Item {
            width: parent.width; height: 30
            Row {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                spacing: 8
                Repeater {
                    model: [
                        { id: "all", label: "All" },
                        { id: "custom", label: "Custom" + (Skin.customThemes.length ? (" (" + Skin.customThemes.length + ")") : "") },
                        { id: "dynamic", label: "Dynamic" },
                        { id: "classic", label: "Classic" },
                        { id: "developer", label: "Developer" }
                    ]
                    delegate: Raised {
                        required property var modelData
                        objectName: "theme-filter-" + modelData.id
                        look: page.kit; height: 28
                        label: modelData.label
                        fill: page.themeFilter === modelData.id ? page.kit.yellow : page.kit.paper
                        onClicked: page.themeFilter = modelData.id
                    }
                }
            }
            Raised {
                objectName: "create-custom-theme-btn"
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                look: page.kit; height: 28
                label: page.customEditorOpen ? "Close builder" : "+ Create custom theme"
                fill: page.customEditorOpen ? page.kit.coral : page.kit.green
                onClicked: {
                    if (page.customEditorOpen) page.customEditorOpen = false
                    else page.openCustomEditor(Skin.current, false)
                }
            }
        }

        // Inline Custom Theme Palette Builder Studio
        Rectangle {
            objectName: "custom-theme-studio"
            visible: page.customEditorOpen
            width: parent.width
            height: studioCol.implicitHeight + 28
            radius: 12
            color: page.kit.inset
            border.width: 2; border.color: page.kit.ink

            Column {
                id: studioCol
                x: 14; y: 14; width: parent.width - 28
                spacing: 12

                // Title + starter bases (properly right-anchored so buttons never overflow card)
                Item {
                    width: parent.width; height: 30
                    Text {
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        width: Math.max(120, parent.width - studioQuickBtns.width - 12)
                        elide: Text.ElideRight
                        text: page.editingThemeId ? "Edit custom theme" : "Custom Theme Builder"
                        font: page.kit.titleFont; color: page.kit.text
                    }
                    Row {
                        id: studioQuickBtns
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 8
                        Raised {
                            look: page.kit; height: 26; label: "Light base"; fill: page.kit.paper
                            onClicked: page.openCustomEditor(Skin.staticThemes[0], false)
                        }
                        Raised {
                            look: page.kit; height: 26; label: "Dark base"; fill: page.kit.paper
                            onClicked: page.openCustomEditor(Skin.staticThemes[1], false)
                        }
                        Raised {
                            look: page.kit; height: 26; label: "Auto-fix contrast"; fill: page.kit.sky
                            onClicked: page.autoFixDraftContrast()
                        }
                    }
                }

                // Name field + Live neo-brutalist mini preview
                Row {
                    width: parent.width; spacing: 12
                    Column {
                        width: 220; spacing: 4
                        Text { text: "Theme name"; font: page.kit.smallFont; color: page.kit.secondary }
                        BrutField {
                            objectName: "custom-theme-name"
                            look: page.kit; width: parent.width
                            maximumLength: 32
                            placeholderText: "My Brutalist Palette"
                            text: page.customDraft.name ?? ""
                            onTextEdited: page.patchCustomDraft("name", text)
                        }
                    }

                    // Live preview island strip rendered using customDraft tokens
                    Item {
                        width: parent.width - 232; height: 60
                        readonly property color pPaper: page.customDraft.paper || "#F8EEE2"
                        readonly property color pFace: page.customDraft.face || "#FFFFFF"
                        readonly property color pInk: page.customDraft.ink || "#15110E"
                        readonly property color pText: page.customDraft.text || "#15110E"
                        readonly property color pAccent: page.customDraft.accent || "#8FBBFF"
                        readonly property color pYellow: page.customDraft.yellow || "#FFD24A"
                        readonly property color pGreen: page.customDraft.green || "#B4EA9F"
                        readonly property color pSlab: page.customDraft.slab || "#FF7A45"

                        Rectangle {
                            x: 3; y: 3; width: parent.width - 3; height: parent.height - 3
                            radius: 10; color: parent.pSlab
                            border.width: 2; border.color: parent.pInk
                        }
                        Rectangle {
                            width: parent.width - 3; height: parent.height - 3
                            radius: 10; color: parent.pPaper
                            border.width: 2; border.color: parent.pInk

                            Row {
                                anchors { fill: parent; margins: 10 }
                                spacing: 8
                                Rectangle {
                                    width: 78; height: 34; radius: 7
                                    color: parent.parent.parent.pFace
                                    border.width: 2; border.color: parent.parent.parent.pInk
                                    Text {
                                        anchors.centerIn: parent; text: "12:34"
                                        font.family: "Segoe UI"; font.pixelSize: 13; font.weight: Font.Black
                                        color: parent.parent.parent.parent.pText
                                    }
                                }
                                Rectangle {
                                    width: 68; height: 34; radius: 7
                                    color: parent.parent.parent.pAccent
                                    border.width: 2; border.color: parent.parent.parent.pInk
                                    Text {
                                        anchors.centerIn: parent; text: "Accent"
                                        font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                                        color: Skin.chipText(parent.color)
                                    }
                                }
                                Rectangle {
                                    width: 64; height: 34; radius: 7
                                    color: parent.parent.parent.pYellow
                                    border.width: 2; border.color: parent.parent.parent.pInk
                                    Text {
                                        anchors.centerIn: parent; text: "Active"
                                        font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                                        color: Skin.chipText(parent.color)
                                    }
                                }
                                Rectangle {
                                    width: 56; height: 34; radius: 7
                                    color: parent.parent.parent.pGreen
                                    border.width: 2; border.color: parent.parent.parent.pInk
                                    Text {
                                        anchors.centerIn: parent; text: "OK"
                                        font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                                        color: Skin.chipText(parent.color)
                                    }
                                }
                            }
                        }
                    }
                }

                // Token editor grids (Surfaces + Accents)
                Repeater {
                    model: [
                        {
                            title: "SURFACES & INK",
                            tokens: [
                                { key: "paper", label: "Paper" },
                                { key: "face", label: "Card Face" },
                                { key: "inset", label: "Inset" },
                                { key: "ink", label: "Ink Border" },
                                { key: "text", label: "Text" },
                                { key: "secondary", label: "Secondary" },
                                { key: "tray", label: "Tray" }
                            ]
                        },
                        {
                            title: "ACCENTS & WIDGET TONES",
                            tokens: [
                                { key: "accent", label: "Accent" },
                                { key: "slab", label: "Shadow Slab" },
                                { key: "yellow", label: "Yellow" },
                                { key: "green", label: "Green" },
                                { key: "pink", label: "Pink" },
                                { key: "purple", label: "Purple" },
                                { key: "coral", label: "Coral" },
                                { key: "sky", label: "Sky" },
                                { key: "teal", label: "Teal" },
                                { key: "orange", label: "Orange" }
                            ]
                        }
                    ]
                    delegate: Column {
                        required property var modelData
                        width: parent.width; spacing: 6
                        Text {
                            text: modelData.title
                            font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.7
                            color: page.kit.secondary
                        }
                        Grid {
                            width: parent.width
                            columns: 3
                            columnSpacing: 8; rowSpacing: 6
                            Repeater {
                                model: parent.parent.modelData.tokens
                                delegate: Row {
                                    id: tokRow
                                    required property var modelData
                                    readonly property string val: String(page.customDraft[modelData.key] || "#888888")
                                    width: Math.floor((parent.width - 16) / 3)
                                    spacing: 6
                                    AbstractButton {
                                        width: 28; height: 28
                                        anchors.verticalCenter: parent.verticalCenter
                                        Accessible.name: "Pick " + tokRow.modelData.label + " color"
                                        onClicked: {
                                            page.colorPickerKey = tokRow.modelData.key
                                            customColorDialog.selectedColor = Qt.color(tokRow.val)
                                            customColorDialog.open()
                                        }
                                        background: Rectangle {
                                            radius: 6; color: tokRow.val
                                            border.width: 2; border.color: page.kit.ink
                                        }
                                    }
                                    Column {
                                        width: parent.width - 34; spacing: 1
                                        Text {
                                            text: tokRow.modelData.label
                                            font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Bold
                                            color: page.kit.text
                                        }
                                        BrutField {
                                            look: page.kit; width: parent.width; height: 26
                                            text: tokRow.val
                                            validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                                            onTextEdited: if (acceptableInput) page.patchCustomDraft(tokRow.modelData.key, text.toUpperCase())
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Save / Cancel actions
                Row {
                    spacing: 10
                    Raised {
                        objectName: "custom-theme-save-btn"
                        look: page.kit; height: 34
                        label: page.editingThemeId ? "Save changes & apply" : "Save & apply theme"
                        fill: page.kit.green
                        onClicked: {
                            Skin.saveCustomTheme(page.customDraft, true)
                            page.customEditorOpen = false
                            page.editingThemeId = ""
                        }
                    }
                    Raised {
                        look: page.kit; height: 34
                        label: "Cancel"
                        fill: page.kit.paper
                        onClicked: {
                            page.customEditorOpen = false
                            page.editingThemeId = ""
                        }
                    }
                }
            }
        }

        Grid {
            width: parent.width
            columns: 2
            columnSpacing: 12
            rowSpacing: 10

            Repeater {
                model: Skin.themes.filter(t => {
                    if (page.themeFilter === "all") return true
                    return (t.group ?? (t.catppuccin ? "developer" : "classic")) === page.themeFilter
                })
                delegate: Rectangle {
                    id: tCard
                    required property var modelData
                    readonly property bool active: Skin.live.id === modelData.id
                    readonly property bool isCustom: !!modelData.custom
                    width: Math.floor((parent.width - 12) / 2)
                    height: 76
                    radius: 10
                    color: active ? page.kit.highlight : page.kit.inset
                    border.width: active ? 3 : 2
                    border.color: page.kit.ink

                    MouseArea {
                        objectName: "palette-" + tCard.modelData.id
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Skin.select(tCard.modelData.id)
                    }

                    Row {
                        x: 12; y: 10; width: parent.width - 24; spacing: 6
                        Text {
                            width: parent.width - actionStrip.implicitWidth - (activeTag.visible ? 66 : 0) - 8
                            text: tCard.modelData.name
                            font: page.kit.strongFont; color: page.kit.text
                            elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter
                        }
                        Rectangle {
                            id: activeTag
                            visible: tCard.active
                            width: 58; height: 20; radius: 5
                            color: page.kit.yellow; border.width: 1; border.color: page.kit.ink
                            anchors.verticalCenter: parent.verticalCenter
                            Text { anchors.centerIn: parent; text: "Active"; font: page.kit.smallFont; color: page.kit.onFill }
                        }
                        Row {
                            id: actionStrip
                            spacing: 4
                            anchors.verticalCenter: parent.verticalCenter
                            Raised {
                                visible: tCard.isCustom
                                look: page.kit; height: 22; width: 24
                                glyph: "\ue70f"; fill: page.kit.paper
                                Accessible.name: "Edit " + tCard.modelData.name
                                onClicked: page.openCustomEditor(tCard.modelData, true)
                            }
                            Raised {
                                look: page.kit; height: 22; width: 24
                                glyph: "\ue8c8"; fill: page.kit.paper
                                Accessible.name: "Duplicate " + tCard.modelData.name
                                onClicked: page.openCustomEditor(tCard.modelData, false)
                            }
                            Raised {
                                visible: tCard.isCustom
                                look: page.kit; height: 22; width: 24
                                glyph: "\ue74d"; fill: page.kit.coral
                                Accessible.name: "Delete " + tCard.modelData.name
                                onClicked: page.win.askConfirm(
                                    "Delete custom theme?",
                                    "Permanently delete \"" + tCard.modelData.name + "\"?",
                                    "Delete theme",
                                    () => Skin.deleteCustomTheme(tCard.modelData.id)
                                )
                            }
                        }
                    }

                    Row {
                        x: 12; y: 44; spacing: 6
                        Repeater {
                            model: ["paper", "ink", "slab", "accent", "yellow", "green", "pink", "purple", "teal"]
                            delegate: Rectangle {
                                required property string modelData
                                width: 22; height: 19; radius: 5
                                color: tCard.modelData[modelData] ?? tCard.modelData.accent
                                border.width: 2; border.color: tCard.modelData.ink
                            }
                        }
                    }
                }
            }
        }
    }

    // ==================== SUB-TAB 1: WALLPAPER COLORS (MATUGEN) ====================
    Column {
        id: matugenCol
        visible: page.subTab === 1
        width: parent.width
        spacing: 16
        Component.onCompleted: if (!Shell.matugen.checked) Shell.matugen.check(page.mCfg.monitor)

        property string copiedHex: ""
        TextEdit { id: hexClip; visible: false }
        Timer { id: copiedTimer; interval: 1800; onTriggered: matugenCol.copiedHex = "" }

        readonly property var modeDetails: ({
            dark: "Deep surfaces with crisp bright accents.",
            light: "Warm light paper with bold dark ink.",
            smart: "Analyzes your wallpaper's brightness and picks Dark or Light automatically."
        })
        readonly property var schemeDetails: ({
            "scheme-tonal-spot": "Balanced Material You default with calm muted surfaces and a single focus accent.",
            "scheme-vibrant": "High-saturation accents with punchy contrast across widgets.",
            "scheme-expressive": "Detached, playful secondary and tertiary hues that pop against the wallpaper.",
            "scheme-fidelity": "Stays closely faithful to the exact dominant hue extracted from the wallpaper.",
            "scheme-content": "Matches the wallpaper's natural color mood while preserving legibility.",
            "scheme-rainbow": "Chromatic accent spread paired with neutral surfaces.",
            "scheme-fruit-salad": "Two contrasting playful hues for energetic, colorful bars.",
            "scheme-neutral": "Subtle, desaturated studio surfaces with whisper-quiet tinting.",
            "scheme-monochrome": "Pure grayscale tonal ramp for minimalist neo-brutalism.",
            "scheme-smart": "Matugen analyzes your wallpaper's hue & chroma to auto-select the best scheme algorithm."
        })
        readonly property var matugenSwatchGroups: [
            {
                title: "Surfaces & ink",
                tokens: [
                    { key: "paper", label: "Paper" },
                    { key: "face", label: "Card" },
                    { key: "inset", label: "Inset" },
                    { key: "frame", label: "Frame" },
                    { key: "ink", label: "Ink" },
                    { key: "text", label: "Text" },
                    { key: "secondary", label: "Muted" },
                    { key: "tray", label: "Tray" }
                ]
            },
            {
                title: "Accents & widget tones",
                tokens: [
                    { key: "accent", label: "Accent" },
                    { key: "slab", label: "Shadow" },
                    { key: "yellow", label: "Yellow" },
                    { key: "pink", label: "Pink" },
                    { key: "green", label: "Green" },
                    { key: "purple", label: "Purple" },
                    { key: "coral", label: "Coral" },
                    { key: "sky", label: "Sky" },
                    { key: "teal", label: "Teal" },
                    { key: "orange", label: "Orange" },
                    { key: "lime", label: "Lime" }
                ]
            }
        ]
        readonly property string wallpaperSource: Shell.matugen.currentWallpaper || Skin.matugenTheme?.source || ""
        readonly property string wallpaperName: wallpaperSource ? wallpaperSource.replace(/\\/g, "/").split("/").pop() : "No wallpaper detected yet"

        // 1. Live Wallpaper + Status Card
        CardBox {
            Item {
                width: parent.width
                height: Math.max(106, matHeroCol.implicitHeight)

                // Wallpaper thumbnail preview
                Rectangle {
                    id: wpThumbFrame
                    width: 168; height: 106; radius: 10
                    color: page.kit.inset
                    border.width: 2; border.color: page.kit.ink
                    clip: true
                    Image {
                        id: wpThumbImg
                        anchors.fill: parent
                        source: matugenCol.wallpaperSource && FileStore.exists(matugenCol.wallpaperSource)
                            ? Model.photoUrl(matugenCol.wallpaperSource) : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: status === Image.Ready
                    }
                    Column {
                        anchors.centerIn: parent; spacing: 4
                        visible: !wpThumbImg.visible
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "\ue91b"; font.family: page.kit.iconFont.family; font.pixelSize: 22
                            color: page.kit.secondary
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Wallpaper"; font: page.kit.smallFont; color: page.kit.secondary
                        }
                    }
                }

                Column {
                    id: matHeroCol
                    x: 184; width: parent.width - 184
                    spacing: 8

                    Row {
                        width: parent.width; spacing: 8
                        Text {
                            text: "Wallpaper Colors (Matugen)"
                            font: page.kit.titleFont; color: page.kit.text
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Tag {
                            anchors.verticalCenter: parent.verticalCenter
                            look: page.kit
                            fill: Shell.matugen.busy ? page.kit.yellow
                                : !Shell.matugen.available ? page.kit.coral
                                : Skin.live.id === "matugen" ? page.kit.green : page.kit.sky
                            label: Shell.matugen.busy ? "Generating…"
                                : !Shell.matugen.available ? "Not installed"
                                : Skin.live.id === "matugen" ? "Active theme" : "Ready"
                        }
                    }

                    Text {
                        width: parent.width; elide: Text.ElideMiddle
                        text: "Source: " + matugenCol.wallpaperName
                            + (Skin.matugenTheme?.mode ? ("  ·  " + page.win.friendly(Skin.matugenTheme.mode) + " mode") : "")
                        font: page.kit.smallFont; color: page.kit.secondary
                    }

                    Flow {
                        width: parent.width; spacing: 8
                        Raised {
                            objectName: "matugen-generate"
                            look: page.kit; height: 34; glyph: "\ue790"
                            label: Shell.matugen.busy ? "Generating…" : "Generate now"
                            fill: page.kit.green; enabled: !Shell.matugen.busy
                            onClicked: Shell.matugen.generate("", page.mCfg.scheme, page.mCfg.mode, true, page.mCfg.monitor)
                        }
                        Raised {
                            visible: !!Skin.matugenTheme && Skin.live.id !== "matugen"
                            look: page.kit; height: 34; glyph: "\ue73e"
                            label: "Use generated palette"
                            fill: page.kit.yellow
                            onClicked: Skin.select("matugen")
                        }
                        Raised {
                            look: page.kit; height: 34; glyph: "\ue91b"; label: "Wallpapers"
                            onClicked: page.win.page = 7
                        }
                    }
                }
            }

            Repeater {
                model: [
                    { key: "enabled", name: "matugen-enabled", title: "Auto-generate on wallpaper change",
                      hint: "Update the theme when the selected monitor’s wallpaper changes." },
                    { key: "syncTransitions", name: "matugen-sync-transitions", title: "Wait for Matugen",
                      hint: "When auto-generation is on, wait up to 3 seconds to start both transitions together. Leave off to show the wallpaper as soon as it’s ready." }
                ]
                delegate: Rectangle {
                    id: option
                    required property var modelData
                    width: parent.width; height: optionRow.implicitHeight + 18; radius: 10
                    color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                    Row {
                        id: optionRow
                        x: 12; y: 9; width: parent.width - 24; spacing: 12
                        Column {
                            width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                            Text { text: option.modelData.title; font: page.kit.strongFont; color: page.kit.text }
                            Text {
                                width: parent.width; wrapMode: Text.WordWrap
                                text: option.modelData.hint; font: page.kit.smallFont; color: page.kit.secondary
                            }
                        }
                        BrutSwitch {
                            objectName: option.modelData.name
                            look: page.kit; anchors.verticalCenter: parent.verticalCenter
                            activeFocusOnTab: true
                            Keys.onSpacePressed: clicked()
                            Accessible.name: option.modelData.title
                            checked: page.mCfg[option.modelData.key]
                            onClicked: page.setMatugen({ [option.modelData.key]: !checked }, false)
                        }
                    }
                }
            }

            Rectangle {
                visible: Shell.matugen.status !== ""
                width: parent.width; height: matStatTxt.implicitHeight + 14; radius: 8
                color: page.kit.inset; border.width: 1.5; border.color: page.kit.ink
                Text {
                    id: matStatTxt
                    x: 12; y: 7; width: parent.width - 24; wrapMode: Text.WordWrap
                    text: Shell.matugen.status
                    font: page.kit.smallFont; color: page.kit.text
                }
            }
        }

        // 2. Extraction Options Card (Monitor, Color Mode with explanations, Scheme with descriptions)
        CardBox {
            heading: "Color extraction"
            subtitle: "Changing monitor, mode or scheme immediately regenerates your palette."

            Column {
                width: parent.width; spacing: 6
                Text { text: "Source monitor"; font: page.kit.strongFont; color: page.kit.text }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: page.monitorChoices
                        delegate: Raised {
                            required property var modelData
                            objectName: "matugen-monitor-" + modelData.id
                            look: page.kit; height: 30
                            label: modelData.label
                            fill: page.mCfg.monitor === modelData.id ? page.kit.yellow : page.kit.paper
                            onClicked: page.setMatugen({ monitor: modelData.id }, true)
                        }
                    }
                }
            }

            Column {
                width: parent.width; spacing: 8
                Text { text: "Color mode"; font: page.kit.strongFont; color: page.kit.text }
                Row {
                    width: parent.width; spacing: 10
                    Repeater {
                        model: Model.matugenModes
                        delegate: AbstractButton {
                            id: modeCard
                            required property string modelData
                            readonly property bool active: page.mCfg.mode === modelData
                            objectName: "matugen-mode-" + modelData
                            width: Math.floor((parent.width - 20) / 3)
                            height: 68; padding: 0
                            onClicked: page.setMatugen({ mode: modelData }, true)
                            background: Rectangle {
                                radius: 10
                                color: modeCard.active ? page.kit.yellow : modeCard.hovered ? page.kit.highlight : page.kit.paper
                                border.width: modeCard.active ? 3 : 2; border.color: page.kit.ink
                            }
                            contentItem: Item {
                                Column {
                                    anchors { fill: parent; margins: 10 }
                                    spacing: 2
                                    Text {
                                        text: page.win.friendly(modeCard.modelData)
                                        font: page.kit.strongFont
                                        color: modeCard.active ? Skin.readable(page.kit.yellow, page.kit.onFill) : page.kit.text
                                    }
                                    Text {
                                        width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                                        text: modeCard.modelData === "dark" ? "Deep surfaces, bright accents"
                                            : modeCard.modelData === "light" ? "Warm light paper, bold ink"
                                            : "Auto dark/light from wallpaper"
                                        font: page.kit.smallFont
                                        color: modeCard.active ? Skin.readable(page.kit.yellow, page.kit.onFill) : page.kit.secondary
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Column {
                width: parent.width; spacing: 8
                Text { text: "Color scheme"; font: page.kit.strongFont; color: page.kit.text }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: Model.matugenSchemes
                        delegate: Raised {
                            required property var modelData
                            objectName: "matugen-scheme-" + modelData.id
                            look: page.kit; height: 32
                            label: modelData.name
                            fill: page.mCfg.scheme === modelData.id ? page.kit.accent : page.kit.paper
                            onClicked: page.setMatugen({ scheme: modelData.id }, true)
                        }
                    }
                }
                Rectangle {
                    width: parent.width; height: schemeDescTxt.implicitHeight + 14; radius: 8
                    color: page.kit.inset; border.width: 1.5; border.color: page.kit.ink
                    Text {
                        id: schemeDescTxt
                        x: 12; y: 7; width: parent.width - 24; wrapMode: Text.WordWrap
                        text: (Model.matugenSchemes.find(s => s.id === page.mCfg.scheme)?.name || page.mCfg.scheme)
                            + ": " + (matugenCol.schemeDetails[page.mCfg.scheme] || "")
                        font: page.kit.smallFont; color: page.kit.secondary
                    }
                }
            }
        }

        CardBox {
            heading: "Palette cache"
            subtitle: "Reuse colors for the same wallpaper, scheme and mode. Only palettes and file paths are stored locally."
            MatugenCacheSettings {
                width: parent.width
                kit: page.kit
                cache: Shell.matugen.cache
                limit: page.mCfg.cacheLimit
                onLimitEdited: value => page.setMatugen({ cacheLimit: value }, false)
            }
        }

        // 3. Generated Matugen Palette Preview Card
        CardBox {
            objectName: "matugen-palette-preview"
            heading: Skin.matugenTheme ? ("Generated Palette (" + page.win.friendly(Skin.matugenTheme.mode || "dark") + ")") : "Generated Palette"
            subtitle: Skin.matugenTheme
                ? "Live tokens produced by Matugen for your shell. Click any swatch to copy its hex color."
                : "Generate a palette from your wallpaper to preview every extracted surface and accent token here."

            Item {
                visible: !!matugenCol.copiedHex
                width: parent.width; height: 26
                Tag {
                    look: page.kit; fill: page.kit.green
                    label: "Copied " + matugenCol.copiedHex + " to clipboard"
                }
            }

            Rectangle {
                visible: !Skin.matugenTheme
                width: parent.width; height: 76; radius: 10
                color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                Row {
                    anchors.centerIn: parent; spacing: 12
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "No Matugen palette generated yet."
                        font: page.kit.strongFont; color: page.kit.secondary
                    }
                    Raised {
                        look: page.kit; height: 32; label: "Generate now"; fill: page.kit.green
                        enabled: !Shell.matugen.busy
                        onClicked: Shell.matugen.generate("", page.mCfg.scheme, page.mCfg.mode, true, page.mCfg.monitor)
                    }
                }
            }

            Repeater {
                model: Skin.matugenTheme ? matugenCol.matugenSwatchGroups : []
                delegate: Column {
                    id: swatchGroup
                    required property var modelData
                    width: parent.width; spacing: 8
                    Text { text: swatchGroup.modelData.title; font: page.kit.strongFont; color: page.kit.text }
                    Grid {
                        width: parent.width
                        columns: 4
                        columnSpacing: 8
                        rowSpacing: 8
                        Repeater {
                            model: swatchGroup.modelData.tokens
                            delegate: Rectangle {
                                id: swTile
                                required property var modelData
                                readonly property string hexVal: String(Skin.matugenTheme?.[modelData.key] || "#000000").toUpperCase()
                                objectName: "matugen-swatch-" + modelData.key
                                width: Math.floor((parent.width - 24) / 4)
                                height: 54; radius: 9
                                color: swTile.hexVal
                                border.width: swArea.containsMouse ? 3 : 2
                                border.color: page.kit.ink

                                Column {
                                    anchors { fill: parent; margins: 8 }
                                    spacing: 1
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: swTile.modelData.label
                                        font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                                        color: Skin.readable(swTile.hexVal)
                                    }
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: swTile.hexVal
                                        font.family: "Cascadia Mono"; font.pixelSize: 10; font.weight: Font.Bold
                                        color: Skin.readable(swTile.hexVal)
                                        opacity: 0.88
                                    }
                                }
                                MouseArea {
                                    id: swArea
                                    anchors.fill: parent; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        hexClip.text = swTile.hexVal
                                        hexClip.selectAll()
                                        hexClip.copy()
                                        matugenCol.copiedHex = swTile.hexVal
                                        copiedTimer.restart()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ==================== SUB-TAB 2: BACKDROP & POPUPS ====================
    Column {
        visible: page.subTab === 2
        width: parent.width; spacing: 16

        CardBox {
            heading: "Windows 11 System Backdrop & Opacity"
            subtitle: Model.backdropModes.find(m => m.id === page.bCfg.mode)?.desc ?? ""

            Row {
                width: parent.width; spacing: 8
                Repeater {
                    model: Model.backdropModes
                    delegate: AbstractButton {
                        id: bmCard
                        required property var modelData
                        readonly property bool active: page.bCfg.mode === modelData.id
                        objectName: "backdrop-mode-" + modelData.id
                        width: Math.floor((parent.width - 32) / 5); height: 64
                        onClicked: {
                            const id = bmCard.modelData.id
                            const defBar = id === "none" ? 100 : id === "acrylic" ? 76 : id === "mica" ? 86 : id === "mica_alt" ? 82 : 80
                            const defPop = id === "none" ? 100 : id === "acrylic" ? 82 : 90
                            const defSet = id === "none" ? 100 : id === "acrylic" ? 86 : 90
                            page.setBackdrop({ mode: id, blur: id !== "none", barOpacity: defBar, popupOpacity: defPop, settingsOpacity: defSet })
                        }
                        background: Rectangle {
                            radius: 10
                            color: bmCard.active ? page.kit.yellow : bmCard.hovered ? page.kit.highlight : page.kit.paper
                            border.width: bmCard.active ? 3 : 2; border.color: page.kit.ink
                        }
                        padding: 0
                        contentItem: Item {
                            Column {
                                anchors.centerIn: parent; spacing: 2
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: bmCard.modelData.name
                                    font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                                    color: bmCard.active ? page.kit.onFill : page.kit.text
                                }
                            }
                        }
                    }
                }
            }

            Row {
                width: parent.width; height: 36; spacing: 12
                Column {
                    width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter
                    Text { text: "Native Windows 11 blur behind bars & popups"; font: page.kit.strongFont; color: page.kit.text }
                    Text { text: "Enables YASB backdrop blur behind bar islands and popups (requires Apply)."; font: page.kit.smallFont; color: page.kit.secondary }
                }
                BrutSwitch {
                    objectName: "backdrop-blur"
                    look: page.kit; anchors.verticalCenter: parent.verticalCenter
                    checked: page.bCfg.blur
                    onClicked: page.setBackdrop({ blur: !checked })
                }
            }

            Repeater {
                model: [
                    { key: "barOpacity", label: "Bar opacity", min: 25 },
                    { key: "popupOpacity", label: "Popup opacity", min: 35 },
                    { key: "settingsOpacity", label: "Settings opacity", min: 45 }
                ]
                delegate: Row {
                    id: opRow
                    required property var modelData
                    width: parent.width; height: 32; spacing: 12
                    Text { width: 150; text: opRow.modelData.label; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                    BrutSlider {
                        objectName: "slider-" + opRow.modelData.key
                        width: parent.width - 226; anchors.verticalCenter: parent.verticalCenter
                        look: page.kit; from: opRow.modelData.min; to: 100; stepSize: 1
                        value: page.bCfg[opRow.modelData.key]
                        onMoved: page.setBackdrop({ [opRow.modelData.key]: Math.round(value) })
                    }
                    Tag {
                        anchors.verticalCenter: parent.verticalCenter
                        look: page.kit; fill: page.kit.inset
                        label: page.bCfg[opRow.modelData.key] + "%"
                    }
                }
            }
        }

        CardBox {
            heading: "Popup Attachment Style"
            subtitle: "Choose whether Control Center, Dashboard, widget popups, edge drawers and Wallpaper Chooser float with a gap or connect flush to the bar / frame."

            Row {
                width: parent.width; spacing: 14
                Repeater {
                    model: Model.popupStyles
                    delegate: AbstractButton {
                        id: psCard
                        required property var modelData
                        readonly property bool active: Model.popupStyle(page.win.draft) === modelData.id
                        objectName: "popup-style-" + modelData.id
                        width: Math.floor((parent.width - 14) / 2); height: 92; padding: 0
                        onClicked: page.win.setValue(page.win.draft, "popupStyle", modelData.id)
                        background: Rectangle {
                            radius: 11
                            color: psCard.active ? page.kit.yellow : psCard.hovered ? page.kit.highlight : page.kit.paper
                            border.width: psCard.active ? 3 : 2; border.color: page.kit.ink
                        }
                        contentItem: Item {
                            Row {
                                anchors { fill: parent; margins: 14 }
                                spacing: 14
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 64; height: 54; radius: 6
                                    color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                                    Rectangle { width: parent.width - 4; height: 10; x: 2; y: 2; color: page.kit.ink }
                                    Rectangle {
                                        x: 16; y: psCard.modelData.id === "connected" ? 12 : 18
                                        width: 32; height: 28
                                        radius: psCard.modelData.id === "connected" ? 0 : 6
                                        bottomLeftRadius: 6; bottomRightRadius: 6
                                        color: page.kit.accent; border.width: 2; border.color: page.kit.ink
                                    }
                                }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter; width: parent.width - 84; spacing: 3
                                    Text { text: psCard.modelData.name; font: page.kit.strongFont; color: psCard.active ? page.kit.onFill : page.kit.text }
                                    Text {
                                        width: parent.width; wrapMode: Text.WordWrap
                                        text: psCard.modelData.id === "connected" ? "Flattens top/side corners flush against the bar or frame." : "Detached cards with a gap and crisp offset shadow."
                                        font: page.kit.smallFont; color: psCard.active ? page.kit.onFill : page.kit.secondary
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ==================== SUB-TAB 3: MOTION ====================
    CardBox {
        visible: page.subTab === 3
        heading: "Theme transitions"
        subtitle: "Choose how new colors appear across bars, desktop widgets and windows. Wallpaper effects are separate."
        Loader {
            width: parent.width
            active: page.subTab === 3
            sourceComponent: ThemeTransitionEditor {
                kit: page.kit
                profile: Model.themeTransitionSettings(page.win.draft)
                onEdited: value => page.win.setValue(page.win.draft, "themeTransition", value)
            }
        }
    }
    CardBox {
        id: motionPreviewCard
        visible: page.subTab === 3
        heading: "Live motion preview"
        subtitle: "Test how widget popups enter and exit using your chosen effect and animation speed."

        property real demoReveal: 1
        readonly property string eff: page.win.draft.popupEffect ?? "slide"
        readonly property real spd: Model.speed(page.win.draft.animation ?? "Normal")
        readonly property int effDuration: eff === "none" ? 0 : Math.round(215 * spd)
        readonly property real demoSlide: (eff === "slide" || eff === "slideOnly") ? 18 * (1 - demoReveal) : 0
        readonly property real demoZoom: eff === "zoom" ? (0.90 + 0.10 * demoReveal) : 1
        readonly property real demoOpacity: eff === "slideOnly" ? (demoReveal > 0.01 ? 1 : 0) : demoReveal

        function replayDemo() {
            demoSeq.stop()
            if (effDuration <= 0) {
                demoReveal = 0
                demoInstantTimer.restart()
            } else {
                demoReveal = 0
                demoSeq.restart()
            }
        }

        Timer { id: demoInstantTimer; interval: 90; onTriggered: motionPreviewCard.demoReveal = 1 }
        SequentialAnimation {
            id: demoSeq
            PauseAnimation { duration: 60 }
            NumberAnimation {
                target: motionPreviewCard; property: "demoReveal"
                from: 0; to: 1
                duration: Math.max(1, motionPreviewCard.effDuration)
                easing.type: Easing.OutQuart
            }
        }

        Rectangle {
            objectName: "motion-preview-stage"
            width: parent.width; height: 146; radius: 11
            color: page.kit.inset; border.width: 2; border.color: page.kit.ink
            clip: true

            // Mini top bar
            Rectangle {
                x: 16; y: 12; width: parent.width - 32; height: 26; radius: 7
                color: page.kit.paper; border.width: 2; border.color: page.kit.ink
                Row {
                    x: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Rectangle { width: 34; height: 14; radius: 4; color: page.kit.yellow; border.width: 1; border.color: page.kit.ink }
                    Rectangle { width: 50; height: 14; radius: 4; color: page.kit.pink; border.width: 1; border.color: page.kit.ink }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 48; height: 16; radius: 4
                    color: page.kit.accent; border.width: 1.5; border.color: page.kit.ink
                    Text { anchors.centerIn: parent; text: "19:42"; font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black; color: page.kit.onFill }
                }
            }

            // Animated mini popup card directly below bar center
            Item {
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 46 }
                width: 210; height: 84
                opacity: motionPreviewCard.demoOpacity
                scale: motionPreviewCard.demoZoom
                transform: Translate { y: -motionPreviewCard.demoSlide }

                Rectangle { x: 4; y: 4; width: parent.width; height: parent.height; radius: 10; color: page.kit.slab; border.width: 2; border.color: page.kit.ink }
                Rectangle {
                    width: parent.width; height: parent.height; radius: 10
                    color: page.kit.face; border.width: 2; border.color: page.kit.ink
                    Column {
                        anchors { fill: parent; margins: 10 }
                        spacing: 6
                        Row {
                            spacing: 6
                            Rectangle { width: 14; height: 14; radius: 4; color: page.kit.green; border.width: 1.5; border.color: page.kit.ink }
                            Text {
                                text: ({ slide: "Slide + fade", slideOnly: "Slide only", fade: "Fade", zoom: "Zoom + fade", none: "Instant" })[motionPreviewCard.eff] ?? "Popup"
                                font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black; color: page.kit.text
                            }
                        }
                        Rectangle { width: parent.width; height: 10; radius: 4; color: page.kit.inset; border.width: 1; border.color: page.kit.ink
                            Rectangle { width: parent.width * 0.68; height: parent.height; radius: 4; color: page.kit.accent }
                        }
                        Row {
                            spacing: 6
                            Rectangle { width: 54; height: 20; radius: 5; color: page.kit.yellow; border.width: 1.5; border.color: page.kit.ink }
                            Rectangle { width: 54; height: 20; radius: 5; color: page.kit.sky; border.width: 1.5; border.color: page.kit.ink }
                            Rectangle { width: 54; height: 20; radius: 5; color: page.kit.paper; border.width: 1.5; border.color: page.kit.ink }
                        }
                    }
                }
            }

            Raised {
                objectName: "motion-replay-btn"
                anchors { right: parent.right; bottom: parent.bottom; margins: 10 }
                look: page.kit; height: 30; label: "Replay"; glyph: "\ue72c"
                fill: page.kit.yellow
                onClicked: motionPreviewCard.replayDemo()
            }
        }
    }

    CardBox {
        visible: page.subTab === 3
        heading: "Widget popups"
        subtitle: "Choose how panels enter and leave the bar. Slide follows the edge of each bar."
        Row {
            width: parent.width; spacing: 8
            Repeater {
                model: Model.popupEffects
                delegate: Raised {
                    required property string modelData
                    required property int index
                    objectName: "popup-motion-" + modelData
                    look: page.kit
                    width: Math.floor((parent.width - 32) / 5); height: 42
                    label: ["Slide + fade", "Slide only", "Fade", "Zoom + fade", "Instant"][index]
                    fill: (page.win.draft.popupEffect ?? "slide") === modelData ? page.kit.sky : page.kit.paper
                    onClicked: {
                        page.win.setValue(page.win.draft, "popupEffect", modelData)
                        motionPreviewCard.replayDemo()
                    }
                }
            }
        }
    }
    CardBox {
        visible: page.subTab === 3
        heading: "Animation Speed"
        subtitle: "Applies across menus, popups, hover effects, drawers and Settings. Live audio and system meters continue updating."

        Row {
            width: parent.width; spacing: 12
            Repeater {
                model: [
                    { id: "Normal", desc: "Balanced snappy feel" },
                    { id: "Fast", desc: "Crisp & rapid (0.65×)" },
                    { id: "Slow", desc: "Relaxed & dramatic (1.65×)" },
                    { id: "Off", desc: "Instant, zero motion" }
                ]
                delegate: AbstractButton {
                    id: spCard
                    required property var modelData
                    readonly property bool active: (page.win.draft.animation ?? "Normal") === modelData.id
                    objectName: "motion-" + modelData.id
                    width: Math.floor((parent.width - 36) / 4); height: 78; padding: 0
                    onClicked: {
                        page.win.setValue(page.win.draft, "animation", modelData.id)
                        motionPreviewCard.replayDemo()
                    }
                    background: Rectangle {
                        radius: 11
                        color: spCard.active ? page.kit.yellow : spCard.hovered ? page.kit.highlight : page.kit.paper
                        border.width: spCard.active ? 3 : 2; border.color: page.kit.ink
                    }
                    contentItem: Item {
                        Column {
                            anchors.centerIn: parent; spacing: 3
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: spCard.modelData.id; font: page.kit.strongFont; color: spCard.active ? page.kit.onFill : page.kit.text }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: spCard.modelData.desc; font: page.kit.smallFont; color: spCard.active ? page.kit.onFill : page.kit.secondary }
                        }
                    }
                }
            }
        }
    }

    // ==================== SUB-TAB 4: WINDOWS APP THEME SYNC ====================
    Column {
        id: appSyncCol
        objectName: "appearance-appsync-panel"
        visible: page.subTab === 4
        width: parent.width
        spacing: 16

        FolderDialog {
            id: appSyncFolderPicker
            title: "Choose export folder"
            onAccepted: {
                if (!page.syncPathPickerTarget) return
                const p = Model.photoPath(selectedFolder).replace(/\//g, "\\")
                page.setAppSyncPath(page.syncPathPickerTarget, p)
                page.syncPathPickerTarget = ""
            }
        }

        CardBox {
            heading: "Export theme to Windows apps"
            subtitle: "Syncs your active Yasbrutalist theme (built-in, Custom, or Matugen wallpaper palette) to your selected Windows apps."

            Row {
                width: parent.width; spacing: 12
                Column {
                    width: parent.width - 66; spacing: 2
                    Text { text: "Auto-sync whenever theme changes"; font: page.kit.strongFont; color: page.kit.text }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "Automatically re-exports enabled apps whenever you switch palettes or Matugen extracts new wallpaper colors."
                        font: page.kit.smallFont; color: page.kit.secondary
                    }
                }
                BrutSwitch {
                    objectName: "appsync-auto-switch"
                    look: page.kit
                    anchors.verticalCenter: parent.verticalCenter
                    checked: page.tsCfg.autoSync
                    onClicked: page.setThemeSync({ autoSync: !checked })
                }
            }

            // Status banner
            Rectangle {
                visible: Shell.themeSync.statusMessage !== ""
                width: parent.width
                height: syncStatusTxt.implicitHeight + 20
                radius: 10
                color: Shell.themeSync.statusError ? page.kit.coral : page.kit.inset
                border.width: 2; border.color: page.kit.ink
                Text {
                    id: syncStatusTxt
                    x: 12; y: 10; width: parent.width - 24
                    wrapMode: Text.WordWrap
                    text: Shell.themeSync.statusMessage
                    font: page.kit.strongFont
                    color: Shell.themeSync.statusError ? page.kit.onFill : page.kit.text
                }
            }

            Flow {
                width: parent.width; spacing: 10
                Raised {
                    objectName: "appsync-export-btn"
                    look: page.kit; height: 34
                    label: Shell.themeSync.busy ? "Working…" : ("Export '" + Skin.current.name + "' now (" + page.tsCfg.targets.length + ")")
                    fill: page.kit.green
                    enabled: !Shell.themeSync.busy && page.tsCfg.targets.length > 0
                    onClicked: Shell.themeSync.exportTheme(Skin.current, page.tsCfg.targets, page.tsCfg.setTerminalDefault, page.tsCfg.paths, page.tsCfg.colors)
                }
                Raised {
                    objectName: "appsync-revert-btn"
                    look: page.kit; height: 34
                    label: "Revert selected"
                    fill: page.kit.coral
                    enabled: !Shell.themeSync.busy && page.tsCfg.targets.length > 0
                    onClicked: page.win.askConfirm(
                        "Revert exported app themes?",
                        "Remove Yasbrutalist theme files and customizations from the " + page.tsCfg.targets.length + " selected target(s)?",
                        "Revert",
                        () => Shell.themeSync.revertTargets(page.tsCfg.targets, page.tsCfg.paths)
                    )
                }
                Raised {
                    look: page.kit; height: 34
                    label: "Re-scan apps"
                    fill: page.kit.paper
                    enabled: !Shell.themeSync.busy
                    onClicked: Shell.themeSync.detect(page.tsCfg.paths)
                }
                Raised {
                    visible: Shell.themeSync.exportDir !== ""
                    look: page.kit; height: 34
                    label: "Open exports folder"
                    fill: page.kit.paper
                    onClicked: Shell.openLocalPath(Shell.themeSync.exportDir)
                }
            }
        }

        CardBox {
            heading: "Supported Windows apps"
            subtitle: "Detected apps appear first. Click Settings on any app to view or customize its export path, detection folder, and app-specific options."

            Column {
                width: parent.width; spacing: 8
                readonly property var sortedApps: {
                    const list = Shell.themeSync.apps || []
                    return list.slice().sort((a, b) => (b.detected ? 1 : 0) - (a.detected ? 1 : 0))
                }
                Repeater {
                    model: parent.sortedApps
                    delegate: Rectangle {
                        id: appRow
                        required property var modelData
                        readonly property string appId: modelData.id
                        readonly property bool selected: page.tsCfg.targets.includes(appId)
                        readonly property bool expanded: page.expandedSyncApp === appId
                        readonly property string customPathVal: page.tsCfg.paths?.[appId] ?? ""
                        readonly property string effectivePath: String(modelData.path || customPathVal || "")
                        readonly property var resEntry: (Shell.themeSync.lastResults || []).find(r => r && r.id === appId) ?? null
                        width: parent.width
                        height: appCardInner.implicitHeight + 20
                        radius: 10
                        color: selected ? page.kit.highlight : page.kit.inset
                        border.width: selected || expanded ? 2 : 1.5; border.color: page.kit.ink

                        Column {
                            id: appCardInner
                            x: 12; y: 10
                            width: parent.width - 24
                            spacing: 10

                            // Main summary row
                            Item {
                                width: parent.width
                                height: Math.max(40, appRowCol.implicitHeight)

                                Column {
                                    id: appRowCol
                                    width: parent.width - rowControls.width - 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2
                                    Row {
                                        spacing: 6
                                        Text { text: appRow.modelData.name; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                                        Tag { look: page.kit; fill: page.kit.paper; label: appRow.modelData.category || "App"; anchors.verticalCenter: parent.verticalCenter }
                                        Tag {
                                            look: page.kit
                                            fill: appRow.modelData.detected ? page.kit.green : page.kit.inset
                                            label: appRow.customPathVal ? "Custom path" : (appRow.modelData.detected ? "Detected" : "Not found")
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }
                                    Text {
                                        width: parent.width; wrapMode: Text.WordWrap
                                        text: appRow.resEntry ? ((appRow.resEntry.ok ? "✓ " : "✕ ") + appRow.resEntry.message) : (appRow.modelData.desc || "")
                                        font: page.kit.smallFont
                                        color: appRow.resEntry && !appRow.resEntry.ok ? page.kit.coral : page.kit.secondary
                                    }
                                    Text {
                                        visible: appRow.effectivePath !== ""
                                        width: parent.width; elide: Text.ElideMiddle
                                        text: "Export: " + appRow.effectivePath
                                        font.family: "Cascadia Mono"; font.pixelSize: 10; color: page.kit.secondary
                                    }
                                }

                                Row {
                                    id: rowControls
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    spacing: 8

                                    Raised {
                                        objectName: "appsync-config-" + appRow.appId
                                        look: page.kit; height: 28
                                        glyph: "\ue713"
                                        label: appRow.expanded ? "Done" : "Settings"
                                        fill: appRow.expanded ? page.kit.yellow : page.kit.paper
                                        onClicked: page.expandedSyncApp = appRow.expanded ? "" : appRow.appId
                                    }

                                    BrutSwitch {
                                        objectName: "appsync-target-" + appRow.appId
                                        look: page.kit
                                        anchors.verticalCenter: parent.verticalCenter
                                        checked: appRow.selected
                                        onClicked: page.toggleSyncTarget(appRow.appId)
                                    }
                                }
                            }

                            Loader {
                                width: parent.width
                                active: appRow.appId === "spicetify" && (appRow.selected || appRow.expanded)
                                visible: active
                                sourceComponent: SpicetifyInstructions { kit: page.kit }
                            }

                            // Per-app expandable settings drawer
                            Rectangle {
                                visible: appRow.expanded
                                width: parent.width
                                height: appDrawerCol.implicitHeight + 20
                                radius: 9
                                color: page.kit.face
                                border.width: 2; border.color: page.kit.ink

                                Column {
                                    id: appDrawerCol
                                    x: 12; y: 10
                                    width: parent.width - 24
                                    spacing: 10

                                    Loader {
                                        width: parent.width
                                        active: appRow.expanded
                                        sourceComponent: ExportColors {
                                            kit: page.kit
                                            appId: appRow.appId
                                            overrides: page.tsCfg.colors[appId] ?? ({})
                                            onEdited: values => {
                                                const colors = Object.assign({}, page.tsCfg.colors)
                                                colors[appId] = values
                                                page.setThemeSync({ colors })
                                            }
                                        }
                                    }

                                    // Custom export path / detection folder override
                                    Column {
                                        width: parent.width; spacing: 5
                                        Text {
                                            text: appRow.appId === "obsidian"
                                                ? "Obsidian vault folder (or CSS snippet path)"
                                                : "Custom export path / folder (overrides auto-detection)"
                                            font: page.kit.strongFont; color: page.kit.text
                                        }
                                        Row {
                                            width: parent.width; spacing: 8
                                            BrutField {
                                                id: customPathField
                                                objectName: "appsync-path-" + appRow.appId
                                                look: page.kit
                                                width: parent.width - browseAppBtn.width - (resetAppPathBtn.visible ? resetAppPathBtn.width + 16 : 8)
                                                placeholderText: appRow.modelData.path || "Auto-detect or enter custom path…"
                                                text: appRow.customPathVal
                                                onEditingFinished: page.setAppSyncPath(appRow.appId, text)
                                            }
                                            Raised {
                                                id: browseAppBtn
                                                look: page.kit; height: 34; width: 88
                                                label: "Browse…"; fill: page.kit.accent
                                                onClicked: {
                                                    page.syncPathPickerTarget = appRow.appId
                                                    appSyncFolderPicker.title = "Choose folder for " + appRow.modelData.name
                                                    appSyncFolderPicker.open()
                                                }
                                            }
                                            Raised {
                                                id: resetAppPathBtn
                                                visible: appRow.customPathVal !== ""
                                                look: page.kit; height: 34; width: 64
                                                label: "Auto"; fill: page.kit.paper
                                                onClicked: page.setAppSyncPath(appRow.appId, "")
                                            }
                                        }
                                    }

                                    // Windows Terminal specific per-app option
                                    Row {
                                        visible: appRow.appId === "windowsTerminal"
                                        width: parent.width; spacing: 10
                                        Column {
                                            width: parent.width - 64; spacing: 1
                                            Text { text: "Set 'Yasbrutalist' as default color scheme"; font: page.kit.strongFont; color: page.kit.text }
                                            Text {
                                                width: parent.width; wrapMode: Text.WordWrap
                                                text: "Updates profiles.defaults.colorScheme automatically (saves a .yasbrutalist.bak backup first)."
                                                font: page.kit.smallFont; color: page.kit.secondary
                                            }
                                        }
                                        BrutSwitch {
                                            look: page.kit
                                            anchors.verticalCenter: parent.verticalCenter
                                            checked: page.tsCfg.setTerminalDefault
                                            onClicked: page.setThemeSync({ setTerminalDefault: !checked })
                                        }
                                    }

                                    // Per-app quick actions
                                    Row {
                                        spacing: 8
                                        Raised {
                                            look: page.kit; height: 30
                                            label: "Export to " + appRow.modelData.name
                                            fill: page.kit.green
                                            enabled: !Shell.themeSync.busy
                                            onClicked: Shell.themeSync.exportTheme(Skin.current, [appRow.appId], page.tsCfg.setTerminalDefault, page.tsCfg.paths, page.tsCfg.colors)
                                        }
                                        Raised {
                                            look: page.kit; height: 30
                                            label: "Revert"
                                            fill: page.kit.coral
                                            enabled: !Shell.themeSync.busy
                                            onClicked: Shell.themeSync.revertTargets([appRow.appId], page.tsCfg.paths)
                                        }
                                        Raised {
                                            visible: appRow.effectivePath !== ""
                                            look: page.kit; height: 30
                                            label: "Open folder"
                                            fill: page.kit.paper
                                            onClicked: {
                                                const p = appRow.effectivePath
                                                const dir = /\.[a-zA-Z0-9]+$/.test(p) ? p.replace(/[\\/][^\\/]+$/, "") : p
                                                Shell.openLocalPath(dir)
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
