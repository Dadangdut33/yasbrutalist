pragma ComponentBehavior: Bound
import QtQuick
import "../../BrutSkin"

// Reusable neo-brutalist animated loading banner with sweeping indeterminate progress track
// and pulsing indicator dots. Respects Motion.speed === 0 (reduced / instant motion).
Rectangle {
    id: banner

    required property Look look
    property string title: "Loading…"
    property string detail: ""
    property color tone: look.yellow

    width: parent ? parent.width : 320
    implicitHeight: innerCol.implicitHeight + 22
    height: implicitHeight
    radius: 10
    color: look.inset
    border.width: 2
    border.color: look.ink

    Column {
        id: innerCol
        x: 14; y: 11
        width: parent.width - 28
        spacing: 8

        Row {
            width: parent.width
            spacing: 10

            // 3 bouncing neo-brutalist squares
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: 3
                    delegate: Rectangle {
                        id: dot
                        required property int index
                        width: 8; height: 8; radius: 2
                        color: banner.tone
                        border.width: 1.5; border.color: banner.look.ink
                        property real lift: 0
                        transform: Translate { y: dot.lift }
                        SequentialAnimation on lift {
                            running: banner.visible && Motion.speed > 0
                            loops: Animation.Infinite
                            PauseAnimation { duration: dot.index * 130 }
                            NumberAnimation { to: -4; duration: 220; easing.type: Easing.OutCubic }
                            NumberAnimation { to: 0; duration: 220; easing.type: Easing.InCubic }
                            PauseAnimation { duration: (2 - dot.index) * 130 + 180 }
                        }
                    }
                }
            }

            Column {
                width: parent.width - 46
                spacing: 1
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: banner.title
                    font: banner.look.strongFont; color: banner.look.text
                }
                Text {
                    visible: banner.detail !== ""
                    width: parent.width; wrapMode: Text.WordWrap
                    text: banner.detail
                    font: banner.look.smallFont; color: banner.look.secondary
                }
            }
        }

        // Indeterminate sweeping progress track
        Rectangle {
            id: track
            width: parent.width
            height: 8; radius: 4
            color: banner.look.paper
            border.width: 1.5; border.color: banner.look.ink
            clip: true

            Rectangle {
                id: runner
                readonly property real span: Math.max(48, track.width * 0.28)
                width: span
                height: parent.height
                radius: 3
                color: banner.tone
                border.width: 1; border.color: banner.look.ink
                x: Motion.speed > 0 ? pos : Math.round((track.width - span) / 2)
                property real pos: -span
                SequentialAnimation on pos {
                    running: banner.visible && Motion.speed > 0
                    loops: Animation.Infinite
                    NumberAnimation { from: -runner.span; to: track.width; duration: Math.max(700, Motion.ms(1150)); easing.type: Easing.InOutQuad }
                }
            }
        }
    }
}
