pragma ComponentBehavior: Bound
import QtQuick
import "../../shell/BrutKit"
import "../Pomodoro"

Column {
    id: empty
    required property Look kit
    required property var input
    property bool completed: false
    property bool showPomodoro: false
    spacing: 9; topPadding: 12; bottomPadding: 9
    Item {
        width: parent.width; height: 51
        Rectangle {
            anchors.centerIn: parent; width: 46; height: 44; radius: 12; rotation: -9
            color: empty.kit.yellow; border.width: 2; border.color: empty.kit.ink
            Text { anchors.centerIn: parent; text: "✓"; font.pixelSize: 26; color: empty.kit.onFill }
        }
        Rectangle { x: width/2 + parent.width/2 + 25; y: 1; width: 11; height: 11; rotation: 15; color: empty.kit.sky; border.width: 2; border.color: empty.kit.ink }
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: empty.completed ? "No completed tasks yet" : "You’re all caught up"
        font: empty.kit.titleFont; color: empty.kit.text
    }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter; spacing: 10
        Raised { label: "+ Add a task"; fill: empty.kit.sky; look: empty.kit; onClicked: empty.input.forceActiveFocus() }
        Raised {
            visible: empty.showPomodoro
            label: PomodoroStore.running ? "Pause" : "Focus"; look: empty.kit
            onClicked: {
                if (!PomodoroStore.running && PomodoroStore.mode !== "focus") PomodoroStore.setMode("focus")
                PomodoroStore.toggle()
            }
        }
    }
}
