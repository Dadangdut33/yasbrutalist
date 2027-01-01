pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../../widgets/Agenda"
import "../../../widgets/Agenda/agenda.js" as Cal
import "../../BrutKit"

Column {
    id: page
    required property var win
    required property Look kit
    property date day: new Date()
    property var editing: null
    readonly property bool editingEvent: editor.active
    property string problem: ""
    readonly property var entries: {
        const rev = AgendaStore.revision
        return AgendaStore.itemsFor(day)
    }
    readonly property var repeats: ["","daily","weekdays","weekly","biweekly","monthly","yearly"]
    readonly property var alerts: [-1,0,5,15,30,60,1440]
    readonly property bool stacked: width < 600
    spacing: 18

    function start(uid) {
        const e = uid ? AgendaStore.event(uid) : null
        if (uid && !e) return
        editing = e ?? {title:"", date: Cal.dayKey(+day), startMinute:540, endMinute:600, remind:15}
        problem = ""
        editor.active = true
        editor.item.load()
        Qt.callLater(() => { if (editor.active) win.revealCalendarEditor(editor.y, editor.height) })
    }
    function timeLabel(n) {
        return String(Math.floor(n / 60)).padStart(2,"0") + ":" + String(n % 60).padStart(2,"0")
    }
    function minutes(value) {
        return /^([01]\d|2[0-3]):[0-5]\d$/.test(value) ? +value.slice(0,2)*60 + +value.slice(3) : -1
    }
    component Box: Rectangle {
        default property alias contents: body.data
        height: body.implicitHeight + 32
        color: page.kit.face; border.color: page.kit.ink; border.width: 2; radius: 12
        Column { id: body; x: 16; y: 16; width: parent.width - 32; spacing: 12 }
    }
    component Title: Text { font: page.kit.strongFont; color: page.kit.text }
    component Field: BrutField { look: page.kit; Accessible.name: placeholderText }

    Flow {
        width: parent.width; spacing: 14
        Box {
            id: monthCard
            width: page.stacked ? page.width : Math.min(320, page.width * 0.43)
            AgendaMonth {
                width: parent.width; kit: page.kit; day: page.day
                onPicked: value => page.day = value
            }
        }
        Box {
            width: page.stacked ? page.width : page.width - monthCard.width - 14
            Row {
                width: parent.width; spacing: 8
                Title {
                    width: parent.width - add.width - 12; height: 32
                    text: Qt.formatDate(page.day,"ddd, d MMM"); elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
                Raised {
                    id: add; objectName: "calendar-new"
                    label: "New event"; glyph: "\ue710"; fill: page.kit.green; look: page.kit
                    enabled: !editor.active && !AgendaStore.readFailed
                    onClicked: page.start("")
                }
            }
            Item {
                visible: !page.entries.length
                width: parent.width; height: Math.max(104, monthCard.height - 76)
                Column {
                    anchors.centerIn: parent; spacing: 12
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter; width: 58; height: 56; rotation: -6; radius: 9
                        color: page.kit.yellow; border.color: page.kit.ink; border.width: 2
                        Text { anchors.centerIn: parent; text: Qt.formatDate(page.day,"dd"); font: page.kit.titleFont; color: page.kit.onFill }
                    }
                    Title { text: "Nothing scheduled" }
                }
            }
            Repeater {
                model: page.entries
                delegate: Rectangle {
                    id: eventCard
                    required property var modelData
                    required property int index
                    width: parent.width; height: 76; radius: 8; color: page.kit.inset
                    Rectangle { x: 0; width: 6; height: parent.height; radius: 3; color: eventCard.modelData.editable ? page.kit.green : page.kit.sky }
                    Column {
                        x: 14; width: parent.width - (eventCard.modelData.editable ? 100 : 24); spacing: 4; anchors.verticalCenter: parent.verticalCenter
                        Title {
                            width: parent.width; text: eventCard.modelData.title; textFormat: Text.PlainText; elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width; color: page.kit.text; font: page.kit.smallFont; elide: Text.ElideRight
                            text: (eventCard.modelData.allDay ? "All day" : Qt.formatTime(new Date(eventCard.modelData.start),"HH:mm") + " – " + Qt.formatTime(new Date(eventCard.modelData.end),"HH:mm"))
                                + (eventCard.modelData.recurring ? "  ·  Repeats" : "")
                        }
                        Text {
                            width: parent.width; color: page.kit.secondary; font: page.kit.smallFont
                            textFormat: Text.PlainText; elide: Text.ElideRight
                            text: (AgendaStore.calendars.find(c => c.id === eventCard.modelData.source)?.name || "Local")
                                + (eventCard.modelData.location ? "  ·  " + eventCard.modelData.location : "")
                        }
                    }
                    Row {
                        visible: eventCard.modelData.editable; enabled: !editor.active
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        spacing: 7
                        Raised {
                            objectName: "calendar-edit-" + eventCard.index; look: page.kit; glyph: "\ue70f"; width: 30
                            Accessible.name: eventCard.modelData.recurring ? "Edit series" : "Edit event"
                            ToolTip.visible: hovered; ToolTip.text: Accessible.name
                            onClicked: page.start(eventCard.modelData.uid)
                        }
                        Raised {
                            look: page.kit; glyph: "\ue74d"; width: 30
                            Accessible.name: eventCard.modelData.recurring ? "Remove series" : "Remove event"
                            ToolTip.visible: hovered; ToolTip.text: Accessible.name
                            onClicked: {
                                const e = eventCard.modelData
                                page.win.askConfirm(Accessible.name + "?", e.title + (e.recurring ? " and all its occurrences will be removed." : " will be removed."),
                                    "Remove", () => AgendaStore.removeEvent(e.uid))
                            }
                        }
                    }
                }
            }
        }
    }

    Loader {
        id: editor
        width: parent.width; active: false; visible: active
        sourceComponent: Box {
            id: form
            function load() {
                const e = page.editing
                titleInput.text = e.title
                dateInput.text = e.date
                startInput.text = page.timeLabel(e.startMinute)
                endInput.text = page.timeLabel(e.endMinute % 1440)
                allDay.checked = !!e.allDay
                place.text = e.location || ""
                notes.text = e.notes || ""
                repeat.currentIndex = repeat.model.indexOf(Cal.repeatOf(e.rule))
                alarm.currentIndex = alarm.model.indexOf(e.remind)
                titleInput.forceActiveFocus()
            }
            function save() {
                const date = dateInput.text.trim()
                const start = page.minutes(startInput.text)
                let end = page.minutes(endInput.text)
                if (!titleInput.text.trim()) { page.problem = "Enter an event title."; return }
                if (!/^\d{4}-\d\d-\d\d$/.test(date) || Cal.dayKey(+Cal.fromKey(date)) !== date) {
                    page.problem = "Use a valid date in YYYY-MM-DD format."; return
                }
                if (!allDay.checked && (start < 0 || end < 0 || start === end)) {
                    page.problem = "Use different start and end times in 24-hour format."; return
                }
                if (end < start) end += 1440
                const fields = Object.assign({}, page.editing, {title:titleInput.text.trim(), date, startMinute:start,
                    endMinute:end, allDay:allDay.checked, repeat:repeat.model[repeat.currentIndex],
                    remind:alarm.model[alarm.currentIndex], location:place.text.trim(), notes:notes.text})
                if (!AgendaStore.saveEvent(fields)) { page.problem = AgendaStore.error || AgendaStore.readFailedMessage; return }
                page.day = Cal.fromKey(date)
                editor.active = false
            }
            Title { text: !page.editing.uid ? "New event" : page.editing.rule ? "Edit entire series" : "Edit event" }
            Field { id: titleInput; objectName: "calendar-event-title"; width: parent.width; placeholderText: "Event title" }
            Flow {
                spacing: 8; width: parent.width
                Field { id: dateInput; objectName: "calendar-event-date"; width: 140; placeholderText: "YYYY-MM-DD" }
                Raised {
                    id: allDay; property bool checked: false; look: page.kit
                    label: checked ? "✓ All day" : "All day"; width: 90; fill: checked ? page.kit.yellow : page.kit.inset
                    onClicked: checked = !checked
                }
                Field { id: startInput; visible: !allDay.checked; width: 86; placeholderText: "Start" }
                Title { visible: !allDay.checked; text: "to"; height: 34; verticalAlignment: Text.AlignVCenter }
                Field { id: endInput; visible: !allDay.checked; width: 86; placeholderText: "End" }
                Title { visible: !allDay.checked && page.minutes(endInput.text) < page.minutes(startInput.text); text: "Next day" }
            }
            Row {
                width: parent.width; spacing: 10
                BrutCombo {
                    id: repeat; look: page.kit; width: (parent.width-10)/2; Accessible.name: "Repeat"
                    model: Cal.repeatOf(page.editing.rule) === "custom" ? page.repeats.concat("custom") : page.repeats
                    labelFormatter: v => ["Once","Daily","Weekdays","Weekly","Every two weeks","Monthly","Yearly","Custom series"][model.indexOf(v)]
                }
                BrutCombo {
                    id: alarm; look: page.kit; width: (parent.width-10)/2; Accessible.name: "Reminder"
                    model: page.alerts.includes(page.editing.remind) ? page.alerts : page.alerts.concat(page.editing.remind)
                    labelFormatter: v => v < 0 ? "No reminder" : v === 0 ? "At start" : v === 1440 ? "1 day before" : v + " min before"
                }
            }
            Field { id: place; width: parent.width; placeholderText: "Location (optional)" }
            Field { id: notes; width: parent.width; placeholderText: "Notes (optional)" }
            Title { visible: !!page.problem; text: page.problem; width: parent.width; wrapMode: Text.Wrap }
            Row {
                spacing: 10
                Raised { objectName: "calendar-event-save"; look: page.kit; label: "Save event"; fill: page.kit.green; onClicked: form.save() }
                Raised { look: page.kit; label: "Cancel"; onClicked: editor.active = false }
            }
        }
    }
    Box {
        width: parent.width
        CalendarFeeds { width: parent.width; kit: page.kit }
        Title { visible: !!text; width: parent.width; wrapMode: Text.Wrap; text: AgendaStore.readFailed ? AgendaStore.readFailedMessage : AgendaStore.error }
    }
}
