pragma ComponentBehavior: Bound
import QtQuick
import "../../BrutSkin"

// Reusable neo-brutalist animated loading banner with sweeping indeterminate track
// or determinate percentage bar (`progress: 0..100`). Respects Motion.speed === 0.
Rectangle {
    id: banner

    required property Look look
    property string title: "Loading…"
    property string detail: ""
    property color tone: look.yellow
    property int progress: -1 // -1 = indeterminate, 0..100 = determinate percentage
    readonly property bool determinate: progress >= 0
    readonly property int clampedProgress: Math.max(0, Math.min(100, progress))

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
                width: Math.max(80, parent.width - 46 - (pctBadge.visible ? pctBadge.width + 10 : 0))
                spacing: 1
                Text {
                    objectName: "loading-banner-title"
                    width: parent.width; elide: Text.ElideRight
                    text: banner.title
                    font: banner.look.strongFont; color: banner.look.text
                }
                Text {
                    objectName: "loading-banner-detail"
                    visible: banner.detail !== ""
                    width: parent.width; wrapMode: Text.WordWrap
                    text: banner.detail
                    font: banner.look.smallFont; color: banner.look.secondary
                }
            }

            Rectangle {
                id: pctBadge
                objectName: "loading-banner-percent"
                visible: banner.determinate
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(46, pctTxt.implicitWidth + 14)
                height: 24; radius: 6
                color: banner.tone
                border.width: 1.5; border.color: banner.look.ink
                Text {
                    id: pctTxt
                    anchors.centerIn: parent
                    text: banner.clampedProgress + "%"
                    font.family: "Cascadia Mono"; font.pixelSize: 11; font.weight: Font.Black
                    color: Skin.readable(parent.color, banner.look.onFill)
                }
            }
        }

        // Progress track (determinate fill when progress >= 0, sweeping runner otherwise)
        Rectangle {
            id: track
            width: parent.width
            height: 10; radius: 5
            color: banner.look.paper
            border.width: 1.5; border.color: banner.look.ink
            clip: true

            Rectangle {
                id: fillBar
                visible: banner.determinate
                x: 0; y: 0
                height: parent.height
                width: banner.clampedProgress > 0 ? Math.max(8, Math.round(track.width * banner.clampedProgress / 100)) : 0
                radius: 4
                color: banner.tone
                border.width: width > 0 ? 1 : 0; border.color: banner.look.ink
                Behavior on width {
                    enabled: Motion.speed > 0 && banner.determinate
                    NumberAnimation { duration: Motion.ms(140); easing.type: Easing.OutCubic }
                }
            }

            Rectangle {
                id: runner
                visible: !banner.determinate
                readonly property real span: Math.max(48, track.width * 0.28)
                width: span
                height: parent.height
                radius: 4
                color: banner.tone
                border.width: 1; border.color: banner.look.ink
                x: Motion.speed > 0 ? pos : Math.round((track.width - span) / 2)
                property real pos: -span
                SequentialAnimation on pos {
                    running: banner.visible && !banner.determinate && Motion.speed > 0
                    loops: Animation.Infinite
                    NumberAnimation { from: -runner.span; to: track.width; duration: Math.max(700, Motion.ms(1150)); easing.type: Easing.InOutQuad }
                }
            }
        }
    }
}
