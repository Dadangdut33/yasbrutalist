import QtQuick
import "../../../BrutKit"

Rectangle {
    id: panel
    required property Look kit

    implicitHeight: content.implicitHeight + 24
    radius: 9
    color: kit.face
    border.width: 2
    border.color: kit.ink

    Column {
        id: content
        x: 12
        y: 12
        width: panel.width - 24
        spacing: 8

        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "After exporting, run these commands in PowerShell to apply the theme to Spotify."
            font: panel.kit.strongFont
            color: panel.kit.text
        }
        Row {
            width: parent.width
            spacing: 12

            TextEdit {
                id: commands
                objectName: "spicetify-commands"
                width: parent.width - copyButton.width - parent.spacing
                readOnly: true
                selectByMouse: true
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                text: "spicetify config current_theme Yasbrutalist\nspicetify apply"
                font.family: "Cascadia Mono"
                font.pixelSize: 12
                color: panel.kit.text
                Accessible.name: "Spicetify theme commands"
            }
            Raised {
                id: copyButton
                objectName: "spicetify-copy-commands"
                look: panel.kit
                anchors.verticalCenter: parent.verticalCenter
                fill: panel.kit.yellow
                label: feedback.running ? "Copied" : "Copy commands"
                onClicked: {
                    commands.selectAll()
                    commands.copy()
                    commands.deselect()
                    feedback.restart()
                }
                Timer { id: feedback; interval: 1800 }
            }
        }
    }
}
