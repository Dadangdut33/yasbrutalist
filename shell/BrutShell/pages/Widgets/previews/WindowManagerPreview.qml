pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../../BrutSkin"

GridLayout {
    required property var preview
    columns: preview.vertical ? 1 : 3
    rowSpacing: 3; columnSpacing: 5
    Item {
        Layout.alignment: Qt.AlignCenter
        readonly property int sz: Math.max(14, Math.min(20, Number(preview.opt("iconSize", 18)) || 18))
        Layout.preferredWidth: sz; Layout.preferredHeight: sz
        Rectangle { x: 0; y: 0; width: Math.floor(parent.width * 0.48); height: parent.height; radius: 2; color: preview.chipFg }
        Rectangle { x: Math.ceil(parent.width * 0.56); y: 0; width: Math.floor(parent.width * 0.44); height: Math.floor(parent.height * 0.46); radius: 2; color: preview.chipFg; opacity: 0.7 }
        Rectangle { x: Math.ceil(parent.width * 0.56); y: Math.ceil(parent.height * 0.54); width: Math.floor(parent.width * 0.44); height: Math.floor(parent.height * 0.46); radius: 2; color: preview.chipFg; opacity: 0.45 }
    }
    Text {
        visible: !preview.vertical && !!preview.opt("showLabel", false)
        Layout.alignment: Qt.AlignCenter
        text: preview.widgetName === "KomorebiControl" ? "BSP"
            : preview.widgetName === "MotionWmControl" ? "Scroll" : "H-Split"
        font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: preview.chipFg
    }
    Rectangle {
        visible: preview.widgetName === "GlazeWmControl" && !!preview.opt("showBindingMode", true)
        Layout.alignment: Qt.AlignCenter
        Layout.preferredHeight: 15; Layout.preferredWidth: preview.vertical ? 22 : 34; radius: 4
        color: preview.kit.yellow; border.width: 1; border.color: preview.kit.ink
        Text { anchors.centerIn: parent; text: preview.vertical ? "T" : "TILE"; font.pixelSize: 8; font.weight: Font.Black; color: Skin.readable(parent.color, preview.kit.onFill) }
    }
}
