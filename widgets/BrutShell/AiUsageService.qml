pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import "Model.js" as Model

// Centralized local AI usage service (Codex, Claude Code, Antigravity).
// Shared across all bars, Dashboard AI Usage tab, and Shell Settings.
// Reads strictly local session/usage files — zero data ever leaves this PC.
QtObject {
    id: service

    readonly property string script: decodeURIComponent(Qt.resolvedUrl("ai_usage.ps1").toString().replace("file:///", ""))
    readonly property string cachePath: Shell.shellData.file("ai-usage-cache.json")
    readonly property var config: Model.aiUsageSettings(Shell.state)
    readonly property bool enabled: config.enabled !== false

    property bool scanning: proc.running
    property real checkedAt: 0
    property int scanMs: 0
    property string error: ""
    property var codex: ({
        id: "codex", name: "Codex", installed: false, status: "not_installed",
        planType: "", primaryUsedPct: -1, primaryWindowMin: 300, primaryResetsAt: 0,
        secondaryUsedPct: -1, secondaryWindowMin: 10080, secondaryResetsAt: 0,
        contextWindow: 0, tokensToday: 0, inputToday: 0, outputToday: 0, cachedToday: 0,
        tokens7d: 0, input7d: 0, output7d: 0, cached7d: 0,
        sessionsToday: 0, sessions7d: 0, sessionsTotal: 0, lastActiveMs: 0, recentSessions: [], sourcePath: ""
    })
    property var claude: ({
        id: "claude", name: "Claude", installed: false, status: "not_installed",
        model: "", tokensToday: 0, inputToday: 0, outputToday: 0, cachedToday: 0,
        tokens7d: 0, input7d: 0, output7d: 0, cached7d: 0, messagesToday: 0, messages7d: 0, sessionsToday: 0, sessions7d: 0,
        sessionsTotal: 0, lastActiveMs: 0, recentSessions: [], sourcePath: ""
    })
    property var antigravity: ({
        id: "antigravity", name: "Antigravity", installed: false, status: "not_installed",
        turnsToday: 0, turns7d: 0, toolCallsToday: 0, toolCalls7d: 0,
        conversationsToday: 0, conversations7d: 0, conversationsTotal: 0, lastActiveMs: 0, recentChats: [], sourcePath: ""
    })
    property var totals: ({
        tokensToday: 0, tokens7d: 0, sessionsToday: 0, sessions7d: 0, turnsToday: 0, turns7d: 0
    })

    // Live clock tick (every 30s) so reset countdowns and window expirations stay accurate without rescanning disk.
    property real nowSec: Math.floor(Date.now() / 1000)
    readonly property Timer clockTick: Timer {
        interval: 30000
        repeat: true
        running: service.enabled && !Shell.shuttingDown
        onTriggered: service.nowSec = Math.floor(Date.now() / 1000)
    }

    readonly property bool codexPrimaryReset: codex.primaryResetsAt > 0 && nowSec >= codex.primaryResetsAt
    readonly property bool codexSecondaryReset: codex.secondaryResetsAt > 0 && nowSec >= codex.secondaryResetsAt
    readonly property real codexPrimaryPct: codex.primaryUsedPct < 0 ? -1 : (codexPrimaryReset ? 0 : codex.primaryUsedPct)
    readonly property real codexSecondaryPct: codex.secondaryUsedPct < 0 ? -1 : (codexSecondaryReset ? 0 : codex.secondaryUsedPct)

    Component.onCompleted: {
        loadDiskCache()
        warmTimer.start()
    }

    readonly property Timer warmTimer: Timer {
        interval: 3200
        repeat: false
        onTriggered: {
            if (!Shell.shuttingDown && service.enabled && !service.scanning)
                service.refresh(false)
        }
    }

    readonly property Timer pollTimer: Timer {
        interval: Math.max(60000, (service.config.refreshMinutes || 5) * 60000)
        repeat: true
        running: service.enabled && !Shell.shuttingDown
        onTriggered: service.refresh(false)
    }

    function loadDiskCache() {
        if (!cachePath) return false
        try {
            const raw = FileStore.read(cachePath)
            if (!raw || raw.trim() === "") return false
            const parsed = JSON.parse(raw)
            if (!parsed || !parsed.ok) return false
            applySnapshot(parsed)
            return true
        } catch (_) {
            return false
        }
    }

    function refresh(force) {
        if (Shell.shuttingDown || !enabled) return
        const now = Date.now()
        const minGap = Math.max(15000, (config.refreshMinutes || 5) * 30000)
        if (!force && checkedAt > 0 && (now - checkedAt) < minGap) return
        if (proc.running) return
        error = ""
        const args = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", script
        ]
        if (cachePath) {
            args.push("-CachePath", cachePath.replace(/\//g, "\\"))
        }
        if (force) args.push("-Force")
        proc.command = args
        if (typeof proc.run === "function") proc.run()
        else if (typeof proc.start === "function") proc.start()
    }

    function toList(val) {
        if (!val) return []
        if (Array.isArray(val)) return val
        if (typeof val.length === "number") return Array.from(val)
        return []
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
            error = obj?.error || "Could not read local AI usage logs."
            return
        }
        if (obj.codex) codex = Object.assign({}, obj.codex, { recentSessions: toList(obj.codex.recentSessions) })
        if (obj.claude) claude = Object.assign({}, obj.claude, { recentSessions: toList(obj.claude.recentSessions) })
        if (obj.antigravity) antigravity = Object.assign({}, obj.antigravity, { recentChats: toList(obj.antigravity.recentChats) })
        if (obj.totals) totals = obj.totals
        checkedAt = Number(obj.checkedAt) || Date.now()
        scanMs = Number(obj.scanMs) || 0
        nowSec = Math.floor(Date.now() / 1000)
        error = ""
    }

    function formatResetAt(epochSec) {
        const t = Number(epochSec) || 0
        if (t <= 0) return ""
        const d = new Date(t * 1000)
        return Qt.formatDateTime(d, "ddd HH:mm")
    }

    function formatTokens(n) {
        const v = Math.max(0, Number(n) || 0)
        if (v >= 1e9) return (v / 1e9).toFixed(v >= 1e10 ? 1 : 2) + "B"
        if (v >= 1e6) return (v / 1e6).toFixed(v >= 1e7 ? 1 : 2) + "M"
        if (v >= 1e3) return (v / 1e3).toFixed(v >= 1e4 ? 0 : 1) + "K"
        return String(Math.round(v))
    }

    function formatReset(epochSec) {
        const t = Number(epochSec) || 0
        if (t <= 0) return ""
        const diff = Math.round(t - nowSec)
        if (diff <= 0) return "Reset"
        const days = Math.floor(diff / 86400)
        const hrs = Math.floor((diff % 86400) / 3600)
        const mins = Math.floor((diff % 3600) / 60)
        if (days > 0) return days + "d " + hrs + "h"
        if (hrs > 0) return hrs + "h " + mins + "m"
        return Math.max(1, mins) + "m"
    }

    function relativeAgo(ms) {
        const t = Number(ms) || 0
        if (t <= 0) return "Never"
        const diff = Math.max(0, Date.now() - t)
        const min = Math.floor(diff / 60000)
        if (min < 1) return "Just now"
        if (min < 60) return min + "m ago"
        const hr = Math.floor(min / 60)
        if (hr < 24) return hr + "h ago"
        return Math.floor(hr / 24) + "d ago"
    }

    function quotaTone(pct, kit) {
        if (pct < 0) return kit.inset
        if (pct >= 85) return kit.coral
        if (pct >= 65) return kit.yellow
        return kit.green
    }

    readonly property Process proc: Process {
        id: proc
        format: "json"
        timeout: 20000
        onFinished: service.applySnapshot(data)
        onFailed: err => { service.error = err || "AI usage scan failed." }
    }
}
