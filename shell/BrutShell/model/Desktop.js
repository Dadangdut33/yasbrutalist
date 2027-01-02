.pragma library
.import "Appearance.js" as Appearance
.import "Widgets.js" as Widgets
.import "Config.js" as Config
.import "Dashboard.js" as Dashboard
.import "Gallery.js" as Gallery

var minGridSize = 1
var maxGridSize = 160
var defaultGridSize = 32
var gridPresets = [1, 4, 8, 16, 24, 32, 48, 64, 96, 128, 160]

var desktopCatalog = [
    { category: "Overview", kind: "Dashboard", icon: "\ue8a9", tone: "sky", desc: "Live dashboard with interactive tabs, media, weather and shortcuts." },
    { category: "Time", kind: "Clock", icon: "\ue823", tone: "accent", desc: "Bold digital desktop clock with custom time & header formats." },
    { category: "Time", kind: "Date", icon: "\ue787", tone: "green", desc: "Calendar date card with weekday header and custom formats." },
    { category: "Productivity", kind: "Note", icon: "\ue70b", tone: "yellow", desc: "Click the note to write directly on your desktop." },
    { category: "Media", kind: "Music", icon: "\ue8d6", tone: "pink", desc: "Album cover, playback controls and optional synced lyrics." },
    { category: "Media", kind: "Visualizer", icon: "\ue995", tone: "teal", desc: "Live audio in eight styles, from frequency bars to radial pulses." },
    { category: "Overview", kind: "Weather", icon: "\ue753", tone: "sky", desc: "Live conditions, temperature, highs/lows and humidity." },
    { category: "Productivity", kind: "Pomodoro", icon: "\ue916", tone: "coral", desc: "Click-to-start focus timer synced with your bar Pomodoro." },
    { category: "Photos", kind: "Gallery", icon: "\ue91b", tone: "teal", desc: "Single photo frame or timed image slideshow in Cover or Fit mode." },
    { category: "Photos", kind: "Collage", icon: "\ue8a9", tone: "pink", desc: "Arrange photos with six presets or design your own rows and columns." },
    { category: "Usage", kind: "NetworkHistory", label: "Network usage", icon: "\ue968", tone: "sky", desc: "Downloads, uploads and daily network history." },
    { category: "Usage", kind: "ScreenTime", label: "Screen time", icon: "\ue916", tone: "yellow", desc: "Today's active time, daily limit and screen time history." },
    { category: "Productivity", kind: "GitHub", icon: "github", tone: "green", desc: "Live 16-week contribution heatmap, streak pill and yearly total." }
]
function desktopLabel(kind) {
    return desktopCatalog.find(item => item.kind === kind)?.label ?? kind
}
var desktopKinds = ["Clock", "Date", "Note", "Weather", "Pomodoro", "Gallery", "Collage", "Visualizer", "Music", "Dashboard", "GitHub", "NetworkHistory", "ScreenTime"]

function gridSettings(state) {
    const g = state?.desktopGrid
    return {
        enabled: !!g?.enabled,
        size: Math.max(minGridSize, Math.min(maxGridSize, Math.round(g?.size ?? defaultGridSize))),
        autoShow: g?.autoShow !== false
    }
}

function stepGridSize(current, delta) {
    const val = Math.max(minGridSize, Math.min(maxGridSize, Math.round(current ?? defaultGridSize)))
    if (delta > 0) {
        const next = gridPresets.find(p => p > val)
        return next ?? maxGridSize
    }
    for (let i = gridPresets.length - 1; i >= 0; --i) {
        if (gridPresets[i] < val) return gridPresets[i]
    }
    return minGridSize
}

var desktopWeatherStyles = [
    { id: "classic", name: "Classic", desc: "Icon, temp, condition & high/low" },
    { id: "graph", name: "Hourly Graph", desc: "Live temperature curve across upcoming hours" },
    { id: "forecast", name: "5-Day Outlook", desc: "Current weather + multi-day highs & lows" },
    { id: "minimal", name: "Minimal", desc: "Oversized temperature & icon badge" }
]
var desktopWeatherStyleIds = desktopWeatherStyles.map(s => s.id)

