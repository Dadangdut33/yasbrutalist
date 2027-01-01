// Pure JS shared by QML and the Node tests. One widget of each kind per bar.
var edges = ["top", "right", "bottom", "left"]
var styles = ["island", "separated", "connected", "frame"]
var slots = ["left", "center", "right"]
var toggles = [true, false]
var hideModes = ["never", "maximized", "always"]
var minThickness = 24
var maxThickness = 128
var maxFrameRadius = 64
var maxWidgetGap = 32
var maxEndPad = 48
var maxCrossPad = 24
var minGridSize = 1
var maxGridSize = 160
var defaultGridSize = 32
var gridPresets = [1, 4, 8, 16, 24, 32, 48, 64, 96, 128, 160]
var popupEffects = ["slide", "slideOnly", "fade", "zoom", "none"]
var popupStyles = [
    { id: "floating", name: "Floating" },
    { id: "connected", name: "Connected to bar / frame" }
]
var popupStyleIds = popupStyles.map(p => p.id)
var dateFormats = ["d MMM yyyy", "ddd, d MMM", "yyyy-MM-dd"]
var colors = ["paper", "face", "inset", "ink", "tray", "slab", "accent", "sky", "teal", "green", "lime", "yellow", "orange", "coral", "pink", "purple"]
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
var intervalPresets = [1, 5, 15, 30, 60, 120]
var backdropModes = [
    { id: "none", name: "Off (Solid)", desc: "Crisp opaque solid paper surfaces." },
    { id: "blur", name: "Blur", desc: "Native Windows 11 blur behind translucent bars and popups." },
    { id: "acrylic", name: "Acrylic", desc: "Frosted translucent glass tint on bars, popups and Settings." },
    { id: "mica", name: "Mica", desc: "Wallpaper-tinted Windows 11 Mica material on Settings and frosted bars." },
    { id: "mica_alt", name: "Mica Alt", desc: "Deeper tabbed Mica material on Settings and translucent bars." }
]
var backdropModeIds = backdropModes.map(b => b.id)
var hotzoneCorners = ["top-left", "top-right", "bottom-left", "bottom-right"]
var hotzoneLocations = edges.concat(hotzoneCorners, ["free"])
function isCorner(edge) { return hotzoneCorners.includes(edge) }
function isFree(edge) { return edge === "free" }
var osdPositions = [
    { id: "top-center", name: "Top Center" },
    { id: "top-left", name: "Top Left" },
    { id: "top-right", name: "Top Right" },
    { id: "bottom-center", name: "Bottom Center" },
    { id: "bottom-left", name: "Bottom Left" },
    { id: "bottom-right", name: "Bottom Right" },
    { id: "left-center", name: "Left Center" },
    { id: "right-center", name: "Right Center" }
]
var osdPositionIds = osdPositions.map(p => p.id)
var osdStyles = [
    { id: "pill", name: "Pill" },
    { id: "card", name: "Card" },
    { id: "vertical", name: "Vertical Bar" }
]
var osdStyleIds = osdStyles.map(s => s.id)
var osdSoundStyles = [
    { id: "pop", name: "Droplet" },
    { id: "marimba", name: "Chime" },
    { id: "glass", name: "Message" }
]
var osdSoundStyleIds = osdSoundStyles.map(s => s.id)
var notificationPositions = [
    { id: "top-right", name: "Top Right" },
    { id: "top-left", name: "Top Left" },
    { id: "top-center", name: "Top Center" },
    { id: "bottom-right", name: "Bottom Right" },
    { id: "bottom-left", name: "Bottom Left" },
    { id: "bottom-center", name: "Bottom Center" }
]
var notificationPositionIds = notificationPositions.map(p => p.id)
var notificationSounds = [
    { id: "none", name: "Silent" },
    { id: "default", name: "Message" },
    { id: "chime", name: "Instant Alert" },
    { id: "pop", name: "Soft Droplet" },
    { id: "alert", name: "Chime" }
]
var notificationSoundIds = notificationSounds.map(s => s.id)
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

