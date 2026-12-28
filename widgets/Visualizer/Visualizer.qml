pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import Yasb.Bar

Item {
    id: wave
    required property BarBase bar
    readonly property QtObject settings: QtObject {
        property string style: "wave"
        property int length: 84
        property int sensitivity: 50
        property int framerate: 24
        property bool hideIdle: true
        property bool hideNoMedia: false
        property int idleAfter: 2000
        property color textColor: wave.bar.theme.colors.text
    }
    readonly property bool hasMedia: mediaState.available && mediaState.playing && !!(mediaState.title || mediaState.artist || mediaState.playing)
    readonly property bool popupOpen: !!(standalone.item?.popupOpen)
    readonly property bool shown: (!settings.hideIdle || audio.playing)
        && (!settings.hideNoMedia || hasMedia)
    implicitWidth: shown ? (bar.vertical ? 22 : settings.length) : 0
    implicitHeight: shown ? (bar.vertical ? settings.length : 22) : 0
    visible: shown
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Audio visualizer · Now playing"
    Accessible.onPressAction: togglePlayer()
    Keys.onReturnPressed: togglePlayer()
    Keys.onSpacePressed: togglePlayer()

    // Reuse the player's session and popup when it already lives on this bar.
    function togglePlayer() {
        for (const slot of bar.slots) {
            for (const loader of slot.content.children) {
                if (loader.modelData?.name === "Media" && loader.item?.togglePopup) {
                    loader.item.togglePopup(wave)
                    return
                }
            }
        }
        if (!standalone.item) standalone.setSource(Qt.resolvedUrl("../Media/Media.qml"), {bar: bar})
        standalone.item?.togglePopup(wave)
    }
    Loader { id: standalone; objectName: "standalone-player"; visible: false }
    NowPlaying {
        id: mediaState
        objectName: "visualizer-media"
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: wave.togglePlayer()
    }
    AudioLevels {
        id: audio
        objectName: "visualizer-audio"
        source: "auto"
        bands: Math.round(wave.settings.length / 4)
        stereo: false
        monoChannel: "average"
        sensitivity: wave.settings.sensitivity
        smoothness: 78
        autoGain: true
        freqMin: 50
        freqMax: 12000
        framerate: wave.settings.framerate
        idleAfter: wave.settings.idleAfter
        // Keep detecting playback while the idle widget takes no space.
        running: wave.bar.visible
        onLevelsChanged: if (wave.visible) trace.requestPaint()
    }
    Canvas {
        id: trace
        anchors.centerIn: parent
        width: wave.settings.length
        height: 22
        rotation: wave.bar.vertical ? 90 : 0
        property color ink: wave.settings.textColor
        property string mode: wave.settings.style
        onInkChanged: requestPaint()
        onModeChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            if (!wave.visible) return
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.strokeStyle = ink
            ctx.fillStyle = ink
            ctx.lineWidth = 2
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            const values = audio.levels
            const count = audio.bands
            const mid = height / 2
            ctx.beginPath()
            ctx.moveTo(0, mid)
            for (let i = 0; i < count; ++i) {
                const x = (i + 0.5) * width / count
                const h = Math.max(1, Math.min(1, values[i] ?? 0) * (mid - 1))
                if (mode === "bars") ctx.fillRect(x - 1, mid - h, 2, 2 * h)
                else if (mode === "dots") {
                    for (let j = 0; j <= h; j += 4) {
                        ctx.fillRect(x - 1, mid + j - 1, 2, 2)
                        if (j) ctx.fillRect(x - 1, mid - j - 1, 2, 2)
                    }
                } else ctx.lineTo(x, mid + (i % 2 ? h : -h))
            }
            if (mode === "wave") {
                ctx.lineTo(width, mid)
                ctx.stroke()
            }
        }
    }
}
