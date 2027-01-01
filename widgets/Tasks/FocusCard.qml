pragma ComponentBehavior: Bound
import QtQuick
import "../../shell/BrutKit"
import "../Pomodoro"

Rectangle {
    id: card
    required property Look kit
    implicitHeight: 143
    radius: 12; color: kit.inset; border.width: 2; border.color: kit.ink
    Row {
        x: 12; y: 11; width: parent.width - 24; spacing: 6
        Repeater {
            model: ["focus", "short", "long", "stopwatch"]
            delegate: Raised {
                required property string modelData
                required property int index
                width: (card.width - 45) / 4; height: 27; look: card.kit
                label: ["Focus", "Break", "Long", "Watch"][index]
                fill: PomodoroStore.mode === modelData ? card.kit.sky : card.kit.face
                onClicked: if (PomodoroStore.mode !== modelData) PomodoroStore.setMode(modelData)
            }
        }
    }
    Text {
        x: 14; y: 45; width: parent.width - 136; height: 43
        text: PomodoroStore.displayTime; font.family: "Cascadia Mono"; font.pixelSize: 34; font.bold: true
        fontSizeMode: Text.Fit; color: card.kit.text
    }
    Text {
        x: 15; y: 91; width: parent.width-133
        text: PomodoroStore.running ? PomodoroStore.modeLabel + " in progress"
            : (TasksStore.tasks.find(t => !t.done)?.text || "Ready when you are")
        font: card.kit.smallFont; textFormat: Text.PlainText; color: card.kit.secondary; elide: Text.ElideRight
    }
    Row {
        anchors { right: parent.right; rightMargin: 16 } y: 56; spacing: 10
        Raised { look: card.kit; width: 40; height: 42; glyph: "\ue72c"; Accessible.name: "Reset timer"; onClicked: PomodoroStore.reset() }
        Raised {
            objectName: "tasks-focus-toggle"; look: card.kit; width: 52; height: 42; fill: card.kit.yellow
            glyph: PomodoroStore.running ? "\ue769" : "\ue768"
            Accessible.name: PomodoroStore.running ? "Pause timer" : "Start timer"
            onClicked: PomodoroStore.toggle()
        }
    }
    Row {
        x: 14; y: 119; spacing: 5
        Repeater {
            model: 4
            delegate: Rectangle {
                required property int index
                width: (card.width - 43)/4; height: 9; radius: 4; color: card.kit.face
                Rectangle { height: parent.height; width: parent.width * Math.max(0,Math.min(1,PomodoroStore.progress*4-parent.index)); radius: 4; color: card.kit.green }
                Rectangle { anchors.fill: parent; radius: 4; color: "transparent"; border.width: 1; border.color: card.kit.ink }
            }
        }
    }
}
