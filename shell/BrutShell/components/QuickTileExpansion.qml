pragma ComponentBehavior: Bound

import QtQuick
import "../../BrutKit"
import "../../BrutSkin"

// One expansion per row. Retain the picker until its closing animation ends.
Item {
    id: expansion

    required property Look kit
    required property var keys
    required property string selected
    required property Component palettePicker
    required property var networks
    required property var bluetooth
    required property string prefix
    required property int gap
    signal closeRequested()
    signal openExternal(string url)

    readonly property bool expanded: selected !== "" && keys.includes(selected)
    property string shownKey: ""
    function updatePicker() {
        if (expanded) shownKey = selected
        else if (height <= 0) shownKey = ""
    }
    onExpandedChanged: updatePicker()
    onSelectedChanged: updatePicker()
    onHeightChanged: if (!expanded && height <= 0) shownKey = ""
    Component.onCompleted: updatePicker()

    height: expanded && picker.item ? picker.item.implicitHeight + gap : 0
    opacity: expanded ? 1 : 0
    visible: expanded || height > 0
    enabled: expanded
    clip: true
    Behavior on height { NumberAnimation { duration: Motion.ms(210); easing.type: Easing.OutCubic } }
    Behavior on opacity { NumberAnimation { duration: Motion.ms(160); easing.type: Easing.OutCubic } }

    Loader {
        id: picker
        y: expansion.gap
        width: expansion.width
        active: expansion.shownKey !== ""
        sourceComponent: expansion.shownKey === "Palette" ? expansion.palettePicker : systemPicker
    }

    Component {
        id: systemPicker
        QuickTileDrawer {
            kit: expansion.kit
            panelKey: expansion.shownKey
            wifi: expansion.networks
            bt: expansion.bluetooth
            prefix: expansion.prefix
            onCloseRequested: expansion.closeRequested()
            onOpenExternal: url => expansion.openExternal(url)
        }
    }
}
