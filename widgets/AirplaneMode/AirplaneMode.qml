pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import "../../shell/BrutKit"
import "../../shell/BrutShell"
import "../../shell/BrutSkin"

// Neo-brutalist Airplane Mode bar widget.
// Toggles Wi-Fi & Bluetooth radios cleanly without elevation and links to Windows Airplane settings.
Item {
    id: root
    required property BarBase bar
    readonly property QtObject settings: QtObject {
        property color textColor: root.bar.theme.colors.text
        property bool showLabel: false
        property int iconSize: 15
    }
    readonly property bool popupOpen: popup.visible
    readonly property bool active: Shell.systemQuick.airplaneActive || Shell.systemQuick.airplaneOs

    readonly property Look look: Look {
        theme: root.bar.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    WifiNetworks { id: wifi; watching: popup.visible }
    BluetoothMonitor { id: bt; watching: popup.visible }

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
    Accessible.name: active ? "Airplane mode, on" : "Airplane mode, off"
    Accessible.onPressAction: togglePopup()
    Keys.onSpacePressed: togglePopup()
    Keys.onReturnPressed: togglePopup()

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 5
        Text {
            objectName: "airplane-bar-icon"
            Layout.alignment: Qt.AlignCenter
            text: "\ue709"
            font.family: root.bar.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
            opacity: root.active ? 1.0 : 0.72
        }
        Text {
            visible: !root.bar.vertical && root.settings.showLabel
            Layout.alignment: Qt.AlignCenter
            text: root.active ? "On" : "Off"
            font: root.bar.theme.bar.font
            color: root.settings.textColor
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) Shell.systemQuick.toggleAirplane(wifi, bt)
            else root.togglePopup()
        }
    }

    MotionPopup {
        id: popup
        objectName: "airplane-popup"
        title: "Airplane mode"
        theme: root.bar.theme
        anchor: root
        readonly property bool connected: Skin.popupConnected
        readonly property int shadowSize: connected ? 0 : root.look.shadow
        width: 312 + shadowSize
        height: contentCol.implicitHeight + 32 + shadowSize
        backdropItem: cardSurface

        Rectangle {
            visible: !popup.connected
            x: root.look.shadow; y: x
            width: 312; height: popup.height - x
            radius: root.look.radius
            color: root.look.slab
            border.width: 2; border.color: root.look.ink
        }

        Rectangle {
            id: cardSurface
            width: 312
            height: popup.height - popup.shadowSize
            radius: root.look.radius
            color: Qt.alpha(root.look.paper, Skin.popupOpacity)
            border.width: popup.connected ? 2 : 3
            border.color: root.look.ink

            Column {
                id: contentCol
                x: 16; y: 16
                width: parent.width - 32
                spacing: 12

                Item {
                    width: parent.width; height: 30
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Rectangle {
                            width: 28; height: 28; radius: 7
                            color: root.active ? root.look.yellow : root.look.inset
                            border.width: 2; border.color: root.look.ink
                            Text {
                                anchors.centerIn: parent
                                text: "\ue709"
                                font.family: root.look.iconFont.family; font.pixelSize: 14
                                color: Skin.readable(parent.color, root.look.onFill)
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Airplane mode"
                            font: root.look.titleFont; color: root.look.text
                        }
                    }
                    BrutSwitch {
                        objectName: "airplane-master-switch"
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: root.look
                        checked: root.active
                        Accessible.name: "Toggle Airplane mode"
                        onClicked: Shell.systemQuick.toggleAirplane(wifi, bt)
                    }
                }

                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "Turns off Wi-Fi and Bluetooth radios and remembers which ones to restore. For cellular or the system-level switch, open Windows Airplane settings."
                    font: root.look.smallFont; color: root.look.secondary
                }

                // Individual radio switches
                Rectangle {
                    width: parent.width; height: 44; radius: 9
                    color: root.look.inset; border.width: 2; border.color: root.look.ink
                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                        Text { text: "\ue701"; font.family: root.look.iconFont.family; font.pixelSize: 15; color: root.look.text }
                        Text { Layout.fillWidth: true; text: "Wi-Fi"; font: root.look.strongFont; color: root.look.text }
                        BrutSwitch {
                            look: root.look
                            enabled: wifi.available
                            checked: wifi.enabled
                            onClicked: wifi.setEnabled(!wifi.enabled)
                        }
                    }
                }

                Rectangle {
                    width: parent.width; height: 44; radius: 9
                    color: root.look.inset; border.width: 2; border.color: root.look.ink
                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                        Text { text: "\ue702"; font.family: root.look.iconFont.family; font.pixelSize: 15; color: root.look.text }
                        Text { Layout.fillWidth: true; text: "Bluetooth"; font: root.look.strongFont; color: root.look.text }
                        BrutSwitch {
                            look: root.look
                            checked: bt.radioOn
                            onClicked: bt.setRadio(!bt.radioOn)
                        }
                    }
                }

                Item {
                    width: parent.width; height: 30
                    Raised {
                        objectName: "airplane-settings-btn"
                        anchors.right: parent.right
                        look: root.look; height: 30
                        label: "Windows Airplane settings ↗"
                        fill: root.look.paper
                        onClicked: {
                            popup.close()
                            Qt.openUrlExternally("ms-settings:network-airplanemode")
                        }
                    }
                }
            }
        }
    }
}
