.pragma library

var effects = [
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
var ids = effects.map(t => t.id)
var choices = [{ id: "random", name: "Random" }].concat(effects, [{ id: "", name: "None" }])

function pickTransition(profile, randVal) {
    if (!profile) return ""
    if (profile.transition !== "random") return profile.transition ?? ""
    const pool = Array.isArray(profile.randomPool) && profile.randomPool.length
        ? profile.randomPool.filter(id => ids.includes(id))
        : ids
    if (!pool.length) return ""
    const r = typeof randVal === "number" ? randVal : Math.random()
    return pool[Math.floor(Math.max(0, Math.min(0.999999, r)) * pool.length)]
}

// Theme transitions are independent of the wallpaper profile, even for Matugen.
function themeSettings(state) {
    const src = state?.themeTransition ?? {}
    const pool = Array.isArray(src.randomPool)
        ? src.randomPool.filter((id, i, list) => ids.includes(id) && list.indexOf(id) === i) : []
    return {
        transition: choices.some(t => t.id === src.transition) ? src.transition : "sweep",
        duration: Number.isInteger(src.duration) ? Math.max(0, Math.min(3000, src.duration)) : 420,
        randomPool: pool.length ? pool : ids.slice(),
        differentTransitionPerMonitor: src.differentTransitionPerMonitor === true
    }
}

function validateTheme(state) {
    const cfg = state.themeTransition
    if (cfg === undefined) return ""
    if (!cfg || typeof cfg !== "object" || Array.isArray(cfg)
            || (cfg.transition !== undefined && !choices.some(t => t.id === cfg.transition)))
        return "Choose a theme transition."
    if (cfg.duration !== undefined && (!Number.isInteger(cfg.duration) || cfg.duration < 0 || cfg.duration > 3000))
        return "Theme transitions must last between 0 and 3000 ms."
    if (cfg.randomPool !== undefined && (!Array.isArray(cfg.randomPool) || !cfg.randomPool.length
            || cfg.randomPool.some(id => !ids.includes(id))))
        return "Select at least one valid random theme effect."
    if (cfg.differentTransitionPerMonitor !== undefined && typeof cfg.differentTransitionPerMonitor !== "boolean")
        return "Choose whether to vary theme transitions across displays."
    return ""
}
