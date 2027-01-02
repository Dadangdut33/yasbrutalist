pragma ComponentBehavior: Bound

import QtQuick
import ".."
import Yasb
import "../Model.js" as Model
import "../ProcessData.js" as ProcessData

// Shared folder-indexed recent files service used by the FileShelf bar widget,
// Dashboard Files tab, and Shell Settings -> File shelf.
// Persists a directory-mtime validated cache in Shell.shellData for instant hydration.
QtObject {
    id: service

    readonly property string script: decodeURIComponent(Qt.resolvedUrl("../scripts/fileshelf_scan.ps1").toString().replace("file:///", ""))
    readonly property string cachePath: Shell.shellData.file("fileshelf-cache.json")
    readonly property string metaPath: cachePath ? (cachePath + ".meta") : ""
    readonly property string displayCachePath: String(FileStore.resolve(cachePath) || cachePath || "").replace(/^file:\/\/\//, "").replace(/\//g, "\\")
    readonly property var config: Model.fileShelfSettings(Shell.state)
    readonly property string configSig: JSON.stringify(config)
    // Keep view choices outside the scan cache so clearing thumbnails never resets them.
    readonly property string viewsPath: Shell.shellData.file("fileshelf-views.json")
    property var viewChoices: ({})

    function loadViews() {
        try {
            const saved = JSON.parse(FileStore.read(viewsPath) || "{}")
            viewChoices = saved && typeof saved === "object" && !Array.isArray(saved) ? saved : {}
        } catch (_) {
            viewChoices = {}
        }
    }
    function preferredView(category) {
        return config.categories.find(c => c.id === category)?.options?.defaultView ?? config.defaultView
    }
    function viewFor(scope, category) {
        const entry = viewChoices[JSON.stringify([scope, category])]
        const fallback = preferredView(category)
        return entry?.fallback === fallback && ["recent", "gallery", "grouped"].includes(entry.mode)
            ? entry.mode : fallback
    }
    function rememberView(scope, category, mode) {
        const key = JSON.stringify([scope, category])
        const next = Object.assign({}, viewChoices)
        if (mode === preferredView(category)) delete next[key]
        else next[key] = {mode, fallback: preferredView(category)}
        viewChoices = next
        if (viewsPath) FileStore.write(viewsPath, JSON.stringify(next))
    }

    property var categories: []
    property var items: []
    property bool scanning: scanner.running
    property bool fromCache: false
    property int scanMs: 0
    property real lastScan: 0
    property int cacheSizeBytes: 0
    readonly property string cacheSizeLabel: formatSize(cacheSizeBytes)
    property string error: ""
    property bool queued: false
    property bool queuedForce: false

    Component.onCompleted: {
        loadViews()
        loadDiskCache()
        warmTimer.start()
    }

    readonly property Timer warmTimer: Timer {
        id: warmTimer
        interval: 2600
        repeat: false
        onTriggered: {
            if (!Shell.shuttingDown && service.items.length === 0 && !service.scanning)
                service.refresh(false)
        }
    }

    onConfigSigChanged: {
        if (!loadDiskCache() && (scanning || lastScan > 0 || items.length > 0))
            refresh(true)
        else if (lastScan > 0)
            refresh(false)
    }

    function _utf8Bytes(str) {
        const s = String(str || "")
        let bytes = 0
        for (let i = 0; i < s.length; ++i) {
            const c = s.charCodeAt(i)
            if (c < 0x80) bytes += 1
            else if (c < 0x800) bytes += 2
            else if (c >= 0xd800 && c <= 0xdbff && i + 1 < s.length) {
                bytes += 4
                i += 1
            } else bytes += 3
        }
        return bytes
    }

    function measureDiskCache() {
        if (!cachePath) { cacheSizeBytes = 0; return }
        let total = 0
        try {
            const raw = FileStore.read(cachePath)
            if (raw) total += _utf8Bytes(raw)
        } catch (_) {}
        try {
            if (metaPath) {
                const mRaw = FileStore.read(metaPath)
                if (mRaw) total += _utf8Bytes(mRaw)
            }
        } catch (_) {}
        cacheSizeBytes = total
    }

    function loadDiskCache() {
        measureDiskCache()
        if (!cachePath) return false
        try {
            const raw = FileStore.read(cachePath)
            if (!raw || raw.trim() === "") return false
            const parsed = JSON.parse(raw)
            if (!parsed || !parsed.ok || parsed.configSig !== configSig) return false
            applySnapshot(Object.assign({}, parsed, { cached: true, scanMs: 0 }))
            return true
        } catch (_) {
            return false
        }
    }

    function clearCache() {
        if (scanner.running) {
            try { scanner.kill() } catch (_) {}
        }
        queued = false
        queuedForce = false
        categories = []
        items = []
        fromCache = false
        scanMs = 0
        lastScan = 0
        cacheSizeBytes = 0
        error = ""
        if (cachePath) {
            try { FileStore.write(cachePath, "") } catch (_) {}
            try { if (metaPath) FileStore.write(metaPath, "") } catch (_) {}
            if (!Shell.shuttingDown && !cleaner.running) {
                cleaner.command = [
                    "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                    "-File", script, "-ClearCache", "-CachePath", cachePath.replace(/\//g, "\\")
                ]
                if (typeof cleaner.run === "function") cleaner.run()
                else if (typeof cleaner.start === "function") cleaner.start()
            }
        }
    }

    function refresh(force) {
        if (Shell.shuttingDown) return
        const now = Date.now()
        // Serve hot in-memory cache for 60 seconds unless force rescan requested
        if (!force && lastScan > 0 && (now - lastScan) < 60000 && items.length > 0) return
        if (scanner.running) {
            queued = true
            queuedForce = queuedForce || !!force
            return
        }
        queued = false
        queuedForce = false
        error = ""
        const payload = ProcessData.toBase64Utf8(configSig)
        const args = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", script, "-ConfigBase64", payload
        ]
        if (cachePath) {
            args.push("-CachePath", cachePath.replace(/\//g, "\\"))
            if (!force && items.length > 0) args.push("-HaveCached")
        }
        if (force) {
            args.push("-Force")
        }
        scanner.command = args
        if (typeof scanner.run === "function") scanner.run()
        else if (typeof scanner.start === "function") scanner.start()
    }

    function applySnapshot(snapshot) {
        let obj = snapshot
        if (typeof obj === "string") {
            const lines = obj.split(/\r?\n/).filter(l => l.trim().startsWith("{"))
            if (lines.length) {
                try { obj = JSON.parse(lines[lines.length - 1]) } catch (_) { obj = null }
            }
        }
        if (!obj || !obj.ok) {
            error = obj?.error || "Could not scan configured folders."
            return
        }
        if (obj.unchanged && items.length > 0) {
            fromCache = true
            scanMs = Number(obj.scanMs) || 0
            lastScan = Date.now()
            if (typeof obj.cacheBytes === "number" && obj.cacheBytes >= 0) cacheSizeBytes = obj.cacheBytes
            else measureDiskCache()
            error = ""
            return
        }
        const rawCats = ProcessData.toList(obj.categories)
        const normalizedCats = []
        for (let i = 0; i < rawCats.length; ++i) {
            const c = rawCats[i]
            if (!c) continue
            normalizedCats.push({
                id: String(c.id ?? ""),
                name: String(c.name ?? ""),
                path: String(c.path ?? ""),
                icon: String(c.icon ?? "\ue8b7"),
                tone: String(c.tone ?? "sky"),
                exists: !!c.exists,
                count: Number(c.count) || 0,
                tags: ProcessData.toList(c.tags)
            })
        }
        categories = normalizedCats
        items = ProcessData.toList(obj.items)
        fromCache = !!obj.cached
        scanMs = Number(obj.scanMs) || 0
        lastScan = Number(obj.scannedAt) || Date.now()
        if (typeof obj.cacheBytes === "number" && obj.cacheBytes >= 0) cacheSizeBytes = obj.cacheBytes
        else measureDiskCache()
        error = ""
    }

    function openFile(filePath) {
        if (!filePath) return
        Shell.openLocalPath(filePath)
    }

    function openFolder(dirPath) {
        if (!dirPath) return
        Shell.openLocalPath(dirPath)
    }

    function revealInExplorer(filePath) {
        if (!filePath) return
        Shell.revealLocalPath(filePath)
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
        for (const item of ProcessData.toList(list)) {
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

    readonly property Process cleaner: Process {
        id: cleaner
        format: "json"
        timeout: 10000
        onFinished: service.cacheSizeBytes = 0
    }

    readonly property Process scanner: Process {
        id: scanner
        format: "json"
        timeout: service.config.categories.some(c => {
            const limits = c.options ?? service.config
            return !limits.maxDepth || !limits.maxPerCategory
        }) ? 300000 : 30000
        onFinished: {
            const payload = (data && typeof data === "object" && data.ok !== undefined) ? data : output
            service.applySnapshot(payload)
            if (service.queued) {
                const f = service.queuedForce
                service.queued = false
                service.queuedForce = false
                Qt.callLater(() => service.refresh(f))
            }
        }
        onFailed: {
            service.error = "Folder scan timed out or failed."
            service.queued = false
            service.queuedForce = false
        }
    }
}
