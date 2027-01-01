pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import "../BrutSkin"
import "Model.js" as Model

// Shared GitHub service powering the GitHub bar widget, GitHub desktop widget, and Settings -> GitHub.
// Works zero-auth with any public username; upgrades automatically with a local PAT or `gh` CLI auth.
// Tokens are stored strictly in Shell.shellData (github_token.txt), never in config.yaml.
QtObject {
    id: service

    readonly property string script: decodeURIComponent(Qt.resolvedUrl("github_fetch.ps1").toString().replace("file:///", ""))
    readonly property string cachePath: Shell.shellData.file("github-cache.json")
    readonly property string tokenPath: Shell.shellData.file("github_token.txt")
    readonly property var config: Model.githubSettings(Shell.state)
    readonly property string username: config.username

    property bool loading: fetchProc.running
    property real fetchedAt: 0
    property string error: ""
    property bool authenticated: false
    property string authSource: "public"
    property bool hasTokenFile: false
    property bool ghInstalled: false
    property bool ghAuthenticated: false

    property var profile: ({ login: "", name: "", avatarUrl: "", bio: "", followers: 0, publicRepos: 0, totalStars: 0, url: "" })
    property int totalYear: 0
    property int todayCount: 0
    property int weekCount: 0
    property int currentStreak: 0
    property int longestStreak: 0
    property var days: []
    property var recent7: []
    property var repos: []
    property var activity: []
    property var notifications: []
    property int unreadCount: 0
    property var pullRequests: []

    function toList(val) {
        if (!val) return []
        if (Array.isArray(val)) return val
        if (typeof val.length === "number") return Array.from(val)
        return []
    }

    Component.onCompleted: {
        checkLocalTokenFile()
        loadDiskCache()
        if (username) warmTimer.start()
    }

    onUsernameChanged: {
        if (!username) {
            error = ""
            return
        }
        if (!loadDiskCache()) refresh(true)
        else refresh(false)
    }

    readonly property Timer warmTimer: Timer {
        interval: 3800
        repeat: false
        onTriggered: {
            if (!Shell.shuttingDown && service.username && !service.loading)
                service.refresh(false)
        }
    }

    readonly property Timer pollTimer: Timer {
        interval: Math.max(300000, (service.config.refreshMinutes || 15) * 60000)
        repeat: true
        running: !!service.username && !Shell.shuttingDown
        onTriggered: service.refresh(false)
    }

    function checkLocalTokenFile() {
        try {
            const raw = FileStore.read(tokenPath)
            hasTokenFile = !!(raw && raw.trim().length > 0)
        } catch (_) {
            hasTokenFile = false
        }
    }

    function saveToken(tok) {
        const clean = String(tok || "").trim()
        try {
            FileStore.write(tokenPath, clean)
            hasTokenFile = clean.length > 0
            if (username) refresh(true)
            return true
        } catch (_) {
            return false
        }
    }

    function clearToken() {
        return saveToken("")
    }

    function probeAuth() {
        if (Shell.shuttingDown || authProc.running) return
        authProc.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", script, "-Action", "checkAuth",
            "-TokenFile", tokenPath.replace(/\//g, "\\")
        ]
        if (typeof authProc.run === "function") authProc.run()
        else if (typeof authProc.start === "function") authProc.start()
    }

    function loadDiskCache() {
        if (!cachePath || !username) return false
        try {
            const raw = FileStore.read(cachePath)
            if (!raw || raw.trim() === "") return false
            const parsed = JSON.parse(raw)
            if (!parsed || !parsed.ok) return false
            if (String(parsed.username || "").toLowerCase() !== username.toLowerCase()) return false
            applySnapshot(parsed)
            return true
        } catch (_) {
            return false
        }
    }

    function refresh(force, customUser) {
        if (Shell.shuttingDown) return
        const target = String(customUser || username || "").trim().replace(/^@+/, "")
        if (!target) {
            error = "Set a GitHub username in Settings → GitHub."
            return
        }
        const now = Date.now()
        const ttl = Math.max(120000, (config.refreshMinutes || 15) * 60000)
        if (!force && fetchedAt > 0 && (now - fetchedAt) < ttl && days.length > 0
                && String(profile.login || "").toLowerCase() === target.toLowerCase()) {
            return
        }
        if (fetchProc.running) return
        error = ""
        const args = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", script, "-Action", "fetch",
            "-Username", target,
            "-TokenFile", tokenPath.replace(/\//g, "\\"),
            "-CachePath", cachePath.replace(/\//g, "\\")
        ]
        if (config.useGhCli) args.push("-UseGhCli")
        if (force) args.push("-Force")
        fetchProc.command = args
        if (typeof fetchProc.run === "function") fetchProc.run()
        else if (typeof fetchProc.start === "function") fetchProc.start()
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
            error = obj?.error || "Could not fetch GitHub data."
            return
        }
        profile = obj.profile || profile
        authenticated = !!obj.authenticated
        authSource = String(obj.authSource || "public")
        totalYear = Number(obj.totalYear) || 0
        todayCount = Number(obj.todayCount) || 0
        weekCount = Number(obj.weekCount) || 0
        currentStreak = Number(obj.currentStreak) || 0
        longestStreak = Number(obj.longestStreak) || 0
        days = toList(obj.days)
        recent7 = toList(obj.recent7)
        repos = toList(obj.repos)
        activity = toList(obj.activity)
        notifications = toList(obj.notifications)
        unreadCount = Number(obj.unreadCount) || notifications.length
        pullRequests = toList(obj.pullRequests)
        fetchedAt = Number(obj.fetchedAt) || Date.now()
        error = ""
    }

    function levelColor(level, kit) {
        const lv = Number(level) || 0
        if (lv <= 0) return kit.inset
        if (lv === 1) return Qt.alpha(kit.green, Skin.isDark ? 0.42 : 0.36)
        if (lv === 2) return Qt.alpha(kit.green, Skin.isDark ? 0.72 : 0.68)
        if (lv === 3) return kit.green
        return kit.yellow
    }

    function relativeAgo(isoOrMs) {
        let ms = 0
        if (typeof isoOrMs === "number") ms = isoOrMs
        else if (typeof isoOrMs === "string" && isoOrMs) ms = Date.parse(isoOrMs)
        if (!ms || isNaN(ms)) return ""
        const diff = Math.max(0, Date.now() - ms)
        const min = Math.floor(diff / 60000)
        if (min < 1) return "Just now"
        if (min < 60) return min + "m ago"
        const hr = Math.floor(min / 60)
        if (hr < 24) return hr + "h ago"
        return Math.floor(hr / 24) + "d ago"
    }

    readonly property Process fetchProc: Process {
        id: fetchProc
        format: "json"
        timeout: 25000
        onFinished: service.applySnapshot(data)
        onFailed: err => { service.error = err || "GitHub fetch failed." }
    }

    readonly property Process authProc: Process {
        id: authProc
        format: "json"
        timeout: 6000
        onFinished: {
            if (data && data.ok) {
                service.hasTokenFile = !!data.hasTokenFile
                service.ghInstalled = !!data.ghInstalled
                service.ghAuthenticated = !!data.ghAuthenticated
            }
        }
    }
}
