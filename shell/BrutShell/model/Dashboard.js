.pragma library
.import "Widgets.js" as Widgets
.import "Appearance.js" as Appearance
.import "Gallery.js" as Gallery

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
    return {enabled:cfg.enabled !== false, trackApps:cfg.trackApps !== false, reminderDialog:!!cfg.reminderDialog, idle:cfg.idle ?? 5, dailyLimit:cfg.dailyLimit ?? cfg.goal ?? 8, days}
}
function networkSettings(state) {
    const cfg = state?.networkHistory ?? {}
    const mode = ["widget","always","off"].includes(cfg.mode) ? cfg.mode : "always"
    const installed = (state?.bars ?? []).some(b => Widgets.placed(b).some(name => Widgets.widgetId(name) === "NetworkTraffic"))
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
        defaultView: ["recent", "gallery", "grouped"].includes(cfg.defaultView) ? cfg.defaultView : "recent"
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
            tone: Appearance.colors.includes(c.tone) ? c.tone : (preset?.tone || "sky")
        })
    }
    if (!categories.length) categories.push(Object.assign({}, fileShelfPresets[0]))
    return Object.assign({categories}, shelfOptions(cfg))
}

function validateDashboard(state) {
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
            if (entry.image && (typeof entry.image !== "string" || !/^[a-z]:\/.+\.(png|svg|jpe?g|webp|ico)$/i.test(Gallery.photoPath(entry.image))))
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
                || !Number.isInteger(cfg.dailyLimit) || cfg.dailyLimit < 1 || cfg.dailyLimit > 24
                || (raw.days !== undefined && (!Number.isInteger(raw.days) || raw.days < 0 || raw.days > 730)))
            return "Choose a daily limit of 1–24 hours, idle timeout of 1–30 minutes and retention of 0 (unlimited) or 1–730 days."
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
                || (opts.defaultView !== undefined && !["recent","gallery","grouped"].includes(opts.defaultView))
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
    return ""
}
