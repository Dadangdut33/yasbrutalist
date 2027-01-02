pragma ComponentBehavior: Bound
import QtQuick
import "Heatmap.js" as Heatmap

Item {
    id: calendar
    required property var days
    required property var colors
    required property color ink
    required property color labelColor
    required property bool showMonths
    property real factor: 1
    property int tracks: 7
    property int columns: 16
    property bool interactive: false
    signal dayHovered(string date, int count, bool hovered)

    readonly property int gap: Math.max(2, Math.round(3 * factor))
    readonly property real labelHeight: showMonths ? axis.implicitHeight + gap : 0
    readonly property real maxCell: (width + gap) / columns - gap
    implicitHeight: Math.ceil(labelHeight + (maxCell + gap) * tracks - gap)
    readonly property real pitch: Math.max(gap, Math.min(maxCell + gap, (height - labelHeight + gap) / tracks))
    readonly property real leftInset: (width - (pitch * columns - gap)) / 2
    readonly property real topInset: (height - labelHeight - (pitch * tracks - gap)) / 2
    MonthLabels {
        id: axis
        visible: calendar.showMonths
        x: calendar.leftInset; y: calendar.topInset
        width: calendar.width - 2 * x
        days: calendar.days
        tracks: calendar.tracks
        pitch: calendar.pitch
        pixels: Math.round(11 * calendar.factor)
        labelColor: calendar.labelColor
    }
    Repeater {
        model: calendar.days
        delegate: Rectangle {
            id: cell
            required property int index
            required property var modelData
            readonly property string date: modelData?.date ?? ""
            readonly property int column: Math.floor(index / calendar.tracks)
            readonly property int row: index % calendar.tracks
            x: Math.round(calendar.leftInset + column * calendar.pitch)
            y: Math.round(calendar.topInset + calendar.labelHeight + row * calendar.pitch)
            width: Math.max(0, Math.round(calendar.leftInset + (column + 1) * calendar.pitch) - x - calendar.gap)
            height: Math.max(0, Math.round(calendar.topInset + calendar.labelHeight + (row + 1) * calendar.pitch) - y - calendar.gap)
            radius: Math.round(3 * calendar.factor)
            color: calendar.colors[Heatmap.level(modelData)]
            border.color: calendar.ink
            border.width: hover.hovered ? 2 : 1
            HoverHandler {
                id: hover
                enabled: calendar.interactive && !!cell.date
                onHoveredChanged: calendar.dayHovered(cell.date, Number(cell.modelData?.count) || 0, hovered)
            }
        }
    }
}
