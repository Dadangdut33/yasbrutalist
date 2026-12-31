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

// Neo-brutalist GlazeWM v3 control widget & workspace/window controller.
// Uses YASB's native GlazewmTiling, GlazewmBindingModes and GlazewmWorkspaceList for instant state
// plus widgets/BrutShell/glazewm_ipc.ps1 for full WebSocket IPC commands against any GlazeWM v3-compatible server.
Item {
    id: control

    component Settings: QtObject {
        required property Theme theme

        property bool motionWM: false
        property string serverUri: "ws://localhost:6123"
        property int iconSize: 18
        property bool showLabel: false
        property bool showBindingMode: true
        property bool hideIfOffline: false
        property bool monitorExclusive: true
        property color textColor: theme.colors.text
        property font font
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: control.theme
    }
    readonly property Look look: Look { theme: control.theme }
    readonly property string wmTitle: settings.motionWM ? qsTr("MotionWM control") : qsTr("GlazeWM control")
    readonly property bool vertical: bar.vertical

    readonly property string effectiveUri: (settings.serverUri || "ws://localhost:6123").trim() || "ws://localhost:6123"
    readonly property bool connected: tiling.connected || workspaceList.connected || bindingModes.connected || ipcConnected
    readonly property bool shown: connected || !settings.hideIfOffline
    readonly property bool popupOpen: popup.visible

    readonly property string activeDirection: {
        const d = String(tiling.direction || ipcDirection || "horizontal").toLowerCase()
        return d === "vertical" ? "vertical" : "horizontal"
    }
    readonly property bool modeActive: !!bindingModes.active
    readonly property string modeLabel: String(bindingModes.displayName || bindingModes.name || "").trim()
    readonly property var workspacesList: workspaceList.workspaces && typeof workspaceList.workspaces.length === "number"
        ? Array.from(workspaceList.workspaces) : []
    readonly property var activeWorkspace: workspacesList.find(w => !!w.focused) ?? workspacesList.find(w => !!w.displayed) ?? null

    property bool ipcConnected: false
    property bool ipcPaused: false
    property string ipcDirection: ""
    property string focusedTitle: ""
    property string focusedProcess: ""
    property string focusedState: ""
    property string statusNote: ""

    readonly property string stateText: !connected ? qsTr("Offline")
        : ipcPaused ? qsTr("Paused")
        : modeActive ? (modeLabel || qsTr("Mode")) : qsTr("Connected")
    readonly property color stateFill: !connected ? look.coral
        : (ipcPaused || modeActive) ? look.yellow : look.green
    readonly property color iconTint: !connected ? look.coral
        : (ipcPaused || modeActive) ? look.yellow : settings.textColor

    readonly property string ipcScript: decodeURIComponent(
        Qt.resolvedUrl("../BrutShell/glazewm_ipc.ps1").toString().replace("file:///", "")
    ).replace(/\//g, "\\")

    implicitWidth: shown ? barRow.implicitWidth : 0
    implicitHeight: shown ? Math.max(settings.iconSize + 4, barRow.implicitHeight) : 0
    visible: shown

    function parseIpcOutput(raw) {
        let data = raw
        if (typeof data === "string") {
            const text = data.trim()
            if (!text) return
            const lines = text.split(/\r?\n/).filter(l => l.trim().startsWith("{"))
            if (!lines.length) return
            try { data = JSON.parse(lines[lines.length - 1]) } catch (_) { return }
        }
        if (!data || typeof data !== "object") return
        ipcConnected = !!data.connected
        if (data.paused !== undefined) ipcPaused = !!data.paused
        if (data.direction) ipcDirection = String(data.direction)
        if (data.focusedTitle !== undefined) focusedTitle = String(data.focusedTitle || "")
        if (data.focusedProcess !== undefined) focusedProcess = String(data.focusedProcess || "")
        if (data.focusedState !== undefined) focusedState = String(data.focusedState || "")
        statusNote = data.ok === false && data.error ? String(data.error) : ""
    }

    function queryState() {
        if (ipcProc.running) return
        statusNote = ""
        ipcProc.command = ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
            "-File", ipcScript, "-Uri", effectiveUri, "-QueryState"]
        ipcProc.run()
    }

    function runIpcCommand(cmd: string) {
        if (ipcProc.running) return
        statusNote = ""
        ipcProc.command = ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
            "-File", ipcScript, "-Uri", effectiveUri, "-Command", cmd, "-QueryAfter"]
        ipcProc.run()
    }

    function setDirection(dir: string) {
        if (activeDirection === dir) return
        if (tiling.connected) tiling.toggleTilingDirection()
        else runIpcCommand(settings.motionWM ? "toggle-tiling-direction" : "set-tiling-direction " + dir)
    }

    function placePopup() {
        Shell.placePopup(popup, control, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) { popup.close(); return }
        placePopup()
        popup.open()
        queryState()
    }

    // Animated two-tile split-direction icon (Horizontal = left|right, Vertical = top/bottom)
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
            Behavior on color { enabled: si.animate; ColorAnimation { duration: Motion.ms(160) } }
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
            Behavior on color { enabled: si.animate; ColorAnimation { duration: Motion.ms(160) } }
        }
    }

    GlazewmTiling {
        id: tiling
        serverUri: control.effectiveUri
    }

    GlazewmBindingModes {
        id: bindingModes
        serverUri: control.effectiveUri
    }

    GlazewmWorkspaceList {
        id: workspaceList
        serverUri: control.effectiveUri
        screenName: control.bar?.screenName ?? ""
        monitorExclusive: control.settings.monitorExclusive
    }

    Process {
        id: ipcProc
        format: "json"
        timeout: 6000
        onFinished: {
            const payload = (data && typeof data === "object" && data.connected !== undefined) ? data : output
            control.parseIpcOutput(payload)
        }
        onFailed: msg => { control.statusNote = msg || "IPC helper failed" }
    }

    Process {
        id: startWmProc
        command: ["powershell.exe", "-NoProfile", "-WindowStyle", "Hidden", "-Command",
            "Start-Process glazewm -WindowStyle Hidden"]
    }

    Row {
        id: barRow
        anchors.centerIn: parent
        spacing: 6

        SplitIcon {
            anchors.verticalCenter: parent.verticalCenter
            size: control.settings.iconSize
        }

        Text {
            visible: control.settings.showLabel && !control.vertical
            anchors.verticalCenter: parent.verticalCenter
            text: !control.connected ? qsTr("Off") : (control.activeDirection === "vertical" ? qsTr("Vert") : qsTr("Horiz"))
            textFormat: Text.PlainText
            font: control.settings.font.family ? control.settings.font : control.theme.bar.font
            color: control.settings.textColor
        }

        Rectangle {
            objectName: "glazewm-bar-mode-pill"
            visible: control.settings.showBindingMode && control.modeActive && !control.vertical
            anchors.verticalCenter: parent.verticalCenter
            width: modeBadgeLbl.implicitWidth + 10
            height: Math.max(18, control.settings.iconSize + 2)
            radius: 5
            color: control.look.yellow
            border.width: 2; border.color: control.look.ink
            Text {
                id: modeBadgeLbl
                anchors.centerIn: parent
                text: (control.modeLabel || "MODE").toUpperCase()
                textFormat: Text.PlainText
                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                color: Skin.chipText(control.look.yellow)
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) {
                if (tiling.connected) tiling.toggleTilingDirection()
                else control.runIpcCommand("toggle-tiling-direction")
            } else {
                control.togglePopup()
            }
        }
    }

    Accessible.role: Accessible.Button
    Accessible.name: control.wmTitle + qsTr(": %1 (%2)").arg(control.stateText).arg(control.activeDirection)
    Accessible.onPressAction: control.togglePopup()

    MotionPopup {
        id: popup
        objectName: "glazewm-control-popup"

        title: control.wmTitle
        width: 348 + (Skin.popupConnected ? 0 : control.look.shadow)
        height: card.implicitHeight + (Skin.popupConnected ? 0 : control.look.shadow)
        anchor: control
        theme: control.theme
        font: control.theme.popup.font
        backdropItem: card.backdropTarget
        onHeightChanged: if (visible) control.placePopup()
        onVisibleChanged: {
            if (!visible) reveal = 0
            else Qt.callLater(control.placePopup)
        }

        Card {
            id: card
            look: control.look
            width: 348
            attachEdge: control.bar.edge
            spacing: 12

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

                    SplitIcon {
                        anchors.centerIn: parent
                        size: 22
                        tint: control.connected ? (control.ipcPaused ? control.look.yellow : control.look.text) : control.look.coral
                    }
                }

                Column {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: control.settings.motionWM ? "MotionWM" : qsTr("GlazeWM v3")
                        font: control.look.titleFont
                        color: control.look.text
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: control.effectiveUri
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

            // Active binding mode alert banner
            Rectangle {
                objectName: "glazewm-binding-banner"
                visible: control.modeActive
                width: parent.width - 3
                height: 38
                radius: 8
                color: control.look.yellow
                border.width: 2; border.color: control.look.ink

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10; anchors.rightMargin: 8
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: qsTr("Binding mode: %1").arg(control.modeLabel || control.bindingModes.name)
                        font: control.look.strongFont
                        color: Skin.chipText(control.look.yellow)
                    }
                    Raised {
                        objectName: "glazewm-exit-mode"
                        look: control.look; height: 24
                        label: qsTr("Exit")
                        fill: control.look.paper
                        onClicked: bindingModes.disableBindingMode()
                    }
                }
            }

            // Active workspace + focused window strip
            Rectangle {
                visible: control.connected && (control.activeWorkspace !== null || control.focusedTitle !== "")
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
                        text: {
                            const ws = control.activeWorkspace ? (qsTr("Space %1").arg(control.activeWorkspace.displayName || control.activeWorkspace.name)) : ""
                            const win = control.focusedTitle || control.focusedProcess
                            if (ws && win) return ws + " · " + win
                            return ws || win
                        }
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

            // Tiling direction picker (Horizontal / Vertical)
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

                            objectName: "glazewm-dir-" + modelData.id
                            width: Math.floor((parent.width - 8) / 2)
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

            // Quick workspace switcher strip
            Column {
                visible: control.connected && control.workspacesList.length > 0
                width: parent.width - 3
                spacing: 6

                RowLayout {
                    width: parent.width
                    Text {
                        Layout.fillWidth: true
                        text: qsTr("WORKSPACES")
                        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.7
                        color: control.look.secondary
                    }
                    Row {
                        spacing: 4
                        Raised {
                            objectName: "glazewm-prev-ws"
                            look: control.look; height: 24; width: 30
                            label: "←"
                            fill: control.look.paper
                            onClicked: workspaceList.switchWorkspace(-1)
                        }
                        Raised {
                            objectName: "glazewm-next-ws"
                            look: control.look; height: 24; width: 30
                            label: "→"
                            fill: control.look.paper
                            onClicked: workspaceList.switchWorkspace(1)
                        }
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: control.workspacesList
                        delegate: Raised {
                            required property var modelData
                            objectName: "glazewm-jump-" + modelData.name
                            look: control.look
                            height: 28
                            label: String(modelData.displayName || modelData.name)
                            fill: modelData.focused ? control.look.slab
                                : modelData.displayed ? control.look.sky
                                : (modelData.windowCount ?? 0) > 0 ? control.look.yellow : control.look.paper
                            onClicked: workspaceList.activateWorkspace(String(modelData.name ?? ""))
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
                        objectName: "glazewm-toggle-floating"
                        look: control.look
                        width: Math.floor((parent.width - 8) / 2); height: 32
                        label: qsTr("Toggle Float")
                        fill: control.focusedState === "floating" ? control.look.yellow : control.look.paper
                        enabled: !ipcProc.running
                        onClicked: control.runIpcCommand("toggle-floating")
                    }
                    Raised {
                        objectName: "glazewm-toggle-fullscreen"
                        look: control.look
                        width: Math.floor((parent.width - 8) / 2); height: 32
                        label: qsTr("Fullscreen")
                        fill: control.focusedState === "fullscreen" ? control.look.sky : control.look.paper
                        enabled: !ipcProc.running
                        onClicked: control.runIpcCommand("toggle-fullscreen")
                    }
                    Raised {
                        objectName: "glazewm-toggle-minimized"
                        look: control.look
                        width: Math.floor((parent.width - 8) / 2); height: 32
                        label: qsTr("Minimize")
                        fill: control.look.paper
                        enabled: !ipcProc.running
                        onClicked: control.runIpcCommand("toggle-minimized")
                    }
                    Raised {
                        objectName: "glazewm-set-tiling"
                        look: control.look
                        width: Math.floor((parent.width - 8) / 2); height: 32
                        label: control.settings.motionWM ? qsTr("Toggle pin") : qsTr("Force Tiling")
                        fill: control.look.paper
                        enabled: !ipcProc.running
                        onClicked: control.runIpcCommand(control.settings.motionWM ? "toggle-pin" : "set-tiling")
                    }
                }
            }

            // WM server controls
            Column {
                width: parent.width - 3
                spacing: 6

                Text {
                    text: control.settings.motionWM ? qsTr("LAYOUT") : qsTr("SERVER CONTROLS")
                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.7
                    color: control.look.secondary
                }

                Grid {
                    width: parent.width
                    columns: 2
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: control.settings.motionWM ? [
                            {label:qsTr("Previous layout"), cmd:"layout previous"},
                            {label:qsTr("Next layout"), cmd:"layout next"},
                            {label:qsTr("Monocle"), cmd:"toggle-monocle"},
                            {label:qsTr("Auto layout"), cmd:"layout auto"}
                        ] : []
                        Raised {
                            required property var modelData
                            objectName: "motionwm-" + modelData.cmd.replace(" ", "-")
                            look: control.look
                            width: Math.floor((parent.width - 8) / 2); height: 32
                            label: modelData.label
                            fill: control.look.paper
                            enabled: control.connected && !ipcProc.running
                            onClicked: control.runIpcCommand(modelData.cmd)
                        }
                    }
                    Raised {
                        objectName: "glazewm-toggle-pause"
                        visible: !control.settings.motionWM
                        look: control.look
                        width: Math.floor((parent.width - 8) / 2); height: 32
                        label: control.ipcPaused ? qsTr("Resume WM") : qsTr("Pause WM")
                        fill: control.ipcPaused ? control.look.yellow : control.look.paper
                        enabled: control.connected && !ipcProc.running
                        onClicked: control.runIpcCommand("wm-toggle-pause")
                    }
                    Raised {
                        objectName: "glazewm-reload-config"
                        visible: !control.settings.motionWM
                        look: control.look
                        width: Math.floor((parent.width - 8) / 2); height: 32
                        label: qsTr("Reload Config")
                        fill: control.look.paper
                        enabled: control.connected && !ipcProc.running
                        onClicked: control.runIpcCommand("wm-reload-config")
                    }
                    Raised {
                        objectName: "glazewm-redraw"
                        visible: !control.settings.motionWM
                        look: control.look
                        width: Math.floor((parent.width - 8) / 2); height: 32
                        label: qsTr("Redraw")
                        fill: control.look.paper
                        enabled: control.connected && !ipcProc.running
                        onClicked: control.runIpcCommand("wm-redraw")
                    }
                    Raised {
                        objectName: "glazewm-mode-or-start"
                        visible: !control.settings.motionWM
                        look: control.look
                        width: Math.floor((parent.width - 8) / 2); height: 32
                        label: control.connected
                            ? (control.modeActive ? qsTr("Exit Mode") : qsTr("Resize Mode"))
                            : qsTr("Start GlazeWM")
                        fill: !control.connected ? control.look.green
                            : control.modeActive ? control.look.yellow : control.look.paper
                        enabled: !ipcProc.running
                        onClicked: {
                            if (!control.connected) {
                                startWmProc.start()
                            } else if (control.modeActive) {
                                bindingModes.disableBindingMode()
                            } else {
                                bindingModes.enableBindingMode("resize")
                            }
                        }
                    }
                }
            }

            // Offline helper banner
            Rectangle {
                visible: !control.connected
                width: parent.width - 3
                implicitHeight: offCol.implicitHeight + 16
                radius: 8
                color: control.look.inset
                border.width: 2; border.color: control.look.ink
                Column {
                    id: offCol
                    x: 10; y: 8; width: parent.width - 20; spacing: 4
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: qsTr("Waiting for the window manager at %1. Check the IPC WebSocket URI in widget settings.").arg(control.effectiveUri)
                        font: control.look.smallFont
                        color: control.look.secondary
                    }
                    Raised {
                        look: control.look; height: 26
                        label: qsTr("Retry Connection")
                        fill: control.look.paper
                        enabled: !ipcProc.running
                        onClicked: control.queryState()
                    }
                }
            }

            Text {
                visible: control.statusNote !== "" && control.connected
                width: parent.width - 3
                wrapMode: Text.WordWrap
                text: control.statusNote
                textFormat: Text.PlainText
                font: control.look.smallFont
                color: control.look.coral
            }
        }
    }
}
