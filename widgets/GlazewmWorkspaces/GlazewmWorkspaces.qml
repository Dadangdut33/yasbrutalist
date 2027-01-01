pragma ComponentBehavior: Bound

import QtQuick
import QtWebSockets
import Yasb
import Yasb.Bar
import Yasb.Themes
import "../../shell/BrutKit/components/Workspaces"
import "../../shell/BrutShell"
import "../../shell/BrutKit/components/Workspaces/WorkspaceMap.js" as WorkspaceMap

// Neo-brutalist GlazeWM v3 & MotionWM workspaces switcher.
// Uses YASB's native GlazewmWorkspaceList when it provides workspaces (including app icons),
// and seamlessly falls back to an in-process Qt WebSocket IPC bridge for MotionWM and
// GlazeWM v3-compatible servers when native workspace matching yields no items.
Item {
    id: glazewmWorkspaces

    component Settings: WorkspaceSettings {
        offlineLabel: "GlazeWM"
        property bool showAppIcons: false
        property int maxIcons: 3
        property bool hideDuplicates: true
        property bool hideFloating: false
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: glazewmWorkspaces.theme
    }

    readonly property QtObject model: workspaceList
    readonly property bool vertical: bar.vertical
    readonly property var nativeWorkspaces: workspaceList.workspaces && typeof workspaceList.workspaces.length === "number"
        ? Array.from(workspaceList.workspaces) : []
    readonly property bool useDirect: directOnline && (!workspaceList.connected || nativeWorkspaces.length === 0)
    readonly property bool isConnected: workspaceList.connected || directOnline
    readonly property string wmReportKey: "glazewm-ws:" + (bar?.name || "bar")
    onIsConnectedChanged: Shell.reportExternalWm(wmReportKey, isConnected)
    Component.onCompleted: Shell.reportExternalWm(wmReportKey, isConnected)
    Component.onDestruction: {
        directRetry.stop()
        directRefreshDebounce.stop()
        directSocket.active = false
        Shell.reportExternalWm(wmReportKey, false)
    }
    readonly property bool shown: strip.shown
    readonly property var workspacesList: useDirect ? directWorkspaces : nativeWorkspaces

    // Direct WebSocket state (authorizes cleanly as the YASB executable for MotionWM)
    property bool directOnline: directSocket.status === WebSocket.Open
    property var rawDirectWorkspaces: []
    property var rawDirectMonitors: []
    property bool directSubscribed: false

    readonly property var matchedMonitor: settings.monitorExclusive
        ? WorkspaceMap.matchMonitor(rawDirectMonitors, bar?.screenName, Array.from(Qt.application.screens ?? []), bar?.Window.window?.screen)
        : null
    readonly property var directWorkspaces: WorkspaceMap.workspaceList(rawDirectWorkspaces ?? [], rawDirectMonitors ?? [], matchedMonitor)

    implicitWidth: strip.implicitWidth
    implicitHeight: strip.implicitHeight
    visible: shown

    function activateWorkspaceByName(name) {
        const target = String(name ?? "").trim()
        if (!target) return
        if (useDirect) {
            if (directSocket.status === WebSocket.Open)
                directSocket.sendTextMessage("command focus --workspace " + target)
        } else {
            workspaceList.activateWorkspace(target)
        }
    }

    function stepWorkspace(direction) {
        if (useDirect) {
            if (directSocket.status === WebSocket.Open)
                directSocket.sendTextMessage(direction < 0 ? "command focus --prev-workspace" : "command focus --next-workspace")
        } else {
            workspaceList.switchWorkspace(direction)
        }
    }

    GlazewmWorkspaceList {
        id: workspaceList
        serverUri: glazewmWorkspaces.settings.serverUri || "ws://localhost:6123"
        screenName: glazewmWorkspaces.bar?.screenName ?? ""
        monitorExclusive: glazewmWorkspaces.settings.monitorExclusive
        appIcons: ({
            enabledPopulated: glazewmWorkspaces.settings.showAppIcons,
            enabledActive: glazewmWorkspaces.settings.showAppIcons,
            enabledFocused: glazewmWorkspaces.settings.showAppIcons,
            maxIcons: glazewmWorkspaces.settings.maxIcons,
            hideDuplicates: glazewmWorkspaces.settings.hideDuplicates,
            hideFloating: glazewmWorkspaces.settings.hideFloating
        })
    }

    readonly property bool needDirectSocket: !Shell.shuttingDown && (!workspaceList.connected || nativeWorkspaces.length === 0)
    property int directRetryDelay: 4000
    onNeedDirectSocketChanged: {
        if (needDirectSocket && !directSocket.active && !directRetry.running) directRetry.restart()
        else if (!needDirectSocket) {
            directRetry.stop()
            directRefreshDebounce.stop()
            if (directSocket.active) directSocket.active = false
        }
    }

    Timer {
        id: directRetry
        interval: 4000
        repeat: false
        onTriggered: {
            if (glazewmWorkspaces.needDirectSocket && !directSocket.active) {
                directSocket.active = true
            }
        }
    }

    Timer {
        id: directRefreshDebounce
        interval: 60
        repeat: false
        onTriggered: {
            if (directSocket.status === WebSocket.Open) {
                directSocket.sendTextMessage("query monitors")
                directSocket.sendTextMessage("query workspaces")
            }
        }
    }

    WebSocket {
        id: directSocket
        objectName: "glazewm-ws-direct"
        url: glazewmWorkspaces.settings.serverUri || "ws://localhost:6123"
        active: glazewmWorkspaces.needDirectSocket

        function queryAll() {
            if (status !== WebSocket.Open) return
            if (!glazewmWorkspaces.directSubscribed) {
                sendTextMessage("sub -e workspace_updated workspace_activated workspace_deactivated focus_changed window_managed window_unmanaged")
                glazewmWorkspaces.directSubscribed = true
            }
            sendTextMessage("query monitors")
            sendTextMessage("query workspaces")
        }

        function handleRaw(raw) {
            let reply
            try { reply = JSON.parse(raw) } catch (_) { return }
            if (!reply || typeof reply !== "object") return
            if (reply.messageType === "event_subscription") {
                if (!directRefreshDebounce.running) directRefreshDebounce.start()
                return
            }
            const req = String(reply.clientMessage ?? reply.client_message ?? "")
            const data = reply.data ?? {}
            if (reply.success === false) return
            if (req === "query monitors") {
                const mons = Array.isArray(data.monitors) ? data.monitors : (Array.isArray(data) ? data : [])
                glazewmWorkspaces.rawDirectMonitors = mons
                // Also extract nested workspaces from monitors if top-level query workspaces is empty
                if (!glazewmWorkspaces.rawDirectWorkspaces.length && mons.length) {
                    const nested = []
                    for (const m of mons) {
                        for (const c of (m.children ?? [])) {
                            if (c.type === "workspace" || c.name !== undefined) {
                                nested.push(Object.assign({ monitorId: m.id, monitorName: m.deviceName ?? m.name ?? "" }, c))
                            }
                        }
                    }
                    if (nested.length) glazewmWorkspaces.rawDirectWorkspaces = nested
                }
            } else if (req === "query workspaces") {
                const ws = Array.isArray(data.workspaces) ? data.workspaces : (Array.isArray(data) ? data : [])
                glazewmWorkspaces.rawDirectWorkspaces = ws
            } else if (/^(command|c) /.test(req)) {
                directRefreshDebounce.restart()
            }
        }

        onTextMessageReceived: message => handleRaw(message)
        onStatusChanged: status => {
            if (status === WebSocket.Open) {
                directRetry.stop()
                glazewmWorkspaces.directRetryDelay = 4000
                queryAll()
            } else if (status === WebSocket.Closed || status === WebSocket.Error) {
                glazewmWorkspaces.directSubscribed = false
                if (directSocket.active) directSocket.active = false
                if (glazewmWorkspaces.needDirectSocket) {
                    directRetry.interval = glazewmWorkspaces.directRetryDelay
                    glazewmWorkspaces.directRetryDelay = Math.min(15000, Math.round(glazewmWorkspaces.directRetryDelay * 1.5))
                    directRetry.restart()
                }
            }
        }
    }

    WorkspaceStrip {
        id: strip
        anchors.centerIn: parent
        manager: "GlazeWM"
        settings: glazewmWorkspaces.settings
        vertical: glazewmWorkspaces.vertical
        isConnected: glazewmWorkspaces.isConnected
        workspacesList: glazewmWorkspaces.workspacesList
        iconLayout: true
        showAppIcons: glazewmWorkspaces.settings.showAppIcons
        onActivated: name => glazewmWorkspaces.activateWorkspaceByName(name)
        onStepped: direction => glazewmWorkspaces.stepWorkspace(direction)
    }
}