var quickMenuDefaults = {
    dashboard: ["wallpapers", "notes", "tasks"],
    launcher: ["dashboard", "clipboardPlus", "wallpapers", "settings"]
}
function launcherSettings(state) {
    const current = state?.launcher ?? {}
    const old = state?.dock?.settings?.Taskbar ?? {}
    const backend = current.backend ?? old.everythingBackend
    return {
        files: current.files ?? old.everythingSearch ?? true,
        backend: ["disk", "everything"].includes(backend) ? backend : "auto",
        remember: !!current.remember,
        recent: current.recent !== false
    }
}
function quickCatalog(state, panel) {
    const names = {wallpapers: "Walls", controlCenter: "Controls", volumeBrightness: "Levels"}
    const items = hotzonePopups.filter(a => a.id !== panel).map(a =>
        Object.assign({}, a, {name: names[a.id] ?? a.name}))
    items.push({id:"settings", name:"Settings", tone:"face", icon:"\ue713"})
    items.push({id:"taskmgr", name:"Task Mgr", tone:"orange", icon:"\ue9d9"})
    items.push({id:"terminal", name:"Terminal", tone:"green", icon:"\ue756"})
    items.push({id:"snip", name:"Snip", tone:"pink", icon:"\uef1f"})
    items.push({id:"lock", name:"Lock PC", tone:"coral", icon:"\ue72e"})
    for (const c of hotkeySettings(state).custom)
        if (c.command.trim()) items.push({id: "custom:" + c.id, name: c.name, icon:"\ue8a7", tone:"yellow"})
    if (panel === "dashboard") {
        for (const item of items) item.defaultIcon = item.icon
        for (const extra of Array.isArray(state?.dashboardShortcuts) ? state.dashboardShortcuts : []) {
            if (typeof extra?.id !== "string") continue
            if (extra.id.startsWith("launch:"))
                items.push({id:extra.id, name:extra.name, command:extra.command, tone:"sky", icon:"\ue8a7"})
            const item = items.find(a => a.id === extra.id)
            if (item) {
                if (extra.icon) item.icon = extra.icon
                if (extra.image) item.image = photoUrl(extra.image)
            }
        }
    }
    return items
}
function quickMenu(state, panel) {
    const ids = state?.quickMenus?.[panel]
    const catalog = quickCatalog(state, panel)
    return (Array.isArray(ids) ? ids : quickMenuDefaults[panel])
        .filter((id,i,list) => list.indexOf(id) === i)
        .map(id => catalog.find(a => a.id === id)).filter(Boolean)
        .slice(0, panel === "dashboard" ? 8 : 5)
}
var hotzonePopupIds = hotzonePopups.map(p => p.id)
var hotzoneAligns = ["start", "center", "end"]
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
var desktopKinds = ["Clock", "Date", "Note", "Weather", "Pomodoro", "Gallery", "Collage", "Visualizer", "Music", "Dashboard", "GitHub"]
var collagePresets = [
    { id: "grid-2x2", name: "2×2 Grid", slots: 4, desc: "Four balanced square tiles" },
    { id: "hero-left", name: "Hero + 2 Stack", slots: 3, desc: "One large portrait beside two stacked shots" },
    { id: "hero-top", name: "Banner + 3 Strip", slots: 4, desc: "Wide banner header over three thumbnails" },
    { id: "triptych", name: "Triptych", slots: 3, desc: "Three side-by-side vertical frames" },
    { id: "scrapbook", name: "Scrapbook", slots: 4, desc: "Tilted Polaroid-style overlapping frames" },
    { id: "mosaic-6", name: "3×2 Mosaic", slots: 6, desc: "Six-photo contact sheet grid" },
    { id: "custom", name: "Custom", desc: "Choose the size and photo count of each row or column" }
]
var collagePresetIds = collagePresets.map(p => p.id)
// Windows paths from the picker, Explorer's Copy as path, and YASB's library.
function photoPath(value) {
    let path = String(value ?? "").trim().replace(/^"(.*)"$/, "$1")
    if (/^file:\/\//i.test(path)) {
        path = path.slice(5).replace(/^\/\/\/(?=[a-z]:)/i, "").replace(/^\/\/\//, "/")
        try { path = decodeURIComponent(path) } catch (_) {}
    }
    return path.replace(/\\/g, "/")
}

function photoUrl(value) {
    const path = photoPath(value)
    if (!path || /^(https?:|qrc:)/i.test(path)) return path
    const url = encodeURI(path).replace(/#/g, "%23").replace(/\?/g, "%3F")
    return (path.startsWith("//") ? "file:" : path.startsWith("/") ? "file://" : "file:///") + url
}

function customBands(spec) {
    const bands = Array.from(spec.customBands ?? [])
    return bands.length ? bands.slice(0, 6).map(n => Math.max(1, Math.min(6, Math.round(n) || 1))) : [2, 2]
}

function collageCapacity(spec) {
    if (spec.preset === "custom") return customBands(spec).reduce((n, count) => n + count, 0)
    if (spec.preset === "scrapbook") return Math.max(3, Math.min(6, spec.scrapbookCount ?? 4))
    return collagePresets.find(p => p.id === spec.preset)?.slots ?? 4
}

function collageLimit(spec) {
    const capacity = collageCapacity(spec)
    return Math.min(capacity, spec.photoLimit > 0 ? spec.photoLimit : capacity)
}

// Reflow partial rows to fill the canvas. The limit affects simultaneous slots only.
function collageRects(spec, width, height, gap, available) {
    const custom = spec.preset === "custom"
    const vertical = custom ? !!spec.customColumns : spec.preset === "hero-left"
    const counts = custom ? customBands(spec) : ({
        "hero-left": [1, 2], "hero-top": [1, 3], "triptych": [3], "mosaic-6": [3, 3]
    }[spec.preset] ?? [2, 2])
    const weights = custom ? spec.customWeights ?? [] : (spec.preset || "").startsWith("hero-") ? [58, 42] : []
    let remaining = collageLimit(spec)
    if (available > 0 && (custom || spec.photoLimit > 0)) remaining = Math.min(remaining, available)
    const rows = []
    let total = 0
    for (let i = 0; i < counts.length && remaining > 0; i++) {
        const count = Math.min(remaining, counts[i])
        const weight = Number(weights[i]) || 1
        rows.push({count, weight})
        remaining -= count
        total += weight
    }
    const across = vertical ? height : width
    const along = vertical ? width : height
    const space = (extent, n) => Math.max(0, Math.min(gap, Math.floor((extent - 12 * n) / Math.max(1, n - 1))))
    const between = space(along, rows.length)
    const free = along - between * (rows.length - 1)
    const minSize = custom ? Math.min(12, free / rows.length) : 0
    const rects = []
    let cursor = 0, sum = 0
    for (let r = 0; r < rows.length; r++) {
        const row = rows[r]
        sum += row.weight
        const end = Math.round(minSize * (r + 1) + (free - minSize * rows.length) * sum / total) + between * r
        const gutter = space(across, row.count)
        const step = (across + gutter) / row.count
        for (let i = 0; i < row.count; i++) {
            const start = Math.round(i * step)
            const extent = Math.round((i + 1) * step) - gutter - start
            rects.push(vertical ? {x: cursor, y: start, w: end - cursor, h: extent}
                                : {x: start, y: cursor, w: extent, h: end - cursor})
        }
        cursor = end + between
    }
    return rects
}

var mediaTransitions = [
    { id: "fade", name: "Fade" },
    { id: "slide", name: "Slide" },
    { id: "zoom", name: "Zoom" },
    { id: "none", name: "None" }
]
var mediaTransitionIds = mediaTransitions.map(t => t.id)
var hotkeyActionIds = hotkeyActions.map(a => a.id)
var meterOptions = {
    display: ["icon + text", "ring", "ring + text", "graph", "graph + text", "text", "icon"],
    updateInterval: [2000, 1000, 5000, 10000]
}
var drives = "CDEFGHIJKLMNOPQRSTUVWXYZAB".split("")
var meterModes = ["inherit"].concat(meterOptions.display)
var performanceIcons = {
    cpu: [
        { glyph: "\ueea1", name: "Chip" },
        { glyph: "\ue950", name: "Processor" },
        { glyph: "\ue9d9", name: "Pulse" },
        { glyph: "\ue7f8", name: "Gauge" },
        { glyph: "\ue945", name: "Speed" },
        { glyph: "\uec4a", name: "Bolt" }
    ],
    memory: [
        { glyph: "\ueea0", name: "RAM" },
        { glyph: "\ue964", name: "Grid" },
        { glyph: "\ue74c", name: "Stack" },
        { glyph: "\ue958", name: "Blocks" },
        { glyph: "\ue8b7", name: "Vault" },
        { glyph: "\ue7f8", name: "Gauge" }
    ],
    gpu: [
        { glyph: "\uf211", name: "GPU Card" },
        { glyph: "\ue7f4", name: "Display" },
        { glyph: "\ue7fc", name: "Gaming" },
        { glyph: "\uec4a", name: "Turbo" },
        { glyph: "\ue945", name: "Perf" },
        { glyph: "\ue81e", name: "3D" },
        { glyph: "\ueea1", name: "Chip" }
    ],
    vram: [
        { glyph: "\ue7f4", name: "Display" },
        { glyph: "\ueea0", name: "Memory" },
        { glyph: "\uf211", name: "GPU Card" },
        { glyph: "\ue964", name: "Grid" },
        { glyph: "\ue74c", name: "Layers" },
        { glyph: "\ue81e", name: "3D" }
    ],
    disk: [
        { glyph: "\ueda2", name: "Drive" },
        { glyph: "\ue74e", name: "Disk" },
        { glyph: "\uec50", name: "Storage" },
        { glyph: "\ue8b7", name: "Folder" },
        { glyph: "\ue8f1", name: "Library" },
        { glyph: "\ue958", name: "Blocks" }
    ]
}
var spectrumStyles = ["wave", "bars", "dots", "spectrum", "steps", "ribbon", "mirror", "orbit"]
var spectrumRates = [0, 15, 24, 30, 48, 60, 75, 90, 120, 144, 165, 180, 240]
var workspaceTileStyles = ["brutal", "pill", "flat", "dot", "underline"]
var workspaceTileStyleOpts = {
    tileStyle: workspaceTileStyles,
    focusedTone: [""],
    activeTone: [""],
    populatedTone: [""],
    emptyTone: [""],
    borderTone: [""]
}
var options = {
    Battery: {hideOnAC: [false, true], showEstimate: [false, true], lowThreshold: [20, 15, 25, 30]},
    KeyboardInput: {showIcon: toggles, showCountry: [false, true], showInputMethod: toggles},
    ActiveKeys: {openPopupOnClick: toggles, hideWhenIdle: toggles, showCaps: toggles, showNum: toggles, showScroll: toggles, showInsert: [false,true]},
    Recording: {hideWhenIdle: toggles, showStreaming: toggles, showDuration: toggles, port: [4455, 4444]},
    Reminder: {showLabel: toggles, hideWhenIdle: [false, true]},
    Agenda: {showLabel: toggles},
    ScreenTime: {showLabel: toggles, hideWhenIdle: [false, true]},
    FileShelf: {showLabel: toggles, showCount: toggles, iconSize: [15, 18, 20, 22]},
    AiUsage: {viewMode: ["bars", "summary", "compact", "icon"], showCodex: toggles, showClaude: toggles,
        showAntigravity: toggles, showResetTime: toggles, iconSize: [15, 18, 20, 22]},
    GitHub: {viewMode: ["sparkline", "streak", "today", "notifications", "icon"], heatmapDays: [14], barFormat: [""], showLabel: [false, true],
        iconSize: [15, 18, 20, 22]},
    PowerMenu: {iconSize: [15, 18, 20, 22]},
    WindowsDesktops: Object.assign({tileStyle: workspaceTileStyles, squareSize: [20, 16, 18, 22], scrollSwitching: toggles,
        hideWhenOtherWmConnected: [false, true], focusedTone: [""], populatedTone: [""], emptyTone: [""], borderTone: [""]}),
    KomorebiWorkspaces: Object.assign({tileStyle: workspaceTileStyles, squareSize: [22, 18, 20, 24, 28], showLabels: toggles, showAppIcons: [false, true],
        maxIcons: [3, 1, 2, 4, 6], hideDuplicates: toggles, hideFloating: toggles,
        hideEmptyWorkspaces: [false, true], showWorkspaceLayer: [false, true],
        enableScrollSwitching: toggles, reverseScrollDirection: [false, true], hideIfOffline: toggles,
        focusedTone: [""], populatedTone: [""], emptyTone: [""], borderTone: [""]}),
    KomorebiControl: {iconSize: [18, 14, 16, 20, 22], showLabel: [false, true], hideIfOffline: [false, true],
        withWhkd: toggles, withMasir: [false, true], withBar: [false, true]},
    GlazewmWorkspaces: Object.assign({tileStyle: workspaceTileStyles, serverUri: ["ws://localhost:6123"], monitorExclusive: toggles, squareSize: [22, 18, 20, 24, 28],
        showLabels: toggles, showAppIcons: [false, true], maxIcons: [3, 1, 2, 4, 6],
        hideDuplicates: toggles, hideFloating: [false, true],
        enableScrollSwitching: toggles, reverseScrollDirection: [false, true], hideIfOffline: toggles}, workspaceTileStyleOpts),
    GlazeWmControl: {motionWM: [false, true], serverUri: ["ws://localhost:6123"], iconSize: [18, 14, 16, 20, 22],
        showLabel: [false, true], showBindingMode: toggles, monitorExclusive: toggles, hideIfOffline: [false, true]},
    MotionWmWorkspaces: Object.assign({tileStyle: workspaceTileStyles, serverUri: ["ws://localhost:6123"], monitorExclusive: toggles, squareSize: [22, 18, 20, 24, 28],
        showLabels: toggles, enableScrollSwitching: toggles, reverseScrollDirection: [false, true], hideIfOffline: toggles}, workspaceTileStyleOpts),
    MotionWmControl: {serverUri: ["ws://localhost:6123"], iconSize: [18, 14, 16, 20, 22],
        showLabel: [false, true], hideIfOffline: [false, true]},
    MotionWmKeybinds: {configPath: [""], showDefaults: toggles, showLabel: [false, true],
        hideIfOffline: [false, true], iconSize: [16, 14, 18, 20, 22]},
    ActiveWindow: {maxLength: [32, 16, 24, 48], monitorExclusive: [false, true],
        showEmpty: [false, true], emptyText: ["Desktop", "Workspace", "Ready", ""],
        emptyIcon: ["\ue7f4", "\ue80f", "\ue737", "\ue734"]},
    Media: {popupWidth: [280, 320, 360, 420, 480], popupLayout: ["classic", "compact"], showLyrics: [false, true], hideEmpty: toggles, hidePaused: [false, true], showThumbnail: toggles,
        showTitle: toggles, showArtist: toggles, showProgress: [false, true],
        controls: ["play", "all", "none"], verticalTitle: [false, true], maxLabelWidth: [220, 100, 160, 280]},
    Lyrics: {maxWidth: [240, 140, 200, 320, 420], fixedWidth: [false, true], align: ["center", "left", "right"],
        showIcon: toggles, showProgress: toggles, scrollLong: toggles, showRomanization: [false, true],
        hideEmpty: [false, true],
        missingText: ["track", "icon", "message", "hide"], idleText: ["icon", "track", "message", "hide"],
        hidePaused: [false, true], verticalMode: ["icon", "hide"], iconSize: [15, 18, 20, 22]},
    Visualizer: {style: spectrumStyles, length: [84], barCount: [21], autoStretch: [false, true],
        sensitivity: [65], smoothness: [32], autoGain: toggles, hideIdle: toggles, hideNoMedia: [false, true],
        idleAfter: [2000], framerate: spectrumRates},
    ControlCenter: {showVolume: [false, true]},
    Cpu: Object.assign({}, meterOptions, {graphGrid: toggles}),
    Memory: Object.assign({}, meterOptions, {updateInterval: [5000, 1000, 2000, 10000], graphGrid: toggles}),
    Gpu: Object.assign({}, meterOptions, {gpuIndex: [0, 1, 2, 3]}),
    Disk: Object.assign({}, meterOptions, {drive: drives}),
    Performance: Object.assign({}, meterOptions, {
        cpu: toggles, memory: toggles, gpu: [false, true], vram: [false, true],
        disk: [false, true], drive: drives, gpuIndex: [0, 1, 2, 3],
        cpuMode: meterModes, memoryMode: meterModes, gpuMode: meterModes,
        vramMode: meterModes, diskMode: meterModes,
        cpuColor: [""].concat(colors), memoryColor: [""].concat(colors),
        gpuColor: [""].concat(colors), gpu1Color: [""].concat(colors),
        vramColor: [""].concat(colors), diskColor: [""].concat(colors),
        cpuIcon: [""], memoryIcon: [""], gpuIcon: [""], vramIcon: [""], diskIcon: [""]
    }),
    Systray: {iconsPerRow: [5, 4, 6, 8], showBattery: [false, true]},
    Volume: {scrollStep: [2, 1, 5, 10], invertWheel: [false, true], showValue: [false, true]},
    VolumeBrightness: {volumeStep: [2, 1, 5, 10], brightnessStep: [5, 2, 10, 15], invertWheel: [false, true], showValues: [false, true], iconSize: [15, 18, 20, 22]},
    Network: {hideIfEthernet: [false, true], signalInterval: [1000, 2000, 5000]},
    BrutTheme: {iconSize: [15, 18, 20, 22]},
    BrutClock: {format: ["HH:mm", "HH:mm:ss", "h:mm AP"], dateFormat: ["dddd, MMM d", "yyyy-MM-dd", "ddd, d MMM yyyy"],
        orientation: ["vertical", "horizontal", "auto"], clickAction: ["dashboard", "popup"],
        showAnalog: toggles, showCalendar: toggles, showPopupWeather: toggles, units: ["metric", "imperial"]},
    Divider: {dividerStyle: ["line", "dots", "dash", "pill", "spacer"], autoHide: toggles, length: [16, 10, 20, 28], thickness: [2, 1, 3, 4], opacity: [65, 35, 85, 100]},
    Notifications: {hideEmpty: [false, true], iconSize: [15, 18, 20, 22]},
    Clipboard: {maxItems: [50, 25, 100, 200], openMode: ["popup", "workspace"], showCount: toggles, autoCapture: toggles, iconSize: [15, 18, 20, 22]},
    ClipboardPlus: {maxItems: [50, 25, 100, 200], showCount: toggles, showLabel: [false, true], autoCapture: toggles, iconSize: [15, 18, 20, 22]},
    Notes: {showCount: toggles, iconSize: [15, 18, 20, 22]},
    Tasks: {showCount: toggles, showPomodoro: [false, true], iconSize: [15, 18, 20, 22]},
    Weather: {units: ["metric", "imperial"], showIcon: toggles, showTemp: toggles, showCondition: [false, true], hours: [5, 3, 6, 8]},
    WallpaperChooser: {showLabel: [false, true], iconSize: [15, 18, 20, 22]},
    Pomodoro: {focusMinutes: [25, 15, 20, 30, 45, 50, 60], shortBreakMinutes: [5, 3, 10, 15],
        longBreakMinutes: [15, 10, 20, 30], showMode: [false, true], notifyOnFinish: toggles, iconSize: [15, 18, 20, 22]},
    NetworkTraffic: {updateInterval: [1500, 1000, 2000, 5000], unitBits: [false, true],
        hideWhenIdle: [false, true], showIcon: toggles, showUpload: toggles, consistentWidth: [false, true],
        minWidth: [148, 120, 168, 196], iconSize: [15, 18, 20, 22], downloadColor: [""], uploadColor: [""]},
    Privacy: {hideWhenIdle: toggles, showMic: toggles, showCamera: toggles, showLocation: toggles,
        showCapture: toggles, iconSize: [15, 18, 20, 22]},
    PowerPlan: {showLabel: toggles, iconSize: [15, 18, 20, 22]},
    RecycleBin: {showCount: toggles, showSize: [false, true], hideWhenEmpty: [false, true], iconSize: [15, 18, 20, 22]},
    Dashboard: {showLabel: [false, true], hoverOpen: toggles, iconSize: [15, 18, 20, 22]},
    Launcher: {showLabel: [false, true], iconSize: [15, 18, 20, 22]},
    Taskbar: {iconSize: [16, 20, 24, 28, 32], onlyThisScreen: [false, true], grouping: toggles,
        showCount: toggles, showIndicator: toggles, middleClick: ["launch", "close", "none"],
        launcherEnabled: toggles, launcherPosition: ["start", "center", "end"],
        everythingSearch: toggles, everythingBackend: ["auto", "everything", "disk"],
        preview: toggles, showProcessStats: toggles, previewWidth: [240, 200, 280, 320],
        previewDelay: [300, 150, 400, 600], peek: toggles}
}

var labels = {
    Recording: "Recording · OBS", KeyboardInput: "Keyboard input", ActiveKeys: "Lock keys", Battery: "Battery", Reminder: "Reminders", Agenda: "Calendar", ScreenTime: "Screen time", FileShelf: "File shelf", AiUsage: "AI Usage", GitHub: "GitHub",
    PowerMenu: "Power menu", WindowsDesktops: "Workspaces", KomorebiWorkspaces: "Komorebi workspaces",
    KomorebiControl: "Komorebi control", GlazewmWorkspaces: "GlazeWM workspaces", GlazeWmControl: "GlazeWM control",
    MotionWmWorkspaces: "MotionWM workspaces", MotionWmControl: "MotionWM control",
    MotionWmKeybinds: "MotionWM keybinds", ActiveWindow: "Active window",
    Media: "Media player", Lyrics: "Lyrics", Visualizer: "Audio visualizer", ControlCenter: "Control center",
    Cpu: "CPU", Memory: "Memory", Gpu: "GPU", Disk: "Storage", Performance: "System monitor",
    Systray: "System tray", Volume: "Volume", VolumeBrightness: "Volume + Brightness", Network: "Network",
    BrutTheme: "Theme picker", BrutClock: "Clock", Divider: "Divider", Notifications: "Notifications", Clipboard: "Clipboard", ClipboardPlus: "Clipboard+",
    Notes: "Notes", Tasks: "Tasks", Weather: "Weather", WallpaperChooser: "Wallpaper chooser",
    Pomodoro: "Pomodoro timer", NetworkTraffic: "Network traffic", Privacy: "Privacy indicator", PowerPlan: "Power plan",
    RecycleBin: "Recycle Bin", Dashboard: "Dashboard", Launcher: "App Launcher", Taskbar: "Taskbar"
}
var widgetMeta = {
    Battery: {icon: "\ue83f", tone: "green", desc: "Charge level, time remaining and low battery alerts"},
    KeyboardInput: {icon: "\ue765", tone: "teal", desc: "Change the input language and keyboard layout for the active window"},
    ActiveKeys: {icon: "\ue765", tone: "sky", desc: "Caps, Num, Scroll and Insert key status"},
    Recording: {icon: "\ue7c8", tone: "coral", desc: "OBS recording and stream timer via local WebSocket. Set OBS_PASSWORD if required."},
    Reminder: {icon: "\uea8f", tone: "yellow", desc: "Schedule one-off or repeating reminders"},
    ScreenTime: {icon: "\ue916", tone: "teal", desc: "Active computer time, daily limit, per-app usage and trend"},
    FileShelf: {icon: "\ue8b7", tone: "sky", desc: "Recent downloads, screenshots & subfolder-tagged files"},
    AiUsage: {icon: "\ue99a", tone: "purple", desc: "Local Codex, Claude Code & Antigravity quota, tokens and turns"},
    GitHub: {icon: "github", tone: "green", desc: "Contribution heatmap, streak, repos, PRs & notifications"},
    Agenda: {icon: "\ue787", tone: "sky", desc: "Your schedule, recurring events and iCalendar feeds"},
    PowerMenu: {icon: "\ue7e8", tone: "yellow", desc: "Shutdown, restart, sleep and lock actions"},
    WindowsDesktops: {icon: "\ue7f4", tone: "face", desc: "Switch and rename virtual desktops"},
    KomorebiWorkspaces: {icon: "\ue7f4", tone: "face", desc: "Komorebi tiling workspaces with app icons, scroll switching & layer badges"},
    KomorebiControl: {icon: "\ue8a9", tone: "purple", desc: "Live Komorebi layout icon, visual layout picker, start/stop & whkd hotkeys"},
    GlazewmWorkspaces: {icon: "\ue7f4", tone: "face", desc: "GlazeWM v3 tiling workspaces with app icons"},
    GlazeWmControl: {icon: "\ue8a9", tone: "teal", desc: "GlazeWM v3 split direction, binding mode & window controls"},
    MotionWmWorkspaces: {icon: "\ue7f4", tone: "face", desc: "Dedicated MotionWM per-monitor workspaces over direct IPC"},
    MotionWmControl: {icon: "\ue8a9", tone: "teal", desc: "MotionWM live layout icon, 9-layout picker, Niri/Hyprland & window controls"},
    MotionWmKeybinds: {icon: "\ue765", tone: "yellow", desc: "Searchable MotionWM keybind cheat sheet read directly from config.toml"},
    ActiveWindow: {icon: "\ue737", tone: "face", desc: "Focused window title and quick window actions"},
    Media: {icon: "\ue8d6", tone: "pink", desc: "Now playing info, artwork and playback controls"},
    Lyrics: {icon: "\ue8d6", tone: "pink", desc: "Live synced lyric line on the bar with progress underline & search"},
    Visualizer: {icon: "\ue995", tone: "face", desc: "Live audio spectrum — click to open Now Playing"},
    ControlCenter: {icon: "\ue9e9", tone: "accent", desc: "Quick toggles, volume, brightness and media"},
    Cpu: {icon: "\ue950", tone: "green", desc: "Processor usage meter and history"},
    Memory: {icon: "\ue964", tone: "purple", desc: "RAM usage meter and breakdown"},
    Gpu: {icon: "\ue7f4", tone: "face", desc: "Graphics utilization and memory"},
    Disk: {icon: "\ueda2", tone: "face", desc: "Drive space usage meter"},
    Performance: {icon: "\ue9d9", tone: "green", desc: "Multi-GPU CPU, RAM, VRAM, disk monitor & processes"},
    Systray: {icon: "\ue70e", tone: "tray", desc: "System tray icons and optional battery status"},
    Volume: {icon: "\ue767", tone: "face", desc: "Master volume, app mixer and output switcher"},
    VolumeBrightness: {icon: "\ue706", tone: "yellow", desc: "Combined speaker volume & display brightness with custom scroll steps"},
    Network: {icon: "\ue701", tone: "face", desc: "Wi-Fi and Ethernet status and switcher"},
    BrutTheme: {icon: "\ue790", tone: "slab", desc: "Palette switcher and Shell Settings shortcut"},
    BrutClock: {icon: "\ue823", tone: "accent", desc: "Time display with analog clock, weather and calendar"},
    Divider: {icon: "\ue949", tone: "inset", desc: "Clean line, dotted, dashed, pill or blank visual separator"},
    Notifications: {icon: "\uea8f", tone: "coral", desc: "Notification badge and history"},
    Clipboard: {icon: "\ue77f", tone: "sky", desc: "Categorized clipboard history (text, images, colors, links, code, files)"},
    ClipboardPlus: {icon: "\uf0e3", tone: "sky", desc: "Full-screen Clipboard+, sticky notes canvas, pinned items & ToDo workspace"},
    Notes: {icon: "\ue70b", tone: "yellow", desc: "Quick sticky notes saved locally across bars"},
    Tasks: {icon: "\ue73a", tone: "teal", desc: "To-do checklist with priorities and due dates"},
    Weather: {icon: "\ue753", tone: "sky", desc: "Live temperature, hourly forecast and city search"},
    WallpaperChooser: {icon: "\ue91b", tone: "teal", desc: "Visual wallpaper gallery, search and monitor switcher"},
    Pomodoro: {icon: "\ue916", tone: "coral", desc: "Focus timer, breaks and stopwatch synced with desktop"},
    NetworkTraffic: {icon: "\ueda3", tone: "sky", desc: "Live transfer rates, session totals and usage history"},
    Privacy: {icon: "\ue72e", tone: "coral", desc: "Windows microphone, camera, location and screen capture activity"},
    PowerPlan: {icon: "\ue945", tone: "yellow", desc: "Switch Windows power plans and Win11 power modes"},
    RecycleBin: {icon: "\ue74d", tone: "orange", desc: "Recycle Bin item count, size, open and safe empty"},
    Dashboard: {icon: "\ue8a9", tone: "accent", desc: "Slide-down Overview, Media, Performance & Weather hub"},
    Launcher: {icon: "\ue721", tone: "yellow", desc: "App launcher with Everything file search, calculator & commands"},
    Taskbar: {icon: "\ue8a1", tone: "accent", desc: "Pinned apps, launcher button, running windows & process previews"}
}
var optionMeta = {
    showCapture: {label: "Watch screen capture"},
    hideOnAC: {label: "Hide on AC power"},
    showEstimate: {label: "Time remaining"},
    showStreaming: {label: "Show streaming"},
    showDuration: {label: "Elapsed time"},
    openPopupOnClick: {label: "Open popup instead of toggling keys on click"},
    showCaps: {label: "Caps Lock"},
    showNum: {label: "Num Lock"},
    showScroll: {label: "Scroll Lock"},
    showInsert: {label: "Insert"},
    lowThreshold: {label: "Low battery", unit: "%", control: "slider", min: 5, max: 50, step: 5},
    showLyrics: {label: "Fetch lyrics"},
    showPomodoro: {label: "Show Pomodoro timer"},
    popupWidth: {label: "Popup content width", unit: "px", control: "slider", min: 260, max: 560, step: 10},
    popupLayout: {label: "Popup layout", choices: {classic: "Classic", compact: "Compact"}},
    maxWidth: {label: "Max lyrics width", unit: "px", control: "slider", min: 80, max: 640, step: 10},
    fixedWidth: {label: "Keep fixed width"},
    align: {label: "Text alignment", choices: {left: "Left", center: "Center", right: "Right"}, order: ["left", "center", "right"]},
    scrollLong: {label: "Scroll long lyric lines"},
    showRomanization: {label: "Show romanization on bar when available"},
    missingText: {label:"No lyrics", choices:{track:"Track title", icon:"Icon only", message:"No lyrics", hide:"Hide"}},
    idleText: {label:"Paused or idle", choices:{track:"Track title", icon:"Icon only", message:"Nothing playing", hide:"Hide"}},
    verticalMode: {label: "On vertical bar", choices: {icon: "Icon only", hide: "Hide"}},
    port: {label: "Local OBS WebSocket port", control: "number", min: 1024, max: 65535},
    iconSize: {label: "Icon size", unit: "px", control: "slider", min: 12, max: 28, step: 1},
    squareSize: {label: "Tile size", unit: "px", control: "slider", min: 14, max: 32, step: 1},
    tileStyle: {label: "Workspace style", choices: {brutal: "Brutal", pill: "Pill", flat: "Flat", dot: "Dot", underline: "Underline"}, order: ["brutal", "pill", "flat", "dot", "underline"]},
    scrollSwitching: {label: "Scroll to switch desktops"},
    hideWhenOtherWmConnected: {label: "Hide when Komorebi, GlazeWM, or MotionWM is connected"},
    motionWM: {label: "Assume MotionWM if the server reports no version"},
    serverUri: {label: "IPC WebSocket URI", control: "text", placeholder: "ws://localhost:6123"},
    configPath: {label: "MotionWM config.toml path", control: "text", placeholder: "Auto (%APPDATA%\\MotionWM\\config.toml)"},
    showDefaults: {label: "Include built-in default shortcuts"},
    hideIfOffline: {label: "Hide when WM is offline"},
    hideEmptyWorkspaces: {label: "Hide empty workspaces"},
    showLabels: {label: "Show workspace numbers / names"},
    showAppIcons: {label: "Show window app icons"},
    maxIcons: {label: "Max app icons", control: "slider", min: 1, max: 8, step: 1},
    hideDuplicates: {label: "Deduplicate app icons"},
    hideFloating: {label: "Ignore floating windows"},
    showWorkspaceLayer: {label: "Show tiling / floating badge"},
    enableScrollSwitching: {label: "Scroll wheel switches workspace"},
    reverseScrollDirection: {label: "Reverse scroll direction"},
    withWhkd: {label: "Start/stop whkd with Komorebi"},
    withMasir: {label: "Start/stop masir with Komorebi"},
    withBar: {label: "Start/stop komorebi-bar"},
    showBindingMode: {label: "Show active binding mode badge"},
    maxLength: {label: "Max title length", unit: "chars", control: "slider", min: 8, max: 80, step: 2},
    monitorExclusive: {label: "Only windows on this display"},
    hideEmpty: {label: "Hide when empty"},
    hidePaused: {label: "Hide when paused"},
    showThumbnail: {label: "Show album art"},
    showTitle: {label: "Show track title"},
    showArtist: {label: "Show artist name"},
    showProgress: {label: "Show progress line"},
    controls: {label: "Playback buttons", choices: {none: "None", play: "Play", all: "All"}, order: ["none", "play", "all"]},
    verticalTitle: {label: "Rotate title on vertical bar"},
    maxLabelWidth: {label: "Max label width", unit: "px", control: "slider", min: 80, max: 480, step: 10},
    style: {label: "Visualizer style", choices: {wave: "Wave", bars: "Bars", dots: "Dots"}},
    length: {label: "Visualizer length", unit: "px", control: "slider", min: 32, max: 600, step: 4},
    sensitivity: {label: "Sensitivity", unit: "%", control: "slider", min: 1, max: 100, step: 1},
    hideIdle: {label: "Hide when nothing is playing"},
    hideNoMedia: {label: "Require active media playback"},
    idleAfter: {label: "Idle hide delay", unit: "ms", control: "slider", min: 500, max: 10000, step: 100},
    framerate: {label: "Frame rate", unit: "fps", control: "combo"},
    showVolume: {label: "Show volume percentage"},
    display: {label: "Display style", control: "combo"},
    updateInterval: {label: "Refresh interval", unit: "ms", control: "combo"},
    graphGrid: {label: "Show graph grid"},
    gpuIndex: {label: "GPU index"},
    drive: {label: "Drive letter", control: "combo"},
    iconsPerRow: {label: "Icons per row", control: "slider", min: 2, max: 12, step: 1},
    showBattery: {label: "Show battery indicator"},
    scrollStep: {label: "Scroll volume step", unit: "%", control: "slider", min: 1, max: 20, step: 1},
    showValue: {label: "Show volume percentage on bar"},
    volumeStep: {label: "Volume scroll step", unit: "%", control: "slider", min: 1, max: 20, step: 1},
    brightnessStep: {label: "Brightness scroll step", unit: "%", control: "slider", min: 1, max: 25, step: 1},
    showValues: {label: "Show percentage values on bar"},
    invertWheel: {label: "Invert scroll wheel"},
    orientation: {label: "Popup orientation", choices: {auto: "Auto", horizontal: "Horizontal", vertical: "Vertical"}, order: ["auto", "horizontal", "vertical"]},
    showEmpty: {label: "Show placeholder when no window is active"},
    emptyText: {label: "Placeholder text"},
    emptyIcon: {label: "Placeholder icon"},
    dividerStyle: {label: "Divider style", control: "combo", choices: {line: "Line", dots: "Dots", dash: "Dashed", pill: "Pill", spacer: "Spacer"}},
    autoHide: {label: "Auto-hide when no visible widgets on both sides"},
    thickness: {label: "Line thickness", unit: "px", control: "slider", min: 1, max: 8, step: 1},
    opacity: {label: "Opacity", unit: "%", control: "slider", min: 10, max: 100, step: 5},
    hideIfEthernet: {label: "Hide on wired Ethernet"},
    signalInterval: {label: "Signal refresh", unit: "ms", control: "combo"},
    units: {label: "Weather units", choices: {metric: "Metric (°C)", imperial: "Imperial (°F)"}},
    clickAction: {label: "On left click", choices: {popup: "Clock popup", dashboard: "Open Dashboard"}},
    showAnalog: {label: "Show analog clock face in popup"},
    showCalendar: {label: "Show month calendar in popup"},
    showPopupWeather: {label: "Show weather card in popup"},
    onlyThisScreen: {label: "Only apps on this display"},
    grouping: {label: "Group app windows"},
    showIndicator: {label: "Show active app indicator"},
    middleClick: {label: "Middle-click action", choices: {launch: "Launch new instance", close: "Close window", none: "Do nothing"}},
    launcherEnabled: {label: "Show App Launcher button on dock"},
    launcherPosition: {label: "Launcher button position", choices: {start: "Start (Left / Top)", center: "Center", end: "End (Right / Bottom)"}},
    everythingSearch: {label: "Enable Everything file search in Launcher"},
    everythingBackend: {label: "File search engine", choices: {auto: "Auto (Everything + Disk)", everything: "Everything only", disk: "Windows Disk"}},
    preview: {label: "Show live window previews"},
    showProcessStats: {label: "Show CPU, RAM, GPU & process count on preview"},
    previewWidth: {label: "Preview card width", unit: "px", control: "slider", min: 180, max: 420, step: 10},
    previewDelay: {label: "Preview hover delay", unit: "ms", control: "slider", min: 0, max: 1500, step: 50},
    peek: {label: "Aero peek on preview hover"},
    hoverOpen: {label: "Open dashboard on hover"},
    maxItems: {label: "History limit", unit: "items", control: "slider", min: 10, max: 500, step: 5},
    openMode: {label: "Left-click action", choices: {popup: "Compact popup", workspace: "Clipboard+ workspace"}},
    showCount: {label: "Show item count on bar"},
    autoCapture: {label: "Auto-capture Windows clipboard"},
    showCountry: {label: "Show country code on horizontal bars"},
    showInputMethod: {label: "Show input method (IME)"},
    showIcon: {label: "Show icon"},
    showTemp: {label: "Show temperature"},
    showCondition: {label: "Show condition text"},
    hours: {label: "Forecast hours", unit: "hrs", control: "slider", min: 3, max: 12, step: 1},
    consistentWidth: {label: "Use consistent fixed width"},
    minWidth: {label: "Fixed width", unit: "px", control: "slider", min: 96, max: 280, step: 4},
    showMic: {label: "Watch microphone access"},
    showCamera: {label: "Watch camera access"},
    showLocation: {label: "Watch location access"},
    showLabel: {label: "Show text label"},
    focusMinutes: {label: "Focus length", unit: "min", control: "slider", min: 5, max: 90, step: 5},
    shortBreakMinutes: {label: "Short break", unit: "min", control: "slider", min: 1, max: 30, step: 1},
    longBreakMinutes: {label: "Long break", unit: "min", control: "slider", min: 5, max: 60, step: 5},
    showMode: {label: "Show mode tag on bar"},
    notifyOnFinish: {label: "Notify when session finishes"},
    unitBits: {label: "Display in bits/sec (Mbps)"},
    hideWhenIdle: {label: "Hide when idle"},
    showUpload: {label: "Show upload speed on bar"},
    downloadColor: {label: "Download speed color"},
    uploadColor: {label: "Upload speed color"},
    showSize: {label: "Show total size on bar"},
    hideWhenEmpty: {label: "Hide when Recycle Bin is empty"},
    viewMode: {label: "Display style", choices: {bars: "Quota bars", summary: "Summary", compact: "Compact", icon: "Icon only", streak: "Streak", today: "Today", sparkline: "Contribution heatmap", notifications: "Notifications"}},
    heatmapDays: {label: "Days in heatmap", control: "slider", min: 1, max: 112, step: 1},
    barFormat: {label: "Custom bar text", control: "text", placeholder: "e.g. {streak}d · +{today} (leave blank for default)"},
    showCodex: {label: "Show Codex"},
    showClaude: {label: "Show Claude Code"},
    showAntigravity: {label: "Show Antigravity"},
    showResetTime: {label: "Show quota reset countdown"}
}
var repeatableWidgets = ["Divider"]
function widgetType(name) {
    const raw = String(name ?? "")
    const hash = raw.indexOf("#")
    return widgetId(hash >= 0 ? raw.slice(0, hash) : raw)
}
function widgetInstanceIndex(name) {
    const raw = String(name ?? "")
    const hash = raw.indexOf("#")
    if (hash < 0) return 1
    const n = parseInt(raw.slice(hash + 1), 10)
    return Number.isInteger(n) && n >= 2 ? n : 1
}
function isRepeatable(name) {
    return repeatableWidgets.includes(widgetType(name))
}
function nextWidgetKey(bar, baseName) {
    const base = widgetType(baseName)
    if (!isRepeatable(base)) return base
    const used = placed(bar)
    if (!used.includes(base)) return base
    let n = 2
    while (used.includes(base + "#" + n)) ++n
    return base + "#" + n
}
function countWidget(bar, baseName) {
    const base = widgetType(baseName)
    return placed(bar).filter(w => widgetType(w) === base).length
}
function firstWidgetKey(bar, baseName) {
    const base = widgetType(baseName)
    return placed(bar).find(w => widgetType(w) === base) ?? ""
}
function label(name) {
    const base = widgetType(name)
    const text = labels[base] ?? base
    const idx = widgetInstanceIndex(name)
    return idx >= 2 ? text + " " + idx : text
}
// Shared by the bar and its editor. Leave the tray and app icons on their original surfaces.
var extraTones = { ActiveWindow:"purple", Gpu:"orange", Disk:"teal", Volume:"yellow",
    Network:"green", NetworkTraffic:"teal", Weather:"sky", Lyrics:"purple", ClipboardPlus:"pink",
    KomorebiControl:"purple", GlazeWmControl:"teal", MotionWmControl:"teal", MotionWmKeybinds:"yellow", AiUsage:"purple", GitHub:"green" }
function colorfulTone(name) {
    const base = widgetType(name)
    const tone = extraTones[base] ?? meta(base).tone
    return ["face","tray","inset","slab"].includes(tone) ? "" : tone
}
function meta(name) {
    const base = widgetType(name)
    return widgetMeta[base] ?? {icon: "\ueca5", tone: "face", desc: ""}
}
function optionLabel(key) { return optionMeta[key]?.label ?? key.replace(/([a-z])([A-Z])/g, "$1 $2").replace(/^./, c => c.toUpperCase()) }
function formatOptionValue(key, value) {
    const info = optionMeta[key]
    if (key === "framerate" && value === 0) return "Match display"
    if (info?.choices && info.choices[value] !== undefined) return info.choices[value]
    if (info?.unit === "ms" && typeof value === "number") return value >= 1000 ? (Math.round(value / 100) / 10) + " s" : value + " ms"
    if (info?.unit && typeof value === "number") return value + " " + info.unit
    if (typeof value === "boolean") return value ? "On" : "Off"
    return String(value)
}
function sortedOptionValues(key, values) {
    const list = Array.from(values ?? [])
    const info = optionMeta[key]
    if (Array.isArray(info?.order)) {
        return info.order.filter(v => list.includes(v)).concat(list.filter(v => !info.order.includes(v)))
    }
    if (list.length > 1 && list.every(v => typeof v === "number")) {
        return list.slice().sort((a, b) => a - b)
    }
    if (key === "drive") {
        return list.slice().sort()
    }
    return list
}
function optionControlSpec(widgetName, key, values) {
    const info = optionMeta[key] ?? {}
    const ordered = sortedOptionValues(key, values)
    const fallback = values?.[0]
    let control = info.control ?? (ordered.length > 4 ? "combo" : "pills")
    let min = info.min ?? 0
    let max = info.max ?? 100
    let step = info.step ?? 1
    const baseWidget = widgetType(widgetName)
    if (baseWidget === "Taskbar" && key === "iconSize") {
        min = 16; max = 40; step = 1
    }
    if (baseWidget === "Divider" && key === "length") {
        min = 6; max = 48; step = 2
    }
    if (baseWidget === "Battery" && key === "lowThreshold") {
        min = 5; max = 50; step = 5
    }
    return {
        control: control,
        values: ordered,
        fallback: fallback,
        min: min,
        max: max,
        step: step,
        unit: info.unit ?? "",
        placeholder: info.placeholder ?? ""
    }
}
function edgePaddingRows(edge) {
    if (edge === "left") return [
        {key: "padStart", caption: "Top padding · px", max: maxEndPad, kind: "end"},
        {key: "padEnd", caption: "Bottom padding · px", max: maxEndPad, kind: "end"},
        {key: "padOuter", caption: "Left padding (outer) · px", max: maxCrossPad, kind: "cross"},
        {key: "padInner", caption: "Right padding (inner) · px", max: maxCrossPad, kind: "cross"}
    ]
    if (edge === "right") return [
        {key: "padStart", caption: "Top padding · px", max: maxEndPad, kind: "end"},
        {key: "padEnd", caption: "Bottom padding · px", max: maxEndPad, kind: "end"},
        {key: "padInner", caption: "Left padding (inner) · px", max: maxCrossPad, kind: "cross"},
        {key: "padOuter", caption: "Right padding (outer) · px", max: maxCrossPad, kind: "cross"}
    ]
    if (edge === "bottom") return [
        {key: "padInner", caption: "Top padding (inner) · px", max: maxCrossPad, kind: "cross"},
        {key: "padOuter", caption: "Bottom padding (outer) · px", max: maxCrossPad, kind: "cross"},
        {key: "padStart", caption: "Left padding · px", max: maxEndPad, kind: "end"},
        {key: "padEnd", caption: "Right padding · px", max: maxEndPad, kind: "end"}
    ]
    return [
        {key: "padOuter", caption: "Top padding (outer) · px", max: maxCrossPad, kind: "cross"},
        {key: "padInner", caption: "Bottom padding (inner) · px", max: maxCrossPad, kind: "cross"},
        {key: "padStart", caption: "Left padding · px", max: maxEndPad, kind: "end"},
        {key: "padEnd", caption: "Right padding · px", max: maxEndPad, kind: "end"}
    ]
}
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

function safeInsets(state, screenName, primaryName) {
    const insets = { top: 0, bottom: 0, left: 0, right: 0 }
    if (!state) return insets
    const list = surfaces(state)
    for (const b of list) {
        const applies = b.screen === "**"
            || b.screen === screenName
            || (b.screen === "primary" && (!primaryName || screenName === primaryName))
        if (!applies) continue
        const d = depth(b)
        if (d > (insets[b.edge] ?? 0)) insets[b.edge] = d
    }
    return insets
}

function selectedGpus(perf) {
    if (Array.isArray(perf?.gpus) && perf.gpus.length) {
        const clean = perf.gpus.filter((n, i, a) => Number.isInteger(n) && n >= 0 && n <= 3 && a.indexOf(n) === i)
        if (clean.length) return clean
    }
    const idx = Number.isInteger(perf?.gpuIndex) ? perf.gpuIndex : 0
    return [Math.max(0, Math.min(3, idx))]
}

function gpuStyle(perf, idx) {
    const k = String(idx)
    const raw = (perf?.gpuStyles && typeof perf.gpuStyles === "object" && perf.gpuStyles[k]) || {}
    const fallbackColor = idx === 0 ? (perf?.gpuColor ?? "") : (idx === 1 ? (perf?.gpu1Color ?? "") : "")
    return {
        label: typeof raw.label === "string" ? raw.label.trim().slice(0, 12) : "",
        icon: typeof raw.icon === "string" ? raw.icon.slice(0, 4) : "",
        color: typeof raw.color === "string" ? raw.color : fallbackColor,
        mode: meterModes.includes(raw.mode) ? raw.mode : "inherit",
        vramColor: typeof raw.vramColor === "string" ? raw.vramColor : ""
    }
}

function selectedDrives(perf) {
    if (Array.isArray(perf?.drives) && perf.drives.length) {
        const clean = perf.drives
            .map(d => String(d || "").trim().toUpperCase().replace(/:$/, ""))
            .filter((d, i, a) => /^[A-Z]$/.test(d) && a.indexOf(d) === i)
        if (clean.length) return clean
    }
    const single = String(perf?.drive || "C").trim().toUpperCase().replace(/:$/, "")
    return [/^[A-Z]$/.test(single) ? single : "C"]
}

function dashboardPerfSettings(state) {
    const d = state?.dashboardPerf ?? {}
    const drivesList = Array.isArray(d.drives)
        ? d.drives.map(x => String(x || "").trim().toUpperCase().replace(/:$/, "")).filter((x, i, a) => /^[A-Z]$/.test(x) && a.indexOf(x) === i)
        : []
    return {
        cpu: d.cpu !== false,
        memory: d.memory !== false,
        gpu: d.gpu !== false,
        storage: d.storage !== false,
        network: d.network !== false,
        drives: drivesList
    }
}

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
    return { shared: shared, monitors: monitors, shortcutEffects: w.shortcutEffects !== false }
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

var clipboardTabZones = [
    { id: "search", name: "Search Bar", icon: "\ue721" },
    { id: "history", name: "Clipboard History", icon: "\ue77f" },
    { id: "pinned", name: "Pinned Items", icon: "\ue718" },
    { id: "todo", name: "ToDo Input", icon: "\ue73a" },
    { id: "notes", name: "Sticky Notes", icon: "\ue70b" }
]
var clipboardTabZoneIds = clipboardTabZones.map(z => z.id)

function normalizeTabOrder(list) {
    const out = []
    if (Array.isArray(list)) {
        for (const id of list) {
            if (clipboardTabZoneIds.includes(id) && !out.includes(id)) out.push(id)
        }
    }
    for (const id of clipboardTabZoneIds) {
        if (!out.includes(id)) out.push(id)
    }
    return out
}

var lyricsSources = ["lrclib", "cached", "local"]
var lyricsUnderlineModes = ["word", "line"]
var lyricsProviders = [
    { id: "lrclib", name: "LRCLIB", desc: "Open-source (MIT) primary catalog with exact match & normalized search" },
    { id: "netease", name: "NetEase Cloud Music (163)", desc: "Japanese, anime & global synced catalog with timed romanization" },
    { id: "petitlyrics", name: "PetitLyrics (JP)", desc: "Japanese/Asian fallback (WSY XML when available, plain text fallback)" },
    { id: "kugou", name: "Kugou Music", desc: "Asian/Japanese & global synced .lrc fallback with duration tolerance" },
    { id: "local", name: "Local LRC files", desc: "Offline .lrc files from your configured lyrics folder" }
]
var lyricsProviderIds = lyricsProviders.map(p => p.id)
var lyricsEmptyModes = ["compact", "hide", "full"]

function normalizeLyricsProviders(list) {
    const out = []
    if (Array.isArray(list)) {
        for (const id of list)
            if (lyricsProviderIds.includes(id) && !out.includes(id)) out.push(id)
    }
    for (const id of lyricsProviderIds)
        if (!out.includes(id)) out.push(id)
    return out
}

function lyricsSettings(state) {
    const l = state?.lyrics ?? {}
    const disabled = Array.isArray(l.disabledProviders)
        ? l.disabledProviders.filter((id, i, arr) => lyricsProviderIds.includes(id) && arr.indexOf(id) === i)
        : []
    const cacheLimit = l.searchCacheLimit === 0 ? 0
        : Number.isInteger(l.searchCacheLimit) ? Math.max(10, Math.min(1000, l.searchCacheLimit)) : 30
    return {
        source: lyricsSources.includes(l.source) ? l.source : "lrclib",
        folder: typeof l.folder === "string" ? l.folder.trim() : "",
        dashboard: l.dashboard === true,
        underline: l.underline !== false,
        underlineMode: lyricsUnderlineModes.includes(l.underlineMode) ? l.underlineMode : "word",
        allowPlain: l.allowPlain !== false,
        offset: Number.isInteger(l.offset) ? Math.max(-5000, Math.min(5000, l.offset)) : 0,
        fallback: l.fallback !== false,
        providers: normalizeLyricsProviders(l.providers),
        disabledProviders: disabled,
        emptyMode: lyricsEmptyModes.includes(l.emptyMode) ? l.emptyMode : "compact",
        collapsible: l.collapsible !== false,
        mediaApp: typeof l.mediaApp === "string" ? l.mediaApp.trim() : "",
        lyricsApp: typeof l.lyricsApp === "string" ? l.lyricsApp.trim() : "",
        romanization: l.romanization !== false,
        manualOnly: l.manualOnly === true,
        searchCacheLimit: cacheLimit
    }
}

function clipboardSettings(state) {
    const c = state?.clipboard ?? {}
    const backdrop = backdropModeIds.includes(c.backdrop) ? c.backdrop : "blur"
    return {
        maxItems: Number.isInteger(c.maxItems) ? Math.max(10, Math.min(500, c.maxItems)) : 100,
        maxAgeDays: Number.isInteger(c.maxAgeDays) ? Math.max(0, Math.min(365, c.maxAgeDays)) : 0,
        maxTextKb: Number.isInteger(c.maxTextKb) ? Math.max(16, Math.min(4096, c.maxTextKb)) : 256,
        maxImageMb: Number.isInteger(c.maxImageMb) ? Math.max(1, Math.min(50, c.maxImageMb)) : 10,
        autoCapture: c.autoCapture !== false,
        backdrop: backdrop,
        scrimOpacity: Number.isInteger(c.scrimOpacity) ? Math.max(0, Math.min(95, c.scrimOpacity)) : 56,
        panelOpacity: Number.isInteger(c.panelOpacity) ? Math.max(50, Math.min(100, c.panelOpacity)) : 92,
        coverBars: c.coverBars !== false,
        maxWidth: Number.isInteger(c.maxWidth) ? Math.max(0, Math.min(3840, c.maxWidth)) : 0,
        maxHeight: Number.isInteger(c.maxHeight) ? Math.max(0, Math.min(2160, c.maxHeight)) : 0,
        clickOutsideToClose: c.clickOutsideToClose !== false,
        pasteOnSelect: c.pasteOnSelect !== false,
        pasteDelayMs: Number.isInteger(c.pasteDelayMs) ? Math.max(0, Math.min(1000, c.pasteDelayMs)) : 50,
        initialFocus: clipboardTabZoneIds.includes(c.initialFocus) ? c.initialFocus : "history",
        tabOrder: normalizeTabOrder(c.tabOrder)
    }
}

function osdSettings(state) {
    const o = state?.osd ?? {}
    return {
        enabled: o.enabled !== false,
        screen: typeof o.screen === "string" && o.screen.trim() !== "" ? o.screen : "cursor",
        position: osdPositionIds.includes(o.position) ? o.position : "bottom-center",
        style: osdStyleIds.includes(o.style) ? o.style : "pill",
        duration: Number.isInteger(o.duration) ? Math.max(600, Math.min(8000, o.duration)) : 1800,
        offset: Number.isInteger(o.offset) ? Math.max(8, Math.min(180, o.offset)) : 48,
        showPercent: o.showPercent !== false,
        showBar: o.showBar !== false,
        sound: !!o.sound,
        soundStyle: osdSoundStyleIds.includes(o.soundStyle) ? o.soundStyle : "pop",
        soundVolume: o.soundVolume !== false,
        soundBrightness: o.soundBrightness !== false,
        soundMedia: o.soundMedia === true,
        soundDnd: o.soundDnd !== false,
        soundLocks: o.soundLocks !== false,
        volume: o.volume !== false,
        brightness: o.brightness !== false,
        media: o.media !== false,
        dnd: o.dnd !== false,
        capslock: o.capslock !== false,
        numlock: o.numlock !== false,
        scrolllock: o.scrolllock !== false,
        insertKey: o.insertKey !== false,
        hideWindowsOsd: o.hideWindowsOsd !== false
    }
}

function notificationSettings(state) {
    const n = state?.notifications ?? {}
    const backdrop = backdropModeIds.includes(n.backdrop) ? n.backdrop : "none"
    return {
        enabled: n.enabled !== false,
        screen: typeof n.screen === "string" && n.screen.trim() !== "" ? n.screen : "primary",
        position: notificationPositionIds.includes(n.position) ? n.position : "top-right",
        maxVisible: Number.isInteger(n.maxVisible) ? Math.max(1, Math.min(8, n.maxVisible)) : 4,
        width: Number.isInteger(n.width) ? Math.max(260, Math.min(480, n.width)) : 356,
        timeout: Number.isInteger(n.timeout) ? Math.max(0, Math.min(30000, n.timeout)) : 5000,
        offset: Number.isInteger(n.offset) ? Math.max(8, Math.min(120, n.offset)) : 20,
        spacing: Number.isInteger(n.spacing) ? Math.max(4, Math.min(28, n.spacing)) : 10,
        connectedStack: n.connectedStack !== false,
        backdrop: backdrop,
        opacity: Number.isInteger(n.opacity) ? Math.max(50, Math.min(100, n.opacity)) : 94,
        respectDnd: n.respectDnd !== false,
        pauseOnHover: n.pauseOnHover !== false,
        showProgress: n.showProgress !== false,
        connectToFrame: n.connectToFrame !== false,
        hideOnFullscreen: n.hideOnFullscreen !== false,
        hideWindowsToasts: n.hideWindowsToasts !== false,
        clickAction: (n.clickAction === "dismiss" || n.clickAction === "openCenter" || n.clickAction === "openApp") ? n.clickAction : "openApp",
        sound: notificationSoundIds.includes(n.sound) ? n.sound : "none"
    }
}

// ==================== BAR RIGHT-CLICK MENU MODEL ====================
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

// ==================== QUICK CONTROL SETTINGS MODEL ====================
var quickControlActions = [
    { id: "dnd", title: "DND", glyph: "\ue708", desc: "Toggle Windows Do Not Disturb" },
    { id: "wifi", title: "Wi-Fi", glyph: "\ue701", desc: "Toggle Wi-Fi radio" },
    { id: "bt", title: "Bluetooth", glyph: "\ue702", desc: "Toggle Bluetooth radio" },
    { id: "power", title: "Power", glyph: "\ue945", desc: "Cycle Windows power plans" },
    { id: "theme", title: "Theme", glyph: "\ue790", desc: "Switch between Paper (Light) and Night (Dark)" },
    { id: "snip", title: "Snip", glyph: "\ue722", desc: "Capture screen with Snipping Tool" },
    { id: "taskmgr", title: "Task Mgr", glyph: "\ue9d9", desc: "Open Windows Task Manager" },
    { id: "settings", title: "Settings", glyph: "\ue713", desc: "Open Yasbrutalist Shell Settings" },
    { id: "soundSettings", title: "Sound", glyph: "\ue767", desc: "Open Windows Sound Settings" },
    { id: "lock", title: "Lock PC", glyph: "\ue72e", desc: "Lock your Windows session" },
    { id: "clipboardPlus", title: "Clip+", glyph: "\uf0e3", desc: "Open Clipboard+ workspace" },
    { id: "wallpapers", title: "Walls", glyph: "\ue91b", desc: "Open Wallpaper Chooser" }
]
var quickControlActionIds = quickControlActions.map(a => a.id)
var quickControlDefaultActions = ["dnd", "wifi", "bt", "power", "theme", "snip", "taskmgr", "settings"]

function quickControlSettings(state) {
    const qc = state?.quickControl ?? {}
    const rawW = Number(qc.width)
    const rawH = Number(qc.mixerMaxHeight)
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
            if (typeof s.image === "string" && s.image.trim()) clean.image = photoPath(s.image)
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
                image: custom.image ? photoUrl(custom.image) : "",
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
                image: (custom && custom.image) ? photoUrl(custom.image) : "",
                rawImage: (custom && custom.image) ? custom.image : "",
                desc: base.desc
            })
        }
    }
    return out
}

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

