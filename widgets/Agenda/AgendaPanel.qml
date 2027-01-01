pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../shell/BrutKit"
import "agenda.js" as Cal

Column {
    id: view
    required property Look kit
    property bool remindersOnly: false
    property date dateValue: new Date()
    property bool feeds: false
    property bool feedsOnly: false
    property int recurrence: 0
    property int advance: 0
    property string problem: ""
    readonly property var entries: {
        const rev = AgendaStore.revision
        return AgendaStore.itemsFor(dateValue).filter(e => !remindersOnly || e.remind >= 0)
    }
    function shift(n) {
        const d = new Date(dateValue)
        d.setDate(d.getDate() + n)
        dateValue = d
    }
    function add() {
        const title = titleField.text.trim()
        if (!title || !/^([01]\d|2[0-3]):[0-5]\d$/.test(timeField.text)) {
            problem = "Enter a title and a 24-hour time such as 14:30."
            return
        }
        const min = Number(timeField.text.slice(0,2)) * 60 + Number(timeField.text.slice(3))
        const uid = AgendaStore.saveEvent({title: title, date: Cal.dayKey(dateValue.getTime()), startMinute: min,
            endMinute: min + (remindersOnly ? 1 : 60), remind: [0,5,15,30,-1][advance],
            repeat: ["","daily","weekdays","weekly","monthly"][recurrence]})
        if (!uid) { problem = AgendaStore.error; return }
        titleField.clear()
        problem = ""
    }
    spacing: 10
    Row {
        visible: !view.feedsOnly
        width: parent.width; spacing: 8
        Raised { look: view.kit; label: "‹"; width: 34; Accessible.name: "Previous day"; onClicked: view.shift(-1) }
        Raised {
            width: parent.width - 84; look: view.kit; fill: view.kit.sky
            label: Qt.formatDate(view.dateValue,"ddd, d MMM yyyy")
            Accessible.name: "Go to today"
            onClicked: view.dateValue = new Date()
        }
        Raised { look: view.kit; label: "›"; width: 34; Accessible.name: "Next day"; onClicked: view.shift(1) }
    }
    Column {
        width: parent.width; spacing: 9; visible: !view.feeds
        Row {
            width: parent.width; spacing: 7
            BrutField {
                id: titleField; look: view.kit; width: parent.width - 134
                objectName: "agenda-title"
                placeholderText: view.remindersOnly ? "Remind me to…" : "New event"
                onAccepted: view.add()
            }
            BrutField {
                id: timeField; look: view.kit; width: 82; text: Qt.formatTime(new Date(Date.now()+900000),"HH:mm")
                Accessible.name: "Start time, 24-hour clock"
                maximumLength: 5; onAccepted: view.add()
            }
            Raised { objectName: "agenda-add"; width: 38; height: 34; look: view.kit; label: "+"; fill: view.kit.green; Accessible.name: "Save"; onClicked: view.add() }
        }
        Row {
            spacing: 8; width: parent.width
            Raised {
                width: 118; look: view.kit; label: ["Once","Daily","Weekdays","Weekly","Monthly"][view.recurrence]
                onClicked: view.recurrence = (view.recurrence+1)%5
            }
            Raised {
                look: view.kit; glyph: "\uea8f"; width: parent.width-126
                label: ["At start","5 min before","15 min before","30 min before","No reminder"][view.advance]
                onClicked: view.advance = (view.advance+1) % (view.remindersOnly ? 4 : 5)
            }
        }
        Text {
            visible: !view.entries.length
            text: view.remindersOnly ? "No reminders on this day" : "Nothing scheduled"
            color: view.kit.secondary; font: view.kit.strongFont; padding: 10
        }
        ListView {
            id: events
            width: parent.width; height: Math.min(240, contentHeight); spacing: 6
            clip: true; model: view.entries
            ScrollBar.vertical: BrutScrollBar { look: view.kit; visible: events.contentHeight > events.height }
            delegate: Rectangle {
                required property var modelData
                id: entry
                width: events.width - (events.contentHeight > events.height ? 18 : 0); height: 56; color: view.kit.inset; radius: 8
                Text {
                    x: 10; y: 8; width: parent.width-58; text: entry.modelData.title; textFormat: Text.PlainText
                    font: view.kit.strongFont; color: view.kit.text; elide: Text.ElideRight
                }
                Text {
                    x: 10; y: 29; width: parent.width-58; font: view.kit.smallFont; color: view.kit.secondary; elide: Text.ElideRight
                    text: (entry.modelData.allDay ? "All day" : Qt.formatTime(new Date(entry.modelData.start), "HH:mm"))
                        + (entry.modelData.recurring ? "   ·   Repeats" : "") + (entry.modelData.location ? "   ·   " + entry.modelData.location : "")
                    textFormat: Text.PlainText
                }
                Raised {
                    visible: entry.modelData.editable
                    anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
                    property bool confirm: false
                    look: view.kit; label: confirm ? "✓" : "×"; fill: confirm ? view.kit.coral : view.kit.face
                    Accessible.name: entry.modelData.recurring ? "Remove series" : "Remove event"
                    onClicked: if (confirm) AgendaStore.removeEvent(entry.modelData.uid); else confirm = true
                    ToolTip.visible: hovered; ToolTip.text: Accessible.name
                }
            }
        }
    }
    Column {
        visible: view.feeds; width: parent.width; spacing: 9
        BrutField { id: feedName; objectName: "calendar-name"; look: view.kit; width: parent.width; placeholderText: "Calendar name" }
        BrutField { id: url; look: view.kit; width: parent.width; placeholderText: "HTTPS iCalendar URL or local .ics file" }
        Row {
            spacing: 8
            Raised {
                label: "Subscribe"; look: view.kit; fill: view.kit.green
                enabled: !!feedName.text.trim() && /^(https:\/\/|webcal:\/\/|[a-z]:[\\/])/i.test(url.text.trim())
                onClicked: { AgendaStore.addCalendar(feedName.text, url.text, 1); feedName.clear(); url.clear() }
            }
            Raised { label: AgendaStore.syncing ? "Syncing…" : "Sync all"; look: view.kit; onClicked: AgendaStore.syncAll() }
        }
        ListView {
            width: parent.width; height: Math.min(contentHeight, 184); clip: true; spacing: 6
            model: AgendaStore.calendars
            delegate: Row {
                required property var modelData
                width: ListView.view.width
                Text { width: parent.width-92; text: parent.modelData.name + (parent.modelData.error ? " · Sync failed" : ""); font: view.kit.strongFont; color: view.kit.text; elide: Text.ElideRight }
                Raised { label: "Remove"; look: view.kit; onClicked: AgendaStore.removeCalendar(parent.modelData.id) }
            }
        }
    }
    Text {
        width: parent.width; wrapMode: Text.WrapAnywhere
        text: view.problem || AgendaStore.error; visible: text !== ""
        color: view.kit.text; font: view.kit.smallFont; textFormat: Text.PlainText
    }
    Raised {
        visible: !view.remindersOnly && !view.feedsOnly; look: view.kit; fill: view.kit.yellow
        label: view.feeds ? "Back to events" : "Manage calendars"
        onClicked: view.feeds = !view.feeds
    }
}
