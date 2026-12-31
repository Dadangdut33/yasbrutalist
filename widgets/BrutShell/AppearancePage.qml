pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import "../BrutKit"
import "../BrutSkin"
import "Model.js" as Model

// DMS-inspired neo-brutalist Appearance settings page:
// - Live active palette summary banner
// - Clean sub-tabs: Themes | Wallpaper Colors (Matugen) | Backdrop & Popups | Motion
Column {
    id: page

    required property var win
    required property Look kit

    property int subTab: 0
    property string themeFilter: "all"

    readonly property var mCfg: Model.matugenSettings(win.draft)
    readonly property var bCfg: Model.backdropSettings(win.draft)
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
                color: Skin.current.accent; border.width: 2; border.color: page.kit.ink
                Text { anchors.centerIn: parent; text: "\ue790"; font.family: page.kit.iconFont.family; font.pixelSize: 22; color: page.kit.onFill }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Row {
                    spacing: 8
                    Text { text: Skin.current.name; font: page.kit.titleFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                    Tag { look: page.kit; fill: page.kit.yellow; label: Skin.isDark ? "Dark" : "Light" }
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
                            color: Skin.current[modelData] ?? Skin.current.accent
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
                    { icon: "\ue74c", label: "Backdrop & Popups" },
                    { icon: "\ue945", label: "Motion" }
                ]
                delegate: AbstractButton {
                    id: aTab
                    required property var modelData
                    required property int index
                    readonly property bool active: page.subTab === index
                    objectName: "appearance-subtab-" + index
                    width: Math.floor((parent.width - 18) / 4)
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

        Row {
            spacing: 8
            Repeater {
                model: [
                    { id: "all", label: "All" },
                    { id: "dynamic", label: "Dynamic" },
                    { id: "classic", label: "Classic & Editorial" },
                    { id: "developer", label: "Developer" }
                ]
                delegate: Raised {
                    required property var modelData
                    look: page.kit; height: 28
                    label: modelData.label
                    fill: page.themeFilter === modelData.id ? page.kit.yellow : page.kit.paper
                    onClicked: page.themeFilter = modelData.id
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
                    readonly property bool active: Skin.currentId === modelData.id
                    width: Math.floor((parent.width - 12) / 2)
                    height: 70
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
                        x: 12; y: 10; width: parent.width - 24; spacing: 8
                        Text {
                            width: parent.width - (activeTag.visible ? 74 : 0)
                            text: tCard.modelData.name
                            font: page.kit.strongFont; color: page.kit.text
                            elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter
                        }
                        Rectangle {
                            id: activeTag
                            visible: tCard.active
                            width: 62; height: 20; radius: 5
                            color: page.kit.yellow; border.width: 1; border.color: page.kit.ink
                            Text { anchors.centerIn: parent; text: "Active"; font: page.kit.smallFont; color: page.kit.onFill }
                        }
                    }

                    Row {
                        x: 12; y: 40; spacing: 6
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
    CardBox {
        visible: page.subTab === 1
        heading: "Wallpaper Colors (Matugen)"
        subtitle: "Automatically extracts a Material You color palette from your wallpaper."
        Component.onCompleted: if (!Shell.matugen.checked) Shell.matugen.check(page.mCfg.monitor)

        Row {
            width: parent.width; height: 38; spacing: 12
            Column {
                width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                Text { text: "Auto-generate palette on wallpaper change"; font: page.kit.strongFont; color: page.kit.text }
                Text { text: "Runs matugen whenever the chosen monitor's wallpaper updates."; font: page.kit.smallFont; color: page.kit.secondary }
            }
            BrutSwitch {
                objectName: "matugen-enabled"
                look: page.kit; anchors.verticalCenter: parent.verticalCenter
                checked: page.mCfg.enabled
                onClicked: page.setMatugen({ enabled: !page.mCfg.enabled }, false)
            }
        }

        Column {
            width: parent.width; spacing: 8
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

        Row {
            width: parent.width; spacing: 10
            Text { width: 120; text: "Color mode"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
            Repeater {
                model: Model.matugenModes
                delegate: Raised {
                    required property string modelData
                    objectName: "matugen-mode-" + modelData
                    look: page.kit; height: 32; width: 92
                    label: page.win.friendly(modelData)
                    fill: page.mCfg.mode === modelData ? page.kit.yellow : page.kit.paper
                    onClicked: page.setMatugen({ mode: modelData }, true)
                }
            }
        }

        Column {
            width: parent.width; spacing: 8
            Text { text: "Scheme (auto-regenerates immediately)"; font: page.kit.strongFont; color: page.kit.text }
            Flow {
                width: parent.width; spacing: 8
                Repeater {
                    model: Model.matugenSchemes
                    delegate: Raised {
                        required property var modelData
                        objectName: "matugen-scheme-" + modelData.id
                        look: page.kit; height: 30
                        label: modelData.name
                        fill: page.mCfg.scheme === modelData.id ? page.kit.accent : page.kit.paper
                        onClicked: page.setMatugen({ scheme: modelData.id }, true)
                    }
                }
            }
        }

        Row {
            spacing: 10
            Raised {
                objectName: "matugen-generate"
                look: page.kit; height: 36; glyph: "\ue790"
                label: Shell.matugen.busy ? "Generating…" : "Generate from wallpaper now"
                fill: page.kit.green; enabled: !Shell.matugen.busy
                onClicked: Shell.matugen.generate("", page.mCfg.scheme, page.mCfg.mode, true, page.mCfg.monitor)
            }
            Raised {
                look: page.kit; height: 36; glyph: "\ue91b"; label: "Open Wallpapers"
                onClicked: page.win.page = 7
            }
        }

        Text {
            visible: Shell.matugen.status !== ""
            width: parent.width; wrapMode: Text.WordWrap
            text: Shell.matugen.status
            font: page.kit.smallFont; color: page.kit.secondary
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
        heading: "Widget popups"
        subtitle: "Choose how panels enter and leave the bar. Slide follows the edge of each bar."
        Row {
            width: parent.width; spacing: 12
            Repeater {
                model: Model.popupEffects
                delegate: Raised {
                    required property string modelData
                    required property int index
                    objectName: "popup-motion-" + modelData
                    look: page.kit
                    width: Math.floor((parent.width - 36) / 4); height: 42
                    label: ["Slide + fade", "Fade", "Zoom + fade", "Instant"][index]
                    fill: (page.win.draft.popupEffect ?? "slide") === modelData ? page.kit.sky : page.kit.paper
                    onClicked: page.win.setValue(page.win.draft, "popupEffect", modelData)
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
                    onClicked: page.win.setValue(page.win.draft, "animation", modelData.id)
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
}
