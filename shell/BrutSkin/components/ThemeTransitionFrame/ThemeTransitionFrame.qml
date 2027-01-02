pragma ComponentBehavior: Bound
import QtQuick

// The new theme is already painted. Reveal it by removing the outgoing image.
Item {
    id: frame
    required property url imageSource
    required property string effect
    required property real progress
    property bool vertical: false
    readonly property bool shaped: ["circle", "circle_top", "diamond"].includes(effect)
    readonly property bool split: effect === "split"
    readonly property bool wipe: split || effect === "sweep" || effect === "drops"
    readonly property bool down: effect === "drops" || vertical
    clip: true

    Loader {
        anchors.fill: parent
        active: frame.shaped
        sourceComponent: ShapeCutout {
            imageSource: frame.imageSource
            diamond: frame.effect === "diamond"
            fromTop: frame.effect === "circle_top"
            progress: frame.progress
        }
    }

    // Both halves of Split show the same texture, clipped from the middle out.
    Repeater {
        model: frame.shaped ? 0 : frame.split ? 2 : 1
        delegate: Item {
            id: pane
            required property int index
            readonly property real extent: frame.down ? frame.height : frame.width
            readonly property real remaining: frame.wipe
                ? Math.round(extent * (1 - frame.progress) / (frame.split ? 2 : 1)) : extent
            readonly property real offset: frame.split && index === 0 ? 0 : extent - remaining
            clip: frame.wipe
            x: frame.down ? 0 : offset
            y: frame.down ? offset : 0
            width: frame.down ? frame.width : remaining
            height: frame.down ? remaining : frame.height

            Image {
                width: frame.width
                height: frame.height
                x: -pane.x + (frame.effect === "transform" ? -width * 0.12 * frame.progress : 0)
                y: -pane.y
                source: frame.imageSource
                opacity: frame.wipe ? 1 : 1 - frame.progress
                scale: {
                    switch (frame.effect) {
                    case "zoom": return 1 + 0.16 * frame.progress
                    case "hyperspeed": return 1 + 0.85 * frame.progress * frame.progress
                    case "dive": return 1 - 0.2 * frame.progress
                    case "transform": return 1 + 0.08 * frame.progress
                    default: return 1
                    }
                }
            }
        }
    }
}
