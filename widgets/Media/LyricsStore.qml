pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Yasb

// Shared per-session lyrics cache, negative-result tracker, manual overrides,
// and multi-provider priority fetcher (LRCLIB -> NetEase -> PetitLyrics -> Kugou).
QtObject {
    id: store

    readonly property string fetchScript: decodeURIComponent(Qt.resolvedUrl("lyrics_fetch.ps1").toString().replace("file:///", ""))
    readonly property string clientVersion: {
        try { return JSON.parse(FileStore.read(Qt.resolvedUrl("../../manifest.json"))).shellVersion || "1.0" }
        catch (_) { return "1.0" }
    }

    property int version: 0
    property var cache: ({})
    property var manualOverrides: ({})
    property var inFlightKeys: ({})
    property var queue: []
    property var activeJob: null

    property bool searching: false
    property string searchError: ""
    property var searchResults: []
    property string searchTargetKey: ""

    function providerLabel(id) {
        return ({
            lrclib: "LRCLIB",
            netease: "NetEase",
            petitlyrics: "PetitLyrics",
            kugou: "Kugou",
            local: "Local",
            manual: "Manual"
        })[id] ?? String(id || "")
    }

    function baseKey(title, artist, duration) {
        return JSON.stringify([String(title || "").trim(), String(artist || "").trim(), Math.round(duration || 0)])
    }

    function enabledProviders(cfg) {
        const order = Array.isArray(cfg?.providers) && cfg.providers.length
            ? cfg.providers
            : ["lrclib", "netease", "petitlyrics", "kugou"]
        const disabled = Array.isArray(cfg?.disabledProviders) ? cfg.disabledProviders : []
        const active = order.filter(id => !disabled.includes(id))
        const list = active.length ? active : ["lrclib"]
        return cfg?.fallback === false ? [list[0]] : list
    }

    function cacheKey(title, artist, album, duration, cfg) {
        const src = cfg?.source || "lrclib"
        const list = src === "cached" ? ["lrclib"] : enabledProviders(cfg)
        return JSON.stringify([
            baseKey(title, artist, duration),
            String(album || "").trim(),
            src,
            src === "local" ? String(cfg?.folder || "") : "",
            !!(cfg?.allowPlain !== false),
            list.join(",")
        ])
    }

    function localFileNames(title, artist) {
        const clean = name => String(name || "").replace(/[\\/:*?"<>|\x00-\x1f]/g, "_").trim()
        const t = clean(title) + ".lrc"
        return artist ? [clean(artist) + " - " + t, t] : [t]
    }

    function parseLineWords(lineText, lineStart, lineEnd, rawAfterTag) {
        // Parse Enhanced LRC word tags (<mm:ss.xx>word) when present.
        const tagRx = /<(\d+):(\d+(?:\.\d+)?)>/g
        if (tagRx.test(rawAfterTag)) {
            tagRx.lastIndex = 0
            const rawTokens = []
            let m
            while ((m = tagRx.exec(rawAfterTag)) !== null) {
                rawTokens.push({
                    at: Number(m[1]) * 60 + Number(m[2]),
                    idx: m.index,
                    endIdx: m.index + m[0].length
                })
            }
            const parsed = []
            for (let i = 0; i < rawTokens.length; ++i) {
                const tok = rawTokens[i]
                const next = rawTokens[i + 1]
                const slice = rawAfterTag.slice(tok.endIdx, next ? next.idx : rawAfterTag.length)
                if (!slice) continue
                const wEnd = next ? next.at : (lineEnd > tok.at ? lineEnd : tok.at + 0.45)
                const cleanTxt = slice.replace(/^\s+/, "")
                if (!cleanTxt.trim()) continue
                parsed.push({
                    at: tok.at,
                    end: Math.max(tok.at + 0.05, wEnd),
                    text: cleanTxt.replace(/\s+$/, ""),
                    gap: /\s$/.test(slice) ? " " : ""
                })
            }
            if (parsed.length) return { words: parsed, wordSynced: true }
        }
        // Fallback: split line proportionally across words (or CJK characters) so per-word underline still animates.
        const cleaned = String(lineText || "").trim()
        if (!cleaned) return { words: [], wordSynced: false }
        const parts = /\s/.test(cleaned)
            ? cleaned.split(/\s+/).filter(Boolean).map((w, i, arr) => ({ text: w, gap: i < arr.length - 1 ? " " : "" }))
            : Array.from(cleaned).map(ch => ({ text: ch, gap: "" }))
        const totalWeight = parts.reduce((acc, p) => acc + Math.max(1, p.text.length), 0)
        const dur = lineEnd > lineStart ? (lineEnd - lineStart) : Math.max(1.2, totalWeight * 0.14)
        let cursor = lineStart
        const out = parts.map(p => {
            const share = dur * Math.max(1, p.text.length) / Math.max(1, totalWeight)
            const entry = { at: cursor, end: cursor + share, text: p.text, gap: p.gap }
            cursor += share
            return entry
        })
        return { words: out, wordSynced: false }
    }

    function parseLyrics(text) {
        const rawEntries = []
        for (const row of String(text || "").split(/\r?\n/)) {
            const lineTags = []
            const re = /\[(\d+):(\d+(?:\.\d+)?)\]/g
            let m
            let lastTagEnd = 0
            while ((m = re.exec(row)) !== null) {
                lineTags.push(Number(m[1]) * 60 + Number(m[2]))
                lastTagEnd = m.index + m[0].length
            }
            if (!lineTags.length) continue
            const after = row.slice(lastTagEnd)
            const value = after.replace(/<\d+:\d+(?:\.\d+)?>/g, "").replace(/\[[^\]]+\]/g, "").trim()
            if (!value) continue
            for (const at of lineTags) {
                rawEntries.push({ at: at, value: value, rawAfter: after })
            }
        }
        rawEntries.sort((a, b) => a.at - b.at)
        const out = []
        for (let i = 0; i < rawEntries.length; ++i) {
            const cur = rawEntries[i]
            const next = rawEntries[i + 1]
            const trailingTag = /<(\d+):(\d+(?:\.\d+)?)>\s*$/.exec(cur.rawAfter)
            const explicitEnd = trailingTag ? Number(trailingTag[1]) * 60 + Number(trailingTag[2]) : 0
            const lineEnd = explicitEnd > cur.at ? explicitEnd : (next && next.at > cur.at ? next.at : cur.at + 4)
            const tok = parseLineWords(cur.value, cur.at, lineEnd, cur.rawAfter)
            out.push({
                at: cur.at,
                end: lineEnd,
                value: cur.value,
                words: tok.words,
                wordSynced: tok.wordSynced
            })
        }
        return out
    }

    function lookupResult(title, artist, album, duration, cfg) {
        // Touch version so callers reactively re-evaluate on cache/override changes.
        void version
        const bKey = baseKey(title, artist, duration)
        if (manualOverrides[bKey]) return manualOverrides[bKey]
        const cKey = cacheKey(title, artist, album, duration, cfg)
        if (cache[cKey]) return cache[cKey]
        return null
    }

    function hasManualOverride(title, artist, duration) {
        void version
        return !!manualOverrides[baseKey(title, artist, duration)]
    }

    function isLoading(title, artist, album, duration, cfg) {
        void version
        return !!inFlightKeys[cacheKey(title, artist, album, duration, cfg)]
    }

    function _putCache(cKey, entry) {
        const next = Object.assign({}, cache)
        next[cKey] = entry
        cache = next
        version += 1
    }

    function _setInFlight(cKey, busy) {
        const next = Object.assign({}, inFlightKeys)
        if (busy) next[cKey] = true
        else delete next[cKey]
        inFlightKeys = next
        version += 1
    }

    function request(title, artist, album, duration, cfg, force) {
        const cleanTitle = String(title || "").trim()
        if (!cleanTitle) return
        const src = cfg?.source || "lrclib"
        const bKey = baseKey(title, artist, duration)
        if (!force && manualOverrides[bKey]) return
        const cKey = cacheKey(title, artist, album, duration, cfg)
        if (!force && (cache[cKey] || inFlightKeys[cKey])) return
        if (force) {
            const next = Object.assign({}, cache)
            delete next[cKey]
            cache = next
        }
        if (src === "local") {
            const folder = String(cfg?.folder || "").trim()
            if (!folder) {
                _putCache(cKey, { status: "empty", message: "Choose a lyrics folder in Settings", provider: "local", syncedLyrics: "", plainLyrics: "", manual: false })
                return
            }
            const dir = folder.replace(/[\\/]+$/, "")
            for (const name of localFileNames(title, artist)) {
                const path = dir + "/" + name
                if (!FileStore.exists(path)) continue
                const raw = FileStore.read(path)
                if (raw) {
                    const hasTiming = /\[\d+:\d+(?:\.\d+)?\]/.test(raw)
                    _putCache(cKey, {
                        status: "found",
                        provider: "local",
                        providerLabel: "Local",
                        syncedLyrics: hasTiming ? raw : "",
                        plainLyrics: hasTiming ? "" : raw,
                        instrumental: false,
                        manual: false
                    })
                    return
                }
            }
            _putCache(cKey, { status: "empty", message: "No local lyrics found", provider: "local", syncedLyrics: "", plainLyrics: "", manual: false })
            return
        }
        if (!String(artist || "").trim()) return
        const list = src === "cached" ? ["lrclib"] : enabledProviders(cfg)
        _setInFlight(cKey, true)
        queue = queue.filter(j => j.cKey !== cKey).concat([{
            cKey: cKey,
            bKey: bKey,
            title: cleanTitle,
            artist: String(artist || "").trim(),
            album: String(album || "").trim(),
            duration: Math.round(duration || 0),
            providers: list.join(","),
            fallback: src !== "cached" && cfg?.fallback !== false,
            allowPlain: cfg?.allowPlain !== false,
            cachedOnly: src === "cached"
        }])
        _pump()
    }

    function _pump() {
        if (fetchProc.running || activeJob || !queue.length) return
        const job = queue[0]
        queue = queue.slice(1)
        activeJob = job
        const args = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", fetchScript,
            "-Mode", "fetch",
            "-Title", job.title,
            "-Artist", job.artist,
            "-Album", job.album,
            "-Duration", String(job.duration),
            "-Providers", job.providers,
            "-Version", clientVersion
        ]
        if (job.fallback) args.push("-Fallback")
        if (job.allowPlain) args.push("-AllowPlain")
        if (job.cachedOnly) args.push("-CachedOnly")
        fetchProc.command = args
        if (typeof fetchProc.run === "function") fetchProc.run()
        else if (typeof fetchProc.start === "function") fetchProc.start()
    }

    function _finishJob(data, failed) {
        const job = activeJob
        activeJob = null
        if (job) {
            _setInFlight(job.cKey, false)
            if (failed || !data || typeof data !== "object" || !data.ok) {
                _putCache(job.cKey, {
                    status: "error",
                    message: failed ? "Lyrics lookup failed" : "Lyrics unavailable",
                    provider: "",
                    providerLabel: "",
                    syncedLyrics: "",
                    plainLyrics: "",
                    manual: false
                })
            } else if (data.status === "found" && data.entry) {
                _putCache(job.cKey, Object.assign({ status: "found", manual: false }, data.entry))
            } else if (data.status === "instrumental" && data.entry) {
                _putCache(job.cKey, Object.assign({ status: "instrumental", message: "Instrumental", manual: false }, data.entry))
            } else {
                // Negative cache: remember misses until song changes or user re-searches.
                _putCache(job.cKey, {
                    status: "empty",
                    message: "No lyrics found",
                    provider: "",
                    providerLabel: "",
                    syncedLyrics: "",
                    plainLyrics: "",
                    manual: false
                })
            }
        }
        _pump()
    }

    function runSearch(queryTitle, queryArtist, duration, cfg, targetBaseKey) {
        const qt = String(queryTitle || "").trim()
        const qa = String(queryArtist || "").trim()
        if (!qt && !qa) return
        if (searchProc.running && typeof searchProc.kill === "function") {
            try { searchProc.kill() } catch (_) {}
        }
        searching = true
        searchError = ""
        searchResults = []
        searchTargetKey = targetBaseKey || ""
        const src = cfg?.source || "lrclib"
        const list = src === "cached" ? ["lrclib"] : enabledProviders(cfg)
        const args = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", fetchScript,
            "-Mode", "search",
            "-Title", qt,
            "-Artist", qa,
            "-Duration", String(Math.round(duration || 0)),
            "-Providers", list.join(","),
            "-Fallback",
            "-AllowPlain",
            "-Version", clientVersion
        ]
        if (src === "cached") args.push("-CachedOnly")
        searchProc.command = args
        if (typeof searchProc.run === "function") searchProc.run()
        else if (typeof searchProc.start === "function") searchProc.start()
    }

    function applyManualCandidate(targetBaseKey, cand) {
        if (!targetBaseKey || !cand) return
        const next = Object.assign({}, manualOverrides)
        next[targetBaseKey] = Object.assign({}, cand, {
            status: cand.instrumental && !cand.syncedLyrics && !cand.plainLyrics ? "instrumental" : "found",
            manual: true
        })
        manualOverrides = next
        version += 1
    }

    function clearManual(targetBaseKey, cKey) {
        if (targetBaseKey && manualOverrides[targetBaseKey]) {
            const nextM = Object.assign({}, manualOverrides)
            delete nextM[targetBaseKey]
            manualOverrides = nextM
        }
        if (cKey && cache[cKey]) {
            const nextC = Object.assign({}, cache)
            delete nextC[cKey]
            cache = nextC
        }
        version += 1
    }

    readonly property Process fetchProc: Process {
        id: fetchProc
        format: "json"
        timeout: 22000
        onFinished: store._finishJob(data, false)
        onFailed: store._finishJob(null, true)
    }

    readonly property Process searchProc: Process {
        id: searchProc
        format: "json"
        timeout: 22000
        onFinished: {
            store.searching = false
            if (data && data.ok && Array.isArray(data.candidates)) {
                store.searchResults = data.candidates
                store.searchError = data.candidates.length ? "" : "No matches found"
            } else {
                store.searchResults = []
                store.searchError = "Search failed"
            }
        }
        onFailed: {
            store.searching = false
            store.searchResults = []
            store.searchError = "Search timed out"
        }
    }
}
