.pragma library
.import "Bars.js" as Bars

var hotzoneCorners = ["top-left", "top-right", "bottom-left", "bottom-right"]
var hotzoneLocations = Bars.edges.concat(hotzoneCorners, ["free"])
function isCorner(edge) { return hotzoneCorners.includes(edge) }
function isFree(edge) { return edge === "free" }

var hotzonePopups = [
    { id: "dashboard", name: "Dashboard", icon: "\ue8a9", tone: "accent" },
    { id: "launcher", name: "Launcher", icon: "\ue721", tone: "yellow" },
    { id: "quickDeck", name: "Quick Control", icon: "\ue9e9", tone: "purple" },
    { id: "volume", name: "Volume", icon: "\ue767", tone: "accent" },
    { id: "brightness", name: "Brightness", icon: "\ue706", tone: "yellow" },
    { id: "volumeBrightness", name: "Vol + Bright", icon: "\ue995", tone: "yellow" },
    { id: "controlCenter", name: "Control center", icon: "\ue9e9", tone: "green" },
    { id: "notes", name: "Notes", icon: "\ue70b", tone: "yellow" },
    { id: "tasks", name: "Tasks", icon: "\ue73a", tone: "teal" },
    { id: "wallpapers", name: "Wallpaper chooser", icon: "\ue91b", tone: "pink" },
    { id: "clipboardPlus", name: "Clipboard+", icon: "\uf0e3", tone: "sky" }
]
// Keep command hotzones separate from the popup catalogue used by quick menus.
var motionHotzoneActions = [
    {id:"toggle-overview", name:"Overview", icon:"\ue7f4", tone:"sky"},
    {id:"jump-window", name:"Jump to window", icon:"\ue8a7", tone:"teal"},
    {id:"switcher --previous", name:"Previous app", icon:"\ue72b", tone:"yellow"},
    {id:"switcher --next", name:"Next app", icon:"\ue72a", tone:"yellow"},
    {id:"layout previous", name:"Previous layout", icon:"\ue8a9", tone:"purple"},
    {id:"layout next", name:"Next layout", icon:"\ue8a9", tone:"purple"},
    {id:"toggle-floating", name:"Toggle floating", icon:"\ue8a7", tone:"pink"},
    {id:"toggle-fullscreen", name:"Fullscreen", icon:"\ue740", tone:"green"}
]
var motionScopes = ["all", "monitor", "workspace", "grouped"]
function motionHotzoneAction(command) {
    if (!command || typeof command !== "string") return null
    const parts = command.split(" --scope ")
    if (parts.length > 1 && (parts.length !== 2 || !parts[0].startsWith("switcher ") || !motionScopes.includes(parts[1]))) return null
    return motionHotzoneActions.find(action => action.id === parts[0]) ?? null
}
function hotzoneTarget(zone) {
    return zone?.popup ? hotzonePopups.find(p => p.id === zone.popup) : motionHotzoneAction(zone?.motionCommand)
}

var hotzonePopupIds = hotzonePopups.map(p => p.id)
var hotzoneAligns = ["start", "center", "end"]
var launcherDisplayModes = ["popup", "overlay"]
var hotzoneNoteTones = ["yellow", "pink", "sky", "green", "purple"]
var hotzoneTaskFilters = ["all", "active", "done"]
var hotzoneControlCenterTiles = ["Wi-Fi", "Bluetooth", "Microphone", "Do not disturb", "Palette", "Screenshot", "Wallpapers", "Network", "Display", "Accessibility", "Airplane mode"]
var hotzoneDefaultControlCenterTiles = ["Wi-Fi", "Bluetooth", "Microphone", "Do not disturb", "Palette", "Wallpapers"]
var hotzoneOptionPopups = ["volume", "brightness", "volumeBrightness", "controlCenter", "launcher", "wallpapers", "notes", "tasks"]

function hotzoneHasOptions(popup) {
    return hotzoneOptionPopups.includes(popup)
}

function normalizeControlCenterTiles(rawTiles) {
    if (!Array.isArray(rawTiles)) return hotzoneDefaultControlCenterTiles.slice()
    const clean = []
    for (const t of rawTiles) {
        if (hotzoneControlCenterTiles.includes(t) && !clean.includes(t)) clean.push(t)
    }
    return clean
}

