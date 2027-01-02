pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

// Shared Windows Native vs Shell Layer engine comparison cards with benefits.
RowLayout {
    id: picker

    required property Look kit
    required property string engine
    property string objectPrefix: "wp-engine-"

    signal selected(string engineId)

    spacing: 12

    Repeater {
        model: Model.wallpaperEngines
        delegate: Item {
            id: wpEngWrap
            required property var modelData
            readonly property bool selected: picker.engine === modelData.id
            readonly property bool isShell: modelData.id === "shell"
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.fillHeight: true
            implicitHeight: wpEngInner.implicitHeight + 30

            // Crisp offset neo-brutalist shadow on the active engine card
            Rectangle {
                visible: wpEngWrap.selected
                x: 4; y: 4
                width: parent.width - 4
                height: parent.height - 4
                radius: 12
                color: picker.kit.ink
            }

            AbstractButton {
                id: wpEngCard
                objectName: picker.objectPrefix + wpEngWrap.modelData.id
                x: 0; y: 0
                width: parent.width - (wpEngWrap.selected ? 4 : 0)
                height: parent.height - (wpEngWrap.selected ? 4 : 0)
                padding: 0
                activeFocusOnTab: true
                Accessible.name: wpEngWrap.modelData.name + ", " + wpEngWrap.modelData.tag
                Keys.onSpacePressed: clicked()
                Keys.onReturnPressed: clicked()
                onClicked: picker.selected(wpEngWrap.modelData.id)

                background: Rectangle {
                    radius: 12
                    color: wpEngWrap.selected ? picker.kit.paper : (wpEngCard.hovered ? picker.kit.highlight : picker.kit.inset)
                    border.width: wpEngWrap.selected || wpEngCard.visualFocus ? 3 : 2
                    border.color: wpEngCard.visualFocus ? picker.kit.accent : picker.kit.ink
                }

                contentItem: Column {
                    id: wpEngInner
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                    spacing: 10

                    RowLayout {
                        width: parent.width
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 8
                            color: wpEngWrap.isShell ? picker.kit.teal : picker.kit.yellow
                            border.width: 2; border.color: picker.kit.ink
                            Text {
                                anchors.centerIn: parent
                                text: wpEngWrap.modelData.icon || "\ue91b"
                                font.family: picker.kit.iconFont.family; font.pixelSize: 16
                                color: Skin.readable(parent.color, picker.kit.onFill)
                            }
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: wpEngWrap.modelData.name
                                font: picker.kit.strongFont; color: picker.kit.text
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: wpEngWrap.modelData.tag
                                font: picker.kit.smallFont; color: picker.kit.secondary
                            }
                        }

                        Tag {
                            look: picker.kit
                            fill: wpEngWrap.selected ? picker.kit.green : picker.kit.face
                            label: wpEngWrap.selected ? "✓ Active" : "Select"
                        }
                    }

                    Rectangle { width: parent.width; height: 1.5; color: picker.kit.ink; opacity: 0.16 }

                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: wpEngWrap.modelData.summary || wpEngWrap.modelData.desc
                        font: picker.kit.smallFont
                        color: picker.kit.text
                    }

                    Column {
                        width: parent.width
                        spacing: 5
                        Repeater {
                            model: wpEngWrap.modelData.bullets || []
                            delegate: RowLayout {
                                required property string modelData
                                width: parent.width
                                spacing: 7
                                Rectangle {
                                    Layout.preferredWidth: 6; Layout.preferredHeight: 6; radius: 3
                                    Layout.alignment: Qt.AlignTop; Layout.topMargin: 5
                                    color: wpEngWrap.isShell ? picker.kit.teal : picker.kit.accent
                                    border.width: 1; border.color: picker.kit.ink
                                }
                                Text {
                                    Layout.fillWidth: true
                                    wrapMode: Text.WordWrap
                                    text: modelData
                                    font: picker.kit.smallFont
                                    color: picker.kit.secondary
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
