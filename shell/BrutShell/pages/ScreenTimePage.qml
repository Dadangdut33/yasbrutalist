pragma ComponentBehavior: Bound
import QtQuick
import "../components/UsageSummary"
import ".."
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model
import "../NetworkLog.js" as Traffic

Column {
    id: page
    objectName: "screen-time-page"
    required property var win
    required property Look kit
    readonly property var config: Model.screenTimeSettings(win.draft)
    readonly property var log: Shell.screenTime
    property string copiedNote: ""
    spacing: 16

    function change(key, value) {
        win.setValue(win.draft, "screenTime", Object.assign({}, config, {[key]: value}))
    }

    Timer {
        id: copyReset
        interval: 1800
        onTriggered: page.copiedNote = ""
    }

    component Box: Rectangle {
        default property alias items: body.data
        width: page.width; height: body.implicitHeight + 32
        radius: 12; color: page.kit.face; border.width: 2; border.color: page.kit.ink
        Column { id: body; x: 16; y: 16; width: parent.width - 32; spacing: 14 }
    }
    component Title: Text { font: page.kit.strongFont; color: page.kit.text }
    component Hint: Text { font: page.kit.smallFont; color: page.kit.secondary; wrapMode: Text.Wrap }

    Box {
        UsageSummary { kit: page.kit; width: parent.width; detailsButton: false }
    }

    Box {
        // Header row matching Network history: switch + label + live status badge + Clear history
        Row {
            width: parent.width; spacing: 8
            BrutSwitch {
                objectName: "record-screen-time"; look: page.kit; checked: page.config.enabled
                anchors.verticalCenter: parent.verticalCenter
                activeFocusOnTab: true; Accessible.name: "Record screen time"
                Keys.onSpacePressed: clicked()
                onClicked: page.change("enabled", !checked)
            }
            Title {
                id: recLbl
                text: "Record screen time"
                height: 30; verticalAlignment: Text.AlignVCenter
            }
            Rectangle {
                id: statusBadge
                width: statusTxt.implicitWidth + 18; height: 26; radius: 7
                anchors.verticalCenter: parent.verticalCenter
                color: page.log.recording ? page.kit.green : page.kit.inset
                border.width: 1; border.color: page.kit.ink
                Text {
                    id: statusTxt; anchors.centerIn: parent
                    text: page.log.recording ? "Recording" : "Paused"
                    font: page.kit.smallFont
                    color: Skin.readable(parent.color, page.log.recording ? page.kit.onFill : page.kit.text)
                }
            }
            Item { width: Math.max(4, parent.width - recLbl.width - statusBadge.width - clearButton.width - 86); height: 1 }
            Raised {
                id: clearButton; label: "Clear history"; look: page.kit; fill: page.kit.coral
                enabled: page.log.hours.length > 0 || page.log.diskBytes > 0 || page.log.unreadable
                onClicked: page.win.askConfirm("Clear screen time?", "This permanently removes all saved screen time and app usage on this PC.",
                    "Clear history", () => page.log.clear())
            }
        }

        // Storage usage & retention bar matching Network history
        Row {
            width: parent.width; spacing: 10
            Title {
                anchors.verticalCenter: parent.verticalCenter
                text: Traffic.size(page.log.diskBytes) + " on disk"
            }
            Hint {
                anchors.verticalCenter: parent.verticalCenter
                text: "·   " + (page.config.days === 0 ? "Unlimited retention" : ("Keeping up to " + page.config.days + " days"))
                    + "   ·   " + page.log.hours.length + (page.log.hours.length === 1 ? " hour recorded" : " hours recorded")
            }
        }
        Rectangle {
            width: parent.width; height: 10; radius: 5; color: page.kit.inset
            border.width: 1; border.color: page.kit.ink
            Rectangle {
                x: 1; y: 1; height: parent.height - 2; radius: 4; color: page.kit.teal
                readonly property real capBytes: page.config.days === 0 ? Math.max(65536, page.log.diskBytes * 4) : Math.max(16384, page.config.days * 4096)
                width: page.log.diskBytes > 0 ? Math.max(10, Math.min(parent.width - 2, (parent.width - 2) * (page.log.diskBytes / capBytes))) : 0
            }
        }

        // Per-app activity tracking toggle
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
                Hint {
                    width: parent.width
                    text: "Records active foreground app durations locally so you can inspect app activity and set daily app timers."
                }
            }
        }

        // Daily limit & Idle after sliders
        Repeater {
            model: ["dailyLimit", "idle"]
            Row {
                id: row
                required property string modelData
                readonly property bool isLimit: modelData === "dailyLimit"
                width: parent.width; spacing: 10; enabled: page.config.enabled
                Title {
                    id: caption; width: 118; text: row.isLimit ? "Daily limit" : "Idle after"
                    anchors.verticalCenter: parent.verticalCenter
                }
                BrutSlider {
                    width: Math.max(80, parent.width - 232); look: page.kit; from: 1; to: row.isLimit ? 24 : 30; stepSize: 1
                    objectName: "screen-time-" + row.modelData; Accessible.name: caption.text
                    value: page.config[row.modelData]
                    onMoved: page.change(row.modelData, Math.round(value))
                }
                Title {
                    width: 66
                    text: page.config[row.modelData] + (row.isLimit ? " h" : " min")
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // Maximum age row matching Network history
        Row {
            id: retentionRow
            width: parent.width; spacing: 10; enabled: page.config.enabled
            readonly property bool unlimited: page.config.days === 0
            Title {
                width: 118; text: "Maximum age"
                anchors.verticalCenter: parent.verticalCenter
            }
            BrutSlider {
                objectName: "screen-time-days"
                width: Math.max(80, parent.width - 368)
                look: page.kit; from: 1; to: 730; stepSize: 1
                enabled: !retentionRow.unlimited
                value: retentionRow.unlimited ? 30 : page.config.days
                Accessible.name: "Keep screen time history in days"
                onMoved: page.change("days", Math.round(value))
            }
            BrutField {
                width: 70; look: page.kit; enabled: !retentionRow.unlimited
                text: retentionRow.unlimited ? "∞" : String(page.config.days)
                Accessible.name: "Days"
                validator: IntValidator { bottom: 1; top: 730 }
                onEditingFinished: {
                    if (!retentionRow.unlimited && acceptableInput) page.change("days", Number(text))
                    else text = Qt.binding(() => retentionRow.unlimited ? "∞" : String(page.config.days))
                }
            }
            Hint { width: 32; text: "days"; anchors.verticalCenter: parent.verticalCenter }
            Raised {
                objectName: "screen-time-unlimited-days"
                look: page.kit; height: 30; width: 88
                label: retentionRow.unlimited ? "Unlimited" : "No limit"
                fill: retentionRow.unlimited ? page.kit.yellow : page.kit.face
                onClicked: page.change("days", retentionRow.unlimited ? 30 : 0)
            }
        }

        Hint {
            width: parent.width
            text: "Screen time counts active use while YASB runs and pauses when Windows locks or after inactivity. No window titles or keystrokes are stored."
        }

        // App timer reminder mode + live preview + test trigger
        Rectangle {
            width: parent.width
            height: remPrevCol.implicitHeight + 22
            radius: 10
            color: page.kit.inset
            border.width: 2; border.color: page.kit.ink

            Column {
                id: remPrevCol
                x: 12; y: 11; width: parent.width - 24
                spacing: 12

                Row {
                    width: parent.width; spacing: 10; enabled: page.config.enabled && page.config.trackApps
                    BrutSwitch {
                        objectName: "screen-time-reminder-dialog"; look: page.kit; checked: page.config.reminderDialog
                        anchors.verticalCenter: parent.verticalCenter
                        activeFocusOnTab: true; Accessible.name: "Show app timer reminder as a dialog box"
                        Keys.onSpacePressed: clicked()
                        onClicked: page.change("reminderDialog", !checked)
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 70; spacing: 1
                        Title { text: "Show app timer reminder as a dialog box" }
                        Hint {
                            width: parent.width
                            text: "Off by default (shows a toast notification). Turn on to open a centered dialog with a +15 min snooze button."
                        }
                    }
                }

                Item {
                    width: parent.width; height: 30
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - testRemBtn.width - 12
                        Text { text: "App timer reminder preview"; font: page.kit.strongFont; color: page.kit.text }
                        Text {
                            text: page.config.reminderDialog
                                ? "Opens a centered dialog box reminder when an app hits its daily limit."
                                : "Shown as a warning toast reminder when an app hits its daily limit."
                            font: page.kit.smallFont; color: page.kit.secondary; elide: Text.ElideRight; width: parent.width
                        }
                    }
                    Raised {
                        id: testRemBtn
                        objectName: "screen-time-test-reminder"
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: page.kit; height: 30
                        glyph: "\ue916"; label: page.config.reminderDialog ? "Test dialog" : "Test reminder"
                        fill: page.kit.yellow
                        onClicked: Shell.showScreenTimeReminder("discord", "Discord", 60, page.config.reminderDialog, true)
                    }
                }

                // Visual mockup: warning toast (default)
                Item {
                    visible: !page.config.reminderDialog
                    width: Math.min(parent.width, 360)
                    height: mockToast.height + 4
                    Rectangle { x: 4; y: 4; width: parent.width - 4; height: mockToast.height; radius: 10; color: page.kit.ink }
                    Rectangle {
                        id: mockToast
                        width: parent.width - 4
                        height: mockToastCol.implicitHeight + 18
                        radius: 10
                        color: page.kit.face
                        border.width: 2; border.color: page.kit.ink
                        Rectangle { x: 0; y: 0; width: 6; height: parent.height; radius: 3; color: page.kit.yellow }
                        Row {
                            id: mockToastCol
                            x: 14; y: 9; width: parent.width - 24; spacing: 10
                            Rectangle {
                                width: 32; height: 32; radius: 8
                                anchors.verticalCenter: parent.verticalCenter
                                color: page.kit.yellow; border.width: 2; border.color: page.kit.ink
                                Text { anchors.centerIn: parent; text: "\ue916"; font.family: page.kit.iconFont.family; font.pixelSize: 15; color: page.kit.onFill }
                            }
                            Column {
                                width: parent.width - 44; spacing: 2
                                Row {
                                    spacing: 6
                                    Text { text: "SCREEN TIME"; font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black; color: page.kit.secondary }
                                    Text { text: "· now"; font.family: "Segoe UI"; font.pixelSize: 9; color: page.kit.secondary }
                                }
                                Text { text: "Discord daily timer reached"; font: page.kit.strongFont; color: page.kit.text }
                                Text {
                                    width: parent.width; wrapMode: Text.WordWrap
                                    text: "You've reached your 1h limit for Discord today."
                                    font: page.kit.smallFont; color: page.kit.secondary
                                }
                            }
                        }
                    }
                }

                // Visual mockup: centered dialog box (when enabled)
                Item {
                    visible: page.config.reminderDialog
                    objectName: "screen-time-dialog-preview"
                    width: Math.min(parent.width, 360)
                    height: mockDlg.height + 5
                    Rectangle { x: 5; y: 5; width: parent.width - 5; height: mockDlg.height; radius: 12; color: page.kit.ink }
                    Rectangle {
                        id: mockDlg
                        width: parent.width - 5
                        height: mockDlgCol.implicitHeight
                        radius: 12
                        color: page.kit.paper
                        border.width: 2; border.color: page.kit.ink
                        clip: true

                        Column {
                            id: mockDlgCol
                            width: parent.width
                            Rectangle {
                                width: parent.width; height: 34; color: page.kit.yellow
                                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 2; color: page.kit.ink }
                                Row {
                                    x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                                    Text { text: "\ue916"; font.family: page.kit.iconFont.family; font.pixelSize: 13; color: Skin.readable(page.kit.yellow, page.kit.onFill); anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: "Discord daily timer reached"; font: page.kit.strongFont; color: Skin.readable(page.kit.yellow, page.kit.onFill); anchors.verticalCenter: parent.verticalCenter }
                                }
                            }
                            Column {
                                width: parent.width; padding: 12; spacing: 10
                                Text {
                                    width: parent.width - 24; wrapMode: Text.WordWrap
                                    text: "You've reached your 1h daily limit for Discord. Maybe it's time to take a quick break? You can dismiss this reminder, or add 15 more minutes for today."
                                    font: page.kit.smallFont; color: page.kit.text
                                }
                                Row {
                                    anchors.right: parent.right; anchors.rightMargin: 12; spacing: 8
                                    Rectangle {
                                        width: 82; height: 24; radius: 6; color: page.kit.face; border.width: 1.5; border.color: page.kit.ink
                                        Text { anchors.centerIn: parent; text: "+15 min"; font: page.kit.smallFont; color: page.kit.text }
                                    }
                                    Rectangle {
                                        width: 62; height: 24; radius: 6; color: page.kit.yellow; border.width: 1.5; border.color: page.kit.ink
                                        Text { anchors.centerIn: parent; text: "Got it"; font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: Skin.readable(page.kit.yellow, page.kit.onFill) }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // File path + Copy path + Open folder (matches Network / Lyrics / Diagnostics)
        Row {
            width: parent.width; spacing: 8
            BrutField {
                width: Math.max(120, parent.width - copyBtn.width - openBtn.width - 16)
                look: page.kit; text: page.log.location; readOnly: true; selectByMouse: true
                Accessible.name: "History file"
            }
            Raised {
                id: copyBtn; look: page.kit; height: 34
                label: page.copiedNote ? "Copied" : "Copy path"
                fill: page.copiedNote ? page.kit.green : page.kit.face
                onClicked: {
                    Shell.copyPlainText(page.log.location)
                    page.copiedNote = "ok"
                    copyReset.restart()
                }
            }
            Raised {
                id: openBtn; look: page.kit; height: 34; label: "Open folder"; fill: page.kit.sky
                onClicked: {
                    const folder = page.log.location.replace(/[\\/][^\\/]+$/, "")
                    if (folder) Shell.openLocalPath(folder)
                }
            }
        }
    }
}
