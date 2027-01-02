pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "../../shell/BrutShell/Model.js" as Model
import "../Media"

// Live synced lyric line bar widget with configurable width, alignment, marquee scroll,
// bottom progress bar, and full expandable popup with manual search & provider controls.
Item {
    id: root

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Look look: Look {
        theme: root.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    readonly property QtObject settings: QtObject {
        property int maxWidth: 240
        property bool fixedWidth: false
        property string align: "center"
        property bool showIcon: true
        property bool showProgress: true
        property bool scrollLong: true
        property bool showRomanization: false
        property string missingText: "track"
        property string idleText: "icon"
        property bool hideEmpty: false
        property bool hidePaused: false
        property string verticalMode: "icon"
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.onFill
    }

    NowPlaying {
        id: player
        readonly property PreferredPlayer selection: PreferredPlayer { sourcePlayer: player; forLyrics: true }
        objectName: "bar-lyrics-player"
        positionInterval: (playing || popup.visible) ? 200 : 0
    }

    readonly property var cfg: Model.lyricsSettings(Shell.state)
    // NowPlaying can report playback before the title arrives. A manual search,
    // an instrumental gap or a provider request must not collapse the bar slot.
    readonly property bool hasTrack: player.available && player.selection.allowPlayback && !!(player.playing || player.title || player.artist)
    readonly property bool canFetch: player.available && player.selection.allowPlayback && !!player.title.trim()
    readonly property string bKey: LyricsStore.baseKey(player.title, player.artist, player.duration)
    readonly property string cKey: LyricsStore.cacheKey(player.title, player.artist, player.albumTitle, player.duration, cfg)
    readonly property var storeEntry: LyricsStore.lookupResult(player.title, player.artist, player.albumTitle, player.duration, cfg)
    readonly property bool loading: canFetch && LyricsStore.isLoading(player.title, player.artist, player.albumTitle, player.duration, cfg)
    readonly property bool needsPrompt: cfg.manualOnly && !storeEntry && !loading
        && !LyricsStore.hasManualOverride(player.title, player.artist, player.duration) && hasTrack

    readonly property var lines: storeEntry?.syncedLyrics ? LyricsStore.parseLyrics(storeEntry.syncedLyrics) : []
    readonly property real playhead: (player.position || 0) + (cfg.offset + (LyricsStore.offsets[bKey] || 0)) / 1000
    readonly property int currentIndex: {
        let lo = 0, hi = lines.length
        while (lo < hi) {
            const mid = (lo + hi) >> 1
            if (lines[mid].at <= playhead) lo = mid + 1
            else hi = mid
        }
        return lo - 1
    }
    readonly property string currentLine: {
        if (!hasTrack) return ""
        if (needsPrompt || loading) return ""
        if (lines.length > 0) {
            const idx = Math.max(0, currentIndex)
            const cur = lines[idx]
            if (settings.showRomanization && cur) {
                const roma = LyricsStore.romanized(storeEntry, cur.at)
                if (roma) return roma
            }
            return cur?.value ?? ""
        }
        if (storeEntry?.status === "instrumental") return "Instrumental"
        if (storeEntry?.plainLyrics && cfg.allowPlain) return String(storeEntry.plainLyrics).split(/\r?\n/)[0] ?? ""
        return ""
    }
    readonly property real lineProgress: {
        if (lines.length === 0 || currentIndex < 0) return 0
        const start = lines[currentIndex].at
        const end = lines[currentIndex + 1]?.at ?? lines[currentIndex].end ?? player.duration
        if (!(end > start)) return 0
        return Math.min(1, Math.max(0, (playhead - start) / (end - start)))
    }

    readonly property bool idle: !hasTrack || !player.playing
    readonly property string fallback: idle ? settings.idleText : !currentLine ? settings.missingText : ""
    readonly property bool verticalIconOnly: bar.vertical || (fallback === "icon" && !loading)
    readonly property bool shown: popup.visible || (!(bar.vertical && settings.verticalMode === "hide")
        && !(settings.hidePaused && idle) && !(settings.hideEmpty && !hasTrack)
        && (loading || fallback !== "hide"))
    readonly property bool popupOpen: popup.visible
    readonly property string displayText: loading ? "Loading lyrics…" : !fallback ? currentLine
        : fallback === "track" && hasTrack ? (player.title || player.artist || player.appName || qsTr("Now playing"))
        : fallback === "message" ? (idle ? "Nothing playing" : "No lyrics") : ""
    readonly property real textBudget: Math.max(36, settings.maxWidth - (settings.showIcon ? settings.iconSize + 10 : 0))
    readonly property real contentWidth: verticalIconOnly
        ? Math.max(settings.iconSize, 18)
        : settings.fixedWidth
            ? settings.maxWidth
            : Math.min(settings.maxWidth, (settings.showIcon ? settings.iconSize + 8 : 0) + Math.min(textBudget, Math.max(24, lineMeasure.advanceWidth + 4)))

    TextMetrics {
        id: lineMeasure
        font: root.theme.bar.font
        text: root.displayText
    }

    Timer {
        id: autoFetchDelay
        interval: 450
        onTriggered: {
            if (!root.canFetch || player.selection.selecting || root.cfg.manualOnly) return
            if (root.storeEntry || root.loading || LyricsStore.hasManualOverride(player.title, player.artist, player.duration)) return
            LyricsStore.request(player.title, player.artist, player.albumTitle, player.duration, root.cfg, false)
        }
    }

    function maybeFetch() {
        autoFetchDelay.stop()
        if (!canFetch || player.selection.selecting || cfg.manualOnly) return
        if (storeEntry || loading || LyricsStore.hasManualOverride(player.title, player.artist, player.duration)) return
        autoFetchDelay.restart()
    }

    Connections {
        target: player.selection
        function onSelectingChanged() { root.maybeFetch() }
        function onAllowPlaybackChanged() { root.maybeFetch() }
    }
    onBKeyChanged: maybeFetch()
    onCKeyChanged: maybeFetch()
    onCanFetchChanged: maybeFetch()
    Component.onCompleted: maybeFetch()
    Component.onDestruction: popup.hide()

    function placePopup() {
        Shell.placePopup(popup, root, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        placePopup()
        popup.open()
        Qt.callLater(() => { if (popup.visible) root.placePopup() })
    }

    implicitWidth: shown ? contentWidth : 0
    implicitHeight: shown ? Math.max(settings.iconSize, theme.bar.font.pixelSize + 6) : 0
    activeFocusOnTab: shown
    Accessible.role: Accessible.Button
    Accessible.name: "Lyrics: " + displayText
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    RowLayout {
        anchors.fill: parent
        spacing: 6
        visible: root.shown

        Text {
            visible: root.settings.showIcon || root.verticalIconOnly
            Layout.alignment: Qt.AlignCenter
            text: "\ue8d6"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }

        Item {
            id: textClip
            objectName: "bar-lyrics-clip"
            visible: !root.verticalIconOnly
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(root.theme.bar.font.pixelSize + 4, 18)
            clip: true

            readonly property real overflow: Math.max(0, lineMeasure.advanceWidth + 2 - width)
            property real distance: 0
            readonly property bool marquee: root.settings.scrollLong && overflow > 0

            Text {
                id: barText
                objectName: "bar-lyrics-text"
                y: Math.round((parent.height - height) / 2)
                x: textClip.marquee ? -textClip.distance
                    : root.settings.align === "right" ? Math.max(0, parent.width - implicitWidth)
                    : root.settings.align === "center" ? Math.max(0, (parent.width - implicitWidth) / 2)
                    : 0
                width: root.settings.scrollLong ? Math.ceil(lineMeasure.advanceWidth) + 2 : Math.min(implicitWidth, parent.width)
                text: root.displayText
                textFormat: Text.PlainText
                font: root.theme.bar.font
                color: root.settings.textColor
                elide: root.settings.scrollLong ? Text.ElideNone : Text.ElideRight

                onTextChanged: if (marqueeAnim.running) marqueeAnim.restart()
                SequentialAnimation {
                    onStarted: textClip.distance = 0
                    id: marqueeAnim
                    running: textClip.marquee && root.visible && root.shown
                    loops: Animation.Infinite
                    PauseAnimation { duration: 1100 }
                    NumberAnimation {
                        target: textClip; property: "distance"; from: 0; to: textClip.overflow
                        duration: Math.max(1200, Math.round(textClip.overflow * 28))
                        easing.type: Easing.InOutSine
                    }
                    PauseAnimation { duration: 1100 }
                    NumberAnimation {
                        target: textClip; property: "distance"; to: 0
                        duration: 600
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }

    Rectangle {
        visible: root.shown && !root.verticalIconOnly && root.settings.showProgress && root.lines.length > 0 && root.lineProgress > 0
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 2; radius: 1
        color: Qt.alpha(root.settings.textColor, 0.22)
        Rectangle {
            width: parent.width * root.lineProgress
            height: parent.height; radius: 1
            color: root.settings.textColor
            Behavior on width { NumberAnimation { duration: Motion.ms(160) } }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.togglePopup()
    }

    Connections {
        target: root.Window.window
        function onVisibleChanged() { if (!root.Window.window?.visible) popup.hide() }
        function onXChanged() { if (popup.visible) root.placePopup() }
        function onYChanged() { if (popup.visible) root.placePopup() }
    }

    MotionPopup {
        id: popup
        objectName: "lyrics-popup"
        title: "Lyrics"
        width: 392 + (Skin.popupConnected ? 0 : root.look.shadow)
        height: card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow)
        anchor: root
        theme: root.theme
        font: root.look.strongFont
        backdropItem: card.backdropTarget
        onHeightChanged: if (visible) root.placePopup()
        onVisibleChanged: {
            if (!visible) reveal = 0
            else Qt.callLater(root.placePopup)
        }

        Item {
            id: surface
            anchors.fill: parent

            Card {
                id: card
                width: 392
                look: root.look
                attachEdge: root.bar.edge
                spacing: 10

                Item {
                    width: parent.width; height: 34
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - popActions.width - 10
                        spacing: 1
                        Text {
                            width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                            text: root.hasTrack ? (player.title || player.appName || "Now playing")
                                : player.selection.blocked ? ("Waiting for " + (player.selection.lyricsApp || player.selection.mediaApp || "selected app"))
                                : "Lyrics"
                            font: root.look.titleFont; color: root.look.text
                        }
                        Text {
                            width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                            text: root.hasTrack ? (player.artist || "Open Lyrics settings to configure providers")
                                : player.selection.blocked ? "Playback source rule is set to Enforce"
                                : "Play a track to see synced lyrics"
                            font: root.look.smallFont; color: root.look.secondary
                        }
                    }
                    Row {
                        id: popActions
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        Raised {
                            visible: !popLyrics.shown && !popLyrics.searchOpen
                            look: root.look; width: 32; height: 30; glyph: "\ue721"
                            Accessible.name: "Search lyrics"
                            onClicked: popLyrics.openSearch()
                        }
                        Raised {
                            id: settingsBtn
                            look: root.look; width: 32; height: 30; glyph: "\ue713"
                            Accessible.name: "Open Lyrics settings"
                            onClicked: { popup.close(); Shell.openSettingsPage(17) }
                        }
                    }
                }

                LyricsPanel {
                    id: popLyrics
                    objectName: "bar-lyrics-popup-panel"
                    width: parent.width
                    maxHeight: 220
                    height: preferredHeight
                    visible: shown || searchOpen
                    mediaPlayer: player; ink: root.look.text
                    fetch: popup.visible && root.canFetch
                }
            }
        }
    }
}
