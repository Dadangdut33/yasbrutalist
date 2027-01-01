pragma ComponentBehavior: Bound
import QtQuick

Item {
    required property var preview
    readonly property string style: String(preview.opt("style", "wave"))
    readonly property int count: Math.max(5, Math.min(preview.vertical ? 8 : 13, Math.round((Number(preview.opt("barCount", 21)) || 21) / 2)))
    readonly property var heights: [0.32, 0.65, 0.92, 0.54, 0.78, 1.0, 0.68, 0.45, 0.84, 0.60, 0.36, 0.72, 0.42]
    implicitWidth: preview.vertical ? 18 : (count * 6 + 4)
    implicitHeight: preview.vertical ? (count * 6 + 4) : 20

    Grid {
        anchors.centerIn: parent
        columns: preview.vertical ? 1 : parent.count
        spacing: 2
        Repeater {
            model: parent.parent.count
            delegate: Item {
                required property int index
                readonly property real hRatio: parent.parent.heights[index % parent.parent.heights.length]
                readonly property string st: parent.parent.style
                width: preview.vertical ? 16 : 4
                height: preview.vertical ? 4 : 18
                Rectangle {
                    readonly property int mag: st === "dots" ? 4 : Math.max(4, Math.round((preview.vertical ? 16 : 18) * hRatio))
                    width: preview.vertical ? mag : 4
                    height: preview.vertical ? 4 : mag
                    radius: st === "dots" || st === "orbit" || st === "wave" ? 2 : 1
                    x: preview.vertical
                        ? (st === "mirror" || st === "wave" || st === "ribbon" || st === "orbit"
                            ? Math.round((parent.width - width) / 2)
                            : st === "dots" ? Math.round((parent.width - width) * hRatio) : 0)
                        : 0
                    y: preview.vertical ? 0
                        : (st === "mirror" || st === "wave" || st === "ribbon" || st === "orbit"
                            ? Math.round((parent.height - height) / 2)
                            : st === "dots" ? Math.round((parent.height - height) * (1 - hRatio)) : (parent.height - height))
                    color: preview.chipFg
                }
            }
        }
    }
}
