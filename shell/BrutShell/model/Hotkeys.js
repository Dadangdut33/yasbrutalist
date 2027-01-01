.pragma library

var hotkeyActions = [
    { id: "launcher", name: "App & File Launcher", icon: "\ue721", desc: "Search installed apps, Everything files, calculator & commands", suggested: "Alt+Shift+Space" },
    { id: "dashboard", name: "Dashboard", icon: "\ue8a9", desc: "Slide-down Overview, Media, Performance & Weather hub", suggested: "Alt+Shift+D" },
    { id: "quickDeck", name: "Quick Control", icon: "\ue9e9", desc: "Audio sliders, app volume mixer, media & one-tap toggles", suggested: "Alt+Shift+Q" },
    { id: "clipboardPlus", name: "Clipboard+ workspace", icon: "\uf0e3", desc: "Open the full-screen Clipboard+, sticky notes & ToDo workspace", suggested: "Alt+Shift+X" },
    { id: "wallpapers", name: "Wallpaper chooser", icon: "\ue91b", desc: "Open the visual wallpaper picker on the cursor's monitor", suggested: "Alt+Shift+W" },
    { id: "nextWallpaper", name: "Next wallpaper", icon: "\ue895", desc: "Change wallpaper on the shortcut’s target display", suggested: "Alt+Shift+R" },
    { id: "volume", name: "Volume overlay", icon: "\ue767", desc: "Toggle the quick volume slider & output picker", suggested: "Alt+Shift+V" },
    { id: "brightness", name: "Brightness overlay", icon: "\ue706", desc: "Toggle the display brightness slider", suggested: "Alt+Shift+B" },
    { id: "volumeBrightness", name: "Volume + Brightness", icon: "\ue995", desc: "Toggle the combined volume and brightness sliders", suggested: "Alt+Shift+A" },
    { id: "controlCenter", name: "Control center", icon: "\ue9e9", desc: "Toggle Control Center on the active monitor", suggested: "Alt+Shift+C" },
    { id: "notes", name: "Notes drawer", icon: "\ue70b", desc: "Toggle the quick sticky notes overlay", suggested: "Alt+Shift+N" },
    { id: "tasks", name: "Tasks drawer", icon: "\ue73a", desc: "Toggle the quick tasks checklist overlay", suggested: "Alt+Shift+T" },
    { id: "settings", name: "Shell Settings", icon: "\ue713", desc: "Open Yasbrutalist Shell Settings", suggested: "Alt+Shift+S" }
]

var hotkeyActionIds = hotkeyActions.map(a => a.id)

var hotkeyScreens = [
    { id: "cursor", name: "Cursor display" },
    { id: "active", name: "Active window" },
    { id: "primary", name: "Primary display" }
]
var hotkeyScreenIds = ["cursor", "active", "primary"]

function normalizeHotkey(combo) {
    if (typeof combo !== "string") return ""
    const map = {
        control: "ctrl", meta: "win", super: "win", windows: "win",
        return: "enter", escape: "esc", delete: "del",
        "\\": "backslash", "/": "slash", "-": "minus", "=": "equal",
        "`": "grave", "[": "bracketleft", "]": "bracketright",
        ";": "semicolon", "'": "apostrophe", ",": "comma", ".": "period"
    }
    const parts = combo.split("+").map(p => p.trim().toLowerCase()).filter(Boolean).map(p => map[p] ?? p)
    const order = ["win", "ctrl", "alt", "shift"]
    const keys = parts.filter(p => !order.includes(p))
    if (keys.length !== 1) return ""
    const key = keys[0]
    if (!/^(?:[a-z0-9]|f(?:[1-9]|1[0-9]|2[0-4]))$/.test(key)
            && !["space", "tab", "enter", "esc", "backspace", "del", "insert", "home", "end", "pageup", "pagedown",
                "up", "down", "left", "right", "backslash", "slash", "minus", "equal", "plus", "grave", "tilde",
                "bracketleft", "bracketright", "semicolon", "apostrophe", "comma", "period"].includes(key)) return ""
    return order.filter(mod => parts.includes(mod)).concat(key).join("+")
}

var hotkeyCustomTemplates = [
    { name: "Windows Terminal", command: "wt.exe", keys: "Alt+Shift+T" },
    { name: "File Explorer", command: "explorer.exe", keys: "Alt+Shift+E" },
    { name: "Task Manager", command: "taskmgr", keys: "Ctrl+Alt+T" },
    { name: "Windows Settings", command: "ms-settings:", keys: "Alt+Shift+I" },
    { name: "Snipping Tool", command: "ms-screenclip:", keys: "Alt+Shift+S" },
    { name: "Browser", command: "https://google.com", keys: "Alt+Shift+B" }
]

