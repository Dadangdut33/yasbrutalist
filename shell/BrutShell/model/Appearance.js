.pragma library
.import "Transitions.js" as Transitions

var popupEffects = ["slide", "slideOnly", "fade", "zoom", "none"]
var popupStyles = [
    { id: "floating", name: "Floating" },
    { id: "connected", name: "Connected to bar / frame" }
]
var popupStyleIds = popupStyles.map(p => p.id)
var dateFormats = ["d MMM yyyy", "ddd, d MMM", "yyyy-MM-dd"]
var colors = ["paper", "face", "inset", "ink", "tray", "slab", "accent", "sky", "teal", "green", "lime", "yellow", "orange", "coral", "pink", "purple"]

function popupStyle(state) {
    return popupStyleIds.includes(state?.popupStyle) ? state.popupStyle : "floating"
}

function resolvedColor(palette, name, fallback) {
    if (/^#[0-9a-f]{6}$/i.test(name)) return name
    if (name === "frame") return palette.frame ?? palette.paper
    if (colors.includes(name)) return palette[name]
    if (fallback === "frame") return palette.frame ?? palette.paper
    return palette[fallback]
}

var speeds = ["Normal", "Fast", "Slow", "Off"]
function speed(value) { return ({ Off: 0, Fast: 0.65, Normal: 1, Slow: 1.65 })[value] ?? 1 }

function validateAppearance(state) {
    if (state.colorfulWidgets !== undefined && typeof state.colorfulWidgets !== "boolean")
        return "Choose whether to use colorful bar widgets."
    if (!popupEffects.includes(state.popupEffect ?? "slide")) return "Choose a popup animation."
    if (!speeds.includes(state.animation ?? "Normal")) return "Choose an animation speed."
    return Transitions.validateTheme(state)
}

function validatePopupStyle(state) {
    if (state.popupStyle !== undefined && !popupStyleIds.includes(state.popupStyle))
        return "Choose a valid popup style."
    return ""
}
