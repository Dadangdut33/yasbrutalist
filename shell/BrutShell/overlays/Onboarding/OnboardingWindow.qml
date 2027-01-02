pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import QtQuick.Layouts
import Yasb
import "../.."
import "../../components"
import "../../../BrutKit"
import "../../../BrutSkin"
import "../../Model.js" as Model

// First-time Onboarding wizard and What's New Changelog viewer.
Window {
    id: guide
    ThemeReveal {}

    required property var theme
    property int tab: 0 // 0 = Welcome onboarding, 1 = Changelog
    property bool offerRestore: false
    property bool showOlderReleases: false
    property string statusMsg: ""
    property int step: 0
    readonly property var steps: ["Activity", "Appearance", "Clipboard+", "Workspace"]
    onStepChanged: { guideScroll.contentY = 0; statusMsg = "" }
    onTabChanged: { guideScroll.contentY = 0; statusMsg = ""; showOlderReleases = false }

    component Preference: Rectangle {
        id: pref
        required property string heading
        required property string explanation
        required property string key
        property string group: ""
        property bool initial: true
        width: welcomeCol.width
        height: description.implicitHeight + 28
        color: guide.kit.face
        radius: 12
        border.width: 2; border.color: guide.kit.ink
        Column {
            id: description
            x: 16; y: 14; width: parent.width - 100; spacing: 4
            Text { text: pref.heading; font: guide.kit.strongFont; color: guide.kit.text }
            Text {
                width: parent.width; wrapMode: Text.WordWrap
                text: pref.explanation; font: guide.kit.smallFont; color: guide.kit.secondary
            }
        }
        BrutSwitch {
            objectName: "welcome-" + pref.key
            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            look: guide.kit
            Accessible.name: pref.heading
            activeFocusOnTab: true
            Keys.onSpacePressed: clicked()
            checked: (pref.group ? guide.currentState[pref.group] : guide.currentState)?.[pref.key] ?? pref.initial
            onClicked: {
                const next = !checked
                guide.applyQuickPatch(state => {
                    if (pref.group) state[pref.group] = Object.assign({}, state[pref.group], {[pref.key]: next})
                    else state[pref.key] = next
                }, pref.heading + (next ? " on" : " off"))
            }
        }
    }

    readonly property Look kit: Look {
        theme: guide.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }
    readonly property string version: {
        try {
            return JSON.parse(FileStore.read(Qt.resolvedUrl("../../../../manifest.json"))).shellVersion ?? "1.0"
        } catch (_) { return "1.0" }
    }
    readonly property var changelog: {
        try {
            const raw = FileStore.read(Qt.resolvedUrl("../../../../changelog.json"))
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
        if (!Shell.shuttingDown) {
            if (offerRestore) FileStore.write(Shell.recoveryDismissedFile, version)
            markSeen()
        }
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
        if (Shell.editor?.hasChanges) {
            statusMsg = "Save or discard your edits in Settings first."
            return
        }
        const disk = FileStore.read(Shell.path)
        const parsed = Model.parse(disk)
        if (!parsed) {
            statusMsg = "Could not read config.yaml."
            return
        }
        mutator(parsed)
        const err = Shell.save(parsed, disk)
        if (!err && Shell.editor) Shell.editor.reloadFile()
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
                    enabled: !guide.offerRestore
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

        Loader {
            id: recovery
            anchors { top: topBar.bottom; left: parent.left; right: parent.right; leftMargin: 20; rightMargin: 20 }
            active: guide.offerRestore
            sourceComponent: RestoreBanner {
                kit: guide.kit
                shown: guide.visible && !Shell.shuttingDown
                onDone: restored => {
                    if (!restored) FileStore.write(Shell.recoveryDismissedFile, guide.version)
                    guide.statusMsg = restored ? "Saved settings restored." : "Restore canceled. Your copy is in Backups."
                    guide.offerRestore = false
                }
            }
        }

        // Scrollable content area
        Flickable {
            id: guideScroll
            anchors { top: recovery.bottom; bottom: bottomBar.top; left: parent.left; right: parent.right; margins: 20 }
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
                spacing: guide.step === 1 ? 12 : 16

                Row {
                    spacing: 8
                    Repeater {
                        model: guide.steps
                        Raised {
                            required property int index
                            required property string modelData
                            objectName: "welcome-step-" + index
                            look: guide.kit; height: 36
                            width: Math.floor((welcomeCol.width - 24) / 4)
                            label: (index + 1) + ". " + modelData
                            fill: guide.step === index ? guide.kit.yellow : guide.kit.face
                            onClicked: guide.step = index
                        }
                    }
                }

                // Hero welcome banner
                Rectangle {
                    visible: guide.step === 0
                    width: parent.width
                    height: Math.max(heroInner.implicitHeight + 36, 142)
                    radius: 12
                    color: guide.kit.yellow
                    border.width: 2; border.color: guide.kit.ink
                    ActivityIllustration {
                        id: illustration
                        anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                        kit: guide.kit
                        screenTime: Model.screenTimeSettings(guide.currentState).enabled
                        network: Model.networkSettings(guide.currentState).mode !== "off"
                    }
                    Column {
                        id: heroInner
                        x: 20; anchors.verticalCenter: parent.verticalCenter
                        width: illustration.x - 36; spacing: 8
                        Text {
                            text: "Welcome to Yasbrutalist"
                            font.family: "Segoe UI"; font.pixelSize: 22; font.weight: Font.Black
                            color: guide.kit.onFill
                        }
                        Text {
                            width: parent.width; wrapMode: Text.WordWrap
                            text: "Choose which activity to remember on this PC, then style your bar and workspace. Changes apply as you go."
                            font: guide.kit.strongFont
                            color: guide.kit.onFill
                        }
                    }
                }

                Rectangle {
                    visible: guide.step === 0
                    width: parent.width; height: choices.implicitHeight + 28
                    radius: 12; color: guide.kit.face; border.width: 2; border.color: guide.kit.ink
                    Column {
                        id: choices; x: 18; y: 14; width: parent.width - 36; spacing: 10
                        Text { text: "Local history"; font: guide.kit.titleFont; color: guide.kit.text }
                        Text {
                            width: parent.width; wrapMode: Text.Wrap; color: guide.kit.secondary; font: guide.kit.smallFont
                            text: "Keep hourly totals on this PC. You can pause or clear each history in Settings."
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

                Preference {
                    visible: guide.step === 0 && Model.screenTimeSettings(guide.currentState).enabled
                    group: "screenTime"; key: "trackApps"
                    heading: "Show time per app"
                    explanation: "Include app names and usage times in your screen time history."
                }

                Preference {
                    visible: guide.step === 0
                    key: "autoUpdateCheck"; initial: true
                    heading: "Automatic update checks"
                    explanation: "Check GitHub for newer Yasbrutalist builds on your installed channel and notify you when an update is available."
                }

                Rectangle {
                    objectName: "welcome-update-interval-box"
                    visible: guide.step === 0 && Model.autoUpdateCheck(guide.currentState)
                    width: parent.width
                    height: updFreqCol.implicitHeight + 24
                    radius: 12
                    color: guide.kit.face
                    border.width: 2; border.color: guide.kit.ink

                    Column {
                        id: updFreqCol
                        x: 16; y: 12; width: parent.width - 32; spacing: 10

                        Item {
                            width: parent.width
                            height: Math.max(onbStartupCol.implicitHeight, 26)
                            Column {
                                id: onbStartupCol
                                width: parent.width - 66
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                Text { text: "Check on startup"; font: guide.kit.strongFont; color: guide.kit.text }
                                Text {
                                    width: parent.width; wrapMode: Text.WordWrap
                                    text: "Check GitHub shortly after YASB starts."
                                    font: guide.kit.smallFont; color: guide.kit.secondary
                                }
                            }
                            BrutSwitch {
                                objectName: "welcome-autoUpdateOnStartup"
                                look: guide.kit
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                activeFocusOnTab: true
                                Accessible.name: "Check for updates on startup"
                                checked: Model.autoUpdateOnStartup(guide.currentState)
                                Keys.onSpacePressed: clicked()
                                onClicked: {
                                    const next = !checked
                                    guide.applyQuickPatch(state => { state.autoUpdateOnStartup = next },
                                        "Startup update check " + (next ? "on" : "off"))
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1.5; color: guide.kit.ink; opacity: 0.16 }

                        Column {
                            width: parent.width; spacing: 6
                            Text { text: "Check periodically while running"; font: guide.kit.strongFont; color: guide.kit.text }
                            Text {
                                width: parent.width; wrapMode: Text.WordWrap
                                text: "Also check GitHub on a schedule while YASB stays open. Defaults to Daily."
                                font: guide.kit.smallFont; color: guide.kit.secondary
                            }
                            Flow {
                                width: parent.width; spacing: 8
                                Repeater {
                                    model: Model.updateCheckIntervals
                                    delegate: Raised {
                                        required property var modelData
                                        objectName: "welcome-update-interval-" + modelData.hours
                                        look: guide.kit; height: 32
                                        label: modelData.label
                                        fill: Model.autoUpdateIntervalHours(guide.currentState) === modelData.hours
                                            ? guide.kit.yellow : guide.kit.paper
                                        onClicked: guide.applyQuickPatch(state => {
                                            state.autoUpdateIntervalHours = modelData.hours
                                        }, "Periodic update check set to " + modelData.label + ".")
                                    }
                                }
                            }
                        }
                    }
                }

                // Step 1: Starter Palette
                Rectangle {
                    visible: guide.step === 1
                    width: parent.width
                    height: palCol.implicitHeight + 28
                    radius: 12
                    color: guide.kit.face
                    border.width: 2; border.color: guide.kit.ink
                    Column {
                        id: palCol
                        x: 16; y: 14; width: parent.width - 32; spacing: 10
                        Item {
                            width: parent.width; height: 28
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Color palette"; font: guide.kit.titleFont; color: guide.kit.text
                            }
                            Raised {
                                anchors.right: parent.right
                                look: guide.kit; height: 26
                                label: Shell.matugen.busy ? "Generating…" : "From wallpaper"
                                glyph: "\ueb9f"; fill: guide.kit.purple
                                enabled: !Shell.matugen.busy
                                onClicked: Shell.matugen.generate()
                            }
                        }
                        Grid {
                            width: parent.width; columns: 3; spacing: 8
                            Repeater {
                                model: ["paper", "night", "bauhaus", "mocha", "nord", "tokyonight"]
                                delegate: AbstractButton {
                                    id: choice
                                    required property string modelData
                                    readonly property var swatch: Skin.themes.find(t => t.id === modelData) ?? Skin.current
                                    objectName: "onboarding-theme-" + modelData
                                    width: Math.floor((palCol.width - 16) / 3); height: 36
                                    padding: 0
                                    text: swatch.name
                                    checked: Skin.live.id === modelData
                                    Accessible.name: text
                                    onClicked: Skin.select(modelData)
                                    background: Rectangle {
                                        radius: 8; color: choice.swatch.paper
                                        border.color: choice.visualFocus ? guide.kit.accent : guide.kit.ink
                                        border.width: choice.visualFocus || choice.checked ? 3 : 1
                                        Rectangle {
                                            visible: choice.checked || choice.hovered
                                            z: -1; x: 2; y: 2; radius: 8
                                            width: parent.width; height: parent.height; color: guide.kit.ink
                                        }
                                    }
                                    contentItem: Item {
                                        Text {
                                            anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                                            text: (choice.checked ? "✓  " : "") + choice.text
                                            font: guide.kit.strongFont; color: choice.swatch.text
                                        }
                                        Row {
                                            anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
                                            spacing: 3
                                            Repeater {
                                                model: [choice.swatch.accent, choice.swatch.yellow, choice.swatch.pink]
                                                Rectangle {
                                                    required property color modelData
                                                    width: 14; height: 16; radius: 4
                                                    color: modelData; border.color: choice.swatch.ink
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Step 2: Bar & Popup Style (Upfront 4-style visual gallery + Frame reload notice)
                Rectangle {
                    id: styleBox
                    visible: guide.step === 1
                    width: parent.width
                    height: styleCol.implicitHeight + 28
                    radius: 12
                    color: guide.kit.face
                    border.width: 2; border.color: guide.kit.ink

                    property string pendingStyleSwitch: ""
                    readonly property string currentBarStyle: guide.currentState.bars[0]?.style ?? "island"
                    readonly property var styleCards: [
                        { id: "island", title: "Island", desc: "Floating pill islands with gaps & shadows" },
                        { id: "separated", title: "Separated", desc: "Full-width split groups along the edge" },
                        { id: "connected", title: "Connected", desc: "Single continuous neo-brutalist bar strip" },
                        { id: "frame", title: "Frame", desc: "Wraps the whole screen in a bold border frame", reloads: true }
                    ]

                    function previewStateFor(styleId) {
                        const copy = Model.copy(guide.currentState)
                        if (copy.bars && copy.bars.length) Model.setBarStyle(copy, copy.bars[0], styleId)
                        return copy
                    }

                    function requestStyle(styleId) {
                        if (styleId === currentBarStyle) {
                            pendingStyleSwitch = ""
                            return
                        }
                        if (styleId === "frame" || currentBarStyle === "frame") {
                            pendingStyleSwitch = styleId
                            return
                        }
                        pendingStyleSwitch = ""
                        guide.applyQuickPatch(s => Model.setBarStyle(s, s.bars[0], styleId), "Set bar style to " + styleId + ".")
                    }

                    Column {
                        id: styleCol
                        x: 16; y: 14
                        width: parent.width - 32
                        spacing: 12

                        Item {
                            width: parent.width; height: 26
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Bar & popup style"
                                font: guide.kit.titleFont; color: guide.kit.text
                            }
                            Text {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                text: "Compare all 4 layouts before picking"
                                font: guide.kit.smallFont; color: guide.kit.secondary
                            }
                        }

                        // 2x2 visual preview cards for all 4 bar styles upfront
                        Grid {
                            width: parent.width
                            columns: 2
                            columnSpacing: 12
                            rowSpacing: 12

                            Repeater {
                                model: styleBox.styleCards
                                delegate: Rectangle {
                                    id: sCard
                                    required property var modelData
                                    required property int index
                                    readonly property bool selected: styleBox.currentBarStyle === modelData.id
                                    readonly property bool pending: styleBox.pendingStyleSwitch === modelData.id
                                    readonly property var sampleState: styleBox.previewStateFor(modelData.id)
                                    width: Math.floor((parent.width - 12) / 2)
                                    height: 158
                                    radius: 10
                                    color: selected ? guide.kit.highlight : pending ? guide.kit.yellow : guide.kit.inset
                                    border.width: selected || pending ? 3 : 2
                                    border.color: guide.kit.ink

                                    MouseArea {
                                        objectName: "welcome-style-" + sCard.modelData.id
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: styleBox.requestStyle(sCard.modelData.id)
                                    }

                                    Column {
                                        anchors { fill: parent; margins: 10 }
                                        spacing: 6

                                        AppearanceIllustration {
                                            objectName: sCard.index === 0 ? "welcome-bar-preview" : ("welcome-bar-preview-" + sCard.modelData.id)
                                            width: parent.width
                                            height: 92
                                            state: sCard.sampleState
                                            spec: sCard.sampleState.bars[0]
                                        }

                                        Item {
                                            width: parent.width; height: 20
                                            Row {
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 6
                                                Text {
                                                    text: (sCard.selected ? "✓ " : "") + sCard.modelData.title
                                                    font: guide.kit.strongFont
                                                    color: sCard.pending ? guide.kit.onFill : guide.kit.text
                                                }
                                                Tag {
                                                    visible: !!sCard.modelData.reloads
                                                    look: guide.kit
                                                    fill: guide.kit.coral
                                                    label: "Reloads YASB"
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }
                                            Tag {
                                                visible: sCard.selected
                                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                                look: guide.kit
                                                fill: guide.kit.accent
                                                label: "Active"
                                            }
                                        }

                                        Text {
                                            width: parent.width; elide: Text.ElideRight
                                            text: sCard.modelData.desc
                                            font: guide.kit.smallFont
                                            color: sCard.pending ? guide.kit.onFill : guide.kit.secondary
                                        }
                                    }
                                }
                            }
                        }

                        // Notice / Confirmation banner for switching to or from Frame mode
                        Rectangle {
                            id: frameNotice
                            objectName: "welcome-frame-notice"
                            width: parent.width
                            height: frameNoticeCol.implicitHeight + 18
                            radius: 9
                            color: styleBox.pendingStyleSwitch !== "" ? guide.kit.yellow : guide.kit.inset
                            border.width: 2; border.color: guide.kit.ink

                            Column {
                                id: frameNoticeCol
                                x: 12; y: 9; width: parent.width - 24
                                spacing: 8

                                Row {
                                    width: parent.width; spacing: 8
                                    Text {
                                        text: "\ue7ba"
                                        font.family: guide.kit.iconFont.family; font.pixelSize: 15
                                        color: styleBox.pendingStyleSwitch !== "" ? guide.kit.onFill : guide.kit.coral
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        width: parent.width - 24
                                        wrapMode: Text.WordWrap
                                        text: styleBox.pendingStyleSwitch === "frame"
                                            ? "Switching to Frame mode creates edge borders across your displays and triggers a full YASB reload, which may briefly lag for a few seconds."
                                            : styleBox.pendingStyleSwitch !== ""
                                                ? ("Leaving Frame mode for " + styleBox.pendingStyleSwitch.charAt(0).toUpperCase() + styleBox.pendingStyleSwitch.slice(1) + " removes edge borders and triggers a full YASB reload, which may briefly lag for a few seconds.")
                                                : "Heads up: switching to or from Frame mode triggers a full YASB reload across displays and may briefly lag for a few seconds."
                                        font: styleBox.pendingStyleSwitch !== "" ? guide.kit.strongFont : guide.kit.smallFont
                                        color: styleBox.pendingStyleSwitch !== "" ? guide.kit.onFill : guide.kit.secondary
                                    }
                                }

                                Row {
                                    visible: styleBox.pendingStyleSwitch !== ""
                                    spacing: 8
                                    Raised {
                                        objectName: "welcome-frame-confirm"
                                        look: guide.kit; height: 28
                                        label: "Switch to " + (styleBox.pendingStyleSwitch ? (styleBox.pendingStyleSwitch.charAt(0).toUpperCase() + styleBox.pendingStyleSwitch.slice(1)) : "") + " & reload"
                                        fill: guide.kit.green
                                        onClicked: {
                                            const target = styleBox.pendingStyleSwitch
                                            styleBox.pendingStyleSwitch = ""
                                            guide.applyQuickPatch(s => Model.setBarStyle(s, s.bars[0], target), "Set bar style to " + target + " (reloading YASB).")
                                        }
                                    }
                                    Raised {
                                        objectName: "welcome-frame-cancel"
                                        look: guide.kit; height: 28
                                        label: "Cancel"
                                        fill: guide.kit.paper
                                        onClicked: styleBox.pendingStyleSwitch = ""
                                    }
                                }
                            }
                        }

                        // Popup style row
                        Row {
                            width: parent.width; spacing: 10
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Popup style"
                                font: guide.kit.strongFont; color: guide.kit.text
                            }
                            Repeater {
                                model: Model.popupStyles
                                delegate: Raised {
                                    required property var modelData
                                    look: guide.kit; height: 32
                                    objectName: "welcome-popup-" + modelData.id
                                    label: modelData.name
                                    fill: Model.popupStyle(guide.currentState) === modelData.id ? guide.kit.green : guide.kit.paper
                                    onClicked: guide.applyQuickPatch(s => { s.popupStyle = modelData.id }, "Popups set to " + modelData.name + ".")
                                }
                            }
                        }
                    }
                }

                Preference {
                    visible: guide.step === 1
                    key: "colorfulWidgets"; initial: false
                    heading: "Colorful widgets"
                    explanation: "Use different accent colors from your palette across the bar."
                }
                Preference {
                    visible: guide.step === 1
                    group: "matugen"; key: "enabled"; initial: false
                    heading: "Generate theme colors from wallpapers"
                    explanation: "Use Matugen to update your theme when the wallpaper changes. Requires Matugen on this PC."
                }
                Preference {
                    visible: guide.step === 1
                    group: "matugen"; key: "syncTransitions"; initial: false
                    heading: "Wait for Matugen"
                    explanation: "When automatic colors are enabled, wait up to 3 seconds to start the theme and wallpaper transitions together. Leave off for faster changes."
                }

                // Wallpaper engine, source folder & optional auto-rotation
                Rectangle {
                    id: wpOnbCard
                    visible: guide.step === 1
                    width: parent.width
                    height: wpOnbCol.implicitHeight + 28
                    radius: 12
                    color: guide.kit.face
                    border.width: 2; border.color: guide.kit.ink

                    readonly property var wpConfig: Model.wallpaperSettings(guide.currentState)
                    readonly property var wpShared: wpConfig.shared

                    FolderDialog {
                        id: onbWpPicker
                        title: "Choose wallpaper folder"
                        onAccepted: {
                            const folder = decodeURIComponent(selectedFolder.toString().replace("file:///", "")).replace(/\//g, "\\")
                            guide.applyQuickPatch(s => {
                                const w = Model.wallpaperSettings(s)
                                w.shared = Object.assign({}, w.shared, { folder: folder })
                                s.wallpaper = w
                            }, "Wallpaper folder updated.")
                        }
                    }

                    Column {
                        id: wpOnbCol
                        x: 16; y: 14; width: parent.width - 32; spacing: 12

                        Column {
                            width: parent.width; spacing: 2
                            Text { text: "Wallpapers"; font: guide.kit.titleFont; color: guide.kit.text }
                            Text {
                                width: parent.width; wrapMode: Text.WordWrap
                                text: "Choose how wallpapers are rendered across your displays, plus an optional folder and rotation schedule."
                                font: guide.kit.smallFont; color: guide.kit.secondary
                            }
                        }

                        // 0. Wallpaper Engine choice (Windows Native vs Shell Layer with benefits)
                        WallpaperEnginePicker {
                            width: parent.width
                            kit: guide.kit
                            engine: wpOnbCard.wpConfig.engine
                            objectPrefix: "welcome-wp-engine-"
                            onSelected: engineId => {
                                const meta = Model.wallpaperEngines.find(e => e.id === engineId)
                                guide.applyQuickPatch(s => {
                                    const w = Model.wallpaperSettings(s)
                                    w.engine = engineId
                                    s.wallpaper = w
                                }, "Wallpaper engine set to " + (meta ? meta.name : engineId) + ".")
                            }
                        }

                        // 1. Source Folder
                        Column {
                            width: parent.width; spacing: 6
                            Text { text: "Wallpaper source folder"; font: guide.kit.strongFont; color: guide.kit.text }
                            Row {
                                width: parent.width; spacing: 8
                                BrutField {
                                    objectName: "welcome-wp-folder"
                                    width: parent.width - onbBrowseBtn.width - (onbClearBtn.visible ? onbClearBtn.width + 16 : 8)
                                    look: guide.kit
                                    placeholderText: "Default: Pictures folder"
                                    text: wpOnbCard.wpShared.folder ?? ""
                                    onEditingFinished: {
                                        const val = text.trim()
                                        guide.applyQuickPatch(s => {
                                            const w = Model.wallpaperSettings(s)
                                            w.shared = Object.assign({}, w.shared, { folder: val })
                                            s.wallpaper = w
                                        }, "Wallpaper folder updated.")
                                    }
                                }
                                Raised {
                                    id: onbBrowseBtn
                                    objectName: "welcome-wp-browse"
                                    look: guide.kit; height: 34; width: 92
                                    label: "Browse…"; fill: guide.kit.accent
                                    onClicked: onbWpPicker.open()
                                }
                                Raised {
                                    id: onbClearBtn
                                    visible: !!(wpOnbCard.wpShared.folder)
                                    look: guide.kit; height: 34; width: 64
                                    label: "Clear"; fill: guide.kit.paper
                                    onClicked: guide.applyQuickPatch(s => {
                                        const w = Model.wallpaperSettings(s)
                                        w.shared = Object.assign({}, w.shared, { folder: "" })
                                        s.wallpaper = w
                                    }, "Using default Pictures folder.")
                                }
                            }
                        }

                        // 2. Auto-change toggle
                        Row {
                            width: parent.width; spacing: 12
                            BrutSwitch {
                                objectName: "welcome-wp-auto"
                                look: guide.kit
                                anchors.verticalCenter: parent.verticalCenter
                                checked: !!wpOnbCard.wpShared.enabled
                                Accessible.name: "Auto-change wallpaper"
                                onClicked: {
                                    const nextOn = !checked
                                    guide.applyQuickPatch(s => {
                                        const w = Model.wallpaperSettings(s)
                                        w.shared = Object.assign({}, w.shared, { enabled: nextOn })
                                        s.wallpaper = w
                                    }, nextOn ? "Auto-change wallpaper enabled." : "Auto-change wallpaper disabled.")
                                }
                            }
                            Column {
                                width: parent.width - 70; spacing: 1
                                Text { text: "Auto-change wallpaper"; font: guide.kit.strongFont; color: guide.kit.text }
                                Text {
                                    width: parent.width; wrapMode: Text.WordWrap
                                    text: wpOnbCard.wpShared.enabled
                                        ? ("Rotates automatically every " + (wpOnbCard.wpShared.interval >= 60 && wpOnbCard.wpShared.interval % 60 === 0 ? ((wpOnbCard.wpShared.interval / 60) + " h") : (wpOnbCard.wpShared.interval + " min")) + ".")
                                        : "Manual only — switch wallpapers from the Chooser or hotkey."
                                    font: guide.kit.smallFont; color: guide.kit.secondary
                                }
                            }
                        }

                        // 3. Rotation interval (only visible when auto-change is enabled)
                        Column {
                            objectName: "welcome-wp-interval-box"
                            visible: !!wpOnbCard.wpShared.enabled
                            width: parent.width; spacing: 6
                            Text { text: "Rotation interval"; font: guide.kit.strongFont; color: guide.kit.text }
                            Flow {
                                width: parent.width; spacing: 8
                                Repeater {
                                    model: Model.intervalPresets
                                    delegate: Raised {
                                        required property int modelData
                                        objectName: "welcome-wp-int-" + modelData
                                        look: guide.kit; height: 30
                                        label: modelData >= 60 ? (modelData / 60) + " h" : modelData + " min"
                                        fill: (wpOnbCard.wpShared.interval ?? 15) === modelData ? guide.kit.yellow : guide.kit.paper
                                        onClicked: guide.applyQuickPatch(s => {
                                            const w = Model.wallpaperSettings(s)
                                            w.shared = Object.assign({}, w.shared, { interval: modelData })
                                            s.wallpaper = w
                                        }, "Rotation interval updated.")
                                    }
                                }
                            }
                        }
                    }
                }

                // Popup animation card with live motion preview stage matching Settings → Appearance → Motion
                Rectangle {
                    visible: guide.step === 1
                    width: parent.width
                    height: popupMotionCol.implicitHeight + 28
                    radius: 12
                    color: guide.kit.face
                    border.width: 2; border.color: guide.kit.ink

                    Column {
                        id: popupMotionCol
                        x: 16; y: 14; width: parent.width - 32; spacing: 12

                        Column {
                            width: parent.width; spacing: 2
                            Text { text: "Popup animation"; font: guide.kit.titleFont; color: guide.kit.text }
                            Text {
                                width: parent.width; wrapMode: Text.WordWrap
                                text: "Preview how widget popups enter and leave the bar. Slide follows the edge of each bar."
                                font: guide.kit.smallFont; color: guide.kit.secondary
                            }
                        }

                        PopupMotionPreview {
                            id: onbPopupPreview
                            objectName: "welcome-motion-preview-stage"
                            replayObjectName: "welcome-motion-replay-btn"
                            width: parent.width
                            kit: guide.kit
                            effect: guide.currentState.popupEffect ?? "slide"
                            animationSpeed: guide.currentState.animation ?? "Normal"
                        }

                        Row {
                            width: parent.width; spacing: 8
                            Repeater {
                                model: Model.popupEffects
                                delegate: Raised {
                                    required property string modelData
                                    required property int index
                                    objectName: "welcome-animation-" + modelData
                                    look: guide.kit
                                    width: Math.floor((parent.width - 32) / 5); height: 38
                                    label: ["Slide + fade", "Slide only", "Fade", "Zoom + fade", "Instant"][index]
                                    fill: (guide.currentState.popupEffect ?? "slide") === modelData ? guide.kit.sky : guide.kit.paper
                                    onClicked: {
                                        guide.applyQuickPatch(state => { state.popupEffect = modelData }, "Popup animation updated")
                                        onbPopupPreview.replay()
                                    }
                                }
                            }
                        }
                    }
                }

                WorkspaceIllustration {
                    id: workspaceSample
                    visible: guide.step >= 2
                    width: parent.width
                    kit: guide.kit
                    config: guide.currentState
                    clipboardPage: guide.step === 2
                }
                Preference {
                    visible: guide.step === 2
                    group: "clipboard"; key: "autoCapture"
                    heading: "Save clipboard history"
                    explanation: "Keep copied text, images and file paths on this PC. History may include sensitive content."
                }
                Preference {
                    visible: guide.step === 2
                    group: "clipboard"; key: "pasteOnSelect"
                    heading: "Paste on selection"
                    explanation: "Click or press Enter to paste in your previous app. Turn off to copy and keep Clipboard+ open."
                }
                Column {
                    visible: guide.step === 2 && Model.clipboardSettings(guide.currentState).autoCapture
                    spacing: 10
                    Text { text: "Expire unpinned items"; font: guide.kit.strongFont; color: guide.kit.text }
                    Row {
                        spacing: 8
                        Repeater {
                            model: [1, 7, 30, 0]
                            Raised {
                                required property int modelData
                                look: guide.kit; height: 32
                                label: modelData === 0 ? "Never" : modelData === 1 ? "1 day" : modelData + " days"
                                fill: Model.clipboardSettings(guide.currentState).maxAgeDays === modelData ? guide.kit.yellow : guide.kit.face
                                onClicked: guide.applyQuickPatch(state => {
                                    state.clipboard = Object.assign({}, state.clipboard, {maxAgeDays: modelData})
                                }, "History duration updated")
                            }
                        }
                    }
                }
                Preference {
                    visible: guide.step === 3
                    key: "dashboardCompactTabs"
                    heading: "Compact dashboard tabs"
                    explanation: "Show icons and expand the active tab to reveal its name."
                }
                Preference {
                    visible: guide.step === 3
                    group: "notifications"; key: "hideOnFullscreen"
                    heading: "Quiet fullscreen apps"
                    explanation: "Hide notification popups on a display while a game or video fills it."
                }
            }

            // ==================== TAB 1: CHANGELOG ====================
            Column {
                id: changelogCol
                visible: guide.tab === 1
                objectName: "onboarding-changelog-view"
                width: parent.width - 8
                spacing: 14
                readonly property var allReleases: guide.changelog.releases ?? []
                readonly property var visibleReleases: guide.showOlderReleases ? allReleases : allReleases.slice(0, 1)
                readonly property int olderCount: Math.max(0, allReleases.length - 1)

                Repeater {
                    model: changelogCol.visibleReleases
                    delegate: Rectangle {
                        id: relCard
                        required property var modelData
                        required property int index
                        objectName: "changelog-release-" + index
                        width: changelogCol.width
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
                                    Tag { visible: relCard.index === 0; look: guide.kit; fill: guide.kit.green; label: "Latest" }
                                    Tag { visible: !!relCard.modelData.tag && relCard.modelData.tag !== "v" + relCard.modelData.version; look: guide.kit; fill: guide.kit.sky; label: relCard.modelData.tag ?? "" }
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
                                    width: relCol.width; spacing: 5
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
                                            width: sec.width; wrapMode: Text.WordWrap
                                            text: "• " + modelData
                                            font: guide.kit.smallFont; color: guide.kit.text
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Toggle button for older versions (keeps latest release focused by default)
                Item {
                    visible: changelogCol.olderCount > 0
                    width: changelogCol.width
                    height: olderBtn.height + 4
                    Raised {
                        id: olderBtn
                        objectName: "changelog-toggle-older"
                        anchors.horizontalCenter: parent.horizontalCenter
                        look: guide.kit
                        height: 34
                        fill: guide.showOlderReleases ? guide.kit.face : guide.kit.sky
                        label: guide.showOlderReleases
                            ? "Hide older versions ▴"
                            : ("Show older versions (" + changelogCol.olderCount + ") ▾")
                        onClicked: guide.showOlderReleases = !guide.showOlderReleases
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
                width: parent.width - 392; elide: Text.ElideRight
                text: guide.statusMsg || "Run setup again from Settings → About."
                font: guide.kit.smallFont; color: guide.kit.secondary
            }

            Row {
                anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                spacing: 10
                Raised {
                    visible: guide.tab === 0 && guide.step > 0
                    look: guide.kit; height: 34; label: "Back"
                    onClicked: guide.step--
                }
                Raised {
                    look: guide.kit; height: 34; label: "Settings"
                    enabled: !guide.offerRestore
                    fill: guide.kit.accent
                    onClicked: { guide.markSeen(); guide.close(); Shell.openSettingsPage(0) }
                }
                Raised {
                    objectName: "onboarding-finish"
                    look: guide.kit; height: 34
                    label: guide.offerRestore ? "Cancel and close" : guide.tab === 1 ? "Close" : guide.step < guide.steps.length - 1 ? "Next" : "Finish"
                    fill: guide.kit.green
                    onClicked: {
                        if (guide.tab === 0 && guide.step < guide.steps.length - 1) guide.step++
                        else guide.close()
                    }
                }
            }
        }
    }
}
