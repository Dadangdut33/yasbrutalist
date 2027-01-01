pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import "../.."
import "../../../BrutKit"
import "../../../BrutSkin"
import "../../Model.js" as Model

Item {
    id: banner
    objectName: "saved-settings-prompt"
    required property Look kit
    required property bool shown
    signal done(bool restored)
    property int seconds: 30
    property string problem: ""
    property bool finished: false
    property string initialConfig: ""
    property string saved: ""
    implicitHeight: box.height + 16

    Component.onCompleted: {
        initialConfig = Shell.source
        saved = Shell.protectedSettings
    }
    function restore() {
        if (finished || !shown) return
        const draft = Model.parse(saved)
        if (!Shell.recoveryAvailable || !draft || FileStore.read(Shell.settingsFile) !== saved
                || Shell.source !== initialConfig || Shell.editor?.hasChanges || Shell.desktopEditor?.visible) {
            problem = "Settings changed. Review your saved copy in Settings → Backups."
            return
        }
        problem = Shell.save(draft, initialConfig)
        if (problem) return
        finished = true
        if (Shell.editor) Shell.editor.reloadFile()
        done(true)
    }

    Timer {
        interval: 1000
        repeat: true
        running: banner.shown && !banner.finished && !banner.problem
        onTriggered: if (--banner.seconds <= 0) banner.restore()
    }

    Rectangle {
        id: box
        y: 12
        width: parent.width
        height: content.implicitHeight + 28
        color: banner.kit.yellow
        border.width: 3
        border.color: banner.kit.ink
        radius: 12
        readonly property color ink: Skin.readable(color, banner.kit.onFill)

        Column {
            id: content
            x: 16; y: 14
            width: parent.width - 32
            spacing: 8
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: banner.problem ? "Automatic restore paused" : "Restoring your saved settings in " + banner.seconds + "s"
                font: banner.kit.titleFont
                color: box.ink
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: banner.problem || "The update loaded the starter layout. Your saved bars, widgets and preferences will return automatically. Cancel to keep the starter layout."
                font: banner.kit.strongFont
                color: box.ink
            }
            Rectangle {
                width: parent.width; height: 6; radius: 3
                color: Qt.alpha(box.ink, 0.2)
                Rectangle {
                    width: parent.width * Math.max(0, banner.seconds) / 30
                    height: parent.height; radius: 3; color: box.ink
                }
            }
            Row {
                spacing: 12
                Raised {
                    objectName: "restore-now"
                    look: banner.kit
                    label: banner.problem ? "Retry" : "Restore now"
                    fill: banner.kit.green
                    onClicked: banner.restore()
                }
                Raised {
                    objectName: "restore-cancel"
                    look: banner.kit
                    label: "Cancel restore"
                    fill: banner.kit.face
                    onClicked: { banner.finished = true; banner.done(false) }
                }
            }
        }
    }
}