// ==================== WINDHAWK WINDOWS 11 TASKBAR STYLER ====================
var windhawkPresets = [
    { id: "floating", name: "Brutalist Floating Dock", desc: "Centered auto-width island with ink outline, optional hard slab shadow & bold active tiles" },
    { id: "pill", name: "Brutalist Pill Dock", desc: "Rounded capsule dock centered above the bottom edge with vivid accent indicators" },
    { id: "strip", name: "Brutalist Full Strip", desc: "Full-width bottom bar matching Yasbrutalist Connected & Frame bars with a crisp top ink edge" },
    { id: "acrylic", name: "Brutalist Acrylic Glass", desc: "Frosted Win11 Acrylic floating dock tinted to your theme with hard neo-brutalist outlines" }
]
var windhawkPresetIds = windhawkPresets.map(p => p.id)

function windhawkSettings(state) {
    const d = state?.dock ?? {}
    const w = d.windhawk ?? {}
    const preset = windhawkPresetIds.includes(w.preset) ? w.preset : "floating"
    const defRadius = preset === "pill" ? 20 : preset === "strip" ? 0 : 12
    const defMargin = preset === "strip" ? 0 : 6
    const showTray = w.showTray !== undefined ? !!w.showTray : (w.hideTray !== undefined ? !w.hideTray : false)
    const showWidgets = w.showWidgets !== undefined ? !!w.showWidgets : (w.hideExtras !== undefined ? !w.hideExtras : false)
    const showSearch = w.showSearch !== undefined ? !!w.showSearch : (w.hideExtras !== undefined ? !w.hideExtras : false)
    return {
        taskbarMode: d.taskbarMode === "windhawk" ? "windhawk" : "dock",
        preset: preset,
        colorMode: ["active", "paper", "night"].includes(w.colorMode) ? w.colorMode : "active",
        radius: Number.isInteger(w.radius) ? Math.max(0, Math.min(24, w.radius)) : defRadius,
        borderWidth: Number.isInteger(w.borderWidth) ? Math.max(1, Math.min(4, w.borderWidth)) : 2,
        hardShadow: w.hardShadow !== false,
        height: Number.isInteger(w.height) ? Math.max(40, Math.min(60, w.height)) : 48,
        bottomMargin: Number.isInteger(w.bottomMargin) ? Math.max(0, Math.min(20, w.bottomMargin)) : defMargin,
        showTray: showTray,
        showWidgets: showWidgets,
        showSearch: showSearch
    }
}

