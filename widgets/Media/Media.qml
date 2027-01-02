pragma ComponentBehavior: Bound

// A copy of YASB's Media widget with a neo-brutalist popup. Delete this folder to get YASB's own back.

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "../../shell/BrutShell/Model.js" as Model

Item {
    id: media
    readonly property var currentPlayer: player

    component PopupIcons: QtObject {
        property string volume
        property string muted
        property string app
        property string cover
        property string shuffle
        property string previous
        property string play
        property string pause
        property string next
        property string repeat
        property string repeatOne
    }

    component Settings: QtObject {
        required property Theme theme

        property bool hideEmpty: true
        property bool hidePaused: false
        property bool showTitle: true
        property bool verticalTitle: false
        property string controls: "play"
        // The album art on the bar, in a circle; the icon glyph, in iconFont, shows while there is none
        property bool showThumbnail: true
        property int thumbnailSize: 20
        property string icon: "\ue8d6"
        property int iconSize: theme.bar.iconFont.pixelSize
        property bool showArtist: true
        property bool showProgress: false
        // The title's widest size on the bar, in pixels
        property int maxLabelWidth: 220
        property int popupWidth: 280
        property string popupLayout: "classic"
        property bool showLyrics: false
        // The album art in the popup and its rounded corners
        property int imageSize: 160
        property int imageRadius: 12
        // The album art blurred behind the popup; artworkDim 0 shows it fully, 1 hides it
        property bool artworkBackground: true
        property real artworkDim: 0.85
        // Shuffle and repeat while they are on
        property color activeColor: theme.colors.success
        // Text on the bar takes the theme's colour, and labels the bar's font; parts set in font replace the bar's
        property color textColor: theme.colors.textOnAccent
        property font font
        // Glyphs take the theme's icon font, each part unless the widget file sets it
        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes
        // The glyph on the play button
        property color primaryGlyphColor: theme.colors.textOnAccent
        // The popup: the theme's, unless set here
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupTextColor: theme.colors.text
        property real popupRadius: theme.popup.radius
        property real popupGap: theme.popup.gap
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        // Text in the popup: the theme's font family, in this widget's sizes
        property font popupFont
        popupFont.family: theme.popup.font.family
        popupFont.pixelSize: 13
        property color popupDividerColor: theme.colors.divider
        readonly property PopupIcons popupIcons: PopupIcons {
            volume: "\ue767"
            muted: "\ue74f"
            // The player app's while it has no icon, and the album art's while there is none
            app: "\ue8d6"
            cover: "\ue8d6"
            shuffle: "\ue8b1"
            previous: "\uf8ac"
            play: "\uf5b0"
            pause: "\uf8ae"
            next: "\uf8ad"
            repeat: "\ue8ee"
            repeatOne: "\ue8ed"
        }
        property font popupIconFont
        popupIconFont.family: theme.popup.iconFont.family
        popupIconFont.weight: theme.popup.iconFont.weight
        popupIconFont.variableAxes: theme.popup.iconFont.variableAxes
        // Glyphs: the play button's, the other buttons', the player app's when it has no icon, and the one shown
        // without a cover
        property int playIconSize: 20
        property int controlIconSize: 16
        property int appIconSize: 16
        property int coverIconSize: 40
        // The track's title and artist, and the times beside the timeline
        property font trackTitleFont
        trackTitleFont.family: theme.popup.font.family
        trackTitleFont.pixelSize: 15
        trackTitleFont.weight: 600
        property font artistFont
        artistFont.family: theme.popup.font.family
        artistFont.pixelSize: 12
        artistFont.weight: 600
        property font timeFont
        timeFont.family: theme.popup.font.family
        timeFont.pixelSize: 11
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupTertiaryTextColor: theme.colors.textTertiary
        property color popupHoverColor: theme.colors.hover
        // The right-click menu: the theme's, unless set here
        property color menuColor: theme.menu.background
        property color menuBorderColor: theme.menu.border
        property color accentColor: theme.colors.accent
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: media.theme
    }

    readonly property bool dark: theme.dark
    readonly property string edge: bar.edge
    readonly property string label: !hasTrack ? "" : [settings.showTitle ? player.title || player.appName : "",
        settings.showArtist ? player.artist : ""].filter(Boolean).join("  /  ")
    readonly property bool hasTrack: player.available && player.selection.allowPlayback && !!(player.title || player.artist || player.playing)
    readonly property string coverSource: hasTrack && player.thumbnail ? player.thumbnail : ""
    property double manualSessionAt: 0
    property int probeRemaining: 0
    property int probeStepsTaken: 0
    property bool artRefreshing: false
    property string lastArtKey: ""
    property int lastSessionCount: -1
    readonly property var app: audio.apps.find(entry => (player.appId !== "" && entry.appId === player.appId)
        || (player.process !== "" && entry.process.toLowerCase() === player.process.toLowerCase())) ?? null

    function noteManualSession() {
        manualSessionAt = Date.now()
        probeRemaining = 0
        probeStepsTaken = 0
        sessionProbe.stop()
    }

    function stepSession(delta) {
        noteManualSession()
        if (typeof player.switchSession === "function")
            player.selection.choose(delta)
    }

    function probeActiveSession(forceEmptyOnly) {
        if (player.selection.preferred) return
        if (typeof player.switchSession !== "function") return
        const count = player.sessionCount ?? 0
        if (count <= 1) return
        if (player.playing && (player.title || player.artist)) return
        if (forceEmptyOnly && (player.title || player.artist)) return
        if (!forceEmptyOnly && (Date.now() - manualSessionAt) < 4000) return
        probeRemaining = Math.min(count - 1, 6)
        probeStepsTaken = 0
        sessionProbe.restart()
    }

    function refreshArtwork(force) {
        const key = (player.title || "") + "|" + (player.artist || "") + "|" + (player.appId || "") + "|" + (player.thumbnail || "")
        if (!force && key === lastArtKey) return
        lastArtKey = key
        artRefreshing = true
        artRefreshTimer.restart()
    }

    function time(seconds: real): string {
        const total = Math.max(0, Math.floor(seconds))
        const pad = value => String(value).padStart(2, "0")
        const hours = Math.floor(total / 3600)
        const minutes = Math.floor(total % 3600 / 60)
        return hours > 0 ? `${hours}:${pad(minutes)}:${pad(total % 60)}` : `${minutes}:${pad(total % 60)}`
    }

    property Item popupAnchor: media
    readonly property bool playerVisible: popup.visible
    readonly property bool popupOpen: popup.visible
    function placePopup() {
        Shell.placePopup(popup, popupAnchor, bar, "center")
    }

    function togglePopup(origin) {
        popupAnchor = origin ?? media
        if (popup.visible)
            popup.close()
        else {
            audio.refreshApps()
            probeActiveSession(false)
            refreshArtwork(true)
            placePopup()
            popup.open()
        }
    }

    readonly property bool shown: (!settings.hideEmpty || hasTrack) && (!settings.hidePaused || (hasTrack && player.playing))

    implicitWidth: shown ? row.implicitWidth : 0
    implicitHeight: shown ? row.implicitHeight : 0
    visible: shown
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: hasTrack ? `${player.appName}: ${player.title}` : "Nothing playing"
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    Component.onDestruction: popup.hide()

    NowPlaying {
        id: player
        readonly property PreferredPlayer selection: PreferredPlayer { sourcePlayer: player }
        objectName: "media-source"
        positionInterval: popup.visible ? 250 : 1000
        onTitleChanged: media.refreshArtwork(false)
        onArtistChanged: media.refreshArtwork(false)
        onAppIdChanged: media.refreshArtwork(false)
        onSessionCountChanged: {
            const cnt = sessionCount ?? 0
            if (cnt === media.lastSessionCount) return
            media.lastSessionCount = cnt
            if (cnt > 1 && (!playing || (!title && !artist)))
                media.probeActiveSession(false)
        }
        onAvailableChanged: {
            if (!available) media.refreshArtwork(true)
            else if (!title && !artist && !playing && (sessionCount ?? 0) > 1)
                media.probeActiveSession(true)
        }
    }

    Timer {
        id: artRefreshTimer
        interval: 20
        repeat: false
        onTriggered: media.artRefreshing = false
    }

    Timer {
        id: sessionProbe
        interval: 75
        repeat: false
        onTriggered: {
            if (player.selection.preferred || typeof player.switchSession !== "function") return
            if (player.playing && (player.title || player.artist)) {
                media.probeRemaining = 0
                media.probeStepsTaken = 0
                return
            }
            if (media.probeRemaining > 0) {
                media.probeRemaining -= 1
                media.probeStepsTaken += 1
                player.switchSession(1)
                sessionProbe.restart()
            } else if (media.probeStepsTaken > 0) {
                // None of the other sessions are actively playing; step back to original unless original was empty
                if (!player.title && !player.artist && (player.sessionCount ?? 0) > 1) {
                    media.probeStepsTaken = 0
                    return
                }
                const back = -media.probeStepsTaken
                media.probeStepsTaken = 0
                player.switchSession(back)
            }
        }
    }

    AudioOutput { id: audio }

    Connections {
        target: media.Window.window
        function onVisibleChanged() {
            if (!media.Window.window?.visible)
                popup.hide()
        }
        function onXChanged() { if (popup.visible) media.placePopup() }
        function onYChanged() { if (popup.visible) media.placePopup() }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: media.togglePopup()
        onWheel: wheel => {
            const delta = wheel.angleDelta.y || wheel.angleDelta.x
            if (delta !== 0)
                media.stepSession(delta > 0 ? -1 : 1)
        }
    }

    component Transport: Item {
        id: control
        required property string symbol
        required property string actionName
        signal tapped()
        Layout.alignment: Qt.AlignCenter
        implicitWidth: 20
        implicitHeight: 20
        activeFocusOnTab: true
        Accessible.name: actionName
        Accessible.role: Accessible.Button
        Accessible.onPressAction: tapped()
        Keys.onSpacePressed: tapped()
        Keys.onReturnPressed: tapped()
        opacity: enabled ? 1 : 0.4
        Rectangle {
            anchors.fill: parent
            radius: 5
            color: mouse.containsMouse || control.activeFocus ? Qt.alpha(media.settings.textColor, 0.18) : "transparent"
            Text {
                anchors.centerIn: parent
                text: control.symbol
                color: media.settings.textColor
                font.family: media.settings.iconFont.family
                font.pixelSize: 15
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: control.tapped()
        }
    }

    GridLayout {
        id: row
        anchors.centerIn: parent
        columns: media.bar.vertical ? 1 : 5
        columnSpacing: 6
        rowSpacing: 4
        Item {
            Layout.alignment: Qt.AlignCenter
            implicitWidth: media.settings.thumbnailSize
            implicitHeight: implicitWidth
            Image {
                id: thumbnail
                objectName: "media-bar-thumb"
                anchors.fill: parent
                cache: false
                // Keep YASB media art on the GUI thread to avoid a Qt image lock / Python GIL deadlock.
                asynchronous: false
                source: media.settings.showThumbnail && !media.artRefreshing ? media.coverSource : ""
                sourceSize: Qt.size(48, 48)
                fillMode: Image.PreserveAspectCrop
            }
            Text {
                visible: thumbnail.status !== Image.Ready
                anchors.centerIn: parent
                text: media.settings.icon
                color: media.settings.textColor
                font.family: media.settings.iconFont.family
                font.pixelSize: media.settings.iconSize
            }
        }
        Item {
            Layout.alignment: Qt.AlignCenter
            visible: media.hasTrack && media.label !== "" && (!media.bar.vertical || media.settings.verticalTitle)
            implicitWidth: media.bar.vertical ? titleLabel.implicitHeight : titleLabel.width
            implicitHeight: media.bar.vertical ? titleLabel.width : titleLabel.implicitHeight
            Label {
                id: titleLabel
                anchors.centerIn: parent
                width: Math.min(implicitWidth, media.settings.maxLabelWidth)
                rotation: media.bar.vertical ? (media.edge === "left" ? -90 : 90) : 0
                text: media.label
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: media.settings.textColor
                font: media.settings.font
            }
        }
        Transport {
            visible: media.hasTrack && media.settings.controls === "all"
            enabled: player.canPrevious
            symbol: media.settings.popupIcons.previous
            actionName: "Previous"
            onTapped: player.previous()
        }
        Transport {
            visible: media.hasTrack && media.settings.controls !== "none"
            enabled: player.canPlayPause
            symbol: player.playing ? media.settings.popupIcons.pause : media.settings.popupIcons.play
            actionName: player.playing ? "Pause" : "Play"
            onTapped: { media.noteManualSession(); player.playPause() }
        }
        Transport {
            visible: media.hasTrack && media.settings.controls === "all"
            enabled: player.canNext
            symbol: media.settings.popupIcons.next
            actionName: "Next"
            onTapped: player.next()
        }
    }
    Rectangle {
        readonly property real fraction: media.hasTrack && player.duration > 0 ? Math.min(1, Math.max(0, player.position) / player.duration) : 0
        visible: media.settings.showProgress && fraction > 0
        x: media.bar.vertical ? (media.edge === "left" ? parent.width / 2 + 12 : parent.width / 2 - 14) : 0
        y: media.bar.vertical ? 0 : parent.height / 2 + 11
        width: media.bar.vertical ? 2 : parent.width * fraction
        height: media.bar.vertical ? parent.height * fraction : 2
        color: media.settings.textColor
        radius: 1
    }

    component PlayerButton: Item {
        id: button

        property string glyph
        property bool active: false
        property bool primary: false

        signal clicked

        width: 40
        height: 40
        opacity: area.pressed ? 0.5 : 1
        Accessible.role: Accessible.Button
        Accessible.onPressAction: button.clicked()

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: button.primary && button.enabled ? media.settings.popupTextColor : area.containsMouse ? media.settings.popupHoverColor : "transparent"
        }

        Text {
            anchors.centerIn: parent
            text: button.glyph
            font.family: media.settings.popupIconFont.family
            font.weight: media.settings.popupIconFont.weight
            font.variableAxes: media.settings.popupIconFont.variableAxes
            font.pixelSize: button.primary ? media.settings.playIconSize : media.settings.controlIconSize
            color: button.primary && button.enabled ? media.settings.primaryGlyphColor
                : button.active ? media.settings.activeColor : media.settings.popupTextColor
            opacity: button.enabled ? 1 : 0.35
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }
    }

    readonly property Look look: Look {
        theme: media.theme
    }

    MotionPopup {
        id: popup
        title: "Now playing"
        readonly property bool isCompact: media.settings.popupLayout === "compact"
        readonly property int cardWidth: (isCompact ? Math.max(media.settings.popupWidth, 356) : media.settings.popupWidth) + 40
        width: cardWidth + (Skin.popupConnected ? 0 : media.look.shadow)
        height: cards.implicitHeight + (Skin.popupConnected ? 0 : media.look.shadow)
        anchor: media.popupAnchor
        font: media.settings.popupFont
        theme: media.theme
        backdropItem: mainCard.backdropTarget
        onHeightChanged: if (visible) media.placePopup()
        onVisibleChanged: {
            if (!visible) reveal = 0
            else Qt.callLater(media.placePopup)
        }

        Item {
            id: surface

            anchors.fill: parent

            WheelHandler {
                onWheel: event => {
                    const delta = event.angleDelta.y || event.angleDelta.x
                    if (delta !== 0)
                        media.stepSession(delta > 0 ? -1 : 1)
                }
            }

            Column {
                id: cards

                width: popup.cardWidth
                spacing: 14

                Card {
                    id: mainCard
                    look: media.look
                    width: parent.width
                    attachEdge: media.edge
                    spacing: 12

                    Item {
                        id: mediaHeader
                        width: parent.width
                        height: 32

                        Raised {
                            look: media.look
                            width: Math.min(implicitWidth, Math.max(38, parent.width - sessionActions.width - 10))
                            enabled: media.hasTrack
                            image: media.hasTrack ? (media.app?.icon ?? "") : ""
                            label: media.hasTrack ? (player.appName || "Media")
                                : player.selection.blocked ? ("Waiting · " + (player.selection.mediaApp || "App"))
                                : "Nothing playing"
                            onClicked: {
                                player.openApp()
                                popup.close()
                            }
                        }

                        Row {
                            id: sessionActions
                            anchors.right: parent.right
                            anchors.rightMargin: 3
                            spacing: 6

                            Raised {
                                objectName: "media-source-picker"
                                look: media.look; width: 30; height: 32
                                glyph: "\ue8d6"; glyphSize: 13
                                Accessible.name: "Playback and lyrics sources for this session"
                                onClicked: sourceMenu.open()
                                Popup {
                                    id: sourceMenu
                                    objectName: "media-source-menu"
                                    property string mediaRuleDraft: "priority"
                                    property string lyricsRuleDraft: "priority"
                                    property bool customMedia: false
                                    property bool customLyrics: false
                                    property int scanRemaining: 0
                                    readonly property bool scanning: scanRemaining > 0

                                    readonly property var detectedApps: {
                                        const seen = []
                                        const byKey = {}
                                        const pushApp = (name, proc, appId, playing) => {
                                            const cleanName = String(name || "").trim()
                                            const cleanProc = String(proc || "").trim()
                                            const label = cleanName || cleanProc.replace(/\.exe$/i, "")
                                            if (!label) return
                                            const lower = label.toLowerCase()
                                            if (lower === "system sounds" || lower === "windows shell experience host") return
                                            const key = (cleanProc || label).toLowerCase().replace(/\.exe$/, "")
                                            if (byKey[key]) {
                                                if (playing) byKey[key].playing = true
                                                return
                                            }
                                            const entry = {
                                                key: key,
                                                value: label,
                                                label: label,
                                                process: cleanProc,
                                                appId: String(appId || "").trim(),
                                                playing: !!playing
                                            }
                                            byKey[key] = entry
                                            seen.push(entry)
                                        }
                                        if (player.available)
                                            pushApp(player.appName, player.process, player.appId, player.playing)
                                        const stored = LyricsStore.seenApps || []
                                        for (let i = 0; i < stored.length; ++i) {
                                            const s = stored[i]
                                            if (s) pushApp(s.label || s.id, s.process, s.appId, s.playing)
                                        }
                                        const aList = audio.apps
                                        if (aList && typeof aList.length === "number") {
                                            for (let i = 0; i < aList.length; ++i) {
                                                const a = aList[i]
                                                if (a) pushApp(a.name, a.process, a.appId, false)
                                            }
                                        }
                                        return seen
                                    }

                                    function appOptionsFor(isLyrics) {
                                        const out = [{
                                            value: "",
                                            label: isLyrics ? "Follow media player" : "Auto (any active app)",
                                            kind: "auto"
                                        }]
                                        const used = {}
                                        for (let i = 0; i < detectedApps.length; ++i) {
                                            const a = detectedApps[i]
                                            const norm = a.value.toLowerCase()
                                            if (used[norm]) continue
                                            used[norm] = true
                                            out.push({
                                                value: a.value,
                                                label: (a.playing ? "● " : "○ ") + a.label + (a.playing ? " (Playing)" : " (Active)"),
                                                kind: "live"
                                            })
                                        }
                                        for (let i = 0; i < Model.commonMediaApps.length; ++i) {
                                            const p = Model.commonMediaApps[i]
                                            const norm = p.id.toLowerCase()
                                            const matchedDetected = detectedApps.some(d => Model.matchesMediaApp(p.id, d.label, d.appId, d.process))
                                            if (used[norm] || matchedDetected) continue
                                            used[norm] = true
                                            out.push({ value: p.id, label: p.label, kind: "preset" })
                                        }
                                        out.push({ value: "__custom__", label: "Custom app…", kind: "custom" })
                                        return out
                                    }

                                    function indexForValue(opts, val, forceCustom) {
                                        if (forceCustom) return opts.length - 1
                                        const v = String(val || "").trim().toLowerCase()
                                        if (!v) return 0
                                        const idx = opts.findIndex(o => o.kind !== "custom" && o.value.toLowerCase() === v)
                                        return idx >= 0 ? idx : opts.length - 1
                                    }

                                    function isKnown(opts, val) {
                                        const v = String(val || "").trim().toLowerCase()
                                        if (!v) return true
                                        return opts.some(o => o.kind !== "custom" && o.value.toLowerCase() === v)
                                    }

                                    function scanActiveApps() {
                                        if (player.available) LyricsStore.rememberSession(player)
                                        if (typeof audio.refreshApps === "function") audio.refreshApps()
                                        const count = player.available ? Math.max(0, Number(player.sessionCount) || 0) : 0
                                        if (count > 1 && typeof player.switchSession === "function") {
                                            scanRemaining = Math.min(count, 10)
                                            sourceScanTimer.restart()
                                        }
                                    }

                                    Timer {
                                        id: sourceScanTimer
                                        interval: 120
                                        onTriggered: {
                                            if (player.available) LyricsStore.rememberSession(player)
                                            if (sourceMenu.scanRemaining <= 0) return
                                            sourceMenu.scanRemaining -= 1
                                            if (typeof player.switchSession === "function") player.switchSession(1)
                                            if (sourceMenu.scanRemaining > 0) restart()
                                        }
                                    }

                                    readonly property var mediaOptions: appOptionsFor(false)
                                    readonly property var lyricsOptions: appOptionsFor(true)

                                    closePolicy: (mediaCombo.popup.visible || lyricsCombo.popup.visible)
                                        ? Popup.NoAutoClose
                                        : (Popup.CloseOnEscape | Popup.CloseOnPressOutside)
                                    y: parent.height + 4; padding: 12
                                    width: Math.min(340, Math.max(256, mediaHeader.width))
                                    height: fields.implicitHeight + 24
                                    onAboutToShow: {
                                        x = (mediaHeader.width - width) / 2 - parent.mapToItem(mediaHeader, 0, 0).x
                                        if (player.available) LyricsStore.rememberSession(player)
                                        if (typeof audio.refreshApps === "function") audio.refreshApps()
                                        mediaField.text = player.selection.mediaApp
                                        lyricsField.text = player.selection.lyricsApp
                                        mediaRuleDraft = player.selection.mediaRule
                                        lyricsRuleDraft = player.selection.lyricsRule
                                        customMedia = !!mediaField.text && !isKnown(mediaOptions, mediaField.text)
                                        customLyrics = !!lyricsField.text && !isKnown(lyricsOptions, lyricsField.text)
                                    }
                                    onClosed: {
                                        sourceScanTimer.stop()
                                        scanRemaining = 0
                                    }
                                    background: Rectangle { radius: 10; color: media.look.paper; border.width: 2; border.color: media.look.ink }
                                    contentItem: Column {
                                        id: fields; spacing: 8

                                        // Top session hint + scan active Windows apps button
                                        Item {
                                            width: parent.width; height: 22
                                            Text {
                                                anchors { left: parent.left; right: refreshAppsBtn.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                                text: "Session source override"
                                                font: media.look.smallFont; color: media.look.secondary
                                                elide: Text.ElideRight
                                            }
                                            Raised {
                                                id: refreshAppsBtn
                                                objectName: "runtime-scan-apps"
                                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                                look: media.look; width: 24; height: 22
                                                glyph: "\ue72c"; glyphSize: 11
                                                enabled: !sourceMenu.scanning
                                                Accessible.name: "Detect active Windows media apps"
                                                ToolTip.visible: hovered
                                                ToolTip.text: sourceMenu.scanning ? "Scanning active apps…" : "Detect active Windows apps"
                                                ToolTip.delay: 250
                                                onClicked: sourceMenu.scanActiveApps()
                                            }
                                        }

                                        // Playback source header + Priority / Enforce toggle
                                        Item {
                                            width: parent.width; height: 24
                                            Text {
                                                anchors { left: parent.left; right: mediaRuleRow.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                                text: "Playback"
                                                font: media.look.strongFont; color: media.look.text
                                                elide: Text.ElideRight
                                            }
                                            Row {
                                                id: mediaRuleRow
                                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                                spacing: 4
                                                Raised {
                                                    objectName: "runtime-media-rule-priority"
                                                    look: media.look; height: 22; label: "Priority"
                                                    fill: sourceMenu.mediaRuleDraft !== "enforce" ? media.look.yellow : media.look.face
                                                    onClicked: sourceMenu.mediaRuleDraft = "priority"
                                                }
                                                Raised {
                                                    objectName: "runtime-media-rule-enforce"
                                                    look: media.look; height: 22; label: "Enforce"
                                                    fill: sourceMenu.mediaRuleDraft === "enforce" ? media.look.coral : media.look.face
                                                    onClicked: sourceMenu.mediaRuleDraft = "enforce"
                                                }
                                            }
                                        }

                                        BrutCombo {
                                            id: mediaCombo
                                            objectName: "runtime-media-combo"
                                            width: parent.width; height: 32
                                            look: media.look
                                            model: sourceMenu.mediaOptions
                                            currentIndex: sourceMenu.indexForValue(sourceMenu.mediaOptions, mediaField.text, sourceMenu.customMedia)
                                            labelFormatter: item => item?.label ?? ""
                                            Accessible.name: "Preferred playback app"
                                            onActivated: idx => {
                                                const chosen = sourceMenu.mediaOptions[idx]
                                                if (!chosen) return
                                                if (chosen.kind === "custom") {
                                                    sourceMenu.customMedia = true
                                                    mediaField.forceActiveFocus()
                                                } else {
                                                    sourceMenu.customMedia = false
                                                    mediaField.text = chosen.value
                                                }
                                            }
                                        }

                                        BrutField {
                                            id: mediaField
                                            objectName: "runtime-media-source"
                                            visible: sourceMenu.customMedia
                                            width: parent.width; look: media.look
                                            placeholderText: "e.g. Spotify, vlc.exe, AppUserModelId"
                                            Accessible.name: "Custom playback app"
                                        }

                                        // Lyrics source header + Priority / Enforce toggle
                                        Item {
                                            width: parent.width; height: 24
                                            Text {
                                                anchors { left: parent.left; right: lyricsRuleRow.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                                text: "Lyrics"
                                                font: media.look.strongFont; color: media.look.text
                                                elide: Text.ElideRight
                                            }
                                            Row {
                                                id: lyricsRuleRow
                                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                                spacing: 4
                                                Raised {
                                                    objectName: "runtime-lyrics-rule-priority"
                                                    look: media.look; height: 22; label: "Priority"
                                                    fill: sourceMenu.lyricsRuleDraft !== "enforce" ? media.look.yellow : media.look.face
                                                    onClicked: sourceMenu.lyricsRuleDraft = "priority"
                                                }
                                                Raised {
                                                    objectName: "runtime-lyrics-rule-enforce"
                                                    look: media.look; height: 22; label: "Enforce"
                                                    fill: sourceMenu.lyricsRuleDraft === "enforce" ? media.look.coral : media.look.face
                                                    onClicked: sourceMenu.lyricsRuleDraft = "enforce"
                                                }
                                            }
                                        }

                                        BrutCombo {
                                            id: lyricsCombo
                                            objectName: "runtime-lyrics-combo"
                                            width: parent.width; height: 32
                                            look: media.look
                                            model: sourceMenu.lyricsOptions
                                            currentIndex: sourceMenu.indexForValue(sourceMenu.lyricsOptions, lyricsField.text, sourceMenu.customLyrics)
                                            labelFormatter: item => item?.label ?? ""
                                            Accessible.name: "Preferred lyrics app"
                                            onActivated: idx => {
                                                const chosen = sourceMenu.lyricsOptions[idx]
                                                if (!chosen) return
                                                if (chosen.kind === "custom") {
                                                    sourceMenu.customLyrics = true
                                                    lyricsField.forceActiveFocus()
                                                } else {
                                                    sourceMenu.customLyrics = false
                                                    lyricsField.text = chosen.value
                                                }
                                            }
                                        }

                                        BrutField {
                                            id: lyricsField
                                            objectName: "runtime-lyrics-source"
                                            visible: sourceMenu.customLyrics
                                            width: parent.width; look: media.look
                                            placeholderText: "e.g. Spotify, Apple Music, foobar2000"
                                            Accessible.name: "Custom lyrics app"
                                        }

                                        Raised {
                                            visible: !!player.appName && lyricsField.text.trim().toLowerCase() !== player.appName.trim().toLowerCase()
                                            label: "Use " + player.appName + " for lyrics"
                                            width: parent.width; look: media.look
                                            onClicked: {
                                                sourceMenu.customLyrics = !sourceMenu.isKnown(sourceMenu.lyricsOptions, player.appName)
                                                lyricsField.text = player.appName
                                            }
                                        }

                                        Row {
                                            spacing: 6
                                            Raised {
                                                objectName: "apply-media-source"; label: "Apply"; look: media.look; fill: media.look.yellow
                                                onClicked: {
                                                    LyricsStore.runtimeLyrics = lyricsField.text.trim()
                                                    LyricsStore.runtimeMedia = mediaField.text.trim()
                                                    LyricsStore.runtimeMediaRule = sourceMenu.mediaRuleDraft
                                                    LyricsStore.runtimeLyricsRule = sourceMenu.lyricsRuleDraft
                                                    sourceMenu.close()
                                                }
                                            }
                                            Raised {
                                                objectName: "reset-media-source"; label: "Use saved"; look: media.look
                                                onClicked: {
                                                    LyricsStore.runtimeMedia = null
                                                    LyricsStore.runtimeLyrics = null
                                                    LyricsStore.runtimeMediaRule = null
                                                    LyricsStore.runtimeLyricsRule = null
                                                    sourceMenu.close()
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Raised {
                                objectName: "media-prev-session"
                                visible: (player.sessionCount ?? 0) > 1
                                look: media.look
                                implicitWidth: 28; implicitHeight: 32
                                glyph: "\ue76b"; glyphSize: 11
                                Accessible.name: "Previous media source"
                                onClicked: media.stepSession(-1)
                            }
                            Raised {
                                objectName: "media-next-session"
                                visible: (player.sessionCount ?? 0) > 1
                                look: media.look
                                implicitWidth: 28; implicitHeight: 32
                                glyph: "\ue76c"; glyphSize: 11
                                Accessible.name: "Next media source"
                                onClicked: media.stepSession(1)
                            }

                            Raised {
                                visible: media.settings.showLyrics && !mediaLyrics.shown
                                look: media.look
                                implicitWidth: 32; implicitHeight: 32
                                glyph: "\ue721"; glyphSize: 12
                                Accessible.name: "Search lyrics"
                                onClicked: mediaLyrics.openSearch()
                            }

                            Raised {
                                look: media.look
                                enabled: media.hasTrack && media.app !== null
                                glyph: media.app?.muted ? media.settings.popupIcons.muted : media.settings.popupIcons.volume
                                fill: media.app?.muted ? media.look.coral : media.look.face
                                Accessible.name: media.app?.muted ? `Unmute ${player.appName}` : `Mute ${player.appName}`
                                onClicked: audio.setAppMuted(media.app.key, !media.app.muted)
                            }
                        }
                    }

                    // Compact horizontal sticker layout (matches desktop Music card)
                    Item {
                        objectName: "media-compact-layout"
                        visible: popup.isCompact
                        width: parent.width
                        height: 118

                        Item {
                            width: 114; height: 114
                            anchors.verticalCenter: parent.verticalCenter

                            Rectangle { x: 4; y: 4; width: parent.width; height: parent.height; radius: 11; color: media.look.ink }
                            Rectangle {
                                anchors.fill: parent; radius: 11; color: media.look.pink
                                border.width: 2; border.color: media.look.ink
                                Text {
                                    anchors.centerIn: parent; visible: compactArt.status !== Image.Ready
                                    text: media.settings.popupIcons.cover
                                    font.family: media.look.iconFont.family; font.pixelSize: 40
                                    color: media.look.onFill
                                }
                                Item {
                                    anchors.fill: parent; anchors.margins: 2
                                    layer.enabled: true
                                    layer.effect: MultiEffect {
                                        maskEnabled: true
                                        maskSource: compactMask
                                        maskThresholdMin: 0.5
                                        maskSpreadAtMin: 1
                                    }
                                    Image {
                                        id: compactArt
                                        anchors.fill: parent; cache: false; asynchronous: false
                                        source: !media.artRefreshing ? media.coverSource : ""
                                        sourceSize: Qt.size(240, 240); fillMode: Image.PreserveAspectCrop
                                    }
                                    Rectangle { id: compactMask; anchors.fill: parent; radius: 9; visible: false; layer.enabled: true }
                                }
                            }
                        }

                        Column {
                            x: 132; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 132; spacing: 5

                            Text {
                                width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                                text: media.hasTrack ? (player.title || player.appName || "Unknown Title")
                                    : player.selection.blocked ? ("Waiting for " + (player.selection.mediaApp || "selected app"))
                                    : "Nothing playing"
                                font.family: "Segoe UI"; font.pixelSize: 17; font.weight: Font.Black
                                color: media.look.text
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                                text: media.hasTrack ? (player.artist || "")
                                    : player.selection.blocked ? "Playback rule is set to Enforce"
                                    : "Open a media player"
                                font.family: "Segoe UI"; font.pixelSize: 13
                                color: media.look.secondary
                            }

                            // Interactive dotted progress bar (click or drag to seek)
                            Item {
                                id: dotBar
                                readonly property real ratio: media.hasTrack && player.duration > 0
                                    ? Math.min(1, Math.max(0, player.position / player.duration)) : 0
                                readonly property int dotCount: 21
                                width: parent.width; height: 22

                                Row {
                                    anchors.fill: parent; spacing: 3
                                    Repeater {
                                        model: dotBar.dotCount
                                        delegate: Rectangle {
                                            required property int index
                                            width: Math.max(3, (dotBar.width - (dotBar.dotCount - 1) * 3) / dotBar.dotCount)
                                            radius: 4
                                            height: Math.min(dotBar.dotCount - 1, Math.floor(dotBar.ratio * dotBar.dotCount)) === index ? 18 : 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: media.look.text
                                            opacity: index / dotBar.dotCount <= dotBar.ratio ? 1 : 0.22
                                            Behavior on height { NumberAnimation { duration: Motion.ms(140) } }
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: media.hasTrack && player.canSeek && player.duration > 0
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onPressed: mouse => player.seek(Math.max(0, Math.min(1, mouse.x / width)) * player.duration)
                                    onPositionChanged: mouse => {
                                        if (pressed) player.seek(Math.max(0, Math.min(1, mouse.x / width)) * player.duration)
                                    }
                                }
                            }

                            Item {
                                width: parent.width; height: 34
                                Text {
                                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                                    text: media.time(media.hasTrack ? player.position : 0)
                                    font: media.look.smallFont; color: media.look.secondary
                                }
                                Row {
                                    anchors.centerIn: parent; spacing: 8
                                    Raised {
                                        look: media.look; width: 34; height: 34
                                        glyph: media.settings.popupIcons.previous; glyphSize: 13
                                        enabled: media.hasTrack && player.canPrevious; Accessible.name: "Previous"
                                        onClicked: player.previous()
                                    }
                                    Raised {
                                        look: media.look; width: 42; height: 34; fill: media.look.yellow
                                        glyph: (media.hasTrack && player.playing) ? media.settings.popupIcons.pause : media.settings.popupIcons.play; glyphSize: 15
                                        enabled: media.hasTrack && player.canPlayPause; Accessible.name: (media.hasTrack && player.playing) ? "Pause" : "Play"
                                        onClicked: { media.noteManualSession(); player.playPause() }
                                    }
                                    Raised {
                                        look: media.look; width: 34; height: 34
                                        glyph: media.settings.popupIcons.next; glyphSize: 13
                                        enabled: media.hasTrack && player.canNext; Accessible.name: "Next"
                                        onClicked: player.next()
                                    }
                                }
                                Text {
                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    text: media.time(media.hasTrack ? player.duration : 0)
                                    font: media.look.smallFont; color: media.look.secondary
                                }
                            }
                        }
                    }

                    // Classic vertical sticker cover
                    Item {
                        visible: !popup.isCompact
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: media.settings.showLyrics ? 116 : media.settings.imageSize + 40
                        height: width

                        Rectangle {
                            x: 5
                            y: 5
                            width: parent.width
                            height: parent.height
                            radius: 12
                            color: media.look.ink
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: media.look.pink

                            Text {
                                anchors.centerIn: parent
                                visible: art.status !== Image.Ready
                                text: media.settings.popupIcons.cover
                                font.family: media.look.iconFont.family
                                font.pixelSize: media.settings.coverIconSize
                                color: media.look.onFill
                            }
                        }

                        Item {
                            anchors.fill: parent
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: coverMask
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1
                            }

                            Image {
                                id: art
                                objectName: "media-popup-art"

                                anchors.fill: parent
                                cache: false
                                // Keep YASB media art on the GUI thread to avoid a Qt image lock / Python GIL deadlock.
                                asynchronous: false
                                source: !media.artRefreshing ? media.coverSource : ""
                                sourceSize: Qt.size(width * 2, height * 2)
                                fillMode: Image.PreserveAspectCrop
                            }

                            Rectangle {
                                id: coverMask

                                anchors.fill: parent
                                radius: 12
                                visible: false
                                layer.enabled: true
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: "transparent"
                            border.width: 2
                            border.color: media.look.ink
                        }
                    }

                    Column {
                        visible: !popup.isCompact
                        width: parent.width
                        spacing: 2

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: media.hasTrack ? (player.title || player.appName || "Unknown Title")
                                : player.selection.blocked ? ("Waiting for " + (player.selection.mediaApp || "selected app"))
                                : "Nothing playing"
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font: media.look.titleFont
                            color: media.look.text
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: media.hasTrack ? (player.artist || "")
                                : player.selection.blocked ? "Playback rule is set to Enforce"
                                : ""
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font: media.look.smallFont
                            color: media.look.secondary
                        }
                    }

                    BrutSlider {
                        id: timeline
                        visible: !popup.isCompact
                        width: parent.width
                        look: media.look
                        fill: media.look.pink
                        from: 0
                        to: Math.max(media.hasTrack ? player.duration : 0, 1)
                        enabled: media.hasTrack && player.canSeek && player.duration > 0
                        onPressedChanged: {
                            if (!pressed)
                                player.seek(value)
                        }
                        Accessible.name: "Position"
                    }

                    Binding {
                        target: timeline
                        property: "value"
                        value: media.hasTrack && player.duration > 0 ? Math.min(Math.max(0, player.position), player.duration) : 0
                        when: !timeline.pressed
                    }

                    Item {
                        visible: !popup.isCompact
                        width: parent.width
                        height: 14

                        Text {
                            text: media.time(media.hasTrack && player.duration > 0 ? Math.min(timeline.pressed ? timeline.value : player.position, player.duration) : 0)
                            font: media.look.smallFont
                            color: media.look.secondary
                        }

                        Text {
                            anchors.right: parent.right
                            text: media.time(media.hasTrack ? player.duration : 0)
                            font: media.look.smallFont
                            color: media.look.secondary
                        }
                    }

                    Row {
                        visible: !popup.isCompact
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 12

                        Raised {
                            anchors.verticalCenter: parent.verticalCenter
                            look: media.look
                            implicitWidth: 38
                            implicitHeight: 38
                            glyph: media.settings.popupIcons.shuffle
                            enabled: media.hasTrack && player.canShuffle
                            fill: media.hasTrack && player.shuffle ? media.look.accent : media.look.face
                            Accessible.name: player.shuffle ? "Shuffle on" : "Shuffle"
                            onClicked: player.toggleShuffle()
                        }

                        Raised {
                            anchors.verticalCenter: parent.verticalCenter
                            look: media.look
                            implicitWidth: 42
                            implicitHeight: 42
                            glyph: media.settings.popupIcons.previous
                            glyphSize: 15
                            enabled: media.hasTrack && player.canPrevious
                            Accessible.name: "Previous"
                            onClicked: player.previous()
                        }

                        Raised {
                            look: media.look
                            implicitWidth: 54
                            implicitHeight: 54
                            radius: 14
                            fill: media.look.yellow
                            glyph: (media.hasTrack && player.playing) ? media.settings.popupIcons.pause : media.settings.popupIcons.play
                            glyphSize: 20
                            enabled: media.hasTrack && player.canPlayPause
                            Accessible.name: (media.hasTrack && player.playing) ? "Pause" : "Play"
                            onClicked: { media.noteManualSession(); player.playPause() }
                        }

                        Raised {
                            anchors.verticalCenter: parent.verticalCenter
                            look: media.look
                            implicitWidth: 42
                            implicitHeight: 42
                            glyph: media.settings.popupIcons.next
                            glyphSize: 15
                            enabled: media.hasTrack && player.canNext
                            Accessible.name: "Next"
                            onClicked: player.next()
                        }

                        Raised {
                            anchors.verticalCenter: parent.verticalCenter
                            look: media.look
                            implicitWidth: 38
                            implicitHeight: 38
                            glyph: player.repeat === "track" ? media.settings.popupIcons.repeatOne : media.settings.popupIcons.repeat
                            enabled: media.hasTrack && player.canRepeat
                            fill: media.hasTrack && player.repeat !== "none" ? media.look.accent : media.look.face
                            Accessible.name: `Repeat: ${player.repeat}`
                            onClicked: player.cycleRepeat()
                        }
                    }

                    RowLayout {
                        id: volumeRow
                        objectName: "media-volume-row"
                        width: parent.width
                        visible: media.hasTrack && media.app !== null
                        spacing: 10

                        Text {
                            text: media.settings.popupIcons.volume
                            font.family: media.look.iconFont.family
                            font.pixelSize: 15
                            color: media.look.text
                        }

                        BrutSlider {
                            Layout.fillWidth: true
                            look: media.look
                            fill: media.look.green
                            from: 0
                            to: 100
                            value: media.app?.volume ?? 0
                            onMoved: audio.setAppVolume(media.app.key, Math.round(value))
                            Accessible.name: `${player.appName} volume`
                        }
                    }

                    LyricsPanel {
                        id: mediaLyrics
                        objectName: "media-popup-lyrics"
                        width: parent.width
                        maxHeight: 172
                        height: preferredHeight
                        visible: media.settings.showLyrics && (shown || searchOpen)
                        fetch: media.settings.showLyrics && popup.visible && (media.hasTrack || !!mediaLyrics.preferredApp)
                        mediaPlayer: media.currentPlayer; ink: media.look.text
                    }
                }
            }
        }
    }
}
