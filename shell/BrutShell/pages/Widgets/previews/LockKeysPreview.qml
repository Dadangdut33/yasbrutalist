pragma ComponentBehavior: Bound
import QtQuick
import "../../../../BrutSkin"

Grid {
    required property var preview
    readonly property var keys: {
        const out = []
        if (preview.opt("showCaps", true)) out.push({ glyph: "\u21ea", iconFont: false, on: true })
        if (preview.opt("showNum", true)) out.push({ glyph: "\ue8ef", iconFont: true, on: true })
        if (preview.opt("showScroll", true)) out.push({ glyph: "\ue8cb", iconFont: true, on: false })
        if (preview.opt("showInsert", false)) out.push({ glyph: "\ue70f", iconFont: true, on: false })
        return out.length ? out : [{ glyph: "\ue765", iconFont: true, on: false }]
    }
    readonly property var shownKeys: preview.vertical && preview.compact ? keys.slice(0, 3) : keys
    columns: preview.vertical ? 1 : shownKeys.length
    spacing: preview.vertical ? 3 : 4
    Repeater {
        model: parent.shownKeys
        delegate: Rectangle {
            required property var modelData
            width: preview.compact ? 22 : 26
            height: preview.compact ? 20 : 24
            radius: 5
            color: modelData.on ? preview.kit.yellow : preview.kit.inset
            border.width: 1.5; border.color: preview.kit.ink
            opacity: modelData.on ? 1 : 0.72
            Text {
                anchors.centerIn: parent
                text: modelData.glyph
                font.family: modelData.iconFont ? preview.kit.iconFont.family : "Segoe UI Symbol"
                font.pixelSize: modelData.iconFont ? (preview.compact ? 11 : 13) : (preview.compact ? 12 : 14)
                font.weight: Font.Black
                color: Skin.readable(parent.color, modelData.on ? preview.kit.onFill : preview.kit.text)
            }
        }
    }
}
