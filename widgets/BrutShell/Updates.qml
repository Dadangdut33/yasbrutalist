pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import "../BrutKit"
import "Release.js" as Release

Column {
    id: updates
    objectName: "updates-page"
    required property var settingsWindow
    required property Look look
    property string version: {
        try {
            return JSON.parse(FileStore.read(Qt.resolvedUrl("../../manifest.json"))).shellVersion ?? "unknown"
        } catch (_) { return "unknown" }
    }
    readonly property string repo: "Dadangdut33/yasbrutalist"
    readonly property string scriptPath: decodeURIComponent(Qt.resolvedUrl("updater.ps1").toString().replace("file:///", ""))

    property string channel: "release"
    property string installSource: "Local / Manual"
    property string installDir: ""
    property string backupDir: ""
    property string installedAt: ""
    property string latestBackup: ""
    property var backupsList: []
    property bool hasYasbc: false
    property string revision: ""
    property string installedCommit: ""
    property string message: ""
    property bool failed: false
    property bool needsReload: false
    property string operation: ""
    readonly property bool development: channel === "main"
    readonly property bool busy: inspector.running || checker.running || worker.running
    readonly property string build: development ? revision.slice(0, 7) : revision
    readonly property bool checkout: /checkout/i.test(installSource)
    readonly property bool canInstall: revision !== "" && !needsReload && (development
        ? installedCommit !== revision : Release.compare(revision, version) > 0)
    spacing: 16

    function selectChannel(value) {
        if (channel === value || busy || needsReload) return
        channel = value
        revision = ""
        message = ""
        failed = false
    }

    function checked(result) {
        revision = result?.ok ? result.revision ?? "" : ""
        failed = !revision
        if (failed) message = result?.error || "Could not check GitHub. Please try again."
        else if (development) message = canInstall
            ? "Build " + build + " is available from the default branch. It may contain unfinished changes."
            : "You already have development build " + build + "."
        else {
            const diff = Release.compare(revision, version)
            if (diff === null) {
                failed = true
                message = "Could not compare " + revision + " with v" + version + ". See release notes."
            } else if (diff > 0) message = "Stable release " + build + " is available."
            else message = diff === 0 ? "You have the latest stable version." : "Your version is newer than the stable release."
        }
    }

    function requestInstall() {
        if (!canInstall || busy) return
        const label = "Install " + build
        settingsWindow.askConfirm(label + "?", "Download the " + (development ? "development build" : "stable release")
            + " from GitHub and replace changed shell files in " + (installDir || "your YASB folder")
            + "? Replaced files will be backed up. Your config.yaml stays intact. You choose when to reload YASB.",
            label, () => runWorker("update", ["-Channel", channel, "-Repo", repo, "-Revision", revision]))
    }

    function runWorker(action, args) {
        operation = action
        failed = false
        message = action === "update" ? "Downloading and installing " + build + "…"
            : action === "backup" ? "Creating full backup snapshot…"
            : (action === "rollback" || action === "restore") ? "Restoring backup files…" : "Reloading YASB…"
        runScript(worker, ["-Action", action].concat(args))
    }

    function requestRestore(backupName, includeConfig) {
        if (!backupName || busy) return
        const scope = includeConfig ? "shell files AND config.yaml" : "shell files (keeping your current config.yaml)"
        settingsWindow.askConfirm(
            "Restore backup?",
            "Restore " + scope + " from " + backupName + "? A safety backup of your current setup is saved first.",
            includeConfig ? "Restore all" : "Restore shell",
            () => {
                const args = ["-Revision", backupName]
                if (includeConfig) args.push("-IncludeConfig")
                runWorker("restore", args)
            }
        )
    }

    function runScript(proc, args) {
        if (proc.running) return
        proc.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", scriptPath
        ].concat(args)
        if (typeof proc.run === "function") proc.run()
        else if (typeof proc.start === "function") proc.start()
    }

    Component.onCompleted: runScript(inspector, ["-Action", "inspect"])

    Process {
        id: inspector
        format: "json"
        timeout: 10000
        onFinished: {
            if (!data?.ok) return
            updates.version = data.shellVersion || updates.version
            updates.installSource = data.source || "Manual install"
            updates.installDir = data.installDir || ""
            updates.backupDir = data.backupDir || ""
            updates.installedAt = data.installedAt || ""
            updates.latestBackup = data.latestBackup || ""
            updates.hasYasbc = !!data.hasYasbc
            const rawB = data.backups
            if (rawB && typeof rawB.length === "number") {
                const list = []
                for (let i = 0; i < rawB.length; ++i) if (rawB[i]) list.push(rawB[i])
                updates.backupsList = list
            } else {
                updates.backupsList = []
            }
            updates.installedCommit = data.commit || ""
            if (data.channel === "main" && !updates.needsReload) updates.channel = "main"
        }
    }

    Process {
        id: checker
        format: "json"
        timeout: 20000
        onFinished: updates.checked(data)
        onFailed: updates.checked(null)
    }

    Process {
        id: worker
        format: "json"
        timeout: 90000
        onFinished: {
            updates.failed = !data?.ok
            updates.message = data?.message || data?.error || "The operation did not finish. Please try again."
            if (updates.failed) return
            updates.revision = ""
            if (updates.operation !== "reload" && updates.operation !== "backup") {
                updates.needsReload = (data.updatedFiles ?? data.restoredFiles ?? 0) > 0
            }
            if (updates.operation !== "reload") {
                updates.runScript(inspector, ["-Action", "inspect"])
            }
        }
        onFailed: err => {
            updates.failed = true
            updates.message = err || "The updater stopped. Check your connection and try again."
        }
    }

    component InfoCard: Item {
        id: cardBox
        property string heading
        property string badge: ""
        property color badgeFill: updates.look.yellow
        default property alias body: inner.data
        width: updates.width
        height: inner.implicitHeight + 36

        Rectangle {
            x: 4; y: 4
            width: parent.width - 4; height: parent.height - 4
            radius: 12; color: updates.look.slab
            border.width: 2; border.color: updates.look.ink
        }
        Rectangle {
            width: parent.width - 4; height: parent.height - 4
            radius: 12; color: updates.look.face
            border.width: 2; border.color: updates.look.ink

            Column {
                id: inner
                x: 18; y: 16; width: parent.width - 36; spacing: 12

                Item {
                    width: parent.width; height: 28
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: cardBox.heading; font: updates.look.titleFont; color: updates.look.text
                    }
                    Tag {
                        visible: cardBox.badge !== ""
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: updates.look; fill: cardBox.badgeFill; label: cardBox.badge
                    }
                }
            }
        }
    }

    component Detail: Text {
        width: parent.width
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        font: updates.look.strongFont
        color: updates.look.secondary
    }

    InfoCard {
        objectName: "updates-card-inapp"
        heading: "Shell updates"
        badge: "Installed  v" + updates.version
        badgeFill: updates.look.sky

        // Automatic update check toggle (controls both Yasbrutalist & YASB update_check)
        Rectangle {
            width: parent.width
            height: autoCol.implicitHeight + 20
            radius: 10
            color: updates.look.inset
            border.width: 2; border.color: updates.look.ink

            Column {
                id: autoCol
                x: 12; y: 10
                width: parent.width - 82
                spacing: 2
                Text {
                    text: "Check for updates automatically"
                    font: updates.look.strongFont; color: updates.look.text
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "Checks GitHub for newer Yasbrutalist & YASB releases in the background. Turn off to check manually only."
                    font: updates.look.smallFont; color: updates.look.secondary
                }
            }
            BrutSwitch {
                objectName: "updates-auto-check"
                look: updates.look
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                activeFocusOnTab: true
                Accessible.name: "Check for updates automatically"
                checked: updates.settingsWindow?.draft?.autoUpdateCheck !== false
                Keys.onSpacePressed: clicked()
                onClicked: updates.settingsWindow.setValue(updates.settingsWindow.draft, "autoUpdateCheck", !checked)
            }
        }

        Detail {
            text: "Choose which builds to check on GitHub. Checking leaves your files unchanged."
        }
        Row {
            spacing: 10
            Repeater {
                model: [{ id: "release", label: "Stable releases" }, { id: "main", label: "Development" }]
                delegate: Raised {
                    required property var modelData
                    readonly property bool selected: updates.channel === modelData.id
                    objectName: "updates-channel-" + modelData.id
                    look: updates.look; height: 34; width: 168
                    label: (selected ? "✓  " : "") + modelData.label
                    fill: selected ? updates.look.yellow : updates.look.paper
                    enabled: !updates.busy && !updates.needsReload
                    onClicked: updates.selectChannel(modelData.id)
                }
            }
        }
        Detail {
            text: updates.development
                ? "The latest commit on the default branch. Choose this to try changes before release."
                : "Published versions only. Recommended for everyday use."
        }
        LoadingBanner {
            objectName: "updates-loading-banner"
            visible: updates.busy
            look: updates.look
            tone: updates.look.yellow
            title: checker.running ? "Checking GitHub for updates…"
                : inspector.running ? "Inspecting local installation & backups…"
                : updates.operation === "update" ? ("Installing " + updates.build + "…")
                : updates.operation === "backup" ? "Creating backup snapshot…"
                : (updates.operation === "restore" || updates.operation === "rollback") ? "Restoring backup snapshot…"
                : "Working…"
            detail: checker.running ? ("Querying " + updates.repo + " (" + (updates.development ? "development branch" : "latest stable release") + ")")
                : inspector.running ? "Reading installed version, manifest, and ~/.config/yasb-backups"
                : updates.message
        }
        Rectangle {
            visible: updates.message !== "" && !updates.busy
            width: parent.width
            height: resultText.implicitHeight + 24
            color: updates.failed ? updates.look.coral : updates.look.inset
            border.width: 2; border.color: updates.look.ink; radius: 8
            Detail {
                id: resultText
                x: 12; y: 12; width: parent.width - 24
                text: updates.message
                color: updates.failed ? updates.look.onFill : updates.look.text
            }
        }
        Flow {
            width: parent.width; spacing: 12
            Raised {
                objectName: "updates-install-btn"
                visible: updates.canInstall
                look: updates.look; height: 36
                label: "Install " + updates.build + "…"
                fill: updates.look.green
                enabled: !updates.busy
                onClicked: updates.requestInstall()
            }
            Raised {
                objectName: "updates-check-btn"
                visible: !updates.needsReload
                label: checker.running ? "Checking GitHub…" : updates.revision ? "Check again"
                    : updates.development ? "Check development build" : "Check stable releases"
                look: updates.look; height: 36
                fill: updates.canInstall ? updates.look.paper : updates.look.green
                enabled: !updates.busy
                onClicked: {
                    updates.message = ""
                    updates.revision = ""
                    updates.runScript(checker, ["-Action", "check", "-Channel", updates.channel, "-Repo", updates.repo])
                }
            }
            Raised {
                objectName: "updates-reload-btn"
                visible: updates.needsReload
                enabled: !updates.busy && !updates.settingsWindow.hasChanges
                look: updates.look; height: 36; fill: updates.look.green
                label: "Reload YASB now"
                onClicked: updates.runWorker("reload", [])
            }
            Raised {
                look: updates.look; height: 36
                label: updates.development ? "View commits ↗" : "Release notes ↗"
                onClicked: Qt.openUrlExternally("https://github.com/" + updates.repo + (updates.development ? "/commits" : "/releases"))
            }
        }
        Detail {
            visible: updates.canInstall || updates.needsReload
            text: updates.needsReload ? (updates.settingsWindow.hasChanges ? "Save or discard your pending edits before reloading."
                : "Reloading briefly closes the bars and this window.")
                : "Review the update before installing. Changed shell files are backed up and config.yaml is preserved."
        }
    }

    InfoCard {
        objectName: "updates-card-version"
        heading: "Your installation"
        badge: updates.checkout ? "Local checkout" : "v" + updates.version
        badgeFill: updates.look.purple
        Detail {
            objectName: "updates-source-tag"
            text: updates.installSource + (updates.installedAt ? "   ·   " + updates.installedAt : "")
        }
        Detail { visible: updates.installDir !== ""; text: updates.installDir; font: updates.look.smallFont }
        Detail {
            visible: updates.checkout
            text: "You synced a local checkout. To keep testing local edits, sync from your checkout. Installing here replaces the live copy with files from GitHub."
        }
        Flow {
            width: parent.width; spacing: 10
            Raised {
                objectName: "updates-changelog-btn"
                label: "Installed changelog"
                look: updates.look
                onClicked: Shell.openOnboarding(1)
            }
            Raised {
                label: "Open install folder"
                look: updates.look
                onClicked: Shell.openConfigFolder()
            }
        }
    }

    InfoCard {
        objectName: "updates-recovery"
        heading: "Backups & restore"
        badge: updates.backupsList.length + (updates.backupsList.length === 1 ? " snapshot" : " snapshots")
        badgeFill: updates.backupsList.length > 0 ? updates.look.green : updates.look.inset

        Detail {
            text: "Shared with YASB’s native backup folder (" + (updates.backupDir || "~/.config/yasb-backups") + "). Restoring always saves a safety backup first."
        }

        Flow {
            width: parent.width; spacing: 10
            Raised {
                objectName: "updates-backup-now"
                look: updates.look; height: 34; fill: updates.look.green
                glyph: "\ue74e"; label: "Create backup now"
                enabled: !updates.busy
                onClicked: updates.runWorker("backup", [])
            }
            Raised {
                objectName: "updates-rollback-btn"
                visible: updates.latestBackup !== ""
                look: updates.look; height: 34; fill: updates.look.coral
                label: "Quick undo latest…"
                enabled: !updates.busy
                onClicked: updates.settingsWindow.askConfirm("Restore previous shell files?",
                    "Replace the affected files with backup " + updates.latestBackup + "? Current copies will be backed up first.",
                    "Restore files", () => updates.runWorker("rollback", ["-Revision", updates.latestBackup]))
            }
            Raised {
                visible: updates.backupDir !== ""
                look: updates.look; height: 34; fill: updates.look.paper
                glyph: "\ue8b7"; label: "Open backups folder"
                onClicked: Shell.openLocalPath(updates.backupDir)
            }
        }

        Detail {
            visible: updates.backupsList.length === 0
            text: "No backups in yasb-backups yet. Click Create backup now or update with yasbc addons to create your first snapshot."
        }

        Column {
            visible: updates.backupsList.length > 0
            width: parent.width; spacing: 8
            Repeater {
                model: updates.backupsList.slice(0, 8)
                delegate: Rectangle {
                    id: bRow
                    required property var modelData
                    required property int index
                    objectName: "updates-backup-row-" + index
                    width: parent.width
                    height: 58; radius: 10
                    color: updates.look.inset
                    border.width: 2; border.color: updates.look.ink

                    Column {
                        x: 12; anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(100, parent.width - bBtns.width - 28)
                        spacing: 2
                        Row {
                            spacing: 6; width: parent.width
                            Text {
                                width: Math.min(implicitWidth, parent.width - 90)
                                elide: Text.ElideMiddle; textFormat: Text.PlainText
                                text: bRow.modelData.name || ""
                                font: updates.look.strongFont; color: updates.look.text
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Tag {
                                look: updates.look
                                fill: bRow.modelData.kind === "yasb-addon" ? updates.look.sky
                                    : bRow.modelData.kind === "manual" ? updates.look.green : updates.look.yellow
                                label: bRow.modelData.kind === "yasb-addon" ? "YASB" : (bRow.modelData.kind || "backup")
                            }
                        }
                        Text {
                            width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                            text: (bRow.modelData.date || "") + (bRow.modelData.isZip ? "  ·  ZIP archive" : ("  ·  " + (bRow.modelData.fileCount || 0) + " files"))
                            font: updates.look.smallFont; color: updates.look.secondary
                        }
                    }

                    Row {
                        id: bBtns
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        Raised {
                            objectName: "updates-restore-shell-" + bRow.index
                            look: updates.look; height: 30
                            label: "Restore shell"
                            fill: updates.look.yellow
                            enabled: !updates.busy
                            onClicked: updates.requestRestore(bRow.modelData.name, false)
                        }
                        Raised {
                            visible: !!bRow.modelData.hasConfig
                            objectName: "updates-restore-all-" + bRow.index
                            look: updates.look; height: 30
                            label: "All + config"
                            fill: updates.look.coral
                            enabled: !updates.busy
                            onClicked: updates.requestRestore(bRow.modelData.name, true)
                        }
                    }
                }
            }
        }
    }
}
