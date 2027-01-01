pragma ComponentBehavior: Bound
import QtQuick
import "../../../../widgets/Pomodoro"
import "../../Model.js" as Model

TileContent {
    id: tile

    Item {
        id: pomoTop
        width: parent.width; height: Math.max(18, Math.round(22 * tile.factor))
        Text {
            id: pomoHead
            objectName: "desktop-pomo-heading"
            anchors { left: parent.left; right: pomoDone.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: {
                const custom = String(Model.desktopCaption(tile.spec) ?? "").trim().replace(/^'(.*)'$/, "$1")
                return custom !== "" ? custom : (PomodoroStore.modeLabel.toUpperCase() + (PomodoroStore.running ? " · LIVE" : ""))
            }
            font.family: "Segoe UI"
            font.pixelSize: Math.max(10, Math.round(12 * tile.factor))
            font.weight: Font.Black
            font.letterSpacing: 0.8
            color: tile.fgColor
        }
        Text {
            id: pomoDone
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: "Done: " + PomodoroStore.completedSessions
            font.family: "Segoe UI"
            font.pixelSize: Math.max(10, Math.round(11 * tile.factor))
            font.weight: Font.Bold
            color: tile.fgColor
            opacity: 0.85
        }
    }

    Text {
        objectName: "desktop-pomo-time"
        anchors {
            top: pomoTop.bottom; topMargin: 2
            bottom: pomoBar.top; bottomMargin: Math.max(4, Math.round(6 * tile.factor))
            left: parent.left; right: parent.right
        }
        verticalAlignment: Text.AlignVCenter
        text: PomodoroStore.displayTime
        textFormat: Text.PlainText
        font.pixelSize: Math.max(22, Math.round(44 * tile.factor))
        minimumPixelSize: 16
        font.weight: Font.Black
        fontSizeMode: Text.Fit
        elide: Text.ElideRight
        color: tile.fgColor
    }

    Rectangle {
        id: pomoBar
        anchors { left: parent.left; right: parent.right; bottom: pomoBtns.top; bottomMargin: Math.max(6, Math.round(8 * tile.factor)) }
        height: Math.max(6, Math.round(8 * tile.factor))
        radius: height / 2
        color: tile.paletteSet.paper
        border.width: 2; border.color: tile.paletteSet.ink
        Rectangle {
            x: 2; y: 2
            height: Math.max(0, parent.height - 4)
            width: Math.max(0, Math.round((parent.width - 4) * PomodoroStore.progress))
            radius: height / 2
            color: tile.paletteSet.ink
        }
    }

    Row {
        id: pomoBtns
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Math.max(24, Math.round(28 * tile.factor))
        spacing: 8
        Rectangle {
            width: (parent.width - 8) * 0.56; height: parent.height; radius: 7
            color: PomodoroStore.running ? tile.paletteSet.yellow : tile.paletteSet.green
            border.width: 2; border.color: tile.paletteSet.ink
            Text {
                anchors.centerIn: parent
                text: PomodoroStore.running ? "Pause" : "Start"
                font.family: "Segoe UI"; font.pixelSize: Math.max(10, Math.round(12 * tile.factor)); font.weight: Font.Bold
                color: tile.paletteSet.onFill
            }
        }
        Rectangle {
            width: (parent.width - 8) * 0.44; height: parent.height; radius: 7
            color: tile.paletteSet.paper
            border.width: 2; border.color: tile.paletteSet.ink
            Text {
                anchors.centerIn: parent
                text: "Reset"
                font.family: "Segoe UI"; font.pixelSize: Math.max(10, Math.round(12 * tile.factor)); font.weight: Font.Bold
                color: tile.paletteSet.text
            }
        }
    }
}
