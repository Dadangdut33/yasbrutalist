pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtWebSockets
import Yasb
import Yasb.Bar
import Yasb.Themes
import "../BrutSkin"

// Neo-brutalist GlazeWM v3 & MotionWM workspaces switcher.
// Uses YASB's native GlazewmWorkspaceList when it provides workspaces (including app icons),
// and seamlessly falls back to an in-process Qt WebSocket IPC bridge for MotionWM and
// GlazeWM v3-compatible servers when native workspace matching yields no items.
Item {
    id: glazewmWorkspaces

    component Settings: QtObject {
        required property Theme theme

        property string serverUri: "ws://localhost:6123"
        property bool monitorExclusive: true
        property bool hideIfOffline: true
        property bool showLabels: true
        property bool showAppIcons: false
        property int maxIcons: 3
        property bool hideDuplicates: true
        property bool hideFloating: false
        property bool enableScrollSwitching: true
        property bool reverseScrollDirection: false
        property int squareSize: 22
        property int spacing: 6
        property string offlineLabel: "GlazeWM"
        property color inkColor: theme.bar.border
        property color focusedColor: Skin.current.slab
        property color activeColor: Skin.current.sky
        property color populatedColor: Skin.current.yellow
        property color emptyColor: theme.colors.card
        property color textColor: theme.colors.text
        property font font
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: glazewmWorkspaces.theme
    }

    readonly property QtObject model: workspaceList
    readonly property bool vertical: bar.vertical
    readonly property var nativeWorkspaces: workspaceList.workspaces && typeof workspaceList.workspaces.length === "number"
        ? Array.from(workspaceList.workspaces) : []
    readonly property bool useDirect: directOnline && (!workspaceList.connected || nativeWorkspaces.length === 0)
    readonly property bool isConnected: workspaceList.connected || directOnline
    readonly property bool shown: isConnected || (!settings.hideIfOffline && settings.offlineLabel !== "")
    readonly property var workspacesList: useDirect ? directWorkspaces : nativeWorkspaces
    property real scrolled: 0

    // Direct WebSocket state (authorizes cleanly as the YASB executable for MotionWM)
    property bool directOnline: directSocket.status === WebSocket.Open
    property var rawDirectWorkspaces: []
    property var rawDirectMonitors: []
    property bool directSubscribed: false
    readonly property var directWorkspaces: {
        const all = rawDirectWorkspaces || []
        if (!all.length) return []
        const scrName = String(bar?.screenName || "").trim().toLowerCase()
        let filtered = all
        if (settings.monitorExclusive && scrName && rawDirectMonitors.length > 1) {
            const matchedMon = rawDirectMonitors.find(m => {
                const dn = String(m.deviceName ?? m.device_name ?? m.name ?? m.hardwareId ?? "").toLowerCase()
                if (!dn) return false
                return dn === scrName || dn.endsWith(scrName) || scrName.endsWith(dn)
            })
            if (matchedMon) {
                const monId = String(matchedMon.id ?? "")
                const byMon = all.filter(w => {
                    const pid = String(w.parentId ?? w.parent_id ?? w.monitorId ?? w.monitor_id ?? "")
                    const mName = String(w.monitorName ?? w.monitor_name ?? "").toLowerCase()
                    return (monId && pid === monId) || (mName && (mName === scrName || mName.endsWith(scrName)))
                })
                if (byMon.length > 0) filtered = byMon
            }
        }
        return filtered.map(w => {
            const kids = Array.isArray(w.children) ? w.children : []
            const wCount = typeof w.windowCount === "number" ? w.windowCount
                : typeof w.window_count === "number" ? w.window_count
                : kids.length
            return {
                name: String(w.name ?? ""),
                displayName: String(w.displayName ?? w.display_name ?? w.name ?? ""),
                focused: !!(w.hasFocus ?? w.has_focus ?? w.focused),
                displayed: !!(w.isDisplayed ?? w.is_displayed ?? w.displayed),
                windowCount: wCount,
                status: wCount > 0 ? "populated" : "empty",
                icons: []
            }
        })
    }

    implicitWidth: !shown ? 0 : isConnected ? buttons.implicitWidth : offlineBox.implicitWidth
    implicitHeight: !shown ? 0 : isConnected ? buttons.implicitHeight : offlineBox.implicitHeight
    visible: shown

    function labelFor(workspace: var): string {
        return String(workspace?.displayName || workspace?.name || "")
    }

    function activateWorkspaceByName(name) {
        const target = String(name ?? "").trim()
        if (!target) return
        if (useDirect) {
            if (directSocket.status === WebSocket.Open)
                directSocket.sendTextMessage("command focus --workspace " + target)
        } else {
            workspaceList.activateWorkspace(target)
        }
    }

    function stepWorkspace(direction) {
        if (useDirect) {
            if (directSocket.status === WebSocket.Open)
                directSocket.sendTextMessage(direction < 0 ? "command focus --prev-workspace" : "command focus --next-workspace")
        } else {
            workspaceList.switchWorkspace(direction)
        }
    }

    GlazewmWorkspaceList {
        id: workspaceList
        serverUri: glazewmWorkspaces.settings.serverUri || "ws://localhost:6123"
        screenName: glazewmWorkspaces.bar?.screenName ?? ""
        monitorExclusive: glazewmWorkspaces.settings.monitorExclusive
        appIcons: ({
            enabledPopulated: glazewmWorkspaces.settings.showAppIcons,
            enabledActive: glazewmWorkspaces.settings.showAppIcons,
            enabledFocused: glazewmWorkspaces.settings.showAppIcons,
            maxIcons: glazewmWorkspaces.settings.maxIcons,
            hideDuplicates: glazewmWorkspaces.settings.hideDuplicates,
            hideFloating: glazewmWorkspaces.settings.hideFloating
        })
    }

    readonly property bool needDirectSocket: !workspaceList.connected || nativeWorkspaces.length === 0
    onNeedDirectSocketChanged: {
        if (needDirectSocket && directSocket.status !== WebSocket.Open) directRetry.restart()
    }

    Timer {
        id: directRetry
        interval: 4000
        repeat: false
        onTriggered: {
            if (glazewmWorkspaces.needDirectSocket && directSocket.status !== WebSocket.Open) {
                directSocket.active = false
                directSocket.active = true
            }
        }
    }

    Timer {
        id: directRefreshDebounce
        interval: 60
        repeat: false
        onTriggered: {
            if (directSocket.status === WebSocket.Open) {
                directSocket.sendTextMessage("query workspaces")
            }
        }
    }

    WebSocket {
        id: directSocket
        objectName: "glazewm-ws-direct"
        url: glazewmWorkspaces.settings.serverUri || "ws://localhost:6123"
        active: glazewmWorkspaces.needDirectSocket

        function queryAll() {
            if (status !== WebSocket.Open) return
            if (!glazewmWorkspaces.directSubscribed) {
                sendTextMessage("sub -e workspace_updated workspace_activated workspace_deactivated focus_changed window_managed window_unmanaged")
                glazewmWorkspaces.directSubscribed = true
            }
            sendTextMessage("query monitors")
            sendTextMessage("query workspaces")
        }

        function handleRaw(raw) {
            let reply
            try { reply = JSON.parse(raw) } catch (_) { return }
            if (!reply || typeof reply !== "object") return
            if (reply.messageType === "event_subscription") {
                if (!directRefreshDebounce.running) directRefreshDebounce.start()
                return
            }
            const req = String(reply.clientMessage ?? reply.client_message ?? "")
            const data = reply.data ?? {}
            if (reply.success === false) return
            if (req === "query monitors") {
                const mons = Array.isArray(data.monitors) ? data.monitors : (Array.isArray(data) ? data : [])
                glazewmWorkspaces.rawDirectMonitors = mons
                // Also extract nested workspaces from monitors if top-level query workspaces is empty
                if (!glazewmWorkspaces.rawDirectWorkspaces.length && mons.length) {
                    const nested = []
                    for (const m of mons) {
                        for (const c of (m.children ?? [])) {
                            if (c.type === "workspace" || c.name !== undefined) {
                                nested.push(Object.assign({ monitorId: m.id, monitorName: m.deviceName ?? m.name ?? "" }, c))
                            }
                        }
                    }
                    if (nested.length) glazewmWorkspaces.rawDirectWorkspaces = nested
                }
            } else if (req === "query workspaces") {
                const ws = Array.isArray(data.workspaces) ? data.workspaces : (Array.isArray(data) ? data : [])
                glazewmWorkspaces.rawDirectWorkspaces = ws
            } else if (/^(command|c) /.test(req)) {
                directRefreshDebounce.restart()
            }
        }

        onTextMessageReceived: message => handleRaw(message)
        onStatusChanged: {
            if (status === WebSocket.Open) {
                directRetry.stop()
                queryAll()
            } else if (status === WebSocket.Closed || status === WebSocket.Error) {
                glazewmWorkspaces.directSubscribed = false
                if (glazewmWorkspaces.needDirectSocket) directRetry.restart()
            }
        }
    }

    WheelHandler {
        enabled: glazewmWorkspaces.settings.enableScrollSwitching && glazewmWorkspaces.isConnected
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            glazewmWorkspaces.scrolled += event.angleDelta.y || event.angleDelta.x
            if (Math.abs(glazewmWorkspaces.scrolled) < 120) return
            const delta = glazewmWorkspaces.settings.reverseScrollDirection
                ? -glazewmWorkspaces.scrolled : glazewmWorkspaces.scrolled
            glazewmWorkspaces.scrolled = 0
            glazewmWorkspaces.stepWorkspace(delta > 0 ? -1 : 1)
            event.accepted = true
        }
    }

    Item {
        id: offlineBox
        objectName: "glazewm-offline"
        visible: !glazewmWorkspaces.isConnected && glazewmWorkspaces.shown
        anchors.centerIn: parent
        implicitWidth: offlineRow.implicitWidth
        implicitHeight: offlineRow.implicitHeight

        Row {
            id: offlineRow
            spacing: 6
            Rectangle {
                width: 8; height: 8; radius: 4
                anchors.verticalCenter: parent.verticalCenter
                color: Skin.current.coral
                border.width: 1.5; border.color: glazewmWorkspaces.settings.inkColor
            }
            Text {
                visible: !glazewmWorkspaces.vertical
                anchors.verticalCenter: parent.verticalCenter
                text: glazewmWorkspaces.settings.offlineLabel
                textFormat: Text.PlainText
                font: glazewmWorkspaces.settings.font.family ? glazewmWorkspaces.settings.font : glazewmWorkspaces.theme.bar.font
                color: glazewmWorkspaces.settings.textColor
            }
        }
    }

    GridLayout {
        id: buttons
        anchors.centerIn: parent
        visible: glazewmWorkspaces.isConnected
        flow: glazewmWorkspaces.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        columnSpacing: glazewmWorkspaces.settings.spacing
        rowSpacing: glazewmWorkspaces.settings.spacing

        Repeater {
            model: glazewmWorkspaces.workspacesList

            delegate: Item {
                id: tile
                required property var modelData
                readonly property bool focused: !!modelData.focused
                readonly property bool displayed: !!modelData.displayed
                readonly property bool populated: (modelData.windowCount ?? 0) > 0
                    || String(modelData.status ?? "").includes("populated")
                readonly property var icons: modelData.icons && typeof modelData.icons.length === "number"
                    ? Array.from(modelData.icons) : []
                readonly property string caption: glazewmWorkspaces.labelFor(modelData)
                readonly property bool showText: glazewmWorkspaces.settings.showLabels && caption !== ""
                readonly property int baseSize: glazewmWorkspaces.settings.squareSize
                readonly property color fillCol: focused ? glazewmWorkspaces.settings.focusedColor
                    : displayed ? glazewmWorkspaces.settings.activeColor
                    : area.containsMouse ? Skin.current.highlight
                    : populated ? glazewmWorkspaces.settings.populatedColor
                    : glazewmWorkspaces.settings.emptyColor
                readonly property int boxW: Math.max(baseSize,
                    contentGrid.implicitWidth + (showText || icons.length > 0 ? 10 : 0))
                readonly property int boxH: Math.max(baseSize,
                    glazewmWorkspaces.vertical ? contentGrid.implicitHeight + 6 : baseSize)

                objectName: "glazewm-ws-" + modelData.name
                Layout.alignment: Qt.AlignCenter
                implicitWidth: boxW + 2
                implicitHeight: boxH + 2
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("GlazeWM workspace %1").arg(caption)
                Accessible.onPressAction: glazewmWorkspaces.activateWorkspaceByName(modelData.name)

                Item {
                    width: tile.boxW
                    height: tile.boxH

                    Rectangle {
                        x: 2; y: 2
                        width: parent.width; height: parent.height
                        radius: 6
                        color: glazewmWorkspaces.settings.inkColor
                    }

                    Rectangle {
                        x: area.pressed || tile.focused ? 1 : 0
                        y: x
                        width: parent.width; height: parent.height
                        radius: 6
                        color: tile.fillCol
                        border.width: 2
                        border.color: glazewmWorkspaces.settings.inkColor

                        GridLayout {
                            id: contentGrid
                            anchors.centerIn: parent
                            flow: glazewmWorkspaces.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                            columnSpacing: 4
                            rowSpacing: 3

                            Text {
                                Layout.alignment: Qt.AlignCenter
                                visible: tile.showText
                                text: tile.caption
                                textFormat: Text.PlainText
                                font.family: glazewmWorkspaces.theme.bar.font.family
                                font.pixelSize: Math.max(10, Math.round(tile.baseSize * 0.52))
                                font.weight: tile.focused || tile.displayed ? Font.Black : Font.Bold
                                color: Skin.chipText(tile.fillCol)
                                opacity: tile.focused || tile.displayed || tile.populated ? 1 : 0.72
                            }

                            Repeater {
                                model: glazewmWorkspaces.settings.showAppIcons ? tile.icons : []
                                delegate: Image {
                                    required property var modelData
                                    objectName: "glazewm-app-icon"
                                    Layout.alignment: Qt.AlignCenter
                                    Layout.preferredWidth: Math.max(12, tile.baseSize - 6)
                                    Layout.preferredHeight: Layout.preferredWidth
                                    sourceSize: Qt.size(width, height)
                                    source: modelData.source ?? ""
                                }
                            }
                        }
                    }
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: glazewmWorkspaces.activateWorkspaceByName(tile.modelData.name)
                }
            }
        }
    }
}
