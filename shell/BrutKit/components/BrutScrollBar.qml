import QtQuick
import QtQuick.Controls.Basic
import "../../BrutSkin"

// Bold, easy-to-grab neo-brutalist vertical scrollbar for Flickables & ListViews.
ScrollBar {
    id: bar

    required property Look look

    policy: ScrollBar.AsNeeded
    hoverEnabled: true
    interactive: true
    minimumSize: 0.14
    implicitWidth: orientation === Qt.Horizontal ? 40 : 14
    implicitHeight: orientation === Qt.Horizontal ? 14 : 40
    padding: 2

    background: Rectangle {
        radius: 7
        color: bar.look.inset
        border.width: bar.hovered || bar.pressed ? 2 : 1
        border.color: bar.look.ink
        opacity: bar.size < 1.0 ? (bar.hovered || bar.pressed ? 0.92 : 0.48) : 0
        Behavior on opacity { enabled: Motion.speed > 0; NumberAnimation { duration: Motion.ms(110) } }
    }

    contentItem: Rectangle {
        implicitWidth: bar.orientation === Qt.Horizontal ? 40 : 10
        implicitHeight: bar.orientation === Qt.Horizontal ? 10 : 40
        radius: 5
        color: bar.pressed ? bar.look.accent
            : bar.hovered ? bar.look.yellow
            : bar.look.secondary
        border.width: 2
        border.color: bar.look.ink
        opacity: bar.size < 1.0 ? 1 : 0
        Behavior on color { enabled: Motion.speed > 0; ColorAnimation { duration: Motion.ms(90) } }
    }
}
