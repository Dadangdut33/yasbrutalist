pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "../../shell/BrutMenu"

// Revamped Neo-Brutalist Dock / Taskbar widget:
// - Keyed ListModel so live window updates NEVER destroy hovered dock buttons mid-preview
// - Per-icon smooth magnification & workspace lift on hover (individual icon enlarges, never the whole dock)
// - Built-in App & Everything Launcher button configurable at Start, Center, or End
// - Live DWM WindowThumbnail previews + real-time CPU / RAM / GPU / process count stats
Item {
    id: taskbar

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Look look: Look {
        theme: taskbar.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    readonly property QtObject settings: QtObject {
        property bool grouping: true
        property bool showCount: true
        property bool showIndicator: true
        property string middleClick: "launch" // "launch", "close", "none"
        property int iconSize: 24
        property bool onlyThisScreen: false
        property bool launcherEnabled: true
        property string launcherPosition: "start" // "start", "center", "end"
        property string launcherMode: "popup" // "popup", "overlay"
        property bool everythingSearch: true
        property string everythingBackend: "auto"
        property bool preview: true
        property bool showProcessStats: true
        property int previewWidth: 240
        property int previewDelay: 300
        property bool peek: true
        property int spacing: 8
        property color textColor: taskbar.look.text
        property color indicatorColor: taskbar.look.accent
        property color countTextColor: taskbar.look.onFill
    }

    readonly property bool vertical: bar.vertical
    readonly property int tileSize: Math.max(32, settings.iconSize + 14)

    // Flat ordered dock entries: launcher + dividers + pinned apps + unpinned running apps
    readonly property var dockItems: {
        const pinned = []
        const others = []
        for (const app of apps.apps ?? []) {
            const into = app.pinned ? pinned : others
            const wins = app.windows ?? []
            if (settings.grouping || wins.length === 0)
                into.push({ kind: "app", key: app.id ?? "", app: app, windows: wins })
            else
                for (const w of wins)
                    into.push({ kind: "app", key: "window:" + w.hwnd, app: app, windows: [w] })
        }
        const appEntries = pinned.slice()
        if (pinned.length > 0 && others.length > 0)
            appEntries.push({ kind: "divider", key: "div-pinned" })
        for (const o of others) appEntries.push(o)

        if (!settings.launcherEnabled) return appEntries

        const launcherItem = { kind: "launcher", key: "dock-launcher" }
        const pos = settings.launcherPosition || "start"
        if (pos === "end") {
            if (appEntries.length > 0) appEntries.push({ kind: "divider", key: "div-launch-end" })
            appEntries.push(launcherItem)
            return appEntries
        }
        if (pos === "center") {
            const pureApps = pinned.concat(others)
            if (pureApps.length === 0) return [launcherItem]
            const mid = Math.ceil(pureApps.length / 2)
            const leftHalf = pureApps.slice(0, mid)
            const rightHalf = pureApps.slice(mid)
            const out = leftHalf.concat([{ kind: "divider", key: "div-launch-l" }, launcherItem])
            if (rightHalf.length > 0) out.push({ kind: "divider", key: "div-launch-r" }, ...rightHalf)
            return out
        }
        // Default: "start"
        const startOut = [launcherItem]
        if (appEntries.length > 0) startOut.push({ kind: "divider", key: "div-launch-start" })
        return startOut.concat(appEntries)
    }

    readonly property var itemsByKey: {
        const map = {}
        for (const item of dockItems) map[item.key] = item
        return map
    }

    ListModel { id: dockModel }

    // Diff keys into ListModel in-place so existing dock icon delegates are NEVER recreated when windows change
    function syncDockModel() {
        const keys = dockItems.map(it => String(it.key))
        const keep = new Set(keys)
        for (let i = dockModel.count - 1; i >= 0; --i) {
            if (!keep.has(dockModel.get(i).key)) dockModel.remove(i)
        }
        for (let i = 0; i < keys.length; ++i) {
            const k = keys[i]
            let found = -1
            for (let j = i; j < dockModel.count; ++j) {
                if (dockModel.get(j).key === k) { found = j; break }
            }
            if (found === -1) dockModel.insert(i, { key: k })
            else if (found !== i) dockModel.move(found, i, 1)
        }
    }

    onDockItemsChanged: syncDockModel()
    Component.onCompleted: syncDockModel()
    Component.onDestruction: previewWin.dismiss()

    implicitWidth: Math.max(tileSize, buttonList.implicitWidth)
    implicitHeight: Math.max(tileSize, buttonList.implicitHeight)

    TaskbarApps {
        id: apps
        screenName: taskbar.settings.onlyThisScreen ? taskbar.bar.screenName : ""
        strictFiltering: true
    }

    TaskbarPreview {
        id: previewWin
        host: taskbar
        backend: apps
        itemsByKey: taskbar.itemsByKey
        look: taskbar.look
        allowed: taskbar.settings.preview
        peek: taskbar.settings.peek
        showProcessStats: taskbar.settings.showProcessStats
        previewDelay: taskbar.settings.previewDelay
        previewWidth: taskbar.settings.previewWidth
        edge: taskbar.bar.edge
        vertical: taskbar.vertical
    }

    // Context menu for right-clicking a taskbar / dock icon
    property var menuTarget: null
    BrutMenu {
        id: appMenu
        look: taskbar.look
        BrutMenuHeader {
            look: taskbar.look
            divider: false
            title: taskbar.menuTarget?.app?.name || taskbar.menuTarget?.windows?.[0]?.title || "Application"
        }
        BrutMenuItem {
            look: taskbar.look
            glyph: taskbar.menuTarget?.app?.pinned ? "\ue77a" : "\ue718"
            visible: !!taskbar.menuTarget?.app?.id
            text: taskbar.menuTarget?.app?.pinned ? "Unpin from dock" : "Pin to dock"
            onTriggered: {
                const t = taskbar.menuTarget
                if (!t?.app?.id) return
                if (t.app.pinned) apps.unpin(t.app.id)
                else apps.pin(t.app.id, t.windows?.[0]?.hwnd ?? 0)
            }
        }
        BrutMenuItem {
            look: taskbar.look
            glyph: "\ue8a7"
            visible: !!taskbar.menuTarget?.app?.id
            text: "Open new window"
            onTriggered: if (taskbar.menuTarget?.app?.id) apps.launch(taskbar.menuTarget.app.id)
        }
        BrutSeparator { look: taskbar.look; visible: (taskbar.menuTarget?.windows?.length ?? 0) > 0 }
        BrutMenuItem {
            look: taskbar.look
            glyph: "\ue8bb"
            visible: (taskbar.menuTarget?.windows?.length ?? 0) > 0
            text: (taskbar.menuTarget?.windows?.length ?? 0) > 1 ? "Close all windows" : "Close window"
            onTriggered: {
                for (const w of taskbar.menuTarget?.windows ?? [])
                    apps.close(w.hwnd)
            }
        }
    }

    GridLayout {
        id: buttonList
        anchors.centerIn: parent
        columns: taskbar.vertical ? 1 : Math.max(1, dockModel.count)
        rowSpacing: taskbar.settings.spacing
        columnSpacing: taskbar.settings.spacing

        Repeater {
            model: dockModel
            delegate: Item {
                id: slotWrap
                required property string key
                readonly property var entry: taskbar.itemsByKey[key] ?? ({ kind: "divider", key: key, windows: [] })
                readonly property bool isDivider: entry.kind === "divider"
                readonly property bool isLauncher: entry.kind === "launcher"
                readonly property var wins: entry.windows ?? []
                readonly property bool running: !isDivider && !isLauncher && wins.length > 0
                readonly property bool active: !isDivider && !isLauncher && wins.some(w => !!w.active)
                readonly property bool flashing: !isDivider && !isLauncher && wins.some(w => !!w.flashing)
                readonly property bool hoveredAny: (!isDivider && !isLauncher && btnHover.hovered) || (isLauncher && launchHover.hovered)

                z: hoveredAny ? 20 : 1
                Layout.alignment: Qt.AlignCenter
                implicitWidth: isDivider ? (taskbar.vertical ? Math.max(18, taskbar.tileSize - 10) : 6) : taskbar.tileSize
                implicitHeight: isDivider ? (taskbar.vertical ? 6 : Math.max(18, taskbar.tileSize - 10)) : taskbar.tileSize

                // --- 1. CRISP INK DIVIDER ---
                Rectangle {
                    visible: slotWrap.isDivider
                    anchors.centerIn: parent
                    width: taskbar.vertical ? parent.width : 2
                    height: taskbar.vertical ? 2 : parent.height
                    radius: 1
                    color: taskbar.look.ink
                    opacity: 0.42
                }

                // --- 2. BUILT-IN NEO-BRUTALIST APP & EVERYTHING LAUNCHER BUTTON ---
                Item {
                    id: launcherSlot
                    objectName: "dock-launcher-btn"
                    visible: slotWrap.isLauncher
                    anchors.fill: parent

                    property real hoverScale: launchTap.pressed ? 0.92 : launchHover.hovered ? 1.18 : 1.0
                    Behavior on hoverScale { enabled: Motion.speed > 0; NumberAnimation { duration: Motion.ms(140); easing.type: Easing.OutBack } }
                    property real hoverLift: launchHover.hovered && !launchTap.pressed ? 4 : 0
                    Behavior on hoverLift { enabled: Motion.speed > 0; NumberAnimation { duration: Motion.ms(130); easing.type: Easing.OutCubic } }

                    scale: hoverScale
                    transform: Translate {
                        x: taskbar.vertical ? (taskbar.bar.edge === "right" ? -launcherSlot.hoverLift : launcherSlot.hoverLift) : 0
                        y: !taskbar.vertical ? (taskbar.bar.edge === "top" ? launcherSlot.hoverLift : -launcherSlot.hoverLift) : 0
                    }

                    // Hard neo-brutalist offset shadow
                    Rectangle {
                        x: launchTap.pressed ? 1 : 2
                        y: launchTap.pressed ? 1 : 2
                        width: parent.width; height: parent.height
                        radius: 10
                        color: taskbar.look.ink
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: launchHover.hovered ? taskbar.look.accent : taskbar.look.yellow
                        border.width: 2; border.color: taskbar.look.ink
                        Behavior on color { enabled: Motion.speed > 0; ColorAnimation { duration: Motion.ms(90) } }

                        Text {
                            anchors.centerIn: parent
                            text: "\ue721"
                            font.family: taskbar.look.iconFont.family
                            font.pixelSize: Math.max(14, Math.round(taskbar.settings.iconSize * 0.78))
                            font.weight: Font.Black
                            color: taskbar.look.onFill
                        }
                    }

                    Accessible.role: Accessible.Button
                    Accessible.name: "Open App & Everything Launcher"

                    HoverHandler {
                        id: launchHover
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        id: launchTap
                        onTapped: {
                            previewWin.dismiss()
                            const pt = slotWrap.mapToGlobal(0, 0)
                            Shell.openLauncher(taskbar.bar.screenName, {
                                mode: taskbar.settings.launcherMode === "overlay" ? "overlay" : "popup",
                                edge: taskbar.bar.edge,
                                anchorRect: Qt.rect(pt.x, pt.y, slotWrap.width, slotWrap.height)
                            })
                        }
                    }
                }

                // --- 3. NEO-BRUTALIST APP TILE WITH PER-ICON MAGNIFICATION ---
                Item {
                    id: btn
                    visible: !slotWrap.isDivider && !slotWrap.isLauncher
                    anchors.fill: parent
                    objectName: "dock-app-" + slotWrap.key

                    property real hoverScale: btnTap.pressed ? 0.92 : btnHover.hovered ? 1.18 : 1.0
                    Behavior on hoverScale { enabled: Motion.speed > 0; NumberAnimation { duration: Motion.ms(140); easing.type: Easing.OutBack } }
                    property real hoverLift: btnHover.hovered && !btnTap.pressed ? 4 : 0
                    Behavior on hoverLift { enabled: Motion.speed > 0; NumberAnimation { duration: Motion.ms(130); easing.type: Easing.OutCubic } }

                    // Enlarge ONLY this icon tile smoothly on hover
                    Item {
                        anchors.fill: parent
                        scale: btn.hoverScale
                        transform: Translate {
                            x: taskbar.vertical ? (taskbar.bar.edge === "right" ? -btn.hoverLift : btn.hoverLift) : 0
                            y: !taskbar.vertical ? (taskbar.bar.edge === "top" ? btn.hoverLift : -btn.hoverLift) : 0
                        }

                        // Hard neo-brutalist offset shadow when active, flashing, or hovered
                        Rectangle {
                            visible: slotWrap.active || btnHover.hovered || slotWrap.flashing
                            x: btnTap.pressed ? 1 : 2
                            y: btnTap.pressed ? 1 : 2
                            width: parent.width; height: parent.height
                            radius: 10
                            color: taskbar.look.ink
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 10
                            color: slotWrap.flashing ? taskbar.look.coral
                                : slotWrap.active ? taskbar.look.highlight
                                : btnHover.hovered ? taskbar.look.face
                                : slotWrap.running ? Qt.alpha(taskbar.look.inset, 0.72)
                                : Qt.alpha(taskbar.look.face, 0.45)
                            border.width: slotWrap.active || btnHover.hovered || slotWrap.flashing ? 2 : 1.5
                            border.color: slotWrap.active || btnHover.hovered || slotWrap.running ? taskbar.look.ink : Qt.alpha(taskbar.look.ink, 0.35)
                            Behavior on color { enabled: Motion.speed > 0; ColorAnimation { duration: Motion.ms(90) } }

                            Image {
                                anchors.centerIn: parent
                                width: taskbar.settings.iconSize
                                height: taskbar.settings.iconSize
                                sourceSize: Qt.size(taskbar.settings.iconSize * 2, taskbar.settings.iconSize * 2)
                                source: slotWrap.entry.app?.icon || slotWrap.wins[0]?.icon || ""
                                smooth: true

                                Text {
                                    visible: parent.status !== Image.Ready
                                    anchors.centerIn: parent
                                    text: "\ue737"
                                    font.family: taskbar.look.iconFont.family
                                    font.pixelSize: Math.max(14, taskbar.settings.iconSize - 4)
                                    color: taskbar.settings.textColor
                                }
                            }

                            // Running / active indicator pill
                            Rectangle {
                                visible: taskbar.settings.showIndicator && slotWrap.running
                                anchors.horizontalCenter: taskbar.vertical ? undefined : parent.horizontalCenter
                                anchors.verticalCenter: taskbar.vertical ? parent.verticalCenter : undefined
                                anchors.bottom: !taskbar.vertical ? parent.bottom : undefined
                                anchors.bottomMargin: 2
                                anchors.left: taskbar.vertical ? parent.left : undefined
                                anchors.leftMargin: 2
                                width: taskbar.vertical ? 4 : (slotWrap.active ? 18 : 8)
                                height: taskbar.vertical ? (slotWrap.active ? 18 : 8) : 4
                                radius: 2
                                color: slotWrap.active ? taskbar.settings.indicatorColor : taskbar.look.ink
                                border.width: slotWrap.active ? 1 : 0
                                border.color: taskbar.look.ink
                                Behavior on width { enabled: Motion.speed > 0; NumberAnimation { duration: Motion.ms(110) } }
                                Behavior on height { enabled: Motion.speed > 0; NumberAnimation { duration: Motion.ms(110) } }
                            }

                            // Window count badge (when 2+ grouped windows)
                            Rectangle {
                                visible: taskbar.settings.showCount && slotWrap.wins.length > 1
                                anchors { right: parent.right; top: parent.top; margins: -3 }
                                height: 16
                                width: Math.max(16, cntTxt.implicitWidth + 6)
                                radius: 8
                                color: taskbar.look.yellow
                                border.width: 1.5; border.color: taskbar.look.ink
                                Text {
                                    id: cntTxt
                                    anchors.centerIn: parent
                                    text: String(slotWrap.wins.length)
                                    font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                                    color: taskbar.settings.countTextColor
                                }
                            }
                        }
                    }

                    Accessible.role: Accessible.Button
                    Accessible.name: slotWrap.entry.app?.name || slotWrap.wins[0]?.title || "App"

                    HoverHandler {
                        id: btnHover
                        cursorShape: Qt.PointingHandCursor
                        onHoveredChanged: previewWin.hoverButton(btn, slotWrap.key, hovered)
                    }

                    TapHandler {
                        id: btnTap
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        onTapped: (point, mouseButton) => {
                            previewWin.pressButton(slotWrap.key)
                            if (mouseButton === Qt.RightButton) {
                                taskbar.menuTarget = slotWrap.entry
                                appMenu.popup()
                                return
                            }
                            if (mouseButton === Qt.MiddleButton) {
                                if (taskbar.settings.middleClick === "close" && slotWrap.wins.length > 0)
                                    apps.close(slotWrap.wins[0].hwnd)
                                else if (taskbar.settings.middleClick === "launch" && slotWrap.entry.app?.id)
                                    apps.launch(slotWrap.entry.app.id)
                                return
                            }
                            if (slotWrap.wins.length > 0)
                                apps.activate(slotWrap.wins[0].hwnd)
                            else if (slotWrap.entry.app?.id)
                                apps.launch(slotWrap.entry.app.id)
                        }
                    }
                }
            }
        }
    }
}
