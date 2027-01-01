pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"

// Neo-brutalist OBS Studio bar widget & live control deck.
// Left-click: open controls (Start/Stop/Pause, Stream, Replay, Scene, Audio, Virtual Cam).
// Middle-click (when connected): Pause/Resume recording, or Start recording when idle.
Item {
    id: root

    required property BarBase bar
    readonly property string heading: "OBS Studio"
    readonly property Theme theme: bar.theme
    readonly property Look look: Look {
        theme: root.theme
        titleFont.family: "Segoe UI"; titleFont.weight: Font.Bold
        strongFont.family: "Segoe UI"; strongFont.pixelSize: 13
        smallFont.family: "Segoe UI"; smallFont.pixelSize: 11
    }

    readonly property QtObject settings: QtObject {
        property bool hideWhenIdle: true
        property bool showStreaming: true
        property bool showDuration: true
        property string host: "localhost"
        property int port: 4455
        property string password: ""
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.onFill
    }

    ObsStudio {
        id: studio
        host: root.settings.host || "localhost"
        port: root.settings.port
        password: root.settings.password || Environment.value("OBS_PASSWORD") || ""
        onReplaySaved: savedTimer.restart()
    }

    Timer {
        id: savedTimer
        interval: 3000
    }

    readonly property bool connected: !!studio.connected
    readonly property bool recording: connected && !!studio.recording?.active
    readonly property bool paused: recording && !!studio.recording?.paused
    readonly property bool streaming: connected && !!studio.streaming?.active
    readonly property bool replayAvailable: connected && !!studio.replayBuffer?.available
    readonly property bool replayActive: connected && !!studio.replayBuffer?.active
    readonly property bool live: recording || (streaming && settings.showStreaming) || replayActive
    readonly property bool popupOpen: popup.visible
    readonly property bool shown: live || !settings.hideWhenIdle || popupOpen

    readonly property bool hasMic: connected && String(studio.microphone?.name ?? "") !== ""
    readonly property bool micMuted: !!studio.microphone?.muted
    readonly property bool hasDesktopAudio: connected && String(studio.desktopAudio?.name ?? "") !== ""
    readonly property bool desktopMuted: !!studio.desktopAudio?.muted
    readonly property var scenesList: Array.isArray(studio.scenes) ? studio.scenes : []

    function clock(ms) {
        const n = Math.max(0, Math.floor((ms || 0) / 1000))
        const h = Math.floor(n / 3600)
        const m = Math.floor(n / 60) % 60
        const s = n % 60
        const pad = x => String(x).padStart(2, "0")
        return h > 0 ? (h + ":" + pad(m) + ":" + pad(s)) : (pad(m) + ":" + pad(s))
    }

    function placePopup() {
        Shell.placePopup(popup, root, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        if (typeof studio.refresh === "function") studio.refresh()
        placePopup()
        popup.open()
        Qt.callLater(() => { if (popup.visible) root.placePopup() })
    }

    Component.onDestruction: popup.hide()

    visible: shown
    implicitWidth: visible ? barContent.implicitWidth : 0
    implicitHeight: visible ? barContent.implicitHeight : 0
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "OBS Studio · " + (recording ? (paused ? "Paused " : "Recording ") + clock(studio.recording?.duration)
        : streaming ? "Streaming " + clock(studio.streaming?.duration)
        : connected ? "Connected" : "Not connected")
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    // Clean single-surface bar chip content (inherits neobrutal.qml's outer chip frame)
    GridLayout {
        id: barContent
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : 4
        rowSpacing: 3
        columnSpacing: 6

        // Pulsing live REC tally light (high contrast on both coral and neutral chips)
        Rectangle {
            id: recDot
            visible: root.recording && !root.paused
            Layout.alignment: Qt.AlignCenter
            width: 12; height: 12; radius: 6
            color: root.look.paper
            border.width: 1.5
            border.color: root.look.ink

            Rectangle {
                anchors.centerIn: parent
                width: 6; height: 6; radius: 3
                color: root.look.coral
            }

            SequentialAnimation on opacity {
                running: recDot.visible
                loops: Animation.Infinite
                onRunningChanged: if (!running) recDot.opacity = 1
                NumberAnimation { to: 0.35; duration: Motion.ms(550); easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: Motion.ms(550); easing.type: Easing.InOutSine }
            }
        }

        // Status glyph (when paused, streaming-only, replay-only, or idle)
        Text {
            visible: !(root.recording && !root.paused)
            Layout.alignment: Qt.AlignCenter
            text: root.paused ? "\ue769"
                : (root.streaming && root.settings.showStreaming) ? "\ue93e"
                : root.replayActive ? "\ue81c"
                : "\ue7c8"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
            opacity: root.connected ? (root.paused ? 0.85 : 1.0) : 0.52
        }

        // Primary label / live elapsed timer
        Text {
            visible: root.live || !root.bar.vertical
            Layout.alignment: Qt.AlignCenter
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            lineHeight: 0.95
            text: {
                if (root.recording) {
                    const t = root.settings.showDuration ? root.clock(studio.recording?.duration) : (root.paused ? "PAUSE" : "REC")
                    return root.bar.vertical ? t.split(":").join("\n") : t
                }
                if (root.streaming && root.settings.showStreaming) {
                    const t = root.settings.showDuration ? root.clock(studio.streaming?.duration) : "LIVE"
                    return root.bar.vertical ? t.split(":").join("\n") : t
                }
                if (root.replayActive) return "BUF"
                return "OBS"
            }
            font.family: root.theme.bar.font.family
            font.pixelSize: root.bar.vertical ? Math.max(9, root.theme.bar.font.pixelSize - 2) : root.theme.bar.font.pixelSize
            font.weight: Font.Black
            color: root.settings.textColor
            opacity: root.connected ? (root.paused ? 0.78 : 1.0) : 0.62
        }

        // Secondary compact badge when BOTH recording & streaming are active on horizontal bar
        Text {
            visible: !root.bar.vertical && root.recording && root.streaming && root.settings.showStreaming
            Layout.alignment: Qt.AlignCenter
            text: "\ue93e"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: Math.max(11, root.settings.iconSize - 2)
            color: root.settings.textColor
        }
    }

    MouseArea {
        id: barArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton && root.connected) {
                if (root.recording && typeof studio.toggleRecordPause === "function") studio.toggleRecordPause()
                else if (typeof studio.toggleRecord === "function") studio.toggleRecord()
                return
            }
            root.togglePopup()
        }
    }

    ToolTip {
        visible: barArea.containsMouse && !popup.visible
        delay: 450
        text: {
            if (!root.connected) return "OBS Studio · Not connected (click for setup)"
            const parts = []
            if (root.recording) parts.push((root.paused ? "Paused " : "Recording ") + root.clock(studio.recording?.duration))
            if (root.streaming) parts.push("Streaming " + root.clock(studio.streaming?.duration))
            if (root.replayActive) parts.push("Replay buffer active")
            if (studio.scene) parts.push("Scene: " + studio.scene)
            return parts.length ? parts.join("\n") : "OBS Studio · Connected (idle)"
        }
    }

    MotionPopup {
        id: popup
        title: "OBS Studio"
        anchor: root
        theme: root.theme
        backdropItem: panel.backdropTarget
        width: 372 + (Skin.popupConnected ? 0 : root.look.shadow)
        height: panel.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow)
        onHeightChanged: if (visible) root.placePopup()

        Card {
            id: panel
            width: 372
            look: root.look
            spacing: 12
            attachEdge: root.bar.edge

            // Header bar with live status pill, settings shortcut & refresh
            Item {
                width: parent.width
                height: 32

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "OBS Studio"
                        font: root.look.titleFont
                        color: root.look.text
                    }

                    Tag {
                        anchors.verticalCenter: parent.verticalCenter
                        look: root.look
                        fill: !root.connected ? (studio.error ? root.look.coral : root.look.yellow)
                            : root.recording ? (root.paused ? root.look.yellow : root.look.coral)
                            : root.streaming ? root.look.coral
                            : root.look.green
                        label: !root.connected ? (studio.error ? "Error" : "Offline")
                            : root.recording ? (root.paused ? "PAUSED" : "REC")
                            : root.streaming ? "LIVE"
                            : "Ready"
                    }
                }

                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 6

                    Raised {
                        objectName: "obs-popup-refresh"
                        look: root.look
                        width: 30; height: 28
                        glyph: "\ue72c"
                        glyphSize: 12
                        fill: root.look.paper
                        Accessible.name: "Refresh OBS connection"
                        onClicked: if (typeof studio.refresh === "function") studio.refresh()
                    }

                    Raised {
                        objectName: "obs-popup-settings"
                        look: root.look
                        width: 30; height: 28
                        glyph: "\ue713"
                        glyphSize: 12
                        fill: root.look.paper
                        Accessible.name: "Open OBS widget settings"
                        onClicked: {
                            popup.close()
                            Shell.openWidgetSettings(root.bar, "Recording")
                        }
                    }
                }
            }

            // Disconnected / Authentication error panel
            Rectangle {
                visible: !root.connected
                width: parent.width
                implicitHeight: offCol.implicitHeight + 24
                radius: 10
                color: root.look.inset
                border.width: 2
                border.color: root.look.ink

                Column {
                    id: offCol
                    x: 14; y: 12
                    width: parent.width - 28
                    spacing: 9

                    Text {
                        visible: !!studio.error
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: studio.error || ""
                        font: root.look.strongFont
                        color: root.look.coral
                    }

                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: "Connect to OBS WebSocket (" + (root.settings.host || "localhost") + ":" + root.settings.port + ")"
                        font: root.look.strongFont
                        color: root.look.text
                    }

                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        font: root.look.smallFont
                        color: root.look.secondary
                        text: "1. In OBS Studio, open Tools → WebSocket Server Settings.\n"
                            + "2. Enable WebSocket server on port " + root.settings.port + ".\n"
                            + "3. If authentication is enabled, paste the Server Password in OBS Widget Settings (or set OBS_PASSWORD)."
                    }

                    Raised {
                        objectName: "obs-open-setup"
                        look: root.look
                        height: 32
                        glyph: "\ue713"
                        label: "Open OBS Widget Settings"
                        fill: root.look.yellow
                        onClicked: {
                            popup.close()
                            Shell.openWidgetSettings(root.bar, "Recording")
                        }
                    }
                }
            }

            // Connected: Outputs control card (Recording, Streaming, Replay Buffer)
            Rectangle {
                visible: root.connected
                width: parent.width
                implicitHeight: outCol.implicitHeight + 22
                radius: 10
                color: root.look.inset
                border.width: 2
                border.color: root.look.ink

                Column {
                    id: outCol
                    x: 12; y: 11
                    width: parent.width - 24
                    spacing: 10

                    // Recording controls row
                    Item {
                        width: parent.width
                        height: 34

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Rectangle {
                                visible: root.recording && !root.paused
                                anchors.verticalCenter: parent.verticalCenter
                                width: 10; height: 10; radius: 5
                                color: root.look.coral
                                border.width: 1.5; border.color: root.look.ink
                            }
                            Text {
                                visible: !(root.recording && !root.paused)
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.paused ? "\ue769" : "\ue7c8"
                                font.family: root.look.iconFont.family; font.pixelSize: 15
                                color: root.paused ? root.look.yellow : root.look.secondary
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 0
                                Text {
                                    text: root.recording ? (root.paused ? "Paused" : "Recording") : "Recording"
                                    font: root.look.strongFont
                                    color: root.look.text
                                }
                                Text {
                                    text: root.recording ? root.clock(studio.recording?.duration) : "Idle"
                                    font: root.look.smallFont
                                    color: root.recording ? root.look.text : root.look.secondary
                                }
                            }
                        }

                        Row {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 6

                            Raised {
                                objectName: "obs-record-pause"
                                visible: root.recording
                                look: root.look
                                height: 30
                                glyph: root.paused ? "\ue768" : "\ue769"
                                glyphSize: 11
                                label: root.paused ? "Resume" : "Pause"
                                fill: root.look.yellow
                                onClicked: if (typeof studio.toggleRecordPause === "function") studio.toggleRecordPause()
                            }

                            Raised {
                                objectName: "obs-record-toggle"
                                look: root.look
                                height: 30
                                glyph: root.recording ? "\ue71a" : "\ue7c8"
                                glyphSize: 11
                                label: root.recording ? "Stop" : "Record"
                                fill: root.recording ? root.look.coral : root.look.paper
                                onClicked: if (typeof studio.toggleRecord === "function") studio.toggleRecord()
                            }
                        }
                    }

                    Rectangle { width: parent.width; height: 1; color: root.look.ink; opacity: 0.16 }

                    // Streaming controls row
                    Item {
                        width: parent.width
                        height: 34

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\ue93e"
                                font.family: root.look.iconFont.family; font.pixelSize: 15
                                color: root.streaming ? root.look.coral : root.look.secondary
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 0
                                Text {
                                    text: !root.streaming ? "Streaming"
                                        : studio.streaming?.reconnecting ? "Reconnecting…" : "Streaming"
                                    font: root.look.strongFont
                                    color: root.look.text
                                }
                                Text {
                                    text: !root.streaming ? "Offline"
                                        : root.clock(studio.streaming?.duration)
                                            + ((studio.streaming?.skippedFrames ?? 0) > 0 ? (" · " + studio.streaming.skippedFrames + " dropped") : "")
                                    font: root.look.smallFont
                                    color: root.streaming ? root.look.text : root.look.secondary
                                }
                            }
                        }

                        Raised {
                            objectName: "obs-stream-toggle"
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            look: root.look
                            height: 30
                            glyph: root.streaming ? "\ue71a" : "\ue93e"
                            glyphSize: 11
                            label: root.streaming ? "Stop" : "Go Live"
                            fill: root.streaming ? root.look.coral : root.look.paper
                            onClicked: if (typeof studio.toggleStream === "function") studio.toggleStream()
                        }
                    }

                    Rectangle { visible: root.replayAvailable; width: parent.width; height: 1; color: root.look.ink; opacity: 0.16 }

                    // Replay buffer row (shown when enabled in OBS output settings)
                    Item {
                        visible: root.replayAvailable
                        width: parent.width
                        height: 34

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\ue81c"
                                font.family: root.look.iconFont.family; font.pixelSize: 15
                                color: root.replayActive ? root.look.green : root.look.secondary
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 0
                                Text {
                                    text: "Replay buffer"
                                    font: root.look.strongFont
                                    color: root.look.text
                                }
                                Text {
                                    text: savedTimer.running ? "Replay saved!" : (root.replayActive ? "Armed" : "Off")
                                    font: root.look.smallFont
                                    color: savedTimer.running ? root.look.green : root.look.secondary
                                }
                            }
                        }

                        Row {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 6

                            Raised {
                                objectName: "obs-replay-save"
                                visible: root.replayActive
                                look: root.look
                                height: 30
                                glyph: "\ue74e"
                                glyphSize: 11
                                label: "Save"
                                fill: root.look.yellow
                                onClicked: if (typeof studio.saveReplay === "function") studio.saveReplay()
                            }

                            Raised {
                                objectName: "obs-replay-toggle"
                                look: root.look
                                height: 30
                                label: root.replayActive ? "Stop" : "Start"
                                fill: root.replayActive ? root.look.coral : root.look.paper
                                onClicked: if (typeof studio.toggleReplayBuffer === "function") studio.toggleReplayBuffer()
                            }
                        }
                    }
                }
            }

            // Connected: Scene switcher & studio / audio quick toggles
            Rectangle {
                visible: root.connected
                width: parent.width
                implicitHeight: ctrlCol.implicitHeight + 22
                radius: 10
                color: root.look.inset
                border.width: 2
                border.color: root.look.ink

                Column {
                    id: ctrlCol
                    x: 12; y: 11
                    width: parent.width - 24
                    spacing: 10

                    // Scene switcher
                    Item {
                        visible: root.scenesList.length > 0
                        width: parent.width
                        height: 34

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\ue8b9"
                                font.family: root.look.iconFont.family; font.pixelSize: 14
                                color: root.look.secondary
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Scene"
                                font: root.look.strongFont
                                color: root.look.text
                            }
                        }

                        BrutCombo {
                            objectName: "obs-scene-combo"
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            width: 196; height: 32
                            look: root.look
                            model: root.scenesList
                            currentIndex: Math.max(0, root.scenesList.indexOf(studio.scene))
                            Accessible.name: "OBS Scene"
                            onActivated: idx => {
                                if (typeof studio.showScene === "function" && root.scenesList[idx])
                                    studio.showScene(root.scenesList[idx])
                            }
                        }
                    }

                    // Audio mute toggles (when OBS exposes mic or desktop audio)
                    Row {
                        visible: root.hasMic || root.hasDesktopAudio
                        width: parent.width
                        spacing: 8

                        Raised {
                            objectName: "obs-mic-toggle"
                            visible: root.hasMic
                            look: root.look
                            width: root.hasDesktopAudio ? Math.floor((parent.width - 8) / 2) : parent.width
                            height: 32
                            glyph: root.micMuted ? "\uf781" : "\ue720"
                            glyphSize: 12
                            label: root.micMuted ? "Mic muted" : "Mic live"
                            fill: root.micMuted ? root.look.coral : root.look.green
                            onClicked: if (typeof studio.toggleMicrophone === "function") studio.toggleMicrophone()
                        }

                        Raised {
                            objectName: "obs-desktop-toggle"
                            visible: root.hasDesktopAudio
                            look: root.look
                            width: root.hasMic ? (parent.width - Math.floor((parent.width - 8) / 2) - 8) : parent.width
                            height: 32
                            glyph: root.desktopMuted ? "\ue74f" : "\ue767"
                            glyphSize: 12
                            label: root.desktopMuted ? "Desktop muted" : "Desktop live"
                            fill: root.desktopMuted ? root.look.coral : root.look.green
                            onClicked: if (typeof studio.toggleDesktopAudio === "function") studio.toggleDesktopAudio()
                        }
                    }

                    // Virtual Camera & Studio Mode quick toggles
                    Row {
                        width: parent.width
                        spacing: 8

                        Raised {
                            objectName: "obs-vcam-toggle"
                            look: root.look
                            width: Math.floor((parent.width - 8) / 2)
                            height: 32
                            glyph: "\ue714"
                            glyphSize: 12
                            label: studio.virtualCam ? "Virtual Cam On" : "Virtual Cam"
                            fill: studio.virtualCam ? root.look.yellow : root.look.paper
                            onClicked: if (typeof studio.toggleVirtualCam === "function") studio.toggleVirtualCam()
                        }

                        Raised {
                            objectName: "obs-studio-toggle"
                            look: root.look
                            width: parent.width - Math.floor((parent.width - 8) / 2) - 8
                            height: 32
                            glyph: "\ue7f4"
                            glyphSize: 12
                            label: studio.studioMode ? "Studio Mode On" : "Studio Mode"
                            fill: studio.studioMode ? root.look.yellow : root.look.paper
                            onClicked: if (typeof studio.toggleStudioMode === "function") studio.toggleStudioMode()
                        }
                    }
                }
            }

            // Subtle footer strip
            Item {
                visible: root.connected
                width: parent.width
                height: 16
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (root.settings.host || "localhost") + ":" + root.settings.port
                    font: root.look.smallFont
                    color: root.look.secondary
                }
                Text {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: "Mid-click bar: " + (root.recording ? "pause" : "record")
                    font: root.look.smallFont
                    color: root.look.secondary
                }
            }
        }
    }
}
