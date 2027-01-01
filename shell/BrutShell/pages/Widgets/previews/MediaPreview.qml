pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../../BrutSkin"

Item {
    required property var preview
    implicitWidth: mGrid.implicitWidth
    implicitHeight: mGrid.implicitHeight + (preview.opt("showProgress", false) ? 4 : 0)
    GridLayout {
        id: mGrid
        anchors.horizontalCenter: parent.horizontalCenter
        columns: preview.vertical ? 1 : 3
        rowSpacing: 3; columnSpacing: 6
        Rectangle {
            visible: preview.opt("showThumbnail", true)
            Layout.alignment: Qt.AlignCenter
            Layout.preferredWidth: 18; Layout.preferredHeight: 18; radius: 9
            color: preview.kit.yellow; border.width: 1; border.color: preview.kit.ink
            Text {
                anchors.centerIn: parent; text: "\ue8d6"
                font.family: preview.kit.iconFont.family; font.pixelSize: 10
                color: Skin.readable(parent.color, preview.kit.onFill)
            }
        }
        Text {
            visible: (!preview.vertical || preview.opt("verticalTitle", false)) && (preview.opt("showTitle", true) || preview.opt("showArtist", true))
            Layout.alignment: Qt.AlignCenter
            text: {
                if (preview.vertical) return "M83"
                const t = preview.opt("showTitle", true)
                const a = preview.opt("showArtist", true)
                if (t && a) return preview.compact ? "Midnight City" : "Midnight City · M83"
                return t ? "Midnight City" : "M83"
            }
            font.family: "Segoe UI"; font.pixelSize: preview.vertical ? 9 : 11; font.weight: Font.Bold
            color: preview.chipFg
        }
        GridLayout {
            visible: preview.opt("controls", "play") !== "none"
            Layout.alignment: Qt.AlignCenter
            columns: preview.vertical ? 1 : 3
            rowSpacing: 2; columnSpacing: 4
            Text { visible: preview.opt("controls", "play") === "all"; Layout.alignment: Qt.AlignCenter; text: "\uf8ac"; font.family: preview.kit.iconFont.family; font.pixelSize: 10; color: preview.chipFg }
            Text { Layout.alignment: Qt.AlignCenter; text: "\uf8ae"; font.family: preview.kit.iconFont.family; font.pixelSize: 11; color: preview.chipFg }
            Text { visible: preview.opt("controls", "play") === "all"; Layout.alignment: Qt.AlignCenter; text: "\uf8ad"; font.family: preview.kit.iconFont.family; font.pixelSize: 10; color: preview.chipFg }
        }
    }
    Rectangle {
        visible: preview.opt("showProgress", false)
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 2; radius: 1; color: Qt.alpha(preview.chipFg, 0.25)
        Rectangle { width: parent.width * 0.62; height: parent.height; radius: 1; color: preview.chipFg }
    }
}
