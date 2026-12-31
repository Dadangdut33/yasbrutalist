pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../BrutKit"
import "../BrutSkin"
import "Activity.js" as Activity
import "NetworkLog.js" as Traffic

Column {
    id: summary
    required property Look kit
    property bool network: false
    property bool detailsButton: true
    signal manage()
    readonly property bool compact: width < 470
    readonly property var clock: Shell.screenTime
    readonly property var log: Shell.networkLog
    property int span: 7
    property int selected: -1
    property int hovering: -1
    readonly property int focusDay: hovering >= 0 ? hovering : selected
    readonly property var days: network ? Traffic.period(log.samples(), log.now, span).buckets : clock.days.slice(-span)
    readonly property var today: days[days.length-1]
    readonly property var current: days[focusDay] ?? today
    readonly property real ceiling: Math.max(1,...days.map(day => total(day)))
    readonly property real progress: Math.min(1,clock.today/clock.goal)
    readonly property string stateText: network ? (log.recording ? "Recording" : "Paused") : clock.status
    function total(day) { return network ? day.down + day.up : day.ms }
    function amount(day) { return network ? Traffic.size(total(day)) : Activity.duration(day.ms) }
    spacing: 12
    component LabelText: Text {
        font: summary.kit.smallFont; color: summary.kit.secondary
        elide: Text.ElideRight
    }
    Row {
        width: parent.width; spacing: 8
        Text {
            width: parent.width - controls.width - 8; anchors.verticalCenter: parent.verticalCenter
            font: summary.kit.titleFont; color: summary.kit.text; elide: Text.ElideRight
            text: summary.network ? "Network history" : summary.compact ? "Screen time" : "Digital wellbeing"
        }
        Row {
            id: controls; spacing: 6
            Rectangle {
                width: statusText.implicitWidth + 18; height: 28; radius: 6
                color: ["Recording","Active"].includes(summary.stateText) ? summary.kit.green : summary.kit.inset
                border.width: 1; border.color: summary.kit.ink
                LabelText {
                    id: statusText; anchors.centerIn: parent; text: summary.stateText
                    color: Skin.readable(parent.color, summary.kit.text)
                }
            }
            Raised {
                visible: summary.detailsButton
                height: 28; look: summary.kit; label: summary.compact ? "Open" : "View settings"
                objectName: "usage-settings"; fill: summary.kit.yellow
                onClicked: summary.manage()
            }
        }
    }
    Row {
        width: parent.width; spacing: 10
        Repeater {
            model: summary.compact ? 2 : 3
            delegate: Rectangle {
                id: metric
                required property int index
                width: (summary.width - (summary.compact ? 10 : 20))/(summary.compact ? 2 : 3)
                height: 74; radius: 9; border.width: 2; border.color: summary.kit.ink
                color: [summary.network ? summary.kit.sky : summary.kit.teal,summary.kit.inset,summary.kit.purple][index]
                readonly property color ink: Skin.readable(color,index === 1 ? summary.kit.text : summary.kit.onFill)
                Column {
                    anchors.verticalCenter: parent.verticalCenter; x: 12; spacing: 3; width: parent.width-24
                    LabelText {
                        width: parent.width; color: metric.ink
                        text: (summary.network ? ["Today","Downloaded","Uploaded"] : ["Today","Current session","Yesterday"])[metric.index]
                    }
                    Text {
                        width: parent.width; color: metric.ink
                        font.family: "Segoe UI"; font.pixelSize: 21; font.weight: Font.Black
                        minimumPixelSize: 13; fontSizeMode: Text.HorizontalFit
                        text: metric.index === 0 ? summary.amount(summary.today) : summary.network
                            ? Traffic.size(metric.index === 1 ? summary.today.down : summary.today.up)
                            : Activity.duration(metric.index === 1 ? summary.clock.session : summary.clock.days[28].ms)
                    }
                }
            }
        }
    }
    Column {
        visible: !summary.network; width: parent.width; spacing: 6
        Item {
            width: parent.width; height: 18
            LabelText { text: "Daily goal  ·  " + summary.clock.policy.goal + "h" }
            LabelText {
                anchors.right: parent.right
                text: summary.clock.today > summary.clock.goal ? Activity.duration(summary.clock.today-summary.clock.goal) + " over goal"
                    : Activity.duration(summary.clock.goal-summary.clock.today) + " left"
            }
        }
        Rectangle {
            width: parent.width; height: 10; radius: 4; color: summary.kit.inset
            Rectangle {
                height: parent.height; radius: 4; width: summary.progress*parent.width
                color: summary.progress >= 1 ? summary.kit.coral : summary.kit.teal
            }
        }
    }
    Rectangle {
        width: parent.width; height: summary.compact ? 162 : 193
        color: summary.kit.inset; radius: 10; border.color: summary.kit.ink; border.width: 2
        Row {
            id: ranges; anchors { top: parent.top; right: parent.right; margins: 12 } spacing: 6
            Repeater {
                model: summary.compact ? [7] : [7,30]
                delegate: Raised {
                    required property int modelData
                    objectName: "usage-days-" + modelData; look: summary.kit; height: 26
                    label: modelData + " days"; fill: summary.span === modelData ? summary.kit.yellow : summary.kit.face
                    onClicked: { summary.selected = -1; summary.hovering = -1; summary.span = modelData }
                }
            }
        }
        LabelText {
            x: 14; y: 15; width: ranges.x - 22
            text: Qt.formatDateTime(new Date(summary.current.stamp), "ddd, d MMM") + "   " + summary.amount(summary.current)
                + (summary.network ? "      ↓ " + Traffic.size(summary.current.down) + "   ↑ " + Traffic.size(summary.current.up) : "")
            font: summary.kit.strongFont; color: summary.kit.text
        }
        LabelText {
            anchors.centerIn: parent
            visible: !plot.visible
            text: summary.network ? "No transfers saved for these days" : "No active time recorded for these days"
        }
        Item {
            id: plot
            visible: summary.ceiling > 1
            anchors { fill: parent; leftMargin: 10; rightMargin: 10; topMargin: 52; bottomMargin: 30 }
            Repeater {
                model: summary.days.length
                delegate: AbstractButton {
                    id: bin
                    required property int index
                    readonly property var point: summary.days[index]
                    readonly property bool highlight: point === summary.current || visualFocus
                    width: plot.width/summary.days.length; height: plot.height
                    x: width*index; padding: 0; hoverEnabled: true
                    Accessible.name: point ? Qt.formatDateTime(new Date(point.stamp),"d MMM") + " " + summary.amount(point) : ""
                    onHoveredChanged: {
                        if (hovered) summary.hovering = index
                        else if (summary.hovering === index) summary.hovering = -1
                    }
                    onClicked: summary.selected = summary.selected === index ? -1 : index
                    onVisualFocusChanged: if (visualFocus) summary.selected = index
                    background: Rectangle { radius: 5; color: bin.highlight ? Qt.alpha(summary.kit.text,0.09) : "transparent" }
                    contentItem: Item {
                        Rectangle {
                            anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.max(3, Math.min(parent.width-6, 48))
                            height: Math.max(3, bin.point ? plot.height*summary.total(bin.point)/summary.ceiling : 0)
                            radius: Math.min(5,height/2)
                            color: bin.highlight ? summary.kit.yellow : summary.network ? summary.kit.sky : summary.kit.teal
                            border.width: height > 4 ? 1 : 0; border.color: summary.kit.ink
                        }
                        LabelText {
                            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height+5
                            visible: summary.span === 7 || bin.index % 3 === 0
                            text: bin.point ? Qt.formatDateTime(new Date(bin.point.stamp),summary.span === 7 ? "ddd" : "d") : ""
                            color: bin.highlight ? summary.kit.text : summary.kit.secondary
                        }
                    }
                }
            }
        }
    }
    LabelText {
        width: parent.width; wrapMode: Text.Wrap
        text: summary.network ? summary.log.problem || "Saved transfers across adapters. Open Network settings for hourly totals and peak speeds."
            : summary.clock.problem || "Activity pauses after " + summary.clock.policy.idle + " min without input or when Windows locks."
    }
}
