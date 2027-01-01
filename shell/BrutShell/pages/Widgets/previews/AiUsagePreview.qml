pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

GridLayout {
    required property var preview
    columns: preview.vertical ? 1 : 4
    rowSpacing: 2; columnSpacing: 5
    readonly property string mode: String(preview.opt("viewMode", "bars"))
    Text {
        Layout.alignment: Qt.AlignCenter
        text: "\ue99a"
        font.family: preview.kit.iconFont.family; font.pixelSize: preview.iconPx
        color: preview.chipFg
    }
    Text {
        visible: !preview.vertical && parent.mode === "bars"
        Layout.alignment: Qt.AlignCenter
        text: "CDX"
        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
        color: preview.chipFg
    }
    Rectangle {
        visible: parent.mode === "bars"
        Layout.alignment: Qt.AlignCenter
        width: preview.vertical ? 20 : 28; height: preview.vertical ? 4 : 8; radius: preview.vertical ? 2 : 4
        color: preview.kit.inset; border.width: 1; border.color: preview.kit.ink
        clip: true
        Rectangle { width: Math.round(parent.width * 0.64); height: parent.height; color: preview.kit.green }
    }
    Text {
        visible: parent.mode !== "icon"
        Layout.alignment: Qt.AlignCenter
        text: preview.vertical ? "64%" : (parent.mode === "summary" ? "CDX 64% · AGY 42" : "64%")
        font.family: "Segoe UI"; font.pixelSize: preview.vertical ? 9 : 11; font.weight: Font.Black
        color: preview.chipFg
    }
}
