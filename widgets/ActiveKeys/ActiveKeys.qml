pragma ComponentBehavior: Bound
import QtQuick
import "../BrutKit"
import "../BrutShell"

StatusChip {
    id: chip
    heading: "Lock keys"
    readonly property QtObject settings: QtObject {
        property bool hideWhenIdle: true
        property bool showCaps: true
        property bool showNum: true
        property bool showScroll: true
        property bool showInsert: false
    }
    readonly property var keys: [
        ["CAP", "Caps Lock", Shell.lockState.capslock, settings.showCaps],
        ["NUM", "Num Lock", Shell.lockState.numlock, settings.showNum],
        ["SCR", "Scroll Lock", Shell.lockState.scrolllock, settings.showScroll],
        ["INS", "Insert", Shell.lockState.insertKey, settings.showInsert]
    ]
    Component.onCompleted: ++Shell.lockWidgets
    Component.onDestruction: --Shell.lockWidgets
    label: keys.filter(k => k[2] && k[3]).map(k => k[0]).join(bar.vertical ? "\n" : "  ")
    glyph: label ? "" : "\ue765"
    shown: !!label || !settings.hideWhenIdle
    accent: kit.yellow; foreground: kit.onFill
    details: Column {
        spacing: 6
        Repeater {
            model: chip.keys
            delegate: Row {
                required property var modelData
                Text { width: 210; text: parent.modelData[1]; font: chip.kit.strongFont; color: chip.kit.text }
                Tag { look: chip.kit; label: parent.modelData[2] ? "ON" : "OFF"; fill: parent.modelData[2] ? chip.kit.green : chip.kit.face }
            }
        }
    }
}