function hotzonePopupOptions(popup, raw) {
    const o = raw && typeof raw === "object" && !Array.isArray(raw) ? raw : {}
    const step = (v, fallback) => Number.isInteger(v) ? Math.max(1, Math.min(20, v)) : fallback
    switch (popup) {
    case "volume":
        return {
            volumeStep: step(o.volumeStep, 4),
            invertWheel: !!o.invertWheel,
            showDevices: o.showDevices !== false
        }
    case "brightness":
        return {
            brightnessStep: step(o.brightnessStep, 4),
            invertWheel: !!o.invertWheel
        }
    case "volumeBrightness":
        return {
            volumeStep: step(o.volumeStep, 4),
            brightnessStep: step(o.brightnessStep, 4),
            invertWheel: !!o.invertWheel,
            showDevices: o.showDevices !== false
        }
    case "controlCenter":
        return {
            volumeStep: step(o.volumeStep, 4),
            brightnessStep: step(o.brightnessStep, 4),
            invertWheel: !!o.invertWheel,
            showPower: o.showPower !== false,
            showVolume: o.showVolume !== false,
            showBrightness: o.showBrightness !== false,
            showTiles: o.showTiles !== false,
            showWeather: o.showWeather !== false,
            showMedia: o.showMedia !== false,
            tiles: normalizeControlCenterTiles(o.tiles)
        }
    case "launcher":
        return {
            launcherMode: launcherDisplayModes.includes(o.launcherMode) ? o.launcherMode : "popup"
        }
    case "wallpapers":
        return {
            startExpanded: o.startExpanded !== false
        }
    case "notes":
        return {
            defaultTone: hotzoneNoteTones.includes(o.defaultTone) ? o.defaultTone : "yellow"
        }
    case "tasks":
        return {
            defaultFilter: hotzoneTaskFilters.includes(o.defaultFilter) ? o.defaultFilter : "all"
        }
    default:
        return {}
    }
}

function compactHotzoneOptions(popup, raw) {
    if (!hotzoneHasOptions(popup) || !raw || typeof raw !== "object" || Array.isArray(raw)) return null
    const defs = hotzonePopupOptions(popup, {})
    const norm = hotzonePopupOptions(popup, raw)
    const out = {}
    for (const k of Object.keys(defs)) {
        const diff = Array.isArray(defs[k])
            ? JSON.stringify(norm[k]) !== JSON.stringify(defs[k])
            : norm[k] !== defs[k]
        if (diff) out[k] = norm[k]
    }
    return Object.keys(out).length > 0 ? out : null
}

function defaultHotzoneList() {
    return []
}

function hotzonePreset(name) {
    if (name === "corners") {
        return [
            { id: "hz-tl", enabled: true, popup: "dashboard", edge: "top-left", align: "center", screen: "**", length: 32, thickness: 28, delay: 120, closeDelay: 280 },
            { id: "hz-tr", enabled: true, popup: "controlCenter", edge: "top-right", align: "center", screen: "**", length: 32, thickness: 28, delay: 120, closeDelay: 280 },
            { id: "hz-bl", enabled: true, popup: "clipboardPlus", edge: "bottom-left", align: "center", screen: "**", length: 32, thickness: 28, delay: 160, closeDelay: 280 },
            { id: "hz-br", enabled: true, popup: "notes", edge: "bottom-right", align: "center", screen: "**", length: 32, thickness: 28, delay: 140, closeDelay: 280 }
        ]
    }
    if (name === "minimal") {
        return [
            { id: "hz-dash", enabled: true, popup: "dashboard", edge: "top", align: "center", screen: "**", length: 340, thickness: 6, delay: 120, closeDelay: 280 },
            { id: "hz-vol", enabled: true, popup: "volume", edge: "right", align: "center", screen: "**", length: 180, thickness: 6, delay: 120, closeDelay: 260 }
        ]
    }
    return [
        { id: "hz-dash", enabled: true, popup: "dashboard", edge: "top", align: "center", screen: "**", length: 340, thickness: 6, delay: 120, closeDelay: 280 },
        { id: "hz-vol", enabled: true, popup: "volume", edge: "right", align: "center", screen: "**", length: 180, thickness: 6, delay: 120, closeDelay: 260 },
        { id: "hz-bri", enabled: true, popup: "brightness", edge: "left", align: "center", screen: "primary", length: 160, thickness: 6, delay: 120, closeDelay: 260 },
        { id: "hz-cc", enabled: true, popup: "controlCenter", edge: "top-right", align: "center", screen: "**", length: 28, thickness: 28, delay: 140, closeDelay: 280 },
        { id: "hz-notes", enabled: false, popup: "notes", edge: "bottom-right", align: "center", screen: "**", length: 28, thickness: 28, delay: 140, closeDelay: 280 }
    ]
}

