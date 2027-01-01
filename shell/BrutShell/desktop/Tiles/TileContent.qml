import QtQuick
import "../../../BrutSkin"

// TileFace owns the outer frame and resolves contrast. Views size their contents in local pixels.
Item {
    required property var spec
    required property color fgColor
    readonly property real factor: spec.size / 100
    readonly property var paletteSet: Skin.current
}