function desktopFormat(tile) {
    return tile.kind === "Date" ? tile.dateFormat || Appearance.dateFormats[0] : tile.format || Widgets.options.BrutClock.format[0]
}
function desktopCaption(tile) {
    if (tile.kind === "Weather" || tile.kind === "Pomodoro") return tile.captionFormat ?? ""
    if (tile.kind === "Gallery" || tile.kind === "Collage") return tile.caption ?? ""
    if (tile.kind === "Note") {
        const raw = tile.captionFormat
        if (raw === undefined) return "Note"
        return String(raw).replace(/^'(.*)'$/, "$1")
    }
    return tile.captionFormat ?? (tile.kind === "Clock" ? "ddd, d MMM" : "dddd")
}

function tileBaseWidth(kind, spec) {
    if (kind === "NetworkHistory" || kind === "ScreenTime") return 334
    if (kind === "Dashboard") return 770
    if (kind === "GitHub") return spec?.githubStyle === "compact" ? 268 : 372
    if (kind === "Gallery" && spec?.galleryLayout === "canvas") return spec.canvasWidth ?? 480
    if (kind === "Music") return 398
    if (kind === "Visualizer") return Math.max(128, Math.min(900, spec?.length ?? 356))
    if (kind === "Collage") return 344
    if (kind === "Weather") {
        const st = spec?.weatherStyle || "classic"
        if (st === "graph") return 344
        if (st === "forecast") return 336
        if (st === "minimal") return 216
    }
    return 276
}
function tileBaseHeight(kind, spec) {
    if (kind === "NetworkHistory" || kind === "ScreenTime") return 204
    if (kind === "Dashboard") return 496
    if (kind === "GitHub") {
        const compact = spec?.githubStyle === "compact"
        const header = spec?.showProfile !== false || spec?.showToday !== false || (!compact && spec?.showStreak !== false)
        const footer = spec?.showTotal !== false || spec?.showBest !== false || spec?.showStars !== false
        return (compact ? 94 : 190) + (header ? 36 : 0) + (footer ? 28 : 0) + (spec?.showMonths !== false ? 18 : 0)
    }
    if (kind === "Gallery" && spec?.galleryLayout === "canvas") return spec.canvasHeight ?? 320
    if (kind === "Music") return spec?.showLyrics ? 300 : 158
    if (kind === "Visualizer") return Math.max(64, Math.min(480, spec?.graphHeight ?? 152))
    if (kind === "Collage") return 256
    if (kind === "Gallery") return 236
    if (kind === "Note") return 184
    if (kind === "Pomodoro") return 172
    if (kind === "Weather") {
        const st = spec?.weatherStyle || "classic"
        if (st === "graph") return 216
        if (st === "forecast") return 224
        if (st === "minimal") return 124
        return 156
    }
    return 132
}

function sameField(a, b) {
    if (a === b) return true
    if (a === undefined || b === undefined || a === null || b === null) return false
    if (typeof a === "object" && typeof b === "object") return JSON.stringify(a) === JSON.stringify(b)
    return false
}

// Merge a pending desktop edit with the latest file, retaining moves, other
// widgets and bar edits. Never silently overwrite the same edited field.
function mergeWidget(base, latest, index, spec) {
    if (index < 0) {
        latest.desktop.push(spec)
        return ""
    }
    const before = base.desktop[index]
    const current = latest.desktop[index]
    if (!before || !current || base.desktop.length !== latest.desktop.length || before.kind !== current.kind)
        return "The desktop widget list changed. Reopen this widget to edit it."
    const fields = Object.keys(Object.assign({}, before, current, spec ?? {}))
    if (!spec) {
        if (fields.some(k => !sameField(before[k], current[k]))) return "This widget changed. Reopen it before removing it."
        latest.desktop.splice(index, 1)
        return ""
    }
    for (const key of fields) {
        if (sameField(before[key], spec[key])) continue
        if (!sameField(before[key], current[key]) && !sameField(current[key], spec[key]))
            return "This widget’s " + key + " changed. Reopen it before saving."
        if (spec[key] === undefined) delete current[key]
        else current[key] = Config.copy(spec[key])
    }
    return ""
}