function newFreeHotzone(existing, popup) {
    const list = Array.isArray(existing) ? existing : []
    let n = 1
    while (list.some(z => z.id === "hz-" + n)) ++n
    const cleanPopup = popup && hotzonePopupIds.includes(popup) ? popup : ""
    return {
        id: "hz-" + n,
        enabled: cleanPopup !== "",
        popup: cleanPopup,
        edge: "free",
        align: "center",
        screen: "**",
        fx: 0.35,
        fy: 0.0,
        fw: 0.30,
        fh: 0.05,
        length: 180,
        thickness: 12,
        delay: 120,
        closeDelay: 280
    }
}

function newHotzone(existing, popup, forcedEdge, forcedAlign) {
    const list = Array.isArray(existing) ? existing : []
    let n = 1
    while (list.some(z => z.id === "hz-" + n)) ++n
    let chosenEdge = forcedEdge && hotzoneLocations.includes(forcedEdge) ? forcedEdge : ""
    let chosenAlign = forcedAlign && hotzoneAligns.includes(forcedAlign) ? forcedAlign : "center"
    if (chosenEdge === "free") return newFreeHotzone(existing, popup)
    if (!chosenEdge) {
        outer: for (const e of ["top", "right", "bottom", "left", "top-right", "top-left", "bottom-right", "bottom-left"]) {
            const aligns = isCorner(e) ? ["center"] : ["center", "end", "start"]
            for (const a of aligns) {
                if (!list.some(z => z.edge === e && (isCorner(e) || z.align === a))) {
                    chosenEdge = e
                    chosenAlign = a
                    break outer
                }
            }
        }
        if (!chosenEdge) chosenEdge = "right"
    }
    const corner = isCorner(chosenEdge)
    const cleanPopup = popup === "" ? "" : (hotzonePopupIds.includes(popup) ? popup : "")
    return {
        id: "hz-" + n,
        enabled: cleanPopup !== "",
        popup: cleanPopup,
        edge: chosenEdge,
        align: corner ? "center" : chosenAlign,
        screen: "**",
        length: corner ? 28 : (chosenEdge === "top" && cleanPopup === "dashboard" ? 340 : 180),
        thickness: corner ? 28 : 6,
        delay: 120,
        closeDelay: 280
    }
}

function normalizeHotzone(raw, fallbackId) {
    const z = raw ?? {}
    const edge = hotzoneLocations.includes(z.edge) ? z.edge : "right"
    const corner = isCorner(edge)
    const free = isFree(edge)
    const minLen = corner ? 16 : 40
    const maxLen = corner ? 96 : 640
    const popup = hotzonePopupIds.includes(z.popup) ? z.popup : ""
    const motion = !popup && motionHotzoneAction(z.motionCommand)
    const base = {
        id: typeof z.id === "string" && z.id.trim() !== "" ? z.id.trim() : fallbackId,
        enabled: !!(popup || motion) && z.enabled !== false,
        popup: popup,
        edge: edge,
        align: (corner || free) ? "center" : (hotzoneAligns.includes(z.align) ? z.align : "center"),
        screen: typeof z.screen === "string" && z.screen.trim() !== "" ? z.screen : "**",
        length: Number.isInteger(z.length) ? Math.max(minLen, Math.min(maxLen, z.length)) : (corner ? 28 : 180),
        thickness: Number.isInteger(z.thickness) ? Math.max(4, Math.min(96, z.thickness)) : (corner ? 28 : 6),
        delay: Number.isInteger(z.delay) ? Math.max(0, Math.min(1500, z.delay)) : 120,
        closeDelay: Number.isInteger(z.closeDelay) ? Math.max(80, Math.min(1500, z.closeDelay)) : 280
    }
    if (motion) base.motionCommand = z.motionCommand
    const cleanOpts = compactHotzoneOptions(popup, z.options)
    if (cleanOpts) base.options = cleanOpts
    if (free) {
        const fw = typeof z.fw === "number" ? Math.max(0.01, Math.min(1.0, z.fw)) : 0.30
        const fh = typeof z.fh === "number" ? Math.max(0.01, Math.min(1.0, z.fh)) : 0.05
        const fx = typeof z.fx === "number" ? Math.max(0.0, Math.min(1.0 - fw, z.fx)) : 0.35
        const fy = typeof z.fy === "number" ? Math.max(0.0, Math.min(1.0 - fh, z.fy)) : 0.0
        base.fx = Math.round(fx * 1000) / 1000
        base.fy = Math.round(fy * 1000) / 1000
        base.fw = Math.round(fw * 1000) / 1000
        base.fh = Math.round(fh * 1000) / 1000
    }
    return base
}

function hotzoneSettings(state) {
    const h = state?.hotzones
    if (!h) return { enabled: false, zones: [] }
    const rawZones = Array.isArray(h.zones) ? h.zones : []
    return {
        enabled: !!h.enabled,
        zones: rawZones.map((z, i) => normalizeHotzone(z, "hz-" + (i + 1)))
    }
}

