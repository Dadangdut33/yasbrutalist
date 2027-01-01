pragma ComponentBehavior: Bound
import QtQuick
import "../../shell/BrutKit"
import "../../shell/BrutShell"
import "."

StatusChip {
    id: chip
    heading: "Calendar"
    showHeading: false
    panelWidth: Math.min(416, (bar.screen?.width ?? 800) - (bar.vertical ? bar.width : 0) - 40)
    property date selectedDay: new Date()
    onOpened: selectedDay = new Date()
    readonly property QtObject settings: QtObject {
        property bool showLabel: true
        property bool hideWhenIdle: false
    }
    readonly property var entries: {
        const rev = AgendaStore.revision
        const day = AgendaStore.today
        return AgendaStore.itemsFor(new Date())
    }
    glyph: "\ue787"
    label: settings.showLabel ? AgendaStore.today.slice(-2) : ""
    shown: !settings.hideWhenIdle || entries.length > 0
    accent: kit.sky; foreground: kit.onFill
    details: CalendarPopup {
        kit: chip.kit
        day: chip.selectedDay
        maxHeight: Math.max(220, (chip.bar.screen?.height ?? 800) - (chip.bar.vertical ? 0 : chip.bar.height) - 100)
        onPicked: value => chip.selectedDay = value
        onManage: {
            const day = chip.selectedDay
            chip.closePopup()
            Shell.openSettingsPage(18)
            Shell.editor?.showCalendarDay(day)
        }
    }
}
