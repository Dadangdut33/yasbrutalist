pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import "../BrutKit"
import "../BrutSkin"
import "../BrutMenu"
import "Model.js" as Model

// Neo-brutalist App & Everything File Launcher powered by YASB 3's native QuickLaunchSearch.
// Supports instant app launch, voidtools Everything indexed file search, calculator, window switcher & shell actions.
Window {
    id: launcher

    required property var theme
    property var display: Qt.application.screens[0]
    property string mode: "all" // "all", "apps", "files", "windows", "winsettings", "system", "calc"
    property real reveal: 0
    property bool searchPulse: false
    readonly property bool isSearching: !!(search.loading || searchPulse)

    readonly property Look kit: Look {
        theme: launcher.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    readonly property var dockTaskbarCfg: {
        const st = Shell.editor ? Shell.editor.draft : Shell.state
        return st?.dock?.settings?.Taskbar ?? ({})
    }
    readonly property bool everythingEnabled: dockTaskbarCfg.everythingSearch !== false
    readonly property string everythingBackend: dockTaskbarCfg.everythingBackend || "auto"

    readonly property var modeList: [
        { id: "all", label: "All", prefix: "", icon: "\ue721", hint: "Search apps, or type / files, w windows, @ settings, > commands, = calc…" },
        { id: "files", label: "Files", prefix: "/", icon: "\ue8b7", hint: "Search files & folders via Everything (/ …)…" },
        { id: "windows", label: "Windows", prefix: "w", icon: "\ue737", hint: "Switch to any open window (w …)…" },
        { id: "winsettings", label: "Settings", prefix: "@", icon: "\ue713", hint: "Jump to Windows Settings pages (@ display, sound, bluetooth…)…" },
        { id: "system", label: "Commands", prefix: ">", icon: "\ue7e8", hint: "Run system commands (> lock, sleep, restart, shutdown…)…" },
        { id: "calc", label: "Calc", prefix: "=", icon: "\ue8ef", hint: "Evaluate math expressions (= (128 * 4) / 3)…" }
    ]
    readonly property var currentModeMeta: modeList.find(m => m.id === mode) ?? modeList[0]

    title: "Yasbrutalist Launcher"
    objectName: "launcher-overlay"
    screen: display ?? Qt.application.screens[0]
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
    color: "transparent"
    x: display?.virtualX ?? 0
    y: display?.virtualY ?? 0
    width: display?.width ?? 1280
    height: display?.height ?? 720
    visible: false

    function openLauncher(screenName) {
        const scrs = Qt.application.screens
        display = scrs.find(s => s.name === screenName) ?? scrs[0]
        mode = "all"
        queryField.text = ""
        show()
        raise()
        requestActivate()
        if (typeof search.activate === "function") search.activate(launcher)
        queryField.forceActiveFocus()
        runSearch()
        revealAnim.restart()
    }

    function closeLauncher() {
        if (!visible) return
        if (typeof search.deactivate === "function") search.deactivate()
        hide()
        reveal = 0
    }

    Timer {
        id: pulseTimer
        interval: 220
        repeat: false
        onTriggered: launcher.searchPulse = false
    }

    function runSearch() {
        searchPulse = true
        pulseTimer.restart()
        const raw = queryField.text.replace(/^\s+/, "")
        // Support switching modes automatically when typing a known prefix + space in All mode
        if (mode === "all") {
            const lower = raw.toLowerCase()
            if (lower.startsWith("win ")) {
                mode = "windows"
                queryField.text = raw.slice(4)
            } else if (lower.startsWith("w ")) {
                mode = "windows"
                queryField.text = raw.slice(2)
            } else if (raw.startsWith("@ ")) {
                mode = "winsettings"
                queryField.text = raw.slice(2)
            } else if (raw.startsWith("> ")) {
                mode = "system"
                queryField.text = raw.slice(2)
            } else if (raw.startsWith("/ ")) {
                mode = "files"
                queryField.text = raw.slice(2)
            } else if (raw.startsWith("= ")) {
                mode = "calc"
                queryField.text = raw.slice(2)
            }
        }
        const term = queryField.text.replace(/^\s+/, "")
        const pfx = currentModeMeta.prefix || ""
        // Keep the trailing space after every prefix so YASB QuickLaunchSearch always triggers the provider!
        const query = pfx ? (pfx + " " + term) : term
        search.search(query)
    }

    function moveSelection(step) {
        if (resultList.count <= 0) return
        let idx = resultList.currentIndex
        for (let i = 0; i < resultList.count; ++i) {
            idx = Math.max(0, Math.min(resultList.count - 1, idx + step))
            const item = resultList.itemAtIndex(idx)
            if (!item || !item.isSeparator) break
        }
        resultList.currentIndex = idx
        resultList.positionViewAtIndex(idx, ListView.Contain)
    }

    function executeCurrent() {
        if (resultList.count <= 0) return
        let idx = resultList.currentIndex
        if (idx < 0 || idx >= resultList.count) idx = 0
        search.execute(idx)
    }

    NumberAnimation {
        id: revealAnim
        target: launcher
        property: "reveal"
        from: 0; to: 1
        duration: Motion.ms(130)
        easing.type: Easing.OutCubic
    }

    QuickLaunchSearch {
        id: search
        maxResults: 40
        homePage: false
        // Keep all providers stably registered (never toggled on tab switch) with distinct prefixes so
        // w (Open Windows), @ (Windows Settings), > (System Commands), / (Files) and = (Calc) always work immediately.
        providers: ({
            apps: {
                enabled: true,
                prefix: "*",
                priority: 0,
                show_recent: true,
                max_recent: 12,
                show_description: true
            },
            file_search: {
                enabled: launcher.everythingEnabled,
                prefix: "/",
                priority: 1,
                backend: launcher.everythingBackend,
                show_path: true,
                show_preview: false
            },
            calculator: {
                enabled: true,
                prefix: "=",
                priority: 0
            },
            window_switcher: {
                enabled: true,
                prefix: "w",
                priority: 0
            },
            settings: {
                enabled: true,
                prefix: "@",
                priority: 0
            },
            system_commands: {
                enabled: true,
                prefix: ">",
                priority: 0
            }
        })
        onCloseRequested: launcher.closeLauncher()
        onQueryRequested: txt => {
            const clean = String(txt ?? "")
            launcher.mode = "all"
            queryField.text = clean
            launcher.runSearch()
        }
    }

    Connections {
        target: search.results
        function onModelReset() {
            launcher.searchPulse = false
            resultList.currentIndex = 0
            Qt.callLater(() => launcher.moveSelection(0))
        }
    }

    Shortcut {
        sequence: "Escape"
        onActivated: launcher.closeLauncher()
    }

    // Context menu for right-clicking a launcher result
    property int ctxRow: -1
    property var ctxActions: []
    BrutMenu {
        id: resultMenu
        look: launcher.kit
        Repeater {
            model: launcher.ctxActions
            delegate: BrutMenuItem {
                required property var modelData
                look: launcher.kit
                text: modelData.title ?? modelData.label ?? ""
                onTriggered: search.runContextAction(launcher.ctxRow, modelData.id)
            }
        }
    }

    // Translucent backdrop scrim — clicking anywhere outside closes the launcher
    Rectangle {
        anchors.fill: parent
        opacity: launcher.reveal
        color: Skin.isDark ? Qt.rgba(0.04, 0.04, 0.07, 0.62) : Qt.rgba(0.10, 0.09, 0.07, 0.36)

        MouseArea {
            objectName: "launcher-scrim"
            anchors.fill: parent
            onClicked: launcher.closeLauncher()
        }

        // Centered neo-brutalist launcher slab + card
        Item {
            id: cardHost
            width: Math.min(690, parent.width - 40)
            height: Math.min(560, parent.height - 96)
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(48, Math.round((parent.height - height) * 0.28))
            scale: 0.95 + 0.05 * launcher.reveal

            // Hard offset ink shadow
            Rectangle {
                x: 8; y: 8
                width: parent.width; height: parent.height
                radius: 16
                color: launcher.kit.ink
            }

            Rectangle {
                anchors.fill: parent
                radius: 16
                color: Qt.alpha(launcher.kit.paper, Math.max(0.94, Skin.popupOpacity))
                border.width: 3
                border.color: launcher.kit.ink
                clip: true

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors { fill: parent; margins: 16 }
                    spacing: 12

                    // ==================== 1. SEARCH BAR HEADER ====================
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            radius: 11
                            color: launcher.kit.face
                            border.width: 2; border.color: launcher.kit.ink

                            RowLayout {
                                anchors { fill: parent; leftMargin: 12; rightMargin: 10 }
                                spacing: 10

                                Text {
                                    text: launcher.currentModeMeta.icon
                                    font.family: launcher.kit.iconFont.family; font.pixelSize: 18
                                    color: launcher.kit.accent
                                }

                                // Active prefix chip (Backspace at start returns cleanly to All mode)
                                Rectangle {
                                    objectName: "launcher-prefix-chip"
                                    visible: launcher.currentModeMeta.prefix !== ""
                                    Layout.preferredHeight: 26
                                    Layout.preferredWidth: pfxChipTxt.implicitWidth + 14
                                    radius: 6
                                    color: launcher.kit.yellow
                                    border.width: 1.5; border.color: launcher.kit.ink
                                    Text {
                                        id: pfxChipTxt
                                        anchors.centerIn: parent
                                        text: launcher.currentModeMeta.prefix + "  " + launcher.currentModeMeta.label
                                        font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                                        color: launcher.kit.onFill
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: { launcher.mode = "all"; launcher.runSearch(); queryField.forceActiveFocus() }
                                    }
                                }

                                TextInput {
                                    id: queryField
                                    objectName: "launcher-search"
                                    Layout.fillWidth: true
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.family: "Segoe UI"; font.pixelSize: 16; font.weight: Font.Bold
                                    color: launcher.kit.text
                                    selectionColor: launcher.kit.yellow
                                    selectedTextColor: launcher.kit.onFill
                                    clip: true
                                    onTextEdited: launcher.runSearch()
                                    Keys.onPressed: event => {
                                        if (event.key === Qt.Key_Backspace && queryField.text === "" && launcher.mode !== "all") {
                                            launcher.mode = "all"
                                            launcher.runSearch()
                                            event.accepted = true
                                        }
                                    }
                                    Keys.onUpPressed: event => { launcher.moveSelection(-1); event.accepted = true }
                                    Keys.onDownPressed: event => { launcher.moveSelection(1); event.accepted = true }
                                    Keys.onReturnPressed: event => { launcher.executeCurrent(); event.accepted = true }
                                    Keys.onEnterPressed: event => { launcher.executeCurrent(); event.accepted = true }
                                    Keys.onEscapePressed: event => { launcher.closeLauncher(); event.accepted = true }

                                    Text {
                                        visible: queryField.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width; elide: Text.ElideRight
                                        text: launcher.currentModeMeta.hint
                                        font.family: "Segoe UI"; font.pixelSize: 14; font.weight: Font.DemiBold
                                        color: launcher.kit.secondary
                                    }
                                }

                                // Live searching status indicator badge
                                Rectangle {
                                    objectName: "launcher-searching-badge"
                                    visible: launcher.isSearching
                                    Layout.preferredHeight: 24
                                    Layout.preferredWidth: searchBadgeRow.implicitWidth + 14
                                    radius: 6
                                    color: launcher.kit.sky
                                    border.width: 1.5; border.color: launcher.kit.ink
                                    Row {
                                        id: searchBadgeRow
                                        anchors.centerIn: parent; spacing: 5
                                        Rectangle {
                                            width: 7; height: 7; radius: 4
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: launcher.kit.onFill
                                            SequentialAnimation on opacity {
                                                running: launcher.isSearching; loops: Animation.Infinite
                                                NumberAnimation { from: 1; to: 0.25; duration: 360 }
                                                NumberAnimation { from: 0.25; to: 1; duration: 360 }
                                            }
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Searching…"
                                            font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                            color: launcher.kit.onFill
                                        }
                                    }
                                }

                                Tag {
                                    visible: launcher.everythingEnabled && !launcher.isSearching
                                    look: launcher.kit
                                    fill: launcher.mode === "files" ? launcher.kit.green : launcher.kit.yellow
                                    label: launcher.everythingBackend === "disk" ? "Disk" : "Everything"
                                }

                                Raised {
                                    visible: queryField.text !== ""
                                    look: launcher.kit; width: 26; height: 26
                                    label: "×"; fill: launcher.kit.paper
                                    onClicked: { queryField.text = ""; launcher.runSearch(); queryField.forceActiveFocus() }
                                }
                            }
                        }

                        Raised {
                            objectName: "launcher-close"
                            look: launcher.kit; width: 38; height: 44
                            glyph: "\ue8bb"; glyphSize: 12
                            fill: launcher.kit.coral
                            Accessible.name: "Close Launcher"
                            onClicked: launcher.closeLauncher()
                        }
                    }

                    // ==================== 2. MODE FILTER TABS + LIVE SEARCH BAR ====================
                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: launcher.modeList
                            delegate: Raised {
                                required property var modelData
                                objectName: "launcher-mode-" + modelData.id
                                look: launcher.kit; height: 30
                                glyph: modelData.icon; glyphSize: 12
                                label: modelData.prefix ? (modelData.label + " (" + modelData.prefix + ")") : modelData.label
                                fill: launcher.mode === modelData.id ? launcher.kit.yellow : launcher.kit.face
                                onClicked: {
                                    launcher.mode = modelData.id
                                    launcher.runSearch()
                                    queryField.forceActiveFocus()
                                }
                            }
                        }
                    }

                    // Animated indeterminate search progress bar when QuickLaunchSearch is working
                    Rectangle {
                        objectName: "launcher-loading-bar"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 4
                        radius: 2
                        color: launcher.kit.inset
                        clip: true
                        Rectangle {
                            id: scanRunner
                            visible: launcher.isSearching
                            width: Math.max(80, Math.round(parent.width * 0.28))
                            height: parent.height
                            radius: 2
                            color: launcher.kit.accent
                            NumberAnimation on x {
                                running: launcher.isSearching
                                loops: Animation.Infinite
                                from: -scanRunner.width
                                to: scanRunner.parent ? scanRunner.parent.width : 660
                                duration: 760
                                easing.type: Easing.InOutQuad
                            }
                        }
                    }

                    // ==================== 3. RESULTS LIST ====================
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 12
                        color: launcher.kit.inset
                        border.width: 2; border.color: launcher.kit.ink
                        clip: true

                        ListView {
                            id: resultList
                            objectName: "launcher-results"
                            anchors { fill: parent; margins: 8 }
                            spacing: 6
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: search.results
                            ScrollBar.vertical: BrutScrollBar { look: launcher.kit }
                            SmoothWheel { flickable: resultList; step: 96 }

                            delegate: Item {
                                id: resRow
                                required property int index
                                required property string title
                                required property string description
                                required property string icon
                                required property string iconText
                                required property bool separator
                                required property string path
                                readonly property bool isSeparator: separator
                                readonly property bool selected: ListView.isCurrentItem

                                objectName: "launcher-result-" + index
                                width: resultList.width - 14
                                height: separator ? 26 : 54

                                // Section heading row
                                Text {
                                    visible: resRow.separator
                                    anchors { left: parent.left; leftMargin: 6; bottom: parent.bottom; bottomMargin: 3 }
                                    text: resRow.title.toUpperCase()
                                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.8
                                    color: launcher.kit.secondary
                                }

                                // Result card
                                Rectangle {
                                    visible: !resRow.separator
                                    anchors.fill: parent
                                    radius: 9
                                    color: resRow.selected ? launcher.kit.yellow
                                        : rowArea.containsMouse ? launcher.kit.highlight
                                        : launcher.kit.face
                                    border.width: resRow.selected ? 2.5 : 1.5
                                    border.color: launcher.kit.ink

                                    RowLayout {
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        spacing: 12

                                        // Icon badge
                                        Rectangle {
                                            Layout.preferredWidth: 34; Layout.preferredHeight: 34
                                            radius: 8
                                            color: resRow.selected ? launcher.kit.paper : launcher.kit.inset
                                            border.width: 1.5; border.color: launcher.kit.ink

                                            Image {
                                                anchors { fill: parent; margins: 4 }
                                                visible: resRow.icon !== ""
                                                source: resRow.icon
                                                sourceSize: Qt.size(48, 48)
                                                fillMode: Image.PreserveAspectFit
                                                asynchronous: !resRow.icon.startsWith("image://")
                                            }
                                            Text {
                                                anchors.centerIn: parent
                                                visible: resRow.icon === ""
                                                text: resRow.iconText || "\ue737"
                                                font.family: resRow.iconText ? "Segoe UI Emoji" : launcher.kit.iconFont.family
                                                font.pixelSize: 16
                                                color: launcher.kit.text
                                            }
                                        }

                                        Column {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                width: parent.width; elide: Text.ElideRight
                                                text: resRow.title
                                                textFormat: Text.PlainText
                                                font: launcher.kit.strongFont
                                                color: resRow.selected ? launcher.kit.onFill : launcher.kit.text
                                            }
                                            Text {
                                                visible: resRow.description !== "" || resRow.path !== ""
                                                width: parent.width; elide: Text.ElideMiddle
                                                text: resRow.description || resRow.path
                                                textFormat: Text.PlainText
                                                font: launcher.kit.smallFont
                                                color: resRow.selected ? launcher.kit.onFill : launcher.kit.secondary
                                                opacity: resRow.selected ? 0.88 : 1
                                            }
                                        }

                                        Text {
                                            visible: resRow.selected
                                            text: "↵"
                                            font.family: "Segoe UI"; font.pixelSize: 14; font.weight: Font.Black
                                            color: launcher.kit.onFill
                                        }
                                    }

                                    MouseArea {
                                        id: rowArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        onEntered: resultList.currentIndex = resRow.index
                                        onClicked: mouse => {
                                            resultList.currentIndex = resRow.index
                                            if (mouse.button === Qt.RightButton && typeof search.contextActions === "function") {
                                                const acts = search.contextActions(resRow.index) ?? []
                                                if (acts.length > 0) {
                                                    launcher.ctxRow = resRow.index
                                                    launcher.ctxActions = acts
                                                    resultMenu.popup()
                                                }
                                                return
                                            }
                                            search.execute(resRow.index)
                                        }
                                    }
                                }
                            }
                        }

                        // Empty state
                        Column {
                            visible: resultList.count === 0
                            anchors.centerIn: parent; spacing: 6
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: search.loading ? "Searching…" : "No matching results"
                                font: launcher.kit.strongFont; color: launcher.kit.text
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: launcher.mode === "files"
                                    ? "Type a filename to search via Everything (or switch backend in Dock → Launcher)."
                                    : "Try typing an app name, filename, or = 2+2."
                                font: launcher.kit.smallFont; color: launcher.kit.secondary
                            }
                        }
                    }

                    // ==================== 4. QUICK SHELL ACTIONS FOOTER ====================
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: "Quick:"
                            font: launcher.kit.smallFont; color: launcher.kit.secondary
                        }
                        Raised {
                            look: launcher.kit; height: 28; glyph: "\ue8a9"; label: "Dashboard"; fill: launcher.kit.accent
                            onClicked: { const sn = launcher.display?.name ?? ""; launcher.closeLauncher(); Shell.toggleQuickOverlay("dashboard", sn) }
                        }
                        Raised {
                            look: launcher.kit; height: 28; glyph: "\uf0e3"; label: "Clipboard+"; fill: launcher.kit.sky
                            onClicked: { const sn = launcher.display?.name ?? ""; launcher.closeLauncher(); Shell.openClipboardPlus(sn) }
                        }
                        Raised {
                            look: launcher.kit; height: 28; glyph: "\ue91b"; label: "Wallpapers"; fill: launcher.kit.teal
                            onClicked: { const sn = launcher.display?.name ?? ""; launcher.closeLauncher(); Shell.openWallpaperPicker(sn) }
                        }
                        Raised {
                            look: launcher.kit; height: 28; glyph: "\ue713"; label: "Settings"; fill: launcher.kit.face
                            onClicked: { launcher.closeLauncher(); Shell.openSettingsPage(3) }
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "↑↓ · ↵ Launch · Esc"
                            font: launcher.kit.smallFont; color: launcher.kit.secondary
                        }
                    }
                }
            }
        }
    }
}
