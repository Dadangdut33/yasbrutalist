pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../BrutSkin"

// Text-only lookup. The parent opts in before any request is scheduled.
Item {
    id: lyrics
    required property var player
    required property color ink
    required property bool fetch
    property var lines: []
    property string plain: ""
    property string status: ""
    property var request: null
    property string loaded: ""
    readonly property string track: JSON.stringify([player.title, player.artist, player.albumTitle])
    readonly property int current: {
        let lo = 0, hi = lines.length
        while (lo < hi) {
            const mid = (lo + hi) >> 1
            if (lines[mid].at <= player.position) lo = mid + 1
            else hi = mid
        }
        return Math.max(0, lo - 1)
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
        if (track === loaded) return
        loaded = ""
        lines = []
        plain = ""
        if (!fetch || !player.available || !player.title || !player.artist) { status = "Waiting for track details"; return }
        status = "Looking up lyrics…"
        delay.restart()
    }
    function lookup() {
        if (!fetch || !player.title || !player.artist) return
        const key = track
        let query = "track_name=" + encodeURIComponent(player.title) + "&artist_name=" + encodeURIComponent(player.artist)
        if (player.albumTitle) query += "&album_name=" + encodeURIComponent(player.albumTitle)
        if (player.duration > 0) query += "&duration=" + Math.round(player.duration)
        const xhr = new XMLHttpRequest()
        request = xhr
        xhr.open("GET", "https://lrclib.net/api/get?" + query)
        xhr.setRequestHeader("X-User-Agent", "Yasbrutalist (https://github.com/Dadangdut33/yasbrutalist)")
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE || lyrics.request !== xhr || lyrics.track !== key) return
            lyrics.request = null
            timeout.stop()
            lyrics.status = xhr.status === 404 ? "No lyrics found" : "Lyrics unavailable"
            if (xhr.status !== 200) return
            try {
                const data = JSON.parse(xhr.responseText)
                lyrics.lines = lyrics.parse(data.syncedLyrics)
                lyrics.plain = lyrics.lines.length ? "" : (data.plainLyrics || "")
                lyrics.status = data.instrumental ? "Instrumental" : "No lyrics found"
                lyrics.loaded = key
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
    Column {
        width: parent.width; anchors.verticalCenter: parent.verticalCenter
        visible: lyrics.lines.length > 0
        Repeater {
            model: 3
            delegate: Text {
                required property int index
                width: lyrics.width; height: lyrics.height * (index === 1 ? 0.44 : 0.28)
                verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter
                text: lyrics.lines[lyrics.current + index - 1]?.value ?? ""
                color: lyrics.ink; opacity: index === 1 ? 1 : 0.55
                font.family: "Segoe UI"; font.bold: true; font.pixelSize: index === 1 ? 15 : 12
                textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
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
