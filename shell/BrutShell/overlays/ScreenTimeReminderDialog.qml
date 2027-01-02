pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Window
import Yasb.Themes
import "../../BrutKit"
import "../../BrutSkin"

// Centered neo-brutalist dialog box shown when an app reaches its daily Screen Time limit.
Window {
    id: win
    objectName: "screen-time-reminder-dialog-window"
    title: "Screen time reminder"
    flags: Qt.Dialog | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    color: "transparent"
    visible: false

    required property Theme theme
    property string appId: ""
    property string appName: "App"
    property int limitMinutes: 60
    property bool previewMode: false

    readonly property Look look: Look {
        theme: win.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    readonly property string limitText: limitMinutes >= 60
        ? (Math.floor(limitMinutes / 60) + "h" + (limitMinutes % 60 ? (" " + (limitMinutes % 60) + "m") : ""))
        : (limitMinutes + "m")

    width: 420 + look.shadow
    height: card.implicitHeight + look.shadow

    function showReminder(id, name, minutes, isPreview) {
        appId = String(id || "")
        appName = String(name || "App")
        limitMinutes = Math.max(1, Number(minutes) || 60)
        previewMode = !!isPreview
        const scr = Qt.application.screens.find(s => s.name === Shell.hostBar?.screenName)
            ?? Qt.application.screens[0]
        if (scr) {
            win.screen = scr
            win.x = Math.round(scr.virtualX + (scr.width - win.width) / 2)
            win.y = Math.round(scr.virtualY + (scr.height - win.height) / 2)
        }
        win.show()
        win.raise()
        win.requestActivate()
    }

    function dismiss() {
        win.hide()
    }

    Shortcut {
        sequences: [StandardKey.Cancel]
        onActivated: win.dismiss()
    }

    Item {
        anchors.fill: parent

        // Hard neo-brutalist offset shadow
        Rectangle {
            x: win.look.shadow; y: win.look.shadow
            width: card.width; height: card.height
            radius: 14
            color: win.look.ink
        }

        Rectangle {
            id: card
            width: 420
            implicitHeight: bodyCol.implicitHeight
            height: implicitHeight
            radius: 14
            color: win.look.paper
            border.width: 2.5
            border.color: win.look.ink
            clip: true

            Column {
                id: bodyCol
                width: parent.width
                spacing: 0

                // Bold yellow warning header strip
                Rectangle {
                    width: parent.width
                    height: 54
                    color: win.look.yellow
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: 2
                        color: win.look.ink
                    }

                    Row {
                        anchors { left: parent.left; right: closeBtn.left; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 10 }
                        spacing: 10

                        Rectangle {
                            width: 32; height: 32; radius: 8
                            anchors.verticalCenter: parent.verticalCenter
                            color: win.look.paper
                            border.width: 2; border.color: win.look.ink
                            Text {
                                anchors.centerIn: parent
                                text: "\ue916"
                                font.family: win.look.iconFont.family
                                font.pixelSize: 16
                                color: win.look.text
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 42
                            spacing: 1
                            Text {
                                text: win.previewMode ? "SCREEN TIME · PREVIEW" : "SCREEN TIME REMINDER"
                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                color: Skin.readable(win.look.yellow, win.look.onFill)
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: win.appName + " daily timer reached"
                                font: win.look.titleFont
                                color: Skin.readable(win.look.yellow, win.look.onFill)
                            }
                        }
                    }

                    Raised {
                        id: closeBtn
                        objectName: "screen-time-dialog-close"
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 12 }
                        look: win.look; width: 30; height: 30; glyph: "\ue711"; fill: win.look.face
                        Accessible.name: "Dismiss reminder"
                        onClicked: win.dismiss()
                    }
                }

                // Body content + action footer
                Column {
                    width: parent.width
                    padding: 18
                    spacing: 14

                    Rectangle {
                        width: parent.width - 36
                        height: msgCol.implicitHeight + 22
                        radius: 10
                        color: win.look.face
                        border.width: 2; border.color: win.look.ink

                        Column {
                            id: msgCol
                            x: 14; y: 11; width: parent.width - 28; spacing: 6

                            Text {
                                width: parent.width; wrapMode: Text.WordWrap
                                text: "You've reached your " + win.limitText + " daily limit for " + win.appName + "."
                                font: win.look.strongFont
                                color: win.look.text
                            }
                            Text {
                                width: parent.width; wrapMode: Text.WordWrap
                                text: "Maybe it's time to take a quick break? You can dismiss this reminder, or add 15 more minutes for today."
                                font: win.look.smallFont
                                color: win.look.secondary
                            }
                        }
                    }

                    Row {
                        width: parent.width - 36
                        spacing: 10
                        layoutDirection: Qt.RightToLeft

                        Raised {
                            objectName: "screen-time-dialog-ok"
                            look: win.look; height: 34
                            label: "Got it"
                            fill: win.look.yellow
                            activeFocusOnTab: true
                            Keys.onReturnPressed: clicked()
                            Keys.onSpacePressed: clicked()
                            onClicked: win.dismiss()
                        }

                        Raised {
                            objectName: "screen-time-dialog-snooze"
                            look: win.look; height: 34
                            glyph: "\ue710"; label: "+15 min today"
                            fill: win.look.face
                            activeFocusOnTab: true
                            Keys.onReturnPressed: clicked()
                            Keys.onSpacePressed: clicked()
                            onClicked: {
                                if (!win.previewMode && win.appId) {
                                    Shell.screenTime.setAppTimer(win.appId, Math.min(1440, win.limitMinutes + 15))
                                }
                                win.dismiss()
                            }
                        }
                    }
                }
            }
        }
    }
}