function validateHotzones(state) {
    if (state.hotzones !== undefined && Array.isArray(state.hotzones.zones)) {
        for (const z of state.hotzones.zones) {
            if (z.motionCommand && (z.popup || !motionHotzoneAction(z.motionCommand))) return "Choose one valid MotionWM command or popup per hotzone."
            if (z.popup && !hotzonePopupIds.includes(z.popup)) return "Choose a valid hotzone popup."
            if (!hotzoneLocations.includes(z.edge)) return "Choose a valid hotzone screen edge, corner or free area."
            if (!isCorner(z.edge) && !isFree(z.edge) && !hotzoneAligns.includes(z.align)) return "Choose a valid hotzone alignment."
            if (isFree(z.edge)) {
                if (typeof z.fw === "number" && (z.fw < 0.01 || z.fw > 1.0)) return "Free hotzone width must be between 1% and 100%."
                if (typeof z.fh === "number" && (z.fh < 0.01 || z.fh > 1.0)) return "Free hotzone height must be between 1% and 100%."
            } else {
                const minL = isCorner(z.edge) ? 16 : 40
                const maxL = isCorner(z.edge) ? 96 : 640
                if (z.length !== undefined && (!Number.isInteger(z.length) || z.length < minL || z.length > maxL))
                    return "Hotzone size must be between " + minL + " and " + maxL + " px."
                if (z.thickness !== undefined && (!Number.isInteger(z.thickness) || z.thickness < 4 || z.thickness > 96))
                    return "Hotzone thickness must be between 4 and 96 px."
            }
            if (z.delay !== undefined && (!Number.isInteger(z.delay) || z.delay < 0 || z.delay > 1500))
                return "Hotzone hover delay must be between 0 and 1500 ms."
            if (z.closeDelay !== undefined && (!Number.isInteger(z.closeDelay) || z.closeDelay < 80 || z.closeDelay > 1500))
                return "Hotzone close delay must be between 80 and 1500 ms."
            if (z.options !== undefined) {
                if (!z.options || typeof z.options !== "object" || Array.isArray(z.options))
                    return "Invalid hotzone popup options."
                const o = z.options
                if (o.volumeStep !== undefined && (!Number.isInteger(o.volumeStep) || o.volumeStep < 1 || o.volumeStep > 20))
                    return "Hotzone volume scroll step must be between 1 and 20%."
                if (o.brightnessStep !== undefined && (!Number.isInteger(o.brightnessStep) || o.brightnessStep < 1 || o.brightnessStep > 20))
                    return "Hotzone brightness scroll step must be between 1 and 20%."
                if (o.invertWheel !== undefined && typeof o.invertWheel !== "boolean")
                    return "Choose a valid hotzone scroll direction setting."
                if (o.showDevices !== undefined && typeof o.showDevices !== "boolean")
                    return "Choose whether to show audio devices in the hotzone."
                if (o.showPower !== undefined && typeof o.showPower !== "boolean")
                    return "Choose whether to show the power button in the Control Center hotzone."
                if (o.showVolume !== undefined && typeof o.showVolume !== "boolean")
                    return "Choose whether to show volume in the Control Center hotzone."
                if (o.showBrightness !== undefined && typeof o.showBrightness !== "boolean")
                    return "Choose whether to show brightness in the Control Center hotzone."
                if (o.showTiles !== undefined && typeof o.showTiles !== "boolean")
                    return "Choose whether to show quick tiles in the Control Center hotzone."
                if (o.showWeather !== undefined && typeof o.showWeather !== "boolean")
                    return "Choose whether to show weather in the Control Center hotzone."
                if (o.showMedia !== undefined && typeof o.showMedia !== "boolean")
                    return "Choose whether to show media controls in the Control Center hotzone."
                if (o.tiles !== undefined && (!Array.isArray(o.tiles) || o.tiles.some((t, i, a) => !hotzoneControlCenterTiles.includes(t) || a.indexOf(t) !== i)))
                    return "Choose valid quick tiles for the Control Center hotzone."
                if (o.launcherMode !== undefined && !launcherDisplayModes.includes(o.launcherMode))
                    return "Choose a valid Launcher display mode for this hotzone."
                if (o.startExpanded !== undefined && typeof o.startExpanded !== "boolean")
                    return "Choose whether Wallpaper chooser starts expanded."
                if (o.defaultTone !== undefined && !hotzoneNoteTones.includes(o.defaultTone))
                    return "Choose a valid default quick-note color."
                if (o.defaultFilter !== undefined && !hotzoneTaskFilters.includes(o.defaultFilter))
                    return "Choose a valid default task filter."
            }
        }
    }
    return ""
}
