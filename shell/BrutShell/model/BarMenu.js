.pragma library

var barMenuActions = [
    { id: "launcher", label: "App Launcher", glyph: "\ue721", group: "Quick panels", desc: "Open the App & Everything file launcher" },
    { id: "dashboard", label: "Dashboard", glyph: "\ue8a9", group: "Quick panels", desc: "Slide down the Overview, Media, Perf & Weather hub" },
    { id: "quickDeck", label: "Quick Control", glyph: "\ue9e9", group: "Quick panels", desc: "Open the Quick Control audio, mixer & toggles overlay" },
    { id: "controlCenter", label: "Control Center", glyph: "\ue9e9", group: "Quick panels", desc: "Quick toggles, audio, brightness, weather & media" },
    { id: "wallpapers", label: "Wallpaper Chooser", glyph: "\ue91b", group: "Quick panels", desc: "Open the visual wallpaper gallery for this display" },
    { id: "nextWallpaper", label: "Next Wallpaper", glyph: "\ue895", group: "Quick panels", desc: "Cycle to the next wallpaper immediately" },
    { id: "clipboardPlus", label: "Clipboard+ Workspace", glyph: "\uf0e3", group: "Quick panels", desc: "Open full-screen Clipboard+, sticky notes & ToDo" },
    { id: "notes", label: "Quick Notes", glyph: "\ue70b", group: "Quick panels", desc: "Toggle the quick sticky notes overlay" },
    { id: "tasks", label: "Quick Tasks", glyph: "\ue73a", group: "Quick panels", desc: "Toggle the quick checklist overlay" },
    { id: "volume", label: "Volume Overlay", glyph: "\ue767", group: "Quick panels", desc: "Open compact volume slider & device switcher" },
    { id: "brightness", label: "Brightness Overlay", glyph: "\ue706", group: "Quick panels", desc: "Open compact display brightness slider" },
    { id: "volumeBrightness", label: "Volume + Brightness", glyph: "\ue995", group: "Quick panels", desc: "Open combined volume & brightness sliders" },
    { id: "addDesktopWidget", label: "Add Desktop Widget", glyph: "\ue70f", group: "Desktop", desc: "Create a new desktop clock, gallery, collage or note" },
    { id: "toggleGrid", label: "Desktop Alignment Grid", glyph: "\uf0e2", group: "Desktop", desc: "Show or hide the desktop snap grid overlay" },
    { id: "toggleAutoHide", label: "Toggle Bar Auto Hide", glyph: "\ue77a", group: "This bar", desc: "Toggle auto-hide on the bar you right-clicked" },
    { id: "takeScreenshot", label: "Take Screenshot", glyph: "\ue722", group: "This bar", desc: "Capture a screenshot of this bar" },
    { id: "taskManager", label: "Task Manager", glyph: "\uf120", group: "This bar", desc: "Launch Windows Task Manager" },
    { id: "settings", label: "Shell Settings", glyph: "\ue713", group: "Yasbrutalist", desc: "Open Yasbrutalist Shell Settings" },
    { id: "barMenuSettings", label: "Customize Bar Menu", glyph: "\ue700", group: "Yasbrutalist", desc: "Jump directly to the Bar Menu settings page" },
    { id: "diagnostics", label: "System Diagnostics", glyph: "\ue9d9", group: "Yasbrutalist", desc: "Inspect tools, storage paths and runtime health" },
    { id: "onboarding", label: "Welcome & Changelog", glyph: "\ue897", group: "Yasbrutalist", desc: "Open the first-run guide and release notes" },
    { id: "openConfigFolder", label: "Open Config Folder", glyph: "\ue8b7", group: "Yasbrutalist", desc: "Open the active YASB config directory in Explorer" },
    { id: "togglePalette", label: "Switch Light / Dark", glyph: "\ue790", group: "Yasbrutalist", desc: "Toggle between Paper (Light) and Night (Dark) palettes" },
    { id: "reloadYasb", label: "Reload YASB", glyph: "\ue72c", group: "Yasbrutalist", desc: "Reload bars and configuration cleanly" },
    { id: "exitYasb", label: "Exit YASB", glyph: "\ue8bb", group: "Yasbrutalist", desc: "Close YASB completely" }
]
var barMenuActionIds = barMenuActions.map(a => a.id)

