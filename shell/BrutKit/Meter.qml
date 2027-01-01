pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

// All meters keep their labels upright. A ring surrounds the metric glyph.
GridLayout {
    id: meter
    required property bool vertical
    required property string mode
    required property string glyph
    required property string name
    required property real percent
    required property color ink
    required property font iconFont
    required property font labelFont
    required property var samples
    property string label: valid ? Math.round(percent) + "%" : "N/A"
    readonly property bool valid: isFinite(percent) && percent >= 0
    readonly property bool ring: mode.startsWith("ring")
    readonly property bool graph: mode.startsWith("graph")

    columns: vertical ? 1 : 3
    rowSpacing: 2
    columnSpacing: 5
    Accessible.name: name + " " + label

    Item {
        Layout.alignment: Qt.AlignCenter
        implicitWidth: meter.ring ? 24 : icon.implicitWidth
        implicitHeight: meter.ring ? 24 : icon.implicitHeight
        visible: meter.mode !== "text" && meter.mode !== "value only"
        Canvas {
            id: circle
            anchors.fill: parent
            visible: meter.ring
            property real fraction: meter.valid ? Math.min(1, meter.percent / 100) : 0
            property color stroke: meter.ink
            onStrokeChanged: requestPaint()
            onFractionChanged: if (visible) requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                ctx.lineWidth = 3
                ctx.strokeStyle = stroke
                for (const part of [1, fraction]) {
                    ctx.globalAlpha = part === 1 && fraction !== 1 ? 0.22 : 1
                    ctx.beginPath()
                    ctx.arc(12, 12, 10, -Math.PI / 2, (2 * part - 0.5) * Math.PI)
                    ctx.stroke()
                }
            }
        }
        Text {
            id: icon
            anchors.centerIn: parent
            text: meter.valid ? meter.glyph : "?"
            font.family: meter.valid ? meter.iconFont.family : meter.labelFont.family
            font.pixelSize: meter.ring ? 12 : 15
            color: meter.ink
        }
    }
    Canvas {
        Layout.alignment: Qt.AlignCenter
        implicitWidth: meter.vertical ? 24 : 44
        implicitHeight: 18
        visible: meter.graph
        property var values: meter.samples
        property color stroke: meter.ink
        onValuesChanged: if (visible) requestPaint()
        onStrokeChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.fillStyle = stroke
            const n = Math.floor(width / 3)
            for (let i = 0; i < n && i < values.length; i++) {
                const h = Math.max(2, Math.round(height * values[values.length - i - 1] / 100))
                ctx.fillRect(width - i * 3 - 2, height - h, 2, h)
            }
        }
    }
    Text {
        Layout.alignment: Qt.AlignCenter
        Layout.maximumWidth: meter.vertical ? 36 : 194
        visible: meter.mode.includes("text") || meter.mode === "value only"
        text: (meter.mode === "text" ? meter.name + (meter.vertical ? "\n" : " ") : "") + meter.label
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        font.family: meter.labelFont.family
        font.bold: true
        font.pixelSize: meter.vertical ? 11 : 13
        color: meter.ink
    }
}
