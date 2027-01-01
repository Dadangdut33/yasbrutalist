pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import "../../shell/BrutKit"
import "../../shell/BrutShell"

StatusChip {
    id: chip
    heading: "Battery"
    readonly property QtObject settings: QtObject {
        property bool hideOnAC: false
        property bool showEstimate: false
        property int lowThreshold: 20
    }
    BatteryMonitor { id: monitor; objectName: "battery-monitor"; updateInterval: 15000 }
    readonly property var info: monitor.data ?? {}
    readonly property int level: Math.round(info.percent ?? -1)
    readonly property bool powered: !!(info.pluggedIn || info.charging)
    readonly property bool low: !powered && level >= 0 && level <= settings.lowThreshold
    readonly property string mode: !monitor.available || level < 0 ? "" : info.charging ? "Charging"
        : powered ? "Plugged in" : level <= 10 ? "Battery critical" : low ? "Battery low" : "On battery"
    readonly property string remaining: info.timeNatural || info.timeText || ""
    shown: mode !== "" && (!powered || !settings.hideOnAC)
    accent: low ? kit.coral : powered ? kit.green : kit.sky
    foreground: kit.onFill
    glyph: String.fromCharCode((info.charging ? 0xe85a : 0xe850) + Math.min(9, Math.floor(Math.max(level,0) / 10)))
    label: level + "%" + (settings.showEstimate && !bar.vertical && !powered && remaining ? "  " + remaining : "")
    onModeChanged: if (mode) Shell.batteryStatus(mode, level)
    details: Column {
        spacing: 10
        Row {
            spacing: 12
            Tag { look: chip.kit; fill: chip.accent; label: chip.level + "%" }
            Text { font: chip.kit.strongFont; text: chip.mode; color: chip.kit.text }
        }
        Rectangle {
            height: 15; width: parent.width; color: chip.kit.inset; radius: 4
            Rectangle { height: parent.height; radius: 4; width: parent.width * Math.min(1, Math.max(0, chip.level / 100)); color: chip.accent }
        }
        Text { visible: !!chip.remaining && !chip.powered; text: chip.remaining + " remaining"; color: chip.kit.secondary; font: chip.kit.strongFont }
        Raised { look: chip.kit; label: "Power & battery"; fill: chip.kit.yellow; onClicked: Qt.openUrlExternally("ms-settings:powersleep") }
    }
}
