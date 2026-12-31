pragma ComponentBehavior: Bound
import QtQuick
import "../BrutKit"
import "../BrutShell"
import "../BrutShell/Activity.js" as Activity

StatusChip {
    id: chip
    heading: "Screen time"
    showHeading: false
    readonly property QtObject settings: QtObject {
        property bool showLabel: true
        property bool hideWhenIdle: false
    }
    readonly property var log: Shell.screenTime
    glyph: "\ue916"
    label: !settings.showLabel || bar.vertical ? "" : log.policy.enabled ? Activity.duration(log.today) : "Off"
    shown: !settings.hideWhenIdle || log.status === "Active"
    accent: !log.recording ? kit.inset : log.today >= log.goal ? kit.coral : kit.teal
    foreground: kit.onFill
    panelWidth: Math.min(396, (bar.screen?.width ?? 800) - (bar.vertical ? bar.width : 0) - 40)
    details: UsageSummary {
        kit: chip.kit
        onManage: { chip.closePopup(); Shell.openSettingsPage(20) }
    }
}
