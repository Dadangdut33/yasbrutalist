pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtWebSockets
import Yasb
import Yasb.Bar
import Yasb.Themes
import "../BrutSkin"
import "../BrutShell"
import "../BrutShell/Model.js" as Model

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
        property string tileStyle: "brutal" // "brutal", "pill", "flat", "dot", "underline"
        property string focusedTone: ""
        property string activeTone: ""
        property string populatedTone: ""
        property string emptyTone: ""
        property string borderTone: ""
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
    readonly property string wmReportKey: "glazewm-ws:" + (bar?.name || "bar")
    onIsConnectedChanged: Shell.reportExternalWm(wmReportKey, isConnected)
    Component.onCompleted: Shell.reportExternalWm(wmReportKey, isConnected)
    Component.onDestruction: {
        directRetry.stop()
        directRefreshDebounce.stop()
        directSocket.active = false
        Shell.reportExternalWm(wmReportKey, false)
    }
    readonly property bool shown: isConnected || (!settings.hideIfOffline && settings.offlineLabel !== "")
    readonly property string effectiveStyle: settings.tileStyle || "brutal"
    readonly property color effFocusedColor: settings.focusedTone ? Model.resolvedColor(Skin.current, settings.focusedTone, "slab") : settings.focusedColor
    readonly property color effActiveColor: settings.activeTone ? Model.resolvedColor(Skin.current, settings.activeTone, "sky") : settings.activeColor
    readonly property color effPopulatedColor: settings.populatedTone ? Model.resolvedColor(Skin.current, settings.populatedTone, "yellow") : settings.populatedColor
    readonly property color effEmptyColor: settings.emptyTone ? Model.resolvedColor(Skin.current, settings.emptyTone, "face") : settings.emptyColor
    readonly property color effInkColor: settings.borderTone ? Model.resolvedColor(Skin.current, settings.borderTone, "ink") : settings.inkColor
    readonly property var workspacesList: useDirect ? directWorkspaces : nativeWorkspaces
    property real scrolled: 0

    // Direct WebSocket state (authorizes cleanly as the YASB executable for MotionWM)
    property bool directOnline: directSocket.status === WebSocket.Open
    property var rawDirectWorkspaces: []
    property var rawDirectMonitors: []
    property bool directSubscribed: false

    function monitorBounds(m) {
        if (!m || typeof m !== "object") return null
        const rect = m.rect ?? m.bounds ?? m.workArea ?? m.work_area ?? null
        const x = Number(m.x ?? rect?.x ?? rect?.left)
        const y = Number(m.y ?? rect?.y ?? rect?.top)
        const w = Number(m.width ?? rect?.width ?? (rect && rect.right !== undefined && rect.left !== undefined ? (rect.right - rect.left) : NaN))
        const h = Number(m.height ?? rect?.height ?? (rect && rect.bottom !== undefined && rect.top !== undefined ? (rect.bottom - rect.top) : NaN))
        if (!isFinite(x) || !isFinite(y)) return null
        return { x: x, y: y, w: isFinite(w) ? w : 0, h: isFinite(h) ? h : 0 }
    }

    function matchDirectMonitor(monitors) {
        if (!monitors || !monitors.length) return null
        if (monitors.length === 1) return monitors[0]
        const screens = Qt.application.screens ? Array.from(Qt.application.screens) : []
        const scr = screens.find(s => s.name === bar?.screenName)
            ?? bar?.Window.window?.screen
            ?? null
        const nameCandidates = [
            String(bar?.screenName || ""),
            String(scr?.name || ""),
            String(scr?.model || ""),
            String(scr?.serialNumber || "")
        ].map(s => s.trim().toLowerCase()).filter(Boolean)

        // 1. Name / deviceName / hardwareId match
        if (nameCandidates.length) {
            const byName = monitors.find(m => {
                const fields = [
                    m.deviceName, m.device_name, m.name, m.hardwareId, m.hardware_id,
                    m.friendlyName, m.friendly_name, m.model, m.serialNumber
                ].map(v => String(v ?? "").trim().toLowerCase()).filter(Boolean)
                return fields.some(f => nameCandidates.some(c =>
                    f === c || f.endsWith("\\" + c) || c.endsWith("\\" + f) || f.endsWith(c) || c.endsWith(f)))
            })
            if (byName) return byName
        }

        // 2. Geometry match (logical Qt coordinates and Win32 physical DPI-scaled coordinates)
        if (scr) {
            const dpr = Number(scr.devicePixelRatio) || 1
            const sx = Number(scr.virtualX) || 0
            const sy = Number(scr.virtualY) || 0
            const sw = Number(scr.width) || 0
            const sh = Number(scr.height) || 0
            let best = null
            let bestScore = Infinity
            for (const m of monitors) {
                const b = monitorBounds(m)
                if (!b) continue
                const mScale = Number(m.scaleFactor ?? m.scale_factor ?? (m.dpi ? Number(m.dpi) / 96 : 0)) || dpr
                const diffs = [
                    Math.abs(b.x - sx) + Math.abs(b.y - sy) + (b.w > 0 ? Math.abs(b.w - sw) + Math.abs(b.h - sh) : 0),
                    Math.abs(b.x - sx * dpr) + Math.abs(b.y - sy * dpr) + (b.w > 0 ? Math.abs(b.w - sw * dpr) + Math.abs(b.h - sh * dpr) : 0),
                    Math.abs(b.x - sx * mScale) + Math.abs(b.y - sy * mScale) + (b.w > 0 ? Math.abs(b.w - sw * mScale) + Math.abs(b.h - sh * mScale) : 0),
                    (Math.abs(b.x - sx) + Math.abs(b.y - sy)) * 2 + 24,
                    (Math.abs(b.x - sx * dpr) + Math.abs(b.y - sy * dpr)) * 2 + 24
                ]
                const score = Math.min(...diffs)
                if (score < bestScore) {
                    bestScore = score
                    best = m
                }
            }
            if (best && bestScore <= 96) return best
        }

        // 3. Spatial order match when monitor count equals Qt screen count
        if (scr && screens.length === monitors.length) {
            const sortedScreens = screens.slice().sort((a, b) =>
                (Number(a.virtualX) || 0) - (Number(b.virtualX) || 0)
                || (Number(a.virtualY) || 0) - (Number(b.virtualY) || 0)
                || String(a.name).localeCompare(String(b.name)))
            const sortedMons = monitors.slice().sort((a, b) => {
                const ba = monitorBounds(a) ?? { x: 0, y: 0 }
                const bb = monitorBounds(b) ?? { x: 0, y: 0 }
                return ba.x - bb.x || ba.y - bb.y || String(a.id ?? "").localeCompare(String(b.id ?? ""))
            })
            const idx = sortedScreens.indexOf(scr)
            if (idx >= 0 && idx < sortedMons.length) return sortedMons[idx]
        }

        // 4. Primary monitor fallback when this screen sits at origin (0, 0)
        if (scr && (Number(scr.virtualX) || 0) === 0 && (Number(scr.virtualY) || 0) === 0) {
            const primary = monitors.find(m => {
                const b = monitorBounds(m)
                return !!(m.isPrimary ?? m.is_primary) || (b && b.x === 0 && b.y === 0)
            })
            if (primary) return primary
        }
        return null
    }

    readonly property var directWorkspaces: {
        const all = rawDirectWorkspaces || []
        const mons = rawDirectMonitors || []
        const wsById = {}
        for (const w of all) {
            if (w && w.id !== undefined && w.id !== null) wsById[String(w.id)] = w
        }
        let filtered = []
        if (settings.monitorExclusive && mons.length > 0) {
            const matchedMon = matchDirectMonitor(mons)
            if (matchedMon) {
                const monId = String(matchedMon.id ?? "")
                const monHandle = matchedMon.handle !== undefined && matchedMon.handle !== null ? String(matchedMon.handle) : ""
                const monName = String(matchedMon.deviceName ?? matchedMon.device_name ?? matchedMon.name ?? "").toLowerCase()
                const kids = Array.isArray(matchedMon.children)
                    ? matchedMon.children.filter(c => c && (c.type === "workspace" || c.name !== undefined))
                    : []
                if (kids.length > 0) {
                    filtered = kids.map(c => {
                        const fresh = (c.id !== undefined && wsById[String(c.id)]) || null
                        return fresh ? Object.assign({}, c, fresh) : c
                    })
                } else {
                    filtered = all.filter(w => {
                        const pid = String(w.parentId ?? w.parent_id ?? w.monitorId ?? w.monitor_id ?? "")
                        const wh = w.monitorHandle !== undefined && w.monitorHandle !== null ? String(w.monitorHandle) : ""
                        const wmName = String(w.monitorName ?? w.monitor_name ?? "").toLowerCase()
                        if (monId && pid && pid === monId) return true
                        if (monHandle && wh && wh === monHandle) return true
                        if (monName && wmName && (wmName === monName || wmName.endsWith(monName))) return true
                        return false
                    })
                }
            }
        }
        if (!filtered.length) {
            if (all.length) {
                filtered = all
            } else if (mons.length) {
                for (const m of mons) {
                    for (const c of (m.children ?? [])) {
                        if (c && (c.type === "workspace" || c.name !== undefined)) filtered.push(c)
                    }
                }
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

    readonly property bool needDirectSocket: !Shell.shuttingDown && (!workspaceList.connected || nativeWorkspaces.length === 0)
    property int directRetryDelay: 4000
    onNeedDirectSocketChanged: {
        if (needDirectSocket && !directSocket.active && !directRetry.running) directRetry.restart()
        else if (!needDirectSocket) {
            directRetry.stop()
            directRefreshDebounce.stop()
            if (directSocket.active) directSocket.active = false
        }
    }

    Timer {
        id: directRetry
        interval: 4000
        repeat: false
        onTriggered: {
            if (glazewmWorkspaces.needDirectSocket && !directSocket.active) {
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
                directSocket.sendTextMessage("query monitors")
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
        onStatusChanged: status => {
            if (status === WebSocket.Open) {
                directRetry.stop()
                glazewmWorkspaces.directRetryDelay = 4000
                queryAll()
            } else if (status === WebSocket.Closed || status === WebSocket.Error) {
                glazewmWorkspaces.directSubscribed = false
                if (directSocket.active) directSocket.active = false
                if (glazewmWorkspaces.needDirectSocket) {
                    directRetry.interval = glazewmWorkspaces.directRetryDelay
                    glazewmWorkspaces.directRetryDelay = Math.min(15000, Math.round(glazewmWorkspaces.directRetryDelay * 1.5))
                    directRetry.restart()
                }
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
                readonly property string st: glazewmWorkspaces.effectiveStyle
                readonly property bool isDot: st === "dot"
                readonly property bool isPill: st === "pill"
                readonly property bool isUnderline: st === "underline"
                readonly property bool hasShadow: st === "brutal" || st === "pill"
                readonly property int baseSize: glazewmWorkspaces.settings.squareSize
                readonly property int dotSz: Math.max(8, Math.round(baseSize * 0.45))
                readonly property color fillCol: focused ? glazewmWorkspaces.effFocusedColor
                    : displayed ? glazewmWorkspaces.effActiveColor
                    : area.containsMouse ? Skin.current.highlight
                    : populated ? glazewmWorkspaces.effPopulatedColor
                    : glazewmWorkspaces.effEmptyColor
                readonly property int boxW: isDot
                    ? (focused && !glazewmWorkspaces.vertical ? dotSz * 2 + 4 : dotSz)
                    : Math.max(baseSize + (isPill && focused && !glazewmWorkspaces.vertical ? 8 : 0),
                        contentGrid.implicitWidth + (showText || icons.length > 0 ? (isPill ? 14 : 10) : 0))
                readonly property int boxH: isDot
                    ? (focused && glazewmWorkspaces.vertical ? dotSz * 2 + 4 : dotSz)
                    : Math.max(baseSize + (isPill && focused && glazewmWorkspaces.vertical ? 6 : 0),
                        glazewmWorkspaces.vertical ? contentGrid.implicitHeight + 6 : baseSize)
                readonly property real boxRadius: isDot || isPill ? Math.ceil(Math.min(boxW, boxH) / 2) : 6

                objectName: "glazewm-ws-" + modelData.name
                Layout.alignment: Qt.AlignCenter
                implicitWidth: boxW + (hasShadow ? 2 : 0)
                implicitHeight: boxH + (hasShadow ? 2 : 0)
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("GlazeWM workspace %1").arg(caption)
                Accessible.onPressAction: glazewmWorkspaces.activateWorkspaceByName(modelData.name)

                Item {
                    width: tile.boxW
                    height: tile.boxH

                    Rectangle {
                        visible: tile.hasShadow
                        x: 2; y: 2
                        width: parent.width; height: parent.height
                        radius: tile.boxRadius
                        color: glazewmWorkspaces.effInkColor
                    }

                    Rectangle {
                        x: tile.hasShadow && (area.pressed || tile.focused) ? 1 : 0
                        y: x
                        width: parent.width; height: parent.height
                        radius: tile.boxRadius
                        color: tile.isUnderline ? (area.containsMouse ? Skin.current.highlight : "transparent") : tile.fillCol
                        border.width: tile.isUnderline ? 0 : (tile.isDot ? 1.5 : 2)
                        border.color: glazewmWorkspaces.effInkColor

                        GridLayout {
                            id: contentGrid
                            visible: !tile.isDot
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
                                color: tile.isUnderline ? glazewmWorkspaces.settings.textColor : Skin.chipText(tile.fillCol)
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

                        Rectangle {
                            visible: tile.isUnderline && (tile.focused || tile.displayed || tile.populated)
                            radius: 1.5
                            color: tile.focused ? glazewmWorkspaces.effFocusedColor
                                : tile.displayed ? glazewmWorkspaces.effActiveColor
                                : glazewmWorkspaces.effPopulatedColor
                            width: glazewmWorkspaces.vertical ? 3 : Math.max(8, parent.width - 4)
                            height: glazewmWorkspaces.vertical ? Math.max(8, parent.height - 4) : 3
                            anchors.horizontalCenter: glazewmWorkspaces.vertical ? undefined : parent.horizontalCenter
                            anchors.verticalCenter: glazewmWorkspaces.vertical ? parent.verticalCenter : undefined
                            anchors.bottom: glazewmWorkspaces.vertical ? undefined : parent.bottom
                            anchors.right: glazewmWorkspaces.vertical ? parent.right : undefined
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
