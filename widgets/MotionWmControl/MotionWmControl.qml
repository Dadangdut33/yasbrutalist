pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "../GlazeWmControl"
import "../GlazeWmControl/Profiles.js" as Profiles

// Dedicated Neo-brutalist MotionWM control widget & layout picker.
// Talks directly to MotionWM via in-process Qt WebSocket IPC (no GlazeWM native service overhead).
Item {
    id: control

    component Settings: QtObject {
        required property Theme theme

        property string serverUri: "ws://localhost:6123"
        property int iconSize: 18
        property bool showLabel: false
        property bool hideIfOffline: false
        property color textColor: theme.colors.text
        property font font
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: control.theme
    }
    readonly property var ipc: Shell.motionWm
    readonly property Look look: Look { theme: control.theme }
    readonly property var profile: Profiles.profile(ipc.layoutKey)
    readonly property string layoutName: profile?.label ?? ipc.layoutKey.replace(/_/g, " ")
    property string motionStyle: ""
    property string configOverride: ""

    function motionConfigPath() {
        if (configOverride) return FileStore.resolve(configOverride)
        const dir = Environment.value("APPDATA")
        return dir ? FileStore.resolve(dir + "/MotionWM/config.toml") : ""
    }

    function readStyle() {
        motionStyle = ""
        const path = motionConfigPath()
        if (path && FileStore.exists(path)) motionStyle = Profiles.style(String(FileStore.read(path) || ""))
    }

    function switchStyle(nextStyle: string) {
        if (nextStyle !== "niri" && nextStyle !== "hyprland") return
        const path = motionConfigPath()
        if (!path) return
        const current = FileStore.exists(path) ? String(FileStore.read(path) || "") : ""
        const updated = Profiles.setStyle(current, nextStyle)
        if (!updated || !FileStore.write(path, updated)) return
        motionStyle = nextStyle
        runIpcCommand("wm-reload-config")
    }

    readonly property bool vertical: bar.vertical
    readonly property string effectiveUri: (settings.serverUri || "ws://localhost:6123").trim() || "ws://localhost:6123"
    readonly property bool connected: ipc.online
    readonly property bool shown: connected || !settings.hideIfOffline
    readonly property bool popupOpen: popup.visible

    Component.onCompleted: ipc.retain(effectiveUri)
    Component.onDestruction: {
        popup.hide()
        ipc.release()
    }
    onEffectiveUriChanged: ipc.setUri(effectiveUri)

    readonly property string activeDirection: String(ipc.direction || "horizontal").toLowerCase() === "vertical" ? "vertical" : "horizontal"
    readonly property bool ipcPaused: ipc.paused
    readonly property string focusedTitle: ipc.focusedTitle
    readonly property string focusedProcess: ipc.focusedProcess
    readonly property string focusedState: ipc.focusedState
    readonly property string statusNote: ipc.issue

    readonly property string stateText: !connected ? qsTr("Offline")
        : ipcPaused ? qsTr("Paused") : qsTr("Connected")
    readonly property color stateFill: !connected ? look.coral
        : ipcPaused ? look.yellow : look.green
    readonly property color iconTint: !connected ? look.coral
        : ipcPaused ? look.yellow : settings.textColor

    implicitWidth: shown ? barRow.implicitWidth : 0
    implicitHeight: shown ? Math.max(settings.iconSize + 4, barRow.implicitHeight) : 0
    visible: shown

    function queryState() { ipc.refresh() }
    function runIpcCommand(cmd: string) { ipc.command(cmd) }

    function setDirection(dir: string) {
        if (activeDirection === dir) return
        runIpcCommand("toggle-tiling-direction")
    }

    function placePopup() {
        Shell.placePopup(popup, control, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) { popup.close(); return }
        readStyle()
        placePopup()
        popup.open()
        queryState()
    }

    component SplitIcon: Item {
        id: si
        property real size: control.settings.iconSize
        property string dir: control.activeDirection
        property color tint: control.iconTint
        property bool animate: true
        readonly property real gap: Math.max(2, size * 0.12)
        readonly property bool horiz: dir !== "vertical"

        implicitWidth: size
        implicitHeight: size

        Rectangle {
            x: 0; y: 0
            width: si.horiz ? (si.size - si.gap) / 2 : si.size
            height: si.horiz ? si.size : (si.size - si.gap) / 2
            radius: Math.max(1.5, si.size * 0.14)
            color: si.tint
            Behavior on width { enabled: si.animate; NumberAnimation { duration: Motion.ms(220); easing.type: Easing.OutCubic } }
            Behavior on height { enabled: si.animate; NumberAnimation { duration: Motion.ms(220); easing.type: Easing.OutCubic } }
        }
        Rectangle {
            x: si.horiz ? (si.size + si.gap) / 2 : 0
            y: si.horiz ? 0 : (si.size + si.gap) / 2
            width: si.horiz ? (si.size - si.gap) / 2 : si.size
            height: si.horiz ? si.size : (si.size - si.gap) / 2
            radius: Math.max(1.5, si.size * 0.14)
            color: si.tint
            opacity: 0.58
            Behavior on x { enabled: si.animate; NumberAnimation { duration: Motion.ms(220); easing.type: Easing.OutCubic } }
            Behavior on y { enabled: si.animate; NumberAnimation { duration: Motion.ms(220); easing.type: Easing.OutCubic } }
            Behavior on width { enabled: si.animate; NumberAnimation { duration: Motion.ms(220); easing.type: Easing.OutCubic } }
            Behavior on height { enabled: si.animate; NumberAnimation { duration: Motion.ms(220); easing.type: Easing.OutCubic } }
        }
    }

    Process {
        id: startWmProc
        command: ["powershell.exe", "-NoProfile", "-WindowStyle", "Hidden", "-Command",
            "Start-Process motionwm -WindowStyle Hidden"]
    }

    Row {
        id: barRow
        anchors.centerIn: parent
        spacing: 6

        LayoutGlyph {
            visible: !!control.profile
            anchors.verticalCenter: parent.verticalCenter
            width: control.settings.iconSize
            height: width
            profile: control.profile
            tint: control.iconTint
        }

        SplitIcon {
            visible: !control.profile
            anchors.verticalCenter: parent.verticalCenter
            size: control.settings.iconSize
        }

        Text {
            visible: control.settings.showLabel && !control.vertical
            anchors.verticalCenter: parent.verticalCenter
            text: !control.connected ? qsTr("Off") : control.layoutName || (control.activeDirection === "vertical" ? qsTr("Vert") : qsTr("Horiz"))
            textFormat: Text.PlainText
            font: control.settings.font.family ? control.settings.font : control.theme.bar.font
            color: control.settings.textColor
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) {
                control.runIpcCommand("layout next")
            } else {
                control.togglePopup()
            }
        }
    }

    Accessible.role: Accessible.Button
    Accessible.name: qsTr("MotionWM control: %1 (%2)").arg(control.stateText).arg(control.layoutName || control.activeDirection)
    Accessible.onPressAction: control.togglePopup()

    WmControlPopup {
        id: popup
        objectName: "motionwm-control-popup"

        title: qsTr("MotionWM control")
        width: card.width + (Skin.popupConnected ? 0 : control.look.shadow)
        height: card.implicitHeight + (Skin.popupConnected ? 0 : control.look.shadow)
        anchor: control
        theme: control.theme
        font: control.theme.popup.font
        backdropItem: card.backdropTarget
        onOverviewReady: {
            if (control.connected && !Shell.shuttingDown)
                control.runIpcCommand("toggle-overview")
        }
        onHeightChanged: if (visible) control.placePopup()
        onVisibleChanged: {
            if (!visible) reveal = 0
            else Qt.callLater(control.placePopup)
        }

        Card {
            id: card
            look: control.look
            width: 414
            attachEdge: control.bar.edge
            spacing: 9

            // Header
            RowLayout {
                width: parent.width - 3
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    radius: 9
                    color: control.look.inset
                    border.width: 2; border.color: control.look.ink

                    LayoutGlyph {
                        visible: !!control.profile
                        anchors.centerIn: parent
                        width: 22; height: 20
                        profile: control.profile
                        tint: control.ipcPaused ? control.look.yellow : control.look.text
                    }
                    SplitIcon {
                        visible: !control.profile
                        anchors.centerIn: parent
                        size: 22
                        tint: control.connected ? (control.ipcPaused ? control.look.yellow : control.look.text) : control.look.coral
                    }
                }

                Column {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: "MotionWM"
                        font: control.look.titleFont
                        color: control.look.text
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: control.motionStyle
                            ? (control.motionStyle === "niri" ? qsTr("Niri style") : qsTr("Hyprland style"))
                            : control.effectiveUri
                        textFormat: Text.PlainText
                        font: control.look.smallFont
                        color: control.look.secondary
                    }
                }

                Tag {
                    look: control.look
                    fill: control.stateFill
                    label: control.stateText
                }
            }

            // Focused window strip
            Rectangle {
                visible: control.connected && control.focusedTitle !== ""
                width: parent.width - 3
                height: 34
                radius: 8
                color: control.look.inset
                border.width: 2; border.color: control.look.ink

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10; anchors.rightMargin: 10
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: control.focusedTitle || control.focusedProcess
                        font: control.look.strongFont
                        color: control.look.text
                    }
                    Text {
                        visible: control.focusedState !== ""
                        text: control.focusedState.toUpperCase()
                        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                        color: control.look.secondary
                    }
                }
            }

            // Visual 9-layout MotionWM picker
            MotionLayouts {
                visible: control.connected
                width: parent.width - 3
                look: control.look
                enabled: ipc.online && !ipc.running
                currentKey: ipc.layoutKey
                currentName: control.layoutName
                style: control.motionStyle
                workspace: ipc.workspaceName
                onRequested: cmd => control.runIpcCommand(cmd)
                onOverviewRequested: popup.requestOverview()
                onStyleRequested: nextStyle => control.switchStyle(nextStyle)
            }

            // Tiling direction picker
            Column {
                visible: control.connected
                width: parent.width - 3
                spacing: 6

                Text {
                    text: qsTr("TILING SPLIT DIRECTION")
                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.7
                    color: control.look.secondary
                }

                Row {
                    id: splitRow
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: [
                            { id: "horizontal", label: qsTr("Horizontal") },
                            { id: "vertical", label: qsTr("Vertical") }
                        ]
                        delegate: Item {
                            id: dirCard
                            required property var modelData
                            readonly property bool current: control.activeDirection === modelData.id
                            readonly property color bgCol: current ? control.look.yellow
                                : dirArea.containsMouse ? control.look.highlight : control.look.paper

                            objectName: "motionwm-dir-" + modelData.id
                            width: Math.floor((splitRow.width - 8) / 2)
                            height: 44

                            Rectangle {
                                x: 2; y: 2; width: parent.width - 2; height: parent.height - 2
                                radius: 8; color: control.look.ink
                            }
                            Rectangle {
                                x: dirArea.pressed || dirCard.current ? 1 : 0; y: x
                                width: parent.width - 2; height: parent.height - 2
                                radius: 8
                                color: dirCard.bgCol
                                border.width: 2; border.color: control.look.ink

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 8
                                    SplitIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        size: 18
                                        dir: dirCard.modelData.id
                                        tint: Skin.chipText(dirCard.bgCol)
                                        animate: false
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: dirCard.modelData.label
                                        font.family: "Segoe UI"; font.pixelSize: 12
                                        font.weight: dirCard.current ? Font.Black : Font.Bold
                                        color: Skin.chipText(dirCard.bgCol)
                                    }
                                }
                            }
                            MouseArea {
                                id: dirArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: control.setDirection(dirCard.modelData.id)
                            }
                        }
                    }
                }
            }

            // Focused window actions
            Column {
                visible: control.connected
                width: parent.width - 3
                spacing: 6

                Text {
                    text: qsTr("WINDOW CONTROLS")
                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.7
                    color: control.look.secondary
                }

                Grid {
                    width: parent.width
                    columns: 2
                    columnSpacing: 8
                    rowSpacing: 8

                    Raised {
                        objectName: "motionwm-toggle-floating"
                        look: control.look
                        width: Math.floor((parent.width - 8) / 2); height: 32
                        label: qsTr("Toggle Float")
                        fill: control.focusedState === "floating" ? control.look.yellow : control.look.paper
                        enabled: ipc.online && !ipc.running
                        onClicked: control.runIpcCommand("toggle-floating")
                    }
                    Raised {
                        objectName: "motionwm-toggle-fullscreen"
                        look: control.look
                        width: Math.floor((parent.width - 8) / 2); height: 32
                        label: qsTr("Fullscreen")
                        fill: control.focusedState === "fullscreen" ? control.look.sky : control.look.paper
                        enabled: ipc.online && !ipc.running
                        onClicked: control.runIpcCommand("toggle-fullscreen")
                    }
                    Raised {
                        objectName: "motionwm-toggle-minimized"
                        look: control.look
                        width: Math.floor((parent.width - 8) / 2); height: 32
                        label: qsTr("Minimize")
                        fill: control.look.paper
                        enabled: ipc.online && !ipc.running
                        onClicked: control.runIpcCommand("toggle-minimized")
                    }
                    Raised {
                        objectName: "motionwm-toggle-pin"
                        look: control.look
                        width: Math.floor((parent.width - 8) / 2); height: 32
                        label: qsTr("Toggle Pin")
                        fill: control.look.paper
                        enabled: ipc.online && !ipc.running
                        onClicked: control.runIpcCommand("toggle-pin")
                    }
                }
            }

            // Offline helper banner
            Rectangle {
                visible: !control.connected
                width: parent.width - 3
                implicitHeight: offCol.implicitHeight + 18
                radius: 8
                color: control.look.inset
                border.width: 2; border.color: control.look.ink
                Column {
                    id: offCol
                    x: 10; y: 9; width: parent.width - 20; spacing: 8
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                        text: control.statusNote || qsTr("Waiting for MotionWM at %1. Make sure MotionWM is running and trusts YASB.").arg(control.effectiveUri)
                        font: control.look.smallFont
                        color: control.look.secondary
                    }
                    Row {
                        spacing: 8
                        Raised {
                            look: control.look; height: 28
                            label: qsTr("Start MotionWM")
                            fill: control.look.green
                            onClicked: startWmProc.start()
                        }
                        Raised {
                            look: control.look; height: 28
                            label: qsTr("Retry")
                            fill: control.look.paper
                            enabled: !ipc.running
                            onClicked: control.queryState()
                        }
                    }
                }
            }

            Text {
                visible: control.statusNote !== "" && control.connected
                width: parent.width - 3
                wrapMode: Text.WordWrap
                text: control.statusNote
                font: control.look.smallFont
                color: control.look.coral
            }
        }
    }
}
