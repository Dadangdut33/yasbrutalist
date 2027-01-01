pragma ComponentBehavior: Bound
import QtQuick
import QtWebSockets

// Keep the client inside YASB. MotionWM authorizes the connecting executable.
WebSocket {
    id: socket
    property string version: ""
    property bool assumeMotion: false
    readonly property bool isMotion: version ? /^motionwm[- ]/i.test(version) : assumeMotion
    property string layoutKey: ""
    property string workspaceName: ""
    property bool subscribed: false
    // One workspace change can also emit focus and split-direction events.
    readonly property Timer workspaceRefresh: Timer {
        interval: 65
        onTriggered: if (socket.online && socket.isMotion) socket.sendTextMessage("query workspaces")
    }
    property bool paused: false
    property string direction: ""
    property string focusedTitle: ""
    property string focusedProcess: ""
    property string focusedState: ""
    property string issue: ""
    readonly property bool online: status === WebSocket.Open
    readonly property bool running: deadline.running
    property int retryDelayMs: 5000
    readonly property Timer retry: Timer {
        interval: 5000
        onTriggered: if (!socket.active) socket.active = true
    }
    readonly property Timer deadline: Timer {
        interval: 3500
        onTriggered: {
            socket.issue = "No reply from the window manager."
            if (socket.active) socket.active = false
            socket.retry.interval = 2500
            socket.retry.restart()
        }
    }

    function connectNow() {
        retry.stop()
        if (status === WebSocket.Open || status === WebSocket.Connecting) return
        if (active) {
            active = false
            retry.interval = 150
            retry.restart()
        } else {
            active = true
        }
    }
    function refresh() {
        if (status !== WebSocket.Open) { connectNow(); return }
        sendTextMessage("query paused")
        sendTextMessage("query tiling-direction")
        sendTextMessage("query focused")
        if (isMotion) refreshLayout()
    }
    function refreshLayout() {
        if (!subscribed) {
            sendTextMessage("sub -e workspace_updated workspace_activated focus_changed tiling_direction_changed")
            subscribed = true
        }
        workspaceRefresh.stop()
        sendTextMessage("query workspaces")
    }
    function clearLayout() {
        workspaceRefresh.stop()
        subscribed = false
        layoutKey = ""
        workspaceName = ""
    }
    function updateLayout(workspaces) {
        // Commands target the focused workspace, which can be on another monitor.
        const displayed = workspaces.filter(w => w.isDisplayed)
        const ws = workspaces.find(w => w.hasFocus) ?? (displayed.length === 1 ? displayed[0] : null)
        layoutKey = String(ws?.layout ?? "")
        workspaceName = String(ws?.displayName || ws?.name || "")
    }
    function command(cmd) {
        if (status !== WebSocket.Open || running) return
        issue = ""
        deadline.restart()
        sendTextMessage("command " + cmd)
    }
    function receive(raw) {
        let reply
        try { reply = JSON.parse(raw) } catch (_) { return }
        if (!reply || typeof reply !== "object") return
        const request = String(reply.clientMessage ?? reply.client_message ?? "")
        const data = reply.data ?? {}
        if (reply.messageType === "event_subscription") {
            if (isMotion && !workspaceRefresh.running) workspaceRefresh.start()
            return
        }
        if (/^(command|c) /.test(request)) {
            deadline.stop()
            if (reply.success === false) issue = String(reply.error || "Command rejected.")
            else refresh()
            return
        }
        if (reply.success === false) return // compatible servers may omit optional queries
        switch (request) {
        case "query app-metadata":
            version = String(data.version ?? "")
            if (isMotion && !subscribed) refreshLayout()
            else if (!isMotion) clearLayout()
            break
        case "query workspaces":
            if (isMotion) updateLayout(data.workspaces ?? [])
            break
        case "query paused":
            paused = typeof data === "boolean" ? data : !!(data.paused ?? data.isPaused)
            break
        case "query tiling-direction":
            direction = String(data.tilingDirection ?? data.tiling_direction ?? (typeof data === "string" ? data : ""))
            break
        case "query focused":
            const focused = data.focused ?? data
            focusedTitle = String(focused.title ?? "")
            focusedProcess = String(focused.processName ?? focused.process_name ?? "")
            focusedState = String(focused.state?.type ?? (typeof focused.state === "string" ? focused.state : ""))
            break
        }
    }
    Component.onCompleted: connectNow()
    Component.onDestruction: {
        retry.stop()
        deadline.stop()
        workspaceRefresh.stop()
        active = false
    }
    onTextMessageReceived: message => receive(message)
    onStatusChanged: status => {
        if (status === WebSocket.Open) {
            retry.stop()
            retryDelayMs = 5000
            issue = ""
            sendTextMessage("query app-metadata")
            refresh()
        } else if (status === WebSocket.Error || status === WebSocket.Closed) {
            deadline.stop()
            if (status === WebSocket.Error)
                issue = /401|403/.test(errorString) ? "Access denied. Check the trusted YASB path in MotionWM and restart MotionWM." : errorString
            clearLayout()
            version = ""; direction = ""; paused = false
            focusedTitle = ""; focusedProcess = ""; focusedState = ""
            if (socket.active) socket.active = false
            retry.interval = retryDelayMs
            retryDelayMs = Math.min(15000, Math.round(retryDelayMs * 1.5))
            retry.restart()
        }
    }
}
