pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../Model.js" as Model
import "../../../BrutSkin"
import "../../../BrutKit"

GridLayout {
    required property var preview
    columns: preview.vertical ? 1 : Math.min(preview.compact ? 2 : 5, preview.perfMetrics.length)
    rowSpacing: 3; columnSpacing: 6
    Repeater {
        model: preview.perfMetrics.slice(0, preview.vertical ? (preview.compact ? 2 : 4) : (preview.compact ? 2 : 5))
        delegate: Meter {
            required property var modelData
            required property int index
            objectName: preview.compact ? "" : ("perf-preview-meter-" + index)
            Layout.alignment: Qt.AlignCenter
            vertical: preview.vertical
            mode: modelData.mode
            glyph: modelData.glyph
            name: modelData.name
            percent: modelData.pct
            samples: [24, 30, 35, 32, 41, 38, 34, 44, 39, 36]
            ink: modelData.color ? Model.resolvedColor(Skin.current, modelData.color, "text") : preview.chipFg
            iconFont: preview.kit.iconFont
            labelFont: preview.kit.smallFont
        }
    }
}