function editTile(tile, x, y, size, width, height, grid) {
    tile.size = Math.max(75, Math.min(150, Math.round(size)))
    const scale = tile.size / 100
    const maxX = Math.max(0, width - Math.round(tileBaseWidth(tile.kind, tile) * scale))
    const maxY = Math.max(0, height - Math.round(tileBaseHeight(tile.kind, tile) * scale))
    let nx = Math.max(0, Math.min(Math.round(x), maxX))
    let ny = Math.max(0, Math.min(Math.round(y), maxY))
    if (grid?.enabled) {
        const step = Math.max(minGridSize, Math.min(maxGridSize, Math.round(grid.size ?? defaultGridSize)))
        nx = Math.max(0, Math.min(Math.round(nx / step) * step, maxX))
        ny = Math.max(0, Math.min(Math.round(ny / step) * step, maxY))
    }
    tile.x = nx
    tile.y = ny
}

function newTile(kind) {
    if (kind === "NetworkHistory" || kind === "ScreenTime")
        return {kind, screen:"primary", x:80, y:100, size:100, fill:"paper", foreground:"text", historyDays:7}
    if (kind === "Dashboard") return {kind, screen:"primary", x:80, y:100, size:85, fill:"paper",
        startTab:"overview", compactTabs:true}
    if (kind === "GitHub") return {kind, screen:"primary", x:80, y:100, size:100, fill:"paper", foreground:"text",
        githubStyle:"heatmap", showProfile:true, showToday:true, showStreak:true, showMonths:true,
        showTotal:true, showBest:true, showStars:true}
    if (kind === "Music") return {kind, screen: "primary", x: 80, y: 100, size: 100,
        fill: "paper", foreground: "text", showLyrics: false}
    if (kind === "Visualizer") return {kind, screen: "primary", x: 80, y: 100, size: 100,
        fill: "yellow", foreground: "onFill", style: "spectrum", barCount: 40, length: 356, graphHeight: 152, frameless: false, hideIdle: false, hideNoMedia: false, idleAfter: 2000}
    if (kind === "Weather") {
        return {kind: "Weather", screen: "primary", x: 80, y: 100, size: 100, fill: "sky", units: "metric", weatherStyle: "classic"}
    }
    if (kind === "Pomodoro") {
        return {kind: "Pomodoro", screen: "primary", x: 80, y: 100, size: 100, fill: "coral"}
    }
    if (kind === "Gallery") {
        return {kind: "Gallery", screen: "primary", x: 80, y: 100, size: 100, fill: "paper", foreground: "text",
            imagePath: "", images: [], folder: "", fit: "cover", photoButtons: "always", showCounter: true, interval: 0, random: false, transition: "fade", frameless: false, caption: ""}
    }
    if (kind === "Collage") {
        return {kind: "Collage", screen: "primary", x: 80, y: 100, size: 100, fill: "yellow", foreground: "onFill",
            preset: "grid-2x2", photoLimit: 0, customBands: [2, 2], customWeights: [1, 1], customColumns: false,
            frameless: false, photoButtons: "always", images: [], folder: "", gap: 6, interval: 0, random: false, transition: "fade",
            scrapbookCount: 4, scrapbookScale: 52, scrapbookTilt: 4, scrapbookFrame: 6, scrapbookTape: true, caption: "Memories"}
    }
    return {kind: kind, screen: "primary", x: 80, y: 100, size: 100,
        fill: kind === "Note" ? "yellow" : "accent", text: "Remember", format: "HH:mm"}
}

