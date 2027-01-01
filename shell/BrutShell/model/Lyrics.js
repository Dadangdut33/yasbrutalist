.pragma library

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

function validateLyrics(state) {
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
    return ""
}
