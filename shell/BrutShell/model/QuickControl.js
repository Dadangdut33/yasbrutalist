.pragma library
.import "Gallery.js" as Gallery

var quickControlActions = [
    { id: "dnd", title: "DND", glyph: "\ue708", desc: "Toggle Windows Do Not Disturb" },
    { id: "wifi", title: "Wi-Fi", glyph: "\ue701", desc: "Toggle Wi-Fi radio" },
    { id: "bt", title: "Bluetooth", glyph: "\ue702", desc: "Toggle Bluetooth radio" },
    { id: "power", title: "Power", glyph: "\ue945", desc: "Cycle Windows power plans" },
    { id: "theme", title: "Theme", glyph: "\ue706", desc: "Switch between the light and dark palettes selected in Appearance" },
    { id: "palette", title: "Palette", glyph: "\ue790", desc: "Choose a color palette" },
    { id: "snip", title: "Screenshot", glyph: "\ue722", desc: "Run the screenshot action selected in Control Center" },
    { id: "taskmgr", title: "Task Mgr", glyph: "\ue9d9", desc: "Open Windows Task Manager" },
    { id: "settings", title: "Settings", glyph: "\ue713", desc: "Open Yasbrutalist Shell Settings" },
    { id: "soundSettings", title: "Sound", glyph: "\ue767", desc: "Open Windows Sound Settings" },
    { id: "lock", title: "Lock PC", glyph: "\ue72e", desc: "Lock your Windows session" },
    { id: "clipboardPlus", title: "Clip+", glyph: "\uf0e3", desc: "Open Clipboard+ workspace" },
    { id: "wallpapers", title: "Walls", glyph: "\ue91b", desc: "Open Wallpaper Chooser" },
    { id: "display", title: "Display", glyph: "\ue7f4", desc: "Cycle Display projection or open Display settings" },
    { id: "accessibility", title: "Access", glyph: "\ue776", desc: "Open Windows Accessibility settings" },
    { id: "airplane", title: "Airplane", glyph: "\ue709", desc: "Toggle Wi-Fi & Bluetooth radios (Airplane mode)" }
]
var quickControlActionIds = quickControlActions.map(a => a.id)
var quickControlDefaultActions = ["dnd", "wifi", "bt", "power", "theme", "palette", "snip", "taskmgr", "settings"]

function quickControlSettings(state) {
    const qc = state?.quickControl ?? {}
    const rawW = Number(qc.width)
    const rawH = Number(qc.mixerMaxHeight)
    const rawStep = Number(qc.scrollStep)
    const shortcuts = []
    const shortcutMap = {}
    if (Array.isArray(qc.shortcuts)) {
        for (const s of qc.shortcuts) {
            if (!s || typeof s.id !== "string" || !s.id.trim()) continue
            const id = s.id.trim()
            const isLaunch = id.startsWith("launch:")
            if (!isLaunch && !quickControlActionIds.includes(id)) continue
            if (isLaunch && (!String(s.name || "").trim() || !String(s.command || "").trim())) continue
            const clean = { id: id }
            if (isLaunch) {
                clean.name = String(s.name).trim()
                clean.command = String(s.command).trim()
            }
            if (typeof s.icon === "string" && s.icon.trim()) clean.icon = s.icon
            if (typeof s.image === "string" && s.image.trim()) clean.image = Gallery.photoPath(s.image)
            shortcuts.push(clean)
            shortcutMap[id] = clean
        }
    }
    const rawActions = Array.isArray(qc.actions)
        ? qc.actions.filter((id, i, arr) =>
            typeof id === "string"
            && (quickControlActionIds.includes(id) || (id.startsWith("launch:") && !!shortcutMap[id]))
            && arr.indexOf(id) === i)
        : null
    return {
        backdropScrim: qc.backdropScrim !== false,
        clickOutsideClose: qc.clickOutsideClose !== false,
        width: Number.isFinite(rawW) ? Math.max(380, Math.min(620, Math.round(rawW))) : 476,
        showSliders: qc.showSliders !== false,
        showMic: qc.showMic !== false,
        showBrightness: qc.showBrightness !== false,
        scrollStep: Number.isFinite(rawStep) ? Math.max(1, Math.min(20, Math.round(rawStep))) : 2,
        showMixer: qc.showMixer !== false,
        mixerMaxHeight: Number.isFinite(rawH) ? Math.max(140, Math.min(420, Math.round(rawH))) : 220,
        showMedia: qc.showMedia !== false,
        showActions: qc.showActions !== false,
        actions: rawActions && rawActions.length ? rawActions : quickControlDefaultActions.slice(),
        shortcuts: shortcuts
    }
}

