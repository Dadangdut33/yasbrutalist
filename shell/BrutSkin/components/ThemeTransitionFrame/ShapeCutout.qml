pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

Item {
    id: mask
    required property url imageSource
    required property bool diamond
    required property bool fromTop
    required property real progress
    readonly property real cx: width / 2
    readonly property real cy: fromTop ? 0 : height / 2
    readonly property real radius: progress * (diamond ? cx + cy : Math.hypot(cx, height - cy))
    readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software

    // The outer rectangle and expanding hole share one image in surface coordinates.
    Image {
        id: texture
        visible: false
        anchors.fill: parent
        source: mask.software ? "" : mask.imageSource
    }
    Shape {
        anchors.fill: parent
        visible: !mask.software
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillItem: texture
            fillRule: ShapePath.OddEvenFill
            PathRectangle { width: mask.width; height: mask.height }
            PathRectangle {
                x: mask.cx - mask.radius; y: mask.cy - mask.radius
                width: mask.diamond ? 0 : mask.radius * 2
                height: width
                radius: width / 2
            }
            PathPolyline {
                path: mask.diamond ? [
                    Qt.point(mask.cx, mask.cy - mask.radius), Qt.point(mask.cx + mask.radius, mask.cy),
                    Qt.point(mask.cx, mask.cy + mask.radius), Qt.point(mask.cx - mask.radius, mask.cy),
                    Qt.point(mask.cx, mask.cy - mask.radius)
                ] : []
            }
        }
    }

    // Qt's software renderer ignores ShapePath.fillItem.
    Loader {
        active: mask.software
        anchors.fill: parent
        sourceComponent: Canvas {
            id: canvas
            readonly property url image: mask.imageSource
            readonly property real r: mask.radius
            onRChanged: requestPaint()
            onImageChanged: if (image.toString()) loadImage(image)
            onImageLoaded: requestPaint()
            onPaint: {
                if (!isImageLoaded(image)) return
                const ctx = getContext("2d")
                ctx.reset()
                ctx.drawImage(image, 0, 0, width, height)
                ctx.globalCompositeOperation = "destination-out"
                ctx.beginPath()
                if (mask.diamond) {
                    ctx.moveTo(mask.cx, mask.cy - r)
                    ctx.lineTo(mask.cx + r, mask.cy)
                    ctx.lineTo(mask.cx, mask.cy + r)
                    ctx.lineTo(mask.cx - r, mask.cy)
                } else {
                    ctx.arc(mask.cx, mask.cy, r, 0, 2 * Math.PI)
                }
                ctx.closePath()
                ctx.fill()
            }
        }
    }
}
