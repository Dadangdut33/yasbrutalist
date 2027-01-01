pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../../BrutKit"
import "../../../BrutSkin"
import "../../Model.js" as Model

// An isolated sample. Selecting a preview tab never opens a real dashboard.
Rectangle {
    id: sample
    required property Look kit
    required property var config
    required property bool clipboardPage
    readonly property bool paste: Model.clipboardSettings(config).pasteOnSelect
    readonly property var tabs: Model.dashboardTabs(config).slice(0, 4)
    property int selected: 0
    implicitHeight: 122
    color: kit.inset; border.color: kit.ink; border.width: 2; radius: 12

    component SampleCard: Rectangle {
        width: Math.min(210, (sample.width - 110) / 2); height: 80; radius: 9
        color: sample.kit.face; border.color: sample.kit.ink; border.width: 2
        Rectangle {
            z: -1; x: 3; y: 3; width: parent.width; height: parent.height
            radius: 9; color: sample.kit.ink
        }
    }

    Row {
        visible: sample.clipboardPage
        anchors.centerIn: parent; spacing: 18
        SampleCard {
            rotation: -2
            Row {
                x: 12; y: 10; spacing: 7
                Text { text: "\ue77f"; font: sample.kit.iconFont; color: sample.kit.text }
                Text { text: "Clipboard+"; font: sample.kit.strongFont; color: sample.kit.text }
            }
            Rectangle {
                x: 10; y: 34; width: parent.width - 20; height: 34; radius: 6
                color: sample.kit.yellow; border.color: sample.kit.ink
                Text {
                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                    text: "Project ideas"; font: sample.kit.strongFont; color: Skin.chipText(parent.color)
                }
                Text {
                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    text: "↵"; font.pixelSize: 19; color: Skin.chipText(parent.color)
                }
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "→"; font.pixelSize: 28; font.bold: true; color: sample.kit.text
        }
        SampleCard {
            rotation: 2
            color: sample.paste ? sample.kit.sky : sample.kit.pink
            Text {
                x: 12; y: 10
                text: sample.paste ? "Pasted in your app" : "Copied to clipboard"
                font: sample.kit.strongFont; color: Skin.chipText(parent.color)
            }
            Rectangle {
                x: 10; y: 34; width: parent.width - 20; height: 34; radius: 6
                color: sample.kit.face; border.color: sample.kit.ink
                Text {
                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                    text: "Project ideas" + (sample.paste ? "│" : "")
                    color: sample.kit.text; font: sample.kit.strongFont
                }
            }
        }
    }

    Column {
        visible: !sample.clipboardPage
        anchors.centerIn: parent; spacing: 12
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Try the dashboard tabs"; font: sample.kit.strongFont; color: sample.kit.text
        }
        Row {
            id: demo
            anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
            opacity: reveal; scale: Motion.zoom(reveal)
            property real reveal: 1
            transform: Translate { y: Motion.slide(demo.reveal) }
            NumberAnimation {
                id: entrance
                target: demo; property: "reveal"; from: 0; to: 1
                duration: Motion.popupMs(300); easing.type: Easing.OutCubic
            }
            Repeater {
                model: sample.tabs
                AbstractButton {
                    id: tab
                    required property int index
                    required property var modelData
                    readonly property bool current: sample.selected === index
                    readonly property bool expanded: sample.config.dashboardCompactTabs === false || current || visualFocus
                    objectName: "welcome-tab-" + index
                    Accessible.name: modelData.label
                    padding: 0; height: 38
                    width: 40 + (expanded ? name.implicitWidth + 7 : 0)
                    Behavior on width { NumberAnimation { duration: Motion.ms(180); easing.type: Easing.OutCubic } }
                    onClicked: { sample.selected = index; sample.replay() }
                    background: Rectangle {
                        color: tab.current ? sample.kit.accent : tab.hovered ? sample.kit.highlight : sample.kit.face
                        radius: 7; border.color: sample.kit.ink; border.width: 2
                        Rectangle {
                            z: -1; x: 3; y: 3; width: parent.width; height: parent.height
                            radius: 7; color: sample.kit.ink
                        }
                    }
                    contentItem: Item {
                        clip: true
                        Text {
                            x: 12; anchors.verticalCenter: parent.verticalCenter; text: tab.modelData.icon
                            font: sample.kit.iconFont; color: Skin.chipText(tab.background.color)
                        }
                        Text {
                            id: name
                            x: 34; anchors.verticalCenter: parent.verticalCenter; text: tab.modelData.label
                            font: sample.kit.strongFont; color: Skin.chipText(tab.background.color)
                            opacity: tab.expanded ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Motion.ms(120) } }
                        }
                    }
                }
            }
        }
    }

    function replay() {
        if (Motion.popupMs(300)) entrance.restart()
        else { entrance.stop(); demo.reveal = 1 }
    }
}
