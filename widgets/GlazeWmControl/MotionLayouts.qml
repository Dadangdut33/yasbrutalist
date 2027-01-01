pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "Profiles.js" as Profiles

Column {
    id: picker
    required property Look look
    required property string currentKey
    required property string currentName
    required property string style
    required property string workspace
    signal requested(string command)
    signal overviewRequested()
    signal styleRequested(string style)
    spacing: 7

    Row {
        width: parent.width
        spacing: 6
        Text {
            width: parent.width - active.width - overview.width - 2 * parent.spacing
            anchors.verticalCenter: parent.verticalCenter
            text: picker.workspace ? qsTr("Workspace %1").arg(picker.workspace) : qsTr("Focused layout")
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: picker.look.text
            font: picker.look.strongFont
        }
        Tag {
            id: active
            look: picker.look
            fill: picker.look.yellow
            label: picker.currentName || qsTr("Layout unavailable")
            anchors.verticalCenter: parent.verticalCenter
        }
        Raised {
            id: overview
            objectName: "motionwm-toggle-overview"
            look: picker.look
            label: qsTr("Overview")
            glyph: "\ue7f4"
            height: 29
            fill: picker.look.sky
            onClicked: picker.overviewRequested()
        }
    }

    Row {
        width: parent.width
        spacing: 6
        Text {
            width: parent.width - styleNiri.width - styleHypr.width - 2 * parent.spacing
            anchors.verticalCenter: parent.verticalCenter
            text: qsTr("Style mode")
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: picker.look.secondary
            font: picker.look.smallFont
        }
        Raised {
            id: styleNiri
            objectName: "motionwm-style-niri"
            look: picker.look
            width: 92
            height: 27
            label: qsTr("Niri")
            fill: picker.style === "niri" ? picker.look.yellow : picker.look.paper
            onClicked: if (picker.style !== "niri") picker.styleRequested("niri")
        }
        Raised {
            id: styleHypr
            objectName: "motionwm-style-hyprland"
            look: picker.look
            width: 92
            height: 27
            label: qsTr("Hyprland")
            fill: picker.style === "hyprland" ? picker.look.yellow : picker.look.paper
            onClicked: if (picker.style !== "hyprland") picker.styleRequested("hyprland")
        }
    }

    Grid {
        id: grid
        width: parent.width
        columns: 5
        spacing: 5
        Repeater {
            model: Profiles.profiles
            delegate: AbstractButton {
                id: choice
                required property var modelData
                readonly property bool current: modelData.key === picker.currentKey
                readonly property bool monocle: modelData.key === "monocle"
                readonly property color foreground: current ? Skin.readable(picker.look.yellow, picker.look.onFill) : picker.look.text
                objectName: monocle ? "motionwm-toggle-monocle" : "motionwm-layout-" + modelData.key
                width: Math.floor((grid.width - grid.spacing * 4) / 5)
                height: 52
                padding: 0
                hoverEnabled: true
                readonly property bool restricted: monocle && picker.style === "niri" && !current
                enabled: !restricted
                opacity: restricted ? 0.7 : 1
                text: monocle && current ? qsTr("Exit monocle") : modelData.label
                Accessible.name: modelData.label + (current ? qsTr(", active") : "")
                onClicked: picker.requested(monocle ? "toggle-monocle" : "layout " + modelData.key)
                background: Rectangle {
                    radius: 7
                    color: choice.current ? picker.look.yellow : choice.hovered ? picker.look.highlight : picker.look.inset
                    border.width: choice.visualFocus ? 3 : choice.current ? 2 : 1
                    border.color: picker.look.ink
                }
                contentItem: Item {
                    Column {
                        anchors.centerIn: parent
                        spacing: choice.restricted ? 0 : 4
                        LayoutGlyph {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 24
                            height: 17
                            profile: choice.modelData
                            tint: choice.foreground
                        }
                        Text {
                            width: choice.width - 6
                            text: choice.text
                            color: choice.foreground
                            font.family: "Segoe UI"
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 8
                            horizontalAlignment: Text.AlignHCenter
                        }
                        Text {
                            visible: choice.restricted
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("Hyprland only")
                            font.family: "Segoe UI"
                            font.pixelSize: 9
                            color: choice.foreground
                        }
                    }
                }
            }
        }
    }

    Row {
        width: parent.width
        spacing: 8
        Repeater {
            model: [
                {label: qsTr("← Previous"), key: "previous"},
                {label: qsTr("Auto layout"), key: "auto"},
                {label: qsTr("Next →"), key: "next"}
            ]
            Raised {
                required property var modelData
                objectName: "motionwm-layout-" + modelData.key
                look: picker.look
                width: Math.floor((picker.width - 16) / 3)
                height: 27
                label: modelData.label
                fill: picker.look.paper
                onClicked: picker.requested("layout " + modelData.key)
            }
        }
    }
}
