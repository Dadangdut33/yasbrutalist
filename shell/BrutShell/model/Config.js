.pragma library
.import "Bars.js" as Bars
.import "Widgets.js" as Widgets
.import "Wallpaper.js" as Wallpaper

function upgrade(state) {
    for (const bar of state.bars) {
        for (const slot of Bars.slots) bar[slot] = bar[slot].map(Widgets.widgetId)
        const bin = bar.settings?.RecycleBin
        if (bin && typeof bin.hideWhenEmpty === "boolean") {
            if (!bin.showRule) bin.showRule = bin.hideWhenEmpty ? "items" : "always"
            delete bin.hideWhenEmpty
        }
        for (const map of [bar.paint, bar.settings]) {
            if (!map?.SpeakerWave) continue
            map.Visualizer = map.SpeakerWave
            delete map.SpeakerWave
        }
    }
    return state
}

function defaults() {
    const bar = Bars.newBar("yasb-bar", "top")
    bar.left = ["PowerMenu", "WindowsDesktops", "Media"]
    bar.center = ["BrutClock", "Weather"]
    bar.right = ["Performance", "ScreenTime", "NetworkTraffic", "FileShelf", "Volume", "ControlCenter"]
    return {bars: [bar], desktop: [], dock: {enabled: false, edge: "bottom", screen: "**",
        thickness: 56, autoHide: "never", settings: {Taskbar: {iconSize: 24, onlyThisScreen: true}}}}
}

function copy(value) { return JSON.parse(JSON.stringify(value)) }

function screenRecovery(state) {
    return state?.screenRecovery !== false
}

var updateCheckIntervals = [
    { hours: 0, label: "Off" },
    { hours: 6, label: "Every 6 hours" },
    { hours: 12, label: "Every 12 hours" },
    { hours: 24, label: "Daily" },
    { hours: 168, label: "Weekly" }
]
var updateCheckIntervalValues = updateCheckIntervals.map(item => item.hours)

function autoUpdateCheck(state) {
    return state?.autoUpdateCheck !== false
}

function autoUpdateOnStartup(state) {
    return state?.autoUpdateOnStartup !== false
}

function autoUpdateIntervalHours(state) {
    const raw = state?.autoUpdateIntervalHours
    return Number.isInteger(raw) && updateCheckIntervalValues.includes(raw) ? raw : 24
}

function validateConfig(state) {
    if (state.autoUpdateOnStartup !== undefined && typeof state.autoUpdateOnStartup !== "boolean")
        return "Choose whether to check for updates on startup."
    if (state.autoUpdateIntervalHours !== undefined
        && (!Number.isInteger(state.autoUpdateIntervalHours) || !updateCheckIntervalValues.includes(state.autoUpdateIntervalHours)))
        return "Choose a valid automatic update check interval."
    return ""
}

var prefix = "# Yasbrutalist v1 "
function render(state, legacy) {
    const lines = [prefix + JSON.stringify(state), "update_check: " + (autoUpdateCheck(state) ? "true" : "false"), "theme: neobrutal", "bars:"]
    const isNoHotkeys = legacy === "noHotkeys"
    const isBorderTop = legacy === "borderTop"
    const isLegacyLayout = !!legacy && !isNoHotkeys && !isBorderTop && legacy !== "hostFullscreen"
    const bCfg = Wallpaper.backdropSettings(state)
    const useBackdrop = !isLegacyLayout && (bCfg.blur || bCfg.mode !== "none")
    // Always mount the zero-size BrutHotkeys host on the first real bar so newly registered
    // global shortcuts bind immediately without needing a bar reload.
    const injectHotkeys = !isLegacyLayout && !isNoHotkeys
    let injectedHotkeys = false
    for (const b of Bars.surfaces(state, legacy === true)) {
        const gap = b.frame || b.style === "frame" ? 0 : b.gap
        const thickness = isLegacyLayout ? b.thickness + (b.frame && (legacy === "inset" || b.style !== "frame") ? b.gap ?? 0 : 0)
            : b.frame ? Bars.depth(b) : b.thickness
        const reserve = b.reserve && (!b.autoHide || b.autoHide === "never")
        // Decorative bottom frame border stays non-topmost so Windows' auto-hidden taskbar (Shell_TrayWnd)
        // always sits above the bottom 2px hover trigger on both primary and secondary displays.
        const alwaysOnTop = (!isBorderTop && !isLegacyLayout && !isNoHotkeys && b.style === "border" && b.edge === "bottom") ? "false" : "true"
        lines.push("  " + b.id + ":", "    layout: neobrutal", "    screens: " + JSON.stringify([b.screen]),
            "    edge: " + b.edge, "    thickness: " + thickness, "    reserve_space: " + reserve,
            "    backdrop: " + (useBackdrop ? "true" : "false"), "    always_on_top: " + alwaysOnTop,
            // Only the shell's monitor scan can distinguish screenshot overlays from games.
            "    hide_on_fullscreen: " + (legacy ? "true" : "false"))
        if (b.id === "dock") lines.push("    length: " + (b.frame ? '"100%"' : "auto"), "    align: center")
        if (b.id === "dock" || b.autoHide) lines.push("    auto_hide: " + b.autoHide)
        const margins = []
        for (const e of Bars.edges) {
            if (e !== b.edge && !Bars.sideEdges(b.edge).includes(e)) continue
            const amount = gap + (isLegacyLayout ? 0 : b.trim[e] ?? 0)
            if (amount) margins.push("      " + e + ": " + amount)
        }
        if (margins.length) lines.push("    margin:", ...margins)
        lines.push("    widgets:")
        const addHost = injectHotkeys && !injectedHotkeys && b.style !== "border" && b.id !== "dock"
        if (addHost) injectedHotkeys = true
        for (const slot of Bars.slots) {
            const visibleSlot = b[slot].filter(w => !Bars.isWidgetDisabled(b, w)).map(Widgets.widgetType)
            const items = addHost && slot === "left" ? ["BrutHotkeys"].concat(visibleSlot) : visibleSlot
            lines.push("      " + slot + ": " + JSON.stringify(items))
        }
    }
    return lines.join("\n") + "\n"
}

function normalize(raw) {
    return raw.replace(/\r\n/g, "\n").trim()
}

function isStarterConfig(raw) {
    const source = normalize(raw)
    return [false, "hostFullscreen"].some(format => render(defaults(), format).trim() === source)
}

function parse(raw) {
    const source = normalize(raw)
    if (!source.startsWith(prefix)) return null
    try {
        const state = JSON.parse(source.split("\n")[0].slice(prefix.length))
        // Earlier releases shortened the dock, used outer margins inside frames, kept bottom frame borders topmost, or omitted BrutHotkeys injection.
        return [false, "hostFullscreen", "borderTop", "noHotkeys", "unordered", true, "inset"].some(format => {
            return render(state, format).trim() === source
        }) ? upgrade(state) : null
    } catch (_) { return null }
}
