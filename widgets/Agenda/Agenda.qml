pragma ComponentBehavior: Bound
import QtQuick
import "../BrutKit"
import "."

StatusChip {
    id: chip
    heading: "Calendar"
    panelWidth: 362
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
    details: AgendaPanel { kit: chip.kit; remindersOnly: false }
}
