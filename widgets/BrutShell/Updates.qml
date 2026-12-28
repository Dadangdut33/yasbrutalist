pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import "../BrutKit"
import "Release.js" as Release

// Separated neo-brutalist cards for install provenance & version info,
// one-click in-app updater with rollback, CLI commands, and manual ZIP update.
Column {
    id: updates
    required property Look look
    readonly property string version: {
        try {
            return JSON.parse(FileStore.read(Qt.resolvedUrl("../../manifest.json"))).shellVersion ?? "unknown"
        } catch (_) { return "unknown" }
    }
    readonly property int pkgVersion: {
        try {
            return JSON.parse(FileStore.read(Qt.resolvedUrl("../../manifest.json"))).version ?? 1
        } catch (_) { return 1 }
    }
    readonly property string repo: "Dadangdut33/yasbrutalist"
    readonly property string scriptPath: decodeURIComponent(Qt.resolvedUrl("updater.ps1").toString().replace("file:///", ""))

    property string channel: "release"
    property string installSource: "Local / Manual"
    property string installDir: ""
    property string installedAt: ""
    property int backupCount: 0
    property string latestBackup: ""
    property string checkStatus: "Check GitHub for stable releases or latest main commits."
    property string updateStatus: ""
    property bool updateReadyReload: false
    property string copiedId: ""
    property bool busy: inspector.running || checker.running || worker.running
    spacing: 16

    function runScript(proc, args) {
        if (proc.running) return
        proc.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", scriptPath
        ].concat(args)
        if (typeof proc.run === "function") proc.run()
        else if (typeof proc.start === "function") proc.start()
    }

    function inspectInstall() {
        runScript(inspector, ["-Action", "inspect"])
    }

    function check() {
        checkStatus = "Checking GitHub releases and branch status…"
        runScript(checker, ["-Action", "check", "-Repo", repo])
    }

    function installUpdate() {
        updateStatus = "Downloading and applying update from " + (channel === "main" ? "main branch" : "latest release") + "…"
        updateReadyReload = false
        runScript(worker, ["-Action", "update", "-Channel", channel, "-Repo", repo])
    }

    function rollbackLatest() {
        updateStatus = "Restoring latest backup…"
        runScript(worker, ["-Action", "rollback"])
    }

    function reloadYasb() {
        updateStatus = "Reloading YASB…"
        runScript(worker, ["-Action", "reload"])
    }

    function copyCommand(id, text) {
        clipProxy.text = text
        clipProxy.selectAll()
        clipProxy.copy()
        copiedId = id
        copyReset.restart()
    }

    Component.onCompleted: inspectInstall()

    Process {
        id: inspector
        format: "json"
        timeout: 8000
        onFinished: {
            if (data && data.ok) {
                updates.installSource = data.source || "Local / Manual"
                updates.installDir = data.installDir || ""
                updates.installedAt = data.installedAt || ""
                updates.backupCount = data.backupCount ?? 0
                updates.latestBackup = data.latestBackup || ""
            }
        }
    }

    Process {
        id: checker
        format: "json"
        timeout: 15000
        onFinished: {
            if (!data || !data.ok) {
                updates.checkStatus = data?.error || "Could not check GitHub right now."
                return
            }
            if (data.hasRelease && data.latestRelease) {
                const cmp = Release.compare(data.latestRelease, updates.version)
                if (cmp !== null && cmp > 0)
                    updates.checkStatus = "Update available: " + data.latestRelease + " (installed v" + updates.version + ")"
                else
                    updates.checkStatus = "Up to date with latest release " + data.latestRelease + "."
            } else {
                updates.checkStatus = data.message || "Checked GitHub."
            }
        }
        onFailed: updates.checkStatus = "Could not reach GitHub. Check your internet connection."
    }

    Process {
        id: worker
        format: "json"
        timeout: 45000
        onFinished: {
            if (!data || !data.ok) {
                updates.updateStatus = data?.error || "Operation did not complete."
                return
            }
            updates.updateStatus = data.message || "Done."
            if ((data.updatedFiles ?? 0) > 0 || (data.restoredFiles ?? 0) > 0) {
                updates.updateReadyReload = true
                updates.inspectInstall()
            }
        }
        onFailed: err => {
            updates.updateStatus = "Updater failed: " + (err || "unknown error")
        }
    }

    TextEdit { id: clipProxy; visible: false }
    Timer { id: copyReset; interval: 1800; onTriggered: updates.copiedId = "" }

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

    component CmdRow: Column {
        id: row
        required property string cmdId
        required property string caption
        required property string command
        width: parent.width; spacing: 6

        Text { text: row.caption; font: updates.look.strongFont; color: updates.look.text }
        Item {
            width: parent.width
            height: Math.max(36, cmdField.implicitHeight + 16)
            Rectangle {
                width: parent.width - 82; height: parent.height; radius: 8
                color: updates.look.inset; border.width: 2; border.color: updates.look.ink
                TextEdit {
                    id: cmdField
                    x: 10; y: 8; width: parent.width - 20
                    readOnly: true; selectByMouse: true; wrapMode: TextEdit.Wrap
                    font.family: "Cascadia Mono"; font.pixelSize: 12; color: updates.look.text
                    text: row.command
                }
            }
            Raised {
                objectName: "updates-copy-" + row.cmdId
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: 74; height: 32; look: updates.look
                label: updates.copiedId === row.cmdId ? "Copied" : "Copy"
                fill: updates.copiedId === row.cmdId ? updates.look.green : updates.look.face
                onClicked: updates.copyCommand(row.cmdId, row.command)
            }
        }
    }

    // Card 1: Installed Version & Provenance Checker
    InfoCard {
        objectName: "updates-card-version"
        heading: "Installed version & source"
        badge: "v" + updates.version + "  (pkg " + updates.pkgVersion + ")"
        badgeFill: updates.look.yellow

        Flow {
            width: parent.width; spacing: 8
            Tag { objectName: "updates-source-tag"; look: updates.look; fill: updates.look.sky; label: "Installed from: " + updates.installSource }
            Tag { look: updates.look; fill: updates.look.face; label: "Backups: " + updates.backupCount }
            Tag { visible: updates.installedAt !== ""; look: updates.look; fill: updates.look.face; label: "Synced: " + updates.installedAt }
        }

        Text {
            visible: updates.installDir !== ""
            width: parent.width; elide: Text.ElideMiddle
            text: "Install directory: " + updates.installDir
            font: updates.look.smallFont; color: updates.look.secondary
        }

        Text {
            width: parent.width; wrapMode: Text.WordWrap
            text: updates.checkStatus
            font: updates.look.strongFont; color: updates.look.text
        }

        Flow {
            width: parent.width; spacing: 10
            Raised {
                objectName: "updates-check-btn"
                label: checker.running ? "Checking…" : "Check for updates"
                look: updates.look; fill: look.green
                enabled: !updates.busy
                onClicked: updates.check()
            }
            Raised {
                objectName: "updates-changelog-btn"
                label: "Welcome & Changelog"
                look: updates.look; fill: look.accent
                onClicked: Shell.openOnboarding(1)
            }
            Raised {
                label: "Open GitHub releases"
                look: updates.look
                onClicked: Qt.openUrlExternally("https://github.com/" + updates.repo + "/releases")
            }
        }
    }

    // Card 2: In-App Updater & Backup Rollback
    InfoCard {
        objectName: "updates-card-inapp"
        heading: "In-app updater"
        badge: updates.channel === "main" ? "Main branch" : "Stable release"
        badgeFill: updates.look.green

        Text {
            width: parent.width; wrapMode: Text.WordWrap
            text: "Download and sync updated shell files directly inside Yasbrutalist. Replaced files are backed up automatically and your config.yaml stays intact."
            font: updates.look.smallFont; color: updates.look.secondary
        }

        Row {
            spacing: 8
            Repeater {
                model: [{ id: "release", label: "Stable release" }, { id: "main", label: "Development (main)" }]
                delegate: Raised {
                    required property var modelData
                    objectName: "updates-channel-" + modelData.id
                    look: updates.look; height: 30
                    label: modelData.label
                    fill: updates.channel === modelData.id ? updates.look.yellow : updates.look.paper
                    onClicked: updates.channel = modelData.id
                }
            }
        }

        Flow {
            width: parent.width; spacing: 10
            Raised {
                objectName: "updates-install-btn"
                look: updates.look; height: 34
                label: worker.running ? "Updating…" : "Install update now"
                fill: updates.look.green
                enabled: !updates.busy
                onClicked: updates.installUpdate()
            }
            Raised {
                objectName: "updates-reload-btn"
                visible: updates.updateReadyReload
                look: updates.look; height: 34
                label: "Reload YASB"
                fill: updates.look.yellow
                enabled: !updates.busy
                onClicked: updates.reloadYasb()
            }
            Raised {
                objectName: "updates-rollback-btn"
                look: updates.look; height: 34
                label: "Rollback last backup"
                fill: updates.look.coral
                enabled: !updates.busy && updates.backupCount > 0
                onClicked: updates.rollbackLatest()
            }
        }

        Text {
            visible: updates.updateStatus !== ""
            width: parent.width; wrapMode: Text.WordWrap
            text: updates.updateStatus
            font: updates.look.strongFont; color: updates.look.text
        }
    }

    // Card 3: Automatic CLI Install & Update (uvx / pipx)
    InfoCard {
        objectName: "updates-card-cli"
        heading: "CLI updater (uvx / pipx)"
        badge: "CLI"
        badgeFill: updates.look.accent

        CmdRow {
            cmdId: "uvx"
            caption: "Update in one command with uvx"
            command: "uvx --from git+https://github.com/" + updates.repo + " yasbrutalist update --reload"
        }
        CmdRow {
            cmdId: "pipx"
            caption: "Install globally with pipx"
            command: "pipx install git+https://github.com/" + updates.repo
        }
        CmdRow {
            cmdId: "check"
            caption: "Check status or restore a backup"
            command: "yasbrutalist check   |   yasbrutalist restore"
        }
    }

    // Card 4: Manual Release ZIP Instructions
    InfoCard {
        objectName: "updates-card-manual"
        heading: "Manual ZIP update"
        badge: "Offline"
        badgeFill: updates.look.purple

        Column {
            width: parent.width; spacing: 6
            Repeater {
                model: [
                    "1. Download the release ZIP from GitHub Releases and extract it to a separate folder.",
                    "2. Run .\\Update-Shell.ps1 -Reload from PowerShell in the extracted folder.",
                    "3. Replaced shell files are backed up to %LOCALAPPDATA%\\Yasbrutalist\\backups and your config.yaml stays intact."
                ]
                delegate: Text {
                    required property string modelData
                    width: parent.width; wrapMode: Text.WordWrap
                    text: modelData; font: updates.look.smallFont; color: updates.look.text
                }
            }
        }
    }
}
