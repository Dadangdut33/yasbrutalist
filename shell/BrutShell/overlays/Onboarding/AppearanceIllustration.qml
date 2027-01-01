pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../../BrutSkin"
import "../../Model.js" as Model

// Use the actual screen layout, including joined frame edges and vertical bars.
BarPreview {
    id: desktop
    showCaption: false
    readonly property bool attached: Model.popupStyle(state) === "connected"
    readonly property int inset: Math.round((spec.thickness + (spec.style === "frame" ? 0 : spec.gap ?? 0)) * unit) + 4
    readonly property int distance: inset + (attached ? -1 : 10)
    Rectangle {
        id: panel
        width: Math.min(138, desktop.width - 70); height: 58
        x: desktop.spec.edge === "left" ? desktop.distance
           : desktop.spec.edge === "right" ? desktop.width - width - desktop.distance
           : Math.round((desktop.width - width) / 2)
        y: desktop.spec.edge === "top" ? desktop.distance
           : desktop.spec.edge === "bottom" ? desktop.height - height - desktop.distance
           : Math.round((desktop.height - height) / 2)
        Behavior on x { NumberAnimation { duration: Motion.ms(150); easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Motion.ms(150); easing.type: Easing.OutCubic } }
        color: desktop.paper.paper; radius: 8
        border.width: 2; border.color: desktop.paper.ink
        Rectangle {
            x: 3; y: 3; z: -1; radius: panel.radius
            width: panel.width; height: panel.height; color: desktop.paper.ink
        }
        Row {
            x: 8; y: 8; spacing: 4
            Repeater {
                model: ["\ue701", "\ue702", "\ue708"]
                Rectangle {
                    required property int index
                    required property string modelData
                    width: Math.floor((panel.width - 24) / 3); height: 22
                    radius: 5; border.color: desktop.paper.ink
                    color: [desktop.paper.accent, desktop.paper.pink, desktop.paper.yellow][index]
                    Text {
                        anchors.centerIn: parent; text: modelData
                        font.family: "Segoe Fluent Icons"; font.pixelSize: 12
                        color: Skin.chipText(parent.color)
                    }
                }
            }
        }
        Rectangle {
            x: 9; y: 38; width: panel.width - 18; height: 9; radius: 5
            color: desktop.paper.inset; border.color: desktop.paper.ink
            Rectangle {
                width: parent.width * 0.65; height: parent.height; radius: 5
                color: desktop.paper.teal; border.color: desktop.paper.ink
                Rectangle {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: 10; height: 13; radius: 3; color: desktop.paper.face
                    border.color: desktop.paper.ink; border.width: 2
                }
            }
        }
    }
}
