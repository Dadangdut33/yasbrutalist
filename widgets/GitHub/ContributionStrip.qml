pragma ComponentBehavior: Bound
import QtQuick
import "Heatmap.js" as Heatmap

Grid {
    id: strip
    required property var days
    required property var colors
    required property bool vertical
    readonly property int tracks: days.length <= 7 ? 1 : days.length <= 28 ? 2 : days.length <= 63 ? 3 : 4
    readonly property int cellSize: [0, 9, 8, 5, 4][tracks]
    rows: vertical ? -1 : tracks
    columns: vertical ? tracks : -1
    flow: vertical ? Grid.LeftToRight : Grid.TopToBottom
    spacing: tracks > 2 ? 1 : 2

    Repeater {
        model: strip.days
        Rectangle {
            required property var modelData
            required property int index
            objectName: "github-day-" + index
            width: strip.cellSize
            height: width
            radius: strip.tracks > 2 ? 1 : 2
            color: strip.colors[Heatmap.level(modelData)]
            border.width: 1
            border.color: "#75000000"
        }
    }
}
