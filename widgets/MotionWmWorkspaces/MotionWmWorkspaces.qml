pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Bar
import Yasb.Themes
import "../../shell/BrutKit/components/Workspaces"
import "../../shell/BrutShell"
import "../../shell/BrutKit/components/Workspaces/WorkspaceMap.js" as WorkspaceMap

// Dedicated Neo-brutalist MotionWM workspaces switcher backed by the shared Shell.motionWm IPC service.
// Shares ONE WebSocket across all bars & monitors, with per-monitor filtering and instant reload teardown.
Item {
    id: motionWorkspaces

    component Settings: WorkspaceSettings {
        offlineLabel: "MotionWM"
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: motionWorkspaces.theme
    }

    readonly property var svc: Shell.motionWm
    readonly property bool vertical: bar.vertical
    readonly property bool isConnected: svc.online
    readonly property bool shown: strip.shown
    // Optional local overrides (used by tests); live mode reads directly from Shell.motionWm
    property var rawMonitors: svc.rawMonitors
    property var rawWorkspaces: svc.rawWorkspaces

    Component.onCompleted: svc.retain(settings.serverUri)
    Component.onDestruction: svc.release()
    Connections {
        target: motionWorkspaces.settings
        function onServerUriChanged() { motionWorkspaces.svc.setUri(motionWorkspaces.settings.serverUri) }
    }

    readonly property var matchedMonitor: settings.monitorExclusive
        ? WorkspaceMap.matchMonitor(rawMonitors, bar?.screenName, Array.from(Qt.application.screens ?? []), bar?.Window.window?.screen)
        : null
    readonly property var workspacesList: WorkspaceMap.workspaceList(rawWorkspaces ?? [], rawMonitors ?? [], matchedMonitor)

    implicitWidth: strip.implicitWidth
    implicitHeight: strip.implicitHeight
    visible: shown

    function activateWorkspaceByName(name) {
        const target = String(name ?? "").trim()
        if (!target) return
        svc.command("focus --workspace " + target)
    }

    function stepWorkspace(direction) {
        svc.command(direction < 0 ? "focus --prev-workspace" : "focus --next-workspace")
    }

    WorkspaceStrip {
        id: strip
        anchors.centerIn: parent
        manager: "MotionWM"
        settings: motionWorkspaces.settings
        vertical: motionWorkspaces.vertical
        isConnected: motionWorkspaces.isConnected
        workspacesList: motionWorkspaces.workspacesList
        onActivated: name => motionWorkspaces.activateWorkspaceByName(name)
        onStepped: direction => motionWorkspaces.stepWorkspace(direction)
    }
}
