pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import "../../shell/BrutKit"
import "../../shell/BrutShell"
import "../../shell/BrutSkin"

// Neo-brutalist Bluetooth bar widget using YASB's native BluetoothMonitor.
Item {
    id: root
    required property BarBase bar
    readonly property QtObject settings: QtObject {
        property color textColor: root.bar.theme.colors.text
        property bool showLabel: false
        property bool showCount: false
        property bool hideWhenOff: false
        property int iconSize: 15
    }
    readonly property bool popupOpen: popup.visible
    readonly property bool shown: !settings.hideWhenOff || monitor.radioOn

    readonly property Look look: Look {
        theme: root.bar.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    BluetoothMonitor {
        id: monitor
        watching: popup.visible || root.settings.showLabel || root.settings.showCount || root.settings.hideWhenOff
    }

    readonly property var connectedNames: Array.from(monitor.connected ?? []).map(c => typeof c === "string" ? c : (c?.name ?? "")).filter(Boolean)
    readonly property int connectedCount: connectedNames.length
    readonly property string barLabel: {
        if (!monitor.radioOn) return "Off"
        if (settings.showLabel && connectedCount > 0) return String(connectedNames[0])
        if (settings.showCount && connectedCount > 0) return String(connectedCount)
        return ""
    }

    function deviceGlyph(kind) {
        const map = {
            headphones: "\ue7f6", headset: "\ue95b", speaker: "\ue7f5",
            phone: "\ue8ea", tablet: "\ue70a", laptop: "\ue7f8",
            computer: "\ue950", keyboard: "\ue765", mouse: "\ue962",
            controller: "\ue7fc", watch: "\ue918", camera: "\ue722"
        }
        return map[kind] ?? "\ue702"
    }

    function togglePopup() {
        if (popup.visible) { popup.close(); return }
        Shell.placePopup(popup, root, bar, "center")
        popup.open()
        Qt.callLater(() => Shell.placePopup(popup, root, bar, "center"))
    }

    implicitWidth: shown ? row.implicitWidth : 0
    implicitHeight: shown ? row.implicitHeight : 0
    visible: shown
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: !monitor.radioOn ? "Bluetooth, off"
        : connectedCount > 0 ? ("Bluetooth, connected to " + connectedNames.join(", ")) : "Bluetooth, on"
    Accessible.onPressAction: togglePopup()
    Keys.onSpacePressed: togglePopup()
    Keys.onReturnPressed: togglePopup()

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 5

        Text {
            objectName: "bt-bar-icon"
            Layout.alignment: Qt.AlignCenter
            text: "\ue702"
            font.family: root.bar.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
            opacity: monitor.radioOn ? 1.0 : 0.45
        }

        Text {
            objectName: "bt-bar-label"
            visible: !root.bar.vertical && root.barLabel !== ""
            Layout.alignment: Qt.AlignCenter
            Layout.maximumWidth: 110
            elide: Text.ElideRight
            text: root.barLabel
            textFormat: Text.PlainText
            font: root.bar.theme.bar.font
            color: root.settings.textColor
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) monitor.setRadio(!monitor.radioOn)
            else root.togglePopup()
        }
    }

    MotionPopup {
        id: popup
        objectName: "bluetooth-popup"
        title: "Bluetooth"
        theme: root.bar.theme
        anchor: root
        readonly property bool connected: Skin.popupConnected
        readonly property int shadowSize: connected ? 0 : root.look.shadow
        width: 348 + shadowSize
        height: Math.min(contentCol.implicitHeight + 36, 460) + shadowSize
        backdropItem: cardSurface

        Rectangle {
            visible: !popup.connected
            x: root.look.shadow; y: x
            width: 348; height: popup.height - x
            radius: root.look.radius
            color: root.look.slab
            border.width: 2; border.color: root.look.ink
        }

        Rectangle {
            id: cardSurface
            width: 348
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

                // Header
                Item {
                    width: parent.width; height: 32
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Rectangle {
                            width: 28; height: 28; radius: 7
                            color: monitor.radioOn ? root.look.accent : root.look.inset
                            border.width: 2; border.color: root.look.ink
                            Text {
                                anchors.centerIn: parent
                                text: "\ue702"
                                font.family: root.look.iconFont.family; font.pixelSize: 14
                                color: Skin.readable(parent.color, root.look.onFill)
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Bluetooth"
                            font: root.look.titleFont; color: root.look.text
                        }
                        Tag {
                            anchors.verticalCenter: parent.verticalCenter
                            look: root.look
                            fill: monitor.radioOn ? root.look.green : root.look.inset
                            label: monitor.busy ? "Working…" : (monitor.radioOn ? (root.connectedCount > 0 ? (root.connectedCount + " connected") : "On") : "Off")
                        }
                    }
                    Row {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 8
                        Raised {
                            objectName: "bt-scan-btn"
                            visible: monitor.radioOn
                            look: root.look; width: 30; height: 28
                            glyph: "\ue72c"
                            Accessible.name: "Scan for Bluetooth devices"
                            enabled: !monitor.busy
                            onClicked: monitor.scan()
                        }
                        BrutSwitch {
                            objectName: "bt-radio-switch"
                            look: root.look
                            anchors.verticalCenter: parent.verticalCenter
                            checked: monitor.radioOn
                            Accessible.name: "Toggle Bluetooth"
                            onClicked: monitor.setRadio(!monitor.radioOn)
                        }
                    }
                }

                Text {
                    visible: monitor.error !== ""
                    width: parent.width; wrapMode: Text.WordWrap
                    text: monitor.error
                    font: root.look.smallFont; color: root.look.danger
                }

                // Off state
                Rectangle {
                    visible: !monitor.radioOn
                    width: parent.width; height: 54; radius: 10
                    color: root.look.inset; border.width: 2; border.color: root.look.ink
                    Text {
                        anchors.centerIn: parent
                        text: "Bluetooth is turned off."
                        font: root.look.strongFont; color: root.look.secondary
                    }
                }

                // Paired devices list
                ListView {
                    id: devList
                    objectName: "bt-device-list"
                    visible: monitor.radioOn && count > 0
                    width: parent.width
                    height: Math.min(contentHeight, 250)
                    clip: true
                    spacing: 6
                    boundsBehavior: Flickable.StopAtBounds
                    model: monitor.devices
                    ScrollBar.vertical: BrutScrollBar { look: root.look }
                    SmoothWheel { flickable: devList; step: 64 }

                    delegate: Rectangle {
                        id: devRow
                        required property string address
                        required property string name
                        required property string kind
                        required property bool connected
                        required property bool known
                        required property int battery
                        required property bool canConnect
                        readonly property bool pending: monitor.pending === address

                        width: devList.width - (devList.contentHeight > devList.height + 1 ? 14 : 0)
                        height: 54; radius: 9
                        color: connected ? root.look.face : root.look.inset
                        border.width: connected ? 2.5 : 2
                        border.color: root.look.ink

                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 8
                                color: devRow.connected ? root.look.green : root.look.paper
                                border.width: 1.5; border.color: root.look.ink
                                Text {
                                    anchors.centerIn: parent
                                    text: root.deviceGlyph(devRow.kind)
                                    font.family: root.look.iconFont.family; font.pixelSize: 15
                                    color: Skin.readable(parent.color, root.look.onFill)
                                }
                            }

                            Column {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    text: devRow.name || devRow.address
                                    textFormat: Text.PlainText
                                    font: root.look.strongFont; color: root.look.text
                                }
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    text: (devRow.connected ? "Connected" : "Paired")
                                        + (devRow.battery >= 0 ? ("  ·  " + devRow.battery + "%") : "")
                                    font: root.look.smallFont; color: root.look.secondary
                                }
                            }

                            Raised {
                                look: root.look; height: 28
                                label: devRow.pending ? "…"
                                    : !devRow.canConnect ? "Settings"
                                    : devRow.connected ? "Disconnect" : "Connect"
                                fill: devRow.connected ? root.look.paper : root.look.accent
                                enabled: !devRow.pending
                                onClicked: {
                                    if (!devRow.canConnect) {
                                        popup.close()
                                        Qt.openUrlExternally("ms-settings:bluetooth")
                                    } else if (devRow.connected) {
                                        monitor.disconnectDevice(devRow.address)
                                    } else {
                                        monitor.connectDevice(devRow.address)
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: monitor.radioOn && devList.count === 0
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: monitor.busy ? "Looking for Bluetooth devices…" : "No paired Bluetooth devices."
                    font: root.look.smallFont; color: root.look.secondary
                }

                // Footer
                Item {
                    width: parent.width; height: 30
                    Raised {
                        objectName: "bt-settings-btn"
                        anchors.right: parent.right
                        look: root.look; height: 30
                        label: "Bluetooth settings ↗"
                        fill: root.look.paper
                        onClicked: {
                            popup.close()
                            Qt.openUrlExternally("ms-settings:bluetooth")
                        }
                    }
                }
            }
        }
    }
}
