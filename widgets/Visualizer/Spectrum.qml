pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import Yasb
import "SpectrumDraw.js" as SpectrumDraw

Canvas {
    id: graph
    required property var options
    required property color ink
    property bool listening: visible
    readonly property bool playing: audio.playing
    readonly property string mode: options.style ?? "wave"
    readonly property int rate: Math.max(1, Math.min(240, options.framerate || Math.round(Screen.refreshRate || 60)))
    readonly property int count: Math.max(4, Math.min(128, options.barCount ?? 21))

    AudioLevels {
        id: audio
        objectName: "visualizer-audio"
        source: "auto"
        bands: graph.count
        stereo: false
        monoChannel: "average"
        sensitivity: graph.options.sensitivity ?? 65
        smoothness: graph.options.smoothness ?? 32
        autoGain: graph.options.autoGain ?? true
        freqMin: 45
        freqMax: 14000
        framerate: graph.rate
        idleAfter: graph.options.idleAfter ?? 2000
        running: graph.listening
        onLevelsChanged: if (graph.visible) graph.requestPaint()
    }

    onAvailableChanged: if (available) requestPaint()
    onInkChanged: requestPaint()
    onModeChanged: requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        SpectrumDraw.paint(ctx, width, height, Array.from(audio.levels ?? []), mode, count, ink)
    }
}
