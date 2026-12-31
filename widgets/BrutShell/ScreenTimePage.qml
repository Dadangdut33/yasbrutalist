pragma ComponentBehavior: Bound
import QtQuick
import "../BrutKit"
import "Model.js" as Model
import "NetworkLog.js" as Traffic

Column {
    id: page
    objectName: "screen-time-page"
    required property var win
    required property Look kit
    readonly property var config: Model.screenTimeSettings(win.draft)
    readonly property var log: Shell.screenTime
    spacing: 16
    function change(key, value) {
        win.setValue(win.draft,"screenTime",Object.assign({},config,{[key]:value}))
    }
    component Box: Rectangle {
        default property alias items: body.data
        width: page.width; height: body.implicitHeight+32
        radius: 12; color: page.kit.face; border.width: 2; border.color: page.kit.ink
        Column { id: body; x: 16; y: 16; width: parent.width - 32; spacing: 14 }
    }
    component Title: Text { font: page.kit.strongFont; color: page.kit.text }
    Box {
        UsageSummary { kit: page.kit; width: parent.width; detailsButton: false }
    }
    Box {
        Row {
            width: parent.width; spacing: 10
            BrutSwitch {
                objectName: "record-screen-time"; look: page.kit; checked: page.config.enabled
                anchors.verticalCenter: parent.verticalCenter
                activeFocusOnTab: true; Accessible.name: "Record screen time"
                Keys.onSpacePressed: clicked()
                onClicked: page.change("enabled",!checked)
            }
            Title {
                text: "Record screen time"; anchors.verticalCenter: parent.verticalCenter
                width: parent.width-70-clearButton.width
            }
            Raised {
                id: clearButton; label: "Clear history"; look: page.kit; fill: page.kit.coral
                enabled: page.log.hours.length > 0 || page.log.unreadable
                onClicked: page.win.askConfirm("Clear screen time?", "This permanently removes all saved screen time on this PC.",
                    "Clear history", () => page.log.clear())
            }
        }
        Row {
            width: parent.width; spacing: 10; enabled: page.config.enabled
            BrutSwitch {
                objectName: "screen-time-track-apps"; look: page.kit; checked: page.config.trackApps
                anchors.verticalCenter: parent.verticalCenter
                activeFocusOnTab: true; Accessible.name: "Track per-app usage"
                Keys.onSpacePressed: clicked()
                onClicked: page.change("trackApps", !checked)
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 70; spacing: 1
                Title { text: "Track per-app usage" }
                Text {
                    width: parent.width; wrapMode: Text.Wrap
                    color: page.kit.secondary; font: page.kit.smallFont
                    text: "Records active foreground app durations locally so you can inspect app activity and set daily app timers."
                }
            }
        }
        Repeater {
            model: ["goal","idle"]
            Row {
                id: row
                required property string modelData
                readonly property bool goal: modelData === "goal"
                width: parent.width; spacing: 12; enabled: page.config.enabled
                Title {
                    id: caption; width: 136; text: row.goal ? "Daily goal" : "Idle after"
                    anchors.verticalCenter: parent.verticalCenter
                }
                BrutSlider {
                    width: parent.width - 244; look: page.kit; from: 1; to: row.goal ? 24 : 30; stepSize: 1
                    objectName: "screen-time-" + row.modelData; Accessible.name: caption.text
                    value: page.config[row.modelData]
                    onMoved: page.change(row.modelData,Math.round(value))
                }
                Title {
                    text: page.config[row.modelData] + (row.goal ? " h" : " min")
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
        Row {
            id: retentionRow
            width: parent.width; spacing: 10; enabled: page.config.enabled
            readonly property bool unlimited: page.config.days === 0
            Title {
                width: 136; text: "Keep history"
                anchors.verticalCenter: parent.verticalCenter
            }
            BrutSlider {
                objectName: "screen-time-days"
                width: Math.max(80, parent.width - 332)
                look: page.kit; from: 1; to: 730; stepSize: 1
                enabled: !retentionRow.unlimited
                value: retentionRow.unlimited ? 30 : page.config.days
                Accessible.name: "Keep screen time history in days"
                onMoved: page.change("days", Math.round(value))
            }
            Title {
                width: 68
                text: retentionRow.unlimited ? "∞" : (page.config.days + " d")
                anchors.verticalCenter: parent.verticalCenter
            }
            Raised {
                objectName: "screen-time-unlimited-days"
                look: page.kit; height: 30; width: 88
                label: retentionRow.unlimited ? "Unlimited" : "No limit"
                fill: retentionRow.unlimited ? page.kit.yellow : page.kit.face
                onClicked: page.change("days", retentionRow.unlimited ? 30 : 0)
            }
        }
        Text {
            width: parent.width; wrapMode: Text.Wrap; color: page.kit.secondary; font: page.kit.smallFont
            text: "Screen time counts active use while YASB runs. Watching a video without touching the keyboard or mouse can count as idle. Only hourly durations are saved"
                + (page.config.days === 0 ? " with no expiry limit." : ", for " + page.config.days + " days.")
                + " Storage used: " + Traffic.size(page.log.diskBytes) + ". The daily goal is a guide and never blocks apps."
        }
        BrutField {
            width: parent.width; look: page.kit; text: page.log.location; readOnly: true; selectByMouse: true
            Accessible.name: "History file"
        }
    }
}
