pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"

// Combined Neo-Brutalist Volume + Brightness widget with independent scroll steps
// (scroll the speaker side for volume, scroll the sun side for brightness; right-click speaker to mute).
Item {
    id: root

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Look look: Look {
        theme: root.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    readonly property QtObject settings: QtObject {
        property int volumeStep: 2
        property int brightnessStep: 5
        property bool invertWheel: false
        property bool showValues: true
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.onFill
    }

    readonly property string edge: bar.edge
    readonly property bool popupOpen: popup.visible
    property bool devicesOpen: false

    function volIcon(level, muted) {
        if (muted) return "\ue74f"
        if (level <= 0) return "\ue992"
        if (level < 35) return "\ue993"
        if (level < 70) return "\ue994"
        return "\ue995"
    }

    function stepVolume(up) {
        if (!audio.available) return
        const delta = (up !== settings.invertWheel) ? settings.volumeStep : -settings.volumeStep
        const next = Math.max(0, Math.min(100, audio.volume + delta))
        audio.setVolume(next)
        if (Shell.liveOsd.enabled && Shell.liveOsd.volume)
            Shell.showOsd("volume", "Volume", next, audio.deviceName, volIcon(next, false), bar.screenName)
    }

    function stepBrightness(up) {
        if (!light.available) return
        const delta = (up !== settings.invertWheel) ? settings.brightnessStep : -settings.brightnessStep
        const next = Math.max(0, Math.min(100, light.brightness + delta))
        light.setBrightness(next)
        if (Shell.liveOsd.enabled && Shell.liveOsd.brightness)
            Shell.showOsd("brightness", "Brightness", next, bar.screenName || "Display", "\ue706", bar.screenName)
    }

    function placePopup() {
        Shell.placePopup(popup, root, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        devicesOpen = false
        placePopup()
        popup.open()
        Qt.callLater(() => { if (popup.visible) root.placePopup() })
    }

    AudioOutput { id: audio }
    DisplayBrightness { id: light; window: root.Window.window; pollInterval: 5000 }

    Connections {
        target: root.Window.window
        function onVisibleChanged() { if (!root.Window.window?.visible) popup.hide() }
        function onXChanged() { if (popup.visible) root.placePopup() }
        function onYChanged() { if (popup.visible) root.placePopup() }
    }

    Component.onDestruction: popup.hide()

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Volume " + (audio.muted ? "muted" : audio.volume + "%") + ", Brightness " + (light.available ? light.brightness + "%" : "N/A")
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    GridLayout {
        id: content
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : 3
        rowSpacing: 4
        columnSpacing: 6

        // Volume half
        Item {
            id: volZone
            objectName: "vb-vol-zone"
            Layout.alignment: Qt.AlignCenter
            implicitWidth: volInner.implicitWidth
            implicitHeight: volInner.implicitHeight

            GridLayout {
                id: volInner
                anchors.centerIn: parent
                columns: root.bar.vertical ? 1 : 2
                rowSpacing: 1
                columnSpacing: 4
                Text {
                    Layout.alignment: Qt.AlignCenter
                    text: root.volIcon(audio.volume, audio.muted)
                    font.family: root.theme.bar.iconFont.family
                    font.pixelSize: root.settings.iconSize
                    color: root.settings.textColor
                }
                Text {
                    objectName: "vb-vol-text"
                    visible: root.settings.showValues
                    Layout.alignment: Qt.AlignCenter
                    text: !audio.available ? "--" : audio.muted ? "off" : (audio.volume + "%")
                    font: root.theme.bar.font
                    color: root.settings.textColor
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        const nextMute = !audio.muted
                        audio.toggleMute()
                        if (Shell.liveOsd.enabled && Shell.liveOsd.volume)
                            Shell.showOsd("volume", nextMute ? "Muted" : "Volume", nextMute ? 0 : audio.volume, audio.deviceName, nextMute ? "\ue74f" : root.volIcon(audio.volume, false), root.bar.screenName)
                    } else {
                        root.togglePopup()
                    }
                }
                onWheel: wheel => {
                    const delta = wheel.angleDelta.y || wheel.angleDelta.x
                    if (delta !== 0) root.stepVolume(delta > 0)
                }
            }
        }

        // Subtle separator dot between Volume & Brightness
        Rectangle {
            Layout.alignment: Qt.AlignCenter
            width: root.bar.vertical ? 12 : 2
            height: root.bar.vertical ? 2 : 12
            radius: 1
            color: root.settings.textColor
            opacity: 0.35
        }

        // Brightness half
        Item {
            id: briZone
            objectName: "vb-bri-zone"
            Layout.alignment: Qt.AlignCenter
            implicitWidth: briInner.implicitWidth
            implicitHeight: briInner.implicitHeight

            GridLayout {
                id: briInner
                anchors.centerIn: parent
                columns: root.bar.vertical ? 1 : 2
                rowSpacing: 1
                columnSpacing: 4
                Text {
                    Layout.alignment: Qt.AlignCenter
                    text: "\ue706"
                    font.family: root.theme.bar.iconFont.family
                    font.pixelSize: root.settings.iconSize
                    color: root.settings.textColor
                }
                Text {
                    objectName: "vb-bri-text"
                    visible: root.settings.showValues
                    Layout.alignment: Qt.AlignCenter
                    text: light.available ? (light.brightness + "%") : "--"
                    font: root.theme.bar.font
                    color: root.settings.textColor
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) Qt.openUrlExternally("ms-settings:display")
                    else root.togglePopup()
                }
                onWheel: wheel => {
                    const delta = wheel.angleDelta.y || wheel.angleDelta.x
                    if (delta !== 0) root.stepBrightness(delta > 0)
                }
            }
        }
    }

    BackdropPopup {
        id: popup
        objectName: "vb-popup"
        property real reveal: 0
        title: "Volume & Brightness"
        anchor: root
        theme: root.theme
        font: root.look.strongFont
        backdropItem: surface
        width: 356 + (Skin.popupConnected ? 0 : root.look.shadow)
        height: card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow)
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: Motion.ms(140); easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: Motion.ms(100); easing.type: Easing.InCubic }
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
                x: root.edge === "left" ? (1 - popup.reveal) * -12 : root.edge === "right" ? (1 - popup.reveal) * 12 : 0
                y: root.edge === "top" ? (1 - popup.reveal) * -12 : root.edge === "bottom" ? (1 - popup.reveal) * 12 : 0
            }

            Card {
                id: card
                width: 356
                height: implicitHeight
                look: root.look
                attachEdge: root.edge
                spacing: 12

                // Header
                Item {
                    width: parent.width; height: 30
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Volume & Brightness"
                        font: root.look.titleFont
                        color: root.look.text
                    }
                    Raised {
                        visible: audio.devices.length > 1
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: root.look; height: 28
                        glyph: root.devicesOpen ? "\ue70e" : "\ue7f5"
                        label: "Devices"
                        fill: root.devicesOpen ? root.look.accent : root.look.face
                        onClicked: root.devicesOpen = !root.devicesOpen
                    }
                }

                // Volume control block
                Rectangle {
                    width: parent.width
                    height: volBlock.implicitHeight + 20
                    radius: 10
                    color: root.look.inset
                    border.width: 2; border.color: root.look.ink

                    Column {
                        id: volBlock
                        x: 10; y: 10; width: parent.width - 20; spacing: 8

                        Item {
                            width: parent.width; height: 20
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 54
                                elide: Text.ElideRight
                                text: "Audio · " + (audio.deviceName || "Output")
                                textFormat: Text.PlainText
                                font: root.look.smallFont; color: root.look.secondary
                            }
                            Text {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                text: !audio.available ? "N/A" : audio.muted ? "Muted" : (audio.volume + "%")
                                font: root.look.strongFont; color: root.look.text
                            }
                        }

                        RowLayout {
                            width: parent.width; spacing: 10
                            Raised {
                                objectName: "vb-mute-btn"
                                look: root.look; width: 34; height: 32
                                enabled: audio.available
                                glyph: root.volIcon(audio.volume, audio.muted)
                                fill: audio.muted ? root.look.coral : root.look.yellow
                                Accessible.name: audio.muted ? "Unmute" : "Mute"
                                onClicked: audio.toggleMute()
                            }
                            BrutSlider {
                                objectName: "vb-vol-slider"
                                Layout.fillWidth: true
                                look: root.look; fill: root.look.accent
                                from: 0; to: 100; stepSize: 1
                                value: audio.volume; enabled: audio.available
                                Accessible.name: "Master volume"
                                onMoved: audio.setVolume(Math.round(value))
                            }
                        }

                        Column {
                            visible: root.devicesOpen && audio.devices.length > 1
                            width: parent.width; spacing: 6
                            Repeater {
                                model: audio.devices
                                delegate: Raised {
                                    required property var modelData
                                    look: root.look; width: parent.width - 2; height: 30
                                    glyph: modelData.current ? "\ue73e" : "\ue7f5"
                                    label: modelData.name ?? ""
                                    fill: modelData.current ? root.look.green : root.look.face
                                    onClicked: { audio.setDevice(modelData.id); root.devicesOpen = false }
                                }
                            }
                        }
                    }
                }

                // Brightness control block
                Rectangle {
                    width: parent.width
                    height: briBlock.implicitHeight + 20
                    radius: 10
                    color: root.look.inset
                    border.width: 2; border.color: root.look.ink

                    Column {
                        id: briBlock
                        x: 10; y: 10; width: parent.width - 20; spacing: 8

                        Item {
                            width: parent.width; height: 20
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Display brightness"
                                font: root.look.smallFont; color: root.look.secondary
                            }
                            Text {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                text: light.available ? (light.brightness + "%") : "N/A"
                                font: root.look.strongFont; color: root.look.text
                            }
                        }

                        RowLayout {
                            width: parent.width; spacing: 10
                            Raised {
                                look: root.look; width: 34; height: 32
                                glyph: "\ue706"
                                fill: root.look.sky
                                Accessible.name: "Display settings"
                                onClicked: { popup.close(); Qt.openUrlExternally("ms-settings:display") }
                            }
                            BrutSlider {
                                objectName: "vb-bri-slider"
                                Layout.fillWidth: true
                                look: root.look; fill: root.look.yellow
                                from: 0; to: 100; stepSize: 1
                                value: light.brightness; enabled: light.available
                                Accessible.name: "Display brightness"
                                onMoved: light.setBrightness(Math.round(value))
                            }
                        }
                    }
                }

                // Scroll hint footer
                Text {
                    width: parent.width
                    text: "Scroll speaker ±" + root.settings.volumeStep + "%  ·  Scroll sun ±" + root.settings.brightnessStep + "%  ·  Right-click speaker to mute"
                    font: root.look.smallFont
                    color: root.look.tertiary
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
}
