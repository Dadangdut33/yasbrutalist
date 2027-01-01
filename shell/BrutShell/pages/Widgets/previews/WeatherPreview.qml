pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

GridLayout {
    required property var preview
    columns: preview.vertical ? 1 : 3
    rowSpacing: 2; columnSpacing: 5
    Image {
        visible: preview.opt("showIcon", true)
        Layout.alignment: Qt.AlignCenter
        Layout.preferredWidth: preview.vertical ? 16 : 18
        Layout.preferredHeight: preview.vertical ? 16 : 18
        sourceSize: Qt.size(36, 36)
        source: Qt.resolvedUrl("../../../../../widgets/BrutClock/icons/sunny-day.svg")
    }
    Text {
        visible: preview.opt("showTemp", true) || !preview.opt("showIcon", true)
        Layout.alignment: Qt.AlignCenter
        text: preview.opt("units", "metric") === "imperial" ? "72°" : "22°"
        font.family: "Segoe UI"; font.pixelSize: preview.vertical ? 10 : 12; font.weight: Font.Bold
        color: preview.chipFg
    }
    Text {
        visible: !preview.vertical && preview.opt("showCondition", false)
        Layout.alignment: Qt.AlignCenter
        text: "Sunny"
        font: preview.kit.smallFont; color: preview.chipFg; opacity: 0.85
    }
}
