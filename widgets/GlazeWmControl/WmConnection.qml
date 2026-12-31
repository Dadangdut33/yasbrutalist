pragma ComponentBehavior: Bound
import QtQuick
import QtWebSockets

// Keep the client inside YASB. MotionWM authorizes the connecting executable.
WebSocket {
    id: socket
    property string version: ""
    property bool paused: false
    property string direction: ""
    property string focusedTitle: ""
    property string focusedProcess: ""
    property string focusedState: ""
    property string issue: ""
    readonly property bool online: status === WebSocket.Open
    readonly property bool running: deadline.running
    readonly property Timer retry: Timer {
        interval: 5000
        onTriggered: socket.connectNow()
    }
    readonly property Timer deadline: Timer {
        interval: 3500
        onTriggered: {
            socket.issue = "No reply from the window manager."
            socket.active = false
            socket.retry.restart()
        }
    }

    function connectNow() {
        retry.stop()
        if (status !== WebSocket.Open) {
            active = false
            active = true
        }
    }
    function refresh() {
        if (status !== WebSocket.Open) { connectNow(); return }
        sendTextMessage("query paused")
        sendTextMessage("query tiling-direction")
        sendTextMessage("query focused")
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
    onTextMessageReceived: message => receive(message)
    onStatusChanged: {
        if (socket.status === WebSocket.Open) {
            retry.stop()
            issue = ""
            sendTextMessage("query app-metadata")
            refresh()
        } else if (socket.status === WebSocket.Error || socket.status === WebSocket.Closed) {
            deadline.stop()
            if (socket.status === WebSocket.Error)
                issue = /401|403/.test(errorString) ? "Access denied. Check the trusted YASB path in MotionWM and restart MotionWM." : errorString
            version = ""; direction = ""; paused = false
            focusedTitle = ""; focusedProcess = ""; focusedState = ""
            retry.restart()
        }
    }
}
