pragma ComponentBehavior: Bound

import QtQuick
import ".."
import Yasb
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model
import "../ProcessData.js" as ProcessData

// Shell Updates page. All workers and progress state live in Shell.maintenance so
// switching Settings pages or closing the window never kills an active check or download.
Column {
    id: updates
    objectName: "updates-page"
    required property var settingsWindow
    required property Look look

    readonly property var svc: Shell.maintenance
    readonly property var inspector: svc.inspector
    readonly property var checker: svc.checker
    readonly property var worker: svc.updateWorker

    readonly property string repo: svc.repo
    readonly property string version: svc.version
    readonly property string channel: svc.channel
    readonly property string installSource: svc.installSource
    readonly property string installDir: svc.installDir
    readonly property string installedAt: svc.installedAt
    readonly property string revision: svc.revision
    readonly property bool installedNightly: svc.installedNightly
    readonly property string installedCommit: svc.installedCommit
    readonly property string message: svc.message
    readonly property bool nativeInstall: svc.nativeInstall
    readonly property bool hasYasbc: svc.hasYasbc
    readonly property string releaseNotes: svc.releaseNotes
    readonly property bool failed: svc.failed
    readonly property bool needsReload: svc.needsReload
    readonly property string operation: svc.operation
    readonly property bool development: svc.development
    readonly property bool busy: svc.updateBusy
    readonly property string build: svc.build
    readonly property bool checkout: svc.checkout
    readonly property var stableDiff: svc.stableDiff
    readonly property bool switchingToStable: svc.switchingToStable
    readonly property bool canInstall: svc.canInstall
    readonly property string installLabel: svc.installLabel
    readonly property string switchWarning: svc.switchWarning
    spacing: 16

    function selectChannel(value) { svc.selectChannel(value) }
    function checked(result) { svc.handleChecked(result) }

    function requestInstall() {
        if (!canInstall || busy || settingsWindow.hasChanges) return
        const label = installLabel
        const checkedChannel = channel
        const checkedRevision = revision
        const nativeUpdate = !development && (nativeInstall || hasYasbc)
        const explanation = nativeUpdate
            ? "Allow yasbc to install the addon from https://github.com/" + repo
                + "? It runs with your user rights and replaces the entire config folder after a backup. YASB will restart and keep your saved layout."
            : "Download the " + (development ? "nightly build" : "stable release")
            + " from GitHub and replace changed shell files in " + (installDir || "your YASB folder")
            + "? YASB will restart after the download. The installer backs up your files and keeps your settings."
        const body = switchingToStable ? switchWarning + "\n\n" + explanation : explanation
        settingsWindow.askConfirm(label + "?", body,
            label, () => {
                if (!canInstall || busy || settingsWindow.hasChanges || channel !== checkedChannel || revision !== checkedRevision) return
                if (!Shell.protectSettings(Shell.source, false)) { svc.failed = true; svc.message = Shell.settingsWarning; return }
                const args = ["-Channel", channel, "-Repo", repo, "-Revision", revision]
                if (nativeUpdate) args.push("-StarterBase64", ProcessData.toBase64Utf8(Model.normalize(Model.render(Model.defaults()))))
                svc.runUpdateWorker("update", args)
            })
    }

    function runWorker(action, args) { svc.runUpdateWorker(action, args) }

    Component.onCompleted: svc.inspectUpdates(false)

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
        badge: updates.svc.updateAvailable ? ("Update · " + updates.svc.availableLabel) : ("Installed  v" + updates.version)
        badgeFill: updates.svc.updateAvailable ? updates.look.green : updates.look.sky

        // Automatic update check toggle + check frequency (controls Yasbrutalist & YASB update_check)
        Rectangle {
            width: parent.width
            height: autoBoxCol.implicitHeight + 20
            radius: 10
            color: updates.look.inset
            border.width: 2; border.color: updates.look.ink

            Column {
                id: autoBoxCol
                x: 12; y: 10
                width: parent.width - 24
                spacing: 10

                Item {
                    width: parent.width
                    height: Math.max(autoCol.implicitHeight, 28)
                    Column {
                        id: autoCol
                        width: parent.width - 66
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Text {
                            text: "Check for updates automatically"
                            font: updates.look.strongFont; color: updates.look.text
                        }
                        Text {
                            width: parent.width; wrapMode: Text.WordWrap
                            text: "Checks GitHub on your installed channel (" + (updates.installedNightly ? "Nightly" : "Stable") + ") and sends a notification when a newer build is ready."
                            font: updates.look.smallFont; color: updates.look.secondary
                        }
                    }
                    BrutSwitch {
                        objectName: "updates-auto-check"
                        look: updates.look
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        activeFocusOnTab: true
                        Accessible.name: "Check for updates automatically"
                        checked: updates.settingsWindow?.draft?.autoUpdateCheck !== false
                        Keys.onSpacePressed: clicked()
                        onClicked: updates.settingsWindow.setValue(updates.settingsWindow.draft, "autoUpdateCheck", !checked)
                    }
                }

                Column {
                    objectName: "updates-auto-interval-box"
                    visible: updates.settingsWindow?.draft?.autoUpdateCheck !== false
                    width: parent.width
                    spacing: 10
                    Rectangle { width: parent.width; height: 1.5; color: updates.look.ink; opacity: 0.16 }

                    Item {
                        width: parent.width
                        height: Math.max(startupCol.implicitHeight, 26)
                        Column {
                            id: startupCol
                            width: parent.width - 66
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Text {
                                text: "Check on startup"
                                font: updates.look.strongFont; color: updates.look.text
                            }
                            Text {
                                width: parent.width; wrapMode: Text.WordWrap
                                text: "Run an update check shortly after YASB starts."
                                font: updates.look.smallFont; color: updates.look.secondary
                            }
                        }
                        BrutSwitch {
                            objectName: "updates-auto-startup"
                            look: updates.look
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            activeFocusOnTab: true
                            Accessible.name: "Check for updates on startup"
                            checked: Model.autoUpdateOnStartup(updates.settingsWindow?.draft)
                            Keys.onSpacePressed: clicked()
                            onClicked: updates.settingsWindow.setValue(updates.settingsWindow.draft, "autoUpdateOnStartup", !checked)
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: 6
                        Text {
                            text: "Check periodically while running"
                            font: updates.look.strongFont; color: updates.look.text
                        }
                        Flow {
                            width: parent.width; spacing: 8
                            Repeater {
                                model: Model.updateCheckIntervals
                                delegate: Raised {
                                    required property var modelData
                                    objectName: "updates-auto-interval-" + modelData.hours
                                    look: updates.look; height: 30
                                    label: modelData.label
                                    fill: Model.autoUpdateIntervalHours(updates.settingsWindow?.draft) === modelData.hours
                                        ? updates.look.yellow : updates.look.paper
                                    onClicked: updates.settingsWindow.setValue(updates.settingsWindow.draft, "autoUpdateIntervalHours", modelData.hours)
                                }
                            }
                        }
                    }
                }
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
            progress: updates.svc.updateProgress
            title: updates.svc.updateStep || (updates.checker.running ? "Checking GitHub for updates…"
                : updates.inspector.running ? "Inspecting local installation & backups…"
                : updates.operation === "update" ? ("Installing " + updates.build + "…")
                : "Working…")
            detail: updates.svc.updateDetail || (updates.checker.running ? ("Querying " + updates.repo + " (" + (updates.development ? "nightly branch" : "latest stable release") + ")")
                : updates.inspector.running ? "Reading installed version, manifest, and ~/.config/yasb-backups"
                : updates.message)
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
                label: updates.checker.running ? "Checking GitHub…" : updates.revision ? "Check again"
                    : updates.development ? "Check nightly build" : "Check stable releases"
                look: updates.look; height: 36
                fill: updates.canInstall ? updates.look.paper : updates.look.green
                enabled: !updates.busy
                onClicked: updates.svc.checkUpdates()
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
                : (!updates.development && (updates.nativeInstall || updates.hasYasbc)) ? "After a backup, yasbc installs the published Stable addon and restores your saved layout when YASB restarts."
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
