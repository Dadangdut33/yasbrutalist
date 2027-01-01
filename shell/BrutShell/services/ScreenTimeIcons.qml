pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import "../ProcessData.js" as ProcessData

// Shared by Screen Time views. Only request visible lists, never poll foreground apps.
QtObject {
    id: icons
    objectName: "screen-time-icons"
    readonly property string script: decodeURIComponent(Qt.resolvedUrl("../scripts/screen_time_icons.ps1").toString().replace("file:///", ""))
    property var cache: ({})
    property var pending: []
    property var batch: []

    function request(rows) {
        for (const row of rows) {
            const path = row.path
            if (!path || cache[path] !== undefined || pending.includes(path) || batch.includes(path)) continue
            pending.push(path)
        }
        if (pending.length && !batch.length) Qt.callLater(startBatch)
    }

    function startBatch() {
        if (batch.length || !pending.length || worker.running) return
        // Keep the UTF-8 argument below the Windows command line limit.
        let bytes = 0
        const next = []
        while (pending.length && next.length < 15) {
            const size = JSON.stringify(pending[0]).length * 3 + 1
            if (bytes + size > 18000 && next.length) break
            const path = pending.shift()
            if (size > 18000) continue
            next.push(path)
            bytes += size
        }
        if (!next.length) return
        batch = next
        worker.command = ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                          "-File", script, "-PathsBase64", ProcessData.toBase64Utf8(JSON.stringify(next))]
        worker.run()
    }

    function finish(result) {
        const next = Object.assign({}, cache)
        batch.forEach((path, index) => { next[path] = result?.icons?.[index] || "" })
        const keys = Object.keys(next)
        for (let i = 0; i < keys.length - 128; ++i) delete next[keys[i]]
        cache = next
        batch = []
        if (pending.length) Qt.callLater(startBatch)
    }

    function clear() {
        pending = []
        batch = []
        cache = ({})
    }

    readonly property Process worker: Process {
        format: "json"
        timeout: 8000
        onFinished: icons.finish(data)
        onFailed: icons.finish(null)
    }
}