function validateDesktop(state) {
    for (const tile of state.desktop ?? []) {
        if (tile.kind === "GitHub") {
            if (!["compact", "heatmap"].includes(tile.githubStyle ?? "heatmap")) return "Choose a GitHub board layout."
            for (const key of ["showProfile", "showToday", "showStreak", "showMonths", "showTotal", "showBest", "showStars"])
                if (tile[key] !== undefined && typeof tile[key] !== "boolean") return "Choose what to show on the GitHub board."
        }
        if (["NetworkHistory", "ScreenTime"].includes(tile.kind) && ![7, 14, 30].includes(tile.historyDays ?? 7))
            return "Choose a desktop history range of 7, 14 or 30 days."
        if (tile.kind === "Dashboard") {
            if (tile.startTab !== undefined && !Dashboard.dashboardChoices.some(t => t.id === tile.startTab))
                return "Choose a dashboard starting tab."
            if (tile.compactTabs !== undefined && typeof tile.compactTabs !== "boolean")
                return "Choose a desktop dashboard tab style."
        }
        if (tile.interactiveControls !== undefined && typeof tile.interactiveControls !== "boolean")
            return "Choose whether click-through widgets allow control clicks."
        if (["Gallery","Collage"].includes(tile.kind)) {
            if (!["always", "hover", "hidden"].includes(tile.photoButtons ?? "always"))
                return "Choose when to show the photo buttons."
            if (tile.interval !== undefined && (!Number.isInteger(tile.interval) || tile.interval < 0 || tile.interval > 86400))
                return "Choose an auto change interval of up to 24 hours."
            if (tile.randomInterval && tile.interval > 0 && (!Number.isInteger(tile.minInterval ?? 2)
                    || (tile.minInterval ?? 2) < 1 || (tile.minInterval ?? 2) >= tile.interval))
                return "Choose a minimum delay below the auto change interval."
        }
        if (tile.kind === "Gallery" && tile.showCounter !== undefined && typeof tile.showCounter !== "boolean")
            return "Choose whether to show the Gallery counter."
        if (tile.kind === "Gallery") {
            if (!["single","canvas"].includes(tile.galleryLayout ?? "single")) return "Choose a Gallery layout."
            for (const key of ["canvasWidth","canvasHeight"]) {
                const n = tile[key]
                if (n !== undefined && (!Number.isInteger(n) || n < 120 || n > 1920))
                    return "Gallery canvas dimensions must be 120–1920 pixels."
            }
            if (tile.frames !== undefined && (!Array.isArray(tile.frames) || !tile.frames.length ||
                tile.frames.length > Gallery.maxGalleryFrames || tile.frames.some(f => !f ||
                ![f.x,f.y,f.w,f.h,f.photo].every(Number.isInteger) || f.photo < 0 ||
                (f.rotation !== undefined && (!Number.isInteger(f.rotation) || Math.abs(f.rotation) > 180)) ||
                f.x < 0 || f.y < 0 || f.w < 40 || f.h < 40 || f.x+f.w > 1000 || f.y+f.h > 1000)))
                return "Keep each Gallery frame within the canvas."
        }
        if (tile.kind !== "Collage") continue
        if (tile.customColumns !== undefined && typeof tile.customColumns !== "boolean")
            return "Choose rows or columns for the collage."
        if (tile.photoLimit !== undefined && (!Number.isInteger(tile.photoLimit) || tile.photoLimit < 0 || tile.photoLimit > 36))
            return "Choose a photo limit between 1 and 36 or use all slots."
        for (const key of ["customBands", "customWeights"]) {
            const values = tile[key]
            if (values !== undefined && (!Array.isArray(values) || !values.length || values.length > 6 ||
                values.some(v => !Number.isInteger(v) || v < 1 || v > 6)))
                return "Choose 1–6 rows or columns, each with 1–6 photos and a size of 1–6."
        }
    }
    if (state.desktopGrid !== undefined) {
        const gs = state.desktopGrid.size ?? defaultGridSize
        if (!Number.isInteger(gs) || gs < minGridSize || gs > maxGridSize)
            return "Desktop grid size must be between " + minGridSize + " and " + maxGridSize + " px."
    }
    return ""
}
