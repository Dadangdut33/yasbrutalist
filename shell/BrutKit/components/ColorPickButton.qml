pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import "../../BrutSkin"

// Clickable neo-brutalist color swatch that opens a native ColorDialog for custom hex picking.
AbstractButton {
    id: btn

    required property Look look
    property color currentColor: look.accent
    property string dialogTitle: "Choose color"
    property int swatchSize: 30
    signal picked(string hex)
    signal dialogOpened()
    signal dialogClosed()

    width: swatchSize
    height: swatchSize
    padding: 0
    hoverEnabled: true
    Accessible.name: dialogTitle
    ToolTip.visible: hovered
    ToolTip.text: "Pick custom color"
    ToolTip.delay: 250

    onClicked: {
        dlg.selectedColor = currentColor
        btn.dialogOpened()
        dlg.open()
    }

    ColorDialog {
        id: dlg
        title: btn.dialogTitle
        onAccepted: {
            const c = selectedColor
            const hex = "#" + [c.r, c.g, c.b]
                .map(v => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).padStart(2, "0"))
                .join("").toUpperCase()
            btn.picked(hex)
            btn.dialogClosed()
        }
        onRejected: btn.dialogClosed()
    }

    background: Rectangle {
        radius: Math.max(5, Math.round(btn.swatchSize * 0.22))
        color: btn.currentColor
        border.color: btn.look.ink
        border.width: btn.hovered || btn.activeFocus ? 3 : 2
    }

    contentItem: Item {
        Text {
            anchors.centerIn: parent
            text: "\uef3c"
            font.family: btn.look.iconFont.family
            font.pixelSize: Math.max(10, Math.round(btn.swatchSize * 0.44))
            color: Skin.chipText(btn.currentColor)
            opacity: btn.hovered ? 1.0 : 0.72
        }
    }
}
