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
    readonly property bool playing: playback.playing
    readonly property bool canPrevious: playback.canPrevious
    readonly property bool canPlayPause: playback.canPlayPause
    readonly property bool canNext: playback.canNext
    function previous() { playback.previous() }
    function playPause() { playback.playPause() }
    function next() { playback.next() }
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
            sourceSize: Qt.size(240,240); source: playback.thumbnail || ""; clip: true
        }
    }
    Column {
        x: 148; y: 15; width: 225; spacing: 4
        Text {
            text: playback.title || playback.appName || "Nothing playing"
            font.family: "Segoe UI"; font.pixelSize: 17; font.bold: true; color: music.ink
            width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
        }
        Text {
            text: playback.artist || "Start playback in a media app"
            font.family: "Segoe UI"; font.pixelSize: 13; color: music.ink; opacity: 0.78
            width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
        }
        Row {
            spacing: 3; height: 23
            Repeater {
                model: 21
                delegate: Rectangle {
                    required property int index
                    readonly property real ratio: playback.duration > 0 ? playback.position/playback.duration : 0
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
            Text { text: music.clock(playback.position); width: 40; font: kit.smallFont; color: music.ink; anchors.verticalCenter: parent.verticalCenter }
            Repeater {
                model: 3
                delegate: Raised {
                    required property int index
                    objectName: "music-control-" + index
                    look: kit; width: index === 1 ? 41 : 34; height: 34
                    glyph: index === 0 ? "\ue892" : index === 2 ? "\ue893" : playback.playing ? "\ue769" : "\ue768"
                    fill: index === 1 ? kit.yellow : kit.face
                    Accessible.name: ["Previous", playback.playing ? "Pause" : "Play", "Next"][index]
                    enabled: [playback.canPrevious, playback.canPlayPause, playback.canNext][index]
                    onClicked: if (index === 0) playback.previous(); else if (index === 2) playback.next(); else playback.playPause()
                }
            }
            Text { text: music.clock(playback.duration); font: kit.smallFont; color: music.ink; anchors.verticalCenter: parent.verticalCenter }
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
        mediaPlayer: playback; ink: music.ink; fetch: music.showLyrics && music.visible
    }
}
