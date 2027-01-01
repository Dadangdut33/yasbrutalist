import QtQuick
import QtQuick.Templates as T
import "../../BrutKit"

// Non-interactive uppercase section label inside BrutMenu to group related actions clearly.
// Inherits MenuItem (disabled) instead of MenuSeparator so a leading header at index 0 is never auto-hidden.
T.MenuItem {
    id: header

    required property Look look
    property string title: ""
    property bool divider: true

    enabled: false
    hoverEnabled: false
    focusPolicy: Qt.NoFocus
    implicitWidth: 210
    implicitHeight: (divider ? 11 : 4) + labelText.implicitHeight + 4
    padding: 0
    topPadding: divider ? 6 : 2
    bottomPadding: 2
    background: null

    contentItem: Column {
        spacing: 4

        Rectangle {
            visible: header.divider
            width: parent.width - 8
            x: 4
            height: 2
            radius: 1
            color: header.look.ink
            opacity: 0.16
        }

        Text {
            id: labelText
            leftPadding: 10
            text: header.title.toUpperCase()
            font.family: "Segoe UI"
            font.pixelSize: 10
            font.weight: Font.Black
            font.letterSpacing: 1.1
            color: header.look.secondary
        }
    }
}
