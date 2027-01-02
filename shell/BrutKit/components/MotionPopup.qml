import QtQuick
import Yasb.Common
import "../../BrutSkin"
import "../../BrutShell"

// Animate one content layer. Leave the native popup, anchor and screen geometry stable.
BackdropPopup {
    id: pop
    default property alias childrenData: layer.data
    property real reveal: 0
    readonly property real offset: Motion.slide(reveal)
    // Native hide() also runs when a window loses its screen, bypassing exit.
    onVisibleChanged: if (!visible) {
        enter.stop()
        reveal = 0
    }
    // Close cleanly whenever a bar/widget context menu opens over this bar.
    readonly property Connections shellDismissGuard: Connections {
        target: Shell
        function onDismissBarPopups() {
            if (pop.visible) pop.close()
        }
    }
    // If focus moved from this popup to its host bar window (for example after a
    // right-click on the anchor widget), BackdropPopup skips closing while the bar
    // is active. Once the bar loses focus without returning it here, close cleanly
    // instead of stranding the popup unfocused on screen.
    readonly property Connections hostFocusGuard: Connections {
        target: pop.bar
        ignoreUnknownSignals: true
        function onActiveChanged() {
            if (!pop.bar?.active && pop.visible && !pop.window?.active && !pop.opening && !pop.pinned) {
                Qt.callLater(() => {
                    if (pop.visible && !pop.window?.active && !pop.opening && !pop.pinned && !pop.bar?.active)
                        pop.close()
                })
            }
        }
    }
    enter: NumberAnimation {
        target: pop; property: "reveal"; to: 1
        duration: Motion.popupMs(205)
        easing.type: Easing.OutQuart
    }
    exit: NumberAnimation {
        target: pop; property: "reveal"; to: 0
        duration: Motion.popupMs(145)
        easing.type: Easing.InOutCubic
    }
    Item {
        id: layer
        ThemeReveal {}
        width: pop.width; height: pop.height
        opacity: Motion.fade(pop.reveal)
        scale: Motion.zoom(pop.reveal)
        x: pop.side === "left" ? pop.offset : pop.side === "right" ? -pop.offset : 0
        y: pop.side === "above" ? pop.offset : pop.side === "below" ? -pop.offset : 0
    }
}
