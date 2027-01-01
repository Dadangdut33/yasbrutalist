pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Common
import "../../shell/BrutKit"
import "../../shell/BrutSkin"

// Neo-brutalist Dock / Taskbar live window preview popup.
// Keyed by stable app/window key (never breaks when TaskbarApps refreshes mid-hover),
// displays live DWM WindowThumbnail previews alongside real-time CPU / RAM / GPU / process count stats.
PopupWindow {
    id: preview

    required property Item host
    required property TaskbarApps backend
    required property var itemsByKey
    required property Look look
    required property bool allowed
    required property bool peek
    required property bool showProcessStats
    required property int previewDelay
    required property int previewWidth
    required property string edge
    required property bool vertical

    property string previewKey: ""
    property string hoveredKey: ""
    property string pendingKey: ""
    property string clickedKey: ""
    property Item pendingItem: null
    property rect anchorRect
    property rect screenArea
    property int peekingHwnd: 0
    property real reveal: 0
    property var statsCache: ({})
    property string activeProcess: ""
    property int activeHwnd: 0

    readonly property var currentEntry: previewKey ? (itemsByKey[previewKey] ?? null) : null
    readonly property var windows: currentEntry?.windows ?? []
    readonly property int cardWidth: Math.max(200, Math.min(340, previewWidth))
    readonly property int thumbHeight: Math.round(cardWidth * 9 / 16)
    readonly property int statsHeight: showProcessStats ? 44 : 0
    readonly property int cardHeight: thumbHeight + 44 + (showProcessStats ? statsHeight + 8 : 0)
    readonly property int cols: Math.max(1, Math.min(Math.max(1, windows.length), Math.floor((Math.max(400, screenArea.width) - 40) / (cardWidth + 10))))
    readonly property int rows: Math.max(1, Math.ceil(Math.max(1, windows.length) / cols))
    readonly property int surfaceWidth: cols * cardWidth + (cols - 1) * 8 + 18
    readonly property int surfaceHeight: rows * cardHeight + (rows - 1) * 8 + 18
    readonly property string statsScript: decodeURIComponent(Qt.resolvedUrl("proc_stats.ps1").toString().replace("file:///", ""))

    objectName: "dock-preview-popup"
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    width: surfaceWidth + look.shadow
    height: surfaceHeight + look.shadow

    function formatRam(mb) {
        const v = Math.max(0, Number(mb) || 0)
        return v >= 1024 ? (v / 1024).toFixed(1) + " GB" : Math.round(v) + " MB"
    }

    function statsLine(procName) {
        const key = String(procName || "").replace(/\.exe$/i, "").toLowerCase()
        const s = statsCache[key]
        if (!s || !s.count) return "Measuring CPU · RAM · GPU…"
        const cpu = Number(s.cpu || 0).toFixed(1)
        const gpu = Number(s.gpu || 0).toFixed(1)
        const ram = formatRam(s.ramMb)
        const n = s.count
        return "CPU: " + cpu + "% · RAM: " + ram + " · GPU: " + gpu + "% · " + n + (n === 1 ? " process" : " processes")
    }

    function fetchStats(procName, hwnd) {
        if (!showProcessStats || (!procName && !hwnd)) return
        activeProcess = procName || ""
        activeHwnd = hwnd || 0
        if (statsProc.running) return
        const args = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", statsScript
        ]
        if (activeProcess) args.push("-ProcessName", activeProcess)
        if (activeHwnd > 0) args.push("-Hwnd", String(activeHwnd))
        statsProc.command = args
        if (typeof statsProc.run === "function") statsProc.run()
        else if (typeof statsProc.start === "function") statsProc.start()
    }

    function placePopup() {
        const a = anchorRect
        const s = screenArea
        const gap = 10
        let tx = edge === "left" ? a.x + a.width + gap
            : edge === "right" ? a.x - width - gap
            : a.x + a.width / 2 - width / 2
        let ty = edge === "bottom" ? a.y - height - gap
            : edge === "top" ? a.y + a.height + gap
            : a.y + a.height / 2 - height / 2
        x = Math.round(Math.max(s.x + 8, Math.min(tx, s.x + s.width - width - 8)))
        y = Math.round(Math.max(s.y + 8, Math.min(ty, s.y + s.height - height - 8)))
    }

    // Compatible with both stable key string and legacy object data in tests
    function hoverButton(item, keyOrData, entered) {
        const key = typeof keyOrData === "string" ? keyOrData : (keyOrData?.key ?? "")
        if (entered) {
            hoveredKey = key
        } else {
            if (hoveredKey === key) hoveredKey = ""
            if (clickedKey === key) clickedKey = ""
        }
        if (!allowed) return
        const data = typeof keyOrData === "object" && keyOrData ? keyOrData : (itemsByKey[key] ?? null)
        const hasWindows = (data?.windows?.length ?? 0) > 0
        if (entered && hasWindows && clickedKey !== key) {
            hideTimer.stop()
            pendingKey = key
            pendingItem = item
            if (visible || previewDelay <= 0) showNow()
            else showTimer.restart()
        } else if (!hoveredKey) {
            showTimer.stop()
            if (visible) hideTimer.restart()
        }
    }

    function showNow() {
        const key = pendingKey
        const item = pendingItem
        const data = key ? (itemsByKey[key] ?? null) : null
        if (!key || !item || !data || !data.windows || data.windows.length === 0 || key !== hoveredKey)
            return
        const pt = item.mapToGlobal(0, 0)
        const scr = host.Screen ?? Qt.application.screens[0]
        if (scr) preview.screen = scr
        anchorRect = Qt.rect(pt.x, pt.y, item.width, item.height)
        screenArea = Qt.rect(scr?.virtualX ?? 0, scr?.virtualY ?? 0, scr?.width ?? 1920, scr?.height ?? 1080)
        previewKey = key
        placePopup()
        show()
        raise()
        if (Motion.ms(130) <= 0) reveal = 1
        else revealAnim.restart()
        Qt.callLater(() => { if (preview.visible) preview.placePopup() })
        const firstWin = data.windows[0]
        fetchStats(firstWin?.process ?? data.app?.process ?? "", firstWin?.hwnd ?? 0)
    }

    function pressButton(keyOrItem) {
        clickedKey = typeof keyOrItem === "string" ? keyOrItem : hoveredKey
        dismiss()
    }

    function dismiss() {
        showTimer.stop()
        hideTimer.stop()
        pendingKey = ""
        pendingItem = null
        previewKey = ""
        stopPeek()
        hide()
        reveal = 0
    }

    function stopPeek() {
        if (peekingHwnd !== 0 && backend && backend.peekAvailable) {
            backend.peek(0, [preview, host.Window.window])
        }
        peekingHwnd = 0
    }

    onWindowsChanged: {
        if (visible && windows.length === 0) dismiss()
    }

    Process {
        id: statsProc
        format: "json"
        timeout: 4000
        onFinished: {
            if (data && data.name) {
                const key = String(data.name).replace(/\.exe$/i, "").toLowerCase()
                const next = Object.assign({}, preview.statsCache)
                next[key] = data
                preview.statsCache = next
            }
        }
    }

    Timer {
        id: showTimer
        interval: Math.max(25, preview.previewDelay)
        onTriggered: preview.showNow()
    }

    Timer {
        id: hideTimer
        interval: 280
        onTriggered: {
            if (preview.visible && !popupHover.hovered && !preview.hoveredKey)
                preview.dismiss()
        }
    }

    Timer {
        interval: 2200
        repeat: true
        running: preview.visible && preview.showProcessStats && preview.windows.length > 0
        onTriggered: {
            const w = preview.windows[0]
            if (w) preview.fetchStats(w.process ?? "", w.hwnd ?? 0)
        }
    }

    NumberAnimation {
        id: revealAnim
        target: preview; property: "reveal"
        from: 0; to: 1; duration: Motion.popupMs(195); easing.type: Easing.OutCubic
    }

    onSurfaceWidthChanged: if (visible) placePopup()
    onSurfaceHeightChanged: if (visible) placePopup()

    // Offset neo-brutalist hard shadow
    Rectangle {
        opacity: preview.reveal
        scale: Motion.zoom(preview.reveal)
        transform: Translate { y: Motion.slide(preview.reveal) }
        x: preview.look.shadow; y: preview.look.shadow
        width: preview.surfaceWidth; height: preview.surfaceHeight
        radius: 14
        color: preview.look.slab
        border.width: 2; border.color: preview.look.ink
    }

    // Main preview surface
    Rectangle {
        id: surface
        opacity: preview.reveal
        scale: Motion.zoom(preview.reveal)
        transform: Translate { y: Motion.slide(preview.reveal) }
        width: preview.surfaceWidth; height: preview.surfaceHeight
        radius: 14
        color: Qt.alpha(preview.look.paper, Skin.popupOpacity)
        border.width: 2; border.color: preview.look.ink

        HoverHandler {
            id: popupHover
            onHoveredChanged: {
                if (hovered) hideTimer.stop()
                else hideTimer.restart()
            }
        }

        Grid {
            x: 9; y: 9
            columns: preview.cols
            spacing: 8

            Repeater {
                model: preview.windows
                delegate: Rectangle {
                    id: card
                    required property var modelData
                    readonly property int hwnd: Number(modelData.hwnd ?? 0)
                    readonly property string procName: modelData.process ?? preview.currentEntry?.app?.process ?? ""
                    objectName: "dock-preview-card"
                    width: preview.cardWidth
                    height: preview.cardHeight
                    radius: 10
                    color: cardHover.hovered ? preview.look.highlight : preview.look.face
                    border.width: 2; border.color: preview.look.ink

                    HoverHandler {
                        id: cardHover
                        cursorShape: Qt.PointingHandCursor
                        onHoveredChanged: {
                            if (hovered && preview.peek && preview.backend?.peekAvailable) {
                                preview.backend.peek(card.hwnd, [preview, preview.host.Window.window])
                                preview.peekingHwnd = card.hwnd
                            } else if (!hovered && preview.peekingHwnd === card.hwnd) {
                                preview.stopPeek()
                            }
                        }
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onTapped: (point, mouseButton) => {
                            if (mouseButton === Qt.MiddleButton) {
                                preview.backend.close(card.hwnd)
                            } else {
                                preview.dismiss()
                                preview.backend.focus(card.hwnd)
                            }
                        }
                    }

                    // Header: App icon + Window title + Close button
                    Item {
                        id: head
                        x: 8; y: 6
                        width: parent.width - 16; height: 26

                        Image {
                            id: appIcon
                            anchors.verticalCenter: parent.verticalCenter
                            width: 18; height: 18; sourceSize: Qt.size(36, 36)
                            source: card.modelData.icon ?? preview.currentEntry?.app?.icon ?? ""
                            Text {
                                visible: parent.status !== Image.Ready
                                anchors.centerIn: parent
                                text: "\ue756"
                                font.family: preview.look.iconFont.family; font.pixelSize: 14
                                color: preview.look.text
                            }
                        }

                        Text {
                            anchors { left: appIcon.right; leftMargin: 8; right: closeBtn.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                            text: card.modelData.title || preview.currentEntry?.app?.name || "Window"
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font: preview.look.strongFont
                            color: preview.look.text
                        }

                        Rectangle {
                            id: closeBtn
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            width: 22; height: 22; radius: 6
                            color: closeHover.hovered ? preview.look.coral : "transparent"
                            border.width: closeHover.hovered ? 2 : 0; border.color: preview.look.ink
                            Text {
                                anchors.centerIn: parent
                                text: "\ue8bb"
                                font.family: preview.look.iconFont.family; font.pixelSize: 10
                                color: closeHover.hovered ? preview.look.onFill : preview.look.secondary
                            }
                            HoverHandler { id: closeHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                onTapped: preview.backend.close(card.hwnd)
                            }
                        }
                    }

                    // Live DWM WindowThumbnail preview
                    Rectangle {
                        id: thumbFrame
                        x: 8; y: 36
                        width: parent.width - 16
                        height: preview.thumbHeight
                        radius: 8
                        color: preview.look.inset
                        border.width: 2; border.color: preview.look.ink
                        clip: true

                        WindowThumbnail {
                            visible: preview.visible && card.hwnd > 0
                            readonly property real aspect: sourceWidth > 0 && sourceHeight > 0
                                ? sourceWidth / sourceHeight : parent.width / Math.max(1, parent.height)
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 4, (parent.height - 4) * aspect)
                            height: width / Math.max(0.1, aspect)
                            hwnd: card.hwnd
                        }
                    }

                    // Process Resource Stats Pill (CPU · RAM · GPU · N processes)
                    Rectangle {
                        objectName: "dock-preview-stats"
                        visible: preview.showProcessStats
                        x: 8; y: thumbFrame.y + thumbFrame.height + 7
                        width: parent.width - 16
                        height: preview.statsHeight
                        radius: 8
                        color: preview.look.accent
                        border.width: 2; border.color: preview.look.ink

                        Text {
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8; topMargin: 3; bottomMargin: 3 }
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            text: preview.statsLine(card.procName)
                            textFormat: Text.PlainText
                            font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
                            color: preview.look.onFill
                        }
                    }
                }
            }
        }
    }
}