function quickControlResolvedActions(state) {
    const cfg = quickControlSettings(state)
    const byId = {}
    for (const s of cfg.shortcuts) byId[s.id] = s
    const out = []
    for (const id of cfg.actions) {
        const custom = byId[id]
        if (id.startsWith("launch:")) {
            if (!custom) continue
            out.push({
                id: id,
                name: custom.name,
                title: custom.name,
                command: custom.command,
                defaultIcon: "\ue8a7",
                icon: custom.icon || "\ue8a7",
                image: custom.image ? Gallery.photoUrl(custom.image) : "",
                rawImage: custom.image || "",
                desc: custom.command
            })
        } else {
            const base = quickControlActions.find(a => a.id === id)
            if (!base) continue
            out.push({
                id: id,
                name: base.title,
                title: base.title,
                command: "",
                defaultIcon: base.glyph,
                icon: (custom && custom.icon) ? custom.icon : base.glyph,
                image: (custom && custom.image) ? Gallery.photoUrl(custom.image) : "",
                rawImage: (custom && custom.image) ? custom.image : "",
                desc: base.desc
            })
        }
    }
    return out
}

var quickTiles = ["Wi-Fi", "Bluetooth", "Microphone", "Do not disturb", "Palette", "Screenshot", "Network", "Display", "Accessibility", "Airplane mode", "Theme"]
function customControls(state) {
    return quickControlSettings(state).shortcuts.filter(s => s.id.startsWith("launch:"))
}

function availableTiles(state) {
    return quickTiles.concat(customControls(state).map(s => s.id))
}

function tileTitle(state, key) {
    return key.startsWith("launch:") ? customControls(state).find(s => s.id === key)?.name ?? "Shortcut" : key
}

var screenshotModes = [
    { id: "snip", label: "Snipping Tool" },
    { id: "bar", label: "Save bar image" },
    { id: "command", label: "Custom command" }
]

function screenshotSettings(state) {
    const cfg = state?.screenshot
    const mode = screenshotModes.find(m => m.id === cfg?.mode) ?? screenshotModes[0]
    return { mode: mode.id, label: mode.label, command: typeof cfg?.command === "string" ? cfg.command : "" }
}

function themeSwitchSettings(state) {
    const cfg = state?.themeSwitch
    const pick = (v, fallback) => typeof v === "string" && v.trim() ? v.trim() : fallback
    return { light: pick(cfg?.light, "paper"), dark: pick(cfg?.dark, "night") }
}

function tileOrder(state) { return state.quickTiles ?? quickTiles.slice(0, 6) }

var tileSizes = ["Compact", "Standard", "Wide"]
function tileSize(state, name) { return state?.tileSizes?.[name] ?? "Standard" }
function tileSpan(state, name) { return [1, 2, 4][tileSizes.indexOf(tileSize(state, name))] ?? 2 }

function validateQuickTiles(state) {
    const shot = screenshotSettings(state)
    if (shot.mode === "command" && !shot.command.trim()) return "Enter a screenshot command in Control Center."
    const order = tileOrder(state)
    const available = availableTiles(state)
    if (order.some((n,i) => !available.includes(n) || order.indexOf(n) !== i || !tileSizes.includes(tileSize(state,n))))
        return "Choose distinct control center tiles and valid sizes."
    return ""
}
