pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"
import "../BrutShell/Model.js" as Model
import "../Clipboard"
import "../Notes"
import "../Tasks"

// Full-screen neo-brutalist Clipboard+ Workspace:
// - Left sidebar: Pinned clipboard items (images, colors, code, links, files, text) + live ToDo checklist
// - Center canvas: Draggable, resizable, color-coded sticky notes synced with NotesStore
// - Bottom dock: Categorized Clipboard History card strip with live count badges, search, preview lightbox & clear
Window {
    id: workspace

    required property var theme
    property var display: Qt.application.screens[0]
    property string category: "all"
    property string query: ""
    property string copiedUid: ""
    property string copiedEmoji: ""
    property bool settingsOpen: false
    property bool emojiOpen: false
    property string emojiGroup: "smileys"
    property string emojiQuery: ""
    property bool confirmClear: false
    property var previewEntry: null
    property int topZ: 10
    property real reveal: 0
    property string focusZone: ""
    property double destination: 0
    property bool awaitingFocus: false

    function finishOpening() {
        if (!visible || !awaitingFocus || !active) return
        awaitingFocus = false
        activateRetry.stop()
        focusTabZone(cfg.initialFocus)
    }
    onActiveChanged: if (active && awaitingFocus) Qt.callLater(finishOpening)
    Timer {
        id: activateRetry
        property int attempts: 0
        interval: 55
        repeat: true
        onTriggered: {
            if (!workspace.visible || ++attempts > 5) {
                stop()
                workspace.awaitingFocus = false
            } else if (workspace.active) workspace.finishOpening()
            else workspace.requestActivate()
        }
    }
    property int historyIndex: 0
    property int pinnedIndex: 0

    readonly property var tabFlow: Model.normalizeTabOrder(cfg.tabOrder)
    readonly property string focusZoneLabel: (Model.clipboardTabZones.find(z => z.id === focusZone)?.name) ?? ""

    readonly property var unpinnedCounts: {
        const counts = { all: 0, text: 0, link: 0, code: 0, color: 0, image: 0, files: 0 }
        for (const e of ClipboardStore.entries) {
            if (e.pinned) continue
            counts.all += 1
            const t = e.type || "text"
            if (counts[t] !== undefined) counts[t] += 1
        }
        return counts
    }

    function focusTabZone(zoneId) {
        if (!zoneId) return
        awaitingFocus = false
        activateRetry.stop()
        focusZone = zoneId
        if (zoneId === "search") {
            searchField.forceActiveFocus()
            searchField.selectAll()
        } else if (zoneId === "todo") {
            todoInput.forceActiveFocus()
        } else if (zoneId === "history") {
            historyIndex = Math.max(0, Math.min(Math.max(0, filteredEntries.length - 1), historyIndex))
            historyKeyHost.forceActiveFocus()
            if (filteredEntries.length > 0) cardStrip.positionViewAtIndex(historyIndex, ListView.Contain)
        } else if (zoneId === "pinned") {
            pinnedIndex = Math.max(0, Math.min(Math.max(0, ClipboardStore.pinnedEntries.length - 1), pinnedIndex))
            pinnedKeyHost.forceActiveFocus()
        } else if (zoneId === "notes") {
            notesKeyHost.forceActiveFocus()
        }
    }

    function stepTabZone(delta) {
        const order = tabFlow
        if (!order.length) return
        const curIdx = order.indexOf(focusZone)
        const nextIdx = curIdx < 0
            ? (delta > 0 ? 0 : order.length - 1)
            : (curIdx + delta + order.length) % order.length
        focusTabZone(order[nextIdx])
    }

    readonly property Look kit: Look {
        theme: workspace.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }
    readonly property var cfg: Shell.liveClipboard
    // Reserve the bars on the native window itself, including the scrim and its hit area.
    readonly property var insets: cfg.coverBars ? { left: 0, top: 0, right: 0, bottom: 0 }
        : Model.safeInsets(Shell.state, display?.name ?? "", Qt.application.screens[0]?.name ?? "")
    readonly property var noteTones: ["yellow", "pink", "green", "sky", "purple", "coral", "orange", "teal"]

    readonly property var filteredEmojis: {
        const q = emojiQuery.trim().toLowerCase()
        if (q) {
            const out = []
            for (const g of ClipboardStore.emojiGroups) {
                const gMatch = g.label.toLowerCase().includes(q)
                for (const item of g.items) {
                    const ch = Array.isArray(item) ? item[0] : item.c
                    const kw = Array.isArray(item) ? (item[1] || "") : (item.k || "")
                    if (gMatch || kw.toLowerCase().includes(q) || ch === q)
                        out.push(ch)
                }
            }
            return out
        }
        if (emojiGroup === "recent") return ClipboardStore.recentEmojis
        const grp = ClipboardStore.emojiGroups.find(g => g.id === emojiGroup) ?? ClipboardStore.emojiGroups[0]
        return grp ? grp.items.map(i => Array.isArray(i) ? i[0] : i.c) : []
    }

    // Exclude pinned entries from the bottom history strip so pinned items live cleanly in the left sidebar without cluttering history.
    readonly property var filteredEntries: {
        const q = query.trim().toLowerCase()
        const cat = category
        return ClipboardStore.entries.filter(e => {
            if (e.pinned) return false
            if (cat !== "all" && (e.type || "text") !== cat) return false
            if (!q) return true
            const hay = ((e.text || "") + " " + (e.type || "") + " " + (e.colorHex || "") + " " + ((e.files || []).join(" "))).toLowerCase()
            return hay.includes(q)
        })
    }

    title: "Clipboard+ Workspace"
    objectName: "clipboard-plus-overlay"
    screen: display ?? Qt.application.screens[0]
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
    color: "transparent"
    x: (display?.virtualX ?? 0) + insets.left
    y: (display?.virtualY ?? 0) + insets.top
    width: Math.max(1, (display?.width ?? 1280) - insets.left - insets.right)
    height: Math.max(1, (display?.height ?? 720) - insets.top - insets.bottom)
    visible: false

    TextEdit { id: textClip; visible: false }
    Timer { id: copiedReset; interval: 1300; onTriggered: workspace.copiedUid = "" }
    Timer { id: copiedEmojiReset; interval: 1200; onTriggered: workspace.copiedEmoji = "" }
    Timer { id: clearReset; interval: 3200; onTriggered: workspace.confirmClear = false }
    Timer { id: backdropRetry; interval: 45; repeat: false; onTriggered: workspace.applyBackdrop() }

    readonly property bool backdropActive: (cfg.backdrop || "none") !== "none"

    function applyBackdrop() {
        if (!visible) return
        const mode = cfg.backdrop || "none"
        if (mode === "none") {
            Shell.applyWindowBackdrop(workspace.title, "none", -1)
            return
        }
        const scrim = Math.max(0, Math.min(95, Number(cfg.scrimOpacity ?? 56)))
        // Pure blur stays light & clear; acrylic/mica scale smoothly with scrimOpacity.
        const alpha = mode === "blur"
            ? Math.max(20, Math.min(120, Math.round(20 + scrim * 0.9)))
            : mode === "acrylic"
                ? Math.max(28, Math.min(200, Math.round(34 + scrim * 1.65)))
                : Math.max(44, Math.min(220, Math.round(50 + scrim * 1.75)))
        Shell.applyWindowBackdrop(workspace.title, mode, alpha)
    }

    Connections {
        target: Skin
        function onIsDarkChanged() { if (workspace.visible) workspace.applyBackdrop() }
    }
    onCfgChanged: {
        ClipboardStore.applyConfig(cfg)
        if (visible) applyBackdrop()
    }

    function openWorkspace(screenName) {
        const scrs = Qt.application.screens
        display = scrs.find(s => s.name === screenName) ?? scrs[0]
        ClipboardStore.applyConfig(cfg)
        confirmClear = false
        previewEntry = null
        emojiOpen = false
        historyIndex = 0
        pinnedIndex = 0
        ClipboardStore.pollWindowsClipboard()
        focusTabZone(cfg.initialFocus)
        awaitingFocus = true
        show()
        raise()
        requestActivate()
        activateRetry.attempts = 0
        activateRetry.restart()
        Qt.callLater(finishOpening)
        if (backdropActive) {
            applyBackdrop()
            if (!Shell.backdropDaemonReady) backdropRetry.restart()
        }
        if (Motion.ms(140) <= 0) reveal = 1
        else revealAnim.restart()
    }

    function closeWorkspace() {
        for (let i = 0; i < stickyNotes.count; ++i) stickyNotes.itemAt(i)?.flushText()
        awaitingFocus = false
        activateRetry.stop()
        backdropRetry.stop()
        previewEntry = null
        settingsOpen = false
        emojiOpen = false
        confirmClear = false
        hide()
        reveal = 0
        // Destroy on close so the next open always gets a brand-new Win32 HWND with zero stale DWM state.
        if (Shell.clipboardPlus === workspace) Shell.clipboardPlus = null
        Qt.callLater(() => { try { workspace.destroy() } catch (_) {} })
    }

    function pickEmoji(ch) {
        if (!ch) return
        copyRawText(ch)
        ClipboardStore.recordEmojiUse(ch)
        copiedEmoji = ch
        copiedEmojiReset.restart()
    }

    // Give focus back while our window is still foreground. Hiding a Qt.Tool
    // alone lets Windows pick a different window from the Z order.
    TaskbarApps { id: pasteWindows }

    function selectEntry(entry) {
        if (!entry || previewEntry) return
        if (!cfg.pasteOnSelect) {
            copyEntry(entry)
            return
        }
        if (!ClipboardStore.copyEntry(entry, destination, true)) return
        if (active && destination > 0) pasteWindows.focus(destination)
        closeWorkspace()
    }

    function copyEntry(entry) {
        if (!ClipboardStore.copyEntry(entry, 0, false, !cfg.pasteOnSelect)) return
        copiedUid = entry.uid || ""
        copiedReset.restart()
    }

    function copyRawText(text) {
        if (!text) return
        ClipboardStore.lastSeen = text
        textClip.text = text
        textClip.selectAll()
        textClip.copy()
    }

    function fileUrl(p) {
        if (!p) return ""
        const clean = String(p).replace(/\\/g, "/")
        if (clean.startsWith("file:///")) return clean
        return "file:///" + clean
    }

    function entryDisplayTitle(entry) {
        const meta = ClipboardStore.categoryMeta(entry?.type || "text")
        return meta.label
    }

    function cycleTone(current) {
        const idx = noteTones.indexOf(current || "yellow")
        return noteTones[(idx + 1) % noteTones.length]
    }

    NumberAnimation {
        id: revealAnim
        target: workspace
        property: "reveal"
        from: 0; to: 1
        duration: Motion.popupMs(195)
        easing.type: Easing.OutCubic
    }

    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (workspace.previewEntry) workspace.previewEntry = null
            else if (workspace.emojiOpen) workspace.emojiOpen = false
            else if (workspace.settingsOpen) workspace.settingsOpen = false
            else workspace.closeWorkspace()
        }
    }
    Shortcut {
        sequence: "Tab"
        enabled: workspace.visible && !workspace.previewEntry && !workspace.emojiOpen
        onActivated: workspace.stepTabZone(1)
    }
    Shortcut {
        sequence: "Shift+Tab"
        enabled: workspace.visible && !workspace.previewEntry && !workspace.emojiOpen
        onActivated: workspace.stepTabZone(-1)
    }
    Shortcut {
        sequence: "Backtab"
        enabled: workspace.visible && !workspace.previewEntry && !workspace.emojiOpen
        onActivated: workspace.stepTabZone(-1)
    }

    // Translucent backdrop scrim across the full monitor (respects coverBars, backdrop, scrimOpacity & max size).
    // Uses a fresh Win32 HWND per open + ACCENT_ENABLE_ACRYLICBLURBEHIND (no conflicting Yasb.Backdrop on the same HWND),
    // so Off is crisp solid/tinted with zero blur and Blur/Acrylic/Mica never turn black across repeated opens.
    Rectangle {
        id: backdropScrim
        anchors.fill: parent
        opacity: workspace.reveal
        scale: Motion.zoom(workspace.reveal)
        transform: Translate { y: -Motion.slide(workspace.reveal) }
        readonly property real rawScrim: (workspace.cfg.scrimOpacity ?? 56) / 100.0
        readonly property real scrimAlpha: workspace.backdropActive ? 0.01 : rawScrim
        color: Skin.isDark ? Qt.rgba(0.05, 0.05, 0.08, scrimAlpha) : Qt.rgba(0.10, 0.09, 0.07, scrimAlpha)

        // Click anywhere outside the inner workspace frame (or empty space when clickOutsideToClose is enabled)
        MouseArea {
            id: scrimClickArea
            objectName: "cp-scrim-click"
            anchors.fill: parent
            onClicked: {
                if (workspace.cfg.clickOutsideToClose) {
                    workspace.closeWorkspace()
                } else {
                    stage.forceActiveFocus()
                    workspace.settingsOpen = false
                    workspace.emojiOpen = false
                }
            }
        }

        // Safe viewport clearing bars (or covering them when coverBars is enabled)
        Item {
            id: safeViewport
            anchors {
                fill: parent
                margins: workspace.cfg.coverBars ? 14 : 12
            }

            // Optional maxWidth / maxHeight bounded workspace frame
            Item {
                id: stage
                objectName: "cp-stage"
                anchors.centerIn: parent
                width: workspace.cfg.maxWidth > 0 ? Math.min(parent.width, workspace.cfg.maxWidth) : parent.width
                height: workspace.cfg.maxHeight > 0 ? Math.min(parent.height, workspace.cfg.maxHeight) : parent.height

                // Click empty canvas space: closes Clipboard+ when clickOutsideToClose is enabled, else unfocuses
                MouseArea {
                    id: emptyStageClick
                    objectName: "cp-empty-click"
                    anchors.fill: parent
                    onClicked: {
                        if (workspace.cfg.clickOutsideToClose) {
                            workspace.closeWorkspace()
                        } else {
                            stage.forceActiveFocus()
                            workspace.settingsOpen = false
                            workspace.emojiOpen = false
                        }
                    }
                }

            // ==================== LEFT SIDEBAR: PINNED ITEMS + TODO ====================
            Rectangle {
                id: sidebar
                anchors { left: parent.left; top: parent.top; bottom: historyDock.top; bottomMargin: 12 }
                width: 284
                radius: 14
                color: Qt.alpha(workspace.kit.paper, (workspace.cfg.panelOpacity ?? 92) / 100.0)
                border.width: 2
                border.color: workspace.kit.ink
                clip: true

                // Absorb clicks on sidebar so they don't trigger clickOutsideToClose
                MouseArea { anchors.fill: parent; onClicked: { stage.forceActiveFocus(); workspace.emojiOpen = false } }

                ColumnLayout {
                    anchors { fill: parent; margins: 12 }
                    spacing: 8

                    // --- PINNED ITEMS HEADER ---
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 26
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            Text {
                                text: "Pinned Items"
                                font: workspace.kit.strongFont
                                color: workspace.kit.text
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Tag {
                                look: workspace.kit
                                fill: workspace.kit.yellow
                                label: ClipboardStore.pinnedCount + " / " + ClipboardStore.maxPinned
                            }
                        }
                    }

                    // --- PINNED ITEMS LIST (compact history-card style + Up/Down/Enter keyboard nav) ---
                    Item {
                        id: pinnedKeyHost
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 80
                        focus: workspace.focusZone === "pinned"
                        Keys.onTabPressed: event => { workspace.stepTabZone(1); event.accepted = true }
                        Keys.onBacktabPressed: event => { workspace.stepTabZone(-1); event.accepted = true }
                        Keys.onUpPressed: event => {
                            if (ClipboardStore.pinnedEntries.length > 0)
                                workspace.pinnedIndex = Math.max(0, workspace.pinnedIndex - 1)
                            event.accepted = true
                        }
                        Keys.onDownPressed: event => {
                            if (ClipboardStore.pinnedEntries.length > 0)
                                workspace.pinnedIndex = Math.min(ClipboardStore.pinnedEntries.length - 1, workspace.pinnedIndex + 1)
                            event.accepted = true
                        }
                        Keys.onEnterPressed: workspace.selectEntry(ClipboardStore.pinnedEntries[workspace.pinnedIndex])
                        Keys.onReturnPressed: event => {
                            const item = ClipboardStore.pinnedEntries[workspace.pinnedIndex]
                            if (item) workspace.selectEntry(item)
                            event.accepted = true
                        }
                        Keys.onDeletePressed: event => {
                            const item = ClipboardStore.pinnedEntries[workspace.pinnedIndex]
                            if (item) ClipboardStore.togglePin(item.uid)
                            event.accepted = true
                        }

                    Flickable {
                        id: pinnedScroll
                        anchors.fill: parent
                        contentWidth: width
                        contentHeight: pinnedCol.implicitHeight + 4
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: BrutScrollBar { look: workspace.kit }
                        SmoothWheel { flickable: pinnedScroll; step: 92 }

                        Column {
                            id: pinnedCol
                            width: parent.width
                            spacing: 6

                            Text {
                                visible: ClipboardStore.pinnedCount === 0
                                width: parent.width
                                topPadding: 18
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                text: "Pin any clipboard item below to keep it handy here."
                                font: workspace.kit.smallFont
                                color: workspace.kit.secondary
                            }

                            Repeater {
                                model: ClipboardStore.pinnedEntries
                                delegate: Rectangle {
                                    id: pinCard
                                    required property var modelData
                                    required property int index
                                    readonly property var meta: ClipboardStore.categoryMeta(modelData.type || "text")
                                    readonly property bool copied: workspace.copiedUid === modelData.uid
                                    readonly property bool kbSelected: workspace.focusZone === "pinned" && workspace.pinnedIndex === index
                                    objectName: "cp-pin-card-" + index
                                    width: pinnedCol.width
                                    height: pinInner.implicitHeight + 14
                                    radius: 9
                                    color: copied ? workspace.kit.green : (pinArea.containsMouse ? workspace.kit.highlight : workspace.kit.face)
                                    border.width: kbSelected ? 3 : 2
                                    border.color: kbSelected ? workspace.kit.accent : workspace.kit.ink

                                    Column {
                                        id: pinInner
                                        x: 8; y: 7
                                        width: parent.width - 16
                                        spacing: 5

                                        // Compact history-like card header (icon + label + Preview & Unpin actions)
                                        Item {
                                            width: parent.width; height: 20
                                            Row {
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 5
                                                Text {
                                                    text: pinCard.meta.icon
                                                    font.family: workspace.kit.iconFont.family; font.pixelSize: 12
                                                    color: pinCard.copied ? workspace.kit.onFill : workspace.kit.text
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                                Text {
                                                    text: pinCard.copied ? "Copied!" : pinCard.meta.label
                                                    font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
                                                    color: pinCard.copied ? workspace.kit.onFill : workspace.kit.text
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }
                                            Row {
                                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                                spacing: 3
                                                AbstractButton {
                                                    width: 20; height: 20
                                                    Accessible.name: "Preview pinned item"
                                                    onClicked: workspace.previewEntry = pinCard.modelData
                                                    background: Rectangle { radius: 4; color: parent.hovered ? workspace.kit.inset : "transparent" }
                                                    contentItem: Text {
                                                        text: "\ue740"; font.family: workspace.kit.iconFont.family; font.pixelSize: 10
                                                        color: pinCard.copied ? workspace.kit.onFill : workspace.kit.secondary
                                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                                    }
                                                }
                                                AbstractButton {
                                                    width: 20; height: 20
                                                    Accessible.name: "Unpin item"
                                                    onClicked: ClipboardStore.togglePin(pinCard.modelData.uid)
                                                    background: Rectangle {
                                                        radius: 4
                                                        color: parent.hovered ? workspace.kit.coral : workspace.kit.yellow
                                                        border.width: 1; border.color: workspace.kit.ink
                                                    }
                                                    contentItem: Text {
                                                        text: "\ue718"; font.family: workspace.kit.iconFont.family; font.pixelSize: 10
                                                        color: workspace.kit.onFill
                                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                                    }
                                                }
                                            }
                                        }

                                        // Subtle hairline divider matching history cards
                                        Rectangle {
                                            width: parent.width; height: 1
                                            color: workspace.kit.ink; opacity: 0.2
                                        }

                                        // Compact clickable body
                                        Item {
                                            width: parent.width
                                            height: pinBodyContent.implicitHeight

                                            MouseArea {
                                                id: pinArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    workspace.focusZone = "pinned"
                                                    workspace.pinnedIndex = pinCard.index
                                                    workspace.selectEntry(pinCard.modelData)
                                                }
                                            }

                                            Column {
                                                id: pinBodyContent
                                                width: parent.width
                                                spacing: 4

                                                // Compact image preview
                                                Rectangle {
                                                    visible: pinCard.modelData.type === "image" && !!pinCard.modelData.imagePath
                                                    width: parent.width; height: 60; radius: 6
                                                    color: workspace.kit.inset
                                                    border.width: 1; border.color: workspace.kit.ink
                                                    clip: true
                                                    Image {
                                                        anchors { fill: parent; margins: 3 }
                                                        source: pinCard.modelData.type === "image" ? workspace.fileUrl(pinCard.modelData.imagePath) : ""
                                                        fillMode: Image.PreserveAspectFit
                                                        asynchronous: true
                                                        cache: false
                                                    }
                                                }

                                                // Compact color swatch
                                                Row {
                                                    visible: pinCard.modelData.type === "color" && !!pinCard.modelData.colorHex
                                                    width: parent.width; spacing: 6
                                                    Rectangle {
                                                        width: 24; height: 22; radius: 5
                                                        color: pinCard.modelData.colorHex || workspace.kit.accent
                                                        border.width: 1.5; border.color: workspace.kit.ink
                                                    }
                                                    Text {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        width: parent.width - 30; elide: Text.ElideRight
                                                        text: pinCard.modelData.text
                                                        font.family: "Cascadia Mono"; font.pixelSize: 11; font.bold: true
                                                        color: pinCard.copied ? workspace.kit.onFill : workspace.kit.text
                                                    }
                                                }

                                                // Compact link domain pill + snippet
                                                Text {
                                                    visible: pinCard.modelData.type === "link"
                                                    width: parent.width; elide: Text.ElideRight
                                                    text: pinCard.modelData.text
                                                    textFormat: Text.PlainText
                                                    font: workspace.kit.smallFont
                                                    color: pinCard.copied ? workspace.kit.onFill : workspace.kit.accent
                                                }

                                                // Compact text / code / files snippet (2 lines max)
                                                Text {
                                                    visible: pinCard.modelData.type !== "image" && pinCard.modelData.type !== "color" && pinCard.modelData.type !== "link"
                                                    width: parent.width
                                                    text: pinCard.modelData.text
                                                    textFormat: Text.PlainText
                                                    wrapMode: Text.WrapAnywhere
                                                    maximumLineCount: 2
                                                    elide: Text.ElideRight
                                                    font.family: pinCard.modelData.type === "code" ? "Cascadia Mono" : "Segoe UI"
                                                    font.pixelSize: 11
                                                    color: pinCard.copied ? workspace.kit.onFill : workspace.kit.text
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    } // end pinnedKeyHost

                    // Divider
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 2
                        color: workspace.kit.ink
                    }

                    // --- TODO SECTION (synced with TasksStore) ---
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 26
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            Text {
                                text: "ToDo"
                                font: workspace.kit.strongFont
                                color: workspace.kit.text
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Tag {
                                look: workspace.kit
                                fill: workspace.kit.teal
                                label: TasksStore.doneCount + " / " + TasksStore.count
                            }
                        }
                        Raised {
                            visible: TasksStore.doneCount > 0
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            look: workspace.kit; height: 22
                            label: "Clear done"
                            fill: workspace.kit.paper
                            onClicked: TasksStore.clearDone()
                        }
                    }

                    Row {
                        Layout.fillWidth: true
                        spacing: 6
                        BrutField {
                            id: todoInput
                            objectName: "cp-todo-input"
                            width: parent.width - 42
                            height: 30
                            look: workspace.kit
                            placeholderText: "Add to-do…"
                            onActiveFocusChanged: if (activeFocus) workspace.focusZone = "todo"
                            Keys.onTabPressed: event => { workspace.stepTabZone(1); event.accepted = true }
                            Keys.onBacktabPressed: event => { workspace.stepTabZone(-1); event.accepted = true }
                            onAccepted: {
                                if (text.trim()) {
                                    TasksStore.add(text.trim(), 0, "")
                                    text = ""
                                }
                            }
                        }
                        Raised {
                            objectName: "cp-todo-add"
                            look: workspace.kit; width: 36; height: 30
                            label: "+"
                            fill: workspace.kit.green
                            onClicked: {
                                if (todoInput.text.trim()) {
                                    TasksStore.add(todoInput.text.trim(), 0, "")
                                    todoInput.text = ""
                                }
                            }
                        }
                    }

                    Flickable {
                        id: todoScroll
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 44
                        Layout.preferredHeight: Math.min(168, Math.max(76, todoCol.implicitHeight + 8))
                        Layout.maximumHeight: Math.min(168, Math.max(76, todoCol.implicitHeight + 8))
                        contentWidth: width
                        contentHeight: todoCol.implicitHeight + 4
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: BrutScrollBar { look: workspace.kit }
                        SmoothWheel { flickable: todoScroll; step: 86 }

                        Column {
                            id: todoCol
                            width: parent.width
                            spacing: 6

                            Text {
                                visible: TasksStore.count === 0
                                width: parent.width
                                topPadding: 14
                                horizontalAlignment: Text.AlignHCenter
                                text: "No tasks yet."
                                font: workspace.kit.smallFont
                                color: workspace.kit.secondary
                            }

                            Repeater {
                                model: TasksStore.tasks
                                delegate: Rectangle {
                                    id: tRow
                                    required property var modelData
                                    width: todoCol.width
                                    height: Math.max(34, tText.implicitHeight + 14)
                                    radius: 8
                                    color: modelData.done ? workspace.kit.inset : workspace.kit.face
                                    border.width: 2; border.color: workspace.kit.ink

                                    Row {
                                        x: 8; anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - 38
                                        spacing: 8

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 16; height: 16; radius: 8
                                            color: tRow.modelData.done ? workspace.kit.green : workspace.kit.paper
                                            border.width: 2; border.color: workspace.kit.ink
                                            Text {
                                                visible: !!tRow.modelData.done
                                                anchors.centerIn: parent
                                                text: "✓"; font.pixelSize: 10; font.bold: true
                                                color: workspace.kit.onFill
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: TasksStore.toggleDone(tRow.modelData.uid)
                                            }
                                        }

                                        Text {
                                            id: tText
                                            width: parent.width - 24
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: tRow.modelData.text
                                            textFormat: Text.PlainText
                                            wrapMode: Text.WordWrap
                                            font.family: workspace.kit.smallFont.family
                                            font.pixelSize: workspace.kit.smallFont.pixelSize
                                            font.weight: workspace.kit.smallFont.weight
                                            font.strikeout: !!tRow.modelData.done
                                            color: tRow.modelData.done ? workspace.kit.secondary : workspace.kit.text
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: TasksStore.toggleDone(tRow.modelData.uid)
                                            }
                                        }
                                    }

                                    Text {
                                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                        text: "×"; font.bold: true; font.pixelSize: 14
                                        color: workspace.kit.secondary
                                        MouseArea {
                                            anchors.fill: parent; anchors.margins: -4
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: TasksStore.remove(tRow.modelData.uid)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ==================== CENTER FREEFORM STICKY NOTES CANVAS ====================
            Item {
                id: canvas
                anchors {
                    left: sidebar.right; leftMargin: 14
                    right: parent.right
                    top: parent.top
                    bottom: historyDock.top; bottomMargin: 12
                }
                clip: true

                Item {
                    id: notesKeyHost
                    focus: workspace.focusZone === "notes"
                    Keys.onTabPressed: event => { workspace.stepTabZone(1); event.accepted = true }
                    Keys.onBacktabPressed: event => { workspace.stepTabZone(-1); event.accepted = true }
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_N) {
                            NotesStore.addCanvasNote("Note", "", workspace.noteTones[NotesStore.notes.length % workspace.noteTones.length], 40, 64)
                            event.accepted = true
                        }
                    }
                }

                Rectangle {
                    visible: workspace.focusZone === "notes"
                    anchors.fill: parent
                    radius: 14
                    color: "transparent"
                    border.width: 2
                    border.color: workspace.kit.accent
                    opacity: 0.75
                    z: 499
                }

                // Top-left sticky-note controls (+ Add, counter, Auto-arrange)
                Row {
                    id: canvasControls
                    x: 4; y: 4; z: 500
                    spacing: 8

                    Raised {
                        objectName: "cp-add-note"
                        look: workspace.kit
                        width: 38; height: 34
                        label: "+"
                        fill: workspace.kit.accent
                        Accessible.name: "Add sticky note"
                        onClicked: NotesStore.addCanvasNote("Note", "", workspace.noteTones[NotesStore.count % workspace.noteTones.length], -1, -1)
                    }

                    Rectangle {
                        height: 34
                        width: noteCounterRow.implicitWidth + 20
                        radius: 9
                        color: workspace.kit.paper
                        border.width: 2; border.color: workspace.kit.ink
                        Row {
                            id: noteCounterRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: "\ue70b"
                                font.family: workspace.kit.iconFont.family; font.pixelSize: 13
                                color: workspace.kit.text
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: NotesStore.count + " / " + NotesStore.maxNotes
                                font: workspace.kit.strongFont
                                color: workspace.kit.text
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    Raised {
                        objectName: "cp-arrange-notes"
                        visible: NotesStore.count > 1
                        look: workspace.kit; height: 34
                        label: "Arrange"
                        fill: workspace.kit.paper
                        onClicked: NotesStore.autoArrange(canvas.width, canvas.height)
                    }
                }

                // Top-right Close button
                Raised {
                    objectName: "cp-close"
                    anchors { right: parent.right; top: parent.top; margins: 4 }
                    z: 500
                    look: workspace.kit
                    width: 36; height: 34
                    glyph: "\ue8bb"; glyphSize: 12
                    fill: workspace.kit.coral
                    Accessible.name: "Close Clipboard+ workspace"
                    onClicked: workspace.closeWorkspace()
                }

                // Empty hint when no sticky notes exist
                Rectangle {
                    visible: NotesStore.count === 0
                    anchors.centerIn: parent
                    width: 310; height: 92; radius: 12
                    color: Qt.alpha(workspace.kit.paper, 0.85)
                    border.width: 2; border.color: workspace.kit.ink
                    Column {
                        anchors.centerIn: parent; spacing: 6
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Sticky Notes Canvas"
                            font: workspace.kit.strongFont; color: workspace.kit.text
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Click + in the top-left to drop a draggable note here."
                            font: workspace.kit.smallFont; color: workspace.kit.secondary
                        }
                    }
                }

                // A new array is published on every save. Keep editors keyed by
                // note ID so edits and recency sorting never recreate a TextArea.
                ListModel {
                    id: canvasNotes
                    function sync() {
                        const ids = NotesStore.notes.map(note => note.uid)
                        for (let i = count - 1; i >= 0; --i)
                            if (!ids.includes(get(i).noteId)) remove(i)
                        const existing = new Set()
                        for (let i = 0; i < count; ++i) existing.add(get(i).noteId)
                        for (let i = ids.length - 1; i >= 0; --i)
                            if (!existing.has(ids[i])) insert(0, {noteId: ids[i]})
                    }
                    Component.onCompleted: sync()
                }
                Connections {
                    target: NotesStore
                    function onNotesChanged() { canvasNotes.sync() }
                }
                Repeater {
                    id: stickyNotes
                    model: canvasNotes
                    delegate: Item {
                        id: sticky
                        required property string noteId
                        readonly property var modelData: NotesStore.find(noteId) ?? {}
                        required property int index
                        property bool editingTitle: false
                        readonly property color headTone: Model.resolvedColor(Skin.current, modelData.tone, "yellow")
                        readonly property color bodyTone: Skin.isDark
                            ? Qt.tint(workspace.kit.face, Qt.alpha(headTone, 0.16))
                            : Qt.tint("#FFFDF7", Qt.alpha(headTone, 0.24))

                        objectName: "cp-note-" + index
                        x: Math.max(4, Math.min(modelData.x ?? 36, Math.max(4, canvas.width - width - 4)))
                        y: Math.max(48, Math.min(modelData.y ?? 64, Math.max(48, canvas.height - height - 4)))
                        width: Math.max(220, Math.min(640, modelData.width ?? 300))
                        height: Math.max(150, Math.min(520, modelData.height ?? 220))
                        z: 10 + Math.max(0, NotesStore.count - index)

                        function bringToFront() {
                            workspace.topZ += 1
                            sticky.z = workspace.topZ
                        }

                        function flushText() {
                            saveDebounce.stop()
                            if (modelData.uid && noteBody.text !== modelData.text)
                                NotesStore.updateNote(noteId, {text: noteBody.text})
                        }

                        // Neo-brutalist hard shadow
                        Rectangle {
                            x: 5; y: 5
                            width: parent.width; height: parent.height
                            radius: 12
                            color: workspace.kit.ink
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: sticky.bodyTone
                            border.width: 2; border.color: workspace.kit.ink
                            clip: true

                            // Absorb clicks on the sticky note body so they never close the overlay
                            MouseArea { anchors.fill: parent; onPressed: mouse => { sticky.bringToFront(); mouse.accepted = false } }

                            // Colored draggable header strip: ENTIRE left/center strip drags; double-click renames inline!
                            Rectangle {
                                id: noteHeader
                                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 2; rightMargin: 2; topMargin: 2 }
                                height: 36
                                topLeftRadius: 10
                                topRightRadius: 10
                                color: sticky.headTone
                                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 2; color: workspace.kit.ink }

                                // Non-interactive title display (visible while not renaming; never steals drag presses!)
                                Row {
                                    visible: !sticky.editingTitle
                                    x: 10; anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(40, noteActions.x - 18)
                                    spacing: 6
                                    Text {
                                        text: "\ue700"
                                        font.family: workspace.kit.iconFont.family; font.pixelSize: 12
                                        color: workspace.kit.onFill; opacity: 0.72
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        width: Math.max(20, parent.width - 20)
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: sticky.modelData.title || "Note"
                                        elide: Text.ElideRight
                                        font.family: "Segoe UI"; font.pixelSize: 13; font.weight: Font.Bold
                                        color: workspace.kit.onFill
                                    }
                                }

                                // Full-width drag handle across the ENTIRE header left of the action icons
                                MouseArea {
                                    id: dragHandle
                                    objectName: "cp-note-drag-" + sticky.index
                                    visible: !sticky.editingTitle
                                    anchors { left: parent.left; right: noteActions.left; top: parent.top; bottom: parent.bottom }
                                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                    hoverEnabled: true
                                    preventStealing: true
                                    ToolTip.visible: containsMouse && !pressed
                                    ToolTip.text: "Drag anywhere on header to move · Double-click to rename"
                                    ToolTip.delay: 650
                                    property real sx: 0
                                    property real sy: 0
                                    property real ox: 0
                                    property real oy: 0
                                    property bool moved: false
                                    onPressed: mouse => {
                                        sticky.bringToFront()
                                        const pt = mapToItem(canvas, mouse.x, mouse.y)
                                        sx = pt.x; sy = pt.y
                                        ox = sticky.x; oy = sticky.y
                                        moved = false
                                    }
                                    onPositionChanged: mouse => {
                                        if (!pressed) return
                                        const pt = mapToItem(canvas, mouse.x, mouse.y)
                                        if (Math.abs(pt.x - sx) > 2 || Math.abs(pt.y - sy) > 2) moved = true
                                        sticky.x = Math.max(4, Math.min(canvas.width - sticky.width - 4, ox + (pt.x - sx)))
                                        sticky.y = Math.max(48, Math.min(canvas.height - sticky.height - 4, oy + (pt.y - sy)))
                                    }
                                    onReleased: {
                                        if (moved)
                                            NotesStore.updateNote(sticky.modelData.uid, { x: Math.round(sticky.x), y: Math.round(sticky.y) })
                                    }
                                    onDoubleClicked: {
                                        sticky.editingTitle = true
                                        noteTitleInput.text = sticky.modelData.title || "Note"
                                        noteTitleInput.forceActiveFocus()
                                        noteTitleInput.selectAll()
                                    }
                                }

                                // Inline title editor (only active after double-clicking the header)
                                Rectangle {
                                    visible: sticky.editingTitle
                                    x: 8; anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(60, noteActions.x - 16); height: 26; radius: 6
                                    color: workspace.kit.paper
                                    border.width: 2; border.color: workspace.kit.ink
                                    TextInput {
                                        id: noteTitleInput
                                        anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                                        verticalAlignment: TextInput.AlignVCenter
                                        text: sticky.modelData.title || "Note"
                                        font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Bold
                                        color: workspace.kit.text
                                        selectByMouse: true
                                        clip: true
                                        onActiveFocusChanged: {
                                            if (activeFocus) sticky.bringToFront()
                                            else if (sticky.editingTitle) {
                                                NotesStore.updateNote(sticky.modelData.uid, { title: text.trim() || "Note" })
                                                sticky.editingTitle = false
                                            }
                                        }
                                        Keys.onEscapePressed: {
                                            text = sticky.modelData.title || "Note"
                                            sticky.editingTitle = false
                                        }
                                        onAccepted: {
                                            NotesStore.updateNote(sticky.modelData.uid, { title: text.trim() || "Note" })
                                            sticky.editingTitle = false
                                        }
                                    }
                                }

                                Row {
                                    id: noteActions
                                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                    spacing: 6

                                    // Cycle note color
                                    AbstractButton {
                                        width: 24; height: 24; padding: 0
                                        Accessible.name: "Change note color"
                                        onClicked: NotesStore.updateNote(sticky.modelData.uid, { tone: workspace.cycleTone(sticky.modelData.tone) })
                                        background: Rectangle { radius: 6; color: parent.hovered ? Qt.rgba(0,0,0,0.16) : "transparent" }
                                        contentItem: Text {
                                            text: "\ue790"; font.family: workspace.kit.iconFont.family; font.pixelSize: 13
                                            color: workspace.kit.onFill; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                        }
                                    }

                                    // Copy note text
                                    AbstractButton {
                                        width: 24; height: 24; padding: 0
                                        Accessible.name: "Copy note text"
                                        onClicked: workspace.copyRawText(sticky.modelData.text)
                                        background: Rectangle { radius: 6; color: parent.hovered ? Qt.rgba(0,0,0,0.16) : "transparent" }
                                        contentItem: Text {
                                            text: "\ue8c8"; font.family: workspace.kit.iconFont.family; font.pixelSize: 13
                                            color: workspace.kit.onFill; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                        }
                                    }

                                    // Delete note
                                    AbstractButton {
                                        width: 24; height: 24; padding: 0
                                        Accessible.name: "Delete note"
                                        onClicked: NotesStore.remove(sticky.modelData.uid)
                                        background: Rectangle { radius: 6; color: parent.hovered ? Qt.rgba(0,0,0,0.18) : "transparent" }
                                        contentItem: Text {
                                            text: "\ue74d"; font.family: workspace.kit.iconFont.family; font.pixelSize: 13
                                            color: workspace.kit.onFill; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                        }
                                    }
                                }
                            }

                            // Editable body
                            Flickable {
                                id: noteBodyScroll
                                anchors { top: noteHeader.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
                                contentWidth: width
                                contentHeight: Math.max(height, noteBody.implicitHeight + 8)
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                ScrollBar.vertical: BrutScrollBar { look: workspace.kit }
                                SmoothWheel { flickable: noteBodyScroll; step: 78 }

                                TextArea {
                                    id: noteBody
                                    objectName: "cp-note-body-" + sticky.index
                                    width: parent.width
                                    height: Math.max(parent.height, implicitHeight)
                                    readonly property string savedText: sticky.modelData.text ?? ""
                                    text: savedText
                                    wrapMode: TextArea.Wrap
                                    selectByMouse: true
                                    font.family: "Cascadia Mono"
                                    font.pixelSize: 12
                                    color: workspace.kit.text
                                    placeholderText: "Type note or snippet…"
                                    placeholderTextColor: workspace.kit.secondary
                                    background: null
                                    onActiveFocusChanged: if (activeFocus) sticky.bringToFront()
                                    onTextChanged: {
                                        if (text !== sticky.modelData.text)
                                            saveDebounce.restart()
                                    }
                                    Timer {
                                        id: saveDebounce
                                        interval: 350
                                        onTriggered: sticky.flushText()
                                    }
                                }
                            }

                            // Bottom-right corner resize grip
                            Rectangle {
                                anchors { right: parent.right; bottom: parent.bottom; margins: 6 }
                                width: 16; height: 16; radius: 4
                                color: Qt.alpha(sticky.headTone, 0.85)
                                border.width: 1.5; border.color: workspace.kit.ink
                                Text {
                                    anchors.centerIn: parent
                                    text: "↘"; font.pixelSize: 10; font.bold: true
                                    color: workspace.kit.onFill
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.SizeFDiagCursor
                                    property real sx: 0; property real sy: 0
                                    property real ow: 0; property real oh: 0
                                    onPressed: mouse => {
                                        sticky.bringToFront()
                                        const pt = mapToItem(canvas, mouse.x, mouse.y)
                                        sx = pt.x; sy = pt.y
                                        ow = sticky.width; oh = sticky.height
                                    }
                                    onPositionChanged: mouse => {
                                        if (!pressed) return
                                        const pt = mapToItem(canvas, mouse.x, mouse.y)
                                        sticky.width = Math.max(220, Math.min(640, ow + (pt.x - sx)))
                                        sticky.height = Math.max(150, Math.min(520, oh + (pt.y - sy)))
                                    }
                                    onReleased: {
                                        NotesStore.updateNote(sticky.modelData.uid, {
                                            width: Math.round(sticky.width),
                                            height: Math.round(sticky.height)
                                        })
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ==================== FLOATING EMOJI CHOOSER POPOVER (Item 1) ====================
            Rectangle {
                id: emojiChooser
                objectName: "cp-emoji-chooser"
                visible: workspace.emojiOpen
                anchors { right: parent.right; bottom: historyDock.top; bottomMargin: 12 }
                z: 700
                width: Math.min(390, parent.width - 24)
                height: Math.min(340, Math.max(220, parent.height - historyDock.height - 64))
                radius: 14
                color: Qt.alpha(workspace.kit.paper, Math.max(0.95, (workspace.cfg.panelOpacity ?? 92) / 100.0))
                border.width: 2
                border.color: workspace.kit.ink

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors { fill: parent; margins: 12 }
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: "Emoji Chooser"
                            font: workspace.kit.strongFont
                            color: workspace.kit.text
                        }
                        Tag {
                            visible: workspace.copiedEmoji !== ""
                            look: workspace.kit
                            fill: workspace.kit.green
                            label: "Copied " + workspace.copiedEmoji
                        }
                        Item { Layout.fillWidth: true }
                        Raised {
                            look: workspace.kit; width: 26; height: 24
                            label: "×"; fill: workspace.kit.coral
                            onClicked: workspace.emojiOpen = false
                        }
                    }

                    BrutField {
                        id: emojiSearchField
                        objectName: "cp-emoji-search"
                        Layout.fillWidth: true
                        height: 30
                        look: workspace.kit
                        placeholderText: "Search emojis (smile, fire, code, heart, check)…"
                        text: workspace.emojiQuery
                        onTextEdited: workspace.emojiQuery = text
                    }

                    // Group switcher row
                    Row {
                        Layout.fillWidth: true
                        spacing: 4
                        Raised {
                            look: workspace.kit; height: 26
                            label: "Recent"
                            fill: workspace.emojiQuery === "" && workspace.emojiGroup === "recent" ? workspace.kit.yellow : workspace.kit.face
                            onClicked: { workspace.emojiQuery = ""; workspace.emojiGroup = "recent" }
                        }
                        Repeater {
                            model: ClipboardStore.emojiGroups
                            delegate: AbstractButton {
                                id: grpBtn
                                required property var modelData
                                readonly property bool active: workspace.emojiQuery === "" && workspace.emojiGroup === modelData.id
                                width: 34; height: 28
                                Accessible.name: modelData.label
                                ToolTip.visible: hovered; ToolTip.text: modelData.label; ToolTip.delay: 200
                                onClicked: { workspace.emojiQuery = ""; workspace.emojiGroup = modelData.id }
                                background: Rectangle {
                                    radius: 7
                                    color: grpBtn.active ? workspace.kit.yellow : grpBtn.hovered ? workspace.kit.highlight : workspace.kit.face
                                    border.width: 2; border.color: workspace.kit.ink
                                }
                                contentItem: Text {
                                    text: grpBtn.modelData.icon
                                    font.family: "Segoe UI Emoji"
                                    font.pixelSize: 15
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }
                    }

                    Flickable {
                        id: emojiScroll
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: emojiGrid.implicitHeight + 6
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: BrutScrollBar { look: workspace.kit }
                        SmoothWheel { flickable: emojiScroll; step: 84 }

                        Grid {
                            id: emojiGrid
                            width: parent.width - 10
                            columns: Math.max(6, Math.floor((parent.width - 10) / 42))
                            spacing: 4
                            Repeater {
                                model: workspace.filteredEmojis
                                delegate: AbstractButton {
                                    id: emBtn
                                    required property string modelData
                                    width: 38; height: 38; padding: 0
                                    Accessible.name: "Copy emoji " + modelData
                                    onClicked: workspace.pickEmoji(modelData)
                                    background: Rectangle {
                                        radius: 8
                                        color: workspace.copiedEmoji === emBtn.modelData ? workspace.kit.green
                                            : (emBtn.hovered ? workspace.kit.yellow : workspace.kit.face)
                                        border.width: emBtn.hovered || workspace.copiedEmoji === emBtn.modelData ? 2 : 1
                                        border.color: workspace.kit.ink
                                    }
                                    contentItem: Text {
                                        text: emBtn.modelData
                                        font.family: "Segoe UI Emoji"
                                        font.pixelSize: 20
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }
                            }
                        }

                        Text {
                            visible: workspace.filteredEmojis.length === 0
                            anchors.centerIn: parent
                            text: "No matching emojis."
                            font: workspace.kit.smallFont
                            color: workspace.kit.secondary
                        }
                    }
                }
            }

            // ==================== BOTTOM DOCK: CATEGORIZED CLIPBOARD HISTORY ====================
            Rectangle {
                id: historyDock
                readonly property bool compactDockHeader: width < 980
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: (compactDockHeader ? 292 : 246) + (workspace.settingsOpen ? 52 : 0)
                radius: 14
                color: Qt.alpha(workspace.kit.paper, (workspace.cfg.panelOpacity ?? 92) / 100.0)
                border.width: 2
                border.color: workspace.kit.ink

                // Absorb clicks inside historyDock so clickOutsideToClose doesn't fire
                MouseArea { anchors.fill: parent }

                // Single category filter button row (reparented between inlineCatHost and compactCatHost)
                Row {
                    id: catRow
                    parent: historyDock.compactDockHeader ? compactCatHost : inlineCatHost
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    spacing: 6

                    Repeater {
                        model: ClipboardStore.categories
                        delegate: Item {
                            id: catWrap
                            required property var modelData
                            readonly property int catCount: workspace.unpinnedCounts[modelData.id] ?? 0
                            readonly property bool active: workspace.category === modelData.id
                            width: 34; height: 36

                            AbstractButton {
                                objectName: "cp-cat-" + catWrap.modelData.id
                                anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                                width: 32; height: 30; padding: 0
                                Accessible.name: catWrap.modelData.label + " (" + catWrap.catCount + ")"
                                ToolTip.visible: hovered
                                ToolTip.text: catWrap.modelData.label + " (" + catWrap.catCount + ")"
                                ToolTip.delay: 250
                                onClicked: workspace.category = catWrap.modelData.id
                                background: Rectangle {
                                    radius: 8
                                    color: catWrap.active ? workspace.kit.accent : parent.hovered ? workspace.kit.highlight : workspace.kit.face
                                    border.width: 2; border.color: workspace.kit.ink
                                }
                                contentItem: Text {
                                    text: catWrap.modelData.icon
                                    font.family: workspace.kit.iconFont.family; font.pixelSize: 14
                                    color: catWrap.active ? workspace.kit.onFill : workspace.kit.text
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                }
                            }

                            // Tiny superscript count badge
                            Rectangle {
                                visible: catWrap.catCount > 0
                                anchors { right: parent.right; top: parent.top; rightMargin: -2; topMargin: -2 }
                                height: 15
                                width: Math.max(15, badgeTxt.implicitWidth + 6)
                                radius: 7
                                color: catWrap.active ? workspace.kit.yellow : workspace.kit.inset
                                border.width: 1.5; border.color: workspace.kit.ink
                                Text {
                                    id: badgeTxt
                                    anchors.centerIn: parent
                                    text: ClipboardStore.formatBadgeCount(catWrap.catCount)
                                    font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                                    color: catWrap.active ? workspace.kit.onFill : workspace.kit.text
                                }
                            }
                        }
                    }
                }

                Column {
                    anchors { fill: parent; margins: 14 }
                    spacing: 10

                    // --- HISTORY TOOLBAR ROW 1 (responsive: single row on wide monitors, clean 2-row on narrow displays) ---
                    RowLayout {
                        width: parent.width
                        height: 36
                        spacing: 10

                        // Left: Title
                        Row {
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 10
                            Text {
                                text: "Clipboard History"
                                font: workspace.kit.titleFont
                                color: workspace.kit.text
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Item { Layout.fillWidth: !historyDock.compactDockHeader; Layout.preferredWidth: 0 }

                        // Center: Settings gear + flexible Search input
                        Raised {
                            objectName: "cp-settings-btn"
                            Layout.alignment: Qt.AlignVCenter
                            look: workspace.kit; width: 34; height: 32
                            glyph: "\ue713"
                            fill: workspace.settingsOpen ? workspace.kit.yellow : workspace.kit.face
                            Accessible.name: "Clipboard+ quick settings"
                            onClicked: workspace.settingsOpen = !workspace.settingsOpen
                        }

                        BrutField {
                            id: searchField
                            objectName: "cp-search"
                            Layout.alignment: Qt.AlignVCenter
                            Layout.fillWidth: true
                            Layout.minimumWidth: 110
                            Layout.maximumWidth: historyDock.compactDockHeader ? 420 : 280
                            height: 32
                            look: workspace.kit
                            placeholderText: "Search ..."
                            text: workspace.query
                            onActiveFocusChanged: if (activeFocus) workspace.focusZone = "search"
                            Keys.onTabPressed: event => { workspace.stepTabZone(1); event.accepted = true }
                            Keys.onBacktabPressed: event => { workspace.stepTabZone(-1); event.accepted = true }
                            onTextEdited: { workspace.query = text; workspace.historyIndex = 0 }
                            onAccepted: workspace.selectEntry(workspace.filteredEntries[workspace.historyIndex])
                        }

                        Tag {
                            objectName: "cp-tab-zone-pill"
                            visible: workspace.focusZoneLabel !== "" && !historyDock.compactDockHeader
                            Layout.alignment: Qt.AlignVCenter
                            look: workspace.kit
                            fill: workspace.kit.inset
                            label: "Tab: " + workspace.focusZoneLabel
                        }

                        Item { Layout.fillWidth: !historyDock.compactDockHeader; Layout.preferredWidth: 0 }

                        // Inline category icons host (wide displays)
                        Item {
                            id: inlineCatHost
                            visible: !historyDock.compactDockHeader
                            Layout.alignment: Qt.AlignVCenter
                            Layout.preferredWidth: catRow.implicitWidth
                            Layout.preferredHeight: 36
                        }

                        // Dedicated Emoji Chooser toggle button (NOT a clipboard category!)
                        Raised {
                            objectName: "cp-emoji-chooser-btn"
                            Layout.alignment: Qt.AlignVCenter
                            look: workspace.kit; height: 32
                            glyph: "\ue76e"
                            label: "Emoji"
                            fill: workspace.emojiOpen ? workspace.kit.yellow : workspace.kit.face
                            ToolTip.visible: hovered
                            ToolTip.text: "Open Emoji Chooser (click any emoji to copy)"
                            ToolTip.delay: 250
                            onClicked: workspace.emojiOpen = !workspace.emojiOpen
                        }

                        Raised {
                            objectName: "cp-clear-all"
                            Layout.alignment: Qt.AlignVCenter
                            look: workspace.kit; height: 32
                            glyph: "\ue74d"
                            label: workspace.confirmClear ? "Confirm?" : "Clear All"
                            fill: workspace.confirmClear ? workspace.kit.danger : workspace.kit.accent
                            enabled: ClipboardStore.entries.some(e => !e.pinned)
                            onClicked: {
                                if (!workspace.confirmClear) {
                                    workspace.confirmClear = true
                                    clearReset.restart()
                                } else {
                                    workspace.confirmClear = false
                                    clearReset.stop()
                                    ClipboardStore.clearUnpinned()
                                }
                            }
                        }
                    }

                    // --- HISTORY TOOLBAR ROW 2 (compact displays only: category icons without crowding Search) ---
                    Item {
                        id: compactCatHost
                        visible: historyDock.compactDockHeader
                        width: parent.width
                        height: 36
                    }

                    // --- INLINE QUICK SETTINGS STRIP (toggled by gear icon) ---
                    Rectangle {
                        visible: workspace.settingsOpen
                        width: parent.width; height: 42; radius: 10
                        color: workspace.kit.inset
                        border.width: 2; border.color: workspace.kit.ink

                        Row {
                            x: 12; anchors.verticalCenter: parent.verticalCenter
                            spacing: 14

                            Row {
                                spacing: 6
                                anchors.verticalCenter: parent.verticalCenter
                                BrutSwitch {
                                    look: workspace.kit
                                    checked: ClipboardStore.autoCapture
                                    onClicked: ClipboardStore.autoCapture = !checked
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Auto-capture Windows clipboard (text, images, files)"
                                    font: workspace.kit.smallFont; color: workspace.kit.text
                                }
                            }

                            Row {
                                spacing: 6
                                anchors.verticalCenter: parent.verticalCenter
                                Text { text: "Limit:"; font: workspace.kit.smallFont; color: workspace.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                                Repeater {
                                    model: [25, 50, 100, 200]
                                    delegate: Raised {
                                        required property int modelData
                                        look: workspace.kit; height: 26
                                        label: String(modelData)
                                        fill: ClipboardStore.maxItems === modelData ? workspace.kit.yellow : workspace.kit.paper
                                        onClicked: ClipboardStore.maxItems = modelData
                                    }
                                }
                            }

                            Raised {
                                anchors.verticalCenter: parent.verticalCenter
                                look: workspace.kit; height: 26
                                label: "Capture now"
                                fill: workspace.kit.green
                                onClicked: { ClipboardStore.lastSeq = -1; ClipboardStore.pollWindowsClipboard() }
                            }

                            Raised {
                                objectName: "cp-open-settings"
                                anchors.verticalCenter: parent.verticalCenter
                                look: workspace.kit; height: 26
                                glyph: "\ue713"
                                label: "All settings…"
                                fill: workspace.kit.yellow
                                onClicked: { workspace.closeWorkspace(); Shell.openSettingsPage(10) }
                            }
                        }
                    }

                    // --- HORIZONTAL SCROLLABLE CLIPBOARD CARDS ---
                    Item {
                        id: historyKeyHost
                        objectName: "cp-history-keys"
                        width: parent.width
                        height: 168
                        focus: workspace.focusZone === "history"
                        Keys.onTabPressed: event => { workspace.stepTabZone(1); event.accepted = true }
                        Keys.onBacktabPressed: event => { workspace.stepTabZone(-1); event.accepted = true }
                        Keys.onLeftPressed: event => {
                            if (workspace.filteredEntries.length > 0) {
                                workspace.historyIndex = Math.max(0, workspace.historyIndex - 1)
                                cardStrip.positionViewAtIndex(workspace.historyIndex, ListView.Contain)
                            }
                            event.accepted = true
                        }
                        Keys.onRightPressed: event => {
                            if (workspace.filteredEntries.length > 0) {
                                workspace.historyIndex = Math.min(workspace.filteredEntries.length - 1, workspace.historyIndex + 1)
                                cardStrip.positionViewAtIndex(workspace.historyIndex, ListView.Contain)
                            }
                            event.accepted = true
                        }
                        Keys.onEnterPressed: workspace.selectEntry(workspace.filteredEntries[workspace.historyIndex])
                        Keys.onReturnPressed: event => {
                            const item = workspace.filteredEntries[workspace.historyIndex]
                            if (item) workspace.selectEntry(item)
                            event.accepted = true
                        }
                        Keys.onDeletePressed: event => {
                            const item = workspace.filteredEntries[workspace.historyIndex]
                            if (item) ClipboardStore.remove(item.uid)
                            event.accepted = true
                        }
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_P) {
                                const item = workspace.filteredEntries[workspace.historyIndex]
                                if (item) ClipboardStore.togglePin(item.uid)
                                event.accepted = true
                            }
                        }

                        Text {
                            visible: workspace.filteredEntries.length === 0
                            anchors.centerIn: parent
                            text: ClipboardStore.count === 0
                                ? "Copy text, images, colors, links, code or files — they appear here automatically."
                                : "No clipboard items in this category match your search."
                            font: workspace.kit.strongFont
                            color: workspace.kit.secondary
                        }

                        ListView {
                            id: cardStrip
                            anchors.fill: parent
                            orientation: ListView.Horizontal
                            spacing: 12
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: workspace.filteredEntries
                            ScrollBar.horizontal: BrutScrollBar { orientation: Qt.Horizontal; look: workspace.kit }

                            // Smooth mouse-wheel horizontal scrolling over the history dock
                            WheelHandler {
                                id: stripWheel
                                readonly property NumberAnimation glide: NumberAnimation {
                                    target: cardStrip
                                    property: "contentX"
                                    duration: Motion.ms(140)
                                    easing.type: Easing.OutCubic
                                }
                                onWheel: event => {
                                    const maxX = Math.max(0, cardStrip.contentWidth - cardStrip.width)
                                    if (maxX <= 0) return
                                    const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
                                    const raw = (delta / 120.0) * 260
                                    const base = glide.running ? glide.to : cardStrip.contentX
                                    const next = Math.max(0, Math.min(maxX, base - raw))
                                    if (Motion.speed === 0) {
                                        cardStrip.contentX = next
                                    } else {
                                        glide.stop()
                                        glide.from = cardStrip.contentX
                                        glide.to = next
                                        glide.start()
                                    }
                                    event.accepted = true
                                }
                            }

                            delegate: Rectangle {
                                id: hCard
                                required property var modelData
                                required property int index
                                readonly property var meta: ClipboardStore.categoryMeta(modelData.type || "text")
                                readonly property bool copied: workspace.copiedUid === modelData.uid
                                readonly property bool kbSelected: workspace.focusZone === "history" && workspace.historyIndex === index
                                objectName: "cp-card-" + index
                                width: 228
                                height: 156
                                radius: 11
                                color: copied ? workspace.kit.green
                                    : (cardArea.containsMouse ? workspace.kit.highlight : workspace.kit.face)
                                border.width: kbSelected ? 3 : 2
                                border.color: kbSelected ? workspace.kit.accent : workspace.kit.ink

                                // Card header bar
                                Item {
                                    id: cHead
                                    x: 10; y: 8
                                    width: parent.width - 20; height: 24

                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 6
                                        Text {
                                            text: hCard.meta.icon
                                            font.family: workspace.kit.iconFont.family; font.pixelSize: 13
                                            color: hCard.copied ? workspace.kit.onFill : workspace.kit.text
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Text {
                                            text: hCard.copied ? "Copied!" : hCard.meta.label
                                            font: workspace.kit.strongFont
                                            color: hCard.copied ? workspace.kit.onFill : workspace.kit.text
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    Row {
                                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                        spacing: 4

                                        AbstractButton {
                                            width: 22; height: 22; padding: 0
                                            Accessible.name: "Preview item"
                                            onClicked: workspace.previewEntry = hCard.modelData
                                            background: Rectangle { radius: 5; color: parent.hovered ? workspace.kit.inset : "transparent" }
                                            contentItem: Text {
                                                text: "\ue740"; font.family: workspace.kit.iconFont.family; font.pixelSize: 11
                                                color: hCard.copied ? workspace.kit.onFill : workspace.kit.secondary
                                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                            }
                                        }

                                        AbstractButton {
                                            width: 22; height: 22; padding: 0
                                            Accessible.name: hCard.modelData.pinned ? "Unpin item" : "Pin item"
                                            onClicked: ClipboardStore.togglePin(hCard.modelData.uid)
                                            background: Rectangle {
                                                radius: 5
                                                color: hCard.modelData.pinned ? workspace.kit.yellow : (parent.hovered ? workspace.kit.inset : "transparent")
                                                border.width: hCard.modelData.pinned ? 1 : 0; border.color: workspace.kit.ink
                                            }
                                            contentItem: Text {
                                                text: "\ue718"; font.family: workspace.kit.iconFont.family; font.pixelSize: 11
                                                color: hCard.modelData.pinned ? workspace.kit.onFill : (hCard.copied ? workspace.kit.onFill : workspace.kit.secondary)
                                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                            }
                                        }

                                        AbstractButton {
                                            width: 22; height: 22; padding: 0
                                            Accessible.name: "Delete item"
                                            onClicked: ClipboardStore.remove(hCard.modelData.uid)
                                            background: Rectangle { radius: 5; color: parent.hovered ? workspace.kit.coral : "transparent" }
                                            contentItem: Text {
                                                text: "\ue74d"; font.family: workspace.kit.iconFont.family; font.pixelSize: 11
                                                color: parent.hovered ? workspace.kit.onFill : (hCard.copied ? workspace.kit.onFill : workspace.kit.secondary)
                                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                            }
                                        }
                                    }
                                }

                                // Separator line
                                Rectangle {
                                    x: 10; y: 36; width: parent.width - 20; height: 1
                                    color: workspace.kit.ink; opacity: 0.22
                                }

                                // Clickable body area (copies entry!)
                                Item {
                                    anchors { top: cHead.bottom; topMargin: 10; left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }

                                    MouseArea {
                                        id: cardArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: workspace.selectEntry(hCard.modelData)
                                    }

                                    // 1. IMAGE THUMBNAIL CARD
                                    Item {
                                        anchors.fill: parent
                                        visible: hCard.modelData.type === "image"
                                        Rectangle {
                                            anchors.fill: parent; radius: 7
                                            color: workspace.kit.inset
                                            border.width: 1; border.color: workspace.kit.ink
                                            clip: true
                                            Image {
                                                anchors { fill: parent; margins: 3 }
                                                source: hCard.modelData.type === "image" ? workspace.fileUrl(hCard.modelData.imagePath) : ""
                                                fillMode: Image.PreserveAspectFit
                                                asynchronous: true
                                                cache: false
                                            }
                                            Rectangle {
                                                visible: (hCard.modelData.imageWidth ?? 0) > 0
                                                anchors { right: parent.right; bottom: parent.bottom; margins: 4 }
                                                height: 18; width: dimTxt.implicitWidth + 10; radius: 5
                                                color: Qt.alpha(workspace.kit.paper, 0.92)
                                                border.width: 1; border.color: workspace.kit.ink
                                                Text {
                                                    id: dimTxt; anchors.centerIn: parent
                                                    text: hCard.modelData.imageWidth + "×" + hCard.modelData.imageHeight
                                                    font.family: "Segoe UI"; font.pixelSize: 9; font.bold: true
                                                    color: workspace.kit.text
                                                }
                                            }
                                        }
                                    }

                                    // 2. COLOR SWATCH CARD
                                    Column {
                                        anchors.fill: parent; spacing: 6
                                        visible: hCard.modelData.type === "color"
                                        Rectangle {
                                            width: parent.width; height: 68; radius: 8
                                            color: hCard.modelData.colorHex || workspace.kit.accent
                                            border.width: 2; border.color: workspace.kit.ink
                                        }
                                        Text {
                                            width: parent.width; elide: Text.ElideRight
                                            text: hCard.modelData.text
                                            font.family: "Cascadia Mono"; font.pixelSize: 12; font.bold: true
                                            color: hCard.copied ? workspace.kit.onFill : workspace.kit.text
                                        }
                                    }

                                    // 3. LINK / URL CARD
                                    Column {
                                        anchors.fill: parent; spacing: 6
                                        visible: hCard.modelData.type === "link"
                                        Tag {
                                            look: workspace.kit
                                            fill: workspace.kit.sky
                                            label: {
                                                const m = String(hCard.modelData.text || "").match(/^(?:https?:\/\/)?([^\/?#]+)/i)
                                                return m ? m[1] : "Link"
                                            }
                                        }
                                        Text {
                                            width: parent.width; height: 42
                                            text: hCard.modelData.text
                                            textFormat: Text.PlainText
                                            wrapMode: Text.WrapAnywhere; maximumLineCount: 2; elide: Text.ElideRight
                                            font: workspace.kit.smallFont
                                            color: hCard.copied ? workspace.kit.onFill : workspace.kit.text
                                        }
                                        Raised {
                                            look: workspace.kit; height: 24
                                            label: "Open URL"
                                            fill: workspace.kit.paper
                                            onClicked: ClipboardStore.openTarget(hCard.modelData.text)
                                        }
                                    }

                                    // 4. CODE SNIPPET CARD
                                    Rectangle {
                                        anchors.fill: parent; radius: 7
                                        visible: hCard.modelData.type === "code"
                                        color: workspace.kit.inset
                                        border.width: 1; border.color: workspace.kit.ink
                                        Text {
                                            anchors { fill: parent; margins: 7 }
                                            text: hCard.modelData.text
                                            textFormat: Text.PlainText
                                            wrapMode: Text.WrapAnywhere; maximumLineCount: 5; elide: Text.ElideRight
                                            font.family: "Cascadia Mono"; font.pixelSize: 11
                                            color: workspace.kit.text
                                        }
                                    }

                                    // 5. FILES CARD
                                    Column {
                                        anchors.fill: parent; spacing: 4
                                        visible: hCard.modelData.type === "files"
                                        Tag {
                                            look: workspace.kit; fill: workspace.kit.teal
                                            label: ((hCard.modelData.files ?? []).length || 1) + " file(s)"
                                        }
                                        Text {
                                            width: parent.width
                                            text: (hCard.modelData.files ?? []).slice(0, 3).map(f => String(f).split(/[\\/]/).pop()).join("\n") || hCard.modelData.text
                                            textFormat: Text.PlainText
                                            wrapMode: Text.WrapAnywhere; maximumLineCount: 3; elide: Text.ElideRight
                                            font: workspace.kit.smallFont
                                            color: hCard.copied ? workspace.kit.onFill : workspace.kit.text
                                        }
                                    }

                                    // 6. REGULAR TEXT CARD
                                    Text {
                                        anchors.fill: parent
                                        visible: !["image", "color", "link", "code", "files"].includes(hCard.modelData.type || "text")
                                        text: hCard.modelData.text
                                        textFormat: Text.PlainText
                                        wrapMode: Text.WrapAnywhere
                                        maximumLineCount: 5
                                        elide: Text.ElideRight
                                        font: workspace.kit.smallFont
                                        color: hCard.copied ? workspace.kit.onFill : workspace.kit.text
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ==================== LIGHTBOX INSPECTOR MODAL ====================
            Rectangle {
                visible: !!workspace.previewEntry
                anchors.fill: parent
                z: 900
                radius: 14
                color: Qt.rgba(0, 0, 0, 0.56)

                MouseArea {
                    anchors.fill: parent
                    onClicked: workspace.previewEntry = null
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(720, parent.width - 80)
                    height: Math.min(540, parent.height - 80)
                    radius: 14
                    color: workspace.kit.paper
                    border.width: 3; border.color: workspace.kit.ink

                    MouseArea { anchors.fill: parent }

                    ColumnLayout {
                        anchors { fill: parent; margins: 18 }
                        spacing: 12

                        Item {
                            Layout.fillWidth: true; Layout.preferredHeight: 34
                            Row {
                                anchors.verticalCenter: parent.verticalCenter; spacing: 8
                                Text {
                                    text: workspace.entryDisplayTitle(workspace.previewEntry)
                                    font: workspace.kit.titleFont; color: workspace.kit.text
                                }
                                Tag {
                                    visible: workspace.previewEntry?.type === "image" && (workspace.previewEntry?.imageWidth ?? 0) > 0
                                    look: workspace.kit; fill: workspace.kit.yellow
                                    label: (workspace.previewEntry?.imageWidth ?? 0) + " × " + (workspace.previewEntry?.imageHeight ?? 0)
                                }
                            }
                            Row {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                spacing: 8
                                Raised {
                                    visible: workspace.previewEntry?.type === "link" || (workspace.previewEntry?.type === "files" && (workspace.previewEntry?.files ?? []).length > 0)
                                    look: workspace.kit; height: 30
                                    label: workspace.previewEntry?.type === "link" ? "Open URL" : "Reveal file"
                                    fill: workspace.kit.accent
                                    onClicked: {
                                        const tgt = workspace.previewEntry?.type === "link"
                                            ? workspace.previewEntry.text
                                            : (workspace.previewEntry?.files?.[0] ?? "")
                                        ClipboardStore.openTarget(tgt)
                                    }
                                }
                                Raised {
                                    look: workspace.kit; height: 30
                                    label: "Copy"
                                    fill: workspace.kit.green
                                    onClicked: { workspace.copyEntry(workspace.previewEntry); workspace.previewEntry = null }
                                }
                                Raised {
                                    look: workspace.kit; height: 30
                                    label: "Close"
                                    fill: workspace.kit.coral
                                    onClicked: workspace.previewEntry = null
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            radius: 10; color: workspace.kit.inset
                            border.width: 2; border.color: workspace.kit.ink
                            clip: true

                            Image {
                                visible: workspace.previewEntry?.type === "image"
                                anchors { fill: parent; margins: 12 }
                                source: workspace.previewEntry?.type === "image" ? workspace.fileUrl(workspace.previewEntry.imagePath) : ""
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                cache: false
                            }

                            Flickable {
                                id: lightboxScroll
                                visible: workspace.previewEntry?.type !== "image"
                                anchors { fill: parent; margins: 14 }
                                contentWidth: width
                                contentHeight: fullText.implicitHeight + 12
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                ScrollBar.vertical: BrutScrollBar { look: workspace.kit }
                                SmoothWheel { flickable: lightboxScroll; step: 92 }
                                TextEdit {
                                    id: fullText
                                    width: parent.width
                                    readOnly: true
                                    selectByMouse: true
                                    wrapMode: TextEdit.WrapAnywhere
                                    text: workspace.previewEntry?.type === "files"
                                        ? (workspace.previewEntry.files ?? []).join("\n")
                                        : (workspace.previewEntry?.text ?? "")
                                    font.family: workspace.previewEntry?.type === "code" ? "Cascadia Mono" : "Segoe UI"
                                    font.pixelSize: 13
                                    color: workspace.kit.text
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
