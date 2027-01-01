pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtWebSockets
import Yasb

// Centralized, ref-counted MotionWM WebSocket IPC service shared across all bars & monitors.
// Keeps exactly ONE connection to MotionWM regardless of monitor count, uses clean exponential
// backoff without synchronous active=false/true churn (avoiding Qt QNativeSocketEngine warnings),
// and disconnects instantaneously on Shell teardown so YASB screen-wake reloads finish quickly.
QtObject {
    id: svc

    property int consumers: 0
    property string serverUri: "ws://localhost:6123"

    property bool online: false
    property string version: ""
    property bool paused: false
    property string direction: "horizontal"
    property string layoutKey: ""
    property string workspaceName: ""
    property string focusedTitle: ""
    property string focusedProcess: ""
    property string focusedState: ""
    property string issue: ""
    property var rawMonitors: []
    property var rawWorkspaces: []
    property bool subscribed: false
    property int retryDelayMs: 4000

    readonly property bool activeWanted: consumers > 0 && !Shell.shuttingDown
    readonly property bool running: deadline.running

    function retain(uri) {
        const clean = String(uri || "").trim()
        if (clean) serverUri = clean
        consumers += 1
        if (activeWanted && !socket.active && !retryTimer.running) {
            socket.active = true
        }
    }

    function release() {
        consumers = Math.max(0, consumers - 1)
        if (consumers === 0) disconnectNow()
    }

    function setUri(uri) {
        const clean = String(uri || "").trim() || "ws://localhost:6123"
        if (clean === serverUri) return
        serverUri = clean
        if (activeWanted) reconnectLater(120)
    }

    function disconnectNow() {
        retryTimer.stop()
        deadline.stop()
        refreshDebounce.stop()
        subscribed = false
        if (socket.active) socket.active = false
        online = false
        Shell.reportExternalWm("motionwm-svc", false)
    }

    function reconnectLater(delayMs) {
        retryTimer.stop()
        deadline.stop()
        refreshDebounce.stop()
        subscribed = false
        if (socket.active) socket.active = false
        if (!activeWanted) return
        retryTimer.interval = Math.max(100, delayMs || retryDelayMs)
        retryTimer.restart()
    }

    function connectNow() {
        if (!activeWanted) return
        retryDelayMs = 4000
        if (socket.status === WebSocket.Open) {
            refresh()
            return
        }
        if (socket.status === WebSocket.Connecting) return
        if (socket.active) {
            reconnectLater(150)
        } else {
            retryTimer.stop()
            socket.active = true
        }
    }

    function refresh() {
        if (socket.status !== WebSocket.Open) {
            connectNow()
            return
        }
        if (!subscribed) {
            socket.sendTextMessage("sub -e workspace_updated workspace_activated workspace_deactivated focus_changed tiling_direction_changed window_managed window_unmanaged")
            subscribed = true
        }
        socket.sendTextMessage("query monitors")
        socket.sendTextMessage("query workspaces")
        socket.sendTextMessage("query paused")
        socket.sendTextMessage("query tiling-direction")
        socket.sendTextMessage("query focused")
    }

    function command(cmd) {
        const text = String(cmd || "").trim()
        if (!text || socket.status !== WebSocket.Open) return
        issue = ""
        deadline.restart()
        socket.sendTextMessage("command " + text)
    }

    function updateLayout(workspaces) {
        const list = Array.isArray(workspaces) ? workspaces : []
        const displayed = list.filter(w => !!(w.isDisplayed ?? w.is_displayed ?? w.displayed))
        const ws = list.find(w => !!(w.hasFocus ?? w.has_focus ?? w.focused))
            ?? (displayed.length === 1 ? displayed[0] : null)
        layoutKey = String(ws?.layout ?? "")
        workspaceName = String(ws?.displayName ?? ws?.display_name ?? ws?.name ?? "")
    }

    function receive(raw) {
        let reply
        try { reply = JSON.parse(raw) } catch (_) { return }
        if (!reply || typeof reply !== "object") return
        if (reply.messageType === "event_subscription") {
            if (!refreshDebounce.running) refreshDebounce.start()
            return
        }
        const request = String(reply.clientMessage ?? reply.client_message ?? "")
        const data = reply.data ?? {}
        if (/^(command|c) /.test(request)) {
            deadline.stop()
            if (reply.success === false) issue = String(reply.error || "Command rejected.")
            else if (!refreshDebounce.running) refreshDebounce.start()
            return
        }
        if (reply.success === false) return
        switch (request) {
        case "query app-metadata":
            version = String(data.version ?? "")
            break
        case "query monitors": {
            const mons = Array.isArray(data.monitors) ? data.monitors : (Array.isArray(data) ? data : [])
            rawMonitors = mons
            break
        }
        case "query workspaces": {
            const ws = Array.isArray(data.workspaces) ? data.workspaces : (Array.isArray(data) ? data : [])
            rawWorkspaces = ws
            updateLayout(ws)
            break
        }
        case "query paused":
            paused = typeof data === "boolean" ? data : !!(data.paused ?? data.isPaused)
            break
        case "query tiling-direction":
            direction = String(data.tilingDirection ?? data.tiling_direction ?? (typeof data === "string" ? data : "horizontal"))
            break
        case "query focused": {
            const focused = data.focused ?? data
            focusedTitle = String(focused?.title ?? "")
            focusedProcess = String(focused?.processName ?? focused?.process_name ?? "")
            focusedState = String(focused?.state?.type ?? (typeof focused?.state === "string" ? focused.state : ""))
            break
        }
        }
    }

    readonly property Timer retryTimer: Timer {
        id: retryTimer
        interval: 4000
        repeat: false
        onTriggered: {
            if (svc.activeWanted && !socket.active) {
                socket.active = true
            }
        }
    }

    readonly property Timer refreshDebounce: Timer {
        id: refreshDebounce
        interval: 65
        repeat: false
        onTriggered: {
            if (socket.status === WebSocket.Open) {
                socket.sendTextMessage("query monitors")
                socket.sendTextMessage("query workspaces")
                socket.sendTextMessage("query tiling-direction")
                socket.sendTextMessage("query focused")
            }
        }
    }

    readonly property Timer deadline: Timer {
        id: deadline
        interval: 3500
        repeat: false
        onTriggered: {
            svc.issue = "No reply from MotionWM."
            svc.reconnectLater(2000)
        }
    }

    readonly property WebSocket socket: WebSocket {
        id: socket
        objectName: "motionwm-shared-socket"
        url: svc.serverUri
        active: false

        onTextMessageReceived: message => svc.receive(message)
        onStatusChanged: status => {
            if (status === WebSocket.Open) {
                retryTimer.stop()
                svc.retryDelayMs = 4000
                svc.online = true
                svc.issue = ""
                Shell.reportExternalWm("motionwm-svc", true)
                socket.sendTextMessage("query app-metadata")
                svc.refresh()
            } else if (status === WebSocket.Closed || status === WebSocket.Error) {
                deadline.stop()
                refreshDebounce.stop()
                svc.subscribed = false
                svc.online = false
                Shell.reportExternalWm("motionwm-svc", false)
                if (status === WebSocket.Error) {
                    svc.issue = /401|403/.test(socket.errorString)
                        ? "Access denied. Check the trusted YASB path in MotionWM and restart MotionWM."
                        : socket.errorString
                }
                svc.version = ""
                svc.paused = false
                svc.layoutKey = ""
                svc.workspaceName = ""
                svc.focusedTitle = ""
                svc.focusedProcess = ""
                svc.focusedState = ""
                // Deactivate cleanly BEFORE scheduling retry so Qt never attempts a write() on a closed socket
                if (socket.active) socket.active = false
                if (svc.activeWanted) {
                    const nextDelay = svc.retryDelayMs
                    svc.retryDelayMs = Math.min(15000, Math.round(svc.retryDelayMs * 1.5))
                    retryTimer.interval = nextDelay
                    retryTimer.restart()
                }
            }
        }
    }
}
