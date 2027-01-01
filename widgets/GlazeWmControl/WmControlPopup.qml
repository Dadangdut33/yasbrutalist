pragma ComponentBehavior: Bound
import QtQuick
import "../../shell/BrutKit"

// MotionWM exits Overview when another app comes to the foreground. Wait for
// the native popup to hide and release focus before sending the toggle.
MotionPopup {
    id: panel

    signal overviewReady()
    property bool overviewPending: false

    function requestOverview() {
        if (!visible || closing || overviewPending) return
        overviewPending = true
        close()
    }

    onVisibleChanged: if (visible) overviewPending = false
    Component.onDestruction: overviewPending = false

    // Allow Windows to deliver the restored foreground event to MotionWM.
    // This delay starts after the exit animation, including when motion is off.
    readonly property Timer focusSettled: Timer {
        interval: 100
        running: panel.overviewPending && !panel.visible
        onTriggered: {
            panel.overviewPending = false
            panel.overviewReady()
        }
    }
}
