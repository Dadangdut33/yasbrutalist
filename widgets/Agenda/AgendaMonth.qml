pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "agenda.js" as Cal

Column {
    id: month
    required property Look kit
    property date day: new Date()
    property bool compact: false
    signal picked(date value)
    signal syncRequested()
    signal agendaRequested()
    spacing: compact ? 5 : 9
    readonly property int first: new Date(day.getFullYear(), day.getMonth(), 1).getDay()
    readonly property int days: new Date(day.getFullYear(), day.getMonth()+1, 0).getDate()
    readonly property var marked: {
        const rev = AgendaStore.revision
        const start = new Date(day.getFullYear(), day.getMonth(), 1)
        const end = new Date(day.getFullYear(), day.getMonth()+1, 1)
        const marks = {}
        for (const event of AgendaStore.occurrences(+start, +end)) {
            const date = new Date(Math.max(+start, event.start))
            date.setHours(0,0,0,0)
            do {
                marks[date.getDate()] = true
                date.setDate(date.getDate()+1)
            } while (+date < event.end && date < end)
        }
        return marks
    }
    function move(delta) {
        picked(new Date(day.getFullYear(), day.getMonth()+delta, 1))
    }

    component Action: AbstractButton {
        required property string glyph
        required property string hint
        width: 26; height: 26; padding: 0
        Accessible.name: hint
        ToolTip.visible: hovered || visualFocus
        ToolTip.text: hint
        background: Rectangle {
            radius: 6; color: parent.hovered || parent.visualFocus ? month.kit.highlight : month.kit.inset
            border.width: parent.visualFocus ? 2 : 1; border.color: month.kit.ink
        }
        contentItem: Text {
            text: parent.glyph; color: month.kit.text; font.family: month.kit.iconFont.family; font.pixelSize: 13
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        }
    }
    Row {
        width: parent.width; spacing: 5
        Action { visible: !month.compact; glyph: "\ue76b"; hint: "Previous month"; onClicked: month.move(-1) }
        AbstractButton {
            width: parent.width - 62; height: 26; padding: 0
            Accessible.name: "Return to today"
            onClicked: month.picked(new Date())
            background: Item {}
            contentItem: Text {
                text: Qt.formatDate(month.day, month.width < 205 ? "MMM yyyy" : "MMMM yyyy")
                color: month.kit.text; font: month.kit.strongFont; elide: Text.ElideRight
                horizontalAlignment: month.compact ? Text.AlignLeft : Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                opacity: parent.hovered || parent.visualFocus ? 0.7 : 1
            }
        }
        Action { visible: !month.compact; glyph: "\ue76c"; hint: "Next month"; onClicked: month.move(1) }
        Action { visible: month.compact; objectName: month.compact ? "dashboard-events" : ""; glyph: "\ue8fd"; hint: "Upcoming events"; onClicked: month.agendaRequested() }
        Action { visible: month.compact; objectName: month.compact ? "dashboard-sync" : ""; glyph: "\ue895"; hint: "Manage calendar sync"; onClicked: month.syncRequested() }
    }
    Grid {
        width: parent.width; columns: 7; rowSpacing: 2
        Repeater {
            model: ["Su","Mo","Tu","We","Th","Fr","Sa"]
            Text {
                required property string modelData
                width: month.width / 7; height: 16; horizontalAlignment: Text.AlignHCenter
                text: modelData; font: month.kit.smallFont; color: month.kit.secondary
            }
        }
        Repeater {
            model: month.first + month.days
            AbstractButton {
                id: cell
                required property int index
                readonly property int n: index - month.first + 1
                readonly property date value: new Date(month.day.getFullYear(), month.day.getMonth(), n)
                readonly property bool selected: n === month.day.getDate()
                readonly property bool today: Cal.dayKey(+value) === AgendaStore.today
                width: month.width / 7; height: month.compact ? 22 : 31; padding: 0
                enabled: n > 0; opacity: n > 0 ? 1 : 0
                Accessible.name: Qt.formatDate(value,"dddd d MMMM yyyy")
                onClicked: month.picked(value)
                background: Rectangle {
                    radius: 6; color: cell.selected ? month.kit.yellow : cell.hovered ? month.kit.highlight : "transparent"
                    border.width: cell.selected || cell.today || cell.visualFocus ? 2 : 0; border.color: month.kit.ink
                }
                contentItem: Text {
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: cell.n; font.family: "Segoe UI"; font.pixelSize: month.compact ? 11 : 13; font.bold: true
                    color: cell.selected ? Skin.readable(month.kit.yellow) : month.kit.text
                    Rectangle {
                        visible: !!month.marked[cell.n]
                        width: 5; height: 5; radius: 3; x: parent.width - 8; y: 3
                        color: cell.selected ? month.kit.onFill : month.kit.coral
                    }
                }
            }
        }
    }
}
