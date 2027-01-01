pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "."

// Neo-brutalist Pomodoro focus timer & stopwatch bar widget.
// Left-click: open timer controls · Middle-click: play/pause · Right-click: reset.
Item {
    id: root

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Look look: Look {
        theme: root.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    readonly property QtObject settings: QtObject {
        property int focusMinutes: 25
        property int shortBreakMinutes: 5
        property int longBreakMinutes: 15
        property bool showMode: false
        property bool notifyOnFinish: true
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.onFill
    }

    function syncSettings() {
        PomodoroStore.applyConfig(settings.focusMinutes, settings.shortBreakMinutes, settings.longBreakMinutes, settings.notifyOnFinish)
    }

    Component.onCompleted: syncSettings()
    Component.onDestruction: popup.hide()

    Connections {
        target: root.settings
        function onFocusMinutesChanged() { root.syncSettings() }
        function onShortBreakMinutesChanged() { root.syncSettings() }
        function onLongBreakMinutesChanged() { root.syncSettings() }
        function onNotifyOnFinishChanged() { root.syncSettings() }
    }

    readonly property bool popupOpen: popup.visible

    function placePopup() {
        Shell.placePopup(popup, root, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        placePopup()
        popup.open()
        Qt.callLater(() => { if (popup.visible) root.placePopup() })
    }

    implicitWidth: barContent.implicitWidth
    implicitHeight: barContent.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Pomodoro · " + PomodoroStore.modeLabel + " " + PomodoroStore.displayTime
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    GridLayout {
        id: barContent
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : 3
        rowSpacing: 2
        columnSpacing: 6

        Text {
            Layout.alignment: Qt.AlignCenter
            text: PomodoroStore.running ? "\ue916" : "\ue823"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }

        Text {
            Layout.alignment: Qt.AlignCenter
            text: PomodoroStore.displayTime
            font: root.theme.bar.font
            color: root.settings.textColor
        }

        Text {
            visible: root.settings.showMode && !root.bar.vertical
            Layout.alignment: Qt.AlignCenter
            text: PomodoroStore.mode === "focus" ? "FOC" : PomodoroStore.mode === "stopwatch" ? "SW" : "BRK"
            font.family: root.theme.bar.font.family
            font.pixelSize: 10
            font.weight: Font.Black
            color: root.settings.textColor
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) PomodoroStore.toggle()
            else if (mouse.button === Qt.RightButton) PomodoroStore.reset()
            else root.togglePopup()
        }
    }

    MotionPopup {
        id: popup
        objectName: "pomodoro-popup"
        title: "Pomodoro"
        anchor: root
        theme: root.theme
        backdropItem: card.backdropTarget
        width: 352 + (Skin.popupConnected ? 0 : root.look.shadow)
        height: card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow)
        onHeightChanged: if (visible) root.placePopup()
        onVisibleChanged: if (visible) Qt.callLater(() => { if (popup.visible) root.placePopup() })

        Card {
            id: card
            width: 352
            height: implicitHeight
            look: root.look
            attachEdge: root.bar.edge
            spacing: 12

            // Header
            Item {
                width: parent.width; height: 30
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Text { text: "Pomodoro"; font: root.look.titleFont; color: root.look.text }
                    Tag {
                        look: root.look
                        fill: PomodoroStore.running ? root.look.green : root.look.yellow
                        label: PomodoroStore.running ? "Running" : PomodoroStore.modeLabel
                    }
                }
                Tag {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    look: root.look
                    fill: root.look.inset
                    label: "Done: " + PomodoroStore.completedSessions
                }
            }

            // Mode switcher tabs
            Row {
                width: parent.width; spacing: 6
                Repeater {
                    model: [
                        { id: "focus", label: "Focus" },
                        { id: "short", label: "Short" },
                        { id: "long", label: "Long" },
                        { id: "stopwatch", label: "Watch" }
                    ]
                    delegate: Raised {
                        required property var modelData
                        objectName: "pomo-mode-" + modelData.id
                        look: root.look
                        width: Math.floor((parent.width - 18) / 4)
                        height: 30
                        label: modelData.label
                        fill: PomodoroStore.mode === modelData.id ? root.look.yellow : root.look.face
                        onClicked: PomodoroStore.setMode(modelData.id)
                    }
                }
            }

            // Main clock readout + brutalist progress bar
            Rectangle {
                width: parent.width
                height: 112
                radius: 12
                color: PomodoroStore.mode === "focus" ? root.look.coral
                    : PomodoroStore.mode === "stopwatch" ? root.look.purple : root.look.green
                border.width: 2; border.color: root.look.ink

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 28
                    spacing: 10

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: PomodoroStore.displayTime
                        font.family: root.look.bigFont.family
                        font.pixelSize: 44
                        font.weight: Font.Black
                        color: root.look.onFill
                    }

                    Rectangle {
                        width: parent.width; height: 10; radius: 5
                        color: root.look.paper
                        border.width: 2; border.color: root.look.ink
                        Rectangle {
                            height: parent.height - 4
                            x: 2; y: 2; radius: 3
                            width: Math.max(0, Math.round((parent.width - 4) * PomodoroStore.progress))
                            color: root.look.ink
                        }
                    }
                }
            }

            // Controls row
            Row {
                width: parent.width; spacing: 8
                Raised {
                    objectName: "pomo-toggle"
                    look: root.look
                    width: 118; height: 36
                    glyph: PomodoroStore.running ? "\ue769" : "\ue768"
                    label: PomodoroStore.running ? "Pause" : "Start"
                    fill: PomodoroStore.running ? root.look.yellow : root.look.green
                    onClicked: PomodoroStore.toggle()
                }
                Raised {
                    objectName: "pomo-reset"
                    look: root.look
                    width: 72; height: 36
                    label: "Reset"
                    fill: root.look.face
                    onClicked: PomodoroStore.reset()
                }
                Raised {
                    objectName: "pomo-skip"
                    look: root.look
                    visible: PomodoroStore.mode !== "stopwatch"
                    width: 56; height: 36
                    label: "Skip"
                    fill: root.look.accent
                    onClicked: PomodoroStore.skip()
                }
                Raised {
                    objectName: "pomo-plus5"
                    look: root.look
                    visible: PomodoroStore.mode !== "stopwatch"
                    width: 50; height: 36
                    label: "+5m"
                    fill: root.look.paper
                    onClicked: PomodoroStore.adjustMinutes(5)
                }
            }

            // Session dots & reset sessions
            Item {
                width: parent.width; height: 24
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Text { text: "Cycle"; font: root.look.smallFont; color: root.look.secondary; anchors.verticalCenter: parent.verticalCenter }
                    Repeater {
                        model: 4
                        delegate: Rectangle {
                            required property int index
                            anchors.verticalCenter: parent.verticalCenter
                            width: 12; height: 12; radius: 4
                            color: (PomodoroStore.completedSessions % 4) > index || (PomodoroStore.completedSessions > 0 && PomodoroStore.completedSessions % 4 === 0)
                                ? root.look.green : root.look.inset
                            border.width: 2; border.color: root.look.ink
                        }
                    }
                }
                Text {
                    visible: PomodoroStore.completedSessions > 0
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: "Clear count"
                    font: root.look.smallFont
                    color: root.look.secondary
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: PomodoroStore.resetSessions()
                    }
                }
            }
        }
    }
}
