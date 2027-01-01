pragma ComponentBehavior: Bound
import QtQuick
import "../../Model.js" as Model

TileContent {
    id: tile
    property date now: new Date()
    Timer {
        objectName: "desktop-text-clock"
        running: tile.spec.kind !== "Note" || !!tile.spec.captionFormat
        interval: 1000
        repeat: true
        onTriggered: tile.now = new Date()
    }

    Text {
        id: caption
        x: 16
        y: 12
        objectName: "desktop-heading"
        width: parent.width - 32
        textFormat: Text.PlainText
        elide: Text.ElideRight
        visible: text !== ""
        text: {
            const cap = Model.desktopCaption(tile.spec)
            if (!cap) return ""
            if (tile.spec.kind === "Note") return String(cap).replace(/^'(.*)'$/, "$1")
            return Qt.formatDateTime(tile.now, cap)
        }
        font.pixelSize: 14 * tile.factor
        font.bold: true
        font.letterSpacing: 1
        color: tile.fgColor
    }
    Text {
        anchors { top: caption.visible ? caption.bottom : parent.top; bottom: parent.bottom; left: parent.left; right: parent.right; margins: 14 }
        objectName: "desktop-value"
        text: tile.spec.kind === "Note" ? tile.spec.text : Qt.formatDateTime(tile.now, Model.desktopFormat(tile.spec))
        textFormat: Text.PlainText
        wrapMode: tile.spec.kind === "Note" ? Text.Wrap : Text.NoWrap
        elide: Text.ElideRight
        font.pixelSize: (tile.spec.kind === "Note" ? 20 : 54) * tile.factor
        font.weight: Font.Black
        fontSizeMode: Text.Fit
        color: tile.fgColor
    }
}
