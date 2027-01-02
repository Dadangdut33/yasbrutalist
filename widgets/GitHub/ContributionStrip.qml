pragma ComponentBehavior: Bound
import QtQuick
import "Heatmap.js" as Heatmap

Item {
    id: strip
    required property var days
    required property var colors
    required property bool vertical
    required property bool showMonths
    required property color labelColor
    readonly property int tracks: days.length <= 7 ? 1 : showMonths || days.length <= 28 ? 2 : days.length <= 63 ? 3 : 4
    readonly property int cellSize: showMonths && tracks === 2 ? 5 : [0, 9, 8, 5, 4][tracks]
    readonly property int margin: showMonths ? 13 : 0
    implicitWidth: vertical ? grid.implicitWidth + margin : Math.max(grid.implicitWidth, showMonths ? 24 : 0)
    implicitHeight: vertical ? Math.max(grid.implicitHeight, showMonths ? 24 : 0) : grid.implicitHeight + margin

    MonthLabels {
        visible: strip.showMonths
        width: strip.vertical ? strip.height : strip.width
        x: strip.vertical ? strip.margin : 0
        transformOrigin: Item.TopLeft
        rotation: strip.vertical ? 90 : 0
        days: strip.days
        tracks: strip.tracks
        pitch: strip.cellSize + grid.spacing
        pixels: 9
        labelColor: strip.labelColor
    }
    Grid {
        id: grid
        objectName: "github-bar-heatmap"
        x: strip.vertical ? strip.margin : 0
        y: strip.vertical ? 0 : strip.margin
        rows: strip.vertical ? -1 : strip.tracks
        columns: strip.vertical ? strip.tracks : -1
        flow: strip.vertical ? Grid.LeftToRight : Grid.TopToBottom
        spacing: strip.showMonths || strip.tracks > 2 ? 1 : 2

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
}
