pragma ComponentBehavior: Bound

import QtQuick
import "../pages"
import ".."
import QtQml.Models
import Yasb
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

// Multi-monitor Custom Neo-Brutalist Notification Toast controller.
// - Supports Primary, Active/Cursor, Named monitor, OR All displays simultaneously
// - Automatically connects flush into the shell Frame perimeter when Frame mode is active
// - Rich directional slide/scale show & hide animations per toast card
// - Editorial two-zone neo-brutalist cards with urgency badges, hover-pause indicator, countdown bar & Clear All pill
QtObject {
    id: ctrl

    required property var theme
    readonly property Look kit: Look {
        theme: ctrl.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }
    readonly property var cfg: Shell.liveNotifications

    readonly property ListModel toastModel: ListModel {}
    readonly property int toastCount: toastModel.count
    property var seenNativeIds: ({})
    property bool nativeSeeded: false
    property bool startupArmed: false
    property int nextSeq: 1
    property var hoveredUids: ({})

    // Hold off native Action Center hydration bursts for 2.5s after YASB startup so
    // pre-existing unread notifications are seeded silently instead of flooding popups & audio.
    readonly property Timer startupArmTimer: Timer {
        interval: 2500
        running: true
        repeat: false
        onTriggered: {
            const items = center.notifications ?? []
            const map = Object.assign({}, ctrl.seenNativeIds)
            for (let i = 0; i < items.length; ++i) map[String(items[i].id)] = true
            ctrl.seenNativeIds = map
            ctrl.nativeSeeded = true
            ctrl.startupArmed = true
        }
    }

    function uidAt(index) {
        return index >= 0 && index < toastModel.count ? toastModel.get(index).uid : ""
    }

    readonly property bool fromBottom: (cfg.position || "top-right").startsWith("bottom")
    readonly property int cardWidth: Math.max(260, Math.min(480, cfg.width ?? 356))

    readonly property var targetScreens: {
        const scrs = Qt.application.screens
        if (!scrs || scrs.length === 0) return []
        const pref = cfg.screen || "primary"
        if (pref === "all") return Array.from(scrs)
        if (pref === "primary") return [scrs[0]]
        if (pref === "cursor") {
            const hostName = Shell.hostBar?.screenName ?? ""
            return [scrs.find(s => s.name === hostName) ?? scrs[0]]
        }
        return [scrs.find(s => s.name === pref) ?? scrs[0]]
    }

    // Keep the other windows (and their card animations) alive when one
    // display enters fullscreen. Never queue a toast with nowhere to show it.
    function canShowOn(display) {
        return !!display && (!cfg.hideOnFullscreen || !Shell.screenCovered(display))
    }
    readonly property bool hasDestination: targetScreens.some(s => canShowOn(s))
    onHasDestinationChanged: if (!hasDestination && toastCount > 0) clearAll()

    readonly property var liveState: Shell.editor ? Shell.editor.draft : Shell.state
    readonly property var liveSurfaces: Model.surfaces(liveState ?? Model.defaults())

    function hasFrameOn(screenName) {
        const primaryName = Qt.application.screens[0]?.name ?? ""
        for (const b of liveSurfaces ?? []) {
            if (!b.frame) continue
            if (b.screen === "**" || b.screen === screenName || (b.screen === "primary" && (!primaryName || screenName === primaryName)))
                return true
        }
        return false
    }

    function playNotificationSound() {
        const snd = cfg.sound || "none"
        if (snd === "none") return
        Shell.playNotificationSound(snd)
    }

    function activateToast(uid, nativeId, appName) {
        const index = indexOfUid(uid)
        const file = index >= 0 ? toastModel.get(index).screenshotUrl : ""
        if (file) {
            Shell.openLocalPath(file)
            beginDismiss(uid)
            return
        }
        let activated = false
        if (nativeId > 0 && typeof center.activate === "function") {
            try { center.activate(nativeId); activated = true } catch (_) {}
        }
        if (!activated && appName) {
            const needle = String(appName).toLowerCase()
            for (const app of (runningApps.apps ?? [])) {
                const nm = String(app.name || "").toLowerCase()
                const winMatch = (app.windows ?? []).find(w =>
                    String(w.process || "").toLowerCase().includes(needle)
                    || String(w.title || "").toLowerCase().includes(needle))
                if (nm.includes(needle) || needle.includes(nm) || winMatch) {
                    const targetWin = winMatch ?? app.windows?.[0]
                    if (targetWin && typeof runningApps.focus === "function") {
                        runningApps.focus(targetWin.hwnd)
                        activated = true
                        break
                    } else if (typeof runningApps.launch === "function" && app.id) {
                        runningApps.launch(app.id)
                        activated = true
                        break
                    }
                }
            }
        }
        if (!activated && typeof center.openNotificationCenter === "function") {
            try { center.openNotificationCenter() } catch (_) {}
        }
        beginDismiss(uid)
    }

    function pushToast(appName, titleText, bodyText, urgency, iconGlyph, nativeId, screenshotUrl, silent) {
        if (Shell.shuttingDown || !hasDestination) return
        const dur = Math.max(0, Number(cfg.timeout ?? 5000))
        const uid = "t-" + (nextSeq++)
        const entry = {
            uid: uid,
            nativeId: nativeId ?? 0,
            screenshotUrl: screenshotUrl || "",
            appName: String(appName || "Notification"),
            title: String(titleText || "Notification"),
            body: String(bodyText || ""),
            urgency: urgency === "critical" ? "critical" : urgency === "warning" ? "warning" : "normal",
            icon: iconGlyph || (urgency === "critical" ? "\ue783" : urgency === "warning" ? "\ue7ba" : "\uea8f"),
            timeText: Qt.formatTime(new Date(), "HH:mm"),
            totalMs: dur,
            remainMs: dur,
            leaving: false,
            leaveMs: 0
        }
        const maxVis = Math.max(1, Math.min(8, cfg.maxVisible ?? 4))
        if (fromBottom) {
            toastModel.append(entry)
            while (toastModel.count > maxVis) removeIndex(0)
        } else {
            toastModel.insert(0, entry)
            while (toastModel.count > maxVis) removeIndex(toastModel.count - 1)
        }
        if (!silent) playNotificationSound()
    }

    function indexOfUid(uid) {
        for (let i = 0; i < toastModel.count; ++i) {
            if (toastModel.get(i).uid === uid) return i
        }
        return -1
    }

    function removeIndex(i) {
        if (i < 0 || i >= toastModel.count) return
        const uid = toastModel.get(i).uid
        toastModel.remove(i)
        if (hoveredUids[uid]) {
            const nextH = Object.assign({}, hoveredUids)
            delete nextH[uid]
            hoveredUids = nextH
        }
    }

    function beginDismiss(uid) {
        const idx = indexOfUid(uid)
        if (idx < 0) return
        const exitDur = Motion.popupMs(215)
        if (exitDur <= 0) {
            removeIndex(idx)
            return
        }
        if (!toastModel.get(idx).leaving) {
            toastModel.setProperty(idx, "leaving", true)
            toastModel.setProperty(idx, "leaveMs", exitDur)
        }
    }

    function removeToastNow(uid) {
        removeIndex(indexOfUid(uid))
    }

    function dismissToast(uid) {
        beginDismiss(uid)
    }

    function dismissAll() {
        for (let i = toastModel.count - 1; i >= 0; --i) beginDismiss(toastModel.get(i).uid)
    }

    function clearAll() {
        toastModel.clear()
        hoveredUids = ({})
    }

    function hideAll() {
        clearAll()
    }

    function setCardHovered(uid, isHov) {
        const nextH = Object.assign({}, hoveredUids)
        if (isHov) nextH[uid] = true
        else delete nextH[uid]
        hoveredUids = nextH
    }

    function syncFromCenter() {
        const items = center.notifications ?? []
        if (!nativeSeeded || !startupArmed) {
            const map = Object.assign({}, seenNativeIds)
            for (let i = 0; i < items.length; ++i) map[String(items[i].id)] = true
            seenNativeIds = map
            nativeSeeded = true
            return
        }
        const map = Object.assign({}, seenNativeIds)
        const fresh = []
        for (let i = 0; i < items.length; ++i) {
            const n = items[i]
            const key = String(n.id)
            if (!map[key]) {
                map[key] = true
                fresh.push(n)
            }
        }
        seenNativeIds = map
        if (!cfg.enabled) return
        if (cfg.respectDnd && center.doNotDisturb) return
        for (let i = 0; i < fresh.length; ++i) {
            const n = fresh[i]
            pushToast(n.appName || "Windows", n.title || n.appName || "Notification", n.body || "", "normal", "\uea8f", n.id, "", i > 0)
        }
    }

    readonly property NotificationCenter center: NotificationCenter {
        id: center
        onNotificationsChanged: ctrl.syncFromCenter()
        Component.onCompleted: ctrl.syncFromCenter()
    }
    readonly property TaskbarApps runningApps: TaskbarApps {
        id: runningApps
        strictFiltering: false
    }

    // Countdown & smooth hide-animation cleanup tick (50ms coarse-safe interval).
    // Updates ListModel properties in-place so toast card delegates are NEVER recreated mid-animation!
    readonly property Timer tickTimer: Timer {
        interval: 50
        repeat: true
        running: ctrl.toastCount > 0 && !Shell.shuttingDown
        onTriggered: {
            const exitDur = Motion.popupMs(215)
            for (let i = ctrl.toastModel.count - 1; i >= 0; --i) {
                const t = ctrl.toastModel.get(i)
                if (t.leaving) {
                    const remLeave = t.leaveMs - 50
                    if (remLeave > 0) ctrl.toastModel.setProperty(i, "leaveMs", remLeave)
                    else ctrl.removeIndex(i)
                    continue
                }
                if (t.totalMs <= 0) continue
                if (ctrl.cfg.pauseOnHover && ctrl.hoveredUids[t.uid]) continue
                const rem = t.remainMs - 50
                if (rem > 0) {
                    ctrl.toastModel.setProperty(i, "remainMs", rem)
                } else if (exitDur > 0) {
                    ctrl.toastModel.setProperty(i, "remainMs", 0)
                    ctrl.toastModel.setProperty(i, "leaving", true)
                    ctrl.toastModel.setProperty(i, "leaveMs", exitDur)
                } else {
                    ctrl.removeIndex(i)
                }
            }
        }
    }

    // One Toast Stack window per active target display
    readonly property Instantiator windows: Instantiator {
        model: ctrl.toastCount > 0 && !Shell.shuttingDown ? ctrl.targetScreens : []
        delegate: Window {
            id: win

            required property var modelData
            required property int index
            readonly property var scr: modelData ?? Qt.application.screens[0]
            readonly property string pos: ctrl.cfg.position || "top-right"
            readonly property bool isLeft: pos.endsWith("left")
            readonly property bool isRight: pos.endsWith("right")
            readonly property bool isTop: pos.startsWith("top")
            readonly property bool isBottom: pos.startsWith("bottom")
            readonly property bool isCenter: pos.endsWith("center")
            readonly property bool framePresent: ctrl.hasFrameOn(scr?.name ?? "")
            readonly property bool frameDocked: !!(ctrl.cfg.connectToFrame && framePresent)
            readonly property bool joinedStack: !!ctrl.cfg.connectedStack && ctrl.toastCount > 1
            readonly property string backdropMode: ctrl.cfg.backdrop || "none"
            readonly property bool backdropActive: backdropMode !== "none"
            readonly property real cardAlpha: Math.max(0.5, Math.min(1.0, (ctrl.cfg.opacity ?? 94) / 100.0))
            readonly property var frameInsets: Model.safeInsets(ctrl.liveState, scr?.name ?? "", Qt.application.screens[0]?.name ?? "")
            readonly property int shadowSize: (frameDocked || backdropActive) ? 0 : 5
            readonly property int off: Math.max(8, Math.min(120, ctrl.cfg.offset ?? 20))
            readonly property bool tightSurface: frameDocked || backdropActive

            function syncBackdrop() {
                if (!visible) return
                if (!backdropActive) {
                    Shell.applyWindowBackdrop(win.title, "none", -1)
                    return
                }
                const op = Math.max(50, Math.min(100, Number(ctrl.cfg.opacity ?? 94)))
                // Scale DWM acrylic/mica tint alpha cleanly so Blur/Acrylic/Mica shines visibly through toast cards
                const alpha = backdropMode === "blur"
                    ? Math.max(20, Math.min(110, Math.round((op - 35) * 1.4)))
                    : backdropMode === "acrylic"
                        ? Math.max(36, Math.min(175, Math.round((op - 25) * 2.0)))
                        : Math.max(56, Math.min(195, Math.round((op - 20) * 2.2)))
                const r = win.frameDocked ? 0 : 12
                Shell.applyWindowBackdrop(win.title, backdropMode, alpha, win.frameDocked,
                    win.frameDocked ? [0, 0, 12, 12] : [r, r, r, r], [win.width, win.height])
            }

            Timer {
                id: bdRetry
                interval: 90
                repeat: false
                onTriggered: win.syncBackdrop()
            }

            title: index === 0 ? "Yasbrutalist Notifications" : ("Yasbrutalist Notifications " + (index + 1))
            objectName: index === 0 ? "yasbrutalist-toasts" : ("yasbrutalist-toasts-" + index)
            screen: scr
            transientParent: null
            flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
                | Qt.WindowDoesNotAcceptFocus | Qt.NoDropShadowWindowHint
            color: "transparent"
            width: ctrl.cardWidth + (tightSurface ? 0 : (shadowSize + 8))
            height: Math.min(Math.max(84, stackCol.implicitHeight + (tightSurface ? 0 : 12)), Math.max(180, (scr?.height ?? 720) - 32))
            x: {
                const vx = scr?.virtualX ?? 0
                const sw = scr?.width ?? 1280
                if (frameDocked) {
                    if (isLeft) return vx + Math.max(0, frameInsets.left - 2)
                    if (isRight) return vx + sw - width - Math.max(0, frameInsets.right - 2)
                    return vx + Math.round((sw - width) / 2)
                }
                if (isLeft) return vx + off
                if (isRight) return vx + sw - width - off
                return vx + Math.round((sw - width) / 2)
            }
            y: {
                const vy = scr?.virtualY ?? 0
                const sh = scr?.height ?? 720
                if (frameDocked) {
                    if (isTop) return vy + Math.max(0, frameInsets.top - 2)
                    return vy + sh - height - Math.max(0, frameInsets.bottom - 2)
                }
                if (isTop) return vy + off
                return vy + sh - height - off
            }
            visible: !Shell.shuttingDown && ctrl.toastCount > 0 && ctrl.canShowOn(scr)
            Component.onCompleted: {
                if (visible) {
                    raise()
                    if (backdropActive) { syncBackdrop(); bdRetry.restart() }
                }
            }
            onVisibleChanged: if (visible) { raise(); if (backdropActive) { syncBackdrop(); bdRetry.restart() } }
            onBackdropModeChanged: if (visible) { syncBackdrop(); bdRetry.restart() }
            onCardAlphaChanged: if (visible && backdropActive) syncBackdrop()
            onHeightChanged: if (visible && backdropActive) bdRetry.restart()
            Connections {
                target: Skin
                function onIsDarkChanged() { if (win.visible && win.backdropActive) win.syncBackdrop() }
            }

            Column {
                id: stackCol
                x: win.tightSurface ? 0 : 2
                y: win.tightSurface ? 0 : 2
                width: ctrl.cardWidth + win.shadowSize
                spacing: win.joinedStack ? 6 : (win.frameDocked ? 6 : Math.max(4, Math.min(28, ctrl.cfg.spacing ?? 10)))

                // Clear-All action pill sits on the workspace side (above when bottom-anchored so last card touches bottom frame flush)
                Item {
                    visible: ctrl.toastCount >= 2 && win.isBottom
                    width: ctrl.cardWidth
                    height: 28
                    Raised {
                        objectName: "toast-clear-all-top"
                        anchors { right: win.isLeft ? undefined : parent.right; left: win.isLeft ? parent.left : undefined; verticalCenter: parent.verticalCenter }
                        look: ctrl.kit; height: 26
                        glyph: "\ue74d"; glyphSize: 11
                        label: "Clear all (" + ctrl.toastCount + ")"
                        fill: ctrl.kit.paper
                        onClicked: ctrl.dismissAll()
                    }
                }

                // Container for the cards themselves: supports both connected-together stack and separated cards
                Item {
                    id: cardsBox
                    width: ctrl.cardWidth + win.shadowSize
                    height: cardsCol.implicitHeight + (win.joinedStack && !win.frameDocked ? win.shadowSize : 0)

                    // Single unified offset slab shadow behind the entire joined floating stack
                    Rectangle {
                        objectName: "toast-joined-shadow"
                        visible: win.joinedStack && !win.frameDocked && cardsCol.implicitHeight > 0
                        x: win.shadowSize; y: win.shadowSize
                        width: ctrl.cardWidth
                        height: cardsCol.implicitHeight
                        radius: 13
                        color: ctrl.kit.slab
                        border.width: 2; border.color: ctrl.kit.ink
                    }

                    Column {
                        id: cardsCol
                        width: ctrl.cardWidth + win.shadowSize
                        spacing: win.joinedStack ? -2 : (win.frameDocked ? 6 : Math.max(4, Math.min(28, ctrl.cfg.spacing ?? 10)))

                        Repeater {
                            model: ctrl.toastModel
                            delegate: Item {
                                id: cardWrap
                                required property int index
                                required property string uid
                                required property int nativeId
                                required property string appName
                                required property string title
                                required property string body
                                required property string urgency
                                required property string icon
                                required property string timeText
                                required property int totalMs
                                required property int remainMs
                                required property bool leaving
                                required property int leaveMs

                                readonly property bool isFirst: index === 0
                                readonly property bool isLast: index === ctrl.toastCount - 1
                                readonly property color accentTone: urgency === "critical" ? ctrl.kit.coral
                                    : urgency === "warning" ? ctrl.kit.yellow : ctrl.kit.accent
                                readonly property string badgeText: urgency === "critical" ? "CRITICAL"
                                    : urgency === "warning" ? "WARNING" : ""
                                readonly property real progress: totalMs > 0
                                    ? Math.max(0, Math.min(1, remainMs / totalMs)) : 0
                                readonly property bool isHovered: !!ctrl.hoveredUids[uid]
                                readonly property bool isLeaving: leaving

                                // Smooth per-card show/hide reveal state (0 -> 1 on arrival, 1 -> 0 on leave)
                                property real enterState: Motion.popupMs(1) > 0 ? 0 : 1
                                property real visState: isLeaving ? 0 : enterState
                                Component.onCompleted: {
                                    if (Motion.speed > 0) Qt.callLater(() => { cardWrap.enterState = 1 })
                                    else enterState = 1
                                }
                                Behavior on visState {
                                    enabled: Motion.speed > 0
                                    NumberAnimation { duration: Motion.popupMs(195); easing.type: cardWrap.isLeaving ? Easing.InCubic : Easing.OutCubic }
                                }

                                readonly property real slideX: isLeaving ? (win.isLeft ? -1 : 1) * (1 - visState) * width
                                    : Motion.popupEffect !== "slide" ? 0 : win.isRight ? (1 - visState) * 44
                                    : win.isLeft ? (1 - visState) * -44 : 0
                                readonly property real slideY: !isLeaving && Motion.popupEffect === "slide" && win.isCenter
                                    ? (win.isTop ? (1 - visState) * -28 : (1 - visState) * 28)
                                    : 0

                                readonly property int cardOwnShadow: (!win.frameDocked && !win.joinedStack) ? win.shadowSize : 0

                                objectName: "toast-card-" + index
                                z: cardWrap.isHovered ? 12 : (ctrl.toastCount - index)
                                width: ctrl.cardWidth + cardOwnShadow
                                height: Math.round((cardRect.height + cardOwnShadow) * (isLeaving ? Math.max(0, visState) : 1))
                                opacity: visState
                                clip: isLeaving

                                Item {
                                    width: ctrl.cardWidth + cardWrap.cardOwnShadow
                                    height: cardRect.height + cardWrap.cardOwnShadow
                                    scale: Motion.zoom(cardWrap.visState)
                                    transform: Translate {
                                        x: cardWrap.slideX + (cardWrap.isHovered && !win.frameDocked && !win.joinedStack ? -1 : 0)
                                        y: cardWrap.slideY + (cardWrap.isHovered && !win.frameDocked && !win.joinedStack ? -1 : 0)
                                    }

                                    // Per-card offset slab shadow (only when separated + floating)
                                    Rectangle {
                                        visible: !win.frameDocked && !win.joinedStack
                                        x: win.shadowSize; y: win.shadowSize
                                        width: ctrl.cardWidth; height: cardRect.height
                                        radius: 13
                                        color: ctrl.kit.slab
                                        border.width: 2; border.color: ctrl.kit.ink
                                    }

                                    // Editorial two-zone Toast Card (joins cleanly with adjacent cards when joinedStack is enabled)
                                    Rectangle {
                                        id: cardRect
                                        width: ctrl.cardWidth
                                        height: headerBand.height + bodyZone.implicitHeight + 22 + (ctrl.cfg.showProgress && cardWrap.totalMs > 0 ? 10 : 0)
                                        topLeftRadius: (win.joinedStack && !cardWrap.isFirst)
                                            || (win.frameDocked && (win.isLeft || (win.isTop && (win.isCenter || cardWrap.isFirst)))) ? 0 : 13
                                        topRightRadius: (win.joinedStack && !cardWrap.isFirst)
                                            || (win.frameDocked && (win.isRight || (win.isTop && (win.isCenter || cardWrap.isFirst)))) ? 0 : 13
                                        bottomLeftRadius: (win.joinedStack && !cardWrap.isLast)
                                            || (win.frameDocked && (win.isLeft || (win.isBottom && (win.isCenter || cardWrap.isLast)))) ? 0 : 13
                                        bottomRightRadius: (win.joinedStack && !cardWrap.isLast)
                                            || (win.frameDocked && (win.isRight || (win.isBottom && (win.isCenter || cardWrap.isLast)))) ? 0 : 13
                                        color: Qt.alpha(ctrl.kit.paper, win.backdropActive ? Math.max(0.28, Math.min(0.68, win.cardAlpha * 0.65)) : win.cardAlpha)
                                        border.width: 0
                                        clip: true

                                // Crisp ink outline drawn above interior bands so rounded corners never bleed
                                Rectangle {
                                    anchors.fill: parent
                                    z: 10
                                    color: "transparent"
                                    topLeftRadius: cardRect.topLeftRadius
                                    topRightRadius: cardRect.topRightRadius
                                    bottomLeftRadius: cardRect.bottomLeftRadius
                                    bottomRightRadius: cardRect.bottomRightRadius
                                    border.width: cardWrap.isHovered ? 3 : 2
                                    border.color: ctrl.kit.ink
                                }

                                // Bold accent dock seam strip along the frame-attached edge when docked
                                Rectangle {
                                    objectName: "toast-frame-seam"
                                    visible: win.frameDocked
                                    z: 5
                                    color: cardWrap.accentTone
                                    x: win.isRight ? parent.width - 5 : 2
                                    y: win.isBottom && win.isCenter ? parent.height - 5 : 2
                                    width: (win.isLeft || win.isRight) ? 3 : Math.max(0, parent.width - 4)
                                    height: (win.isLeft || win.isRight) ? Math.max(0, parent.height - 4) : 3
                                }

                                // Clean inset left urgency stripe inside the rounded body in floating mode
                                Rectangle {
                                    visible: !win.frameDocked
                                    z: 4
                                    x: 6; y: headerBand.y + headerBand.height + 8
                                    width: 4; height: Math.max(18, parent.height - y - 10)
                                    radius: 2
                                    color: cardWrap.accentTone
                                }

                                MouseArea {
                                    id: cardMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    readonly property bool hoveringCard: win.visible && containsMouse
                                    onHoveringCardChanged: ctrl.setCardHovered(cardWrap.uid, hoveringCard)
                                    onClicked: {
                                        if (ctrl.cfg.clickAction === "openApp")
                                            ctrl.activateToast(cardWrap.uid, cardWrap.nativeId, cardWrap.appName)
                                        else if (ctrl.cfg.clickAction === "openCenter") {
                                            center.openNotificationCenter()
                                            ctrl.beginDismiss(cardWrap.uid)
                                        } else {
                                            ctrl.beginDismiss(cardWrap.uid)
                                        }
                                    }
                                }

                                // ZONE 1: Tinted Header Ribbon (icon stamp + app name + urgency/paused tag + time + close)
                                Rectangle {
                                    id: headerBand
                                    x: 1; y: 1
                                    width: parent.width - 2
                                    height: 36
                                    topLeftRadius: Math.max(0, cardRect.topLeftRadius - 1)
                                    topRightRadius: Math.max(0, cardRect.topRightRadius - 1)
                                    color: Qt.alpha(cardWrap.accentTone, Skin.isDark ? 0.24 : 0.20)

                                    // Crisp ink divider separating header from body
                                    Rectangle {
                                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                        height: 1.5
                                        color: ctrl.kit.ink
                                        opacity: 0.85
                                    }

                                    Row {
                                        x: 13
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 8

                                        Rectangle {
                                            width: 24; height: 24; radius: 6
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: cardWrap.accentTone
                                            border.width: 1.5; border.color: ctrl.kit.ink
                                            Text {
                                                anchors.centerIn: parent
                                                text: cardWrap.icon
                                                font.family: ctrl.kit.iconFont.family; font.pixelSize: 12
                                                color: ctrl.kit.onFill
                                            }
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: Math.min(implicitWidth, 134)
                                            elide: Text.ElideRight
                                            text: cardWrap.appName.toUpperCase()
                                            textFormat: Text.PlainText
                                            font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.6
                                            color: ctrl.kit.text
                                        }

                                        Rectangle {
                                            visible: cardWrap.badgeText !== "" || (cardWrap.isHovered && ctrl.cfg.pauseOnHover && cardWrap.totalMs > 0)
                                            anchors.verticalCenter: parent.verticalCenter
                                            height: 18; width: pillLbl.implicitWidth + 10; radius: 5
                                            color: (cardWrap.isHovered && ctrl.cfg.pauseOnHover && cardWrap.totalMs > 0)
                                                ? ctrl.kit.face : cardWrap.accentTone
                                            border.width: 1.5; border.color: ctrl.kit.ink
                                            Text {
                                                id: pillLbl
                                                anchors.centerIn: parent
                                                text: (cardWrap.isHovered && ctrl.cfg.pauseOnHover && cardWrap.totalMs > 0)
                                                    ? "PAUSED" : cardWrap.badgeText
                                                font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                                                color: (cardWrap.isHovered && ctrl.cfg.pauseOnHover && cardWrap.totalMs > 0)
                                                    ? ctrl.kit.text : ctrl.kit.onFill
                                            }
                                        }
                                    }

                                    Row {
                                        anchors { right: parent.right; rightMargin: win.frameDocked && win.isRight ? 12 : 8; verticalCenter: parent.verticalCenter }
                                        spacing: 6
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: cardWrap.timeText
                                            font.family: "Cascadia Mono"; font.pixelSize: 10; font.bold: true
                                            color: ctrl.kit.secondary
                                        }
                                        // Open / jump directly to the app that sent this notification
                                        Rectangle {
                                            objectName: "toast-open-" + cardWrap.index
                                            anchors.verticalCenter: parent.verticalCenter
                                            height: 22; width: openRow.implicitWidth + 10; radius: 6
                                            color: openArea.containsMouse ? ctrl.kit.accent : ctrl.kit.face
                                            border.width: 1.5; border.color: ctrl.kit.ink
                                            Row {
                                                id: openRow
                                                anchors.centerIn: parent; spacing: 3
                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: "\ue8a7"
                                                    font.family: ctrl.kit.iconFont.family; font.pixelSize: 9
                                                    color: openArea.containsMouse ? ctrl.kit.onFill : ctrl.kit.text
                                                }
                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: "Open"
                                                    font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                                                    color: openArea.containsMouse ? ctrl.kit.onFill : ctrl.kit.text
                                                }
                                            }
                                            MouseArea {
                                                id: openArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: ctrl.activateToast(cardWrap.uid, cardWrap.nativeId, cardWrap.appName)
                                            }
                                        }
                                        Rectangle {
                                            objectName: "toast-close-" + cardWrap.index
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 22; height: 22; radius: 6
                                            color: closeArea.containsMouse ? ctrl.kit.coral : ctrl.kit.face
                                            border.width: 1.5; border.color: ctrl.kit.ink
                                            Text {
                                                anchors.centerIn: parent
                                                text: "\ue711"
                                                font.family: ctrl.kit.iconFont.family; font.pixelSize: 9
                                                color: closeArea.containsMouse ? ctrl.kit.onFill : ctrl.kit.text
                                            }
                                            MouseArea {
                                                id: closeArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: ctrl.beginDismiss(cardWrap.uid)
                                            }
                                        }
                                    }
                                }

                                // ZONE 2: Editorial Headline & Body
                                Column {
                                    id: bodyZone
                                    x: 15
                                    y: headerBand.y + headerBand.height + 10
                                    width: parent.width - 28
                                    spacing: 4

                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: cardWrap.title
                                        textFormat: Text.PlainText
                                        font.family: "Segoe UI"; font.pixelSize: 14; font.weight: Font.ExtraBold
                                        color: ctrl.kit.text
                                    }

                                    Text {
                                        visible: cardWrap.body !== ""
                                        width: parent.width
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                        lineHeight: 1.24
                                        text: cardWrap.body
                                        textFormat: Text.PlainText
                                        font.family: "Segoe UI"; font.pixelSize: 12
                                        color: ctrl.kit.secondary
                                    }
                                }

                                // ZONE 3: Chunky Framed Countdown Meter
                                Rectangle {
                                    visible: ctrl.cfg.showProgress && cardWrap.totalMs > 0
                                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 15; rightMargin: win.frameDocked && win.isRight ? 14 : 12; bottomMargin: 8 }
                                    height: 6; radius: 3
                                    color: ctrl.kit.inset
                                    border.width: 1; border.color: ctrl.kit.ink
                                    Rectangle {
                                        x: 1; y: 1; height: parent.height - 2; radius: 2
                                        width: Math.max(0, Math.round((parent.width - 2) * cardWrap.progress))
                                        color: cardWrap.accentTone
                                    }
                                }
                            }
                        }
                    }
                }
                    }
                }

                // Workspace-side Clear All pill when top-anchored so the 1st toast stays flush against the top frame edge
                Item {
                    visible: ctrl.toastCount >= 2 && win.isTop
                    width: ctrl.cardWidth
                    height: 28
                    Raised {
                        objectName: "toast-clear-all"
                        anchors { right: win.isLeft ? undefined : parent.right; left: win.isLeft ? parent.left : undefined; verticalCenter: parent.verticalCenter }
                        look: ctrl.kit; height: 26
                        glyph: "\ue74d"; glyphSize: 11
                        label: "Clear all (" + ctrl.toastCount + ")"
                        fill: ctrl.kit.paper
                        onClicked: ctrl.dismissAll()
                    }
                }
            }
        }
    }
}
