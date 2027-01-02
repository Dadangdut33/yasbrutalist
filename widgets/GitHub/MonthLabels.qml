pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: axis
    required property var days
    required property int tracks
    required property real pitch
    required property color labelColor
    property int pixels: 11
    implicitHeight: pixels + 4
    // Use the calendar dates as supplied by GitHub, without converting them to local midnight.
    readonly property var labels: {
        if (!visible || !days.length || width <= 0) return []
        const result = []
        const names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        const space = Math.ceil(pixels * 2.3)
        let previous = ""
        const sampleEnd = new Date()
        for (let i = 0; i < days.length; ++i) {
            const day = days[i]
            let month = Number(day?.date?.slice(5, 7))
            if (typeof day === "number") {
                const date = new Date(sampleEnd)
                date.setDate(date.getDate() - days.length + 1 + i)
                month = date.getMonth() + 1
            }
            if (!month || previous === month) continue
            previous = month
            const offset = Math.ceil(i / tracks) * pitch
            if (offset + space > width) continue
            if (result.length && offset < result[result.length - 1].offset + space + 3) {
                if (result.length > 1 || i > tracks) continue
                result.pop()
            }
            result.push({name: names[month - 1], offset})
        }
        return result
    }
    Repeater {
        model: axis.labels
        delegate: Text {
            required property var modelData
            objectName: "github-month-" + modelData.name
            x: Math.round(modelData.offset)
            text: modelData.name
            color: axis.labelColor
            font.family: "Segoe UI"
            font.pixelSize: axis.pixels
            font.bold: true
        }
    }
}
