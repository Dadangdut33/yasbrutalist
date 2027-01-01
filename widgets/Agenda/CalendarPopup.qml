pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "agenda.js" as Cal

Flickable {
    id: view
    required property Look kit
    required property date day
    required property int maxHeight
    signal picked(date value)
    signal manage()
    property string problem: ""
    readonly property var events: {
        const rev = AgendaStore.revision
        return AgendaStore.itemsFor(day)
    }
    readonly property bool isToday: Cal.dayKey(+day) === AgendaStore.today
    implicitHeight: Math.min(maxHeight, contentHeight)
    contentHeight: content.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: BrutScrollBar { look: view.kit }
    onDayChanged: { problem = ""; contentY = 0 }
    function add() {
        const title = titleField.text.trim()
        const time = timeField.text.trim()
        if (!title || !/^([01]\d|2[0-3]):[0-5]\d$/.test(time)) {
            problem = "Enter a title and a time such as 14:30."
            return
        }
        const start = +time.slice(0,2) * 60 + +time.slice(3)
        const uid = AgendaStore.saveEvent({title, date:Cal.dayKey(+day), startMinute:start, endMinute:start+60,
            repeat:["","daily","weekdays","weekly","monthly"][repeatBox.currentIndex],
            remind:[0,5,15,30,-1][reminder.currentIndex]})
        if (!uid) { problem = AgendaStore.error || AgendaStore.readFailedMessage; return }
        titleField.clear()
        problem = ""
        Qt.callLater(() => list.positionViewAtIndex(events.findIndex(e => e.uid === uid), ListView.Contain))
    }

    Column {
        id: content
        width: view.width - (view.contentHeight > view.height ? 16 : 4)
        spacing: 12
        Item {
            width: parent.width; height: 54
            Rectangle {
                x: 3; y: 4; width: 58; height: 50; radius: 9; color: view.kit.ink
            }
            Rectangle {
                width: 58; height: 50; radius: 9; color: view.kit.yellow
                border.width: 2; border.color: view.kit.ink
                Text {
                    anchors.centerIn: parent; text: Qt.formatDate(view.day,"dd")
                    font.family: "Cascadia Mono"; font.pixelSize: 25; font.bold: true; color: Skin.readable(parent.color)
                }
            }
            Column {
                x: 74; anchors.verticalCenter: parent.verticalCenter; width: tools.x - x - 6; spacing: 2
                Text {
                    width: parent.width; elide: Text.ElideRight; text: Qt.formatDate(view.day, "dddd")
                    color: view.kit.text; font: view.kit.titleFont
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: view.events.length ? view.events.length + (view.events.length === 1 ? " event" : " events") : "Open schedule"
                    font: view.kit.smallFont; color: view.kit.secondary
                }
            }
            Row {
                id: tools
                anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                spacing: 8
                Raised {
                    look: view.kit; label: "Today"; visible: !view.isToday
                    onClicked: view.picked(new Date())
                }
                Raised {
                    objectName: "calendar-manage"; look: view.kit; glyph: "\ue713"; width: 32
                    Accessible.name: "Manage events and calendars"; ToolTip.visible: hovered; ToolTip.text: Accessible.name
                    onClicked: view.manage()
                }
            }
        }
        Rectangle {
            width: parent.width; height: grid.implicitHeight + 22; radius: 10
            color: view.kit.face; border.width: 2; border.color: view.kit.ink
            AgendaMonth {
                id: grid; x: 10; y: 10; width: parent.width - 20
                kit: view.kit; day: view.day; onPicked: value => view.picked(value)
            }
        }
        ListView {
            id: list
            width: parent.width; height: Math.min(148, contentHeight); spacing: 6
            visible: count > 0; clip: true; boundsBehavior: Flickable.StopAtBounds
            model: view.events
            ScrollBar.vertical: BrutScrollBar { look: view.kit; visible: list.contentHeight > list.height }
            delegate: Rectangle {
                id: eventRow
                required property var modelData
                width: list.width - (list.contentHeight > list.height ? 16 : 0); height: 60
                color: view.kit.inset; radius: 9
                Rectangle {
                    x: 7; y: 7; width: 66; height: 46; radius: 7
                    color: eventRow.modelData.editable ? view.kit.green : view.kit.sky
                    border.width: 1; border.color: view.kit.ink
                    Text {
                        anchors.centerIn: parent; color: Skin.readable(parent.color)
                        text: eventRow.modelData.allDay ? "All day" : Qt.formatTime(new Date(eventRow.modelData.start),"HH:mm")
                        font: view.kit.strongFont
                    }
                }
                Column {
                    x: 84; width: parent.width - (eventRow.modelData.editable ? 130 : 96)
                    anchors.verticalCenter: parent.verticalCenter; spacing: 3
                    Text {
                        width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                        text: eventRow.modelData.title; font: view.kit.strongFont; color: view.kit.text
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                        text: (eventRow.modelData.location || AgendaStore.calendars.find(c => c.id === eventRow.modelData.source)?.name || "Local calendar")
                            + (eventRow.modelData.recurring ? "  ·  Repeats" : "")
                        font: view.kit.smallFont; color: view.kit.secondary
                    }
                }
                Raised {
                    visible: eventRow.modelData.editable; width: 28; height: 28
                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    property bool confirm: false
                    look: view.kit; glyph: confirm ? "\ue73e" : "\ue74d"; fill: confirm ? view.kit.coral : view.kit.face
                    Accessible.name: (confirm ? "Confirm removal of " : "Remove ") + (eventRow.modelData.recurring ? "series" : "event")
                    ToolTip.visible: hovered || confirm; ToolTip.text: Accessible.name
                    onClicked: if (confirm) AgendaStore.removeEvent(eventRow.modelData.uid); else confirm = true
                }
            }
        }
        Text {
            text: "Quick add  ·  " + Qt.formatDate(view.day,"d MMM") + "  ·  1 hour"
            font: view.kit.strongFont; color: view.kit.text
        }
        Row {
            width: parent.width; spacing: 8
            BrutField {
                id: titleField; objectName: "agenda-title"; look: view.kit
                width: parent.width - 138; placeholderText: "Event title"; Accessible.name: placeholderText
                onAccepted: view.add()
            }
            BrutField {
                id: timeField; objectName: "agenda-time"; look: view.kit; width: 82
                text: Qt.formatTime(new Date(Date.now()+900000),"HH:mm")
                Accessible.name: "Start time"; maximumLength: 5; onAccepted: view.add()
            }
            Raised {
                objectName: "agenda-add"; look: view.kit; width: 36; height: 32; fill: view.kit.green
                glyph: "\ue710"; Accessible.name: "Add event"; onClicked: view.add()
            }
        }
        Row {
            width: parent.width; spacing: 8
            BrutCombo {
                id: repeatBox; width: (parent.width-8)*0.44; look: view.kit
                model: ["Once","Daily","Weekdays","Weekly","Monthly"]; Accessible.name: "Repeat"
            }
            BrutCombo {
                id: reminder; width: (parent.width-8)*0.56; look: view.kit
                model: ["At start","5 min before","15 min before","30 min before","No reminder"]; Accessible.name: "Reminder"
            }
        }
        Text { visible: !!view.problem; text: view.problem; width: parent.width; wrapMode: Text.Wrap; color: view.kit.text; font: view.kit.smallFont }
    }
}
