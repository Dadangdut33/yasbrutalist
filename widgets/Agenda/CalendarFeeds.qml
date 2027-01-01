pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import "../../shell/BrutKit"

Column {
    id: feeds
    required property Look kit
    readonly property bool wide: width >= 520
    property string removing: ""
    readonly property bool choosing: chooser.visible
    spacing: 14
    Row {
        width: parent.width; spacing: 8
        Text {
            width: parent.width - refresh.width - 12; height: 30
            verticalAlignment: Text.AlignVCenter
            text: "Calendars  ·  " + AgendaStore.calendars.length
            font: feeds.kit.strongFont; color: feeds.kit.text
        }
        Raised {
            id: refresh; look: feeds.kit; glyph: "\ue895"
            label: AgendaStore.syncing ? "Syncing…" : "Sync all"
            enabled: !AgendaStore.syncing && AgendaStore.calendars.length > 0
            onClicked: AgendaStore.syncAll()
        }
    }
    Rectangle {
        visible: !AgendaStore.calendars.length
        width: parent.width; height: 56; radius: 8; color: feeds.kit.inset
        Text {
            anchors.centerIn: parent; width: parent.width - 24
            text: "Subscribe to a calendar to see its events alongside your local events."
            color: feeds.kit.secondary; wrapMode: Text.Wrap; font: feeds.kit.smallFont
        }
    }
    Repeater {
        model: AgendaStore.calendars
        delegate: Rectangle {
            id: entry
            required property var modelData
            width: feeds.width; height: 64; radius: 9; color: feeds.kit.inset
            border.width: 1; border.color: feeds.kit.ink
            readonly property bool confirming: feeds.removing === modelData.id
            Column {
                x: 12; width: Math.max(60, actions.x - 22); anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Text {
                    width: parent.width; elide: Text.ElideRight; font: feeds.kit.strongFont; color: feeds.kit.text; textFormat: Text.PlainText
                    text: entry.confirming ? "Unsubscribe?" : entry.modelData.name
                }
                Text {
                    width: parent.width; elide: Text.ElideRight; font: feeds.kit.smallFont; color: feeds.kit.secondary; textFormat: Text.PlainText
                    text: entry.confirming ? "The original calendar stays intact." : entry.modelData.error || (entry.modelData.count + (entry.modelData.count === 1 ? " event" : " events")
                        + (entry.modelData.lastSync ? "  ·  " + Qt.formatDateTime(new Date(entry.modelData.lastSync),"d MMM HH:mm") : "  ·  Waiting for sync"))
                }
            }
            Row {
                id: actions; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } spacing: 6
                Raised {
                    visible: !entry.confirming; width: 32; look: feeds.kit; glyph: "\ue7b3"
                    fill: entry.modelData.visible === false ? feeds.kit.face : feeds.kit.green
                    Accessible.name: entry.modelData.visible === false ? "Show events" : "Hide events"
                    ToolTip.visible: hovered; ToolTip.text: Accessible.name
                    onClicked: AgendaStore.updateCalendar(entry.modelData.id, {visible: entry.modelData.visible === false})
                }
                Raised {
                    look: feeds.kit; glyph: entry.confirming ? "\ue711" : "\ue895"; width: 32
                    Accessible.name: entry.confirming ? "Cancel" : "Sync this calendar"
                    ToolTip.visible: hovered; ToolTip.text: Accessible.name
                    enabled: entry.confirming || !AgendaStore.syncing
                    onClicked: if (entry.confirming) feeds.removing = ""; else AgendaStore.sync(entry.modelData.id)
                }
                Raised {
                    look: feeds.kit; glyph: entry.confirming ? "\ue73e" : "\ue74d"; width: 32
                    fill: entry.confirming ? feeds.kit.coral : feeds.kit.face
                    Accessible.name: entry.confirming ? "Confirm removal" : "Unsubscribe"
                    ToolTip.visible: hovered; ToolTip.text: Accessible.name
                    onClicked: {
                        if (!entry.confirming) { feeds.removing = entry.modelData.id; return }
                        const id = feeds.removing
                        feeds.removing = ""
                        AgendaStore.removeCalendar(id)
                    }
                }
            }
        }
    }
    Rectangle { width: parent.width; height: 1; color: feeds.kit.ink }
    Text { text: "Add a calendar"; font: feeds.kit.strongFont; color: feeds.kit.text }
    Flow {
        width: parent.width; spacing: 8
        BrutField {
            id: nameInput; objectName: "calendar-name"; look: feeds.kit
            width: feeds.wide ? Math.floor(parent.width * 0.31) : parent.width
            placeholderText: "Calendar name"; Accessible.name: placeholderText
        }
        BrutField {
            id: urlInput; objectName: "calendar-url"; look: feeds.kit
            width: parent.width - (feeds.wide ? nameInput.width + 8 : 0) - 46
            placeholderText: "HTTPS, webcal or .ics file"; Accessible.name: placeholderText
        }
        Raised {
            width: 34; height: 32; look: feeds.kit; glyph: "\ue8b7"
            Accessible.name: "Choose an iCalendar file"
            ToolTip.visible: hovered; ToolTip.text: Accessible.name
            onClicked: chooser.open()
        }
    }
    FileDialog {
        id: chooser; nameFilters: ["Calendar files (*.ics)"]
        onAccepted: {
            urlInput.text = decodeURIComponent(selectedFile.toString().replace(/^file:\/\/\//, ""))
            if (!nameInput.text.trim()) nameInput.text = urlInput.text.split("/").pop().replace(/\.ics$/i,"")
        }
    }
    Row {
        spacing: 12; width: parent.width
        Raised {
            id: subscribe; objectName: "calendar-subscribe"; look: feeds.kit; fill: feeds.kit.green
            label: "Subscribe"; enabled: !AgendaStore.readFailed && !!nameInput.text.trim() && /^(https:\/\/|webcal:\/\/|[a-z]:[\\/])/i.test(urlInput.text.trim())
            onClicked: { AgendaStore.addCalendar(nameInput.text, urlInput.text, 1); nameInput.clear(); urlInput.clear() }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter; width: parent.width - subscribe.width - 12
            text: "Read-only  ·  Refresh every " + AgendaStore.syncMinutes + " min"
            color: feeds.kit.secondary; wrapMode: Text.Wrap; font: feeds.kit.smallFont
        }
    }
}
