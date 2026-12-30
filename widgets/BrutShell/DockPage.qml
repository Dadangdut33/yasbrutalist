pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import "../BrutKit"
import "../BrutSkin"
import "Model.js" as Model

// DMS-inspired neo-brutalist Dock settings page:
// - Top Status & Windows Taskbar Hiding card (Item 4)
// - Sub-tabs: General & Behavior | Previews & Processes (Item 6) | Appearance
Column {
    id: page
    objectName: "dock-page"

    required property var win
    required property Look kit

    property int subTab: (win.draft.dock?.taskbarMode === "windhawk") ? 4 : 0
    property string copiedTag: ""
    readonly property var dock: win.draft.dock
    readonly property var tbSettings: dock.settings?.Taskbar ?? ({})
    readonly property var whCfg: Model.windhawkSettings(win.draft)
    readonly property bool usingWindhawk: whCfg.taskbarMode === "windhawk"
    readonly property var whPreviewColors: {
        if (whCfg.colorMode === "paper")
            return { paper: "#F7F4EE", face: "#FFFFFF", ink: "#141210", accent: "#6F88FF", yellow: "#FFD23F", text: "#141210" }
        if (whCfg.colorMode === "night")
            return { paper: "#18171C", face: "#23212A", ink: "#0B0A0D", accent: "#8DA4FF", yellow: "#F6C945", text: "#F7F1E8" }
        return {
            paper: String(Skin.current.paper),
            face: String(Skin.current.face),
            ink: String(Skin.current.ink),
            accent: String(Skin.current.accent),
            yellow: String(Skin.current.yellow),
            text: String(Skin.current.text)
        }
    }
    readonly property string windhawkJson: Model.buildWindhawkJson(whCfg, Skin.current)

    spacing: 16

    TextEdit { id: clipHelper; visible: false }
    Timer { id: copyReset; interval: 1800; onTriggered: page.copiedTag = "" }

    function copySnippet(tag, content) {
        if (!content) return
        clipHelper.text = content
        clipHelper.selectAll()
        clipHelper.copy()
        copiedTag = tag
        copyReset.restart()
    }

    function setTaskbarMode(mode) {
        const isWh = mode === "windhawk"
        dock.taskbarMode = isWh ? "windhawk" : "dock"
        if (isWh) {
            dock.enabled = false
            dock.hideWindowsTaskbar = false
            Shell.restoreWindowsTaskbar()
            subTab = 4
        } else if (subTab === 4) {
            subTab = 0
        }
        win.refresh()
    }

    function setWindhawk(key, val) {
        if (!dock.windhawk) {
            const base = Model.windhawkSettings(win.draft)
            dock.windhawk = {
                preset: base.preset, colorMode: base.colorMode, radius: base.radius,
                borderWidth: base.borderWidth, hardShadow: base.hardShadow,
                height: base.height, bottomMargin: base.bottomMargin,
                showTray: base.showTray, showWidgets: base.showWidgets, showSearch: base.showSearch
            }
        }
        dock.windhawk[key] = val
        if (key === "preset") {
            dock.windhawk.radius = val === "pill" ? 20 : val === "strip" ? 0 : 12
            dock.windhawk.bottomMargin = val === "strip" ? 0 : 6
        }
        win.refresh()
    }

    function setTaskbar(key, val) {
        if (!dock.settings) dock.settings = {}
        if (!dock.settings.Taskbar) dock.settings.Taskbar = {}
        win.setValue(dock.settings.Taskbar, key, val)
    }

    function tbVal(key, fallback) {
        return tbSettings[key] !== undefined ? tbSettings[key] : fallback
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

    // ==================== 1. TASKBAR / DOCK MODE CHOOSER + MASTER CONTROLS ====================
    CardBox {
        heading: "Taskbar & Dock Mode"
        subtitle: "Use Yasbrutalist's built-in floating dock, or keep the native Windows 11 taskbar and style it to match using Windhawk."

        Row {
            width: parent.width; spacing: 12
            Repeater {
                model: [
                    { id: "dock", icon: "\ue8a1", title: "Yasbrutalist Dock", desc: "Built-in YASB dock with launcher, Aero Peek & live process stats" },
                    { id: "windhawk", icon: "\ue790", title: "Windows 11 Taskbar + Windhawk", desc: "Keep native Windows taskbar & apply our neo-brutalist Taskbar Styler mod" }
                ]
                delegate: AbstractButton {
                    id: modeCard
                    required property var modelData
                    readonly property bool active: page.whCfg.taskbarMode === modelData.id
                    objectName: "dock-mode-" + modelData.id
                    width: Math.floor((parent.width - 12) / 2); height: 78; padding: 0
                    onClicked: page.setTaskbarMode(modelData.id)
                    background: Rectangle {
                        radius: 11
                        color: modeCard.active ? page.kit.yellow : modeCard.hovered ? page.kit.highlight : page.kit.paper
                        border.width: modeCard.active ? 3 : 2; border.color: page.kit.ink
                    }
                    contentItem: Item {
                        Row {
                            anchors { fill: parent; margins: 12 }
                            spacing: 12
                            Rectangle {
                                width: 40; height: 40; radius: 9; anchors.verticalCenter: parent.verticalCenter
                                color: modeCard.active ? page.kit.face : page.kit.inset
                                border.width: 2; border.color: page.kit.ink
                                Text {
                                    anchors.centerIn: parent
                                    text: modeCard.modelData.icon
                                    font.family: page.kit.iconFont.family; font.pixelSize: 18
                                    color: page.kit.text
                                }
                            }
                            Column {
                                width: parent.width - 54; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    text: modeCard.modelData.title
                                    font: page.kit.strongFont
                                    color: modeCard.active ? page.kit.onFill : page.kit.text
                                }
                                Text {
                                    width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                                    text: modeCard.modelData.desc
                                    font: page.kit.smallFont
                                    color: modeCard.active ? page.kit.onFill : page.kit.secondary
                                }
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            width: parent.width; height: 2; color: page.kit.ink; opacity: 0.25
        }

        // Native Windhawk status banner when Windhawk mode is selected
        Rectangle {
            visible: page.usingWindhawk
            width: parent.width; height: whBanner.implicitHeight + 20; radius: 11
            color: page.kit.inset; border.width: 2; border.color: page.kit.ink
            Row {
                id: whBanner
                x: 14; y: 10; width: parent.width - 28; spacing: 12
                Column {
                    width: parent.width - 210; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { text: "Native Windows 11 Taskbar mode active"; font: page.kit.strongFont; color: page.kit.text }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "Yasbrutalist Dock and native taskbar hiding are off. Configure and copy your Windhawk Windows 11 Taskbar Styler JSON below."
                        font: page.kit.smallFont; color: page.kit.secondary
                    }
                }
                Raised {
                    look: page.kit; height: 32; anchors.verticalCenter: parent.verticalCenter
                    glyph: "\ue777"; label: "Restore taskbar now"
                    fill: page.kit.paper
                    onClicked: Shell.restoreWindowsTaskbar()
                }
            }
        }

        Column {
            visible: !page.usingWindhawk
            width: parent.width; spacing: 12

            ToggleRow {
                objName: "toggle-enabled"
                title: "Enable Yasbrutalist Dock"
                desc: "Centered floating dock for pinned apps, running windows, launcher, Aero Peek, and live process previews."
                checked: !!page.dock.enabled
                onToggled: v => {
                    page.dock.enabled = v
                    if (!v) {
                        page.dock.hideWindowsTaskbar = false
                        Shell.restoreWindowsTaskbar()
                    }
                    page.win.refresh()
                }
            }

            // Item 4: Hide original Windows taskbar toggle + safety restore button
            Rectangle {
                width: parent.width
                height: winTbCol.implicitHeight + 22
                radius: 11
                color: page.dock.hideWindowsTaskbar ? page.kit.yellow : page.kit.inset
                border.width: 2; border.color: page.kit.ink

                Column {
                    id: winTbCol
                    x: 14; y: 11
                    width: parent.width - 28
                    spacing: 8

                    Row {
                        width: parent.width; height: 38; spacing: 12
                        Column {
                            width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                            Text {
                                text: "Hide original Windows taskbar"
                                font: page.kit.strongFont
                                color: page.dock.hideWindowsTaskbar ? page.kit.onFill : page.kit.text
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: "Hides Windows' native taskbar while this dock is active. Automatically restored on disable or exit."
                                font: page.kit.smallFont
                                color: page.dock.hideWindowsTaskbar ? page.kit.onFill : page.kit.secondary
                            }
                        }
                        BrutSwitch {
                            objectName: "toggle-hideWindowsTaskbar"
                            look: page.kit; anchors.verticalCenter: parent.verticalCenter
                            enabled: !!page.dock.enabled
                            checked: !!page.dock.hideWindowsTaskbar
                            onClicked: page.win.setValue(page.dock, "hideWindowsTaskbar", !checked)
                        }
                    }

                    Row {
                        spacing: 8
                        Raised {
                            objectName: "restore-win-taskbar"
                            look: page.kit; height: 28
                            glyph: "\ue777"
                            label: "Restore Windows taskbar now"
                            fill: page.kit.paper
                            onClicked: Shell.restoreWindowsTaskbar()
                        }
                        Text {
                            visible: !page.dock.enabled
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Enable the dock above first to use taskbar hiding."
                            font: page.kit.smallFont; color: page.kit.secondary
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
                    { icon: "\ue8a1", label: "Position" },
                    { icon: "\ue721", label: "Launcher" },
                    { icon: "\ue9d9", label: "Previews" },
                    { icon: "\ue790", label: "Appearance" },
                    { icon: "\ue943", label: "Windhawk" }
                ]
                delegate: AbstractButton {
                    id: dTab
                    required property var modelData
                    required property int index
                    readonly property bool active: page.subTab === index
                    objectName: "dock-subtab-" + index
                    width: Math.floor((parent.width - 24) / 5)
                    height: parent.height
                    onClicked: page.subTab = index
                    background: Rectangle {
                        radius: 8
                        color: dTab.active ? page.kit.yellow : dTab.hovered ? page.kit.highlight : "transparent"
                        border.width: dTab.active ? 2 : 0; border.color: page.kit.ink
                    }
                    contentItem: Item {
                        anchors.fill: parent
                        Row {
                            anchors.centerIn: parent; spacing: 5
                            Text { anchors.verticalCenter: parent.verticalCenter; text: dTab.modelData.icon; font.family: page.kit.iconFont.family; font.pixelSize: 13; color: dTab.active ? page.kit.onFill : page.kit.text }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: dTab.modelData.label; font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black; color: dTab.active ? page.kit.onFill : page.kit.text }
                        }
                    }
                }
            }
        }
    }

    // ==================== SUB-TAB 0: POSITION & BEHAVIOR ====================
    Column {
        visible: page.subTab === 0
        width: parent.width; spacing: 16

        CardBox {
            heading: "Placement"
            Row {
                width: parent.width; spacing: 12
                Repeater {
                    model: Model.edges
                    delegate: AbstractButton {
                        id: deCard
                        required property string modelData
                        readonly property bool active: page.dock.edge === modelData
                        objectName: "dock-edge-" + modelData
                        width: Math.floor((parent.width - 36) / 4); height: 96
                        onClicked: page.win.setValue(page.dock, "edge", modelData)
                        background: Rectangle {
                            radius: 11
                            color: deCard.active ? page.kit.yellow : deCard.hovered ? page.kit.highlight : page.kit.paper
                            border.width: deCard.active ? 3 : 2; border.color: page.kit.ink
                        }
                        contentItem: Item {
                            anchors.fill: parent
                            Column {
                                anchors.centerIn: parent; spacing: 8
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 66; height: 42; radius: 6
                                    color: page.kit.paper; border.width: 2; border.color: page.kit.ink
                                    Rectangle {
                                        radius: 4
                                        color: deCard.active ? page.kit.accent : page.kit.secondary
                                        border.width: 1; border.color: page.kit.ink
                                        x: deCard.modelData === "right" ? parent.width - 11 : deCard.modelData === "left" ? 3 : 15
                                        y: deCard.modelData === "bottom" ? parent.height - 11 : deCard.modelData === "top" ? 3 : 9
                                        width: deCard.modelData === "left" || deCard.modelData === "right" ? 8 : parent.width - 30
                                        height: deCard.modelData === "top" || deCard.modelData === "bottom" ? 8 : parent.height - 18
                                    }
                                }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: page.win.friendly(deCard.modelData); font: page.kit.strongFont; color: deCard.active ? page.kit.onFill : page.kit.text }
                            }
                        }
                    }
                }
            }

            Column {
                width: parent.width; spacing: 6
                Text { text: "Display"; font: page.kit.smallFont; color: page.kit.secondary }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: page.win.monitors
                        delegate: Raised {
                            required property string modelData
                            look: page.kit; height: 32
                            label: page.win.pretty(modelData)
                            fill: page.dock.screen === modelData ? page.kit.yellow : page.kit.paper
                            onClicked: page.win.setValue(page.dock, "screen", modelData)
                        }
                    }
                }
            }

            Row {
                width: parent.width; height: 36; spacing: 12
                Text { width: parent.width - 280; text: "Auto-hide mode"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Repeater {
                        model: Model.hideModes
                        delegate: Raised {
                            required property string modelData
                            look: page.kit; height: 32
                            label: page.win.friendly(modelData)
                            fill: (page.dock.autoHide ?? "never") === modelData ? page.kit.yellow : page.kit.paper
                            onClicked: page.win.setValue(page.dock, "autoHide", modelData)
                        }
                    }
                }
            }
        }

        CardBox {
            heading: "App & Mouse Behavior"
            ToggleRow {
                objName: "dock-only-screen"
                title: "Only show apps from this display"
                desc: "Filter dock icons to windows open on the dock's own monitor."
                checked: !!page.tbVal("onlyThisScreen", true)
                onToggled: v => page.setTaskbar("onlyThisScreen", v)
            }
            ToggleRow {
                objName: "dock-grouping"
                title: "Group windows by app"
                desc: "Combine multiple windows of the same program under one dock icon."
                checked: !!page.tbVal("grouping", true)
                onToggled: v => page.setTaskbar("grouping", v)
            }
            ToggleRow {
                title: "Show window count badge"
                desc: "Displays a small yellow number when an app has 2 or more open windows."
                checked: !!page.tbVal("showCount", true)
                onToggled: v => page.setTaskbar("showCount", v)
            }
            ToggleRow {
                title: "Show active app indicator"
                desc: "Highlights running and focused apps with a pill underline."
                checked: !!page.tbVal("showIndicator", true)
                onToggled: v => page.setTaskbar("showIndicator", v)
            }
            Row {
                width: parent.width; height: 36; spacing: 12
                Text { width: parent.width - 336; text: "Middle-click action"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Repeater {
                        model: [
                            { id: "launch", label: "New instance" },
                            { id: "close", label: "Close window" },
                            { id: "none", label: "None" }
                        ]
                        delegate: Raised {
                            required property var modelData
                            look: page.kit; height: 30
                            label: modelData.label
                            fill: page.tbVal("middleClick", "launch") === modelData.id ? page.kit.yellow : page.kit.paper
                            onClicked: page.setTaskbar("middleClick", modelData.id)
                        }
                    }
                }
            }
        }
    }

    // ==================== SUB-TAB 1: LAUNCHER & EVERYTHING SEARCH (Item 15) ====================
    Column {
        visible: page.subTab === 1
        width: parent.width; spacing: 16

        CardBox {
            heading: "Dock App Launcher"
            subtitle: "Place the App & Everything Launcher button directly in your dock and choose where it sits."

            ToggleRow {
                objName: "dock-launcher-enabled"
                title: "Show App Launcher button in Dock"
                desc: "Adds a dedicated launcher button to the dock for searching apps, files, calculator and system actions."
                checked: !!page.tbVal("launcherEnabled", true)
                onToggled: v => page.setTaskbar("launcherEnabled", v)
            }

            Column {
                width: parent.width; spacing: 8
                Text { text: "Launcher position in Dock"; font: page.kit.strongFont; color: page.kit.text }
                Row {
                    width: parent.width; spacing: 12
                    Repeater {
                        model: [
                            { id: "start", label: "Start (Left / Top)", pos: 0 },
                            { id: "center", label: "Center (Between apps)", pos: 1 },
                            { id: "end", label: "End (Right / Bottom)", pos: 2 }
                        ]
                        delegate: AbstractButton {
                            id: lpCard
                            required property var modelData
                            readonly property bool active: page.tbVal("launcherPosition", "start") === modelData.id
                            objectName: "dock-launcher-pos-" + modelData.id
                            width: Math.floor((parent.width - 24) / 3); height: 92
                            enabled: !!page.tbVal("launcherEnabled", true)
                            opacity: enabled ? 1 : 0.45
                            onClicked: page.setTaskbar("launcherPosition", modelData.id)
                            background: Rectangle {
                                radius: 11
                                color: lpCard.active ? page.kit.yellow : lpCard.hovered ? page.kit.highlight : page.kit.paper
                                border.width: lpCard.active ? 3 : 2; border.color: page.kit.ink
                            }
                            contentItem: Item {
                                anchors.fill: parent
                                Column {
                                    anchors.centerIn: parent; spacing: 8
                                    // Mini dock strip showing launcher icon placement
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 96; height: 28; radius: 7
                                        color: page.kit.paper; border.width: 2; border.color: page.kit.ink
                                        Row {
                                            anchors.centerIn: parent; spacing: 5
                                            Rectangle {
                                                visible: lpCard.modelData.pos === 0
                                                width: 14; height: 14; radius: 4
                                                color: page.kit.accent; border.width: 1.5; border.color: page.kit.ink
                                            }
                                            Rectangle { width: 12; height: 12; radius: 3; color: page.kit.secondary; opacity: 0.7; anchors.verticalCenter: parent.verticalCenter }
                                            Rectangle { width: 12; height: 12; radius: 3; color: page.kit.secondary; opacity: 0.7; anchors.verticalCenter: parent.verticalCenter }
                                            Rectangle {
                                                visible: lpCard.modelData.pos === 1
                                                width: 14; height: 14; radius: 4
                                                color: page.kit.accent; border.width: 1.5; border.color: page.kit.ink
                                            }
                                            Rectangle { width: 12; height: 12; radius: 3; color: page.kit.secondary; opacity: 0.7; anchors.verticalCenter: parent.verticalCenter }
                                            Rectangle { width: 12; height: 12; radius: 3; color: page.kit.secondary; opacity: 0.7; anchors.verticalCenter: parent.verticalCenter }
                                            Rectangle {
                                                visible: lpCard.modelData.pos === 2
                                                width: 14; height: 14; radius: 4
                                                color: page.kit.accent; border.width: 1.5; border.color: page.kit.ink
                                            }
                                        }
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: lpCard.modelData.label
                                        font.family: page.kit.smallFont.family
                                        font.pixelSize: page.kit.smallFont.pixelSize
                                        font.weight: Font.Bold
                                        color: lpCard.active ? page.kit.onFill : page.kit.text
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Row {
                spacing: 10
                Raised {
                    objectName: "dock-test-launcher"
                    look: page.kit; height: 34
                    glyph: "\ue721"; label: "Open App Launcher"
                    fill: page.kit.green
                    onClicked: Shell.openLauncher(Qt.application.screens[0]?.name ?? "")
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Tip: bind a global hotkey under Hotkeys → App Launcher (default Alt+Shift+Space)."
                    font: page.kit.smallFont; color: page.kit.secondary
                }
            }
        }

        CardBox {
            heading: "Everything Search Integration"
            subtitle: "Search files and folders instantaneously using voidtools Everything alongside installed apps, calculator, and system commands."

            ToggleRow {
                objName: "dock-everything-enable"
                title: "Enable Everything file search in Launcher"
                desc: "Query files directly in the launcher (or prefix with / for files-only mode)."
                checked: !!page.tbVal("everythingSearch", true)
                onToggled: v => page.setTaskbar("everythingSearch", v)
            }

            Row {
                width: parent.width; height: 36; spacing: 12
                Text { width: 180; text: "File search backend"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    Repeater {
                        model: [
                            { id: "auto", label: "Auto (Everything → Disk)" },
                            { id: "everything", label: "Everything only" },
                            { id: "disk", label: "Windows Disk" }
                        ]
                        delegate: Raised {
                            required property var modelData
                            objectName: "dock-ev-backend-" + modelData.id
                            look: page.kit; height: 30
                            label: modelData.label
                            fill: page.tbVal("everythingBackend", "auto") === modelData.id ? page.kit.yellow : page.kit.paper
                            onClicked: page.setTaskbar("everythingBackend", modelData.id)
                        }
                    }
                }
            }
        }
    }

    // ==================== SUB-TAB 2: PREVIEWS & PROCESSES (Item 6) ====================
    Column {
        visible: page.subTab === 2
        width: parent.width; spacing: 16

        CardBox {
            heading: "Live Window Previews & Process Stats"
            subtitle: "Hover any running app in the dock to inspect live DWM thumbnails and real-time CPU, RAM, GPU and process counts."

            // Live neo-brutalist preview mockup
            Rectangle {
                width: parent.width; height: 196; radius: 12
                color: page.kit.inset; border.width: 2; border.color: page.kit.ink

                Rectangle {
                    anchors.centerIn: parent
                    width: 244; height: page.tbVal("showProcessStats", true) ? 168 : 122
                    radius: 11; color: page.kit.face; border.width: 2; border.color: page.kit.ink
                    opacity: page.tbVal("preview", true) ? 1 : 0.4

                    Row {
                        x: 10; y: 8; spacing: 6
                        Text { text: "\ue756"; font.family: page.kit.iconFont.family; font.pixelSize: 13; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: "PowerShell"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Rectangle {
                        x: 10; y: 32; width: parent.width - 20; height: 78; radius: 7
                        color: "#1e1e2e"; border.width: 2; border.color: page.kit.ink
                        Text { x: 8; y: 8; text: "PS W:\\> yasbc status\n● 2 monitors · ready"; font.family: "Cascadia Mono"; font.pixelSize: 10; color: "#a6e3a1" }
                    }
                    Rectangle {
                        visible: !!page.tbVal("showProcessStats", true)
                        x: 10; y: 117; width: parent.width - 20; height: 42; radius: 7
                        color: page.kit.accent; border.width: 2; border.color: page.kit.ink
                        Text {
                            anchors { fill: parent; margins: 4 }
                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                            wrapMode: Text.WordWrap
                            text: "CPU: 0.4% · RAM: 126 MB · GPU: 0.0% · 5 processes"
                            font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Bold
                            color: page.kit.onFill
                        }
                    }
                }
            }

            ToggleRow {
                objName: "dock-preview-enable"
                title: "Show live window previews on hover"
                desc: "Displays DWM window thumbnails when resting the pointer on a running dock icon."
                checked: !!page.tbVal("preview", true)
                onToggled: v => page.setTaskbar("preview", v)
            }

            ToggleRow {
                objName: "dock-process-stats"
                title: "Show process stats pill (CPU · RAM · GPU · processes)"
                desc: "Measures live resource usage for the hovered application only while the preview is open."
                checked: !!page.tbVal("showProcessStats", true)
                onToggled: v => page.setTaskbar("showProcessStats", v)
            }

            ToggleRow {
                title: "Aero Peek on preview card hover"
                desc: "Fades other windows to spotlight the hovered window preview."
                checked: !!page.tbVal("peek", true)
                onToggled: v => page.setTaskbar("peek", v)
            }

            Row {
                width: parent.width; spacing: 12; height: 34
                Text { width: 180; text: "Preview card width"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Repeater {
                        model: [200, 240, 280, 320]
                        delegate: Raised {
                            required property int modelData
                            look: page.kit; height: 30
                            label: modelData + " px"
                            fill: page.tbVal("previewWidth", 240) === modelData ? page.kit.yellow : page.kit.paper
                            onClicked: page.setTaskbar("previewWidth", modelData)
                        }
                    }
                }
            }

            Row {
                width: parent.width; spacing: 12; height: 34
                Text { width: 180; text: "Hover delay"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Repeater {
                        model: [150, 300, 400, 600]
                        delegate: Raised {
                            required property int modelData
                            look: page.kit; height: 30
                            label: modelData + " ms"
                            fill: page.tbVal("previewDelay", 300) === modelData ? page.kit.yellow : page.kit.paper
                            onClicked: page.setTaskbar("previewDelay", modelData)
                        }
                    }
                }
            }
        }
    }

    // ==================== SUB-TAB 3: APPEARANCE ====================
    Column {
        visible: page.subTab === 3
        width: parent.width; spacing: 16

        CardBox {
            heading: "Size & Proportions"
            Row {
                width: parent.width; height: 34; spacing: 12
                Text { width: 160; text: "Icon size"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Repeater {
                        model: [16, 20, 24, 28, 32]
                        delegate: Raised {
                            required property int modelData
                            look: page.kit; height: 30
                            label: modelData + " px"
                            fill: page.tbVal("iconSize", 24) === modelData ? page.kit.yellow : page.kit.paper
                            onClicked: page.setTaskbar("iconSize", modelData)
                        }
                    }
                }
            }

            Row {
                width: parent.width; height: 34; spacing: 12
                Text { width: 160; text: "Dock thickness · " + (page.dock.thickness ?? 56) + " px"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    width: parent.width - 174; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: Model.minThickness; to: Model.maxThickness; stepSize: 1
                    value: page.dock.thickness ?? 56
                    onMoved: page.win.setValue(page.dock, "thickness", Math.round(value))
                }
            }

            Row {
                width: parent.width; height: 34; spacing: 12
                Text { width: 160; text: "Outer gap · " + (page.dock.gap ?? 6) + " px"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    width: parent.width - 174; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 0; to: 32; stepSize: 1
                    value: page.dock.gap ?? 6
                    onMoved: page.win.setValue(page.dock, "gap", Math.round(value))
                }
            }

            Row {
                width: parent.width; height: 34; spacing: 12
                Text { width: 160; text: "Corner radius · " + (page.dock.radius ?? 12) + " px"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    width: parent.width - 174; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 0; to: 32; stepSize: 1
                    value: page.dock.radius ?? 12
                    onMoved: page.win.setValue(page.dock, "radius", Math.round(value))
                }
            }
        }

        CardBox {
            heading: "Dock Colors"
            Repeater {
                model: [
                    { key: "color", caption: "Dock background", fallback: "paper" },
                    { key: "borderColor", caption: "Dock outline / border", fallback: "ink" }
                ]
                delegate: Column {
                    id: dCol
                    required property var modelData
                    readonly property string chosen: page.dock[modelData.key] ?? ""
                    width: parent.width; spacing: 8
                    Text { text: dCol.modelData.caption; font: page.kit.strongFont; color: page.kit.text }
                    Flow {
                        width: parent.width; spacing: 6
                        Raised {
                            look: page.kit; height: 26; width: 62; label: "Auto"
                            fill: dCol.chosen === "" ? page.kit.yellow : page.kit.paper
                            onClicked: { delete page.dock[dCol.modelData.key]; page.win.refresh() }
                        }
                        Repeater {
                            model: Model.colors
                            delegate: AbstractButton {
                                required property string modelData
                                width: 26; height: 26
                                ToolTip.visible: hovered; ToolTip.text: modelData; ToolTip.delay: 250
                                onClicked: page.win.setValue(page.dock, dCol.modelData.key, modelData)
                                background: Rectangle {
                                    radius: 6
                                    color: Model.resolvedColor(Skin.current, modelData, dCol.modelData.fallback)
                                    border.color: page.kit.ink
                                    border.width: dCol.chosen === modelData ? 3 : parent.hovered ? 2 : 1
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ==================== SUB-TAB 4: WINDHAWK WINDOWS 11 TASKBAR STYLER ====================
    Column {
        visible: page.subTab === 4
        width: parent.width; spacing: 16

        // 1. Live Taskbar Preview + Style Preset Selector
        CardBox {
            heading: "Windhawk — Windows 11 Taskbar Styler"
            subtitle: "Prefer Windows 11's native taskbar instead of the YASB dock? Pick a matching neo-brutalist style below and paste the generated mod config into Windhawk."

            // Live miniature Windows 11 taskbar preview
            Rectangle {
                width: parent.width; height: 112; radius: 12
                color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                clip: true

                // Subtle wallpaper grid accent
                Row {
                    anchors { top: parent.top; left: parent.left; margins: 10 }
                    spacing: 6
                    Tag { look: page.kit; label: "LIVE PREVIEW"; fill: page.kit.yellow }
                    Tag {
                        look: page.kit
                        label: (Model.windhawkPresets.find(p => p.id === page.whCfg.preset)?.name ?? "Floating") + " · " + page.whCfg.height + " px"
                        fill: page.kit.paper
                    }
                }

                // Taskbar surface preview (left Widgets island + centered Dock + right Tray/Clock island)
                Item {
                    id: whMockStage
                    readonly property bool isStrip: page.whCfg.preset === "strip"
                    readonly property bool isAcrylic: page.whCfg.preset === "acrylic"
                    readonly property int mockH: Math.round(page.whCfg.height * 0.92)
                    anchors {
                        left: parent.left; right: parent.right; bottom: parent.bottom
                        leftMargin: isStrip ? 2 : 12; rightMargin: isStrip ? 2 : 12
                        bottomMargin: isStrip ? 2 : Math.max(4, Math.round(page.whCfg.bottomMargin * 1.1) + 4)
                    }
                    height: mockH

                    // Left: Optional Windows Widgets island
                    Item {
                        visible: page.whCfg.showWidgets && !whMockStage.isStrip
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        width: 68; height: parent.height
                        Rectangle {
                            visible: page.whCfg.hardShadow
                            x: 3; y: 3; width: parent.width; height: parent.height
                            radius: page.whCfg.radius; color: page.whPreviewColors.ink
                        }
                        Rectangle {
                            anchors.fill: parent; radius: page.whCfg.radius
                            color: whMockStage.isAcrylic ? Qt.alpha(page.whPreviewColors.paper, 0.78) : page.whPreviewColors.paper
                            border.width: page.whCfg.borderWidth; border.color: page.whPreviewColors.ink
                            Row {
                                anchors.centerIn: parent; spacing: 4
                                Text { text: "\ue753"; font.family: page.kit.iconFont.family; font.pixelSize: 13; color: page.whPreviewColors.accent; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "26°C"; font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: page.whPreviewColors.text; anchors.verticalCenter: parent.verticalCenter }
                            }
                        }
                    }

                    // Center: Main Taskbar Dock (or Full Strip)
                    Item {
                        id: whMockWrap
                        width: whMockStage.isStrip ? parent.width : (whMockRow.implicitWidth + 16)
                        height: parent.height
                        anchors.horizontalCenter: parent.horizontalCenter

                        Rectangle {
                            visible: !whMockStage.isStrip && page.whCfg.hardShadow
                            x: 4; y: 4
                            width: parent.width; height: parent.height
                            radius: page.whCfg.radius
                            color: page.whPreviewColors.ink
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: whMockStage.isStrip ? 0 : page.whCfg.radius
                            color: whMockStage.isAcrylic ? Qt.alpha(page.whPreviewColors.paper, 0.78) : page.whPreviewColors.paper
                            border.width: page.whCfg.borderWidth
                            border.color: page.whPreviewColors.ink

                            Row {
                                id: whMockRow
                                anchors.centerIn: parent
                                spacing: 5

                                // Start button (yellow highlight)
                                Rectangle {
                                    width: 30; height: 30
                                    radius: Math.max(0, Math.min(10, page.whCfg.radius > 4 ? page.whCfg.radius - 4 : page.whCfg.radius))
                                    color: page.whPreviewColors.yellow
                                    border.width: page.whCfg.borderWidth; border.color: page.whPreviewColors.ink
                                    Text { anchors.centerIn: parent; text: "\ue8a9"; font.family: page.kit.iconFont.family; font.pixelSize: 13; color: "#141210" }
                                }

                                // Optional Search button
                                Rectangle {
                                    visible: page.whCfg.showSearch
                                    width: 30; height: 30
                                    radius: Math.max(0, Math.min(10, page.whCfg.radius > 4 ? page.whCfg.radius - 4 : page.whCfg.radius))
                                    color: page.whPreviewColors.face
                                    border.width: page.whCfg.borderWidth; border.color: page.whPreviewColors.ink
                                    Text { anchors.centerIn: parent; text: "\ue721"; font.family: page.kit.iconFont.family; font.pixelSize: 13; color: page.whPreviewColors.text }
                                }

                                // Active app icon tile with bold running bar
                                Item {
                                    width: 32; height: 32
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Math.max(0, Math.min(10, page.whCfg.radius > 4 ? page.whCfg.radius - 4 : page.whCfg.radius))
                                        color: page.whPreviewColors.face
                                        border.width: page.whCfg.borderWidth; border.color: page.whPreviewColors.ink
                                        Text { anchors.centerIn: parent; text: "\ue756"; font.family: page.kit.iconFont.family; font.pixelSize: 14; color: page.whPreviewColors.text }
                                    }
                                    Rectangle {
                                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 2 }
                                        width: 18; height: 3.5; radius: 2
                                        color: page.whPreviewColors.accent
                                    }
                                }

                                // Running inactive app
                                Item {
                                    width: 32; height: 32
                                    Text { anchors.centerIn: parent; text: "\ue8b7"; font.family: page.kit.iconFont.family; font.pixelSize: 14; color: page.whPreviewColors.text }
                                    Rectangle {
                                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 2 }
                                        width: 9; height: 3.5; radius: 2
                                        color: page.whPreviewColors.accent
                                    }
                                }

                                // Hovered app preview
                                Item {
                                    width: 32; height: 32
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Math.max(0, Math.min(10, page.whCfg.radius > 4 ? page.whCfg.radius - 4 : page.whCfg.radius))
                                        color: page.whPreviewColors.yellow
                                        border.width: page.whCfg.borderWidth; border.color: page.whPreviewColors.ink
                                        Text { anchors.centerIn: parent; text: "\ue774"; font.family: page.kit.iconFont.family; font.pixelSize: 14; color: "#141210" }
                                    }
                                }
                            }
                        }
                    }

                    // Right: Optional Windows System Tray + Clock + Quick Settings island
                    Item {
                        visible: page.whCfg.showTray
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: whMockStage.isStrip ? 8 : 0 }
                        width: 106; height: whMockStage.isStrip ? (parent.height - 10) : parent.height
                        Rectangle {
                            visible: !whMockStage.isStrip && page.whCfg.hardShadow
                            x: 3; y: 3; width: parent.width; height: parent.height
                            radius: page.whCfg.radius; color: page.whPreviewColors.ink
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: whMockStage.isStrip ? 6 : page.whCfg.radius
                            color: whMockStage.isAcrylic ? Qt.alpha(page.whPreviewColors.paper, 0.78) : page.whPreviewColors.paper
                            border.width: page.whCfg.borderWidth; border.color: page.whPreviewColors.ink
                            Row {
                                anchors.centerIn: parent; spacing: 6
                                Text { text: "\ue701"; font.family: page.kit.iconFont.family; font.pixelSize: 11; color: page.whPreviewColors.text; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "\ue767"; font.family: page.kit.iconFont.family; font.pixelSize: 11; color: page.whPreviewColors.text; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "10:42 AM"; font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Bold; color: page.whPreviewColors.text; anchors.verticalCenter: parent.verticalCenter }
                            }
                        }
                    }
                }
            }

            // 4 style preset cards
            Grid {
                width: parent.width; columns: 2; columnSpacing: 10; rowSpacing: 10
                Repeater {
                    model: Model.windhawkPresets
                    delegate: AbstractButton {
                        id: whPresetBtn
                        required property var modelData
                        readonly property bool active: page.whCfg.preset === modelData.id
                        objectName: "wh-preset-" + modelData.id
                        width: Math.floor((parent.width - 10) / 2); height: 72; padding: 0
                        onClicked: page.setWindhawk("preset", modelData.id)
                        background: Rectangle {
                            radius: 10
                            color: whPresetBtn.active ? page.kit.yellow : whPresetBtn.hovered ? page.kit.highlight : page.kit.paper
                            border.width: whPresetBtn.active ? 3 : 2; border.color: page.kit.ink
                        }
                        contentItem: Item {
                            Column {
                                anchors { fill: parent; margins: 10 }
                                spacing: 2
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    text: whPresetBtn.modelData.name
                                    font: page.kit.strongFont
                                    color: whPresetBtn.active ? page.kit.onFill : page.kit.text
                                }
                                Text {
                                    width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                                    text: whPresetBtn.modelData.desc
                                    font: page.kit.smallFont
                                    color: whPresetBtn.active ? page.kit.onFill : page.kit.secondary
                                }
                            }
                        }
                    }
                }
            }
        }

        // 2. Customize Windhawk Style Options
        CardBox {
            heading: "Customize Style"
            subtitle: "Tweaking any control below regenerates the Windhawk mod JSON immediately using your chosen colors and proportions."

            // Color source
            Row {
                width: parent.width; height: 34; spacing: 10
                Text { width: 150; anchors.verticalCenter: parent.verticalCenter; text: "Color palette"; font: page.kit.strongFont; color: page.kit.text }
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Repeater {
                        model: [
                            { id: "active", label: "Active theme (" + Skin.current.name + ")" },
                            { id: "paper", label: "Paper Light" },
                            { id: "night", label: "Night Dark" }
                        ]
                        delegate: Raised {
                            required property var modelData
                            objectName: "wh-color-" + modelData.id
                            look: page.kit; height: 30
                            label: modelData.label
                            fill: page.whCfg.colorMode === modelData.id ? page.kit.yellow : page.kit.paper
                            onClicked: page.setWindhawk("colorMode", modelData.id)
                        }
                    }
                }
            }

            // Active swatch preview strip
            Row {
                spacing: 8
                Repeater {
                    model: [
                        { label: "Bg", col: page.whPreviewColors.paper },
                        { label: "Tile", col: page.whPreviewColors.face },
                        { label: "Ink", col: page.whPreviewColors.ink },
                        { label: "Accent", col: page.whPreviewColors.accent },
                        { label: "Hover", col: page.whPreviewColors.yellow }
                    ]
                    delegate: Row {
                        required property var modelData
                        spacing: 5
                        Rectangle {
                            width: 18; height: 18; radius: 4; anchors.verticalCenter: parent.verticalCenter
                            color: modelData.col; border.width: 1.5; border.color: page.kit.ink
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label + " " + String(modelData.col).toUpperCase()
                            font.family: "Cascadia Mono"; font.pixelSize: 10; font.weight: Font.Bold
                            color: page.kit.secondary
                        }
                    }
                }
            }

            // Corner radius
            Row {
                width: parent.width; height: 32; spacing: 12
                Text { width: 170; anchors.verticalCenter: parent.verticalCenter; text: "Corner radius · " + page.whCfg.radius + " px"; font: page.kit.strongFont; color: page.kit.text }
                BrutSlider {
                    width: parent.width - 184; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 0; to: 24; stepSize: 1
                    enabled: page.whCfg.preset !== "strip"
                    value: page.whCfg.radius
                    onMoved: page.setWindhawk("radius", Math.round(value))
                }
            }

            // Bottom margin
            Row {
                width: parent.width; height: 32; spacing: 12
                Text { width: 170; anchors.verticalCenter: parent.verticalCenter; text: "Bottom margin · " + page.whCfg.bottomMargin + " px"; font: page.kit.strongFont; color: page.kit.text }
                BrutSlider {
                    width: parent.width - 184; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 0; to: 20; stepSize: 1
                    enabled: page.whCfg.preset !== "strip"
                    value: page.whCfg.bottomMargin
                    onMoved: page.setWindhawk("bottomMargin", Math.round(value))
                }
            }

            // Border width + Taskbar height
            Row {
                width: parent.width; height: 34; spacing: 12
                Text { width: 170; anchors.verticalCenter: parent.verticalCenter; text: "Border thickness"; font: page.kit.strongFont; color: page.kit.text }
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Repeater {
                        model: [1, 2, 3, 4]
                        delegate: Raised {
                            required property int modelData
                            look: page.kit; height: 28; label: modelData + " px"
                            fill: page.whCfg.borderWidth === modelData ? page.kit.yellow : page.kit.paper
                            onClicked: page.setWindhawk("borderWidth", modelData)
                        }
                    }
                }
            }

            Row {
                width: parent.width; height: 34; spacing: 12
                Text { width: 170; anchors.verticalCenter: parent.verticalCenter; text: "Taskbar height"; font: page.kit.strongFont; color: page.kit.text }
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Repeater {
                        model: [44, 48, 52, 56]
                        delegate: Raised {
                            required property int modelData
                            look: page.kit; height: 28; label: modelData + " px"
                            fill: page.whCfg.height === modelData ? page.kit.yellow : page.kit.paper
                            onClicked: page.setWindhawk("height", modelData)
                        }
                    }
                }
            }

            ToggleRow {
                objName: "wh-opt-hardShadow"
                title: "Hard offset slab shadow"
                desc: "Adds a heavier bottom-right ink edge (BorderThickness 2,2,5,5) to match Yasbrutalist cards."
                checked: page.whCfg.hardShadow
                onToggled: v => page.setWindhawk("hardShadow", v)
            }

            ToggleRow {
                objName: "wh-opt-showTray"
                title: "Show right system tray, clock & Quick Settings"
                desc: "Keeps the Windows tray icons, clock, Wi-Fi/volume Quick Settings and notification area styled on the right."
                checked: page.whCfg.showTray
                onToggled: v => page.setWindhawk("showTray", v)
            }

            ToggleRow {
                objName: "wh-opt-showWidgets"
                title: "Show Windows Widgets button"
                desc: "Keeps the Windows 11 weather/Widgets button visible as a matching neo-brutalist card on the left."
                checked: page.whCfg.showWidgets
                onToggled: v => page.setWindhawk("showWidgets", v)
            }

            ToggleRow {
                objName: "wh-opt-showSearch"
                title: "Show Windows Search button"
                desc: "Keeps the Windows Search icon inside the dock styled with a crisp ink outline."
                checked: page.whCfg.showSearch
                onToggled: v => page.setWindhawk("showSearch", v)
            }
        }

        // 3. Setup Instructions + Copyable JSON Config
        CardBox {
            heading: "How to Install & Apply in Windhawk"
            subtitle: "Follow these 3 quick steps to apply your Yasbrutalist style to the native Windows 11 taskbar."

            Column {
                width: parent.width; spacing: 8
                Repeater {
                    model: [
                        { num: "1", title: "Install Windhawk", detail: "Download Windhawk from windhawk.net or install via PowerShell: winget install RamenSoftware.Windhawk" },
                        { num: "2", title: "Install \"Windows 11 Taskbar Styler\"", detail: "Inside Windhawk, click Explore, search for \"Windows 11 Taskbar Styler\" (by m417z), and click Install." },
                        { num: "3", title: "Paste Mod Settings JSON", detail: "Open the mod → Advanced tab → Mod settings box → replace its contents with the JSON below → click Save." }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: parent.width; height: stepRow.implicitHeight + 16; radius: 9
                        color: page.kit.paper; border.width: 2; border.color: page.kit.ink
                        Row {
                            id: stepRow
                            x: 10; y: 8; width: parent.width - 20; spacing: 10
                            Rectangle {
                                width: 26; height: 26; radius: 7; anchors.verticalCenter: parent.verticalCenter
                                color: page.kit.yellow; border.width: 1.5; border.color: page.kit.ink
                                Text { anchors.centerIn: parent; text: modelData.num; font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black; color: page.kit.onFill }
                            }
                            Column {
                                width: parent.width - 38; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                                Text { text: modelData.title; font: page.kit.strongFont; color: page.kit.text }
                                Text { width: parent.width; wrapMode: Text.WordWrap; text: modelData.detail; font: page.kit.smallFont; color: page.kit.secondary }
                            }
                        }
                    }
                }
            }

            Flow {
                width: parent.width; spacing: 8
                Raised {
                    objectName: "wh-copy-json"
                    look: page.kit; height: 34
                    glyph: page.copiedTag === "json" ? "\ue73e" : "\ue8c8"
                    label: page.copiedTag === "json" ? "Copied Windhawk JSON!" : "Copy Mod Settings JSON"
                    fill: page.kit.green
                    onClicked: page.copySnippet("json", page.windhawkJson)
                }
                Raised {
                    objectName: "wh-open-mod"
                    look: page.kit; height: 34
                    glyph: "\ue8a7"
                    label: "Open Taskbar Styler Mod"
                    fill: page.kit.yellow
                    onClicked: Qt.openUrlExternally("https://windhawk.net/mods/windows-11-taskbar-styler")
                }
                Raised {
                    objectName: "wh-copy-winget"
                    look: page.kit; height: 34
                    glyph: page.copiedTag === "winget" ? "\ue73e" : "\ue756"
                    label: page.copiedTag === "winget" ? "Copied winget command!" : "Copy winget install"
                    fill: page.kit.paper
                    onClicked: page.copySnippet("winget", "winget install RamenSoftware.Windhawk")
                }
                Raised {
                    look: page.kit; height: 34
                    glyph: "\ue774"
                    label: "windhawk.net"
                    fill: page.kit.paper
                    onClicked: Qt.openUrlExternally("https://windhawk.net")
                }
            }

            // Monospace JSON output box
            Rectangle {
                width: parent.width; height: 224; radius: 10
                color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                clip: true

                Flickable {
                    id: whJsonFlick
                    anchors { fill: parent; margins: 10 }
                    contentWidth: width - 10
                    contentHeight: whJsonText.implicitHeight + 8
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: BrutScrollBar { look: page.kit }
                    SmoothWheel { flickable: whJsonFlick; step: 80 }

                    TextEdit {
                        id: whJsonText
                        objectName: "wh-json-preview"
                        width: whJsonFlick.width - 14
                        readOnly: true
                        selectByMouse: true
                        wrapMode: TextEdit.WrapAnywhere
                        text: page.windhawkJson
                        font.family: "Cascadia Mono"; font.pixelSize: 11
                        color: page.kit.text
                    }
                }
            }
        }
    }
}
