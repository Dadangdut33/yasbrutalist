pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import Yasb
import "../BrutKit"
import "../BrutSkin"
import "Model.js" as Model

// First-time Onboarding wizard and What's New Changelog viewer.
Window {
    id: guide

    required property var theme
    property int tab: 0 // 0 = Welcome onboarding, 1 = Changelog
    property string statusMsg: ""

    readonly property Look kit: Look {
        theme: guide.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }
    readonly property string version: {
        try {
            return JSON.parse(FileStore.read(Qt.resolvedUrl("../../manifest.json"))).shellVersion ?? "1.0"
        } catch (_) { return "1.0" }
    }
    readonly property var changelog: {
        try {
            const raw = FileStore.read(Qt.resolvedUrl("../../changelog.json"))
            return raw ? JSON.parse(raw) : { current: version, releases: [] }
        } catch (_) { return { current: version, releases: [] } }
    }
    readonly property var currentState: Shell.state ?? Model.defaults()

    title: "Yasbrutalist · Welcome & Changelog"
    objectName: "onboarding-window"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    width: Math.min(820, Math.max(660, (Screen?.width ?? 1280) - 80))
    height: Math.min(640, Math.max(500, (Screen?.height ?? 800) - 100))
    transientParent: null

    Component.onCompleted: {
        const scr = Qt.application.screens[0]
        if (scr) {
            x = scr.virtualX + Math.round((scr.width - width) / 2)
            y = scr.virtualY + Math.round((scr.height - height) / 2)
        }
    }

    onClosing: {
        markSeen()
        Shell.historyReady = true
        if (Shell.onboarding === guide) Shell.onboarding = null
        destroy()
    }

    Shortcut {
        sequence: "Escape"
        onActivated: guide.close()
    }

    function markSeen() {
        FileStore.write(Shell.onboardingFile, JSON.stringify({
            completed: true,
            seenVersion: version,
            updatedAt: new Date().toISOString()
        }, null, 2))
    }

    function applyQuickPatch(mutator, label) {
        const disk = FileStore.read(Shell.path)
        const parsed = Model.parse(disk)
        if (!parsed) {
            statusMsg = "Could not read config.yaml."
            return
        }
        mutator(parsed)
        const err = Shell.save(parsed, disk)
        statusMsg = err || label
    }

    Rectangle {
        anchors.fill: parent
        radius: 16
        color: Qt.alpha(guide.kit.paper, Skin.settingsOpacity)
        border.width: 3
        border.color: guide.kit.ink
        clip: true

        // Custom draggable titlebar
        Rectangle {
            id: topBar
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: 48
            color: guide.kit.inset

            MouseArea {
                anchors.fill: parent
                onPressed: guide.startSystemMove()
            }

            Row {
                x: 16; anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Rectangle {
                    width: 28; height: 28; radius: 7
                    color: guide.kit.slab; border.width: 2; border.color: guide.kit.ink
                    Text { anchors.centerIn: parent; text: "Y"; font.pixelSize: 16; font.weight: Font.Black; color: guide.kit.onFill }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "YASBRUTALIST  v" + guide.version
                    font.family: "Segoe UI"; font.pixelSize: 13; font.weight: Font.Black; font.letterSpacing: 0.8
                    color: guide.kit.text
                }
            }

            Row {
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                spacing: 8
                Raised {
                    objectName: "onboarding-tab-welcome"
                    look: guide.kit; height: 28
                    label: "Welcome"
                    fill: guide.tab === 0 ? guide.kit.yellow : guide.kit.face
                    onClicked: guide.tab = 0
                }
                Raised {
                    objectName: "onboarding-tab-changelog"
                    look: guide.kit; height: 28
                    label: "Changelog"
                    fill: guide.tab === 1 ? guide.kit.yellow : guide.kit.face
                    onClicked: guide.tab = 1
                }
                Raised {
                    objectName: "onboarding-close"
                    look: guide.kit; width: 30; height: 28
                    glyph: "\ue8bb"; fill: guide.kit.coral
                    Accessible.name: "Close welcome window"
                    onClicked: guide.close()
                }
            }

            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 2; color: guide.kit.ink
            }
        }

        // Scrollable content area
        Flickable {
            id: guideScroll
            anchors { top: topBar.bottom; bottom: bottomBar.top; left: parent.left; right: parent.right; margins: 20 }
            contentWidth: width
            contentHeight: (guide.tab === 0 ? welcomeCol.implicitHeight : changelogCol.implicitHeight) + 12
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: BrutScrollBar { look: guide.kit }
            SmoothWheel { flickable: guideScroll; step: 108 }

            // ==================== TAB 0: WELCOME ONBOARDING ====================
            Column {
                id: welcomeCol
                visible: guide.tab === 0
                width: parent.width - 8
                spacing: 16

                // Hero welcome banner
                Rectangle {
                    width: parent.width
                    height: heroInner.implicitHeight + 28
                    radius: 12
                    color: guide.kit.yellow
                    border.width: 2; border.color: guide.kit.ink
                    Column {
                        id: heroInner
                        x: 18; y: 14; width: parent.width - 36; spacing: 6
                        Text {
                            text: "Welcome to Yasbrutalist"
                            font.family: "Segoe UI"; font.pixelSize: 22; font.weight: Font.Black
                            color: guide.kit.onFill
                        }
                        Text {
                            width: parent.width; wrapMode: Text.WordWrap
                            text: "A modular Windows shell for YASB 3. Pick your starter palette, bar & popup style, and optional overlays below—or jump straight into Shell Settings."
                            font: guide.kit.strongFont
                            color: guide.kit.onFill
                        }
                    }
                }

                Rectangle {
                    width: parent.width; height: choices.implicitHeight + 28
                    radius: 12; color: guide.kit.face; border.width: 2; border.color: guide.kit.ink
                    Column {
                        id: choices; x: 18; y: 14; width: parent.width - 36; spacing: 10
                        Text { text: "Local history"; font: guide.kit.titleFont; color: guide.kit.text }
                        Text {
                            width: parent.width; wrapMode: Text.Wrap; color: guide.kit.secondary; font: guide.kit.smallFont
                            text: "Keep hourly totals on this PC for 30 days. You can pause or clear each history in Settings."
                        }
                        Row {
                            width: parent.width; spacing: 14
                            Repeater {
                                model: ["screenTime","networkHistory"]
                                Row {
                                    id: option
                                    required property string modelData
                                    readonly property bool screen: modelData === "screenTime"
                                    width: (choices.width - 14)/2; spacing: 10
                                    BrutSwitch {
                                        objectName: "welcome-" + option.modelData
                                        look: guide.kit; activeFocusOnTab: true
                                        checked: option.screen ? Model.screenTimeSettings(guide.currentState).enabled
                                                               : Model.networkSettings(guide.currentState).mode !== "off"
                                        Accessible.name: option.screen ? "Screen time" : "Network history"
                                        Keys.onSpacePressed: clicked()
                                        onClicked: {
                                            const enabled = !checked
                                            guide.applyQuickPatch(s => {
                                                if (option.screen) s.screenTime = Object.assign({},s.screenTime,{enabled})
                                                else s.networkHistory = Object.assign({},s.networkHistory,{mode:enabled ? "always" : "off"})
                                            }, Accessible.name + (enabled ? " enabled." : " paused."))
                                        }
                                    }
                                    Column {
                                        Text { text: option.screen ? "Screen time" : "Network history"; font: guide.kit.strongFont; color: guide.kit.text }
                                        Text { text: option.screen ? "Active time & per-app usage" : "Transfer totals and peak speeds"; font: guide.kit.smallFont; color: guide.kit.secondary }
                                    }
                                }
                            }
                        }
                    }
                }

                // Step 1: Starter Palette
                Rectangle {
                    width: parent.width
                    height: palCol.implicitHeight + 28
                    radius: 12
                    color: guide.kit.face
                    border.width: 2; border.color: guide.kit.ink
                    Column {
                        id: palCol
                        x: 16; y: 14; width: parent.width - 32; spacing: 10
                        Text { text: "1. Choose a color palette (applies immediately)"; font: guide.kit.titleFont; color: guide.kit.text }
                        Flow {
                            width: parent.width; spacing: 8
                            Repeater {
                                model: ["paper", "night", "bauhaus", "mocha", "nord", "tokyonight"]
                                delegate: Raised {
                                    required property string modelData
                                    readonly property var t: Skin.themes.find(x => x.id === modelData)
                                    objectName: "onboarding-theme-" + modelData
                                    look: guide.kit; height: 34
                                    label: t ? t.name : modelData
                                    fill: Skin.currentId === modelData ? guide.kit.yellow : guide.kit.paper
                                    onClicked: Skin.select(modelData)
                                }
                            }
                            Raised {
                                look: guide.kit; height: 34
                                label: Shell.matugen.busy ? "Generating…" : "Generate from wallpaper (Matugen)"
                                fill: guide.kit.purple
                                enabled: !Shell.matugen.busy
                                onClicked: Shell.matugen.generate()
                            }
                        }
                    }
                }

                // Step 2: Bar & Popup Style
                Rectangle {
                    width: parent.width
                    height: styleCol.implicitHeight + 28
                    radius: 12
                    color: guide.kit.face
                    border.width: 2; border.color: guide.kit.ink
                    Column {
                        id: styleCol
                        x: 16; y: 14; width: parent.width - 32; spacing: 10
                        Text { text: "2. Bar style & popup attachment"; font: guide.kit.titleFont; color: guide.kit.text }
                        Row {
                            spacing: 8
                            Repeater {
                                model: Model.styles
                                delegate: Raised {
                                    required property string modelData
                                    look: guide.kit; height: 32
                                    label: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                                    fill: (guide.currentState.bars[0]?.style ?? "island") === modelData ? guide.kit.accent : guide.kit.paper
                                    onClicked: guide.applyQuickPatch(s => Model.setBarStyle(s, s.bars[0], modelData), "Set bar style to " + modelData + ".")
                                }
                            }
                        }
                        Row {
                            spacing: 8
                            Repeater {
                                model: Model.popupStyles
                                delegate: Raised {
                                    required property var modelData
                                    look: guide.kit; height: 32
                                    label: modelData.name
                                    fill: Model.popupStyle(guide.currentState) === modelData.id ? guide.kit.green : guide.kit.paper
                                    onClicked: guide.applyQuickPatch(s => { s.popupStyle = modelData.id }, "Popups set to " + modelData.name + ".")
                                }
                            }
                        }
                    }
                }

                // Step 3: Quick tips
                Rectangle {
                    width: parent.width
                    height: tipCol.implicitHeight + 28
                    radius: 12
                    color: guide.kit.inset
                    border.width: 2; border.color: guide.kit.ink
                    Column {
                        id: tipCol
                        x: 16; y: 14; width: parent.width - 32; spacing: 6
                        Text { text: "3. Useful shortcuts & tips"; font: guide.kit.titleFont; color: guide.kit.text }
                        Repeater {
                            model: [
                                "• Right-click any empty space on a bar for Quick Panels, Desktop Grid, Wallpaper Chooser, and Shell Settings.",
                                "• Drag desktop widgets directly on your desktop — the alignment grid and size HUD appear automatically.",
                                "• Enable Edge Hotzones or Global Hotkeys anytime under Shell Settings → Hotzones & hotkeys.",
                                "• Check your install source or apply updates in one click under Shell Settings → Updates."
                            ]
                            delegate: Text {
                                required property string modelData
                                width: parent.width; wrapMode: Text.WordWrap
                                text: modelData; font: guide.kit.smallFont; color: guide.kit.text
                            }
                        }
                    }
                }
            }

            // ==================== TAB 1: CHANGELOG ====================
            Column {
                id: changelogCol
                visible: guide.tab === 1
                objectName: "onboarding-changelog-view"
                width: parent.width - 8
                spacing: 14

                Repeater {
                    model: guide.changelog.releases ?? []
                    delegate: Rectangle {
                        id: relCard
                        required property var modelData
                        width: parent.width
                        height: relCol.implicitHeight + 30
                        radius: 12
                        color: guide.kit.face
                        border.width: 2; border.color: guide.kit.ink

                        Column {
                            id: relCol
                            x: 18; y: 14; width: parent.width - 36; spacing: 10

                            Item {
                                width: parent.width; height: 28
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8
                                    Tag { look: guide.kit; fill: guide.kit.yellow; label: "v" + (relCard.modelData.version ?? "1.0") }
                                    Tag { visible: !!relCard.modelData.tag && relCard.modelData.tag !== "v" + relCard.modelData.version; look: guide.kit; fill: guide.kit.green; label: relCard.modelData.tag ?? "" }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: relCard.modelData.date ?? ""
                                        font: guide.kit.smallFont; color: guide.kit.secondary
                                    }
                                }
                            }

                            Text {
                                width: parent.width; wrapMode: Text.WordWrap
                                text: relCard.modelData.title ?? ""
                                font: guide.kit.titleFont; color: guide.kit.text
                            }

                            Repeater {
                                model: relCard.modelData.highlights ?? []
                                delegate: Column {
                                    id: sec
                                    required property var modelData
                                    width: parent.width; spacing: 5
                                    Row {
                                        spacing: 8
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 10; height: 10; radius: 3
                                            color: guide.kit.accent
                                            border.width: 2; border.color: guide.kit.ink
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: sec.modelData.category ?? ""
                                            font: guide.kit.strongFont
                                            color: guide.kit.text
                                        }
                                    }
                                    Repeater {
                                        model: sec.modelData.items ?? []
                                        delegate: Text {
                                            required property string modelData
                                            width: parent.width; wrapMode: Text.WordWrap
                                            text: "• " + modelData
                                            font: guide.kit.smallFont; color: guide.kit.text
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Bottom action bar
        Rectangle {
            id: bottomBar
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 62
            color: guide.kit.inset
            Rectangle { width: parent.width; height: 2; color: guide.kit.ink }

            Text {
                x: 18; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 320; elide: Text.ElideRight
                text: guide.statusMsg || "Reopen anytime from Shell Settings → Updates or the bar menu."
                font: guide.kit.smallFont; color: guide.kit.secondary
            }

            Row {
                anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                spacing: 10
                Raised {
                    look: guide.kit; height: 34; label: "Open Shell Settings"
                    fill: guide.kit.accent
                    onClicked: { guide.markSeen(); guide.close(); Shell.openSettingsPage(0) }
                }
                Raised {
                    objectName: "onboarding-finish"
                    look: guide.kit; height: 34; label: "Get started"
                    fill: guide.kit.green
                    onClicked: { guide.markSeen(); guide.close() }
                }
            }
        }
    }
}
