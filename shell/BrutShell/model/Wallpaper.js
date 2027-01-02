.pragma library

var matugenModes = ["dark", "light", "smart"]
var matugenSchemes = [
    { id: "scheme-tonal-spot", name: "Tonal spot" },
    { id: "scheme-vibrant", name: "Vibrant" },
    { id: "scheme-expressive", name: "Expressive" },
    { id: "scheme-fidelity", name: "Fidelity" },
    { id: "scheme-content", name: "Content" },
    { id: "scheme-rainbow", name: "Rainbow" },
    { id: "scheme-fruit-salad", name: "Fruit salad" },
    { id: "scheme-neutral", name: "Neutral" },
    { id: "scheme-monochrome", name: "Monochrome" },
    { id: "scheme-smart", name: "Smart" }
]
var wallpaperTransitions = [
    { id: "circle", name: "Circle" },
    { id: "circle_top", name: "Circle top" },
    { id: "diamond", name: "Diamond" },
    { id: "split", name: "Split" },
    { id: "zoom", name: "Zoom" },
    { id: "hyperspeed", name: "Hyperspeed" },
    { id: "sweep", name: "Sweep" },
    { id: "drops", name: "Drops" },
    { id: "dive", name: "Dive" },
    { id: "transform", name: "Transform" }
]
var allTransitionIds = wallpaperTransitions.map(t => t.id)
var wallpaperTransitionChoices = [{ id: "random", name: "Random" }].concat(wallpaperTransitions, [{ id: "", name: "None" }])
var wallpaperEngines = [
    {
        id: "windows",
        name: "Windows Native",
        icon: "\ue7f4",
        tag: "Low RAM",
        summary: "Uses Windows' built-in desktop wallpaper via YASB.",
        desc: "Uses Windows' built-in desktop wallpaper via YASB. Native Mica & Task View support; transitions may show a brief Windows handoff shift.",
        bullets: [
            "Lowest RAM & VRAM usage",
            "Native Mica, Task View & Explorer support",
            "Transitions may show a subtle Windows shift"
        ]
    },
    {
        id: "shell",
        name: "Shell Layer",
        icon: "\ue91b",
        tag: "Zero flicker",
        summary: "GPU wallpaper surface drawn behind your desktop icons.",
        desc: "Renders crisp GPU transitions directly behind desktop icons with zero post-transition flicker and simultaneous multi-monitor updates.",
        bullets: [
            "Zero post-transition flicker & lossless quality",
            "Simultaneous multi-monitor GPU transitions",
            "Uses ~20–60 MB extra RAM/VRAM"
        ]
    }
]
var wallpaperEngineIds = wallpaperEngines.map(e => e.id)
var wallpaperFillModes = [
    { id: "cover", name: "Fill (Cover)" },
    { id: "contain", name: "Fit" },
    { id: "stretch", name: "Stretch" }
]
var wallpaperFillModeIds = wallpaperFillModes.map(m => m.id)
var intervalPresets = [1, 5, 15, 30, 60, 120]
var backdropModes = [
    { id: "none", name: "Off (Solid)", desc: "Crisp opaque solid paper surfaces." },
    { id: "blur", name: "Blur", desc: "Native Windows 11 blur behind translucent bars and popups." },
    { id: "acrylic", name: "Acrylic", desc: "Frosted translucent glass tint on bars, popups and Settings." },
    { id: "mica", name: "Mica", desc: "Wallpaper-tinted Windows 11 Mica material on Settings and frosted bars." },
    { id: "mica_alt", name: "Mica Alt", desc: "Deeper tabbed Mica material on Settings and translucent bars." }
]
var backdropModeIds = backdropModes.map(b => b.id)

function matugenSettings(state) {
    const m = state?.matugen ?? {}
    return {
        enabled: !!m.enabled,
        mode: matugenModes.includes(m.mode) ? m.mode : "dark",
        scheme: matugenSchemes.some(s => s.id === m.scheme) ? m.scheme : "scheme-tonal-spot",
        monitor: typeof m.monitor === "string" && m.monitor.trim() !== "" ? m.monitor : "primary",
        autoSwitch: m.autoSwitch !== false
    }
}

function defaultWallpaperProfile() {
    return {
        enabled: false,
        folder: "",
        interval: 15,
        transition: "random",
        randomPool: allTransitionIds.slice(),
        duration: 800,
        differentImagePerMonitor: false,
        differentTransitionPerMonitor: false
    }
}

