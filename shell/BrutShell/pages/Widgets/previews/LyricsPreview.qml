pragma ComponentBehavior: Bound
import QtQuick

Item {
    required property var preview
    implicitWidth: lyrRow.implicitWidth
    implicitHeight: preview.vertical ? 18 : 22
    Row {
        id: lyrRow
        anchors.centerIn: parent
        spacing: 5
        Text {
            visible: preview.vertical || preview.opt("showIcon", true)
            anchors.verticalCenter: parent.verticalCenter
            text: "\ue8d6"
            font.family: preview.kit.iconFont.family; font.pixelSize: preview.iconPx
            color: preview.chipFg
        }
        Text {
            visible: !preview.vertical
            anchors.verticalCenter: parent.verticalCenter
            text: preview.compact ? "Waiting in a car…" : "♪ Waiting in a car…"
            font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
            color: preview.chipFg
        }
    }
    Rectangle {
        visible: !preview.vertical && preview.opt("showProgress", true)
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 2; radius: 1; color: Qt.alpha(preview.chipFg, 0.25)
        Rectangle { width: parent.width * 0.55; height: parent.height; radius: 1; color: preview.chipFg }
    }
}
