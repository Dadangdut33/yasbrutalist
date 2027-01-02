pragma ComponentBehavior: Bound
import QtQuick
import "../../../../../widgets/Visualizer/SpectrumDraw.js" as SpectrumDraw

// Faithful live preview using the exact same canvas renderer and orientation as Visualizer.qml.
Item {
    id: root
    required property var preview

    readonly property string style: String(preview.opt("style", "wave"))
    readonly property int count: Math.max(4, Math.min(128, Number(preview.opt("barCount", 21)) || 21))
    readonly property int rawLength: Math.max(32, Math.min(600, Number(preview.opt("length", 84)) || 84))
    readonly property int span: preview.vertical
        ? (preview.compact ? Math.max(48, Math.min(76, rawLength)) : Math.max(56, Math.min(140, rawLength)))
        : (preview.compact ? Math.max(56, Math.min(120, rawLength)) : Math.max(56, Math.min(260, rawLength)))
    readonly property int bandThick: 20
    readonly property var sampleLevels: [
        0.06, 0.22, 0.64, 0.92, 0.36, 0.12, 0.44, 0.85,
        1.00, 0.52, 0.18, 0.08, 0.48, 0.82, 0.34, 0.14,
        0.60, 0.94, 0.28, 0.10, 0.46, 0.76, 0.24, 0.09,
        0.56, 0.86, 0.32, 0.16, 0.40, 0.20, 0.10, 0.05
    ]

    implicitWidth: preview.vertical ? bandThick : span
    implicitHeight: preview.vertical ? span : bandThick

    Canvas {
        id: graph
        objectName: "visualizer-preview-canvas"
        anchors.centerIn: parent
        width: root.span
        height: root.bandThick
        rotation: root.preview.vertical ? 90 : 0
        readonly property string mode: root.style
        readonly property int bars: root.count
        readonly property color ink: root.preview.chipFg

        onAvailableChanged: if (available) requestPaint()
        onModeChanged: requestPaint()
        onBarsChanged: requestPaint()
        onInkChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            SpectrumDraw.paint(ctx, width, height, root.sampleLevels, mode, bars, ink)
        }
    }
}