function normalizeWallpaperProfile(raw, fallback) {
    const base = fallback ?? defaultWallpaperProfile()
    const src = raw ?? {}
    const pool = Array.isArray(src.randomPool)
        ? src.randomPool.filter((id, i, a) => allTransitionIds.includes(id) && a.indexOf(id) === i)
        : (base.randomPool ?? allTransitionIds).slice()
    const validTr = wallpaperTransitionChoices.some(t => t.id === src.transition)
    return {
        enabled: src.enabled !== undefined ? !!src.enabled : !!base.enabled,
        folder: typeof src.folder === "string" ? src.folder : (base.folder ?? ""),
        interval: Number.isInteger(src.interval) ? Math.max(1, Math.min(1440, src.interval)) : (base.interval ?? 15),
        transition: validTr ? src.transition : (base.transition ?? "random"),
        randomPool: pool,
        duration: Number.isInteger(src.duration) ? Math.max(0, Math.min(3000, src.duration)) : (base.duration ?? 800),
        differentImagePerMonitor: src.differentImagePerMonitor !== undefined ? !!src.differentImagePerMonitor : !!base.differentImagePerMonitor,
        differentTransitionPerMonitor: src.differentTransitionPerMonitor !== undefined ? !!src.differentTransitionPerMonitor : !!base.differentTransitionPerMonitor
    }
}

function wallpaperSettings(state) {
    const w = state?.wallpaper ?? {}
    const shared = normalizeWallpaperProfile(w.shared, defaultWallpaperProfile())
    const monitors = {}
    if (w.monitors && typeof w.monitors === "object") {
        for (const name of Object.keys(w.monitors)) {
            const entry = w.monitors[name] ?? {}
            monitors[name] = Object.assign({ custom: !!entry.custom }, normalizeWallpaperProfile(entry, shared))
        }
    }
    const engine = wallpaperEngineIds.includes(w.engine) ? w.engine : "windows"
    const fillMode = wallpaperFillModeIds.includes(w.fillMode) ? w.fillMode : "cover"
    return {
        engine: engine,
        syncWindows: w.syncWindows !== false,
        fillMode: fillMode,
        shared: shared,
        monitors: monitors,
        shortcutEffects: w.shortcutEffects !== false
    }
}

function monitorWallpaper(state, screenName) {
    const cfg = wallpaperSettings(state)
    const entry = cfg.monitors[screenName]
    if (entry?.custom) return entry
    return Object.assign({ custom: false }, cfg.shared)
}

function pickTransition(profile, randVal) {
    if (!profile) return ""
    if (profile.transition !== "random") return profile.transition ?? ""
    const pool = Array.isArray(profile.randomPool) && profile.randomPool.length
        ? profile.randomPool.filter(id => allTransitionIds.includes(id))
        : allTransitionIds
    if (!pool.length) return ""
    const r = typeof randVal === "number" ? randVal : Math.random()
    return pool[Math.floor(Math.max(0, Math.min(0.999999, r)) * pool.length)]
}

function backdropSettings(state) {
    const b = state?.backdrop ?? {}
    const mode = backdropModeIds.includes(b.mode) ? b.mode : "none"
    const blur = b.blur !== undefined ? !!b.blur : mode !== "none"
    const defBar = mode === "none" ? 100 : mode === "acrylic" ? 76 : mode === "mica" ? 86 : mode === "mica_alt" ? 82 : 80
    const defPop = mode === "none" ? 100 : mode === "acrylic" ? 82 : 90
    const defSet = mode === "none" ? 100 : mode === "acrylic" ? 86 : 90
    return {
        mode: mode,
        blur: blur,
        barOpacity: Number.isInteger(b.barOpacity) ? Math.max(25, Math.min(100, b.barOpacity)) : defBar,
        popupOpacity: Number.isInteger(b.popupOpacity) ? Math.max(35, Math.min(100, b.popupOpacity)) : defPop,
        settingsOpacity: Number.isInteger(b.settingsOpacity) ? Math.max(45, Math.min(100, b.settingsOpacity)) : defSet
    }
}

var themeSyncAppIds = ["windowsTerminal", "vencord", "equicord", "vesktop", "betterDiscord", "vscode", "cursor", "spicetify", "wezterm", "alacritty", "obsidian", "universal"]
var exportTokens = ["paper", "face", "inset", "ink", "text", "secondary", "onFill", "accent", "slab", "yellow", "green", "pink", "purple", "coral", "sky", "teal", "orange"]

