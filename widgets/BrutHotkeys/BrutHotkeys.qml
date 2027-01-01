pragma ComponentBehavior: Bound

import QtQuick
import Yasb.Bar
import "../../shell/BrutShell"

// Zero-size hidden status shim mounted on the first real bar.
// Actual global Win32 RegisterHotKey bindings are managed instantaneously by Shell.qml's
// event-driven hotkey_daemon.ps1 so newly registered shortcuts apply live with zero bar reload
// and support Alt+Space, Win+\, and all OEM keys cleanly without colliding with YASB's static loader.
Item {
    id: root

    required property BarBase bar
    readonly property bool shown: false
    readonly property string targetScreen: Shell.hotkeyScreen || "cursor"

    implicitWidth: 0
    implicitHeight: 0
    width: 0
    height: 0
    visible: false

    Component.onCompleted: Shell.hotkeysMounted = true
    Component.onDestruction: Shell.hotkeysMounted = false

    component BoundEntry: QtObject {
        property string keys: ""
        property string screen: root.targetScreen
        signal activated()
    }

    BoundEntry { objectName: "hk-launcher"; keys: Shell.hotkeyMap.launcher ?? ""; onActivated: Shell.triggerAction("launcher", root.bar.screenName) }
    BoundEntry { objectName: "hk-dashboard"; keys: Shell.hotkeyMap.dashboard ?? ""; onActivated: Shell.triggerAction("dashboard", root.bar.screenName) }
    BoundEntry { objectName: "hk-clipboardPlus"; keys: Shell.hotkeyMap.clipboardPlus ?? ""; onActivated: Shell.triggerAction("clipboardPlus", root.bar.screenName) }
    BoundEntry { objectName: "hk-wallpapers"; keys: Shell.hotkeyMap.wallpapers ?? ""; onActivated: Shell.triggerAction("wallpapers", root.bar.screenName) }
    BoundEntry { objectName: "hk-nextWallpaper"; keys: Shell.hotkeyMap.nextWallpaper ?? ""; onActivated: Shell.triggerAction("nextWallpaper", root.bar.screenName) }
    BoundEntry { objectName: "hk-volume"; keys: Shell.hotkeyMap.volume ?? ""; onActivated: Shell.triggerAction("volume", root.bar.screenName) }
    BoundEntry { objectName: "hk-brightness"; keys: Shell.hotkeyMap.brightness ?? ""; onActivated: Shell.triggerAction("brightness", root.bar.screenName) }
    BoundEntry { objectName: "hk-controlCenter"; keys: Shell.hotkeyMap.controlCenter ?? ""; onActivated: Shell.triggerAction("controlCenter", root.bar.screenName) }
    BoundEntry { objectName: "hk-notes"; keys: Shell.hotkeyMap.notes ?? ""; onActivated: Shell.triggerAction("notes", root.bar.screenName) }
    BoundEntry { objectName: "hk-tasks"; keys: Shell.hotkeyMap.tasks ?? ""; onActivated: Shell.triggerAction("tasks", root.bar.screenName) }
    BoundEntry { objectName: "hk-settings"; keys: Shell.hotkeyMap.settings ?? ""; onActivated: Shell.triggerAction("settings", root.bar.screenName) }
}
