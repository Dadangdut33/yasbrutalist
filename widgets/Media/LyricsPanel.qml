pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../BrutSkin"
import Yasb
import "../BrutShell"
import "../BrutShell/Model.js" as Model

// Text-only lookup. The parent opts in before any request is scheduled.
Item {
    id: lyrics
    required property var player
    required property color ink
    required property bool fetch
    readonly property string clientVersion: {
        try { return JSON.parse(FileStore.read(Qt.resolvedUrl("../../manifest.json"))).shellVersion || "dev" }
        catch (_) { return "dev" }
    }
    property var lines: []
    property string plain: ""
    property string status: ""
    property var request: null
    property string loaded: ""
    readonly property var config: Model.lyricsSettings(Shell.state)
    readonly property string track: JSON.stringify([player.title, player.artist, player.albumTitle, Math.round(player.duration || 0),
        config.source, config.folder, config.allowPlain])
    readonly property real playhead: (player.position || 0) + config.offset / 1000
    readonly property real fraction: {
        const start = lines[current]?.at
        const end = lines[current + 1]?.at ?? player.duration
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
        const out = []
        for (const row of String(text || "").split(/\r?\n/)) {
            const value = row.replace(/\[[^\]]+\]/g, "").trim()
            if (!value) continue
            const re = /\[(\d+):(\d+(?:\.\d+)?)\]/g
            let m
            while ((m = re.exec(row)) !== null) out.push({at: Number(m[1])*60 + Number(m[2]), value})
        }
        return out.sort((a,b) => a.at - b.at)
    }
    function stop() {
        delay.stop()
        timeout.stop()
        const old = request
        request = null
        if (old) old.abort()
    }
    function update() {
        stop()
        if (!fetch) return
        if (track === loaded && config.source !== "local") return
        loaded = ""
        lines = []
        plain = ""
        if (!player.available || !player.title || (!player.artist && config.source !== "local")) { status = "Waiting for track details"; return }
        status = "Looking up lyrics…"
        delay.restart()
    }
    function acceptLyrics(synced, fallback, instrumental) {
        lines = parse(synced)
        plain = !lines.length && config.allowPlain ? String(fallback || "") : ""
        status = lines.length || plain ? "" : instrumental ? "Instrumental" : fallback && !config.allowPlain ? "No timed lyrics" : "No lyrics found"
        loaded = track
    }
    function localFileNames() {
        const clean = name => String(name || "").replace(/[\\/:*?"<>|\x00-\x1f]/g, "_").trim()
        const title = clean(player.title) + ".lrc"
        return player.artist ? [clean(player.artist) + " - " + title, title] : [title]
    }
    function lookup() {
        if (!fetch || !player.title) return
        if (config.source === "local") {
            if (!config.folder) { status = "Choose a folder in Lyrics settings"; return }
            const dir = config.folder.replace(/[\\/]+$/, "")
            for (const name of localFileNames()) {
                const path = dir + "/" + name
                if (!FileStore.exists(path)) continue
                const raw = FileStore.read(path)
                if (raw) { acceptLyrics(raw, raw, false); return }
            }
            status = "No local lyrics found"
            return
        }
        if (!player.artist) return
        const key = track
        let query = "track_name=" + encodeURIComponent(player.title) + "&artist_name=" + encodeURIComponent(player.artist)
        if (player.albumTitle) query += "&album_name=" + encodeURIComponent(player.albumTitle)
        if (player.duration > 0) query += "&duration=" + Math.round(player.duration)
        const xhr = new XMLHttpRequest()
        request = xhr
        const method = config.source === "cached" ? "get-cached" : "get"
        xhr.open("GET", "https://lrclib.net/api/" + method + "?" + query)
        xhr.setRequestHeader("X-User-Agent", "Yasbrutalist " + clientVersion + " (https://github.com/Dadangdut33/yasbrutalist)")
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE || lyrics.request !== xhr || lyrics.track !== key) return
            lyrics.request = null
            timeout.stop()
            lyrics.status = xhr.status === 404 ? "No lyrics found" : "Lyrics unavailable"
            if (xhr.status !== 200) return
            try {
                const data = JSON.parse(xhr.responseText)
                lyrics.acceptLyrics(data.syncedLyrics, data.plainLyrics, data.instrumental)
            } catch (_) {}
        }
        timeout.restart()
        xhr.send()
    }
    Connections {
        target: lyrics.player
        function onAvailableChanged() { lyrics.update() }
    }
    onTrackChanged: update()
    onFetchChanged: update()
    Component.onCompleted: update()
    Component.onDestruction: stop()
    Timer { id: delay; interval: 550; onTriggered: lyrics.lookup() }
    Timer { id: timeout; interval: 9500; onTriggered: { lyrics.stop(); lyrics.status = "Lyrics request timed out" } }
    ListView {
        id: timeline
        objectName: "lyrics-timeline"
        anchors.fill: parent
        visible: count > 0
        interactive: false
        clip: true
        model: lyrics.lines
        currentIndex: lyrics.current
        readonly property real rowHeight: Math.max(38, height / 3)
        preferredHighlightBegin: (height - rowHeight) / 2
        preferredHighlightEnd: preferredHighlightBegin + rowHeight
        highlightRangeMode: ListView.StrictlyEnforceRange
        highlightMoveDuration: Motion.ms(260)
        highlightMoveVelocity: -1
        delegate: Item {
            id: row
            required property int index
            required property var modelData
            readonly property bool activeLine: index === lyrics.current
            width: timeline.width; height: timeline.rowHeight
            opacity: activeLine ? 1 : 0.52
            Behavior on opacity { NumberAnimation { duration: Motion.ms(180) } }
            Text {
                id: lineText
                anchors.centerIn: parent
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: row.modelData.value; color: lyrics.ink
                font.family: "Segoe UI"; font.bold: true; font.pixelSize: 14
                textFormat: Text.PlainText; wrapMode: Text.Wrap
                maximumLineCount: timeline.rowHeight >= 40 ? 2 : 1
                elide: Text.ElideRight
            }
            Rectangle {
                visible: row.activeLine && lyrics.config.underline && lyrics.fraction > 0
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: Math.min(lineText.paintedWidth, parent.width)
                height: 2; radius: 1; color: Qt.alpha(lyrics.ink, 0.15)
                Rectangle {
                    width: parent.width * (row.activeLine ? lyrics.fraction : 0)
                    height: parent.height; radius: 1; color: lyrics.ink
                    Behavior on width { NumberAnimation { duration: Motion.ms(180) } }
                }
            }
        }
    }
    Flickable {
        id: scroll; anchors.fill: parent; visible: !lyrics.lines.length; clip: true
        contentHeight: Math.max(height, verse.implicitHeight)
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        Text {
            id: verse
            width: parent.width; height: Math.max(implicitHeight, lyrics.height)
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: lyrics.plain || lyrics.status; wrapMode: Text.Wrap; textFormat: Text.PlainText
            color: lyrics.ink; font.family: "Segoe UI"; font.pixelSize: 14; font.bold: true
            onTextChanged: scroll.contentY = 0
        }
    }
}
