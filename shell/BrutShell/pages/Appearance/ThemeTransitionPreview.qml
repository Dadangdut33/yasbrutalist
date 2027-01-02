pragma ComponentBehavior: Bound
import QtQuick
import "../../../BrutKit"
import "../../../BrutSkin"
import "../../Model.js" as Model

// Alternate two sample bars without writing the theme file or exporting colors.
Item {
    id: demo
    objectName: "theme-transition-sample"
    required property Look kit
    required property var profile
    implicitHeight: 62
    property bool night: false
    property var snapshot: null
    property real progress: 1
    property string effect: ""
    property int revision: 0

    function play() {
        const request = ++revision
        animation.stop()
        snapshot = null
        effect = Model.pickTransition(profile)
        const ms = Motion.ms(profile.duration)
        if (!effect || !ms || !visible) {
            night = !night
            return
        }
        const started = sample.grabToImage(frame => {
            if (!demo || request !== demo.revision) return
            demo.snapshot = frame
            demo.night = !demo.night
            animation.duration = ms
            animation.restart()
        })
        if (!started) night = !night
    }

    NumberAnimation {
        id: animation
        target: demo; property: "progress"
        from: 0; to: 1
        easing.type: Easing.InOutSine
        onFinished: demo.snapshot = null
    }

    Rectangle {
        id: sample
        anchors.fill: parent
        readonly property var palette: Skin.staticThemes.find(t => t.id === (demo.night ? "night" : "paper"))
        color: palette.paper
        radius: 10
        border.width: 2
        border.color: palette.ink

        Row {
            x: 12; spacing: 6; anchors.verticalCenter: parent.verticalCenter
            Repeater {
                model: ["yellow", "pink", "green"]
                delegate: Rectangle {
                    required property string modelData
                    required property int index
                    width: 34; height: 32; radius: 7
                    color: sample.palette[modelData]
                    border.color: sample.palette.ink; border.width: 2
                    Text {
                        anchors.centerIn: parent
                        text: ["\ue7f4", "\ue8d6", "\ue713"][index]
                        font: demo.kit.iconFont
                        color: sample.palette.onFill
                    }
                }
            }
        }
        Text {
            anchors.centerIn: parent
            text: sample.palette.name
            color: sample.palette.text
            font: demo.kit.strongFont
        }
        Rectangle {
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            width: 74; height: 32; radius: 7
            color: sample.palette.accent
            border.width: 2; border.color: sample.palette.ink
            Text { anchors.centerIn: parent; text: "12:34"; font: demo.kit.strongFont; color: sample.palette.onFill }
        }
    }
    Loader {
        anchors.fill: parent
        active: demo.snapshot !== null
        sourceComponent: ThemeTransitionFrame {
            imageSource: demo.snapshot?.url ?? ""
            progress: demo.progress
            effect: demo.effect
        }
    }
}
