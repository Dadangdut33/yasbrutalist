pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import "../../shell/BrutKit"
import "../../shell/BrutShell"
import "../../shell/BrutSkin"

// Neo-brutalist Display projection (Win+P) bar widget with 4 Windows projection modes
// and direct link to Windows Display Settings.
Item {
    id: root
    required property BarBase bar
    readonly property QtObject settings: QtObject {
        property color textColor: root.bar.theme.colors.text
        property bool showLabel: false
        property int iconSize: 15
    }
    readonly property bool popupOpen: popup.visible

    readonly property Look look: Look {
        theme: root.bar.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    function togglePopup() {
        if (popup.visible) { popup.close(); return }
        Shell.systemQuick.refresh()
        Shell.placePopup(popup, root, bar, "center")
        popup.open()
        Qt.callLater(() => Shell.placePopup(popup, root, bar, "center"))
    }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Display projection, " + Shell.systemQuick.displayModeLabel()
    Accessible.onPressAction: togglePopup()
    Keys.onSpacePressed: togglePopup()
    Keys.onReturnPressed: togglePopup()

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 5
        Text {
            objectName: "display-bar-icon"
            Layout.alignment: Qt.AlignCenter
            text: "\ue7f4"
            font.family: root.bar.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }
        Text {
            visible: !root.bar.vertical && root.settings.showLabel
            Layout.alignment: Qt.AlignCenter
            text: Shell.systemQuick.displayModeLabel()
            font: root.bar.theme.bar.font
            color: root.settings.textColor
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.togglePopup()
    }

    MotionPopup {
        id: popup
        objectName: "display-popup"
        title: "Display projection"
        theme: root.bar.theme
        anchor: root
        readonly property bool connected: Skin.popupConnected
        readonly property int shadowSize: connected ? 0 : root.look.shadow
        width: 316 + shadowSize
        height: contentCol.implicitHeight + 32 + shadowSize
        backdropItem: cardSurface

        Rectangle {
            visible: !popup.connected
            x: root.look.shadow; y: x
            width: 316; height: popup.height - x
            radius: root.look.radius
            color: root.look.slab
            border.width: 2; border.color: root.look.ink
        }

        Rectangle {
            id: cardSurface
            width: 316
            height: popup.height - popup.shadowSize
            radius: root.look.radius
            color: Qt.alpha(root.look.paper, Skin.popupOpacity)
            border.width: popup.connected ? 2 : 3
            border.color: root.look.ink

            Column {
                id: contentCol
                x: 16; y: 16
                width: parent.width - 32
                spacing: 10

                Item {
                    width: parent.width; height: 28
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Rectangle {
                            width: 26; height: 26; radius: 7
                            color: root.look.sky; border.width: 2; border.color: root.look.ink
                            Text {
                                anchors.centerIn: parent
                                text: "\ue7f4"
                                font.family: root.look.iconFont.family; font.pixelSize: 13
                                color: Skin.readable(parent.color, root.look.onFill)
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Project (Win+P)"
                            font: root.look.titleFont; color: root.look.text
                        }
                    }
                    Raised {
                        objectName: "display-settings-btn"
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: root.look; height: 28
                        label: "Settings ↗"
                        fill: root.look.paper
                        onClicked: {
                            popup.close()
                            Qt.openUrlExternally("ms-settings:display")
                        }
                    }
                }

                Repeater {
                    model: Shell.systemQuick.displayModes
                    delegate: Rectangle {
                        id: modeCard
                        required property var modelData
                        readonly property bool active: Shell.systemQuick.displayTopology === modelData.id
                        objectName: "display-mode-" + modelData.id
                        width: contentCol.width
                        height: 52; radius: 9
                        color: active ? root.look.yellow : (modeArea.containsMouse ? root.look.highlight : root.look.inset)
                        border.width: active ? 2.5 : 2; border.color: root.look.ink

                        readonly property color fg: active ? Skin.readable(color, root.look.onFill) : root.look.text
                        readonly property color subFg: active ? Skin.readable(color, root.look.onFill) : root.look.secondary

                        Row {
                            x: 12; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 24; spacing: 10
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modeCard.modelData.glyph
                                font.family: root.look.iconFont.family; font.pixelSize: 17
                                color: modeCard.fg
                            }
                            Column {
                                width: parent.width - 34; spacing: 1
                                Text {
                                    text: (modeCard.active ? "✓  " : "") + modeCard.modelData.name
                                    font: root.look.strongFont; color: modeCard.fg
                                }
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    text: modeCard.modelData.desc
                                    font: root.look.smallFont; color: modeCard.subFg
                                }
                            }
                        }

                        MouseArea {
                            id: modeArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Shell.systemQuick.setDisplayMode(modeCard.modelData.id)
                        }
                    }
                }
            }
        }
    }
}