function toXamlHex(col, fallback) {
    const s = String(col ?? "").trim()
    if (/^#[0-9a-fA-F]{8}$/.test(s)) return s.toUpperCase()
    if (/^#[0-9a-fA-F]{6}$/.test(s)) return "#FF" + s.slice(1).toUpperCase()
    return fallback || "#FFF7F4EE"
}

function buildWindhawkConfig(opts, activePalette) {
    const cfg = opts || {}
    const preset = windhawkPresetIds.includes(cfg.preset) ? cfg.preset : "floating"
    const colorMode = ["active", "paper", "night"].includes(cfg.colorMode) ? cfg.colorMode : "active"
    const paperPal = { paper: "#F7F4EE", face: "#FFFFFF", ink: "#141210", accent: "#6F88FF", yellow: "#FFD23F" }
    const nightPal = { paper: "#18171C", face: "#23212A", ink: "#0B0A0D", accent: "#8DA4FF", yellow: "#F6C945" }
    const pal = colorMode === "paper" ? paperPal : colorMode === "night" ? nightPal : (activePalette || paperPal)

    const bgHex = toXamlHex(pal.paper, "#FFF7F4EE")
    const faceHex = toXamlHex(pal.face, "#FFFFFFFF")
    const inkHex = toXamlHex(pal.ink, "#FF141210")
    const accentHex = toXamlHex(pal.accent, "#FF6F88FF")
    const yellowHex = toXamlHex(pal.yellow, "#FFFFD23F")

    const isStrip = preset === "strip"
    const isAcrylic = preset === "acrylic"
    const radius = Number.isInteger(cfg.radius) ? Math.max(0, Math.min(24, cfg.radius)) : (preset === "pill" ? 20 : isStrip ? 0 : 12)
    const btnRadius = Math.max(0, Math.min(14, radius > 4 ? radius - 4 : radius))
    const bw = Number.isInteger(cfg.borderWidth) ? Math.max(1, Math.min(4, cfg.borderWidth)) : 2
    const hardShadow = cfg.hardShadow !== false
    const height = Number.isInteger(cfg.height) ? Math.max(40, Math.min(60, cfg.height)) : 48
    const bottomMargin = isStrip ? 0 : (Number.isInteger(cfg.bottomMargin) ? Math.max(0, Math.min(20, cfg.bottomMargin)) : 6)
    const showTray = cfg.showTray !== undefined ? !!cfg.showTray : (cfg.hideTray !== undefined ? !cfg.hideTray : false)
    const showWidgets = cfg.showWidgets !== undefined ? !!cfg.showWidgets : (cfg.hideExtras !== undefined ? !cfg.hideExtras : false)
    const showSearch = cfg.showSearch !== undefined ? !!cfg.showSearch : (cfg.hideExtras !== undefined ? !cfg.hideExtras : false)

    const frameBorder = isStrip
        ? ("0," + bw + ",0,0")
        : (hardShadow ? (bw + "," + bw + "," + (bw + 3) + "," + (bw + 3)) : String(bw))

    const dockBrush = isAcrylic
        ? ("<AcrylicBrush TintColor=\"" + bgHex + "\" TintOpacity=\"0.78\" FallbackColor=\"" + bgHex + "\" />")
        : ("<SolidColorBrush Color=\"" + bgHex + "\" />")

    // Windhawk's LoadStyleConstants lets user styleConstants override DockLike's DockBackground / DockTopGap / DockBottomGap
    // directly while preserving DockLike's exact Win11 22H2-26H2 centering & TrayInFrame layout math!
    const constants = isStrip ? [
        "BrutBg=" + bgHex,
        "BrutFace=" + faceHex,
        "BrutInk=" + inkHex,
        "BrutAccent=" + accentHex,
        "BrutYellow=" + yellowHex
    ] : [
        "DockBackground=" + dockBrush,
        "DockTopGap=2",
        "DockBottomGap=" + bottomMargin,
        "BrutBg=" + bgHex,
        "BrutFace=" + faceHex,
        "BrutInk=" + inkHex,
        "BrutAccent=" + accentHex,
        "BrutYellow=" + yellowHex
    ]

    const rules = []
    if (!isStrip) {
        // NEVER override TaskbarFrame/Grid#RootGrid/TaskbarFrameRepeater margins or backgrounds on DockLike;
        // DockLike paints the centered dock pill on Taskbar.TaskbarBackground > Grid using exact $DockOffset math.
        if (height !== 48) {
            rules.push({
                target: "Taskbar.TaskbarFrame",
                styles: ["Height=" + height]
            })
        }
        rules.push({
            target: "Taskbar.TaskbarFrame > Grid#RootGrid > Taskbar.TaskbarBackground > Grid",
            styles: [
                "Background:=$DockBackground",
                "BorderBrush:=<SolidColorBrush Color=\"$BrutInk\" />",
                "BorderThickness=" + frameBorder,
                "CornerRadius=" + radius
            ]
        })
    } else {
        if (height !== 48) {
            rules.push({
                target: "Taskbar.TaskbarFrame",
                styles: ["Height=" + height]
            })
        }
        rules.push({
            target: "Taskbar.TaskbarFrame > Grid#RootGrid > Taskbar.TaskbarBackground > Grid",
            styles: [
                "BorderBrush:=<SolidColorBrush Color=\"$BrutInk\" />",
                "BorderThickness=" + frameBorder
            ]
        })
        rules.push({
            target: "Taskbar.TaskbarFrame > Grid#RootGrid > Taskbar.TaskbarBackground > Grid > Rectangle#BackgroundFill",
            styles: ["Fill:=<SolidColorBrush Color=\"$BrutBg\" />"]
        })
        rules.push({
            target: "Rectangle#BackgroundStroke",
            styles: ["Visibility=Collapsed"]
        })
    }

    // Start button (dual selector matches both Win11 22H2/23H2 and Win11 24H2/25H2/26H2 XAML trees)
    rules.push({
        target: "Taskbar.ExperienceToggleButton#LaunchListButton[AutomationProperties.AutomationId=StartButton] > Taskbar.TaskListButtonPanel#ExperienceToggleButtonRootPanel > Grid > Border#BackgroundElement, Taskbar.ExperienceToggleButton#LaunchListButton[AutomationProperties.AutomationId=StartButton] > Taskbar.TaskListButtonPanel#ExperienceToggleButtonRootPanel > Border#BackgroundElement",
        styles: [
            "CornerRadius=" + btnRadius,
            "Background:=<SolidColorBrush Color=\"$BrutYellow\" />",
            "BorderBrush:=<SolidColorBrush Color=\"$BrutInk\" />",
            "BorderThickness=" + bw
        ]
    })

    // Taskbar app buttons (dual selector + real Win11 @CommonStates state names)
    rules.push({
        target: "Taskbar.TaskListButtonPanel@CommonStates > Grid > Border#BackgroundElement, Taskbar.TaskListButtonPanel@CommonStates > Border#BackgroundElement",
        styles: [
            "CornerRadius=" + btnRadius,
            "BorderBrush:=<SolidColorBrush Color=\"$BrutInk\" />",
            "BorderThickness@ActiveNormal=" + bw,
            "BorderThickness@ActivePointerOver=" + bw,
            "BorderThickness@InactivePointerOver=" + bw,
            "BorderThickness@ActivePressed=" + bw,
            "BorderThickness@InactivePressed=" + bw,
            "BorderThickness@InactiveNormal=0",
            "Background@ActiveNormal:=<SolidColorBrush Color=\"$BrutFace\" />",
            "Background@ActivePointerOver:=<SolidColorBrush Color=\"$BrutYellow\" />",
            "Background@InactivePointerOver:=<SolidColorBrush Color=\"$BrutYellow\" />",
            "Background@ActivePressed:=<SolidColorBrush Color=\"$BrutYellow\" />",
            "Background@InactivePressed:=<SolidColorBrush Color=\"$BrutYellow\" />",
            "Background@InactiveNormal=Transparent"
        ]
    })

    // Bold accent running indicator pill
    rules.push({
        target: "Rectangle#RunningIndicator",
        styles: [
            "Fill:=<SolidColorBrush Color=\"$BrutAccent\" />",
            "Height=4",
            "RadiusX=2",
            "RadiusY=2"
        ]
    })

    // Right System Tray, Clock & Quick Settings island
    if (showTray) {
        rules.push({
            target: "StackPanel#SystemTrayFrameGrid, Grid#SystemTrayFrameGrid",
            styles: [
                isStrip ? "Background:=<SolidColorBrush Color=\"$BrutFace\" />" : "Background:=$DockBackground",
                "BorderBrush:=<SolidColorBrush Color=\"$BrutInk\" />",
                "BorderThickness=" + frameBorder,
                "CornerRadius=" + (isStrip ? btnRadius : radius),
                isStrip ? "Margin=4,3,8,3" : ("Margin=0,2,8," + bottomMargin),
                "Padding=8,0,8,0",
                "BackgroundSizing=OuterBorderEdge"
            ]
        })
    } else {
        rules.push({
            target: "Taskbar.TaskbarExtensionElement > ContentPresenter > SystemTray.SystemTrayFrame",
            styles: ["Visibility=Collapsed", "Width=0"]
        })
        rules.push({
            target: "StackPanel#SystemTrayFrameGrid, Grid#SystemTrayFrameGrid",
            styles: ["Visibility=Collapsed"]
        })
    }

    // Left Windows Widgets button
    if (showWidgets) {
        rules.push({
            target: "Taskbar.AugmentedEntryPointButton#AugmentedEntryPointButton > Taskbar.TaskListButtonPanel#ExperienceToggleButtonRootPanel",
            styles: [
                isStrip ? "Background:=<SolidColorBrush Color=\"$BrutFace\" />" : "Background:=$DockBackground",
                "BorderBrush:=<SolidColorBrush Color=\"$BrutInk\" />",
                "BorderThickness=" + frameBorder,
                "CornerRadius=" + (isStrip ? btnRadius : radius),
                "Padding=6,0,6,0"
            ]
        })
    } else {
        rules.push({
            target: "Taskbar.AugmentedEntryPointButton#AugmentedEntryPointButton",
            styles: ["Visibility=Collapsed", "Width=0"]
        })
    }

    // Windows Search button
    if (showSearch) {
        rules.push({
            target: "SearchUx.SearchUI.SearchButtonRootGrid#SearchBoxButtonRootPanel@CommonStates > Grid > Border#BackgroundElement, SearchUx.SearchUI.SearchButtonRootGrid#SearchBoxButtonRootPanel@CommonStates > Border#BackgroundElement",
            styles: [
                "CornerRadius=" + btnRadius,
                "Background:=<SolidColorBrush Color=\"$BrutFace\" />",
                "BorderBrush:=<SolidColorBrush Color=\"$BrutInk\" />",
                "BorderThickness=" + bw
            ]
        })
    } else {
        rules.push({
            target: "Taskbar.SearchBoxButton",
            styles: ["Visibility=Collapsed"]
        })
    }

    const out = { theme: isStrip ? "" : "DockLike" }
    for (let i = 0; i < constants.length; ++i) {
        out["styleConstants[" + i + "]"] = constants[i]
    }
    for (let i = 0; i < rules.length; ++i) {
        out["controlStyles[" + i + "].target"] = rules[i].target
        for (let j = 0; j < rules[i].styles.length; ++j) {
            out["controlStyles[" + i + "].styles[" + j + "]"] = rules[i].styles[j]
        }
    }
    return out
}

function buildWindhawkJson(opts, activePalette) {
    return JSON.stringify(buildWindhawkConfig(opts, activePalette), null, 2)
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

function popupStyle(state) {
    return popupStyleIds.includes(state?.popupStyle) ? state.popupStyle : "floating"
}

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

var desktopWeatherStyles = [
    { id: "classic", name: "Classic", desc: "Icon, temp, condition & high/low" },
    { id: "graph", name: "Hourly Graph", desc: "Live temperature curve across upcoming hours" },
    { id: "forecast", name: "5-Day Outlook", desc: "Current weather + multi-day highs & lows" },
    { id: "minimal", name: "Minimal", desc: "Oversized temperature & icon badge" }
]
var desktopWeatherStyleIds = desktopWeatherStyles.map(s => s.id)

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
function widgetId(name) { return name === "SpeakerWave" ? "Visualizer" : name }
function upgrade(state) {
    for (const bar of state.bars) {
        for (const slot of slots) bar[slot] = bar[slot].map(widgetId)
        for (const map of [bar.paint, bar.settings]) {
            if (!map?.SpeakerWave) continue
            map.Visualizer = map.SpeakerWave
            delete map.SpeakerWave
        }
    }
    return state
}

// Group members stay in native slots so each keeps its own settings and pointer actions.
function groupOf(bar, name) {
    return bar?.groups?.find(g => g.includes(name))
}
function detach(bar, name) {
    if (!bar.groups) return
    bar.groups = bar.groups.map(g => g.filter(n => n !== name)).filter(g => g.length > 1)
    if (!bar.groups.length) delete bar.groups
}
function combine(bar, first, next) {
    const slot = slots.find(s => bar[s].includes(first))
    if (!slot || first === next || !options[widgetType(next)]) return
    detach(bar, next)
    for (const s of slots) bar[s] = bar[s].filter(n => n !== next)
    const group = groupOf(bar, first) ?? [first]
    if (group.length === 1) bar.groups = (bar.groups ?? []).concat([group])
    bar[slot].splice(bar[slot].indexOf(group[group.length - 1]) + 1, 0, next)
    group.push(next)
}
function newBar(id, edge) {
    return {id: id, edge: edge, screen: "**", style: "island", thickness: 48, gap: 6,
        reserve: true, left: ["PowerMenu"], center: ["BrutClock"], right: ["Volume"], settings: {}}
}

var dashboardChoices = [
    {id:"overview", tab:0, icon:"\ue8a9", label:"Overview"},
    {id:"media", tab:1, icon:"\ue8d6", label:"Media"},
    {id:"perf", tab:2, icon:"\ue9d9", label:"Performance"},
    {id:"weather", tab:3, icon:"\ue753", label:"Weather"},
    {id:"wellbeing", tab:5, icon:"\ue916", label:"Screen time"},
    {id:"network", tab:6, icon:"\ueda3", label:"Network"},
    {id:"files", tab:7, icon:"\ue8b7", label:"Files"},
    {id:"aiUsage", tab:8, icon:"\ue99a", label:"AI"},
    {id:"github", tab:9, icon:"github", label:"GitHub"}
]
var defaultDashboardTabIds = ["overview", "media", "perf", "weather", "wellbeing", "network", "files", "aiUsage"]
function aiUsageSettings(state) {
    const cfg = state?.aiUsage ?? {}
    const rawMin = Number(cfg.refreshMinutes)
    return {
        enabled: cfg.enabled !== false,
        codex: cfg.codex !== false,
        claude: cfg.claude !== false,
        antigravity: cfg.antigravity !== false,
        refreshMinutes: Number.isFinite(rawMin) ? Math.max(1, Math.min(60, Math.round(rawMin))) : 5
    }
}
// Keep "sparkline" as the stored key for existing GitHub bar widgets.
var githubPresets = ["auto", "github", "custom"]
var githubGreens = ["#ebedf0", "#9be9a8", "#40c463", "#30a14e", "#216e39"]
var githubNightGreens = ["#161b22", "#0e4429", "#006d32", "#26a641", "#39d353"]
function githubHeatmapDays(value) {
    return Number.isFinite(value) ? Math.max(1, Math.min(112, Math.round(value))) : 14
}
function githubSettings(state) {
    const cfg = state?.github ?? {}
    const rawMin = Number(cfg.refreshMinutes)
    return {
        username: typeof cfg.username === "string" ? cfg.username.trim().replace(/^@+/, "") : "",
        refreshMinutes: Number.isFinite(rawMin) ? Math.max(5, Math.min(180, Math.round(rawMin))) : 15,
        useGhCli: cfg.useGhCli !== false,
        heatmapPalette: githubPresets.includes(cfg.heatmapPalette) ? cfg.heatmapPalette : "auto",
        heatmapColors: githubGreens.map((fallback, i) => {
            const c = cfg.heatmapColors?.[i]
            return typeof c === "string" && /^#[0-9a-f]{6}$/i.test(c) ? c : fallback
        })
    }
}
var themeSyncAppIds = ["windowsTerminal", "vencord", "equicord", "vesktop", "betterDiscord", "vscode", "cursor", "spicetify", "wezterm", "alacritty", "obsidian", "universal"]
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
        autoSync: !!cfg.autoSync,
        targets: targets,
        setTerminalDefault: cfg.setTerminalDefault !== false,
        obsidianVault: paths.obsidian || "",
        paths: paths
    }
}
function dashboardTabs(state) {
    const ids = state?.dashboardTabs
    const fallback = defaultDashboardTabIds.map(id => dashboardChoices.find(t => t.id === id)).filter(Boolean)
    if (!Array.isArray(ids)) return fallback
    const tabs = ids.map(id => dashboardChoices.find(t => t.id === id)).filter(Boolean)
    return tabs.length ? tabs : fallback
}
function screenTimeSettings(state) {
    const cfg = state?.screenTime ?? {}
    const days = cfg.days === 0 ? 0 : (Number.isInteger(cfg.days) ? Math.max(1, Math.min(730, cfg.days)) : 30)
    return {enabled:cfg.enabled !== false, trackApps:cfg.trackApps !== false, reminderDialog:!!cfg.reminderDialog, idle:cfg.idle ?? 5, goal:cfg.goal ?? 8, days}
}
function networkSettings(state) {
    const cfg = state?.networkHistory ?? {}
    const mode = ["widget","always","off"].includes(cfg.mode) ? cfg.mode : "always"
    const installed = (state?.bars ?? []).some(b => placed(b).some(name => widgetId(name) === "NetworkTraffic"))
    return {mode, enabled: mode === "always" || (mode === "widget" && installed),
        days: cfg.days === 0 ? 0 : (Number.isInteger(cfg.days) ? Math.max(1,Math.min(730,cfg.days)) : 30),
        kib: cfg.kib === 0 ? 0 : (Number.isInteger(cfg.kib) ? Math.max(4,Math.min(4096,cfg.kib)) : 256)}
}
var fileShelfPresets = [
    {id:"downloads", name:"Downloads", path:"", icon:"\ue896", tone:"sky", desc:"Your Windows Downloads folder"},
    {id:"screenshots", name:"Screenshots", path:"%USERPROFILE%\\Pictures\\Screenshots", icon:"\ue722", tone:"pink", desc:"Windows Screenshots folder"},
    {id:"pictures", name:"Pictures", path:"%USERPROFILE%\\Pictures", icon:"\ue91b", tone:"teal", desc:"Saved pictures and subfolders"},
    {id:"documents", name:"Documents", path:"%USERPROFILE%\\Documents", icon:"\ue8a5", tone:"yellow", desc:"Documents and project folders"},
    {id:"desktop", name:"Desktop", path:"%USERPROFILE%\\Desktop", icon:"\ue7f4", tone:"purple", desc:"Files placed on your desktop"},
    {id:"videos", name:"Videos", path:"%USERPROFILE%\\Videos", icon:"\ue714", tone:"coral", desc:"Screen recordings and video clips"}
]
function shelfOptions(cfg) {
    return {
        maxPerSubfolder: Number.isInteger(cfg.maxPerSubfolder) ? Math.max(0, Math.min(1000, cfg.maxPerSubfolder)) : 0,
        maxPerCategory: cfg.maxPerCategory === 0 ? 0 : Number.isInteger(cfg.maxPerCategory) ? Math.max(10, Math.min(1000, cfg.maxPerCategory)) : 60,
        maxDepth: cfg.maxDepth === 0 ? 0 : Number.isInteger(cfg.maxDepth) ? Math.max(1, Math.min(15, cfg.maxDepth)) : 3,
        showHidden: !!cfg.showHidden,
        defaultView: cfg.defaultView === "grouped" ? "grouped" : "recent"
    }
}

function fileShelfSettings(state) {
    const cfg = state?.fileShelf ?? {}
    const rawCats = Array.isArray(cfg.categories) && cfg.categories.length ? cfg.categories : [fileShelfPresets[0]]
    const seen = new Set()
    const categories = []
    for (let i = 0; i < rawCats.length && categories.length < 12; ++i) {
        const c = rawCats[i]
        if (!c || typeof c !== "object") continue
        const id = String(c.id || ("cat-" + (i + 1))).trim()
        if (!id || seen.has(id)) continue
        seen.add(id)
        const preset = fileShelfPresets.find(p => p.id === id)
        categories.push({
            id,
            name: String(c.name || preset?.name || "Folder").trim().slice(0, 32) || "Folder",
            path: String(c.path ?? preset?.path ?? "").trim(),
            icon: String(c.icon || preset?.icon || "\ue8b7").trim() || "\ue8b7",
            options: c.options ? shelfOptions(c.options) : undefined,
            tone: colors.includes(c.tone) ? c.tone : (preset?.tone || "sky")
        })
    }
    if (!categories.length) categories.push(Object.assign({}, fileShelfPresets[0]))
    return Object.assign({categories}, shelfOptions(cfg))
}

function defaults() {
    const bar = newBar("yasb-bar", "top")
    bar.left = ["PowerMenu", "WindowsDesktops", "Media"]
    bar.center = ["BrutClock", "Weather"]
    bar.right = ["Performance", "ScreenTime", "NetworkTraffic", "FileShelf", "Volume", "ControlCenter"]
    return {bars: [bar], desktop: [], dock: {enabled: false, edge: "bottom", screen: "**",
        thickness: 56, autoHide: "never", settings: {Taskbar: {iconSize: 24, onlyThisScreen: true}}}}
}

function copy(value) { return JSON.parse(JSON.stringify(value)) }

function placed(bar) { return bar.left.concat(bar.center, bar.right) }

// Display names can change without breaking YASB IDs or per-widget settings.
function title(bar) { return bar.title?.trim() || bar.id }

function resolvedColor(palette, name, fallback) {
    if (/^#[0-9a-f]{6}$/i.test(name)) return name
    if (name === "frame") return palette.frame ?? palette.paper
    if (colors.includes(name)) return palette[name]
    if (fallback === "frame") return palette.frame ?? palette.paper
    return palette[fallback]
}

var quickTiles = ["Wi-Fi", "Bluetooth", "Microphone", "Do not disturb", "Palette", "Screenshot", "Network", "Display"]
function tileOrder(state) { return state.quickTiles ?? quickTiles.slice(0, 6) }

var tileSizes = ["Compact", "Standard", "Wide"]
function tileSize(state, name) { return state?.tileSizes?.[name] ?? "Standard" }
function tileSpan(state, name) { return [1, 2, 4][tileSizes.indexOf(tileSize(state, name))] ?? 2 }
var speeds = ["Normal", "Fast", "Slow", "Off"]
function speed(value) { return ({ Off: 0, Fast: 0.65, Normal: 1, Slow: 1.65 })[value] ?? 1 }

function desktopFormat(tile) {
    return tile.kind === "Date" ? tile.dateFormat || dateFormats[0] : tile.format || options.BrutClock.format[0]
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
// Canvas boxes use thousandths of the photo area, independent of widget DPI and scale.
var maxGalleryFrames = 36
// Rotate through one shuffled deck for single photos and canvas slots.
// A collage reshuffles all slots, repairing fixed points to avoid static pictures.
function shuffledPhotos(photos, previous) {
    const out = photos.slice()
    for (let i = out.length - 1; i > 0; --i) {
        const j = Math.floor(Math.random() * (i + 1))
        const p = out[i]; out[i] = out[j]; out[j] = p
    }
    if (previous && out.length > 1) {
        for (let i = 0; i < out.length; ++i) {
            if (out[i] !== previous[i]) continue
            const j = (i + 1) % out.length
            const p = out[i]; out[i] = out[j]; out[j] = p
        }
    }
    return out
}
var photoIntervalSteps = [0, 5, 10, 15, 30, 45, 60, 120, 300, 600, 900, 1800, 3600, 7200, 14400, 21600, 43200, 86400]
function formatPhotoInterval(seconds) {
    const s = Math.max(0, Math.round(Number(seconds) || 0))
    if (!s) return "Off"
    if (s < 60) return s + "s"
    if (s < 3600) {
        const m = Math.floor(s / 60), rem = s % 60
        return rem ? (m + "m " + rem + "s") : (m + "m")
    }
    const h = Math.floor(s / 3600), remM = Math.floor((s % 3600) / 60)
    return remM ? (h + "h " + remM + "m") : (h + "h")
}
function photoIntervalIndex(seconds) {
    const s = Math.max(0, Math.round(Number(seconds) || 0))
    let best = 0, dist = Math.abs(photoIntervalSteps[0] - s)
    for (let i = 1; i < photoIntervalSteps.length; ++i) {
        const d = Math.abs(photoIntervalSteps[i] - s)
        if (d < dist) { dist = d; best = i }
    }
    return best
}
function photoMinSteps(maxSeconds) {
    const max = Math.max(2, Math.round(Number(maxSeconds) || 0))
    if (max <= 60) return Array.from({length: max - 1}, (_, i) => i + 1)
    const base = [1, 2, 5, 10, 15, 30, 45, 60, 120, 180, 300, 600, 900, 1200, 1800, 2700, 3600, 5400, 7200, 10800, 14400, 21600, 28800, 43200, 64800]
    return base.filter(v => v < max)
}
function photoDelay(spec) {
    const max = spec.interval ?? 0
    if (!max) return 0
    const min = spec.randomInterval ? Math.min(max, spec.minInterval ?? 2) : max
    return Math.round(1000 * (min + Math.random() * (max - min)))
}

function galleryFrames(spec) {
    return spec?.frames?.length ? spec.frames : [
        {x:0, y:0, w:590, h:1000, photo:0},
        {x:610, y:0, w:390, h:485, photo:1},
        {x:610, y:515, w:390, h:485, photo:2}
    ]
}
function galleryFrame(x, y, w, h, photo, rotation) {
    w = Math.max(40, Math.min(1000, Math.round(w)))
    h = Math.max(40, Math.min(1000, Math.round(h)))
    const box = {x:Math.max(0, Math.min(1000-w, Math.round(x))),
            y:Math.max(0, Math.min(1000-h, Math.round(y))), w, h, photo}
    if (rotation) box.rotation = rotation
    return box
}
// Rotate around the photo center. Cover uses the inverse-rotated viewport's
// bounding box, while Contain fits the entire rotated source inside the slot.
function rotatedPhoto(w, h, aspect, degrees, fit) {
    const r = degrees * Math.PI / 180
    const c = Math.abs(Math.cos(r)), s = Math.abs(Math.sin(r))
    if (fit) {
        const height = Math.min(w / (c * aspect + s), h / (s * aspect + c))
        return {width: aspect * height, height}
    }
    return {width: c*w+s*h, height:s*w+c*h}
}
function tileBaseWidth(kind, spec) {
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
    if (kind === "Dashboard") return 496
    if (kind === "GitHub") return spec?.githubStyle === "compact" ? 140 : 196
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
        else current[key] = copy(spec[key])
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

function addBar(state) {
    let n = 1
    while (state.bars.some(b => b.id === "bar-" + n)) ++n
    state.bars.push(newBar("bar-" + n, edges.find(e => !state.bars.some(b => b.edge === e)
        && !(state.dock.enabled && state.dock.edge === e)) || "top"))
}

function move(bar, source, index, target, position) {
    const name = bar[source][index]
    const current = groupOf(bar, name)
    if (source === target && current?.includes(bar[target][position])) {
        const start = bar[source].indexOf(current[0])
        current.splice(index - start, 1)
        current.splice(position - start, 0, name)
        bar[source].splice(start, current.length, ...current)
        return
    }
    bar[source].splice(index, 1)
    detach(bar, name)
    const neighbor = groupOf(bar, bar[target][position])
    if (neighbor && neighbor.includes(bar[target][position - 1]))
        position = position < index ? bar[target].indexOf(neighbor[0])
            : bar[target].indexOf(neighbor[neighbor.length - 1]) + 1
    bar[target].splice(position, 0, name)
}

function newTile(kind) {
    if (kind === "Dashboard") return {kind, screen:"primary", x:80, y:100, size:85, fill:"paper",
        startTab:"overview", compactTabs:true}
    if (kind === "GitHub") return {kind, screen:"primary", x:80, y:100, size:100, fill:"paper", foreground:"text",
        githubStyle:"heatmap"}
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
            imagePath: "", images: [], folder: "", fit: "cover", showCounter: true, interval: 0, random: false, transition: "fade", frameless: false, caption: ""}
    }
    if (kind === "Collage") {
        return {kind: "Collage", screen: "primary", x: 80, y: 100, size: 100, fill: "yellow", foreground: "onFill",
            preset: "grid-2x2", photoLimit: 0, customBands: [2, 2], customWeights: [1, 1], customColumns: false,
            frameless: false, images: [], folder: "", gap: 6, interval: 0, random: false, transition: "fade",
            scrapbookCount: 4, scrapbookScale: 52, scrapbookTilt: 4, scrapbookFrame: 6, scrapbookTape: true, caption: "Memories"}
    }
    return {kind: kind, screen: "primary", x: 80, y: 100, size: 100,
        fill: kind === "Note" ? "yellow" : "accent", text: "Remember", format: "HH:mm"}
}

function validate(state, screens) {
    if (state.dashboardShortcuts !== undefined) {
        const shortcuts = state.dashboardShortcuts
        if (!Array.isArray(shortcuts) || shortcuts.length > 8)
            return "Keep up to eight dashboard shortcut settings."
        const seen = new Set()
        for (const entry of shortcuts) {
            if (!entry || typeof entry.id !== "string" || !entry.id || seen.has(entry.id))
                return "Each dashboard shortcut needs a unique ID."
            seen.add(entry.id)
            if (entry.id.startsWith("launch:") && (typeof entry.name !== "string" || !entry.name.trim()
                || typeof entry.command !== "string" || !entry.command.trim() || /[\r\n\0]/.test(entry.command)))
                return "Enter a name and an app, command or URL for your dashboard shortcut."
            if (entry.icon && (typeof entry.icon !== "string" || Array.from(entry.icon).length !== 1))
                return "Choose a single icon for each dashboard shortcut."
            if (entry.image && (typeof entry.image !== "string" || !/^[a-z]:\/.+\.(png|svg|jpe?g|webp|ico)$/i.test(photoPath(entry.image))))
                return "Choose a local PNG, SVG, JPEG, WebP or ICO shortcut icon."
        }
    }
    if (state.dashboardCompactTabs !== undefined && typeof state.dashboardCompactTabs !== "boolean")
        return "Choose whether to collapse inactive dashboard tabs."
    if (state.dashboardTabs !== undefined && (!Array.isArray(state.dashboardTabs) || !state.dashboardTabs.length ||
            state.dashboardTabs.some((id,i,a) => a.indexOf(id) !== i || !dashboardChoices.some(t => t.id === id))))
        return "Keep at least one dashboard tab and use each tab once."
    if (state.screenTime !== undefined) {
        const raw = state.screenTime
        const cfg = screenTimeSettings(state)
        if (!raw || typeof raw !== "object" || Array.isArray(raw)
                || (raw.enabled !== undefined && typeof raw.enabled !== "boolean")
                || (raw.trackApps !== undefined && typeof raw.trackApps !== "boolean")
                || !Number.isInteger(cfg.idle) || cfg.idle < 1 || cfg.idle > 30
                || !Number.isInteger(cfg.goal) || cfg.goal < 1 || cfg.goal > 24
                || (raw.days !== undefined && (!Number.isInteger(raw.days) || raw.days < 0 || raw.days > 730)))
            return "Choose a daily goal of 1–24 hours, idle timeout of 1–30 minutes and retention of 0 (unlimited) or 1–730 days."
    }
    if (state.networkHistory !== undefined) {
        const cfg = state.networkHistory
        if (!cfg || typeof cfg !== "object" || Array.isArray(cfg) || !["widget","always","off"].includes(cfg.mode ?? "widget"))
            return "Choose when to record network history."
        if (cfg.days !== undefined && (!Number.isInteger(cfg.days) || cfg.days < 0 || cfg.days > 730))
            return "Keep network history for 0 (unlimited) or 1–730 days."
        if (cfg.kib !== undefined && (!Number.isInteger(cfg.kib) || (cfg.kib !== 0 && (cfg.kib < 4 || cfg.kib > 4096))))
            return "Choose a network history size of 0 (unlimited) or 4–4096 KiB."
    }
    if (state.fileShelf !== undefined) {
        const fs = state.fileShelf
        if (!fs || typeof fs !== "object" || Array.isArray(fs))
            return "Invalid File shelf configuration."
        if (fs.categories !== undefined && (!Array.isArray(fs.categories) || !fs.categories.length || fs.categories.length > 12
                || fs.categories.some(c => !c || typeof c !== "object" || !String(c.name ?? "").trim())))
            return "Keep 1–12 named folders in File shelf."
        for (const opts of [fs, ...(fs.categories ?? []).map(c => c.options).filter(o => o !== undefined)]) {
            if (!opts || typeof opts !== "object" || Array.isArray(opts)
                || (opts.defaultView !== undefined && !["recent","grouped"].includes(opts.defaultView))
                || (opts.showHidden !== undefined && typeof opts.showHidden !== "boolean"))
                return "Check the folder’s display and scanning settings."
            if (opts.maxPerSubfolder !== undefined && (!Number.isInteger(opts.maxPerSubfolder) || opts.maxPerSubfolder < 0 || opts.maxPerSubfolder > 1000))
                return "Choose 1–1000 files per subfolder or No limit."
            if (opts.maxPerCategory !== undefined && opts.maxPerCategory !== 0 && (!Number.isInteger(opts.maxPerCategory) || opts.maxPerCategory < 10 || opts.maxPerCategory > 1000))
                return "Choose 10–1000 files per File shelf folder or No limit."
            if (opts.maxDepth !== undefined && (!Number.isInteger(opts.maxDepth) || opts.maxDepth < 0 || opts.maxDepth > 15))
                return "Choose a subfolder scan depth of 1–15 or No limit."
        }
    }
    if (state.colorfulWidgets !== undefined && typeof state.colorfulWidgets !== "boolean")
        return "Choose whether to use colorful bar widgets."
    if (!popupEffects.includes(state.popupEffect ?? "slide")) return "Choose a popup animation."
    if (!speeds.includes(state.animation ?? "Normal")) return "Choose an animation speed."
    for (const tile of state.desktop ?? []) {
        if (tile.kind === "Dashboard") {
            if (tile.startTab !== undefined && !dashboardChoices.some(t => t.id === tile.startTab))
                return "Choose a dashboard starting tab."
            if (tile.compactTabs !== undefined && typeof tile.compactTabs !== "boolean")
                return "Choose a desktop dashboard tab style."
        }
        if (tile.interactiveControls !== undefined && typeof tile.interactiveControls !== "boolean")
            return "Choose whether click-through widgets allow control clicks."
        if (["Gallery","Collage"].includes(tile.kind)) {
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
                tile.frames.length > maxGalleryFrames || tile.frames.some(f => !f ||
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
    if (state.matugen !== undefined) {
        if (state.matugen.mode !== undefined && !matugenModes.includes(state.matugen.mode))
            return "Choose a valid Matugen mode."
        if (state.matugen.scheme !== undefined && !matugenSchemes.some(s => s.id === state.matugen.scheme))
            return "Choose a valid Matugen color scheme."
    }
    if (state.wallpaper !== undefined) {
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
        }
    }
    if (state.osd !== undefined) {
        const o = state.osd
        if (o.position !== undefined && !osdPositionIds.includes(o.position)) return "Choose a valid OSD position."
        if (o.style !== undefined && !osdStyleIds.includes(o.style)) return "Choose a valid OSD style."
        if (o.duration !== undefined && (!Number.isInteger(o.duration) || o.duration < 600 || o.duration > 8000))
            return "OSD duration must be between 600 and 8000 ms."
    }
    if (state.notifications !== undefined) {
        const n = state.notifications
        if (n.position !== undefined && !notificationPositionIds.includes(n.position)) return "Choose a valid notification toast position."
        if (n.sound !== undefined && !notificationSoundIds.includes(n.sound)) return "Choose a valid notification sound."
        if (n.maxVisible !== undefined && (!Number.isInteger(n.maxVisible) || n.maxVisible < 1 || n.maxVisible > 8))
            return "Max visible toasts must be between 1 and 8."
        if (n.width !== undefined && (!Number.isInteger(n.width) || n.width < 260 || n.width > 480))
            return "Notification toast width must be between 260 and 480 px."
    }
    if (state.lyrics !== undefined) {
        const l = state.lyrics
        if (!l || !lyricsSources.includes(l.source ?? "lrclib")) return "Choose a lyrics source."
        if (l.folder !== undefined && typeof l.folder !== "string") return "Choose a folder for local lyrics."
        if (l.offset !== undefined && (!Number.isInteger(l.offset) || Math.abs(l.offset) > 5000)) return "Lyrics timing must be within five seconds."
        for (const key of ["mediaApp","lyricsApp"])
            if (l[key] !== undefined && typeof l[key] !== "string") return "Choose a media session by app name."
        if (l.romanization !== undefined && typeof l.romanization !== "boolean") return "Choose whether to display romanization."
        if (l.emptyMode !== undefined && !lyricsEmptyModes.includes(l.emptyMode)) return "Choose how to display missing lyrics."
        if (l.underlineMode !== undefined && !lyricsUnderlineModes.includes(l.underlineMode)) return "Choose a lyrics underline style."
        if (l.providers !== undefined && (!Array.isArray(l.providers) || l.providers.some(id => !lyricsProviderIds.includes(id))))
            return "Choose valid lyrics providers."
        if (l.disabledProviders !== undefined && (!Array.isArray(l.disabledProviders) || l.disabledProviders.some(id => !lyricsProviderIds.includes(id))))
            return "Choose valid disabled lyrics providers."
        for (const k of ["dashboard", "allowPlain", "underline", "fallback", "collapsible", "manualOnly"])
            if (l[k] !== undefined && typeof l[k] !== "boolean") return "Invalid lyrics preference."
    }
    if (state.clipboard !== undefined) {
        const c = state.clipboard
        if (c.initialFocus !== undefined && !clipboardTabZoneIds.includes(c.initialFocus)) return "Choose a Clipboard+ focus area."
        if (c.pasteOnSelect !== undefined && typeof c.pasteOnSelect !== "boolean") return "Choose a Clipboard+ selection action."
        if (c.pasteDelayMs !== undefined && (!Number.isInteger(c.pasteDelayMs) || c.pasteDelayMs < 0 || c.pasteDelayMs > 1000))
            return "Clipboard+ paste delay must be between 0 and 1000 ms."
        if (c.backdrop !== undefined && !backdropModeIds.includes(c.backdrop))
            return "Choose a valid Clipboard+ backdrop style."
        if (c.maxItems !== undefined && (!Number.isInteger(c.maxItems) || c.maxItems < 10 || c.maxItems > 500))
            return "Clipboard max items must be between 10 and 500."
        if (c.maxAgeDays !== undefined && (!Number.isInteger(c.maxAgeDays) || c.maxAgeDays < 0 || c.maxAgeDays > 365))
            return "Clipboard retention days must be between 0 and 365."
        if (c.maxTextKb !== undefined && (!Number.isInteger(c.maxTextKb) || c.maxTextKb < 16 || c.maxTextKb > 4096))
            return "Clipboard max text size must be between 16 and 4096 KB."
        if (c.maxImageMb !== undefined && (!Number.isInteger(c.maxImageMb) || c.maxImageMb < 1 || c.maxImageMb > 50))
            return "Clipboard max image size must be between 1 and 50 MB."
        if (c.maxWidth !== undefined && (!Number.isInteger(c.maxWidth) || c.maxWidth < 0 || c.maxWidth > 3840))
            return "Clipboard+ max width must be 0 (full) or up to 3840 px."
        if (c.maxHeight !== undefined && (!Number.isInteger(c.maxHeight) || c.maxHeight < 0 || c.maxHeight > 2160))
            return "Clipboard+ max height must be 0 (full) or up to 2160 px."
    }
    if (state.popupStyle !== undefined && !popupStyleIds.includes(state.popupStyle))
        return "Choose a valid popup style."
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
    const order = tileOrder(state)
    if (order.some((n,i) => !quickTiles.includes(n) || order.indexOf(n) !== i || !tileSizes.includes(tileSize(state,n))))
        return "Choose distinct control center tiles and valid sizes."
    if (!state.bars.length) return "Keep at least one bar."
    if (screens && !state.bars.some(b => ["**", "primary"].concat(screens).includes(b.screen)))
        return "Keep a bar on a connected display."
    const list = state.bars.slice()
    if (state.dock.enabled) list.push(state.dock)
    for (const bar of list) {
        if (bar !== state.dock) {
            if (!Number.isInteger(bar.thickness) || bar.thickness < minThickness || bar.thickness > maxThickness)
                return "Bar thickness must be between " + minThickness + " and " + maxThickness + " px."
            if ((bar.frameRadius ?? 0) < 0 || bar.frameRadius > maxFrameRadius)
                return "Frame radius must be between 0 and " + maxFrameRadius + " px."
            if (bar.widgetGap !== undefined && (!Number.isInteger(bar.widgetGap) || bar.widgetGap < 0 || bar.widgetGap > maxWidgetGap))
                return "Widget spacing must be between 0 and " + maxWidgetGap + " px."
            for (const key of ["padStart", "padEnd"]) {
                if (bar[key] !== undefined && (!Number.isInteger(bar[key]) || bar[key] < 0 || bar[key] > maxEndPad))
                    return "Bar end padding must be between 0 and " + maxEndPad + " px."
            }
            for (const key of ["padOuter", "padInner"]) {
                if (bar[key] !== undefined && (!Number.isInteger(bar[key]) || bar[key] < 0 || bar[key] > maxCrossPad))
                    return "Bar side padding must be between 0 and " + maxCrossPad + " px."
            }
            if (state.bars.some(b => b !== bar && title(b).toLowerCase() === title(bar).toLowerCase()))
                return "Choose a unique name for each bar."
            const names = placed(bar)
            const members = []
            for (const group of bar.groups ?? []) {
                const contiguous = slots.some(s => {
                    const start = bar[s].indexOf(group[0])
                    return start >= 0 && group.every((n, i) => bar[s][start + i] === n)
                })
                if (!contiguous || group.length < 2 || group.some(n => members.includes(n)))
                    return "Keep grouped widgets together on " + title(bar) + "."
                members.push(...group)
            }
            const perf = bar.settings.Performance ?? {}
            if (perf.gpus !== undefined && (!Array.isArray(perf.gpus) || !perf.gpus.length
                || perf.gpus.some((g, i, a) => !Number.isInteger(g) || g < 0 || g > 3 || a.indexOf(g) !== i)))
                return "Choose valid GPU indices (0-3) on " + title(bar) + "."
            if (perf.gpuStyles !== undefined) {
                if (!perf.gpuStyles || typeof perf.gpuStyles !== "object" || Array.isArray(perf.gpuStyles))
                    return "Invalid per-GPU styles on " + title(bar) + "."
                for (const gk of Object.keys(perf.gpuStyles)) {
                    if (!["0","1","2","3"].includes(gk)) return "Invalid GPU style index on " + title(bar) + "."
                    const gs = perf.gpuStyles[gk]
                    if (!gs || typeof gs !== "object" || Array.isArray(gs)) return "Invalid GPU style entry on " + title(bar) + "."
                    if (gs.mode !== undefined && !meterModes.includes(gs.mode)) return "Invalid GPU meter mode on " + title(bar) + "."
                }
            }
            if (names.includes("Performance") && !(perf.cpu ?? true) && !(perf.memory ?? true)
                && !perf.gpu && !perf.vram && !perf.disk)
                return "Select at least one system monitor meter on " + title(bar) + "."
            for (const gw of ["GlazewmWorkspaces", "GlazeWmControl", "MotionWmWorkspaces", "MotionWmControl"]) {
                const uri = bar.settings?.[gw]?.serverUri
                if (uri !== undefined && String(uri).trim() !== "" && !/^wss?:\/\/\S+$/.test(String(uri).trim()))
                    return "Enter a valid ws:// or wss:// server URI for " + label(gw) + " on " + title(bar) + "."
            }
            if (!names.length) return "Add a widget to " + bar.id + "."
            if (names.some((n, i) => {
                const base = widgetType(n)
                if (!options[base]) return true
                if (n !== base && (!isRepeatable(base) || widgetInstanceIndex(n) < 2 || n !== base + "#" + widgetInstanceIndex(n))) return true
                if (names.indexOf(n) !== i) return true
                if (!isRepeatable(base) && names.findIndex(m => widgetType(m) === base) !== i) return true
                return false
            }))
                return "Choose distinct widgets for " + bar.id + "."
        }
        if (bar.enabled === false) continue
        for (const other of list) {
            if (other === bar || other.enabled === false) continue
            const resolve = s => s === "primary" && screens ? screens[0] : s
            const same = bar.screen === other.screen
            const overlap = same || [bar.screen, other.screen].includes("**")
                || resolve(bar.screen) === resolve(other.screen)
            if (!overlap) continue
            if (bar.edge === other.edge) return "The " + bar.edge + " edge is already in use on this display."
            if (bar.style === "frame" && !same)
                return "Use the same display target for all edges of a frame."
        }
    }
    if (!state.bars.some(b => b.enabled !== false) && !state.dock?.enabled)
        return "Keep at least one bar or dock enabled."
    return ""
}

function isBarEnabled(bar) {
    return bar?.enabled !== false
}
function isWidgetDisabled(bar, name) {
    return Array.isArray(bar?.disabled) && bar.disabled.includes(name)
}
function setWidgetDisabled(bar, name, disabled) {
    if (!bar || !name) return
    const cur = Array.isArray(bar.disabled) ? bar.disabled.filter(n => n !== name) : []
    if (disabled) cur.push(name)
    if (cur.length) bar.disabled = cur
    else delete bar.disabled
}

// Array order is the corner priority. A frame has one leader per display target.
function frameLeader(state, bar) {
    return state.bars.find(b => b.enabled !== false && b.screen === bar.screen && b.style === "frame")
}

function setBarStyle(state, bar, style) {
    const leader = frameLeader(state, bar)
    if (style === "frame" && leader && leader !== bar) {
        bar.joinFrame = leader.joinFrame ?? true
        if (bar.joinFrame) {
            if (leader.frameColor !== undefined) bar.frameColor = leader.frameColor
            else delete bar.frameColor
            bar.frameRadius = leader.frameRadius ?? 0
        }
    }
    bar.style = style
    if (leader === bar && style !== "frame") transferFrame(leader, frameLeader(state, bar))
}

function transferFrame(first, leader) {
    if (!first || !leader || first === leader) return
    leader.joinFrame = first.joinFrame ?? true
    if (leader.joinFrame) {
        if (first.frameColor !== undefined) leader.frameColor = first.frameColor
        else delete leader.frameColor
        leader.frameRadius = first.frameRadius ?? 0
    }
}

function moveBar(state, index, delta) {
    const next = index + delta
    if (next < 0 || next >= state.bars.length) return index
    const bar = state.bars[index]
    const first = frameLeader(state, bar)
    state.bars.splice(index, 1)
    state.bars.splice(next, 0, bar)
    transferFrame(first, frameLeader(state, bar))
    return next
}

function sideEdges(edge) {
    return edge === "left" || edge === "right" ? ["top", "bottom"] : ["left", "right"]
}

function depth(bar) {
    return bar.thickness + (bar.style === "frame" || bar.style === "border" ? 0 : (bar.gap ?? 0) + (bar.frame ? 8 : 0))
}

// A common native margin covers every instance of a mirrored bar. When an
// earlier bar targets only one display, the layout applies the rest locally.
function clearance(list, bar, side, display, primary) {
    const term = selector => selector === "primary" ? primary : selector
    for (const prior of list) {
        if (prior.id === bar.id) break
        if (prior.edge !== side) continue
        if (prior.screen !== "**" && prior.screen !== bar.screen &&
            (!display || term(prior.screen) !== display)) continue
        return depth(prior)
    }
    return 0
}

function extraTrim(list, bar, side, display, primary) {
    if (!bar) return 0
    const offset = clearance(list, bar, side, display, primary)
    return Math.max(0, offset - (bar.trim?.[side] ?? 0))
}

// Fill only unoccupied edges. Several frame bars share one perimeter.
function surfaces(state, legacy) {
    const enabledBars = state.bars.filter(b => b.enabled !== false)
    const list = enabledBars.map(bar => Object.assign({}, bar))
    if (state.dock.enabled) list.push(Object.assign({}, state.dock, {
        id: "dock", style: "island", gap: state.dock.gap ?? 6, reserve: state.dock.autoHide === "never",
        left: [], center: ["Taskbar"], right: []
    }))
    for (const bar of enabledBars.filter(b => b.style === "frame")) {
        for (const edge of edges) {
            let surface = list.find(b => b.screen === bar.screen && b.edge === edge)
            if (!surface) {
                surface = {id: bar.id + "-" + edge, edge: edge, screen: bar.screen,
                    style: "border", thickness: 8, reserve: bar.reserve, left: [], center: [], right: []}
                list.push(surface)
            }
            if (!legacy && (!surface.frame || surface.id === bar.id)) {
                const first = frameLeader(state, bar)
                const joined = first.joinFrame !== false
                const paint = joined ? first : bar
                surface.frame = {color: paint.frameColor ?? "frame", radius: paint.frameRadius ?? 0, joined}
            }
        }
    }
    for (const bar of list) {
        bar.trim = {}
        for (const side of sideEdges(bar.edge)) bar.trim[side] = clearance(list, bar, side)
        if (!bar.frame) continue
        const edgeInfo = edge => {
            const neighbor = list.find(b => b.screen === bar.screen && b.edge === edge)
            if (!neighbor?.frame) return {width: 0, radius: 0, color: bar.frame.color}
            const owner = list.indexOf(bar) < list.indexOf(neighbor) ? bar : neighbor
            const band = neighbor.style === "frame" ? neighbor.thickness : 8
            // The earlier window owns the whole corner, including any frame
            // paint beneath a floating island. Offsets are local to the host.
            return { width: band - bar.trim[edge], covered: depth(neighbor) - band,
                capColor: neighbor.frame.color,
                radius: Math.min(maxFrameRadius, owner.frame.radius), color: owner.frame.color }
        }
        const vertical = ["left", "right"].includes(bar.edge)
        bar.frame.start = edgeInfo(vertical ? "top" : "left")
        bar.frame.end = edgeInfo(vertical ? "bottom" : "right")
    }
    return list
}

function hasActiveHotkeys(state) {
    const hk = hotkeySettings(state)
    if (!hk.enabled) return false
    return hotkeyActions.some(a => hk.items[a.id]?.enabled && hk.items[a.id]?.keys)
        || hk.custom.some(c => c.enabled && c.keys && c.command.trim() !== "")
        || hk.blocked.some(b => b.enabled && b.keys)
}

function screenRecovery(state) {
    return state?.screenRecovery !== false
}

function autoUpdateCheck(state) {
    return state?.autoUpdateCheck !== false
}

var prefix = "# Yasbrutalist v1 "
function render(state, legacy) {
    const lines = [prefix + JSON.stringify(state), "update_check: " + (autoUpdateCheck(state) ? "true" : "false"), "theme: neobrutal", "bars:"]
    const isNoHotkeys = legacy === "noHotkeys"
    const isBorderTop = legacy === "borderTop"
    const isLegacyLayout = !!legacy && !isNoHotkeys && !isBorderTop
    const bCfg = backdropSettings(state)
    const useBackdrop = !isLegacyLayout && (bCfg.blur || bCfg.mode !== "none")
    // Always mount the zero-size BrutHotkeys host on the first real bar so newly registered
    // global shortcuts bind immediately without needing a bar reload.
    const injectHotkeys = !isLegacyLayout && !isNoHotkeys
    let injectedHotkeys = false
    for (const b of surfaces(state, legacy === true)) {
        const gap = b.frame || b.style === "frame" ? 0 : b.gap
        const thickness = isLegacyLayout ? b.thickness + (b.frame && (legacy === "inset" || b.style !== "frame") ? b.gap ?? 0 : 0)
            : b.frame ? depth(b) : b.thickness
        const reserve = b.reserve && (!b.autoHide || b.autoHide === "never")
        // Decorative bottom frame border stays non-topmost so Windows' auto-hidden taskbar (Shell_TrayWnd)
        // always sits above the bottom 2px hover trigger on both primary and secondary displays.
        const alwaysOnTop = (!isBorderTop && !isLegacyLayout && !isNoHotkeys && b.style === "border" && b.edge === "bottom") ? "false" : "true"
        lines.push("  " + b.id + ":", "    layout: neobrutal", "    screens: " + JSON.stringify([b.screen]),
            "    edge: " + b.edge, "    thickness: " + thickness, "    reserve_space: " + reserve,
            "    backdrop: " + (useBackdrop ? "true" : "false"), "    always_on_top: " + alwaysOnTop, "    hide_on_fullscreen: true")
        if (b.id === "dock") lines.push("    length: " + (b.frame ? '"100%"' : "auto"), "    align: center")
        if (b.id === "dock" || b.autoHide) lines.push("    auto_hide: " + b.autoHide)
        const margins = []
        for (const e of edges) {
            if (e !== b.edge && !sideEdges(b.edge).includes(e)) continue
            const amount = gap + (isLegacyLayout ? 0 : b.trim[e] ?? 0)
            if (amount) margins.push("      " + e + ": " + amount)
        }
        if (margins.length) lines.push("    margin:", ...margins)
        lines.push("    widgets:")
        const addHost = injectHotkeys && !injectedHotkeys && b.style !== "border" && b.id !== "dock"
        if (addHost) injectedHotkeys = true
        for (const slot of slots) {
            const visibleSlot = b[slot].filter(w => !isWidgetDisabled(b, w)).map(widgetType)
            const items = addHost && slot === "left" ? ["BrutHotkeys"].concat(visibleSlot) : visibleSlot
            lines.push("      " + slot + ": " + JSON.stringify(items))
        }
    }
    return lines.join("\n") + "\n"
}

function normalize(raw) {
    return raw.replace(/\r\n/g, "\n").trim()
}

function parse(raw) {
    const source = normalize(raw)
    if (!source.startsWith(prefix)) return null
    try {
        const state = JSON.parse(source.split("\n")[0].slice(prefix.length))
        // Earlier releases shortened the dock, used outer margins inside frames, kept bottom frame borders topmost, or omitted BrutHotkeys injection.
        return [false, "borderTop", "noHotkeys", "unordered", true, "inset"].some(format => {
            return render(state, format).trim() === source
        }) ? upgrade(state) : null
    } catch (_) { return null }
}

// Parse GitHub FUNDING.yml into clickable sponsorship links for the About page.
function parseFundingYaml(raw) {
    if (!raw || typeof raw !== "string") return []
    const stripComment = line => {
        let inSingle = false, inDouble = false
        for (let i = 0; i < line.length; ++i) {
            const ch = line[i]
            if (ch === "'" && !inDouble) inSingle = !inSingle
            else if (ch === '"' && !inSingle) inDouble = !inDouble
            else if (ch === "#" && !inSingle && !inDouble) {
                if (i === 0 || /\s/.test(line[i - 1])) return line.slice(0, i)
            }
        }
        return line
    }
    const cleanVal = s => {
        let v = String(s || "").trim()
        if ((v.startsWith("'") && v.endsWith("'")) || (v.startsWith('"') && v.endsWith('"')))
            v = v.slice(1, -1).trim()
        return v
    }
    const parsed = {}
    let activeKey = ""
    for (const rawLine of raw.replace(/\r\n/g, "\n").split("\n")) {
        const line = stripComment(rawLine)
        if (!line.trim()) continue
        const listMatch = line.match(/^\s*-\s+(.+)$/)
        if (listMatch && activeKey) {
            const v = cleanVal(listMatch[1])
            if (v) parsed[activeKey].push(v)
            continue
        }
        const kvMatch = line.match(/^\s*([a-zA-Z0-9_]+)\s*:\s*(.*)$/)
        if (!kvMatch) { activeKey = ""; continue }
        const key = kvMatch[1].toLowerCase()
        const rest = kvMatch[2].trim()
        if (!parsed[key]) parsed[key] = []
        activeKey = key
        if (!rest) continue
        if (rest.startsWith("[") && rest.endsWith("]")) {
            const inner = rest.slice(1, -1)
            for (const part of inner.split(",")) {
                const v = cleanVal(part)
                if (v) parsed[key].push(v)
            }
            activeKey = ""
        } else {
            const v = cleanVal(rest)
            if (v) parsed[key].push(v)
        }
    }

    const platformMeta = {
        ko_fi:            { label: "Ko-fi",           icon: "\ueb51", tone: "coral",  build: u => "https://ko-fi.com/" + u },
        github:           { label: "GitHub Sponsors", icon: "\ueb51", tone: "pink",   build: u => "https://github.com/sponsors/" + u },
        patreon:          { label: "Patreon",         icon: "\ueb51", tone: "orange", build: u => "https://www.patreon.com/" + u },
        open_collective:  { label: "Open Collective", icon: "\ue716", tone: "sky",    build: u => "https://opencollective.com/" + u },
        liberapay:        { label: "Liberapay",       icon: "\ueb51", tone: "yellow", build: u => "https://liberapay.com/" + u },
        tidelift:         { label: "Tidelift",        icon: "\ue8f1", tone: "purple", build: u => "https://tidelift.com/subscription/pkg/" + u },
        community_bridge: { label: "LFX Mentorship",  icon: "\ue716", tone: "teal",   build: u => "https://funding.communitybridge.org/projects/" + u },
        issuehunt:        { label: "IssueHunt",       icon: "\ue716", tone: "green",  build: u => "https://issuehunt.io/r/" + u },
        otechie:          { label: "Otechie",         icon: "\ue716", tone: "sky",    build: u => "https://otechie.com/" + u }
    }
    const order = ["ko_fi", "github", "patreon", "open_collective", "liberapay", "tidelift", "community_bridge", "issuehunt", "otechie", "custom"]
    const links = []
    for (const key of order) {
        const vals = parsed[key]
        if (!vals || !vals.length) continue
        for (const rawVal of vals) {
            if (key === "custom") {
                const url = /^https?:\/\//i.test(rawVal) ? rawVal : ("https://" + rawVal.replace(/^\/+/, ""))
                const host = url.replace(/^https?:\/\//i, "").split("/")[0].toLowerCase()
                let label = host.replace(/^www\./, "")
                let icon = "\ue8c7"
                let tone = "sky"
                if (host.includes("paypal")) { label = "PayPal"; icon = "\ue8c7"; tone = "sky" }
                else if (host.includes("buymeacoffee")) { label = "Buy Me a Coffee"; icon = "\ueb51"; tone = "yellow" }
                else if (host.includes("saweria")) { label = "Saweria"; icon = "\ueb51"; tone = "orange" }
                else if (host.includes("trakteer")) { label = "Trakteer"; icon = "\ueb51"; tone = "coral" }
                else if (host.includes("ko-fi")) { label = "Ko-fi"; icon = "\ueb51"; tone = "coral" }
                links.push({
                    platform: "custom",
                    label: label,
                    handle: rawVal.replace(/^https?:\/\//i, ""),
                    url: url,
                    icon: icon,
                    tone: tone
                })
            } else if (platformMeta[key]) {
                const meta = platformMeta[key]
                const clean = rawVal.replace(/^@/, "")
                const url = /^https?:\/\//i.test(clean) ? clean : meta.build(clean)
                links.push({
                    platform: key,
                    label: meta.label,
                    handle: clean,
                    url: url,
                    icon: meta.icon,
                    tone: meta.tone
                })
            }
        }
    }
    return links
}
