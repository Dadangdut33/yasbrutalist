pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"

// Switches the color set: click for the list, right-click for the next one
Item {
    id: root

    component Settings: QtObject {
        required property Theme theme

        property string icon: "\ue790"
        property int iconSize: theme.bar.iconFont.pixelSize
        property color textColor: theme.colors.textOnAccent
        property int popupWidth: 320
        property font popupFont
        popupFont.family: theme.popup.font.family
        popupFont.pixelSize: 13
        property real popupGap: theme.popup.gap
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
    }

    // One theme in its own colors
    component Choice: Item {
        id: choice

        required property var modelData
        required property Look look
        readonly property bool chosen: Skin.current.id === modelData.id

        height: 62
        Accessible.role: Accessible.RadioButton
        Accessible.name: modelData.name
        Accessible.checked: chosen
        Accessible.onPressAction: Skin.select(modelData.id)

        Rectangle {
            x: 4
            y: 4
            width: parent.width
            height: parent.height
            radius: 10
            color: choice.modelData.slab
            border.width: 2
            border.color: choice.modelData.ink
        }

        Rectangle {
            x: area.pressed ? 3 : 0
            y: x
            width: parent.width
            height: parent.height
            radius: 10
            color: choice.modelData.paper
            border.width: choice.chosen || area.containsMouse ? 3 : 2
            border.color: choice.modelData.ink

            Text {
                x: 11
                y: 9
                text: choice.modelData.name
                font: choice.look.strongFont
                color: choice.modelData.text
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: 10
                y: 10
                visible: choice.chosen
                text: "\ue73e"
                font: choice.look.iconFont
                color: choice.modelData.text
            }

            Row {
                x: 11
                y: 34
                spacing: 5

                Repeater {
                    model: [choice.modelData.yellow, choice.modelData.accent, choice.modelData.pink,
                        choice.modelData.green, choice.modelData.purple]

                    delegate: Rectangle {
                        required property string modelData

                        width: 17
                        height: 17
                        radius: 5
                        color: modelData
                        border.width: 2
                        border.color: choice.modelData.ink
                    }
                }
            }
        }

        MouseArea {
            id: area

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Skin.select(choice.modelData.id)
        }
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: root.theme
    }
    readonly property Look look: Look {
        theme: root.theme
    }

    readonly property bool popupOpen: popup.visible

    function placePopup() {
        Shell.placePopup(popup, root, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        placePopup()
        popup.open()
    }

    implicitWidth: settings.iconSize
    implicitHeight: settings.iconSize
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Theme, %1").arg(Skin.current.name)
    Accessible.onPressAction: togglePopup()

    Component.onDestruction: popup.hide()

    Text {
        anchors.centerIn: parent
        text: root.settings.icon
        color: root.settings.textColor
        font.family: root.theme.bar.iconFont.family
        font.pixelSize: root.settings.iconSize
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton)
                root.togglePopup()
            else
                Skin.next()
        }
    }

    BackdropPopup {
        id: popup

        property real reveal: 0

        title: "Theme"
        readonly property real maxPopupHeight: Math.max(320, (root.Screen?.desktopAvailableHeight ?? 900) - 24)
        width: root.settings.popupWidth + (Skin.popupConnected ? 0 : root.look.shadow)
        height: Math.min(card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow), maxPopupHeight)
        anchor: root
        theme: root.theme
        font: root.settings.popupFont
        backdropItem: surface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: root.settings.popupOpenDuration; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: root.settings.popupCloseDuration; easing.type: Easing.InCubic }
        onHeightChanged: if (visible) root.placePopup()
        onVisibleChanged: {
            if (!visible) reveal = 0
            else Qt.callLater(root.placePopup)
        }

        Item {
            id: surface

            anchors.fill: parent
            opacity: popup.reveal
            transform: Translate {
                x: root.bar.edge === "left" ? (1 - popup.reveal) * -12 : root.bar.edge === "right" ? (1 - popup.reveal) * 12 : 0
                y: root.bar.edge === "top" ? (1 - popup.reveal) * -12 : root.bar.edge === "bottom" ? (1 - popup.reveal) * 12 : 0
            }

            Flickable {
                id: themeScroll
                anchors.fill: parent
                contentWidth: width
                contentHeight: card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow)
                interactive: contentHeight > height + 1
                boundsBehavior: Flickable.StopAtBounds
                clip: interactive
                ScrollBar.vertical: BrutScrollBar { look: root.look }
                SmoothWheel { flickable: themeScroll; step: 92 }

                Card {
                    id: card

                    look: root.look
                    width: root.settings.popupWidth
                    attachEdge: root.bar.edge
                    spacing: 12

                    Row {
                        spacing: 14
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Theme"
                            font: root.look.titleFont
                            color: root.look.text
                        }
                        Raised {
                            look: root.look
                            label: "Shell Settings"
                            fill: root.look.yellow
                            onClicked: {
                                popup.close()
                                Shell.open(root.bar)
                            }
                        }
                    }

                    Repeater {
                        model: [
                            { title: "Dynamic", group: "dynamic" },
                            { title: "Classic", group: "classic" },
                            { title: "Developer", group: "developer" }
                        ]

                        delegate: Column {
                            id: family

                            required property var modelData
                            readonly property var items: Skin.themes.filter(entry => (entry.group ?? (entry.catppuccin ? "developer" : "classic")) === family.modelData.group)

                            visible: items.length > 0
                            width: parent.width
                            spacing: 8

                            Text {
                                text: family.modelData.title
                                font: root.look.smallFont
                                color: root.look.secondary
                            }

                            Grid {
                                width: parent.width
                                columns: family.items.length === 1 ? 1 : 2
                                spacing: 12

                                Repeater {
                                    model: family.items

                                    delegate: Choice {
                                        look: root.look
                                        width: family.items.length === 1 ? family.width - 4 : (family.width - 16) / 2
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