var barMenuIcons = [
    "\ue756", "\ue8b7", "\ue774", "\ue713", "\ue768", "\ue7e8",
    "\ue943", "\ue737", "\ue721", "\ue8d6", "\ue722", "\ue790",
    "\ue734", "\ueb51", "\ue718", "\ue71b", "\ue90f", "\ue823",
    "\ue767", "\ue7f4", "\uea18", "\ue945", "\ue77f", "\ue70b"
]

var barMenuTemplates = [
    { label: "Windows Terminal", glyph: "\ue756", kind: "command", command: "wt.exe" },
    { label: "File Explorer", glyph: "\ue8b7", kind: "command", command: "explorer.exe" },
    { label: "Display Settings", glyph: "\ue7f4", kind: "url", url: "ms-settings:display" },
    { label: "Sound Settings", glyph: "\ue767", kind: "url", url: "ms-settings:sound" },
    { label: "Windows Settings", glyph: "\ue713", kind: "url", url: "ms-settings:" },
    { label: "Calculator", glyph: "\ue8ef", kind: "command", command: "calc.exe" }
]

function barMenuActionMeta(actionId) {
    return barMenuActions.find(a => a.id === actionId) ?? null
}

function defaultBarMenuItems() {
    return [
        { id: "hdr-quick", type: "header", label: "Quick panels", enabled: true },
        { id: "act-launcher", type: "builtin", action: "launcher", enabled: false },
        { id: "act-dashboard", type: "builtin", action: "dashboard", enabled: false },
        { id: "act-controlCenter", type: "builtin", action: "controlCenter", enabled: false },
        { id: "act-wallpapers", type: "builtin", action: "wallpapers", enabled: true },
        { id: "act-nextWallpaper", type: "builtin", action: "nextWallpaper", enabled: true },
        { id: "act-clipboardPlus", type: "builtin", action: "clipboardPlus", enabled: false },
        { id: "act-notes", type: "builtin", action: "notes", enabled: false },
        { id: "act-tasks", type: "builtin", action: "tasks", enabled: false },
        { id: "hdr-desktop", type: "header", label: "Desktop", enabled: true },
        { id: "act-addDesktopWidget", type: "builtin", action: "addDesktopWidget", enabled: true },
        { id: "act-toggleGrid", type: "builtin", action: "toggleGrid", enabled: false },
        { id: "hdr-bar", type: "header", label: "This bar", enabled: true },
        { id: "act-toggleAutoHide", type: "builtin", action: "toggleAutoHide", enabled: false },
        { id: "act-takeScreenshot", type: "builtin", action: "takeScreenshot", enabled: true },
        { id: "act-taskManager", type: "builtin", action: "taskManager", enabled: true },
        { id: "hdr-yasb", type: "header", label: "Yasbrutalist", enabled: true },
        { id: "act-settings", type: "builtin", action: "settings", enabled: true },
        { id: "act-diagnostics", type: "builtin", action: "diagnostics", enabled: false },
        { id: "act-onboarding", type: "builtin", action: "onboarding", enabled: false },
        { id: "act-reloadYasb", type: "builtin", action: "reloadYasb", enabled: true },
        { id: "act-exitYasb", type: "builtin", action: "exitYasb", enabled: true }
    ]
}

