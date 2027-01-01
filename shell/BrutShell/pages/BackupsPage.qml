pragma ComponentBehavior: Bound

import QtQuick
import ".."
import Yasb
import "../../BrutKit"
import "../Model.js" as Model
import "../ProcessData.js" as ProcessData

Column {
    id: page
    objectName: "backups-page"
    required property var settingsWindow
    required property Look look
    spacing: 16

    property var snapshots: []
    property string folder: ""
    property bool hasYasbc: false
    property bool nativeInstall: false
    property bool failed: false
    property string notice: ""
    property string action: ""
    property bool reloadRequired: false
    property int pageIndex: 0
    readonly property int pageSize: 6
    readonly property int pageCount: Math.max(1, Math.ceil(snapshots.length / pageSize))
    readonly property var visibleRows: snapshots.slice(pageIndex * pageSize, (pageIndex + 1) * pageSize)
    readonly property bool busy: worker.running
    readonly property bool canRestore: !busy && !settingsWindow.hasChanges && !reloadRequired
    readonly property string copyPath: String(FileStore.resolve(Shell.settingsFile) || Shell.settingsFile)
    readonly property bool hasCopy: !!Model.parse(Shell.protectedSettings)
    readonly property var lastTransfer: {
        try { return JSON.parse(FileStore.read(Shell.transferFile) || "{}") } catch (_) { return {} }
    }

    function run(operation, args) {
        if (busy) return
        action = operation
        failed = false
        if (operation !== "inspect") notice = ""
        if (operation === "inspect")
            args = ["-StarterBase64", ProcessData.toBase64Utf8(Model.normalize(Model.render(Model.defaults())))]
        worker.command = ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                          "-File", Shell.updaterScript, "-Action", operation].concat(args || [])
        worker.run()
    }

    function summary(entry) {
        const layout = entry.starter ? "Starter layout" : entry.barCount ? entry.barCount + (entry.barCount === 1 ? " bar" : " bars") : ""
        return [entry.date, entry.isZip ? "ZIP" : entry.kind, layout, entry.fileCount + " files"].filter(Boolean).join("  ·  ")
    }

    function reportError(reason) {
        failed = true
        notice = reason || "The operation failed. Check the backup folder and try again."
    }

    function importSettings(text) {
        if (settingsWindow.hasChanges) return reportError("Save or discard pending edits before restoring.")
        failed = false
        const saved = Model.parse(text || "")
        if (!saved) return reportError("These settings are unreadable or incompatible. Your current settings are unchanged.")
        if (Model.normalize(Model.render(saved)) === Model.normalize(Shell.source)) {
            notice = "These settings already match your current layout."
            return
        }
        const error = Shell.save(saved, settingsWindow.baseline)
        if (error) return reportError(error)
        settingsWindow.reloadFile()
        failed = !!Shell.settingsWarning
        notice = Shell.settingsWarning || "Settings restored. Your previous layout is in config.yaml.bak."
    }

    function complete(result) {
        if (!result?.ok) return reportError(result?.error)
        if (action === "inspect") {
            folder = result.backupDir || ""
            hasYasbc = !!result.hasYasbc
            nativeInstall = !!result.nativeInstall
            snapshots = ProcessData.toList(result.backups)
            pageIndex = Math.min(pageIndex, pageCount - 1)
            return
        }
        if (action === "readSettings") return importSettings(result.configText)
        notice = result.message || ""
        if (action === "restore" && result.restoredFiles) {
            reloadRequired = true
            if (result.configRestored) {
                Shell.refreshSource()
                if (Shell.state) {
                    Shell.protectSettings(Shell.source, true)
                    settingsWindow.reloadFile()
                }
            }
        }
        if (action === "restore" || action === "backup") {
            pageIndex = 0
            Qt.callLater(() => run("inspect"))
        }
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

    Component.onCompleted: run("inspect")
    Process {
        id: worker
        objectName: "backup-worker"
        format: "json"
        timeout: 120000
        onFinished: page.complete(data)
        onFailed: reason => page.reportError(reason)
    }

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
                    else { page.failed = false; page.notice = "Saved and verified the current settings." }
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
                "This saves a snapshot, stops YASB and replaces the installation with the published GitHub version. Local code changes and extra files stay in the backup. Your config.yaml will be restored before YASB starts again.",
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
            Button { label: "Refresh"; onClicked: { page.notice = ""; page.run("inspect") } }
            Button { label: "Open backup folder"; enabled: !!page.folder; onClicked: Shell.openLocalPath(page.folder) }
            Button {
                visible: page.reloadRequired
                enabled: !page.busy && !page.settingsWindow.hasChanges
                label: "Reload YASB"
                fill: page.look.green
                onClicked: page.run("reload")
            }
        }
        Note {
            objectName: "backup-result"
            visible: !!text
            text: page.busy ? (page.action === "inspect" ? "Reading backups…" : "Working on your backup…")
                : page.settingsWindow.hasChanges ? "Save or discard your edits before restoring or migrating."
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
