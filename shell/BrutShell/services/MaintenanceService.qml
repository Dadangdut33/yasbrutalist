pragma ComponentBehavior: Bound

import QtQuick
import ".."
import Yasb
import "../Release.js" as Release
import "../Model.js" as Model
import "../ProcessData.js" as ProcessData

// Shell-owned persistent service for Updates & Backups operations.
// Lives across Settings page switches and window closes so running checks,
// downloads, installs, backups, and restores never terminate or lose state.
QtObject {
    id: svc

    readonly property string repo: "Dadangdut33/yasbrutalist"
    readonly property string scriptPath: decodeURIComponent(Qt.resolvedUrl("../scripts/updater.ps1").toString().replace("file:///", ""))

    // ==================== UPDATES STATE ====================
    property string version: {
        try {
            return JSON.parse(FileStore.read(Qt.resolvedUrl("../../../manifest.json"))).shellVersion ?? "unknown"
        } catch (_) { return "unknown" }
    }
    property string channel: "release"
    property string installSource: "Local / Manual"
    property string installDir: ""
    property string installedAt: ""
    property string revision: ""
    property string compareStatus: ""
    property int aheadBy: 0
    property bool installedNightly: false
    property string installedCommit: ""
    property string message: ""
    property bool nativeInstall: {
        try { return !!JSON.parse(FileStore.read(Qt.resolvedUrl("../../../manifest.json"))).source }
        catch (_) { return false }
    }
    property string releaseNotes: ""
    property bool failed: false
    property bool needsReload: false
    property string operation: ""
    property bool inspectedOnce: false

    // Persistent update availability state shared by background checks and Settings badges.
    property bool updateAvailable: false
    property string availableChannel: ""
    property string availableRevision: ""
    property string availableLabel: ""

    // Live step & percentage progress for Updates
    property int updateProgress: -1
    property string updateStep: ""
    property string updateDetail: ""

    readonly property bool development: channel === "nightly" || channel === "main"
    readonly property bool updateBusy: inspector.running || checker.running || updateWorker.running
    readonly property string build: development ? revision.slice(0, 7) : revision
    readonly property bool checkout: /checkout/i.test(installSource)
    readonly property var stableDiff: development ? null : Release.compare(revision, version)
    readonly property bool switchingToStable: installedNightly && stableDiff !== null
    readonly property bool canInstall: revision !== "" && !needsReload && (development
        ? (installedCommit !== revision && compareStatus !== "behind" && compareStatus !== "identical")
        : switchingToStable || stableDiff > 0)
    readonly property string installLabel: switchingToStable ? "Switch to Stable " + build : "Install " + build
    readonly property string switchWarning: {
        if (!switchingToStable) return ""
        const current = "Nightly v" + version + (installedCommit ? " (" + installedCommit.slice(0, 7) + ")" : "")
        const target = "Stable " + build
        return (stableDiff < 0 ? "This downgrades " + current + " to " + target
            : "This replaces " + current + " with " + target)
            + ". You may lose access to Nightly-only features and settings."
    }

    // ==================== BACKUPS STATE ====================
    property var snapshots: []
    property string backupFolder: ""
    property bool hasYasbc: false
    property bool backupNativeInstall: false
    property bool backupFailed: false
    property string backupNotice: ""
    property string backupAction: ""
    property bool backupReloadRequired: false
    property bool backupsLoaded: false

    // Live step & percentage progress for Backups
    property int backupProgress: -1
    property string backupStep: ""
    property string backupDetail: ""

    readonly property bool backupBusy: backupWorker.running

    // Buffered final JSON results for line-streaming processes
    property var _lastInspectorData: null
    property var _lastCheckerData: null
    property var _lastUpdateData: null
    property var _lastBackupData: null

    function _parseLine(line) {
        const text = String(line || "").trim()
        if (!text.startsWith("{")) return null
        try { return JSON.parse(text) } catch (_) { return null }
    }

    function _startScript(proc, args) {
        if (proc.running) return false
        proc.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", scriptPath, "-StreamProgress"
        ].concat(args || [])
        if (typeof proc.run === "function") proc.run()
        else if (typeof proc.start === "function") proc.start()
        return true
    }

    // ==================== UPDATES ACTIONS ====================
    function selectChannel(value) {
        if (channel === value || updateBusy || needsReload) return
        channel = value
        releaseNotes = ""
        revision = ""
        compareStatus = ""
        aheadBy = 0
        message = ""
        failed = false
    }

    function inspectUpdates(force) {
        if (!force && (inspectedOnce || inspector.running)) return
        _lastInspectorData = null
        updateProgress = 5
        updateStep = "Inspecting local installation…"
        updateDetail = "Reading manifest and install metadata"
        _startScript(inspector, ["-Action", "inspect", "-SkipInventory"])
    }

    function checkUpdates() {
        if (updateBusy) return
        _lastCheckerData = null
        message = ""
        revision = ""
        releaseNotes = ""
        failed = false
        updateProgress = 10
        updateStep = "Checking GitHub for updates…"
        updateDetail = "Querying " + repo + " (" + (development ? "nightly branch" : "latest stable release") + ")"
        _startScript(checker, ["-Action", "check", "-Channel", channel, "-Repo", repo])
    }

    function runUpdateWorker(action, args) {
        if (updateBusy) return
        _lastUpdateData = null
        operation = action
        failed = false
        updateProgress = 5
        updateStep = action === "update" ? ("Preparing " + build + "…") : "Reloading YASB…"
        updateDetail = action === "update" ? ("Downloading and installing " + build + "…") : "Sending reload request"
        message = updateDetail
        _startScript(updateWorker, ["-Action", action].concat(args || []))
    }

    function formatNotes(raw) {
        return String(raw || "")
            .replace(/^#{1,6}\s+/gm, "").replace(/^[ \t]*-[ \t]+/gm, "• ").replace(/\*\*/g, "").trim()
    }

    function applyAutoCheckResult(meta, rev, notes, available, cmpStatus, cmpAhead) {
        const isNightly = meta?.channel === "nightly" || meta?.channel === "main"
        const chan = isNightly ? "nightly" : "release"
        const cleanRev = String(rev || "").trim()
        const label = cleanRev ? (isNightly ? ("Nightly " + cleanRev.slice(0, 7)) : cleanRev) : ""
        updateAvailable = !!available && cleanRev !== ""
        availableChannel = updateAvailable ? chan : ""
        availableRevision = updateAvailable ? cleanRev : ""
        availableLabel = updateAvailable ? label : ""
        if (meta?.version) version = meta.version
        if (isNightly) {
            installedNightly = true
            if (meta.commit) installedCommit = meta.commit
        }
        if (updateAvailable && (!revision || channel === chan) && !updateBusy && !needsReload) {
            channel = chan
            revision = cleanRev
            compareStatus = String(cmpStatus || "")
            aheadBy = Number(cmpAhead) || 0
            releaseNotes = isNightly ? "" : formatNotes(notes)
            failed = false
            const aheadHint = isNightly && aheadBy > 0
                ? (" (" + aheadBy + " newer commit" + (aheadBy === 1 ? "" : "s") + ")") : ""
            message = isNightly
                ? "Nightly build " + cleanRev.slice(0, 7) + " is available" + aheadHint + ". It may contain unfinished changes."
                : "Stable release " + cleanRev + " is available."
        }
    }

    function handleChecked(result) {
        updateProgress = -1
        updateStep = ""
        updateDetail = ""
        revision = result?.ok ? result.revision ?? "" : ""
        compareStatus = result?.ok ? String(result.compareStatus || "") : ""
        aheadBy = result?.ok ? (Number(result.aheadBy) || 0) : 0
        releaseNotes = revision && !development ? formatNotes(result.notes) : ""
        failed = !revision
        if (failed) message = result?.error || "Could not check GitHub. Please try again."
        else if (development) {
            if (compareStatus === "behind")
                message = "Your Nightly build is ahead of GitHub (" + build + ")."
            else if (canInstall) {
                const aheadHint = aheadBy > 0
                    ? (" (" + aheadBy + " newer commit" + (aheadBy === 1 ? "" : "s") + ")") : ""
                message = "Nightly build " + build + " is available" + aheadHint + ". It may contain unfinished changes."
            } else message = "You already have nightly build " + build + "."
        } else {
            if (stableDiff === null) {
                failed = true
                message = "Could not compare " + revision + " with v" + version + ". See release notes."
            } else if (switchingToStable) message = switchWarning
            else if (stableDiff > 0) message = "Stable release " + build + " is available."
            else message = stableDiff === 0 ? "You have the latest stable version." : "Your version is newer than the stable release."
        }
        if (!failed && development === installedNightly) {
            const hasNew = canInstall && !switchingToStable
            updateAvailable = hasNew
            availableChannel = hasNew ? channel : ""
            availableRevision = hasNew ? revision : ""
            availableLabel = hasNew ? (development ? ("Nightly " + build) : build) : ""
            if (typeof Shell.saveUpdateCheckCache === "function")
                Shell.saveUpdateCheckCache(channel, revision, releaseNotes, compareStatus, aheadBy)
        }
    }

    function _handleInspectorFinished(result) {
        if (!checker.running && !updateWorker.running) {
            updateProgress = -1
            updateStep = ""
            updateDetail = ""
        }
        if (!result?.ok) return
        inspectedOnce = true
        version = result.shellVersion || version
        nativeInstall = !!result.nativeInstall
        hasYasbc = !!result.hasYasbc
        installSource = result.source || "Manual install"
        installDir = result.installDir || ""
        installedAt = result.installedAt || ""
        installedCommit = result.commit || ""
        installedNightly = ["main", "nightly"].includes(result.channel)
        if (installedNightly && !needsReload) channel = "nightly"
        if (updateAvailable && availableChannel === "nightly" && installedCommit && installedCommit === availableRevision) {
            updateAvailable = false
            availableChannel = ""
            availableRevision = ""
            availableLabel = ""
        }
    }

    function _handleUpdateFinished(result) {
        updateProgress = -1
        updateStep = ""
        updateDetail = ""
        failed = !result?.ok
        message = result?.message || result?.error || "The operation did not finish. Please try again."
        if (failed) return
        revision = ""
        compareStatus = ""
        aheadBy = 0
        if (operation === "update") {
            updateAvailable = false
            availableChannel = ""
            availableRevision = ""
            availableLabel = ""
            if (typeof Shell.clearUpdateCheckCache === "function") Shell.clearUpdateCheckCache()
        }
        if (operation !== "reload" && !result.pending) {
            needsReload = (result.updatedFiles ?? 0) > 0
            inspectUpdates(true)
        }
    }

    // ==================== BACKUPS ACTIONS ====================
    function ensureBackupsLoaded() {
        if (!backupsLoaded && !backupBusy) runBackup("inspect")
    }

    function runBackup(op, args) {
        if (backupBusy) return
        _lastBackupData = null
        backupAction = op
        backupFailed = false
        if (op !== "inspect") backupNotice = ""
        backupProgress = 5
        backupStep = op === "inspect" ? "Scanning backups…"
            : op === "backup" ? "Creating backup snapshot…"
            : op === "restore" ? "Restoring backup snapshot…"
            : op === "readSettings" ? "Reading saved settings…"
            : op === "migrate" ? "Preparing migration to yasbc…"
            : op === "reload" ? "Reloading YASB…"
            : "Working…"
        backupDetail = ""
        let fullArgs = args || []
        if (op === "inspect")
            fullArgs = ["-StarterBase64", ProcessData.toBase64Utf8(Model.normalize(Model.render(Model.defaults())))]
        _startScript(backupWorker, ["-Action", op].concat(fullArgs))
    }

    function reportBackupError(reason) {
        backupFailed = true
        backupNotice = reason || "The operation failed. Check the backup folder and try again."
    }

    function importSettings(text, settingsWindow) {
        const ed = settingsWindow ?? Shell.editor
        if (ed?.hasChanges) return reportBackupError("Save or discard pending edits before restoring.")
        backupFailed = false
        const saved = Model.parse(text || "")
        if (!saved) return reportBackupError("These settings are unreadable or incompatible. Your current settings are unchanged.")
        if (Model.normalize(Model.render(saved)) === Model.normalize(Shell.source)) {
            backupNotice = "These settings already match your current layout."
            return
        }
        const baseline = ed?.baseline || Shell.source
        const error = Shell.save(saved, baseline)
        if (error) return reportBackupError(error)
        if (ed && typeof ed.reloadFile === "function") ed.reloadFile()
        backupFailed = !!Shell.settingsWarning
        backupNotice = Shell.settingsWarning || "Settings restored. Your previous layout is in config.yaml.bak."
    }

    function completeBackup(result, settingsWindow) {
        backupProgress = -1
        backupStep = ""
        backupDetail = ""
        if (!result?.ok) return reportBackupError(result?.error)
        if (backupAction === "inspect") {
            backupsLoaded = true
            backupFolder = result.backupDir || ""
            hasYasbc = !!result.hasYasbc
            backupNativeInstall = !!result.nativeInstall
            snapshots = ProcessData.toList(result.backups)
            return
        }
        if (backupAction === "readSettings") return importSettings(result.configText, settingsWindow)
        backupNotice = result.message || ""
        if (backupAction === "restore" && result.restoredFiles) {
            backupReloadRequired = true
            if (result.configRestored) {
                Shell.refreshSource()
                if (Shell.state) {
                    Shell.protectSettings(Shell.source, true)
                    const ed = settingsWindow ?? Shell.editor
                    if (ed && typeof ed.reloadFile === "function") ed.reloadFile()
                }
            }
        }
        if (backupAction === "restore" || backupAction === "backup") {
            Qt.callLater(() => svc.runBackup("inspect"))
        }
    }

    // ==================== PERSISTENT PROCESSES ====================
    readonly property Process inspector: Process {
        id: inspector
        objectName: "updates-inspector"
        format: "lines"
        timeout: 15000
        onReceived: line => {
            const msg = svc._parseLine(line)
            if (!msg) return
            if (msg.progress === true) {
                if (!checker.running && !updateWorker.running) {
                    svc.updateProgress = Number.isFinite(msg.percent) ? Math.round(msg.percent) : -1
                    if (msg.step) svc.updateStep = String(msg.step)
                    svc.updateDetail = String(msg.detail || "")
                }
            } else {
                svc._lastInspectorData = msg
            }
        }
        onFinished: {
            const payload = svc._lastInspectorData ?? (typeof data === "object" && data ? data : null)
            svc._lastInspectorData = null
            svc._handleInspectorFinished(payload)
        }
        onFailed: {
            svc._lastInspectorData = null
            if (!checker.running && !updateWorker.running) {
                svc.updateProgress = -1
                svc.updateStep = ""
                svc.updateDetail = ""
            }
        }
    }

    readonly property Process checker: Process {
        id: checker
        objectName: "updates-checker"
        format: "lines"
        timeout: 25000
        onReceived: line => {
            const msg = svc._parseLine(line)
            if (!msg) return
            if (msg.progress === true) {
                svc.updateProgress = Number.isFinite(msg.percent) ? Math.round(msg.percent) : -1
                if (msg.step) svc.updateStep = String(msg.step)
                svc.updateDetail = String(msg.detail || "")
            } else {
                svc._lastCheckerData = msg
            }
        }
        onFinished: {
            const payload = svc._lastCheckerData ?? (typeof data === "object" && data ? data : null)
            svc._lastCheckerData = null
            svc.handleChecked(payload)
        }
        onFailed: {
            svc._lastCheckerData = null
            svc.handleChecked(null)
        }
    }

    readonly property Process updateWorker: Process {
        id: updateWorker
        objectName: "updates-worker"
        format: "lines"
        timeout: 120000
        onReceived: line => {
            const msg = svc._parseLine(line)
            if (!msg) return
            if (msg.progress === true) {
                svc.updateProgress = Number.isFinite(msg.percent) ? Math.round(msg.percent) : -1
                if (msg.step) svc.updateStep = String(msg.step)
                svc.updateDetail = String(msg.detail || "")
            } else {
                svc._lastUpdateData = msg
            }
        }
        onFinished: {
            const payload = svc._lastUpdateData ?? (typeof data === "object" && data ? data : null)
            svc._lastUpdateData = null
            svc._handleUpdateFinished(payload)
        }
        onFailed: err => {
            svc._lastUpdateData = null
            svc.updateProgress = -1
            svc.updateStep = ""
            svc.updateDetail = ""
            svc.failed = true
            svc.message = err || "The updater stopped. Check your connection and try again."
        }
    }

    readonly property Process backupWorker: Process {
        id: backupWorker
        objectName: "backup-worker"
        format: "lines"
        timeout: 120000
        onReceived: line => {
            const msg = svc._parseLine(line)
            if (!msg) return
            if (msg.progress === true) {
                svc.backupProgress = Number.isFinite(msg.percent) ? Math.round(msg.percent) : -1
                if (msg.step) svc.backupStep = String(msg.step)
                svc.backupDetail = String(msg.detail || "")
            } else {
                svc._lastBackupData = msg
            }
        }
        onFinished: {
            const payload = svc._lastBackupData ?? (typeof data === "object" && data ? data : null)
            svc._lastBackupData = null
            svc.completeBackup(payload)
        }
        onFailed: reason => {
            svc._lastBackupData = null
            svc.backupProgress = -1
            svc.backupStep = ""
            svc.backupDetail = ""
            svc.reportBackupError(reason)
        }
    }
}