function normalizeBarMenuItem(raw, fallbackId) {
    if (!raw || typeof raw !== "object") return null
    const id = typeof raw.id === "string" && raw.id.trim() !== "" ? raw.id.trim() : fallbackId
    const enabled = raw.enabled !== false
    const t = raw.type
    if (t === "header") {
        return { id: id, type: "header", label: String(raw.label ?? "Section").trim() || "Section", enabled: enabled }
    }
    if (t === "separator") {
        return { id: id, type: "separator", enabled: enabled }
    }
    if (t === "builtin") {
        if (!barMenuActionIds.includes(raw.action)) return null
        const out = { id: id, type: "builtin", action: raw.action, enabled: enabled }
        if (typeof raw.label === "string" && raw.label.trim() !== "") out.label = raw.label.trim()
        if (typeof raw.glyph === "string" && raw.glyph !== "") out.glyph = raw.glyph
        return out
    }
    if (t === "custom") {
        const kind = ["command", "url", "shell"].includes(raw.kind) ? raw.kind : "command"
        const out = {
            id: id,
            type: "custom",
            label: String(raw.label ?? "Custom action").trim() || "Custom action",
            glyph: typeof raw.glyph === "string" && raw.glyph !== "" ? raw.glyph : "\ue756",
            kind: kind,
            enabled: enabled
        }
        if (kind === "command") out.command = String(raw.command ?? "")
        else if (kind === "url") out.url = String(raw.url ?? "")
        else out.action = barMenuActionIds.includes(raw.action) ? raw.action : "launcher"
        return out
    }
    return null
}

function barMenuSettings(state) {
    const bm = state?.barMenu ?? {}
    let items
    if (Array.isArray(bm.items)) {
        items = bm.items.map((it, i) => normalizeBarMenuItem(it, "bm-" + (i + 1))).filter(Boolean)
    } else {
        items = defaultBarMenuItems()
    }
    return {
        width: Number.isInteger(bm.width) ? Math.max(200, Math.min(360, bm.width)) : 248,
        maxHeight: Number.isInteger(bm.maxHeight) ? Math.max(240, Math.min(720, bm.maxHeight)) : 480,
        showHeaders: bm.showHeaders !== false,
        showIcons: bm.showIcons !== false,
        widgetContextMenu: bm.widgetContextMenu !== false,
        items: items
    }
}

function newBarMenuEntry(existing, entryType, seed) {
    const list = Array.isArray(existing) ? existing : []
    let n = 1
    const prefix = entryType === "header" ? "hdr-custom-" : entryType === "separator" ? "sep-" : entryType === "builtin" ? "act-" : "custom-"
    while (list.some(it => it.id === prefix + n)) ++n
    const id = prefix + n
    if (entryType === "header") return { id: id, type: "header", label: seed?.label || "Custom section", enabled: true }
    if (entryType === "separator") return { id: id, type: "separator", enabled: true }
    if (entryType === "builtin") {
        const act = barMenuActionIds.includes(seed?.action) ? seed.action : "launcher"
        return { id: id, type: "builtin", action: act, enabled: true }
    }
    const kind = ["command", "url", "shell"].includes(seed?.kind) ? seed.kind : "command"
    const entry = {
        id: id,
        type: "custom",
        label: seed?.label || "Custom shortcut",
        glyph: seed?.glyph || "\ue756",
        kind: kind,
        enabled: true
    }
    if (kind === "command") entry.command = seed?.command ?? "wt.exe"
    else if (kind === "url") entry.url = seed?.url ?? "ms-settings:"
    else entry.action = barMenuActionIds.includes(seed?.action) ? seed.action : "launcher"
    return entry
}

function validateBarMenu(state) {
    if (state.barMenu !== undefined) {
        const bm = state.barMenu
        if (bm.width !== undefined && (!Number.isInteger(bm.width) || bm.width < 200 || bm.width > 360))
            return "Bar menu width must be between 200 and 360 px."
        if (bm.maxHeight !== undefined && (!Number.isInteger(bm.maxHeight) || bm.maxHeight < 240 || bm.maxHeight > 720))
            return "Bar menu max height must be between 240 and 720 px."
        if (bm.items !== undefined && !Array.isArray(bm.items))
            return "Bar menu items must be a list."
        for (const it of (bm.items ?? [])) {
            if (!["builtin", "header", "separator", "custom"].includes(it.type))
                return "Choose a valid bar menu entry type."
            if (it.type === "builtin" && !barMenuActionIds.includes(it.action))
                return "Choose a valid built-in bar menu action."
            if (it.type === "custom" && !["command", "url", "shell"].includes(it.kind))
                return "Choose a valid custom bar menu action kind."
        }
    }
    return ""
}
