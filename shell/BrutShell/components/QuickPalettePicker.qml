pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import ".."
import "../../BrutKit"
import "../../BrutSkin"

Rectangle {
    id: chooser
    required property Look kit
    required property string prefix
    signal closeRequested()
    objectName: prefix + "-palette-chooser"
    implicitHeight: palCol.implicitHeight + 20
    height: implicitHeight
    radius: 10
    color: chooser.kit.inset
    border.width: 2; border.color: chooser.kit.ink

    Column {
        id: palCol
        x: 10; y: 10; width: parent.width - 20; spacing: 8
        Item {
            width: parent.width; height: 26
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - actions.width - 8; elide: Text.ElideRight
                text: "Palette  ·  " + Skin.current.name
                font: chooser.kit.strongFont; color: chooser.kit.text
            }
            Row {
                id: actions
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 6
                Raised {
                    look: chooser.kit
                    height: 24; label: Shell.matugen.busy ? "Working…" : "Matugen"
                    fill: chooser.kit.purple; enabled: !Shell.matugen.busy
                    onClicked: Shell.matugen.generate()
                }
                Raised {
                    look: chooser.kit
                    height: 24; label: "Done"
                    onClicked: chooser.closeRequested()
                }
            }
        }
        Flow {
            width: parent.width
            spacing: 6
            Repeater {
                model: Skin.themes
                delegate: AbstractButton {
                    id: swatchBtn
                    required property var modelData
                    readonly property bool active: Skin.current.id === modelData.id
                    objectName: chooser.prefix + "-palette-" + modelData.id
                    width: Math.floor((parent.width - 12) / 3)
                    height: 40; padding: 0
                    Accessible.name: "Palette " + modelData.name
                    onClicked: Skin.select(modelData.id)

                    background: Rectangle {
                        radius: 7
                        color: swatchBtn.modelData.paper
                        border.color: swatchBtn.active ? chooser.kit.yellow : swatchBtn.modelData.ink
                        border.width: swatchBtn.active || swatchBtn.hovered || swatchBtn.activeFocus ? 3 : 2
                    }
                    contentItem: Item {
                        Column {
                            anchors.fill: parent; anchors.margins: 5; spacing: 2
                            Row {
                                spacing: 4
                                Repeater {
                                    model: [swatchBtn.modelData.accent, swatchBtn.modelData.green, swatchBtn.modelData.pink, swatchBtn.modelData.yellow]
                                    delegate: Rectangle {
                                        required property color modelData
                                        width: 9; height: 7; radius: 2
                                        color: modelData
                                        border.width: 1; border.color: swatchBtn.modelData.ink
                                    }
                                }
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: swatchBtn.modelData.name; textFormat: Text.PlainText
                                font.family: "Segoe UI"; font.pixelSize: 10
                                font.weight: swatchBtn.active ? Font.Black : Font.Bold
                                color: swatchBtn.modelData.text
                            }
                        }
                    }
                }
            }
        }
    }
}