function exportColors(raw) {
    const colors = {}
    for (const app of themeSyncAppIds) {
        const overrides = {}
        for (const key of exportTokens) {
            const value = raw?.[app]?.[key]
            if (typeof value === "string" && key !== value && (exportTokens.includes(value) || /^#[0-9a-f]{6}$/i.test(value)))
                overrides[key] = value
        }
        if (Object.keys(overrides).length) colors[app] = overrides
    }
    return colors
}

function themeSyncSettings(state) {
    const cfg = state?.themeSync ?? {}
    const targets = Array.isArray(cfg.targets)
        ? cfg.targets.filter((id, i, arr) => themeSyncAppIds.includes(id) && arr.indexOf(id) === i)
        : ["universal"]
    const paths = {}
    if (cfg.paths && typeof cfg.paths === "object") {
        for (const k of Object.keys(cfg.paths)) {
            if (themeSyncAppIds.includes(k) && typeof cfg.paths[k] === "string" && cfg.paths[k].trim())
                paths[k] = cfg.paths[k].trim()
        }
    }
    const obsVault = typeof cfg.obsidianVault === "string" ? cfg.obsidianVault.trim() : ""
    if (obsVault && !paths.obsidian) paths.obsidian = obsVault
    return {
        colors: exportColors(cfg.colors),
        autoSync: !!cfg.autoSync,
        targets: targets,
        setTerminalDefault: cfg.setTerminalDefault !== false,
        obsidianVault: paths.obsidian || "",
        paths: paths
    }
}

function validateWallpaper(state) {
    if (state.matugen !== undefined) {
        if (state.matugen.mode !== undefined && !matugenModes.includes(state.matugen.mode))
            return "Choose a valid Matugen mode."
        if (state.matugen.scheme !== undefined && !matugenSchemes.some(s => s.id === state.matugen.scheme))
            return "Choose a valid Matugen color scheme."
    }
    if (state.wallpaper !== undefined) {
        if (state.wallpaper.engine !== undefined && !wallpaperEngineIds.includes(state.wallpaper.engine))
            return "Choose a valid wallpaper engine."
        if (state.wallpaper.fillMode !== undefined && !wallpaperFillModeIds.includes(state.wallpaper.fillMode))
            return "Choose a valid wallpaper fit mode."
        const checkProfile = (p, labelName) => {
            if (!p) return ""
            if (p.interval !== undefined && (!Number.isInteger(p.interval) || p.interval < 1 || p.interval > 1440))
                return "Wallpaper interval for " + labelName + " must be between 1 and 1440 minutes."
            if (p.duration !== undefined && (!Number.isInteger(p.duration) || p.duration < 0 || p.duration > 3000))
                return "Transition duration for " + labelName + " must be between 0 and 3000 ms."
            if (p.transition !== undefined && !wallpaperTransitionChoices.some(t => t.id === p.transition))
                return "Choose a valid wallpaper transition for " + labelName + "."
            if (p.transition === "random" && Array.isArray(p.randomPool) && !p.randomPool.some(id => allTransitionIds.includes(id)))
                return "Select at least one transition in the random pool for " + labelName + "."
            return ""
        }
        const sharedErr = checkProfile(state.wallpaper.shared, "shared wallpapers")
        if (sharedErr) return sharedErr
        if (state.wallpaper.monitors) {
            for (const name of Object.keys(state.wallpaper.monitors)) {
                const m = state.wallpaper.monitors[name]
                if (m?.custom) {
                    const err = checkProfile(m, name)
                    if (err) return err
                }
            }
        }
    }
    if (state.backdrop !== undefined) {
        if (state.backdrop.mode !== undefined && !backdropModeIds.includes(state.backdrop.mode))
            return "Choose a valid backdrop style."
        const checkOp = (val, min, labelName) => {
            if (val !== undefined && (!Number.isInteger(val) || val < min || val > 100))
                return labelName + " must be between " + min + " and 100%."
            return ""
        }
        const opErr = checkOp(state.backdrop.barOpacity, 25, "Bar opacity")
            || checkOp(state.backdrop.popupOpacity, 35, "Popup opacity")
            || checkOp(state.backdrop.settingsOpacity, 45, "Settings opacity")
        if (opErr) return opErr
    }
    return ""
}
