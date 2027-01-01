pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

GridLayout {
    required property var preview
    columns: preview.vertical ? 1 : 3
    rowSpacing: 2; columnSpacing: 5
    readonly property string sampleLabel: preview.widgetName === "FileShelf" ? "Files"
        : preview.widgetName === "ClipboardPlus" ? "Clip+" : ""
    readonly property string sampleCount: preview.widgetName === "Clipboard" || preview.widgetName === "ClipboardPlus" ? "12"
        : preview.widgetName === "Notes" ? "4"
        : preview.widgetName === "Tasks" ? "5"
        : preview.widgetName === "FileShelf" ? "18"
        : "7"
    readonly property bool showLbl: !preview.vertical && ((preview.widgetName === "FileShelf" && !!preview.opt("showLabel", true))
        || (preview.widgetName === "ClipboardPlus" && !!preview.opt("showLabel", false)))
    readonly property bool showCountVal: !!preview.opt("showCount", true)

    Text {
        Layout.alignment: Qt.AlignCenter
        text: preview.meta.icon
        font.family: preview.kit.iconFont.family; font.pixelSize: preview.iconPx
        color: preview.chipFg
    }
    Text {
        visible: parent.showLbl || parent.showCountVal || (preview.widgetName === "RecycleBin" && !preview.vertical && !!preview.opt("showSize", false))
        Layout.alignment: Qt.AlignCenter
        text: {
            const parts = []
            if (parent.showLbl) parts.push(parent.sampleLabel)
            if (parent.showCountVal) parts.push(parent.sampleCount)
            if (preview.widgetName === "RecycleBin" && !preview.vertical && !!preview.opt("showSize", false)) parts.push("48 MB")
            return parts.join(" · ")
        }
        font.family: "Segoe UI"; font.pixelSize: preview.vertical ? 10 : 11; font.weight: Font.Bold
        color: preview.chipFg
    }
    Text {
        visible: preview.widgetName === "Tasks" && !preview.vertical && !!preview.opt("showPomodoro", false)
        Layout.alignment: Qt.AlignCenter
        text: "25:00"
        font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
        color: preview.chipFg
    }
}
