pragma ComponentBehavior: Bound
import QtQuick

Canvas {
    required property bool atBottom
    required property bool atRight
    required property color paintColor
    height: width
    rotation: atBottom ? (atRight ? 180 : 270) : (atRight ? 90 : 0)
    onPaintColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.fillStyle = paintColor
        ctx.beginPath()
        ctx.moveTo(0, 0)
        ctx.lineTo(width, 0)
        ctx.arc(width, height, width, 1.5 * Math.PI, Math.PI, true)
        ctx.closePath()
        ctx.fill()
    }
}
