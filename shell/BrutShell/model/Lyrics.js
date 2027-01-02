.pragma library

var lyricsSources = ["lrclib", "cached", "local"]
var lyricsSourceRules = ["priority", "enforce"]
var lyricsUnderlineModes = ["word", "line"]
var commonMediaApps = [
    { id: "Spotify", label: "Spotify", match: ["spotify", "spotifyab.spotifymusic"] },
    { id: "Apple Music", label: "Apple Music", match: ["apple music", "applemusic", "appleinc.applemusicwin"] },
    { id: "YouTube Music", label: "YouTube Music", match: ["youtube music", "pear desktop", "ytmdesktop", "th-ch.youtube-music"] },
    { id: "TIDAL", label: "TIDAL", match: ["tidal"] },
    { id: "Cider", label: "Cider", match: ["cider"] },
    { id: "foobar2000", label: "foobar2000", match: ["foobar2000"] },
    { id: "MusicBee", label: "MusicBee", match: ["musicbee"] },
    { id: "VLC", label: "VLC", match: ["vlc"] },
    { id: "AIMP", label: "AIMP", match: ["aimp"] },
    { id: "Google Chrome", label: "Google Chrome", match: ["chrome", "google chrome"] },
    { id: "Microsoft Edge", label: "Microsoft Edge", match: ["msedge", "edge", "microsoft edge"] },
    { id: "Firefox", label: "Firefox", match: ["firefox"] },
    { id: "Zen", label: "Zen Browser", match: ["zen", "zen browser"] }
]

function matchesMediaApp(preferred, appName, appId, processName) {
    const raw = String(preferred || "").trim().toLowerCase()
    if (!raw) return false
    const norm = raw.replace(/\.exe$/, "")
    const fields = [appName, appId, processName]
        .map(s => String(s || "").trim().toLowerCase())
        .filter(Boolean)
    if (!fields.length) return false
    const bare = fields.map(s => s.replace(/\.exe$/, ""))
    if (bare.some(s => s === norm)) return true
    // Match known app aliases (e.g. "Spotify" -> "SpotifyAB.SpotifyMusic_...!Spotify")
    const preset = commonMediaApps.find(p => p.id.toLowerCase() === norm
        || p.label.toLowerCase() === norm
        || p.match.includes(norm))
    if (preset) {
        return bare.some(s => preset.match.some(alias => s === alias || s.startsWith(alias + ".") || s.startsWith(alias + "_") || s.includes("!" + alias)))
    }
    // Custom AppUserModelId prefix/suffix match when user enters an app name for a UWP/Store player
    return fields.some(s => s.endsWith("!" + norm) || s.startsWith(norm + "_"))
}
function appKey(name) {
    const key = name.trim().toLowerCase().replace(/\.exe$/, "")
    return commonMediaApps.find(p => p.id.toLowerCase() === key || p.label.toLowerCase() === key || p.match.includes(key))?.id.toLowerCase() ?? key
}

// Keep the original single-app keys as the first choice for older layouts.
function playbackSources(raw) {
    const out = {}
    for (const type of ["media", "lyrics"]) {
        const app = raw?.[type + "App"]
        const primary = typeof app === "string" ? app.trim() : ""
        const rule = raw?.[type + "Rule"]
        const rest = raw?.[type + "Fallbacks"]
        const seen = new Set([appKey(primary)])
        const fallbacks = []
        if (primary && Array.isArray(rest)) {
            for (const entry of rest) {
                if (typeof entry !== "string" || !entry.trim()) continue
                const key = appKey(entry)
                if (seen.has(key)) continue
                seen.add(key)
                fallbacks.push(entry.trim())
            }
        }
        out[type + "App"] = primary
        out[type + "Rule"] = lyricsSourceRules.includes(rule) ? rule : "priority"
        out[type + "Fallbacks"] = fallbacks
    }
    return out
}

function playbackOrder(sources, type) {
    const primary = sources[type + "App"]
    if (!primary) return []
    return sources[type + "Rule"] === "enforce" ? [primary] : [primary, ...sources[type + "Fallbacks"]]
}

function playbackOptions(detected) {
    const options = []
    const used = new Set()
    for (const app of detected) {
        const key = app.value.toLowerCase()
        if (used.has(key)) continue
        used.add(key)
        options.push({value: app.value, label: app.label + (app.playing ? "  (Playing)" : "  (Active)")})
    }
    for (const preset of commonMediaApps) {
        if (!used.has(preset.id.toLowerCase())) options.push({value:preset.id, label:preset.label})
    }
    return options
}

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
    return Object.assign(playbackSources(l), {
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
        romanization: l.romanization !== false,
        manualOnly: l.manualOnly === true,
        searchCacheLimit: cacheLimit
    })
}

function validateLyrics(state) {
    if (state.lyrics !== undefined) {
        const l = state.lyrics
        if (!l || !lyricsSources.includes(l.source ?? "lrclib")) return "Choose a lyrics source."
        if (l.folder !== undefined && typeof l.folder !== "string") return "Choose a folder for local lyrics."
        if (l.offset !== undefined && (!Number.isInteger(l.offset) || Math.abs(l.offset) > 5000)) return "Lyrics timing must be within five seconds."
        for (const key of ["mediaApp","lyricsApp"])
            if (l[key] !== undefined && typeof l[key] !== "string") return "Choose a media session by app name."
        for (const key of ["mediaFallbacks", "lyricsFallbacks"]) {
            if (l[key] !== undefined && (!Array.isArray(l[key]) || l[key].some(v => typeof v !== "string" || !v.trim())))
                return "Choose valid playback fallback apps."
        }
        for (const key of ["mediaRule","lyricsRule"])
            if (l[key] !== undefined && !lyricsSourceRules.includes(l[key])) return "Choose Priority or Enforce for playback source matching."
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
    return ""
}
