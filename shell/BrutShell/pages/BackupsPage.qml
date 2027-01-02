pragma ComponentBehavior: Bound

import QtQuick
import ".."
import Yasb
import "../../BrutKit"
import "../Model.js" as Model

// Backups & recovery page. Workers and progress state live in Shell.maintenance so
// switching Settings pages or closing the window never interrupts an active backup or restore.
Column {
    id: page
    objectName: "backups-page"
    required property var settingsWindow
    required property Look look
    spacing: 16

    readonly property var svc: Shell.maintenance
    readonly property var worker: svc.backupWorker
    readonly property var snapshots: svc.snapshots
    readonly property string folder: svc.backupFolder
    readonly property bool hasYasbc: svc.hasYasbc
    readonly property bool nativeInstall: svc.backupNativeInstall
    readonly property bool failed: svc.backupFailed
    readonly property string notice: svc.backupNotice
    readonly property string action: svc.backupAction
    readonly property bool reloadRequired: svc.backupReloadRequired
    property int pageIndex: 0
    readonly property int pageSize: 6
    readonly property int pageCount: Math.max(1, Math.ceil(snapshots.length / pageSize))
    readonly property var visibleRows: snapshots.slice(pageIndex * pageSize, (pageIndex + 1) * pageSize)
    readonly property bool busy: svc.backupBusy
    readonly property bool canRestore: !busy && !settingsWindow.hasChanges && !reloadRequired
    readonly property string copyPath: String(FileStore.resolve(Shell.settingsFile) || Shell.settingsFile)
    readonly property bool hasCopy: !!Model.parse(Shell.protectedSettings)
    readonly property var lastTransfer: {
        try { return JSON.parse(FileStore.read(Shell.transferFile) || "{}") } catch (_) { return {} }
    }

    onPageCountChanged: if (pageIndex >= pageCount) pageIndex = Math.max(0, pageCount - 1)

    function run(operation, args) {
        if (operation === "restore" || operation === "backup") pageIndex = 0
        svc.runBackup(operation, args)
    }

    function summary(entry) {
        const layout = entry.starter ? "Starter layout" : entry.barCount ? entry.barCount + (entry.barCount === 1 ? " bar" : " bars") : ""
        return [entry.date, entry.isZip ? "ZIP" : entry.kind, layout, entry.fileCount + " files"].filter(Boolean).join("  ·  ")
    }

    function reportError(reason) { svc.reportBackupError(reason) }
    function importSettings(text) { svc.importSettings(text, settingsWindow) }
    function complete(result) {
        svc.completeBackup(result, settingsWindow)
        pageIndex = Math.min(pageIndex, pageCount - 1)
    }

    function confirmRestore(row, mode) {
        if (!canRestore) return
        const settings = mode === "settings"
        const label = settings ? "Restore settings" : mode === "full" ? "Restore files and settings" : "Restore files"
        const explanation = settings ? "Import only your saved layout and preferences. The installed shell stays in place. The current config is backed up first."
            : (mode === "full" ? "Replace the saved files and config.yaml." : "Replace the saved files and keep your current config.yaml.")
              + " A safety snapshot is created first. Extra files are left in place."
        const name = row?.name || ""
        settingsWindow.askConfirm(label + "?", explanation + "\n\nFrom " + (name || copyPath), label, () => {
            if (!name) return importSettings(Shell.protectedSettings)
            const args = ["-Revision", name]
            if (mode === "full") args.push("-IncludeConfig")
            run(settings ? "readSettings" : "restore", args)
        })
    }

    Component.onCompleted: svc.ensureBackupsLoaded()

    component Panel: Rectangle {
        id: box
        default property alias contents: inside.data
        width: page.width
        implicitHeight: inside.implicitHeight + 32
        border.width: 2
        border.color: page.look.ink
        color: page.look.face
        radius: 14
        Column {
            id: inside
            x: 16; y: 16
            width: box.width - 32
            spacing: 12
        }
    }
    component Note: Text {
        width: parent.width
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        font: page.look.strongFont
        color: page.look.text
    }
    component Button: Raised { look: page.look; height: 32; enabled: !page.busy }

    Panel {
        Row {
            width: parent.width
            spacing: 10
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Saved settings"; font: page.look.titleFont; color: page.look.text }
            Tag {
                look: page.look
                label: Shell.recoveryAvailable ? "Ready to recover" : page.hasCopy ? "Saved locally" : "No copy yet"
                fill: Shell.recoveryAvailable ? page.look.yellow : page.hasCopy ? page.look.green : page.look.inset
            }
        }
        Note {
            text: Shell.recoveryAvailable ? "YASB is using the starter layout. Recover your previous settings below or keep the new layout."
                : "Your bars, widgets and preferences are saved outside the install folder. Applying changes updates this copy. Restore settings from a snapshot below to keep your installed version."
        }
        Note { text: page.copyPath; font: page.look.smallFont; color: page.look.secondary }
        Flow {
            width: parent.width; spacing: 10
            Button {
                objectName: "recover-settings"
                label: "Restore saved settings"
                fill: page.look.green
                enabled: page.canRestore && page.hasCopy && Model.normalize(Shell.protectedSettings) !== Model.normalize(Shell.source)
                onClicked: page.confirmRestore(null, "settings")
            }
            Button {
                objectName: "save-settings-copy"
                label: Shell.recoveryAvailable ? "Keep starter layout" : "Save current copy"
                enabled: page.canRestore && !!Shell.state
                onClicked: page.settingsWindow.askConfirm("Save current settings?", "Overwrite the separate settings copy with your applied configuration?", "Save copy", () => {
                    if (!Shell.protectSettings(Shell.source, true)) page.reportError(Shell.settingsWarning)
                    else { page.svc.backupFailed = false; page.svc.backupNotice = "Saved and verified the current settings." }
                })
            }
            Button { label: "Open data folder"; onClicked: Shell.openLocalPath(page.copyPath.replace(/[\\/][^\\/]+$/, "")) }
        }
        Note { visible: !!Shell.settingsWarning; text: Shell.settingsWarning }
        Note {
            visible: page.hasYasbc
            text: page.nativeInstall ? "Installed with yasbc. Use Updates to check for new versions."
                : "Switching from a manual install? Move to the published yasbc addon with a full backup and keep your applied settings."
        }
        Button {
            objectName: "migrate-yasbc"
            visible: page.hasYasbc && !page.nativeInstall
            enabled: page.canRestore && !!Shell.state && !Shell.recoveryAvailable
            label: "Migrate to yasbc…"
            fill: page.look.sky
            onClicked: page.settingsWindow.askConfirm("Switch to the published addon?",
                "Allow yasbc to install github.com/Dadangdut33/yasbrutalist with your user rights? This stops YASB and replaces the whole config folder after a backup. Your settings will be restored before YASB restarts.",
                "Back up and migrate", () => {
                    if (Shell.protectSettings(Shell.source, true)) page.run("migrate")
                    else page.reportError(Shell.settingsWarning)
                })
        }
        Note { visible: !!page.lastTransfer.message; text: page.lastTransfer.message || "" }
    }

    Panel {
        Row {
            spacing: 10
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Backup history"; font: page.look.titleFont; color: page.look.text }
            Tag { look: page.look; label: page.snapshots.length + " snapshots"; fill: page.look.sky }
        }
        Flow {
            width: parent.width; spacing: 10
            Button { objectName: "updates-backup-now"; label: "Create backup"; fill: page.look.yellow; onClicked: page.run("backup") }
            Button { label: "Refresh"; onClicked: { page.svc.backupNotice = ""; page.run("inspect") } }
            Button { label: "Open backup folder"; enabled: !!page.folder; onClicked: Shell.openLocalPath(page.folder) }
            Button {
                visible: page.reloadRequired
                enabled: !page.busy && !page.settingsWindow.hasChanges
                label: "Reload YASB"
                fill: page.look.green
                onClicked: page.run("reload")
            }
        }
        LoadingBanner {
            objectName: "backups-loading-banner"
            visible: page.busy
            look: page.look
            tone: page.look.teal
            progress: page.svc.backupProgress
            title: page.svc.backupStep || (page.action === "inspect" ? "Reading backups…" : "Working on your backup…")
            detail: page.svc.backupDetail
        }
        Note {
            objectName: "backup-result"
            visible: !page.busy && !!text
            text: page.settingsWindow.hasChanges ? "Save or discard your edits before restoring or migrating."
                : page.notice || (!page.snapshots.length ? "No backups yet. Create one to save the current installation." : "")
            color: page.failed ? page.look.text : page.look.secondary
        }
        Row {
            width: parent.width
            spacing: 8
            visible: page.snapshots.length > 0
            Text {
                width: parent.width - 226
                anchors.verticalCenter: parent.verticalCenter
                font: page.look.strongFont; color: page.look.text
                text: "Newest first  ·  Page " + (page.pageIndex + 1) + " of " + page.pageCount
            }
            Button { objectName: "backups-prev"; width: 100; label: "Previous"; enabled: page.pageIndex > 0 && !page.busy; onClicked: page.pageIndex-- }
            Button { objectName: "backups-next"; width: 100; label: "Next"; enabled: page.pageIndex + 1 < page.pageCount && !page.busy; onClicked: page.pageIndex++ }
        }
        Repeater {
            model: page.visibleRows
            Rectangle {
                id: row
                required property var modelData
                required property int index
                objectName: "updates-backup-row-" + index
                width: parent.width
                height: 72
                color: page.look.inset
                border.width: 2; border.color: page.look.ink
                radius: 9
                Column {
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - actions.width - 34
                    spacing: 3
                    Note { text: page.summary(row.modelData); elide: Text.ElideRight; wrapMode: Text.NoWrap }
                    Note { text: row.modelData.issue || row.modelData.name; elide: Text.ElideMiddle; wrapMode: Text.NoWrap; font: page.look.smallFont; color: page.look.secondary }
                }
                Row {
                    id: actions
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    spacing: 8
                    visible: !row.modelData.issue
                    Button {
                        objectName: "restore-settings-" + row.index
                        visible: !!row.modelData.hasSettings
                        enabled: page.canRestore
                        label: "Settings only"
                        fill: page.look.green
                        onClicked: page.confirmRestore(row.modelData, "settings")
                    }
                    Button {
                        objectName: "updates-restore-shell-" + row.index
                        visible: !!row.modelData.hasShell
                        enabled: page.canRestore
                        label: "Files only"
                        onClicked: page.confirmRestore(row.modelData, "files")
                    }
                    Button {
                        objectName: "updates-restore-all-" + row.index
                        visible: !!row.modelData.hasConfig
                        enabled: page.canRestore
                        label: "Full restore"
                        fill: page.look.coral
                        onClicked: page.confirmRestore(row.modelData, "full")
                    }
                }
            }
        }
    }
}
