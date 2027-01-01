pragma ComponentBehavior: Bound
import QtQuick
import "../../shell/BrutKit"
import "../Agenda"

StatusChip {
    id: chip
    heading: "Reminders"
    panelWidth: 362
    readonly property QtObject settings: QtObject {
        property bool showLabel: true
        property bool hideWhenIdle: false
    }
    readonly property var entries: {
        const rev = AgendaStore.revision
        const day = AgendaStore.today
        const now = AgendaStore.lastCheck
        return AgendaStore.itemsFor(new Date(now)).filter(e => e.remind >= 0 && e.end > now)
    }
    glyph: "\uea8f"
    label: settings.showLabel ? String(entries.length) : ""
    shown: !settings.hideWhenIdle || entries.length > 0
    accent: kit.yellow; foreground: kit.onFill
    details: AgendaPanel { kit: chip.kit; remindersOnly: true }
}
