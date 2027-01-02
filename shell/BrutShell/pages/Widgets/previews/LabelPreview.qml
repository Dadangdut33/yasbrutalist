pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../Model.js" as Model

GridLayout {
    required property var preview
    columns: preview.vertical ? 1 : 2
    rowSpacing: 2; columnSpacing: 5
    readonly property bool hasShowLabel: preview.defaults && preview.defaults.showLabel !== undefined
    readonly property bool showLbl: !preview.vertical && hasShowLabel && !!preview.opt("showLabel", true)
    readonly property string sampleText: preview.widgetName === "PowerPlan" ? "Balanced"
        : preview.widgetName === "Bluetooth" ? "Headphones"
        : preview.widgetName === "Display" ? "Extend"
        : preview.widgetName === "Accessibility" ? "Access"
        : preview.widgetName === "AirplaneMode" ? "Off"
        : preview.widgetName === "Agenda" ? "14:00 Standup"
        : preview.widgetName === "Reminder" ? "2 due"
        : preview.widgetName === "ScreenTime" ? "3h 42m"
        : preview.widgetName === "Dashboard" ? "Dashboard"
        : preview.widgetName === "Launcher" ? "Search"
        : preview.widgetName === "WallpaperChooser" ? "Walls"
        : preview.widgetName === "MotionWmKeybinds" ? "Keys"
        : Model.label(preview.widgetName)

    Text {
        Layout.alignment: Qt.AlignCenter
        text: preview.meta.icon
        font.family: preview.kit.iconFont.family; font.pixelSize: preview.iconPx
        color: preview.chipFg
    }
    Text {
        visible: parent.showLbl
        Layout.alignment: Qt.AlignCenter
        text: parent.sampleText
        font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
        color: preview.chipFg
    }
}
