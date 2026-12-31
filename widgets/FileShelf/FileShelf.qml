pragma ComponentBehavior: Bound
import QtQuick
import "../BrutKit"
import "../BrutShell"

StatusChip {
    id: chip
    heading: "File shelf"
    showHeading: false
    readonly property QtObject settings: QtObject {
        property bool showLabel: true
        property bool showCount: true
        property int iconSize: 15
    }
    readonly property var service: Shell.fileShelf
    glyph: "\ue8b7"
    label: {
        if (bar.vertical) return ""
        const count = service.items?.length ?? 0
        if (settings.showLabel && settings.showCount && count > 0) return "Files · " + count
        if (settings.showLabel) return "Files"
        if (settings.showCount && count > 0) return String(count)
        return ""
    }
    accent: kit.sky
    foreground: kit.onFill
    panelWidth: Math.min(468, (bar.screen?.width ?? 900) - (bar.vertical ? bar.width : 0) - 40)
    onOpened: service.refresh(false)
    details: FileShelfPanel {
        kit: chip.kit
        compact: true
        maxListHeight: Math.min(380, Math.max(200, (chip.bar.screen?.height ?? 800) - 240))
        onManage: { chip.closePopup(); Shell.openSettingsPage(21) }
        onCloseRequested: chip.closePopup()
    }
}
