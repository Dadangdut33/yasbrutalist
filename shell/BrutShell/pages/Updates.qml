pragma ComponentBehavior: Bound

import QtQuick
import ".."
import Yasb
import "../../BrutKit"
import "../../BrutSkin"
import "../Release.js" as Release
import "../Model.js" as Model
import "../ProcessData.js" as ProcessData

Column {
    id: updates
    objectName: "updates-page"
    required property var settingsWindow
    required property Look look
    property string version: {
        try {
            return JSON.parse(FileStore.read(Qt.resolvedUrl("../../../manifest.json"))).shellVersion ?? "unknown"
        } catch (_) { return "unknown" }
    }
    readonly property string repo: "Dadangdut33/yasbrutalist"
    readonly property string scriptPath: decodeURIComponent(Qt.resolvedUrl("../scripts/updater.ps1").toString().replace("file:///", ""))

    property string channel: "release"
    property string installSource: "Local / Manual"
    property string installDir: ""
    property string installedAt: ""
    property string revision: ""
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
    readonly property bool development: channel === "nightly" || channel === "main"
    readonly property bool busy: inspector.running || checker.running || worker.running
    readonly property string build: development ? revision.slice(0, 7) : revision
    readonly property bool checkout: /checkout/i.test(installSource)
    readonly property var stableDiff: development ? null : Release.compare(revision, version)
    readonly property bool switchingToStable: installedNightly && stableDiff !== null
    readonly property bool canInstall: revision !== "" && !needsReload && (development
        ? installedCommit !== revision : switchingToStable || stableDiff > 0)
    readonly property string installLabel: switchingToStable ? "Switch to Stable " + build : "Install " + build
    readonly property string switchWarning: {
        if (!switchingToStable) return ""
        const current = "Nightly v" + version + (installedCommit ? " (" + installedCommit.slice(0, 7) + ")" : "")
        const target = "Stable " + build
        return (stableDiff < 0 ? "This downgrades " + current + " to " + target
            : "This replaces " + current + " with " + target)
            + ". You may lose access to Nightly-only features and settings."
    }
    spacing: 16

    function selectChannel(value) {
        if (channel === value || busy || needsReload) return
        channel = value
        releaseNotes = ""
        revision = ""
        message = ""
        failed = false
    }

    function checked(result) {
        revision = result?.ok ? result.revision ?? "" : ""
        releaseNotes = revision && !development ? String(result.notes || "")
            .replace(/^#{1,6}\s+/gm, "").replace(/^[ \t]*-[ \t]+/gm, "• ").replace(/\*\*/g, "").trim() : ""
        failed = !revision
        if (failed) message = result?.error || "Could not check GitHub. Please try again."
        else if (development) message = canInstall
            ? "Nightly build " + build + " is available from the nightly branch. It may contain unfinished changes."
            : "You already have nightly build " + build + "."
        else {
            if (stableDiff === null) {
                failed = true
                message = "Could not compare " + revision + " with v" + version + ". See release notes."
            } else if (switchingToStable) message = switchWarning
            else if (stableDiff > 0) message = "Stable release " + build + " is available."
            else message = stableDiff === 0 ? "You have the latest stable version." : "Your version is newer than the stable release."
        }
    }

    function requestInstall() {
        if (!canInstall || busy || settingsWindow.hasChanges) return
        const label = installLabel
        const checkedChannel = channel
        const checkedRevision = revision
        const nativeUpdate = nativeInstall && !development
        const explanation = nativeUpdate
            ? "Allow yasbc to install the addon from https://github.com/" + repo
                + "? It runs with your user rights and replaces the entire config folder after a backup. YASB will restart. Your saved layout will be restored after 30 seconds unless you cancel."
            : "Download the " + (development ? "nightly build" : "stable release")
            + " from GitHub and replace changed shell files in " + (installDir || "your YASB folder")
            + "? YASB will restart after the download. The installer backs up your files and keeps your settings."
        const body = switchingToStable ? switchWarning + "\n\n" + explanation : explanation
        settingsWindow.askConfirm(label + "?", body,
            label, () => {
                if (!canInstall || busy || settingsWindow.hasChanges || channel !== checkedChannel || revision !== checkedRevision) return
                if (!Shell.protectSettings(Shell.source, false)) { failed = true; message = Shell.settingsWarning; return }
                const args = ["-Channel", channel, "-Repo", repo, "-Revision", revision]
                if (nativeUpdate) args.push("-StarterBase64", ProcessData.toBase64Utf8(Model.normalize(Model.render(Model.defaults()))))
                runWorker("update", args)
            })
    }

    function runWorker(action, args) {
        operation = action
        failed = false
        message = action === "update" ? "Downloading and installing " + build + "…"
            : "Reloading YASB…"
        runScript(worker, ["-Action", action].concat(args))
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

    Component.onCompleted: runScript(inspector, ["-Action", "inspect", "-SkipInventory"])

    Process {
        id: inspector
        objectName: "updates-inspector"
        format: "json"
        timeout: 10000
        onFinished: {
            if (!data?.ok) return
            updates.version = data.shellVersion || updates.version
            updates.nativeInstall = !!data.nativeInstall
            updates.installSource = data.source || "Manual install"
            updates.installDir = data.installDir || ""
            updates.installedAt = data.installedAt || ""
            updates.installedCommit = data.commit || ""
            updates.installedNightly = ["main", "nightly"].includes(data.channel)
            if (updates.installedNightly && !updates.needsReload) updates.channel = "nightly"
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
        objectName: "updates-worker"
        format: "json"
        timeout: 90000
        onFinished: {
            updates.failed = !data?.ok
            updates.message = data?.message || data?.error || "The operation did not finish. Please try again."
            if (updates.failed) return
            updates.revision = ""
            if (updates.operation !== "reload" && !data.pending) {
                updates.needsReload = (data.updatedFiles ?? 0) > 0
                updates.runScript(inspector, ["-Action", "inspect", "-SkipInventory"])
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
                model: [{ id: "release", label: "Stable releases" }, { id: "nightly", label: "Nightly (Dev)" }]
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
                ? "The latest commit on the nightly branch. Choose this to try changes before release."
                : updates.installedNightly ? "Check for a Stable release to switch back, even if your Nightly build is newer."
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
            detail: checker.running ? ("Querying " + updates.repo + " (" + (updates.development ? "nightly branch" : "latest stable release") + ")")
                : inspector.running ? "Reading installed version, manifest, and ~/.config/yasb-backups"
                : updates.message
        }
        Rectangle {
            visible: updates.message !== "" && !updates.busy
            width: parent.width
            height: resultText.implicitHeight + 24
            color: updates.failed ? updates.look.coral : updates.switchingToStable ? updates.look.yellow : updates.look.inset
            border.width: 2; border.color: updates.look.ink; radius: 8
            Detail {
                id: resultText
                x: 12; y: 12; width: parent.width - 24
                text: updates.message
                color: updates.failed || updates.switchingToStable ? Skin.readable(parent.color, updates.look.onFill) : updates.look.text
            }
        }
        Flow {
            width: parent.width; spacing: 12
            Raised {
                objectName: "updates-install-btn"
                visible: updates.canInstall
                look: updates.look; height: 36
                label: updates.installLabel + "…"
                fill: updates.switchingToStable ? updates.look.yellow : updates.look.green
                enabled: !updates.busy && !updates.settingsWindow.hasChanges
                onClicked: updates.requestInstall()
            }
            Raised {
                objectName: "updates-check-btn"
                visible: !updates.needsReload
                label: checker.running ? "Checking GitHub…" : updates.revision ? "Check again"
                    : updates.development ? "Check nightly build" : "Check stable releases"
                look: updates.look; height: 36
                fill: updates.canInstall ? updates.look.paper : updates.look.green
                enabled: !updates.busy
                onClicked: {
                    updates.message = ""
                    updates.revision = ""
                    updates.releaseNotes = ""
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
                onClicked: Qt.openUrlExternally("https://github.com/" + updates.repo + (updates.development ? "/commits/nightly" : "/releases"))
            }
        }
        Detail {
            objectName: "updates-release-notes"
            visible: updates.releaseNotes !== ""
            text: updates.releaseNotes
            font: updates.look.smallFont
            color: updates.look.text
        }
        Detail {
            visible: updates.canInstall || updates.needsReload
            text: updates.needsReload ? (updates.settingsWindow.hasChanges ? "Save or discard your pending edits before reloading."
                : "Reloading briefly closes the bars and this window.")
                : updates.nativeInstall && !updates.development ? "After a backup, yasbc replaces the config folder. You can cancel the automatic settings restore when YASB restarts."
                : "YASB will restart to install the update. Your files are backed up and config.yaml is preserved."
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
        heading: "Backups & migration"
        Detail { text: "Keep your settings when switching to yasbc, or recover a layout without changing the installed shell." }
        Raised {
            objectName: "open-backups"
            look: updates.look
            fill: updates.look.teal
            label: "Manage backups"
            enabled: !updates.busy
            onClicked: updates.settingsWindow.showSettingsPage(26)
        }
    }
}
