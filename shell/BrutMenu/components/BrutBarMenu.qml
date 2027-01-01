pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Bar
import "../../BrutKit"
import "../../BrutShell"
import "../../BrutShell/Model.js" as Model

// Dynamic, user-customizable bar right-click context menu driven by Model.barMenuSettings(Shell.state).
// When right-clicking over a bar widget (and widgetContextMenu is enabled), shows a focused Widget Settings
// menu for that widget with a 1-click option to switch to the full Bar Menu.
Window {
    id: barMenu

    required property BarBase bar
    required property point position
    required property rect area
    property bool selfManaged: true
    property string targetWidget: ""
    property bool forceBarMenu: false

    readonly property var cfg: Model.barMenuSettings(Shell.state)
    readonly property Look look: Look {
        theme: barMenu.bar.theme
    }
    property string resolvedWidget: ""

    // Dedicated Settings pages owned by specific widgets (shown as a 1-click shortcut in Widget Settings menu)
    readonly property var dedicatedPages: ({
        GitHub: { page: 25, label: "GitHub Settings", glyph: "github" },
        Performance: { page: 27, label: "System Monitor Settings", glyph: "\ue9d9" },
        Gpu: { page: 27, label: "System Monitor Settings", glyph: "\ue9d9" },
        Memory: { page: 27, label: "System Monitor Settings", glyph: "\ue9d9" },
        Cpu: { page: 27, label: "System Monitor Settings", glyph: "\ue9d9" },
        Disk: { page: 27, label: "System Monitor Settings", glyph: "\ue9d9" },
        AiUsage: { page: 24, label: "AI Usage Settings", glyph: "\ue99a" },
        BrutTheme: { page: 4, label: "Appearance Settings", glyph: "\ue790" },
        BrutClock: { page: 18, label: "Calendar Settings", glyph: "\ue787" },
        Network: { page: 19, label: "Network Settings", glyph: "\ueda3" },
        Volume: { page: 11, label: "OSD Settings", glyph: "\ue767" },
        VolumeBrightness: { page: 11, label: "OSD Settings", glyph: "\ue767" },
        ActiveKeys: { page: 11, label: "OSD Settings", glyph: "\ue767" },
        Notifications: { page: 22, label: "Notification Settings", glyph: "\uea8f" },
        ScreenTime: { page: 20, label: "Screen Time Settings", glyph: "\ue916" },
        FileShelf: { page: 21, label: "File Shelf Settings", glyph: "\ue8b7" },
        NetworkTraffic: { page: 19, label: "Network Settings", glyph: "\ueda3" },
        Lyrics: { page: 17, label: "Lyrics Settings", glyph: "\ue8d6" },
        Media: { page: 17, label: "Lyrics Settings", glyph: "\ue8d6" },
        Agenda: { page: 18, label: "Calendar Settings", glyph: "\ue787" },
        Reminder: { page: 18, label: "Calendar Settings", glyph: "\ue787" },
        WallpaperChooser: { page: 7, label: "Wallpaper Settings", glyph: "\ue91b" },
        Clipboard: { page: 10, label: "Clipboard Settings", glyph: "\ue77f" },
        ClipboardPlus: { page: 10, label: "Clipboard Settings", glyph: "\ue77f" },
        Launcher: { page: 15, label: "Launcher Settings", glyph: "\ue721" },
        Dashboard: { page: 16, label: "Dashboard Settings", glyph: "\ue8a9" },
        ControlCenter: { page: 6, label: "Control Center Settings", glyph: "\ue9e9" },
        Taskbar: { page: 3, label: "Dock Settings", glyph: "\ue8a1" }
    })

    // At the click, opening away from the bar's edge, and inside the screen
    readonly property real menuX: Math.max(area.x, Math.min(bar.edge === "right" ? position.x - menu.width : position.x,
        area.x + area.width - menu.width))
    readonly property real menuY: Math.max(area.y, Math.min(bar.edge === "bottom" ? position.y - menu.implicitHeight : position.y,
        area.y + area.height - menu.implicitHeight))

    title: resolvedWidget ? "Widget menu" : "Bar menu"
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
    color: "transparent"
    x: menuX
    y: menuY
    width: menu.width
    height: menu.implicitHeight

    function detectWidgetAt(pos) {
        if (!bar || !bar.slots) return ""
        const pad = Number(bar.chipPadding ?? 8)
        const crossPad = 6
        for (const slot of bar.slots) {
            if (!slot?.content?.children) continue
            for (const loader of slot.content.children) {
                if (!loader || !loader.visible || !loader.modelData?.name) continue
                const rawName = String(loader.modelData.name)
                if (rawName === "BrutHotkeys") continue
                const w = Number(loader.width) || 0
                const h = Number(loader.height) || 0
                if (w <= 0 || h <= 0) continue
                const tl = loader.mapToGlobal(0, 0)
                const px = bar.vertical ? crossPad : pad
                const py = bar.vertical ? pad : crossPad
                if (pos.x >= tl.x - px && pos.x <= tl.x + w + px
                        && pos.y >= tl.y - py && pos.y <= tl.y + h + py) {
                    return Model.widgetId(rawName)
                }
            }
        }
        return ""
    }

    function resolveDynamicLabel(entry) {
        if (entry.label) return entry.label
        if (entry.type === "builtin") {
            if (entry.action === "toggleGrid")
                return Shell.gridVisible ? "Hide Desktop Grid" : "Show Desktop Grid"
            if (entry.action === "toggleAutoHide")
                return barMenu.bar.context.autoHide ? "Disable Auto Hide" : "Enable Auto Hide"
            return Model.barMenuActionMeta(entry.action)?.label ?? entry.action
        }
        return entry.label || "Custom action"
    }

    function resolveDynamicGlyph(entry) {
        if (!barMenu.cfg.showIcons) return ""
        if (entry.glyph) return entry.glyph
        if (entry.type === "builtin") {
            if (entry.action === "toggleAutoHide")
                return barMenu.bar.context.autoHide ? "\ue718" : "\ue77a"
            return Model.barMenuActionMeta(entry.action)?.glyph ?? ""
        }
        return entry.glyph || "\ue756"
    }

    function executeEntry(entry) {
        if (!entry) return
        if (entry.type === "widgetSettings") {
            Shell.openWidgetSettings(barMenu.bar, entry.widget)
            return
        }
        if (entry.type === "barSettings") {
            Shell.openBarSettings(barMenu.bar)
            return
        }
        if (entry.type === "settingsPage") {
            Shell.openSettingsPage(entry.page)
            return
        }
        if (entry.type === "openBarMenu") {
            const b = barMenu.bar
            const p = barMenu.position
            Qt.callLater(() => Shell.openWidgetContextMenu(b, "", p, true))
            return
        }
        if (entry.type === "builtin") {
            Shell.triggerBarMenuAction(entry.action, barMenu.bar)
            return
        }
        if (entry.type === "custom") {
            if (entry.kind === "command") Shell.runCustomCommand(entry.command ?? "")
            else if (entry.kind === "url") {
                const u = String(entry.url ?? "").trim()
                if (u) Qt.openUrlExternally(u)
            } else if (entry.kind === "shell") {
                Shell.triggerBarMenuAction(entry.action, barMenu.bar)
            }
        }
    }

    function rebuildWidgetMenu(widgetName) {
        const hostItem = menu.contentItem
        const showIcons = barMenu.cfg.showIcons
        const wLabel = Model.label(widgetName)
        const h = headerComp.createObject(hostItem, {
            title: wLabel,
            divider: false
        })
        if (h) menu.addItem(h)

        const wsItem = itemComp.createObject(hostItem, {
            objectName: "widget-ctx-settings",
            entryData: { type: "widgetSettings", widget: widgetName },
            text: "Widget Settings",
            glyph: showIcons ? "\ue713" : "",
            glyphSize: 14
        })
        if (wsItem) menu.addItem(wsItem)

        const ded = barMenu.dedicatedPages[widgetName]
        if (ded) {
            const dedItem = itemComp.createObject(hostItem, {
                objectName: "widget-ctx-dedicated",
                entryData: { type: "settingsPage", page: ded.page },
                text: ded.label,
                glyph: showIcons ? ded.glyph : "",
                glyphSize: 14
            })
            if (dedItem) menu.addItem(dedItem)
        }

        const bsItem = itemComp.createObject(hostItem, {
            objectName: "widget-ctx-bar-settings",
            entryData: { type: "barSettings" },
            text: "Bar Settings",
            glyph: showIcons ? "\ue7f4" : "",
            glyphSize: 14
        })
        if (bsItem) menu.addItem(bsItem)

        const sep = sepComp.createObject(hostItem, {})
        if (sep) menu.addItem(sep)

        const fullItem = itemComp.createObject(hostItem, {
            objectName: "widget-ctx-bar-menu",
            entryData: { type: "openBarMenu" },
            text: "Open Bar Menu",
            glyph: showIcons ? "\ue700" : "",
            glyphSize: 14
        })
        if (fullItem) menu.addItem(fullItem)
    }

    function rebuildMenu() {
        resolvedWidget = forceBarMenu ? ""
            : (targetWidget || (barMenu.cfg.widgetContextMenu ? detectWidgetAt(position) : ""))
        if (resolvedWidget !== "") {
            rebuildWidgetMenu(resolvedWidget)
            return
        }
        const list = barMenu.cfg.items ?? []
        const hostItem = menu.contentItem
        let addedAny = false
        let actionCount = 0
        for (let i = 0; i < list.length; ++i) {
            const entry = list[i]
            if (!entry || !entry.enabled) continue
            if (entry.type === "header") {
                if (!barMenu.cfg.showHeaders) continue
                const h = headerComp.createObject(hostItem, {
                    title: entry.label || "Section",
                    divider: addedAny
                })
                if (h) { menu.addItem(h); addedAny = true }
            } else if (entry.type === "separator") {
                if (!addedAny) continue
                const s = sepComp.createObject(hostItem, {})
                if (s) { menu.addItem(s); addedAny = true }
            } else if (entry.type === "builtin" || entry.type === "custom") {
                const mi = itemComp.createObject(hostItem, {
                    entryData: entry,
                    text: resolveDynamicLabel(entry),
                    glyph: resolveDynamicGlyph(entry),
                    glyphSize: entry.action === "exitYasb" ? 11 : 14
                })
                if (mi) { menu.addItem(mi); addedAny = true; ++actionCount }
            }
        }
        // Safety fallback so user can never lock themselves out of Shell Settings
        if (actionCount === 0) {
            const fallback = itemComp.createObject(hostItem, {
                entryData: { type: "builtin", action: "settings" },
                text: "Shell Settings",
                glyph: "\ue713",
                glyphSize: 14
            })
            if (fallback) menu.addItem(fallback)
        }
    }

    Component {
        id: headerComp
        BrutMenuHeader {
            look: barMenu.look
        }
    }

    Component {
        id: sepComp
        BrutSeparator {
            look: barMenu.look
        }
    }

    Component {
        id: itemComp
        BrutMenuItem {
            property var entryData: null
            look: barMenu.look
            onTriggered: barMenu.executeEntry(entryData)
        }
    }

    Component.onCompleted: {
        Shell.closeOpenPopups()
        rebuildMenu()
        show()
        requestActivate()
        menu.open()
    }

    onActiveChanged: {
        if (!active)
            close()
    }

    onVisibleChanged: {
        if (!visible && selfManaged) {
            if (Shell.activeBarContextMenu === barMenu) Shell.activeBarContextMenu = null
            destroy()
        }
    }

    BrutMenu {
        id: menu
        objectName: "bar-context-menu"
        look: barMenu.look
        implicitWidth: barMenu.cfg.width
        maxHeight: Math.max(220, Math.min(barMenu.cfg.maxHeight, Math.round(barMenu.area.height - 24)))
        onClosed: barMenu.close()
    }
}
