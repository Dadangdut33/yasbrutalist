pragma ComponentBehavior: Bound

import QtQuick
import "../../BrutKit"
import "../Model.js" as Model

// Interactive live preview stage showing how widget popups enter below a mini bar.
Rectangle {
    id: stage

    required property Look kit
    required property string effect
    property string animationSpeed: "Normal"
    property string replayObjectName: "motion-replay-btn"

    property real demoReveal: 1
    readonly property string eff: effect || "slide"
    readonly property real spd: Model.speed(animationSpeed || "Normal")
    readonly property int effDuration: eff === "none" ? 0 : Math.round(215 * spd)
    readonly property real demoSlide: (eff === "slide" || eff === "slideOnly") ? 18 * (1 - demoReveal) : 0
    readonly property real demoZoom: eff === "zoom" ? (0.90 + 0.10 * demoReveal) : 1
    readonly property real demoOpacity: eff === "slideOnly" ? (demoReveal > 0.01 ? 1 : 0) : demoReveal

    function replay() {
        demoSeq.stop()
        if (effDuration <= 0) {
            demoReveal = 0
            demoInstantTimer.restart()
        } else {
            demoReveal = 0
            demoSeq.restart()
        }
    }

    implicitHeight: 146
    height: 146
    radius: 11
    color: stage.kit.inset
    border.width: 2
    border.color: stage.kit.ink
    clip: true

    Timer {
        id: demoInstantTimer
        interval: 90
        onTriggered: stage.demoReveal = 1
    }

    SequentialAnimation {
        id: demoSeq
        PauseAnimation { duration: 60 }
        NumberAnimation {
            target: stage
            property: "demoReveal"
            from: 0
            to: 1
            duration: Math.max(1, stage.effDuration)
            easing.type: Easing.OutQuart
        }
    }

    // Mini top bar
    Rectangle {
        x: 16; y: 12; width: parent.width - 32; height: 26; radius: 7
        color: stage.kit.paper; border.width: 2; border.color: stage.kit.ink
        Row {
            x: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 6
            Rectangle { width: 34; height: 14; radius: 4; color: stage.kit.yellow; border.width: 1; border.color: stage.kit.ink }
            Rectangle { width: 50; height: 14; radius: 4; color: stage.kit.pink; border.width: 1; border.color: stage.kit.ink }
        }
        Rectangle {
            anchors.centerIn: parent
            width: 48; height: 16; radius: 4
            color: stage.kit.accent; border.width: 1.5; border.color: stage.kit.ink
            Text {
                anchors.centerIn: parent
                text: "19:42"
                font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                color: stage.kit.onFill
            }
        }
    }

    // Animated mini popup card directly below bar center
    Item {
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 46 }
        width: 210; height: 84
        opacity: stage.demoOpacity
        scale: stage.demoZoom
        transform: Translate { y: -stage.demoSlide }

        Rectangle {
            x: 4; y: 4; width: parent.width; height: parent.height; radius: 10
            color: stage.kit.slab; border.width: 2; border.color: stage.kit.ink
        }
        Rectangle {
            width: parent.width; height: parent.height; radius: 10
            color: stage.kit.face; border.width: 2; border.color: stage.kit.ink
            Column {
                anchors { fill: parent; margins: 10 }
                spacing: 6
                Row {
                    spacing: 6
                    Rectangle { width: 14; height: 14; radius: 4; color: stage.kit.green; border.width: 1.5; border.color: stage.kit.ink }
                    Text {
                        text: ({ slide: "Slide + fade", slideOnly: "Slide only", fade: "Fade", zoom: "Zoom + fade", none: "Instant" })[stage.eff] ?? "Popup"
                        font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                        color: stage.kit.text
                    }
                }
                Rectangle {
                    width: parent.width; height: 10; radius: 4
                    color: stage.kit.inset; border.width: 1; border.color: stage.kit.ink
                    Rectangle { width: parent.width * 0.68; height: parent.height; radius: 4; color: stage.kit.accent }
                }
                Row {
                    spacing: 6
                    Rectangle { width: 54; height: 20; radius: 5; color: stage.kit.yellow; border.width: 1.5; border.color: stage.kit.ink }
                    Rectangle { width: 54; height: 20; radius: 5; color: stage.kit.sky; border.width: 1.5; border.color: stage.kit.ink }
                    Rectangle { width: 54; height: 20; radius: 5; color: stage.kit.paper; border.width: 1.5; border.color: stage.kit.ink }
                }
            }
        }
    }

    Raised {
        objectName: stage.replayObjectName
        anchors { right: parent.right; bottom: parent.bottom; margins: 10 }
        look: stage.kit; height: 30; label: "Replay"; glyph: "\ue72c"
        fill: stage.kit.yellow
        onClicked: stage.replay()
    }
}
