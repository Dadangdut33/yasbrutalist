pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import "../../shell/BrutKit"
import "../../shell/BrutShell"
import "../../shell/BrutSkin"

// Neo-brutalist Windows Accessibility (Win+A Accessibility menu) bar widget.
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
    Accessible.name: "Accessibility"
    Accessible.onPressAction: togglePopup()
    Keys.onSpacePressed: togglePopup()
    Keys.onReturnPressed: togglePopup()

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 5
        Text {
            objectName: "a11y-bar-icon"
            Layout.alignment: Qt.AlignCenter
            text: "\ue776"
            font.family: root.bar.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }
        Text {
            visible: !root.bar.vertical && root.settings.showLabel
            Layout.alignment: Qt.AlignCenter
            text: "Accessibility"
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
        objectName: "accessibility-popup"
        title: "Accessibility"
        theme: root.bar.theme
        anchor: root
        readonly property bool connected: Skin.popupConnected
        readonly property int shadowSize: connected ? 0 : root.look.shadow
        width: 356 + shadowSize
        height: Math.min(contentCol.implicitHeight + 36, 480) + shadowSize
        backdropItem: cardSurface

        Rectangle {
            visible: !popup.connected
            x: root.look.shadow; y: x
            width: 356; height: popup.height - x
            radius: root.look.radius
            color: root.look.slab
            border.width: 2; border.color: root.look.ink
        }

        Rectangle {
            id: cardSurface
            width: 356
            height: popup.height - popup.shadowSize
            radius: root.look.radius
            color: Qt.alpha(root.look.paper, Skin.popupOpacity)
            border.width: popup.connected ? 2 : 3
            border.color: root.look.ink

            Flickable {
                id: scroll
                anchors { fill: parent; margins: 16 }
                contentWidth: width
                contentHeight: contentCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: BrutScrollBar { look: root.look }
                SmoothWheel { flickable: scroll; step: 72 }

                Column {
                    id: contentCol
                    width: scroll.width - (scroll.contentHeight > scroll.height + 1 ? 14 : 0)
                    spacing: 12

                    Item {
                        width: parent.width; height: 28
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            Rectangle {
                                width: 26; height: 26; radius: 7
                                color: root.look.purple; border.width: 2; border.color: root.look.ink
                                Text {
                                    anchors.centerIn: parent
                                    text: "\ue776"
                                    font.family: root.look.iconFont.family; font.pixelSize: 13
                                    color: Skin.readable(parent.color, root.look.onFill)
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Accessibility"
                                font: root.look.titleFont; color: root.look.text
                            }
                        }
                        Raised {
                            objectName: "a11y-settings-btn"
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            look: root.look; height: 28
                            label: "More settings ↗"
                            fill: root.look.paper
                            onClicked: {
                                popup.close()
                                Qt.openUrlExternally("ms-settings:easeofaccess")
                            }
                        }
                    }

                    Repeater {
                        model: Shell.systemQuick.accessibilityGroups
                        delegate: Column {
                            id: grp
                            required property var modelData
                            width: contentCol.width
                            spacing: 6

                            Text {
                                text: grp.modelData.heading.toUpperCase()
                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.7
                                color: root.look.secondary
                            }

                            Repeater {
                                model: grp.modelData.items
                                delegate: Rectangle {
                                    id: featRow
                                    required property var modelData
                                    readonly property bool active: !!(Shell.systemQuick.accessibility?.[modelData.id])
                                    width: grp.width
                                    height: 52; radius: 9
                                    color: active ? root.look.face : root.look.inset
                                    border.width: active ? 2.5 : 2; border.color: root.look.ink

                                    RowLayout {
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        spacing: 10
                                        Text {
                                            Layout.preferredWidth: 20
                                            horizontalAlignment: Text.AlignHCenter
                                            text: featRow.modelData.glyph
                                            font.family: root.look.iconFont.family; font.pixelSize: 16
                                            color: root.look.text
                                        }
                                        Column {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text {
                                                width: parent.width; elide: Text.ElideRight
                                                text: featRow.modelData.name
                                                font: root.look.strongFont; color: root.look.text
                                            }
                                            Text {
                                                width: parent.width; elide: Text.ElideRight
                                                text: featRow.modelData.desc
                                                font: root.look.smallFont; color: root.look.secondary
                                            }
                                        }
                                        BrutSwitch {
                                            objectName: "a11y-toggle-" + featRow.modelData.id
                                            look: root.look
                                            checked: featRow.active
                                            Accessible.name: featRow.modelData.name
                                            onClicked: Shell.systemQuick.setAccessibility(featRow.modelData.id, !featRow.active)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
