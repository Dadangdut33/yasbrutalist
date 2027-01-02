pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import "../../BrutKit"
import "../../BrutSkin"
import "../../BrutMenu"
import "../Model.js" as Model

// Match apps locally. QuickLaunchSearch handles recent items and the other search modes.
Window {
    id: launcher
    ThemeReveal {}

    required property var theme
    property var display: Qt.application.screens[0]
    property string mode: "apps"
    property string presentation: "overlay" // "overlay" | "popup"
    property string anchorEdge: "top"
    property string anchorAlign: "center"
    property rect anchorRect: Qt.rect(0, 0, 0, 0)
    property bool opening: false
    property real reveal: 0
    property bool searchPulse: false
    property bool localApps: false
    property bool localFiles: false
    property string evPendingSeq: ""
    property string evState: "unknown" // "connected" | "connected_15a" | "fallback" | "offline" | "disk" | "unknown"
    property string evInstance: ""
    property string evVersion: ""
    property int evTotalHits: 0
    property int evElapsedMs: 0
    readonly property bool useLocalModel: localApps || localFiles
    readonly property bool isSearching: !localApps && !!(search.loading || searchPulse || evPendingSeq !== "")
    // Keep the Start catalog alive between opens. Only rebuild normalized names
    // on install/removal, and only expose the top matches to the view.
    LaunchpadApps { id: catalog; objectName: "launcher-catalog" }
    ListModel { id: matches; objectName: "launcher-app-matches" }
    readonly property var indexEntries: Array.from(catalog.apps ?? []).map(app => {
        const key = String(app.name).toLowerCase()
        const words = key.split(/[^a-z0-9]+/).filter(Boolean)
        return {id: String(app.id), name: app.name, icon: app.icon || "", key,
                compact: words.join(""), initials: words.map(w => w[0]).join("")}
    })
    onIndexEntriesChanged: if (visible && mode === "apps") Qt.callLater(runSearch)
    function filterApps(term) {
        const key = term.toLowerCase().trim()
        const tokens = key.split(/\s+/)
        const buckets = [[], [], [], [], []]
        for (const app of indexEntries) {
            const rank = app.key === key ? 0 : app.key.startsWith(key) ? 1
                : app.key.includes(" " + key) || app.initials === key ? 2
                : app.key.includes(key) || app.compact.includes(key) ? 3
                : tokens.length > 1 && tokens.every(t => app.key.includes(t)) ? 4 : -1
            if (rank >= 0 && buckets[rank].length < 40) buckets[rank].push(app)
        }
        let n = 0
        for (const bucket of buckets) {
            for (const app of bucket) {
                if (n >= 40) break
                if (n >= matches.count || matches.get(n).path !== app.id || matches.get(n).title !== app.name)
                    matches.set(n, {title:app.name, description:"Application", path:app.id,
                                    icon:app.icon, iconText:"", separator:false})
                n++
            }
        }
        if (matches.count > n) matches.remove(n, matches.count - n)
        localFiles = false
        localApps = true
        resultList.currentIndex = n ? 0 : -1
        resultList.positionViewAtBeginning()
    }
    function applyEverythingResult(seq, payload) {
        if (seq && evPendingSeq && seq !== evPendingSeq) return
        evPendingSeq = ""
        searchPulse = false
        pulseTimer.stop()
        if (!payload || mode !== "files") return
        evInstance = String(payload.instance || "")
        evVersion = String(payload.version || "")
        evTotalHits = Number(payload.total || 0)
        evElapsedMs = Number(payload.ms || 0)
        if (!payload.connected) {
            if (everythingBackend === "auto") {
                evState = "fallback"
                localFiles = false
                const term = queryField.text.replace(/^\s+/, "")
                search.search("/ " + term)
            } else {
                evState = "offline"
                localFiles = true
                localApps = false
                matches.clear()
                resultList.currentIndex = -1
            }
            return
        }
        evState = String(payload.state || (evInstance === "1.5a" ? "connected_15a" : "connected"))
        localApps = false
        localFiles = true
        const list = payload.items && payload.items.length !== undefined ? Array.from(payload.items) : []
        let n = 0
        for (const item of list) {
            if (!item || !item.path) continue
            const isDir = !!item.isDir
            const row = {
                title: String(item.name || item.path),
                description: String(item.dir || item.path),
                path: String(item.path),
                icon: "",
                iconText: isDir ? "📁" : "📄",
                separator: false
            }
            if (n >= matches.count) matches.append(row)
            else matches.set(n, row)
            n++
        }
        if (matches.count > n) matches.remove(n, matches.count - n)
        resultList.currentIndex = n ? 0 : -1
        resultList.positionViewAtBeginning()
    }
    function runRow(index) {
        if (localFiles) {
            if (index < 0 || index >= matches.count) return
            const p = matches.get(index).path
            if (!p) return
            closeLauncher()
            Shell.openLocalPath(p)
            return
        }
        if (!localApps) { search.execute(index); return }
        if (index < 0 || index >= matches.count) return
        const id = matches.get(index).path
        closeLauncher()
        catalog.launch(id)
    }

    readonly property Look kit: Look {
        theme: launcher.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    readonly property var preferences: Model.launcherSettings(Shell.state)
    readonly property bool everythingEnabled: preferences.files
    readonly property string everythingBackend: preferences.backend
    readonly property var quickActions: Model.quickMenu(Shell.state, "launcher")

    readonly property var modeList: [
        { id: "apps", label: "Apps", prefix: "", icon: "\ue721", hint: "Search installed apps…" },
        { id: "files", label: "Files", prefix: "/", icon: "\ue8b7", hint: "Search files & folders (/ …)…" },
        { id: "windows", label: "Windows", prefix: "w", icon: "\ue737", hint: "Switch to any open window (w …)…" },
        { id: "winsettings", label: "Settings", prefix: "@", icon: "\ue713", hint: "Jump to Windows Settings pages (@ display, sound, bluetooth…)…" },
        { id: "system", label: "Commands", prefix: ">", icon: "\ue7e8", hint: "Run system commands (> lock, sleep, restart, shutdown…)…" },
        { id: "calc", label: "Calc", prefix: "=", icon: "\ue8ef", hint: "Evaluate math expressions (= (128 * 4) / 3)…" }
    ]
    readonly property var currentModeMeta: modeList.find(m => m.id === mode) ?? modeList[0]

    readonly property bool isPopup: presentation === "popup"
    readonly property bool connected: isPopup && Skin.popupConnected
    readonly property var insets: Model.safeInsets(Shell.state, display?.name ?? "", Qt.application.screens[0]?.name ?? "")
    readonly property string effectiveEdge: {
        if (anchorEdge === "top-left" || anchorEdge === "top-right") return "top"
        if (anchorEdge === "bottom-left" || anchorEdge === "bottom-right") return "bottom"
        return (anchorEdge === "left" || anchorEdge === "right" || anchorEdge === "bottom" || anchorEdge === "top") ? anchorEdge : "top"
    }
    readonly property string effectiveAlign: {
        if (anchorEdge === "top-left" || anchorEdge === "bottom-left") return "start"
        if (anchorEdge === "top-right" || anchorEdge === "bottom-right") return "end"
        return anchorAlign || "center"
    }
    readonly property int shadowSize: isPopup ? (connected || Skin.popupOpacity < 1 ? 0 : kit.shadow) : 8
    readonly property int popupW: Math.min(680, Math.max(380, (display?.width ?? 1280) - insets.left - insets.right - (connected ? 0 : 24)))
    readonly property int popupH: Math.min(520, Math.max(340, (display?.height ?? 720) - insets.top - insets.bottom - (connected ? 0 : 24)))

    title: "Yasbrutalist Launcher"
    objectName: "launcher-overlay"
    screen: display ?? Qt.application.screens[0]
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
    color: "transparent"
    width: isPopup ? (popupW + shadowSize) : (display?.width ?? 1280)
    height: isPopup ? (popupH + shadowSize) : (display?.height ?? 720)
    visible: false

    function place() {
        const scr = display ?? Qt.application.screens[0]
        if (!scr) return
        if (launcher.screen !== scr) launcher.screen = scr
        if (!isPopup) {
            x = scr.virtualX
            y = scr.virtualY
            return
        }
        const w = Math.max(320, popupW + shadowSize)
        const h = Math.max(280, popupH + shadowSize)
        const pad = connected ? 0 : 12
        const minX = scr.virtualX + insets.left + pad
        const maxX = Math.max(minX, scr.virtualX + scr.width - w - insets.right - pad)
        const minY = scr.virtualY + insets.top + pad
        const maxY = Math.max(minY, scr.virtualY + scr.height - h - insets.bottom - pad)
        let tx = Math.round((minX + maxX) / 2)
        let ty = Math.round((minY + maxY) / 2)
        if (effectiveEdge === "left") {
            tx = minX
            ty = anchorRect.height > 0
                ? Math.round(anchorRect.y + (anchorRect.height - h) / 2)
                : (effectiveAlign === "start" ? minY : effectiveAlign === "end" ? maxY : Math.round((minY + maxY) / 2))
        } else if (effectiveEdge === "right") {
            tx = maxX
            ty = anchorRect.height > 0
                ? Math.round(anchorRect.y + (anchorRect.height - h) / 2)
                : (effectiveAlign === "start" ? minY : effectiveAlign === "end" ? maxY : Math.round((minY + maxY) / 2))
        } else if (effectiveEdge === "top") {
            ty = minY
            tx = anchorRect.width > 0
                ? Math.round(anchorRect.x + (anchorRect.width - w) / 2)
                : (effectiveAlign === "start" ? minX : effectiveAlign === "end" ? maxX : Math.round((minX + maxX) / 2))
        } else if (effectiveEdge === "bottom") {
            ty = maxY
            tx = anchorRect.width > 0
                ? Math.round(anchorRect.x + (anchorRect.width - w) / 2)
                : (effectiveAlign === "start" ? minX : effectiveAlign === "end" ? maxX : Math.round((minX + maxX) / 2))
        }
        x = Math.round(Math.max(minX, Math.min(tx, maxX)))
        y = Math.round(Math.max(minY, Math.min(ty, maxY)))
    }

    onWidthChanged: if (visible) place()
    onHeightChanged: if (visible) place()
    onActiveChanged: {
        if (!active && visible && isPopup && !opening && !resultMenu.visible) {
            Qt.callLater(() => {
                if (launcher.visible && launcher.isPopup && !launcher.active && !launcher.opening && !resultMenu.visible)
                    launcher.closeLauncher()
            })
        }
    }

    function openLauncher(screenName, options) {
        const scrs = Qt.application.screens
        display = scrs.find(s => s.name === screenName) ?? scrs[0]
        const opts = (options && typeof options === "object") ? options : ({})
        presentation = opts.mode === "popup" ? "popup" : "overlay"
        anchorEdge = opts.edge || "top"
        anchorAlign = opts.align || "center"
        anchorRect = opts.anchorRect ?? Qt.rect(0, 0, 0, 0)
        opening = true
        if (!preferences.remember || (mode === "files" && !preferences.files)) mode = "apps"
        queryField.text = ""
        place()
        show()
        raise()
        requestActivate()
        Qt.callLater(place)
        if (typeof search.activate === "function") search.activate(launcher)
        queryField.forceActiveFocus()
        runSearch()
        revealAnim.restart()
        openGuard.restart()
    }

    function closeLauncher() {
        if (!visible) return
        if (typeof search.deactivate === "function") search.deactivate()
        hide()
        reveal = 0
        opening = false
    }

    Timer {
        id: openGuard
        interval: 220
        repeat: false
        onTriggered: launcher.opening = false
    }

    Timer {
        id: pulseTimer
        interval: 220
        repeat: false
        onTriggered: launcher.searchPulse = false
    }

    Timer {
        id: evDebounce
        interval: 45
        repeat: false
        onTriggered: {
            if (launcher.mode !== "files" || !launcher.everythingEnabled || launcher.everythingBackend === "disk") return
            const term = queryField.text.replace(/^\s+/, "")
            const seq = Shell.searchEverything(term, 40)
            if (seq) {
                launcher.evPendingSeq = seq
            } else {
                launcher.localFiles = false
                search.search("/ " + term)
            }
        }
    }

    Connections {
        target: Shell
        function onEverythingSearchResult(seq, payload) {
            launcher.applyEverythingResult(seq, payload)
        }
    }

    function runSearch() {
        evDebounce.stop()
        evPendingSeq = ""
        searchPulse = true
        pulseTimer.restart()
        const raw = queryField.text.replace(/^\s+/, "")
        // Support switching modes automatically when typing a known prefix + space in Apps mode
        if (mode === "apps") {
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
            } else if (everythingEnabled && raw.startsWith("/ ")) {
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
        if (mode === "apps" && term.trim() && indexEntries.length) {
            searchPulse = false
            pulseTimer.stop()
            filterApps(term)
            return
        }
        if (mode === "files" && everythingEnabled) {
            if (everythingBackend === "disk") {
                evState = "disk"
                localApps = false
                localFiles = false
                search.search(query)
                return
            }
            if (Shell.shellDaemonReady) {
                localApps = false
                localFiles = true
                if (!term.trim()) {
                    matches.clear()
                    evTotalHits = 0
                    evElapsedMs = 0
                    // Probe Everything status immediately when entering Files mode with empty input
                    const probeSeq = Shell.searchEverything("", 1)
                    if (probeSeq) evPendingSeq = probeSeq
                    else { searchPulse = false; pulseTimer.stop() }
                    return
                }
                evDebounce.restart()
                return
            }
        }
        localApps = false
        localFiles = false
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
        runRow(idx)
    }

    NumberAnimation {
        id: revealAnim
        target: launcher
        property: "reveal"
        from: 0; to: 1
        duration: Motion.popupMs(195)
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
                show_recent: launcher.preferences.recent,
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
            launcher.mode = "apps"
            queryField.text = clean
            launcher.runSearch()
        }
    }

    Connections {
        target: search.results
        function onModelReset() {
            if (launcher.localApps) return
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
    property string ctxApp: ""
    property string ctxFilePath: ""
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
                onTriggered: {
                    if (launcher.ctxFilePath) {
                        const fp = launcher.ctxFilePath
                        if (modelData.id === "copy_path") {
                            Shell.copyPlainText(fp)
                        } else if (modelData.id === "open_folder") {
                            launcher.closeLauncher()
                            Shell.revealLocalPath(fp)
                        } else {
                            launcher.closeLauncher()
                            Shell.openLocalPath(fp)
                        }
                        return
                    }
                    if (!launcher.ctxApp) { search.runContextAction(launcher.ctxRow, modelData.id); return }
                    const id = launcher.ctxApp
                    launcher.closeLauncher()
                    if (modelData.id === "open") catalog.launch(id)
                    else catalog.run(id, modelData.id)
                }
            }
        }
    }

    // Translucent backdrop scrim in overlay mode; transparent anchored popup surface in popup mode
    Rectangle {
        anchors.fill: parent
        opacity: launcher.reveal
        color: launcher.isPopup ? "transparent" : (Skin.isDark ? Qt.rgba(0.04, 0.04, 0.07, 0.62) : Qt.rgba(0.10, 0.09, 0.07, 0.36))

        MouseArea {
            objectName: "launcher-scrim"
            visible: !launcher.isPopup
            anchors.fill: parent
            onClicked: launcher.closeLauncher()
        }

        // Neo-brutalist launcher slab + card (centered spotlight in overlay mode, anchored card in popup mode)
        Item {
            id: cardHost
            width: launcher.isPopup ? launcher.popupW : Math.min(690, parent.width - 40)
            height: launcher.isPopup ? launcher.popupH : Math.min(560, parent.height - 96)
            x: launcher.isPopup ? 0 : Math.round((parent.width - width) / 2)
            y: launcher.isPopup ? 0 : Math.max(48, Math.round((parent.height - height) * 0.28))
            scale: Motion.zoom(launcher.reveal)
            transform: Translate {
                x: launcher.isPopup
                    ? (launcher.effectiveEdge === "left" ? -Motion.slide(launcher.reveal) : launcher.effectiveEdge === "right" ? Motion.slide(launcher.reveal) : 0)
                    : 0
                y: launcher.isPopup
                    ? (launcher.effectiveEdge === "top" ? -Motion.slide(launcher.reveal) : launcher.effectiveEdge === "bottom" ? Motion.slide(launcher.reveal) : 0)
                    : -Motion.slide(launcher.reveal)
            }

            // Hard offset shadow (hidden in connected popup mode)
            Rectangle {
                visible: launcher.shadowSize > 0
                x: launcher.shadowSize; y: launcher.shadowSize
                width: parent.width; height: parent.height
                radius: launcher.isPopup ? 14 : 16
                color: launcher.isPopup ? launcher.kit.slab : launcher.kit.ink
                border.width: launcher.isPopup ? 2 : 0; border.color: launcher.kit.ink
            }

            Rectangle {
                anchors.fill: parent
                readonly property real baseR: launcher.isPopup ? 14 : 16
                radius: baseR
                topLeftRadius: launcher.connected && (launcher.effectiveEdge === "top" || launcher.effectiveEdge === "left") ? 0 : baseR
                topRightRadius: launcher.connected && (launcher.effectiveEdge === "top" || launcher.effectiveEdge === "right") ? 0 : baseR
                bottomLeftRadius: launcher.connected && (launcher.effectiveEdge === "bottom" || launcher.effectiveEdge === "left") ? 0 : baseR
                bottomRightRadius: launcher.connected && (launcher.effectiveEdge === "bottom" || launcher.effectiveEdge === "right") ? 0 : baseR
                color: Qt.alpha(launcher.kit.paper, launcher.isPopup ? Skin.popupOpacity : Math.max(0.94, Skin.popupOpacity))
                border.width: launcher.isPopup ? 2 : 3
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

                                // Active prefix chip (Backspace at start returns cleanly to Apps mode)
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
                                        onClicked: { launcher.mode = "apps"; launcher.runSearch(); queryField.forceActiveFocus() }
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
                                        if (event.key === Qt.Key_Backspace && queryField.text === "" && launcher.mode !== "apps") {
                                            launcher.mode = "apps"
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
                            model: launcher.modeList.filter(m => m.id !== "files" || launcher.everythingEnabled)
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

                    // Live Everything / File Search diagnostic status strip in Files mode
                    Rectangle {
                        id: filesStatusBar
                        objectName: "launcher-files-status"
                        visible: launcher.mode === "files" && launcher.everythingEnabled
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: 8
                        color: launcher.kit.face
                        border.width: 1.5; border.color: launcher.kit.ink

                        readonly property bool isConnected: launcher.evState === "connected" || launcher.evState === "connected_15a"
                        readonly property color pillTone: isConnected ? launcher.kit.green
                            : launcher.evState === "disk" ? launcher.kit.sky
                            : launcher.evState === "fallback" ? launcher.kit.yellow
                            : launcher.evState === "offline" ? launcher.kit.coral
                            : launcher.kit.inset
                        readonly property string pillLabel: launcher.evState === "connected_15a" ? "Everything 1.5a · Connected"
                            : launcher.evState === "connected" ? "Everything · Connected"
                            : launcher.evState === "disk" ? "Disk search"
                            : launcher.evState === "fallback" ? "Everything offline · Disk fallback"
                            : launcher.evState === "offline" ? "Everything offline"
                            : (launcher.everythingBackend === "disk" ? "Disk search" : "Checking Everything…")

                        RowLayout {
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                            spacing: 8

                            Rectangle {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: evPillTxt.implicitWidth + 14
                                radius: 6
                                color: filesStatusBar.pillTone
                                border.width: 1; border.color: launcher.kit.ink
                                Text {
                                    id: evPillTxt
                                    anchors.centerIn: parent
                                    text: filesStatusBar.pillLabel
                                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                    color: Skin.readable(parent.color, launcher.kit.text)
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                font: launcher.kit.smallFont
                                color: launcher.kit.secondary
                                text: filesStatusBar.isConnected
                                    ? (launcher.evTotalHits > 0
                                        ? (launcher.evTotalHits + " matches · " + launcher.evElapsedMs + " ms" + (launcher.evVersion ? (" · v" + launcher.evVersion) : ""))
                                        : (launcher.evVersion ? ("Ready · v" + launcher.evVersion + " · Type to search all indexed files") : "Ready · Type to search indexed files"))
                                    : launcher.evState === "offline"
                                    ? "Start Everything (1.4 or 1.5a) or switch backend to Automatic / Disk"
                                    : launcher.evState === "fallback"
                                    ? "Everything not running — searching folders directly"
                                    : "Direct disk search active"
                            }

                            Raised {
                                objectName: "launcher-files-settings-btn"
                                look: launcher.kit; height: 24; label: "Diagnostics"
                                onClicked: { launcher.closeLauncher(); Shell.openSettingsPage(15) }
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
                            model: launcher.useLocalModel ? matches : search.results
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
                                                source: launcher.localApps ? resRow.icon.replace(/\/\d+$/, "/" + catalog.iconRevision) : resRow.icon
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
                                            if (mouse.button === Qt.RightButton) {
                                                if (launcher.localFiles) {
                                                    launcher.ctxApp = ""
                                                    launcher.ctxFilePath = resRow.path
                                                    launcher.ctxRow = resRow.index
                                                    launcher.ctxActions = [
                                                        { id: "open", title: "Open" },
                                                        { id: "open_folder", title: "Open containing folder" },
                                                        { id: "copy_path", title: "Copy full path" }
                                                    ]
                                                    resultMenu.popup()
                                                    return
                                                }
                                                if (typeof search.contextActions === "function") {
                                                    launcher.ctxFilePath = ""
                                                    launcher.ctxApp = launcher.localApps ? resRow.path : ""
                                                    const acts = launcher.ctxApp
                                                        ? [{id:"open", title:"Open"}].concat(Array.from(catalog.actions(launcher.ctxApp))
                                                            .map(id => ({id, title: String(id).replace(/_/g, " ")})))
                                                        : search.contextActions(resRow.index) ?? []
                                                    if (acts.length > 0) {
                                                        launcher.ctxRow = resRow.index
                                                        launcher.ctxActions = acts
                                                        resultMenu.popup()
                                                    }
                                                }
                                                return
                                            }
                                            launcher.runRow(resRow.index)
                                        }
                                    }
                                }
                            }
                        }

                        // Empty state (with rich Everything offline diagnostic card when applicable)
                        Column {
                            visible: resultList.count === 0
                            anchors.centerIn: parent; spacing: 8
                            width: Math.min(440, parent.width - 40)
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: launcher.isSearching ? "Searching…"
                                    : (launcher.mode === "files" && launcher.evState === "offline") ? "Everything is not connected"
                                    : (launcher.mode === "files" && queryField.text.trim() === "") ? "Type to search files & folders"
                                    : "No matching results"
                                font: launcher.kit.strongFont; color: launcher.kit.text
                            }
                            Text {
                                width: parent.width; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter
                                text: launcher.mode === "files" && launcher.evState === "offline"
                                    ? "Everything Only mode is active, but no Everything (1.4 or 1.5a) IPC window responded. Launch Everything or open File Search diagnostics."
                                    : launcher.mode === "files"
                                    ? "Search by filename or path (supports Everything 1.4 & 1.5a syntax)."
                                    : "Try typing an app name, filename, or = 2+2."
                                font: launcher.kit.smallFont; color: launcher.kit.secondary
                            }
                            Row {
                                visible: launcher.mode === "files" && launcher.evState === "offline"
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 8
                                Raised {
                                    look: launcher.kit; height: 28; label: "Retry"; fill: launcher.kit.yellow
                                    onClicked: launcher.runSearch()
                                }
                                Raised {
                                    look: launcher.kit; height: 28; label: "Open diagnostics"; fill: launcher.kit.sky
                                    onClicked: { launcher.closeLauncher(); Shell.openSettingsPage(15) }
                                }
                            }
                        }
                    }

                    // ==================== 4. QUICK SHELL ACTIONS FOOTER ====================
                    RowLayout {
                        visible: launcher.quickActions.length > 0
                        Layout.fillWidth: true; spacing: 8
                        Repeater {
                            model: launcher.quickActions
                            delegate: Raised {
                                required property var modelData
                                objectName: "launcher-quick-" + modelData.id
                                Layout.fillWidth: true; Layout.preferredWidth: 100; Layout.minimumWidth: 0
                                look: launcher.kit; height: 30
                                glyph: modelData.icon; label: modelData.name
                                fill: launcher.kit[modelData.tone]
                                onClicked: {
                                    launcher.closeLauncher()
                                    Shell.runQuickAction(modelData.id, launcher.display)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
