pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../Model.js" as Model
import "../../../../BrutSkin"
import "../../../../BrutKit"

GridLayout {
    id: grid
    required property var preview
    readonly property var entries: Model.barMeters(preview.baseName, preview.opts)
    readonly property int count: preview.compact ? Math.min(2, entries.length) : entries.length
    columns: preview.vertical ? 1 : Math.max(1, Math.min(6, count))
    rowSpacing: 3; columnSpacing: 6
    Repeater {
        model: grid.count
        delegate: Meter {
            id: sample
            required property int index
            readonly property var entry: grid.entries[index] ?? {kind:"cpu", id:"cpu"}
            readonly property var sensor: entry.sensor
            readonly property var style: Model.gpuStyle(grid.preview.opts, entry.gpuIdx)
            readonly property string customColor: sensor ? sensor.color
                : entry.kind === "gpu" ? style.color
                : entry.kind === "vram" && style.vramColor ? style.vramColor
                : grid.preview.opts[entry.kind + "Color"] || ""
            readonly property int value: sensor ? (sensor.power ? 75 : 56)
                : entry.kind === "cpu" ? 34 : entry.kind === "memory" ? 58 : entry.kind === "disk" ? 71
                : entry.kind === "vram" ? 41 : entry.gpuIdx === 0 ? 46 : 18
            objectName: grid.preview.compact ? "" : sensor ? "preview-" + entry.id
                : grid.preview.isMeter ? grid.preview.meterObjectName : "perf-preview-meter-" + index
            Layout.alignment: Qt.AlignCenter
            vertical: grid.preview.vertical
            mode: Model.meterMode(grid.preview.opts, entry)
            glyph: sensor ? sensor.icon : (entry.kind === "gpu" && style.icon)
                || grid.preview.opts[entry.kind + "Icon"] || Model.performanceIcons[entry.kind][0].glyph
            name: Model.meterName(grid.preview.opts, entry)
            percent: sensor ? Math.min(100, value * 100 / sensor.scale) : value
            label: value + (sensor ? sensor.unit : "%")
            samples: [24, 30, 35, 32, 41, 38, 34, 44, 39, 36]
            ink: customColor ? Model.resolvedColor(Skin.current, customColor, "text") : grid.preview.chipFg
            iconFont: grid.preview.kit.iconFont
            labelFont: grid.preview.kit.smallFont
        }
    }
}
