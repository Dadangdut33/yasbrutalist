pragma ComponentBehavior: Bound
import QtQuick
import "../../../BrutKit"
import "../../../BrutSkin"

// Decorative sample. Neither the chart nor the clock reads any activity data.
Item {
    id: art
    required property Look kit
    required property bool screenTime
    required property bool network
    implicitWidth: 190
    implicitHeight: 110
    Accessible.ignored: true

    component Sticker: Rectangle {
        border.width: 2
        border.color: art.kit.ink
        radius: 10
        Rectangle {
            z: -1; x: 4; y: 4
            width: parent.width; height: parent.height
            radius: parent.radius; color: art.kit.ink
        }
    }
    Sticker {
        x: 32; y: 14; width: 128; height: 80
        rotation: -5; color: art.kit.paper
        Row {
            x: 12; y: 10; spacing: 4
            Repeater {
                model: [art.kit.coral, art.kit.yellow, art.kit.green]
                Rectangle {
                    required property color modelData
                    width: 8; height: 8; radius: 4
                    color: modelData; border.color: art.kit.ink
                }
            }
        }
        Rectangle { y: 24; width: parent.width; height: 2; color: art.kit.ink }
        Row {
            x: 15; y: 32; spacing: 5; height: 36
            Repeater {
                model: [15, 28, 19, 34, 23, 12, 30]
                Rectangle {
                    required property int index
                    required property int modelData
                    anchors.bottom: parent.bottom
                    width: 10; height: art.screenTime || art.network ? modelData : 5
                    radius: 3; border.color: art.kit.ink; border.width: 1
                    color: index % 2 ? art.kit.accent : art.kit.teal
                    Behavior on height { NumberAnimation { duration: Motion.ms(160); easing.type: Easing.OutCubic } }
                }
            }
        }
    }
    Sticker {
        x: 129; y: 48; width: 52; height: 46; rotation: 8
        color: art.network ? art.kit.pink : art.kit.inset
        Text {
            anchors.centerIn: parent; text: "↓↑"
            font.pixelSize: 24; font.weight: Font.Black
            color: Skin.chipText(parent.color)
        }
    }
    Sticker {
        x: 3; y: 35; width: 54; height: 54; radius: 27
        color: art.screenTime ? art.kit.sky : art.kit.inset
        Repeater {
            model: [0, 90, 180, 270]
            Item {
                required property int modelData
                anchors.fill: parent; rotation: modelData
                Rectangle { x: 26; y: 5; width: 2; height: 4; color: art.kit.ink }
            }
        }
        Rectangle { x: 25; y: 11; width: 4; height: 18; radius: 2; color: art.kit.ink }
        Rectangle { x: 25; y: 25; width: 4; height: 14; radius: 2; rotation: -55; transformOrigin: Item.Top; color: art.kit.ink }
    }
}
