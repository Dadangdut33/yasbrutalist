pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../BrutKit"
import "../BrutSkin"
import Yasb
import "../BrutShell"
import "../BrutShell/Model.js" as Model

// Shared lyrics viewer with session caching, negative-result caching, collapse toggle,
// compact/hide empty states, auto-wrapping, per-word underline progress, and manual search.
Item {
    id: lyrics
    required property var player
    required property color ink
    required property bool fetch
    property int maxHeight: 148
    property bool inlineSearch: true
    property bool collapsed: false
    property bool searchOpen: false
    property bool prompted: false
    property var manualLines: null
    property string manualPlain: ""
    property string manualStatus: ""
    property bool usingLocalOverride: false

    signal inputFocused()

    Look { id: kit }

    FontMetrics {
        id: activeMetrics
        font.family: "Segoe UI"
        font.pixelSize: 14
        font.bold: true
    }

    readonly property var config: Model.lyricsSettings(Shell.state)
    readonly property bool wordUnderline: config.underline && config.underlineMode !== "line"
    readonly property string bKey: LyricsStore.baseKey(player?.title, player?.artist, player?.duration)
    readonly property string cKey: LyricsStore.cacheKey(player?.title, player?.artist, player?.albumTitle, player?.duration, config)
    readonly property bool hasManual: LyricsStore.hasManualOverride(player?.title, player?.artist, player?.duration)
    readonly property var storeEntry: LyricsStore.lookupResult(player?.title, player?.artist, player?.albumTitle, player?.duration, config)
    readonly property bool loading: LyricsStore.isLoading(player?.title, player?.artist, player?.albumTitle, player?.duration, config)

    property var lines: {
        if (usingLocalOverride && manualLines !== null) return manualLines
        if (!storeEntry || !storeEntry.syncedLyrics) return []
        return parse(storeEntry.syncedLyrics)
    }
    readonly property string plain: {
        if (usingLocalOverride && manualLines !== null) return manualPlain
        if (!storeEntry || lines.length > 0 || !config.allowPlain) return ""
        return String(storeEntry.plainLyrics || "")
    }
    readonly property string status: {
        if (usingLocalOverride && manualLines !== null) return manualStatus
        if (loading) return "Looking up lyrics…"
        if (!player?.available || !player?.title) return ""
        if (!storeEntry) return ""
        if (storeEntry.status === "instrumental") return "Instrumental"
        if (storeEntry.status === "found" && !lines.length && !plain)
            return storeEntry.plainLyrics && !config.allowPlain ? "No timed lyrics" : "No lyrics found"
        return storeEntry.message || (storeEntry.status === "empty" ? "No lyrics found" : storeEntry.status === "error" ? "Lyrics unavailable" : "")
    }
    readonly property string sourceBadge: {
        if (usingLocalOverride) return ""
        if (!storeEntry) return ""
        if (storeEntry.manual) return "Manual"
        return storeEntry.providerLabel || LyricsStore.providerLabel(storeEntry.provider)
    }

    readonly property bool hasLyrics: lines.length > 0 || plain !== ""
    readonly property bool needsPrompt: config.manualOnly && !hasManual && !storeEntry && !loading
        && !prompted && !searchOpen && !usingLocalOverride && !!player?.available && !!player?.title
    readonly property bool isEmptyResult: !hasLyrics && !loading && !!storeEntry && storeEntry.status !== "found"
    readonly property bool shown: needsPrompt || searchOpen || hasLyrics || loading
        || (config.emptyMode === "full" && (status !== "" || fetch))
        || (config.emptyMode === "compact" && status !== "")

    readonly property int preferredHeight: {
        if (searchOpen && inlineSearch) return Math.max(182, maxHeight)
        if (!shown) return 0
        if (needsPrompt) return 34
        if (collapsed && config.collapsible) return 30
        if (!hasLyrics && config.emptyMode === "compact") return 30
        if (!hasLyrics && config.emptyMode === "hide") return 0
        return maxHeight
    }

    readonly property real playhead: (player?.position || 0) + config.offset / 1000
    readonly property real fraction: {
        const start = lines[current]?.at
        const end = lines[current + 1]?.at ?? lines[current]?.end ?? player?.duration
        if (!(end > start)) return 0
        return Math.min(1, Math.max(0, (playhead - start) / (end - start)))
    }
    readonly property int current: {
        let lo = 0, hi = lines.length
        while (lo < hi) {
            const mid = (lo + hi) >> 1
            if (lines[mid].at <= playhead) lo = mid + 1
            else hi = mid
        }
        return lo - 1
    }

    function parse(text) {
        return LyricsStore.parseLyrics(text)
    }

    function wordProgress(word) {
        if (!word) return 0
        const s = Number(word.at ?? 0)
        const e = Number(word.end ?? s + 0.35)
        if (playhead <= s) return 0
        if (playhead >= e || !(e > s)) return 1
        return Math.min(1, Math.max(0, (playhead - s) / (e - s)))
    }

    // Wrap word tokens into centered visual rows so per-word underlines stay aligned across wrapped lines.
    function wrapWords(words, maxW) {
        if (!words || !words.length) return []
        const limit = Math.max(64, maxW || 240)
        const spaceW = Math.max(4, activeMetrics.advanceWidth(" "))
        const rows = []
        let row = []
        let rowW = 0
        for (let i = 0; i < words.length; ++i) {
            const w = words[i]
            if (!w) continue
            const tokenW = activeMetrics.advanceWidth(w.text)
            const gapW = w.gap ? spaceW : 0
            if (row.length > 0 && rowW + tokenW > limit) {
                rows.push(row)
                row = []
                rowW = 0
            }
            row.push({ at: w.at, end: w.end, text: w.text, gap: w.gap, gapW: gapW })
            rowW += tokenW + gapW
        }
        if (row.length) rows.push(row)
        return rows
    }

    function localFileNames() {
        return LyricsStore.localFileNames(player?.title, player?.artist)
    }

    function acceptLyrics(synced, fallback, instrumental) {
        const parsed = parse(synced)
        manualLines = parsed
        manualPlain = !parsed.length && config.allowPlain ? String(fallback || "") : ""
        manualStatus = parsed.length || manualPlain ? "" : instrumental ? "Instrumental" : fallback && !config.allowPlain ? "No timed lyrics" : "No lyrics found"
        usingLocalOverride = true
    }

    function stop() {
        delay.stop()
    }

    function scheduleLookup(force) {
        stop()
        if (!fetch && !force) return
        if (!player?.available || !player?.title) return
        if (!force && (config.manualOnly && !prompted)) return
        if (!force && (hasManual || storeEntry || loading)) return
        if (force) {
            prompted = true
            usingLocalOverride = false
            manualLines = null
            LyricsStore.request(player.title, player.artist, player.albumTitle, player.duration, config, true)
        } else {
            delay.restart()
        }
    }

    function openSearch() {
        searchTitle = String(player?.title || "")
        searchArtist = String(player?.artist || "")
        searchOpen = true
        collapsed = false
        LyricsStore.searchResults = []
        LyricsStore.searchError = ""
        inputFocused()
        if (searchTitle || searchArtist) submitSearch()
    }

    function closeSearch() {
        searchOpen = false
    }

    function submitSearch() {
        LyricsStore.runSearch(searchTitle, searchArtist, player?.duration || 0, config, bKey)
    }

    function fmtDur(sec) {
        const s = Math.max(0, Math.round(sec || 0))
        if (!s) return ""
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }

    property string searchTitle: ""
    property string searchArtist: ""

    onBKeyChanged: {
        usingLocalOverride = false
        manualLines = null
        searchOpen = false
        prompted = false
        scheduleLookup(false)
    }
    onCKeyChanged: scheduleLookup(false)
    onFetchChanged: scheduleLookup(false)
    Component.onCompleted: scheduleLookup(false)
    Component.onDestruction: stop()

    Connections {
        target: lyrics.player ?? null
        function onAvailableChanged() { lyrics.scheduleLookup(false) }
    }

    Timer {
        id: delay
        interval: 450
        onTriggered: {
            if (!lyrics.fetch || !lyrics.player?.title) return
            LyricsStore.request(lyrics.player.title, lyrics.player.artist, lyrics.player.albumTitle, lyrics.player.duration, lyrics.config, false)
        }
    }

    implicitHeight: preferredHeight
    clip: true

    // Compact header bar (also serves as the collapsed row, prompt row, and compact empty status row)
    Item {
        id: headerBar
        objectName: "lyrics-header"
        visible: lyrics.shown || (lyrics.searchOpen && lyrics.inlineSearch)
        width: parent.width
        height: lyrics.needsPrompt ? 32 : 28

        Raised {
            objectName: "lyrics-prompt-btn"
            visible: lyrics.needsPrompt
            anchors.verticalCenter: parent.verticalCenter
            look: kit; height: 28
            glyph: "\ue8d6"; label: "Fetch lyrics"
            fill: kit.yellow
            Accessible.name: "Fetch lyrics for this song"
            onClicked: {
                lyrics.prompted = true
                lyrics.scheduleLookup(true)
            }
        }

        Row {
            visible: !lyrics.needsPrompt
            anchors { left: parent.left; right: actionsRow.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
            spacing: 6

            AbstractButton {
                id: collapseBtn
                objectName: "lyrics-collapse"
                visible: lyrics.config.collapsible && (lyrics.hasLyrics || lyrics.searchOpen)
                width: 24; height: 24
                anchors.verticalCenter: parent.verticalCenter
                padding: 0
                Accessible.name: lyrics.collapsed ? "Expand lyrics" : "Collapse lyrics"
                onClicked: {
                    if (lyrics.searchOpen) lyrics.closeSearch()
                    else lyrics.collapsed = !lyrics.collapsed
                }
                background: Rectangle {
                    radius: 6
                    color: collapseBtn.hovered ? Qt.alpha(lyrics.ink, 0.14) : "transparent"
                }
                contentItem: Text {
                    text: lyrics.collapsed ? "\ue70d" : "\ue70e"
                    font.family: kit.iconFont.family; font.pixelSize: 11
                    color: lyrics.ink
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(20, parent.width - (collapseBtn.visible ? 30 : 0) - (badgeBox.visible ? badgeBox.width + 6 : 0))
                text: {
                    if (lyrics.searchOpen) return "Search lyrics"
                    if (lyrics.hasLyrics && lyrics.collapsed)
                        return lyrics.lines[lyrics.current]?.value || lyrics.plain.split(/\r?\n/)[0] || "Lyrics"
                    if (!lyrics.hasLyrics) return lyrics.status || "No lyrics found"
                    return "Lyrics"
                }
                elide: Text.ElideRight; textFormat: Text.PlainText
                font.family: "Segoe UI"; font.pixelSize: 11; font.bold: true
                color: lyrics.ink; opacity: lyrics.hasLyrics && !lyrics.collapsed ? 0.72 : 0.9
            }

            Rectangle {
                id: badgeBox
                visible: !lyrics.searchOpen && lyrics.sourceBadge !== "" && (!lyrics.collapsed || width < 80)
                anchors.verticalCenter: parent.verticalCenter
                width: badgeTxt.implicitWidth + 10; height: 18; radius: 5
                color: lyrics.hasManual ? kit.yellow : Qt.alpha(lyrics.ink, 0.12)
                border.width: lyrics.hasManual ? 1 : 0; border.color: kit.ink
                Text {
                    id: badgeTxt
                    anchors.centerIn: parent
                    text: lyrics.sourceBadge
                    font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                    color: lyrics.hasManual ? kit.onFill : lyrics.ink
                }
            }
        }

        Row {
            id: actionsRow
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 4

            AbstractButton {
                id: resetAutoBtn
                objectName: "lyrics-reset-auto"
                visible: lyrics.hasManual
                width: 24; height: 24; padding: 0
                ToolTip.visible: hovered; ToolTip.text: "Reset to automatic lookup"
                Accessible.name: "Reset to automatic lyrics lookup"
                onClicked: {
                    LyricsStore.clearManual(lyrics.bKey, lyrics.cKey)
                    lyrics.scheduleLookup(true)
                }
                background: Rectangle { radius: 6; color: resetAutoBtn.hovered ? Qt.alpha(lyrics.ink, 0.14) : "transparent" }
                contentItem: Text {
                    text: "\ue72c"; font.family: kit.iconFont.family; font.pixelSize: 11
                    color: lyrics.ink; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
            }

            AbstractButton {
                id: searchBtn
                objectName: "lyrics-search-btn"
                width: 24; height: 24; padding: 0
                ToolTip.visible: hovered; ToolTip.text: "Custom lyrics search"
                Accessible.name: "Search lyrics manually"
                onClicked: lyrics.searchOpen ? lyrics.closeSearch() : lyrics.openSearch()
                background: Rectangle {
                    radius: 6
                    color: lyrics.searchOpen ? kit.yellow : searchBtn.hovered ? Qt.alpha(lyrics.ink, 0.14) : "transparent"
                }
                contentItem: Text {
                    text: lyrics.searchOpen ? "\ue711" : "\ue721"
                    font.family: kit.iconFont.family; font.pixelSize: 11
                    color: lyrics.searchOpen ? kit.onFill : lyrics.ink
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }

    // Main lyrics content (synced timeline with auto-wrap & per-word underline, or plain / full status)
    Item {
        id: body
        visible: !lyrics.needsPrompt && !lyrics.searchOpen && !(lyrics.collapsed && lyrics.config.collapsible)
            && (lyrics.hasLyrics || lyrics.config.emptyMode === "full")
        x: 0; y: headerBar.height + 2
        width: parent.width
        height: Math.max(0, parent.height - y)

        ListView {
            id: timeline
            objectName: "lyrics-timeline"
            anchors.fill: parent
            visible: count > 0
            interactive: true
            clip: true
            spacing: 4
            boundsBehavior: Flickable.StopAtBounds
            model: lyrics.lines
            currentIndex: lyrics.current
            preferredHighlightBegin: Math.max(0, (height - 36) / 2)
            preferredHighlightEnd: Math.min(height, preferredHighlightBegin + 36)
            highlightRangeMode: ListView.StrictlyEnforceRange
            highlightMoveDuration: Motion.ms(260)
            highlightMoveVelocity: -1

            delegate: Item {
                id: row
                required property int index
                required property var modelData
                readonly property bool activeLine: index === lyrics.current
                readonly property bool useWordFlow: activeLine && lyrics.wordUnderline && !!(modelData.words && modelData.words.length > 0)
                readonly property var wrappedRows: useWordFlow ? lyrics.wrapWords(modelData.words, Math.max(80, timeline.width - 12)) : []
                width: timeline.width
                height: Math.max(28, (useWordFlow ? wordCol.implicitHeight : lineText.implicitHeight) + (activeLine ? 12 : 8))
                opacity: activeLine ? 1 : 0.50
                Behavior on opacity { NumberAnimation { duration: Motion.ms(180) } }

                // Standard wrapped line (inactive lines, underline disabled, or whole-line underline mode)
                Text {
                    id: lineText
                    visible: !row.useWordFlow
                    anchors.centerIn: parent
                    width: parent.width - 4
                    horizontalAlignment: Text.AlignHCenter
                    text: row.modelData.value; color: lyrics.ink
                    font.family: "Segoe UI"; font.bold: true; font.pixelSize: row.activeLine ? 14 : 13
                    textFormat: Text.PlainText; wrapMode: Text.Wrap
                }

                // Whole-line underline progress (when underlineMode === "line")
                Rectangle {
                    visible: row.activeLine && lyrics.config.underline && !lyrics.wordUnderline && lyrics.fraction > 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: lineText.bottom; anchors.topMargin: 2
                    width: Math.min(lineText.paintedWidth, parent.width - 4)
                    height: 2; radius: 1; color: Qt.alpha(lyrics.ink, 0.16)
                    Rectangle {
                        width: parent.width * (row.activeLine ? lyrics.fraction : 0)
                        height: parent.height; radius: 1; color: lyrics.ink
                        Behavior on width { NumberAnimation { duration: Motion.ms(160) } }
                    }
                }

                // Centered auto-wrapping per-word underline layout (default!)
                Column {
                    id: wordCol
                    objectName: row.activeLine ? "lyrics-active-words" : ""
                    visible: row.useWordFlow
                    anchors.centerIn: parent
                    spacing: 4

                    Repeater {
                        model: row.wrappedRows
                        delegate: Row {
                            id: wLine
                            required property var modelData
                            anchors.horizontalCenter: wordCol.horizontalCenter
                            spacing: 0

                            Repeater {
                                model: wLine.modelData
                                delegate: Item {
                                    id: wTok
                                    required property var modelData
                                    readonly property real frac: row.activeLine ? lyrics.wordProgress(modelData) : 0
                                    width: tokText.implicitWidth + modelData.gapW
                                    height: tokText.implicitHeight + 4

                                    Text {
                                        id: tokText
                                        text: wTok.modelData.text
                                        textFormat: Text.PlainText
                                        font.family: "Segoe UI"; font.bold: true; font.pixelSize: 14
                                        color: lyrics.ink
                                        opacity: wTok.frac > 0 ? 1 : 0.62
                                        Behavior on opacity { NumberAnimation { duration: Motion.ms(110) } }
                                    }
                                    Rectangle {
                                        objectName: "lyrics-word-track"
                                        x: 0; y: tokText.implicitHeight + 1
                                        width: tokText.implicitWidth
                                        height: 2; radius: 1
                                        color: Qt.alpha(lyrics.ink, 0.16)
                                        Rectangle {
                                            width: parent.width * wTok.frac
                                            height: parent.height; radius: 1
                                            color: lyrics.ink
                                            Behavior on width { NumberAnimation { duration: Motion.ms(110) } }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Flickable {
            id: scroll
            anchors.fill: parent
            visible: !lyrics.lines.length
            clip: true
            contentHeight: Math.max(height, verse.implicitHeight)
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            Text {
                id: verse
                width: parent.width; height: Math.max(implicitHeight, scroll.height)
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: lyrics.plain || lyrics.status; wrapMode: Text.Wrap; textFormat: Text.PlainText
                color: lyrics.ink; font.family: "Segoe UI"; font.pixelSize: 13; font.bold: true
                onTextChanged: scroll.contentY = 0
            }
        }
    }

    // Reusable manual search UI (inline for popups/dashboard, floating tool window for Desktop Music)
    Component {
        id: searchFormComp
        Column {
            spacing: 6
            Row {
                width: parent.width; spacing: 6
                BrutField {
                    id: titleInput
                    objectName: "lyrics-search-title"
                    look: kit
                    width: Math.max(80, Math.floor((parent.width - goBtn.width - 12) * 0.56))
                    height: 30
                    placeholderText: "Track title"
                    text: lyrics.searchTitle
                    onActiveFocusChanged: if (activeFocus) lyrics.inputFocused()
                    onTextEdited: lyrics.searchTitle = text
                    onAccepted: lyrics.submitSearch()
                }
                BrutField {
                    id: artistInput
                    objectName: "lyrics-search-artist"
                    look: kit
                    width: Math.max(60, parent.width - titleInput.width - goBtn.width - 12)
                    height: 30
                    placeholderText: "Artist"
                    text: lyrics.searchArtist
                    onActiveFocusChanged: if (activeFocus) lyrics.inputFocused()
                    onTextEdited: lyrics.searchArtist = text
                    onAccepted: lyrics.submitSearch()
                }
                Raised {
                    id: goBtn
                    objectName: "lyrics-search-go"
                    look: kit; width: 32; height: 30; glyph: "\ue721"
                    fill: kit.yellow
                    Accessible.name: "Run lyrics search"
                    onClicked: lyrics.submitSearch()
                }
            }
            Text {
                visible: LyricsStore.searching || LyricsStore.searchError !== ""
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                text: LyricsStore.searching ? "Searching enabled providers…" : LyricsStore.searchError
                font: kit.smallFont; color: lyrics.ink; opacity: 0.78
            }
            ListView {
                id: resultList
                objectName: "lyrics-search-results"
                width: parent.width
                height: Math.max(60, Math.min(130, count * 38))
                visible: count > 0
                clip: true; spacing: 4
                boundsBehavior: Flickable.StopAtBounds
                model: LyricsStore.searchResults
                ScrollBar.vertical: BrutScrollBar { look: kit }
                delegate: AbstractButton {
                    id: candBtn
                    required property var modelData
                    required property int index
                    objectName: "lyrics-cand-" + index
                    width: resultList.width - 4; height: 34; padding: 0
                    onClicked: {
                        lyrics.usingLocalOverride = false
                        lyrics.manualLines = null
                        lyrics.lines = Qt.binding(() => {
                            if (lyrics.usingLocalOverride && lyrics.manualLines !== null) return lyrics.manualLines
                            if (!lyrics.storeEntry || !lyrics.storeEntry.syncedLyrics) return []
                            return lyrics.parse(lyrics.storeEntry.syncedLyrics)
                        })
                        LyricsStore.applyManualCandidate(lyrics.bKey, candBtn.modelData)
                        lyrics.searchOpen = false
                    }
                    background: Rectangle {
                        radius: 7
                        color: candBtn.hovered ? kit.highlight : kit.face
                        border.width: 1; border.color: kit.ink
                    }
                    contentItem: Item {
                        anchors.fill: parent
                        Row {
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                            spacing: 6
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: pTxt.implicitWidth + 8; height: 18; radius: 4
                                color: candBtn.modelData.hasWordSync ? kit.sky : candBtn.modelData.hasSynced ? kit.green : kit.inset
                                border.width: 1; border.color: kit.ink
                                Text {
                                    id: pTxt; anchors.centerIn: parent
                                    text: candBtn.modelData.providerLabel || candBtn.modelData.provider
                                    font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                                    color: candBtn.modelData.hasSynced ? kit.onFill : kit.text
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(40, parent.width - pTxt.implicitWidth - durTxt.implicitWidth - 28)
                                elide: Text.ElideRight; textFormat: Text.PlainText
                                text: (candBtn.modelData.title || "") + (candBtn.modelData.artist ? (" — " + candBtn.modelData.artist) : "")
                                font.family: "Segoe UI"; font.pixelSize: 11; font.bold: true
                                color: kit.text
                            }
                            Text {
                                id: durTxt
                                anchors.verticalCenter: parent.verticalCenter
                                text: (candBtn.modelData.hasWordSync ? "WORD" : candBtn.modelData.hasSynced ? "SYNC" : "TXT")
                                    + (candBtn.modelData.duration > 0 ? (" · " + lyrics.fmtDur(candBtn.modelData.duration)) : "")
                                font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Bold
                                color: kit.secondary
                            }
                        }
                    }
                }
            }
        }
    }

    Loader {
        active: lyrics.searchOpen && lyrics.inlineSearch
        x: 0; y: headerBar.height + 4
        width: parent.width
        sourceComponent: searchFormComp
    }

    // Focusable floating search window for Desktop Music widgets (which keep WindowDoesNotAcceptFocus).
    Loader {
        active: lyrics.searchOpen && !lyrics.inlineSearch
        sourceComponent: Window {
            id: floatWin
            title: "Lyrics search"
            transientParent: null
            flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
            color: "transparent"
            width: 368
            height: floatCard.implicitHeight + 8
            visible: true
            Component.onCompleted: {
                const pos = lyrics.mapToGlobal(0, 0)
                const scr = lyrics.Window.window?.screen ?? Qt.application.screens[0]
                if (scr) {
                    x = Math.round(Math.max(scr.virtualX + 8, Math.min(pos.x, scr.virtualX + scr.width - width - 8)))
                    y = Math.round(Math.max(scr.virtualY + 8, Math.min(pos.y - height - 6 >= scr.virtualY ? pos.y - height - 6 : pos.y + 34, scr.virtualY + scr.height - height - 8)))
                }
                requestActivate()
            }
            Shortcut { sequence: "Escape"; onActivated: lyrics.closeSearch() }
            Rectangle {
                id: floatCard
                width: parent.width; implicitHeight: floatCol.implicitHeight + 24
                radius: 12; color: kit.paper; border.width: 2; border.color: kit.ink
                Column {
                    id: floatCol
                    x: 12; y: 12; width: parent.width - 24; spacing: 8
                    Item {
                        width: parent.width; height: 24
                        Text { text: "Search lyrics"; font: kit.strongFont; color: kit.text; anchors.verticalCenter: parent.verticalCenter }
                        Raised {
                            anchors.right: parent.right; look: kit; width: 24; height: 24; glyph: "\ue711"
                            onClicked: lyrics.closeSearch()
                        }
                    }
                    Loader { width: parent.width; sourceComponent: searchFormComp }
                }
            }
        }
    }
}
