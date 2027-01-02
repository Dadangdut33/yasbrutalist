pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import "../components"
import ".."
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

Window {
    id: dash
    ThemeReveal {}

    required property var theme
    property var display: Qt.application.screens[0]
    property string edge: "top"
    property string align: "center"
    property bool pinned: false
    property bool opening: false
    property real reveal: 0
    property rect triggerRect: Qt.rect(0, 0, 0, 0)
    property int closeDelay: 280
    property int outsideCount: 0
    readonly property bool connected: Skin.popupConnected
    readonly property var insets: Model.safeInsets(Shell.editor ? Shell.editor.draft : Shell.state, display?.name ?? "", Qt.application.screens[0]?.name ?? "")
    readonly property int cardWidth: Math.min(824, Math.max(540, (display?.width ?? 1280) - insets.left - insets.right - 36))
    readonly property int availableHeight: Math.max(360, (display?.height ?? 800) - insets.top - insets.bottom - (connected ? 20 : 56))
    readonly property int cardHeight: panel.cardHeight
    readonly property int shadowSize: connected || Skin.popupOpacity < 1 ? 0 : panel.kit.shadow
    readonly property alias dashSurface: panel.surface
    property alias currentTab: panel.currentTab
    property alias reorderingTabs: panel.reorderingTabs
    property alias perfCustomizeOpen: panel.perfCustomizeOpen
    readonly property alias tabItems: panel.tabItems
    readonly property alias shownDrives: panel.shownDrives
    function moveDashboardTab(index, delta) { panel.moveDashboardTab(index, delta) }
    function calendar(sync) { panel.calendar(sync) }

    DashboardPanel {
        id: panel
        visible: dash.visible
        theme: dash.theme
        display: dash.display
        cardWidth: dash.cardWidth
        availableHeight: dash.availableHeight
        shadowSize: dash.shadowSize
        effectiveEdge: dash.effectiveEdge
        effectiveAlign: dash.effectiveAlign
        triggerRect: dash.triggerRect
        connected: dash.connected
        reveal: dash.reveal
        onPinForInput: dash.pinForInput()
        onCloseDashboard: dash.closeDashboard()
        onHoveredChanged: {
            if (hovered) { closeTimer.stop(); graceTimer.stop(); dash.outsideCount = 0 }
            else dash.maybeRelease()
        }
    }
    readonly property string backdrop: Skin.backdropMode === "none" && Skin.blurEnabled ? "blur" : Skin.backdropMode
    readonly property QtObject backdropBar: Shell.hostBar?.barWindow ?? null
    readonly property bool useNativeBackdrop: backdrop !== "none" && Skin.blurEnabled && !!backdropBar
    readonly property Backdrop nativeBackdrop: Backdrop {
        bar: dash.useNativeBackdrop ? dash.backdropBar : null
        item: dash.useNativeBackdrop ? dashSurface : null
    }
    function refreshBackdrop() {
        if (!visible) return
        if (useNativeBackdrop) {
            Shell.applyWindowBackdrop(dash.title, "none")
            return
        }
        Shell.applyWindowBackdrop(dash.title, dash.backdrop, -1, dash.connected,
            [dashSurface.topLeftRadius, dashSurface.topRightRadius, dashSurface.bottomRightRadius, dashSurface.bottomLeftRadius],
            [dash.cardWidth, dash.cardHeight])
    }
    onBackdropChanged: refreshBackdrop()
    onUseNativeBackdropChanged: refreshBackdrop()
    onConnectedChanged: { refreshBackdrop(); if (visible) place() }
    onCardHeightChanged: { if (visible) { place(); if (!useNativeBackdrop) Qt.callLater(refreshBackdrop) } }
    onCardWidthChanged: { if (visible) { place(); if (!useNativeBackdrop) Qt.callLater(refreshBackdrop) } }
    Connections {
        target: Shell
        function onShellDaemonReadyChanged() { if (Shell.shellDaemonReady) dash.refreshBackdrop() }
    }
    Connections {
        target: Skin
        function onIsDarkChanged() { if (dash.visible) dash.refreshBackdrop() }
    }
    readonly property bool hovered: panel.hovered
    readonly property string cursorScript: decodeURIComponent(Qt.resolvedUrl("../scripts/cursor_watch.ps1").toString().replace("file:///", ""))
    readonly property string effectiveEdge: {
        if (edge === "top-left" || edge === "top-right") return "top"
        if (edge === "bottom-left" || edge === "bottom-right") return "bottom"
        return edge || "top"
    }
    readonly property string effectiveAlign: {
        if (edge === "top-left" || edge === "bottom-left") return "start"
        if (edge === "top-right" || edge === "bottom-right") return "end"
        return align || "center"
    }

    title: "Yasbrutalist · Dashboard"
    objectName: "top-dashboard-drawer"
    screen: display ?? Qt.application.screens[0]
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
        | (pinned ? 0 : Qt.WindowDoesNotAcceptFocus)
    color: "transparent"
    width: cardWidth + shadowSize
    height: cardHeight + shadowSize
    visible: false

    function place() {
        const scr = display ?? Qt.application.screens[0]
        if (!scr) return
        const pad = connected ? 0 : 12
        const overlap = connected ? 2 : 0
        const minX = scr.virtualX + insets.left + pad - (effectiveEdge === "left" ? overlap : 0)
        const maxX = Math.max(minX, scr.virtualX + scr.width - width - insets.right - pad + (effectiveEdge === "right" ? overlap : 0))
        const minY = scr.virtualY + insets.top + pad - (effectiveEdge === "top" ? overlap : 0)
        const maxY = Math.max(minY, scr.virtualY + scr.height - height - insets.bottom - pad + (effectiveEdge === "bottom" ? overlap : 0))
        const side = effectiveEdge === "left" || effectiveEdge === "right"
        const midX = triggerRect.width > 0 ? triggerRect.x + (triggerRect.width - width) / 2 : (minX + maxX) / 2
        const midY = triggerRect.height > 0 ? triggerRect.y + (triggerRect.height - height) / 2 : (minY + maxY) / 2
        const tx = side ? (effectiveEdge === "right" ? maxX : minX)
            : effectiveAlign === "start" ? minX : effectiveAlign === "end" ? maxX : midX
        const ty = !side ? (effectiveEdge === "bottom" ? maxY : minY)
            : effectiveAlign === "start" ? minY : effectiveAlign === "end" ? maxY : midY
        x = Math.round(Math.max(minX, Math.min(tx, maxX)))
        y = Math.round(Math.max(minY, Math.min(ty, maxY)))
    }

    readonly property bool closing: exitAnim.running
    property real lastClosedAt: 0
    property bool closedByFocusLoss: false
    function openDashboard(targetScreen, newEdge, newAlign, shouldPin, trigRect, customCloseDelay) {
        closedByFocusLoss = false
        if (closing) {
            exitAnim.stop()
            revealAnim.restart()
        }
        closeTimer.stop()
        graceTimer.stop()
        outsideCount = 0
        if (targetScreen) display = targetScreen
        edge = newEdge || "top"
        align = newAlign || "center"
        triggerRect = trigRect ?? Qt.rect(0, 0, 0, 0)
        closeDelay = customCloseDelay ?? 280
        panel.now = new Date()
        panel.refreshMediaArt(true)
        panel.probePlayingSession()
        if (visible) place()
        if (visible && !shouldPin) {
            if (!pinned) startCursorWatch()
            return
        }
        if (visible && shouldPin && !pinned) {
            pinned = true
            stopCursorWatch()
            requestActivate()
            return
        }
        pinned = !!shouldPin
        opening = true
        place()
        show()
        raise()
        Qt.callLater(refreshBackdrop)
        if (pinned) requestActivate()
        else {
            startCursorWatch()
            graceTimer.restart()
        }
        revealAnim.restart()
        openGuard.restart()
    }

    function pinForInput() {
        if (!pinned) {
            pinned = true
            stopCursorWatch()
            closeTimer.stop()
            graceTimer.stop()
            requestActivate()
        }
    }

    function closeDashboard() {
        if (!visible || closing) return
        closedByFocusLoss = false
        lastClosedAt = Date.now()
        closeTimer.stop()
        graceTimer.stop()
        stopCursorWatch()
        revealAnim.stop()
        if (Motion.popupMs(155) <= 0) finishClose()
        else exitAnim.start()
    }
    function closeOnFocusLoss() {
        if (!visible || closing) return
        closeDashboard()
        closedByFocusLoss = true
    }
    function finishClose() {
        hide()
        reveal = 0
        pinned = false
        reorderingTabs = false
        if (currentTab === 4) currentTab = 0
    }
    NumberAnimation {
        id: exitAnim
        target: dash; property: "reveal"; to: 0
        duration: Motion.popupMs(155); easing.type: Easing.InCubic
        onFinished: dash.finishClose()
    }

    function maybeRelease() {
        if (!pinned && visible && !hovered && !Shell.hotzoneHovered)
            closeTimer.restart()
    }

    function pointInRect(px, py, r, pad) {
        if (!r || r.width <= 0 || r.height <= 0) return false
        return px >= r.x - pad && px <= r.x + r.width + pad
            && py >= r.y - pad && py <= r.y + r.height + pad
    }

    function handleCursorPoint(line) {
        if (!visible || pinned) { stopCursorWatch(); return }
        const parts = String(line || "").trim().split(/\s+/)
        if (parts.length < 2) return
        const px = Number(parts[0])
        const py = Number(parts[1])
        if (Number.isNaN(px) || Number.isNaN(py)) return
        const overDrawer = pointInRect(px, py, Qt.rect(dash.x, dash.y, dash.width, dash.height), 18)
        const overTrig = pointInRect(px, py, dash.triggerRect, 14)
        // Also cover the narrow corridor between trigger and drawer so crossing the gap never drops it!
        let overBridge = false
        if (dash.triggerRect.width > 0 && dash.triggerRect.height > 0) {
            const bx1 = Math.min(dash.x, dash.triggerRect.x) - 10
            const by1 = Math.min(dash.y, dash.triggerRect.y) - 10
            const bx2 = Math.max(dash.x + dash.width, dash.triggerRect.x + dash.triggerRect.width) + 10
            const by2 = Math.max(dash.y + dash.height, dash.triggerRect.y + dash.triggerRect.height) + 10
            // Restrict bridge to whichever axis connects trigger to drawer
            if (effectiveEdge === "top" || effectiveEdge === "bottom")
                overBridge = px >= Math.min(dash.x, dash.triggerRect.x) && px <= Math.max(dash.x + dash.width, dash.triggerRect.x + dash.triggerRect.width) && py >= by1 && py <= by2
            else
                overBridge = py >= Math.min(dash.y, dash.triggerRect.y) && py <= Math.max(dash.y + dash.height, dash.triggerRect.y + dash.triggerRect.height) && px >= bx1 && px <= bx2
        }
        if (overDrawer || overTrig || overBridge) {
            outsideCount = 0
            closeTimer.stop()
        } else {
            outsideCount += 1
            if (outsideCount >= 3) {
                Shell.clearAllHotzoneHovers()
                closeDashboard()
            }
        }
    }

    function startCursorWatch() {
        if (cursorWatch.running) return
        cursorWatch.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", cursorScript
        ]
        if (typeof cursorWatch.run === "function") cursorWatch.run()
        else if (typeof cursorWatch.start === "function") cursorWatch.start()
    }

    function stopCursorWatch() {
        if (cursorWatch.running && typeof cursorWatch.kill === "function")
            cursorWatch.kill()
    }

    Process {
        id: cursorWatch
        format: "lines"
        timeout: 0
        onReceived: line => dash.handleCursorPoint(line)
    }

    onActiveChanged: {
        if (!active && pinned && visible && !opening) {
            Qt.callLater(() => {
                if (dash.visible && dash.pinned && !dash.active && !dash.opening && !panel.choosing)
                    dash.closeOnFocusLoss()
            })
        }
    }
    Component.onDestruction: stopCursorWatch()

    Connections {
        target: Shell
        function onHotzoneHoveredChanged() {
            if (!Shell.hotzoneHovered) dash.maybeRelease()
            else closeTimer.stop()
        }
    }

    Timer { id: openGuard; interval: 220; onTriggered: dash.opening = false }
    Timer {
        id: graceTimer
        interval: 950
        onTriggered: {
            if (!dash.pinned && dash.visible && !dash.hovered && !Shell.hotzoneHovered)
                dash.closeDashboard()
        }
    }
    Timer {
        id: closeTimer
        interval: Math.max(100, dash.closeDelay)
        onTriggered: {
            if (!dash.pinned && !dash.hovered && !Shell.hotzoneHovered)
                dash.closeDashboard()
        }
    }
    NumberAnimation {
        id: revealAnim
        target: dash; property: "reveal"
        to: 1; duration: Motion.popupMs(195); easing.type: Easing.OutCubic
    }

    Shortcut {
        sequence: "Escape"
        enabled: dash.visible
        onActivated: dash.closeDashboard()
    }

}
