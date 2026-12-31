pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: glyph
    required property var profile
    required property color tint
    readonly property int gap: width >= 20 ? 2 : 1

    Repeater {
        model: glyph.profile?.tiles ?? []
        Rectangle {
            required property var modelData
            required property int index
            function edge(offset, span) { return Math.round(offset * (span + glyph.gap) / 12) }
            x: edge(modelData[0], glyph.width)
            y: edge(modelData[1], glyph.height)
            width: Math.max(1, edge(modelData[0] + modelData[2], glyph.width) - x - glyph.gap)
            height: Math.max(1, edge(modelData[1] + modelData[3], glyph.height) - y - glyph.gap)
            radius: glyph.gap
            color: glyph.tint
            opacity: index === 0 ? 1 : 0.68
        }
    }
}
