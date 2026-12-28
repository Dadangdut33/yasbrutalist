pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Bar
import "../BrutKit"
import "../BrutShell"
import "../BrutShell/Model.js" as Model

// Dynamic, user-customizable bar right-click context menu driven by Model.barMenuSettings(Shell.state).
// Supports toggling built-ins, reordering, custom labels/icons, headers, dividers, and custom commands/URLs/actions.
Window {
    id: barMenu

    required property BarBase bar
    required property point position
    required property rect area
    property bool selfManaged: true

    readonly property var cfg: Model.barMenuSettings(Shell.state)
    readonly property Look look: Look {
        theme: barMenu.bar.theme
    }

    // At the click, opening away from the bar's edge, and inside the screen
    readonly property real menuX: Math.max(area.x, Math.min(bar.edge === "right" ? position.x - menu.width : position.x,
        area.x + area.width - menu.width))
    readonly property real menuY: Math.max(area.y, Math.min(bar.edge === "bottom" ? position.y - menu.implicitHeight : position.y,
        area.y + area.height - menu.implicitHeight))

    title: "Bar menu"
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
    color: "transparent"
    x: menuX
    y: menuY
    width: menu.width
    height: menu.implicitHeight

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

    function rebuildMenu() {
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
        if (!visible && selfManaged)
            destroy()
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
