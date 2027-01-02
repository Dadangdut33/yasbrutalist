pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import "../../shell/BrutKit"
import "../../shell/BrutSkin"

Item {
    id: music
    required property bool showLyrics
    required property color ink
    Look { id: kit }
    NowPlaying {
        id: playback
        readonly property PreferredPlayer selection: PreferredPlayer { sourcePlayer: playback }
        positionInterval: 500
        objectName: "music-session"
    }
    readonly property bool hasTrack: playback.available && playback.selection.allowPlayback && !!(playback.title || playback.artist || playback.playing)
    readonly property bool playing: hasTrack && playback.playing
    readonly property bool canPrevious: hasTrack && playback.canPrevious
    readonly property bool canPlayPause: hasTrack && playback.canPlayPause
    readonly property bool canNext: hasTrack && playback.canNext
    function previous() { if (hasTrack) playback.previous() }
    function playPause() { if (hasTrack) playback.playPause() }
    function next() { if (hasTrack) playback.next() }
    function clock(v) {
        const n = Math.max(0, Math.floor(v || 0))
        return Math.floor(n/60) + ":" + String(n%60).padStart(2,"0")
    }
    Rectangle {
        x: 19; y: 20; width: 114; height: 114; radius: 11; color: kit.ink
    }
    Rectangle {
        x: 15; y: 16; width: 114; height: 114; radius: 11; color: kit.pink
        border.width: 2; border.color: kit.ink
        Text { anchors.centerIn: parent; text: "\ue8d6"; font.family: kit.iconFont.family; font.pixelSize: 42; color: kit.onFill }
        Image {
            anchors.fill: parent; anchors.margins: 5; fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(240,240); source: music.hasTrack ? (playback.thumbnail || "") : ""; clip: true
        }
    }
    Column {
        x: 148; y: 15; width: 225; spacing: 4
        Text {
            text: music.hasTrack ? (playback.title || playback.appName || "Nothing playing")
                : playback.selection.blocked ? ("Waiting for " + (playback.selection.mediaApp || "selected app"))
                : "Nothing playing"
            font.family: "Segoe UI"; font.pixelSize: 17; font.bold: true; color: music.ink
            width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
        }
        Text {
            text: music.hasTrack ? (playback.artist || "Start playback in a media app")
                : playback.selection.blocked ? "Playback rule is set to Enforce"
                : "Start playback in a media app"
            font.family: "Segoe UI"; font.pixelSize: 13; color: music.ink; opacity: 0.78
            width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
        }
        Row {
            spacing: 3; height: 23
            Repeater {
                model: 21
                delegate: Rectangle {
                    required property int index
                    readonly property real ratio: music.hasTrack && playback.duration > 0 ? playback.position/playback.duration : 0
                    width: 7.8; radius: 4
                    height: Math.floor(ratio * 21) === index ? 18 : 8
                    anchors.verticalCenter: parent.verticalCenter
                    color: music.ink; opacity: index/21 <= ratio ? 1 : 0.22
                    Behavior on height { NumberAnimation { duration: Motion.ms(170) } }
                }
            }
        }
        Row {
            spacing: 8
            Text { text: music.clock(music.hasTrack ? playback.position : 0); width: 40; font: kit.smallFont; color: music.ink; anchors.verticalCenter: parent.verticalCenter }
            Repeater {
                model: 3
                delegate: Raised {
                    required property int index
                    objectName: "music-control-" + index
                    look: kit; width: index === 1 ? 41 : 34; height: 34
                    glyph: index === 0 ? "\ue892" : index === 2 ? "\ue893" : music.playing ? "\ue769" : "\ue768"
                    fill: index === 1 ? kit.yellow : kit.face
                    Accessible.name: ["Previous", music.playing ? "Pause" : "Play", "Next"][index]
                    enabled: [music.canPrevious, music.canPlayPause, music.canNext][index]
                    onClicked: if (index === 0) music.previous(); else if (index === 2) music.next(); else music.playPause()
                }
            }
            Text { text: music.clock(music.hasTrack ? playback.duration : 0); font: kit.smallFont; color: music.ink; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    LyricsPanel {
        id: lyrics
        objectName: "music-lyrics"
        x: 18; y: 144; width: 356
        maxHeight: 148
        height: preferredHeight
        inlineSearch: false
        visible: music.showLyrics && (shown || searchOpen)
        mediaPlayer: playback; ink: music.ink; fetch: music.showLyrics && music.visible && (music.hasTrack || !!lyrics.preferredApp)
    }
}
