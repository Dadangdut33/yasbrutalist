pragma ComponentBehavior: Bound

import QtQuick
import ".."
import "../../BrutSkin"
import "../Model.js" as Model

// Always-on-top edge, corner, or Free-bounds trigger strip for a configured hotzone.
// Passes its exact global trigger rect to the opened drawer so cursor-based leave tracking
// closes hover drawers reliably even when Windows drops WM_MOUSELEAVE on layered windows.
Window {
    id: trigger

    required property var modelData
    readonly property var zone: modelData?.zone ?? ({})
    readonly property var display: modelData?.display ?? Qt.application.screens[0]
    readonly property string motionCommand: zone.motionCommand || ""
    property bool fired: false
    property bool retained: false

    function activate(clicked) {
        if (!visible || !display || Shell.shuttingDown) return
        if (motionCommand) {
            // A tap can follow the hover timer during the same visit.
            if (fired || !Shell.motionWm.online) return
            fired = true
            Shell.motionWm.command(motionCommand)
        } else if (zone.popup) {
            Shell.openQuickOverlay(zone.popup, display, effectiveEdge, zone.align, clicked, globalRect, zone.closeDelay ?? 280, zone.options)
        }
    }

    readonly property bool isFree: Model.isFree(zone.edge)
    readonly property bool corner: Model.isCorner(zone.edge)
    readonly property bool vertical: zone.edge === "left" || zone.edge === "right"
    readonly property var edgeInsets: Model.safeInsets(Shell.state, display?.name ?? "", Qt.application.screens[0]?.name ?? "")
    readonly property bool hasWidgetBarOnEdge: !corner && !isFree && (edgeInsets[zone.edge] ?? 0) >= 20
    readonly property int baseThickness: Math.max(4, Math.min(96, zone.thickness ?? (corner ? 28 : 6)))
    readonly property int stripThickness: corner ? baseThickness : (hasWidgetBarOnEdge ? Math.min(baseThickness, 6) : baseThickness)
    readonly property int stripLength: corner
        ? Math.max(16, Math.min(96, zone.length ?? 28))
        : Math.max(40, Math.min(vertical ? (display?.height ?? 720) : (display?.width ?? 1280), zone.length ?? 180))
    readonly property int edgeMargin: 28
    readonly property string hoverKey: (zone.id ?? "hz") + "@" + (display?.name ?? "")
    readonly property rect globalRect: Qt.rect(trigger.x, trigger.y, trigger.width, trigger.height)

    // Pick natural slide-in edge for Free zones based on which monitor edge is closest
    readonly property string effectiveEdge: {
        if (!isFree) return zone.edge || "top"
        const cx = (zone.fx ?? 0.35) + (zone.fw ?? 0.30) / 2
        const cy = (zone.fy ?? 0.0) + (zone.fh ?? 0.08) / 2
        const dTop = cy, dBot = 1 - cy, dLeft = cx, dRight = 1 - cx
        const m = Math.min(dTop, dBot, dLeft, dRight)
        if (m === dLeft) return "left"
        if (m === dRight) return "right"
        if (m === dBot) return "bottom"
        return "top"
    }

    function alongStart() {
        const span = vertical ? (display?.height ?? 720) : (display?.width ?? 1280)
        if (zone.align === "start") return edgeMargin
        if (zone.align === "end") return Math.max(0, span - stripLength - edgeMargin)
        return Math.round((span - stripLength) / 2)
    }

    function cornerX() {
        const w = display?.width ?? 1280
        return (zone.edge === "top-right" || zone.edge === "bottom-right") ? (w - width) : 0
    }

    function cornerY() {
        const h = display?.height ?? 720
        return (zone.edge === "bottom-left" || zone.edge === "bottom-right") ? (h - height) : 0
    }

    title: "Hotzone · " + (zone.id ?? "")
    objectName: "hotzone-trigger-" + (zone.id ?? "")
    screen: display ?? Qt.application.screens[0]
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
        | Qt.WindowDoesNotAcceptFocus | Qt.NoDropShadowWindowHint
    color: "transparent"
    readonly property int freeW: Math.max(6, Math.round((zone.fw ?? 0.30) * (display?.width ?? 1280)))
    readonly property int freeH: Math.max(6, Math.round((zone.fh ?? 0.08) * (display?.height ?? 720)))
    readonly property int freeX: ((zone.fx ?? 0.35) + (zone.fw ?? 0.30)) >= 0.995
        ? ((display?.width ?? 1280) - freeW)
        : Math.max(0, Math.min((display?.width ?? 1280) - freeW, Math.round((zone.fx ?? 0.35) * (display?.width ?? 1280))))
    readonly property int freeY: ((zone.fy ?? 0.0) + (zone.fh ?? 0.08)) >= 0.995
        ? ((display?.height ?? 720) - freeH)
        : Math.max(0, Math.min((display?.height ?? 720) - freeH, Math.round((zone.fy ?? 0.0) * (display?.height ?? 720))))

    width: isFree
        ? freeW
        : (corner ? stripLength : (vertical ? stripThickness : stripLength))
    height: isFree
        ? freeH
        : (corner ? stripThickness : (vertical ? stripLength : stripThickness))
    x: (display?.virtualX ?? 0) + (isFree
        ? freeX
        : (corner ? cornerX()
            : (zone.edge === "right" ? (display?.width ?? 1280) - width : zone.edge === "left" ? 0 : alongStart())))
    y: (display?.virtualY ?? 0) + (isFree
        ? freeY
        : (corner ? cornerY()
            : (zone.edge === "bottom" ? (display?.height ?? 720) - height : zone.edge === "top" ? 0 : alongStart())))
    visible: !!display && !Shell.shuttingDown && !Shell.screenCovered(display) && (motionCommand ? Shell.motionWm.online : !!zone.popup)

    property bool _alive: true
    Component.onCompleted: {
        if (motionCommand) {
            Shell.motionWm.retain("")
            retained = true
        }
        Qt.callLater(() => { if (trigger._alive && !Shell.shuttingDown && trigger.visible) trigger.raise() })
    }
    onVisibleChanged: {
        if (!_alive || Shell.shuttingDown) return
        if (visible) Qt.callLater(() => { if (trigger.visible) trigger.raise() })
        else {
            delayTimer.stop()
            hoverWatchdog.stop()
            Shell.setHotzoneHover(hoverKey, false)
        }
    }
    onXChanged: if (visible && _alive && !Shell.shuttingDown) Qt.callLater(() => trigger.raise())
    onYChanged: if (visible && _alive && !Shell.shuttingDown) Qt.callLater(() => trigger.raise())
    Component.onDestruction: {
        _alive = false
        if (retained) Shell.motionWm.release()
        if (!Shell.shuttingDown) Shell.setHotzoneHover(hoverKey, false)
    }

    Connections {
        target: Shell
        function onHotzoneRaiseTickChanged() {
            if (trigger._alive && !Shell.shuttingDown && trigger.visible) trigger.raise()
        }
    }

    // Clamp to >= 25 ms to prevent Qt Win32 precise-timer warnings when delay is 0
    Timer {
        id: delayTimer
        interval: Math.max(25, trigger.zone.delay ?? 120)
        repeat: false
        onTriggered: {
            if (edgeHover.hovered) trigger.activate(false)
        }
    }

    Timer {
        id: hoverWatchdog
        interval: 900
        repeat: false
        onTriggered: {
            if (!edgeHover.hovered && !Shell.shuttingDown)
                Shell.setHotzoneHover(trigger.hoverKey, false)
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: (trigger.corner || trigger.isFree) ? 6 : 3
        // Use alpha >= 0.03 (~8/255) so Windows DWM reliably hit-tests hover on Free & Edge layered windows.
        color: edgeHover.hovered ? Skin.current.accent : Qt.rgba(0, 0, 0, 0.03)
        border.width: edgeHover.hovered && (trigger.corner || trigger.isFree) ? 2 : 0
        border.color: Skin.current.ink
        opacity: edgeHover.hovered ? 0.94 : 1.0
        Behavior on color { enabled: Motion.speed > 0; ColorAnimation { duration: Motion.ms(90) } }

        HoverHandler {
            id: edgeHover
            cursorShape: Qt.PointingHandCursor
            onHoveredChanged: {
                if (Shell.shuttingDown) return
                Shell.setHotzoneHover(trigger.hoverKey, hovered)
                if (hovered) {
                    trigger.fired = false
                    hoverWatchdog.restart()
                    if ((trigger.zone.delay ?? 120) <= 0)
                        trigger.activate(false)
                    else
                        delayTimer.restart()
                } else {
                    delayTimer.stop()
                    hoverWatchdog.stop()
                }
            }
        }

        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: {
                if (Shell.shuttingDown) return
                delayTimer.stop()
                trigger.activate(true)
            }
        }
    }
}
