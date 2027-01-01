import QtQuick
import Yasb.Common
import "../BrutSkin"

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
        width: pop.width; height: pop.height
        opacity: Motion.fade(pop.reveal)
        scale: Motion.zoom(pop.reveal)
        x: pop.side === "left" ? pop.offset : pop.side === "right" ? -pop.offset : 0
        y: pop.side === "above" ? pop.offset : pop.side === "below" ? -pop.offset : 0
    }
}