var blockedHotkeyPresets = [
    { keys: "Win+W", label: "Widgets Board", desc: "Stop Windows Widgets panel from sliding open" },
    { keys: "Win+C", label: "Copilot / Teams Chat", desc: "Disable the default Copilot / Chat shortcut" },
    { keys: "Win+N", label: "Windows Notifications", desc: "Block native Notification Center (use Yasbrutalist instead)" },
    { keys: "Win+A", label: "Windows Quick Settings", desc: "Block native Quick Settings (use Control Center instead)" },
    { keys: "Win+V", label: "Windows Clipboard", desc: "Block native clipboard popup (great with Clipboard+)" },
    { keys: "Win+S", label: "Windows Search", desc: "Block native Search menu (great with App Launcher)" },
    { keys: "Win+G", label: "Xbox Game Bar", desc: "Prevent Game Bar overlay from popping up" },
    { keys: "Win+Tab", label: "Task View", desc: "Block Task View switcher" },
    { keys: "Win+K", label: "Cast Panel", desc: "Block wireless display Cast flyout" },
    { keys: "Alt+Space", label: "Window System Menu", desc: "Prevent Alt+Space from opening window titlebar menu" }
]

function newCustomHotkey(existing, seed) {
    const list = Array.isArray(existing) ? existing : []
    let n = 1
    while (list.some(c => c.id === "hk-custom-" + n)) ++n
    const keys = String(seed?.keys ?? "").trim()
    return {
        id: "hk-custom-" + n,
        enabled: keys !== "",
        name: String(seed?.name ?? "Custom shortcut").trim() || "Custom shortcut",
        command: String(seed?.command ?? "wt.exe"),
        keys: keys
    }
}

function newBlockedHotkey(existing, keys, label) {
    const list = Array.isArray(existing) ? existing : []
    let n = 1
    while (list.some(b => b.id === "blk-" + n)) ++n
    const clean = String(keys ?? "").trim()
    return {
        id: "blk-" + n,
        enabled: clean !== "",
        keys: clean,
        label: String(label ?? "").trim() || clean || "Blocked shortcut"
    }
}

function hotkeySettings(state) {
    const raw = state?.hotkeys
    const enabled = raw && typeof raw === "object" && typeof raw.enabled === "boolean" ? raw.enabled : false
    const screen = raw && typeof raw === "object" && hotkeyScreenIds.includes(raw.screen) ? raw.screen : "cursor"
    const srcItems = raw && typeof raw === "object" && raw.items && typeof raw.items === "object" ? raw.items : null
    const items = {}
    for (const action of hotkeyActions) {
        if (srcItems && srcItems[action.id] && typeof srcItems[action.id] === "object") {
            const entry = srcItems[action.id]
            items[action.id] = {
                enabled: !!entry.enabled,
                keys: typeof entry.keys === "string" ? entry.keys.trim() : ""
            }
        } else if (raw && typeof raw[action.id] === "string") {
            const k = raw[action.id].trim()
            items[action.id] = { enabled: k !== "", keys: k }
        } else {
            items[action.id] = { enabled: false, keys: "" }
        }
    }
    const rawCustom = Array.isArray(raw?.custom) ? raw.custom : []
    const custom = rawCustom.map((c, i) => {
        const k = typeof c?.keys === "string" ? c.keys.trim() : ""
        return {
            id: typeof c?.id === "string" && c.id.trim() !== "" ? c.id.trim() : ("hk-custom-" + (i + 1)),
            enabled: !!c?.enabled && k !== "",
            name: String(c?.name ?? "Custom shortcut").trim() || "Custom shortcut",
            command: String(c?.command ?? ""),
            keys: k
        }
    })
    const rawBlocked = Array.isArray(raw?.blocked) ? raw.blocked : []
    const blocked = rawBlocked.map((b, i) => {
        const k = typeof b?.keys === "string" ? b.keys.trim() : ""
        return {
            id: typeof b?.id === "string" && b.id.trim() !== "" ? b.id.trim() : ("blk-" + (i + 1)),
            enabled: !!b?.enabled && k !== "",
            keys: k,
            label: String(b?.label ?? "").trim() || k || "Blocked shortcut"
        }
    }).filter(b => b.keys !== "")
    return { enabled: enabled, screen: screen, items: items, custom: custom, blocked: blocked }
}

function hasActiveHotkeys(state) {
    const hk = hotkeySettings(state)
    if (!hk.enabled) return false
    return hotkeyActions.some(a => hk.items[a.id]?.enabled && hk.items[a.id]?.keys)
        || hk.custom.some(c => c.enabled && c.keys && c.command.trim() !== "")
        || hk.blocked.some(b => b.enabled && b.keys)
}

function validateHotkeys(state) {
    if (state.hotkeys !== undefined) {
        const hk = hotkeySettings(state)
        const seen = {}
        for (const action of hotkeyActions) {
            const entry = hk.items[action.id]
            if (!entry || !entry.enabled || !entry.keys) continue
            const norm = normalizeHotkey(entry.keys)
            if (!norm) return "Enter a valid shortcut for " + action.name + "."
            if (seen[norm]) return "Duplicate hotkey \"" + entry.keys + "\" assigned to " + seen[norm] + " and " + action.name + "."
            seen[norm] = action.name
        }
        for (const c of hk.custom) {
            if (!c.enabled || !c.keys) continue
            const norm = normalizeHotkey(c.keys)
            if (!norm) return "Enter a valid key combination for custom shortcut \"" + c.name + "\"."
            if (seen[norm]) return "Duplicate hotkey \"" + c.keys + "\" assigned to " + seen[norm] + " and " + c.name + "."
            seen[norm] = c.name
        }
    }
    return ""
}
