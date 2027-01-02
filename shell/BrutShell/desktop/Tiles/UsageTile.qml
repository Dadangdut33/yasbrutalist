pragma ComponentBehavior: Bound
import QtQuick
import "../.."
import "../../Activity.js" as Activity
import "../../NetworkLog.js" as Traffic
import "../../../BrutSkin"

TileContent {
    id: usage
    readonly property bool network: spec.kind === "NetworkHistory"
    objectName: network ? "desktop-network-history" : "desktop-screen-time"
    readonly property int span: spec.historyDays ?? 7
    readonly property var history: network
        ? Traffic.period(Shell.networkLog.samples(), Shell.networkLog.now, span).buckets
        : Shell.screenTime.days.slice(-span)
    readonly property var today: history[history.length - 1]
    readonly property bool recording: network ? Shell.networkLog.recording : Shell.screenTime.recording
    function total(day) { return network ? day.down + day.up : day.ms }
    readonly property real peak: Math.max(1, ...history.map(day => total(day)))
    readonly property color accent: network ? paletteSet.sky : paletteSet.yellow

    component Label: Text {
        font.family: "Segoe UI"
        font.pixelSize: Math.round(12 * usage.factor)
        font.bold: true
        color: usage.fgColor
        elide: Text.ElideRight
    }

    Label {
        anchors.verticalCenter: badge.verticalCenter
        text: usage.network ? "Network usage" : "Screen time"
        font.pixelSize: Math.round(16 * usage.factor)
    }
    Rectangle {
        id: badge
        anchors.right: parent.right
        width: status.implicitWidth + 16 * usage.factor
        height: 23 * usage.factor
        color: usage.recording ? usage.accent : usage.paletteSet.coral
        radius: 6 * usage.factor
        border.color: usage.paletteSet.ink
        border.width: 2
        Label {
            id: status
            anchors.centerIn: parent
            text: usage.recording ? "Today" : "Paused"
            color: Skin.chipText(badge.color)
        }
    }
    Label {
        id: value
        y: 27 * usage.factor
        text: usage.network ? Traffic.size(usage.total(usage.today)) : Activity.duration(usage.today.ms)
        font.pixelSize: Math.round(25 * usage.factor)
        font.weight: Font.Black
    }
    Column {
        anchors { right: parent.right; verticalCenter: value.verticalCenter }
        Repeater {
            model: usage.network ? ["Down  " + Traffic.size(usage.today.down), "Up  " + Traffic.size(usage.today.up)]
                : ["Daily limit  " + Activity.duration(Shell.screenTime.dailyLimit)]
            delegate: Row {
                required property string modelData
                required property int index
                anchors.right: parent.right
                spacing: 6 * usage.factor
                Rectangle {
                    visible: usage.network
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10 * usage.factor; height: width; radius: 2
                    color: index === 0 ? usage.accent : usage.paletteSet.green
                    border.color: usage.paletteSet.ink
                }
                Label { text: modelData }
            }
        }
    }
    Item {
        id: chart
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: value.bottom; topMargin: 12 * usage.factor }
        readonly property real pitch: width / usage.span
        Repeater {
            model: usage.span
            delegate: Item {
                id: day
                required property int index
                readonly property var bucket: usage.history[index]
                readonly property real amount: bucket ? usage.total(bucket) : 0
                x: index * chart.pitch
                width: chart.pitch
                height: chart.height - 21 * usage.factor
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(30 * usage.factor, day.width * 0.76)
                    height: parent.height
                    radius: Math.min(width / 3, 5 * usage.factor)
                    color: Qt.alpha(usage.fgColor, 0.09)
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: day.amount ? Math.max(3, Math.round(parent.height * day.amount / usage.peak)) : 0
                        radius: parent.radius
                        color: usage.accent
                        Rectangle {
                            anchors { top: parent.top; left: parent.left; right: parent.right }
                            height: usage.network && day.amount ? Math.round(parent.height * day.bucket.up / day.amount) : 0
                            radius: parent.radius
                            color: usage.paletteSet.green
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: "transparent"
                            border.color: usage.paletteSet.ink
                        }
                    }
                }
                Label {
                    visible: usage.span === 7 && !!day.bucket
                    anchors { top: parent.bottom; topMargin: 4 * usage.factor; horizontalCenter: parent.horizontalCenter }
                    text: day.bucket ? Qt.formatDate(new Date(day.bucket.stamp), "ddd") : ""
                }
            }
        }
        Label {
            visible: usage.span > 7
            anchors.bottom: parent.bottom
            text: Qt.formatDate(new Date(usage.history[0].stamp), "MMM d")
        }
        Label {
            visible: usage.span > 7
            anchors { right: parent.right; bottom: parent.bottom }
            text: "Today"
        }
    }
}
