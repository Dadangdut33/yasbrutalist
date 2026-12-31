pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import "Model.js" as Model

// Shared folder-indexed recent files service used by the FileShelf bar widget,
// Dashboard Files tab, and Shell Settings -> File shelf.
QtObject {
    id: service

    readonly property string script: decodeURIComponent(Qt.resolvedUrl("fileshelf_scan.ps1").toString().replace("file:///", ""))
    readonly property var config: Model.fileShelfSettings(Shell.state)
    readonly property string configSig: JSON.stringify(config)
    property var categories: []
    property var items: []
    property bool scanning: scanner.running
    property real lastScan: 0
    property string error: ""
    property bool queued: false

    onConfigSigChanged: if (lastScan > 0) refresh(true)

    function toBase64Utf8(str) {
        try { return Qt.btoa(unescape(encodeURIComponent(str))) }
        catch (_) { return Qt.btoa(str) }
    }

    function refresh(force) {
        if (Shell.shuttingDown) return
        const now = Date.now()
        if (!force && lastScan > 0 && (now - lastScan) < 12000 && items.length > 0) return
        if (scanner.running) { queued = true; return }
        queued = false
        error = ""
        const payload = toBase64Utf8(JSON.stringify(config))
        scanner.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", script, "-ConfigBase64", payload
        ]
        if (typeof scanner.run === "function") scanner.run()
        else if (typeof scanner.start === "function") scanner.start()
    }

    function applySnapshot(snapshot) {
        if (!snapshot || !snapshot.ok) {
            error = snapshot?.error || "Could not scan configured folders."
            return
        }
        categories = Array.isArray(snapshot.categories) ? snapshot.categories : []
        items = Array.isArray(snapshot.items) ? snapshot.items : []
        lastScan = Number(snapshot.scannedAt) || Date.now()
        error = ""
    }

    function openFile(filePath) {
        if (!filePath) return
        Qt.openUrlExternally(Model.photoUrl(filePath))
    }

    function openFolder(dirPath) {
        if (!dirPath) return
        Qt.openUrlExternally(Model.photoUrl(dirPath))
    }

    function revealInExplorer(filePath) {
        if (!filePath) return
        const winPath = String(filePath).replace(/\//g, "\\")
        explorerRunner.command = ["explorer.exe", "/select," + winPath]
        if (typeof explorerRunner.run === "function") explorerRunner.run()
        else if (typeof explorerRunner.start === "function") explorerRunner.start()
    }

    function formatSize(bytes) {
        let n = Math.max(0, Number(bytes) || 0)
        const units = ["B", "KB", "MB", "GB", "TB"]
        let u = 0
        while (n >= 1024 && u < units.length - 1) { n /= 1024; ++u }
        return (u === 0 ? Math.round(n) : n < 10 ? n.toFixed(1) : Math.round(n)) + " " + units[u]
    }

    function relativeTime(mtimeMs) {
        const ms = Number(mtimeMs) || 0
        if (!ms) return ""
        const diff = Math.max(0, Date.now() - ms)
        const min = Math.floor(diff / 60000)
        if (min < 1) return "Just now"
        if (min < 60) return min + "m ago"
        const hr = Math.floor(min / 60)
        if (hr < 24) return hr + "h ago"
        const days = Math.floor(hr / 24)
        if (days === 1) return "Yesterday"
        if (days < 7) return days + "d ago"
        return Qt.formatDateTime(new Date(ms), "d MMM")
    }

    function grouped(list) {
        const map = new Map()
        for (const item of (list ?? [])) {
            const tag = item.tag || ""
            const key = item.categoryId + "::" + (tag || "__root__")
            let bucket = map.get(key)
            if (!bucket) {
                bucket = {
                    key: key,
                    tag: tag || "Root",
                    isRoot: !tag,
                    categoryId: item.categoryId,
                    categoryName: item.categoryName,
                    categoryTone: item.categoryTone || "sky",
                    latest: item.mtime || 0,
                    items: []
                }
                map.set(key, bucket)
            }
            bucket.items.push(item)
            if ((item.mtime || 0) > bucket.latest) bucket.latest = item.mtime || 0
        }
        const out = Array.from(map.values())
        out.sort((a, b) => b.latest - a.latest)
        return out
    }

    readonly property Process scanner: Process {
        id: scanner
        format: "json"
        timeout: 15000
        onFinished: {
            service.applySnapshot(data)
            if (service.queued) {
                service.queued = false
                Qt.callLater(() => service.refresh(true))
            }
        }
        onFailed: {
            service.error = "Folder scan timed out or failed."
            service.queued = false
        }
    }

    readonly property Process explorerRunner: Process {
        id: explorerRunner
        timeout: 5000
    }
}
