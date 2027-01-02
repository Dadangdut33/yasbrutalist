pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Common

// Shared persistent lyrics cache (found/instrumental + manual selections),
// session-only negative-result tracker, and multi-provider priority fetcher
// (LRCLIB -> NetEase -> PetitLyrics -> Kugou).
QtObject {
    id: store

    readonly property DataFolder dataFolder: DataFolder {}
    readonly property string cachePath: dataFolder.file("lyrics-cache.json")
    readonly property string displayCachePath: String(FileStore.resolve(cachePath) || cachePath || "").replace(/^file:\/\/\//, "").replace(/\//g, "\\")
    readonly property string fetchScript: decodeURIComponent(Qt.resolvedUrl("lyrics_fetch.ps1").toString().replace("file:///", ""))
    readonly property string clientVersion: {
        try { return JSON.parse(FileStore.read(Qt.resolvedUrl("../../manifest.json"))).shellVersion || "1.0" }
        catch (_) { return "1.0" }
    }
    readonly property var validProviders: ["lrclib", "netease", "petitlyrics", "kugou", "local"]

    // null follows the saved preference. Empty strings explicitly select Auto / Follow.
    property var runtimeMedia: null
    property var runtimeLyrics: null
    property var runtimeMediaRule: null
    property var runtimeLyricsRule: null
    // Active / recently seen Windows media apps reported by NowPlaying sessions.
    property var seenApps: []
    function rememberSession(player) {
        if (!player || !player.available) return
        const name = String(player.appName || "").trim()
        const proc = String(player.process || "").trim()
        const appId = String(player.appId || "").trim()
        const label = name || proc.replace(/\.exe$/i, "") || appId
        if (!label) return
        const key = (proc || label).toLowerCase().replace(/\.exe$/, "")
        const next = seenApps.slice()
        const idx = next.findIndex(e => e.key === key)
        const entry = {
            key: key,
            id: name || proc.replace(/\.exe$/i, "") || appId,
            label: label,
            process: proc,
            appId: appId,
            playing: !!player.playing
        }
        if (idx >= 0) next[idx] = entry
        else next.unshift(entry)
        seenApps = next.slice(0, 16)
    }
    property var offsets: ({})
    function adjust(key, ms) {
        if (!key) return
        const next = Object.assign({}, offsets)
        const value = Math.max(-30000, Math.min(30000, Math.round(ms)))
        if (value) next[key] = value
        else delete next[key]
        offsets = next
        saveCache()
    }
    function romanized(entry, at) {
        if (!entry?.romanizedLyrics) return ""
        const line = parseLyrics(entry.romanizedLyrics).find(line => Math.abs(line.at - at) < 0.25)
        return line?.value ?? ""
    }
    property int version: 0
    property var cache: ({})
    property var manualOverrides: ({})
    property var inFlightKeys: ({})
    property var queue: []
    property var activeJob: null
    property int cacheSizeBytes: 0

    property bool searching: false
    // Session only. A result can be retried from another player surface without
    // mixing providers, queries or candidates between tracks.
    property var searches: []
    property int activeCacheLimit: 30
    function searchFor(key) { return searches.find(s => s.key === key) }
    function rememberSearch(entry) {
        const cap = Number(activeCacheLimit)
        const next = [entry].concat(searches.filter(s => s.key !== entry.key))
        searches = (cap > 0) ? next.slice(0, cap) : next
    }
    function finishSearch(data, error) {
        const entry = searchFor(searchTargetKey)
        if (entry) {
            const results = data?.ok ? Array.from(data.candidates ?? []) : []
            rememberSearch(Object.assign({}, entry, {results, error: error ||
                (!data?.ok ? "Search failed" : results.length ? "" : "No matches found")}))
        }
        searching = false
        searchTargetKey = ""
    }
    property string searchTargetKey: ""

    readonly property int cacheCount: {
        void version
        let n = 0
        for (const k in cache) {
            if (_isPersistentEntry(cache[k])) n += 1
        }
        return n
    }
    readonly property int manualCount: {
        void version
        let n = 0
        for (const k in manualOverrides) {
            if (_isPersistentEntry(manualOverrides[k])) n += 1
        }
        return n
    }
    readonly property int sessionCount: {
        void version
        return Object.keys(cache).length + Object.keys(manualOverrides).length
    }
    readonly property string cacheSizeLabel: {
        if (cacheCount === 0 && manualCount === 0 && !Object.keys(offsets).length) return "0 B"
        return _formatBytes(cacheSizeBytes)
    }

    function providerLabel(id) {
        return ({
            auto: "Auto",
            lrclib: "LRCLIB",
            netease: "NetEase",
            petitlyrics: "PetitLyrics",
            kugou: "Kugou",
            local: "Local",
            manual: "Manual"
        })[id] ?? String(id || "")
    }

    function _isValidProvider(id) {
        return validProviders.indexOf(String(id || "")) >= 0
    }

    function _isPersistentEntry(entry) {
        if (!entry || typeof entry !== "object") return false
        if (entry.provider === "local") return false
        return entry.status === "found" || entry.status === "instrumental"
    }

    function _utf8Bytes(str) {
        const s = String(str || "")
        let bytes = 0
        for (let i = 0; i < s.length; ++i) {
            const c = s.charCodeAt(i)
            if (c < 0x80) bytes += 1
            else if (c < 0x800) bytes += 2
            else if (c >= 0xd800 && c <= 0xdbff && i + 1 < s.length) {
                bytes += 4
                i += 1
            } else bytes += 3
        }
        return bytes
    }

    function _formatBytes(bytes) {
        const n = Math.max(0, Number(bytes) || 0)
        if (n < 1024) return n + " B"
        if (n < 1048576) return (n / 1024).toFixed(1) + " KB"
        return (n / 1048576).toFixed(2) + " MB"
    }

    function _buildDiskPayload() {
        const persistedEntries = {}
        for (const k in cache) {
            if (_isPersistentEntry(cache[k])) persistedEntries[k] = cache[k]
        }
        const persistedManual = {}
        for (const k in manualOverrides) {
            if (_isPersistentEntry(manualOverrides[k])) persistedManual[k] = manualOverrides[k]
        }
        return JSON.stringify({
            version: 1,
            entries: persistedEntries,
            offsets: offsets,
            manual: persistedManual
        })
    }

    function saveCache() {
        try {
            const payload = _buildDiskPayload()
            FileStore.write(cachePath, payload)
            cacheSizeBytes = _utf8Bytes(payload)
        } catch (_) {}
    }

    function loadCache() {
        try {
            const raw = FileStore.read(cachePath)
            if (!raw) {
                cacheSizeBytes = 0
                return
            }
            const parsed = JSON.parse(raw)
            if (!parsed || typeof parsed !== "object") return
            const nextEntries = {}
            if (parsed.entries && typeof parsed.entries === "object") {
                for (const k in parsed.entries) {
                    if (_isPersistentEntry(parsed.entries[k])) nextEntries[k] = parsed.entries[k]
                }
            }
            const nextManual = {}
            if (parsed.manual && typeof parsed.manual === "object") {
                for (const k in parsed.manual) {
                    if (_isPersistentEntry(parsed.manual[k])) nextManual[k] = parsed.manual[k]
                }
            }
            cache = nextEntries
            offsets = parsed.offsets ?? {}
            manualOverrides = nextManual
            cacheSizeBytes = _utf8Bytes(raw)
            version += 1
        } catch (_) {}
    }

    function clearCache() {
        offsets = ({})
        cache = ({})
        manualOverrides = ({})
        searches = []
        searchTargetKey = ""
        cacheSizeBytes = 0
        try {
            FileStore.write(cachePath, JSON.stringify({ version: 1, entries: {}, manual: {} }))
        } catch (_) {}
        version += 1
    }

    function baseKey(title, artist, duration) {
        return JSON.stringify([String(title || "").trim(), String(artist || "").trim(), Math.round(duration || 0)])
    }

    function enabledProviders(cfg) {
        const order = cfg?.providers && cfg.providers.length
            ? cfg.providers
            : ["lrclib", "netease", "petitlyrics", "kugou", "local"]
        const disabled = cfg?.disabledProviders && cfg.disabledProviders.length ? cfg.disabledProviders : []
        const active = []
        for (let i = 0; i < order.length; ++i) {
            const id = order[i]
            if (disabled.indexOf(id) < 0) active.push(id)
        }
        const list = active.length ? active : ["lrclib"]
        return cfg?.fallback === false ? [list[0]] : list
    }

    function cacheKey(title, artist, album, duration, cfg) {
        const list = enabledProviders(cfg)
        const usesLocal = list.indexOf("local") >= 0
        return JSON.stringify([
            baseKey(title, artist, duration),
            String(album || "").trim(),
            "priority",
            usesLocal ? String(cfg?.folder || "") : "",
            !!(cfg?.allowPlain !== false),
            list.join(",")
        ])
    }

    function tryLocalFile(title, artist, folder) {
        const cleanDir = String(folder || "").trim().replace(/[\\/]+$/, "")
        if (!cleanDir) return null
        for (const name of localFileNames(title, artist)) {
            const path = cleanDir + "/" + name
            if (!FileStore.exists(path)) continue
            const raw = FileStore.read(path)
            if (raw) {
                const hasTiming = /\[\d+:\d+(?:\.\d+)?\]/.test(raw)
                return {
                    status: "found",
                    provider: "local",
                    providerLabel: "Local",
                    syncedLyrics: hasTiming ? raw : "",
                    plainLyrics: hasTiming ? "" : raw,
                    instrumental: false,
                    manual: false
                }
            }
        }
        return null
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
        const bKey = baseKey(title, artist, duration)
        if (inFlightKeys["prov:" + bKey]) return true
        return !!inFlightKeys[cacheKey(title, artist, album, duration, cfg)]
    }

    function _putCache(cKey, entry, limit) {
        const cap = limit !== undefined ? Number(limit) : activeCacheLimit
        const stamped = Object.assign({ _ts: Date.now() }, entry)
        const next = Object.assign({}, cache)
        next[cKey] = stamped
        if (cap > 0) {
            // Evict oldest cached entries when exceeding user's configured limit
            const keys = Object.keys(next)
            if (keys.length > cap) {
                keys.sort((a, b) => (Number(next[a]?._ts) || 0) - (Number(next[b]?._ts) || 0))
                const dropCount = keys.length - cap
                for (let i = 0; i < dropCount; ++i) {
                    if (keys[i] !== cKey) delete next[keys[i]]
                }
            }
        }
        cache = next
        if (_isPersistentEntry(stamped)) saveCache()
        version += 1
    }

    function _putManual(bKey, entry) {
        const next = Object.assign({}, manualOverrides)
        next[bKey] = entry
        manualOverrides = next
        if (_isPersistentEntry(entry)) saveCache()
        version += 1
    }

    function _setInFlight(key, busy) {
        const next = Object.assign({}, inFlightKeys)
        if (busy) next[key] = true
        else delete next[key]
        inFlightKeys = next
        version += 1
    }

    function buildFetchArgs(job) {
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
        return args
    }

    function buildSearchArgs(queryTitle, queryArtist, duration, cfg, providerOverride) {
        const qt = String(queryTitle || "").trim()
        const qa = String(queryArtist || "").trim()
        const specific = _isValidProvider(providerOverride) && providerOverride !== "local" ? String(providerOverride) : ""
        const onlineList = enabledProviders(cfg).filter(p => p !== "local")
        const list = specific ? [specific] : (onlineList.length ? onlineList : ["lrclib"])
        const args = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", fetchScript,
            "-Mode", "search",
            "-Title", qt,
            "-Artist", qa,
            "-Duration", String(Math.round(duration || 0)),
            "-Providers", list.join(","),
            "-AllowPlain",
            "-Version", clientVersion
        ]
        if (!specific && cfg?.fallback !== false) args.push("-Fallback")
        return args
    }

    function request(title, artist, album, duration, cfg, force) {
        const cleanTitle = String(title || "").trim()
        if (!cleanTitle) return
        const cap = cfg?.searchCacheLimit !== undefined ? Number(cfg.searchCacheLimit) : 30
        activeCacheLimit = cap
        const bKey = baseKey(title, artist, duration)
        if (!force && manualOverrides[bKey]) return
        const cKey = cacheKey(title, artist, album, duration, cfg)
        if (!force && (cache[cKey] || inFlightKeys[cKey])) return
        if (force) {
            const next = Object.assign({}, cache)
            delete next[cKey]
            cache = next
        }
        const list = enabledProviders(cfg)
        const localIdx = list.indexOf("local")
        const onlineList = list.filter(p => p !== "local")
        // If Local LRC is #1 in priority (or the only enabled provider), check disk immediately
        if (localIdx === 0) {
            const hit = tryLocalFile(title, artist, cfg?.folder)
            if (hit) {
                _putCache(cKey, hit, cap)
                return
            }
            if (onlineList.length === 0 || cfg?.fallback === false) {
                const msg = String(cfg?.folder || "").trim() ? "No local lyrics found" : "Choose a lyrics folder in Settings"
                _putCache(cKey, { status: "empty", message: msg, provider: "local", syncedLyrics: "", plainLyrics: "", manual: false }, cap)
                return
            }
        }
        if (onlineList.length === 0 || !String(artist || "").trim()) return
        _setInFlight(cKey, true)
        queue = queue.filter(j => j.inFlightKey !== cKey).concat([{
            inFlightKey: cKey,
            cKey: cKey,
            bKey: bKey,
            title: cleanTitle,
            artist: String(artist || "").trim(),
            album: String(album || "").trim(),
            duration: Math.round(duration || 0),
            providers: onlineList.join(","),
            fallback: cfg?.fallback !== false,
            allowPlain: cfg?.allowPlain !== false,
            cachedOnly: false,
            localFallback: localIdx > 0 && cfg?.fallback !== false,
            folder: String(cfg?.folder || ""),
            cacheLimit: cap,
            isManualSwitch: false,
            providerId: ""
        }])
        _pump()
    }

    function fetchFromProvider(title, artist, album, duration, cfg, providerId, targetBaseKey) {
        const cleanTitle = String(title || "").trim()
        const pid = String(providerId || "")
        if (!cleanTitle || !_isValidProvider(pid)) return
        const bKey = targetBaseKey || baseKey(title, artist, duration)
        if (pid === "local") {
            const hit = tryLocalFile(title, artist, cfg?.folder)
            if (hit) {
                _putManual(bKey, Object.assign({}, hit, { manual: true, switchedProvider: "local" }))
            } else {
                const msg = String(cfg?.folder || "").trim() ? "No local lyrics found" : "Choose a lyrics folder in Settings"
                _putManual(bKey, { status: "empty", message: msg, provider: "local", providerLabel: "Local", syncedLyrics: "", plainLyrics: "", manual: true, switchedProvider: "local" })
            }
            return
        }
        const inFlightKey = "prov:" + bKey
        _setInFlight(inFlightKey, true)
        const job = {
            inFlightKey: inFlightKey,
            cKey: cacheKey(title, artist, album, duration, cfg),
            bKey: bKey,
            title: cleanTitle,
            artist: String(artist || "").trim(),
            album: String(album || "").trim(),
            duration: Math.round(duration || 0),
            providers: pid,
            fallback: false,
            allowPlain: cfg?.allowPlain !== false,
            cachedOnly: false,
            localFallback: false,
            folder: String(cfg?.folder || ""),
            cacheLimit: cfg?.searchCacheLimit !== undefined ? Number(cfg.searchCacheLimit) : activeCacheLimit,
            isManualSwitch: true,
            providerId: pid
        }
        // Put user-initiated provider switches ahead of background auto-fetches.
        queue = [job].concat(queue.filter(j => j.inFlightKey !== inFlightKey))
        _pump()
    }

    function _pump() {
        if (fetchProc.running || activeJob || !queue.length) return
        const job = queue[0]
        queue = queue.slice(1)
        activeJob = job
        fetchProc.command = buildFetchArgs(job)
        if (typeof fetchProc.run === "function") fetchProc.run()
        else if (typeof fetchProc.start === "function") fetchProc.start()
    }

    function _finishJob(data, failed) {
        const job = activeJob
        activeJob = null
        // A newer provider selection supersedes the response still in flight.
        if (job && !job.discard && !queue.some(next => next.inFlightKey === job.inFlightKey)) {
            _setInFlight(job.inFlightKey || job.cKey, false)
            const pLabel = providerLabel(job.providerId)
            if (failed || !data || typeof data !== "object" || !data.ok) {
                const errEntry = {
                    status: "error",
                    message: job.isManualSwitch ? ("Failed to fetch from " + pLabel) : (failed ? "Lyrics lookup failed" : "Lyrics unavailable"),
                    provider: job.isManualSwitch ? job.providerId : "",
                    providerLabel: job.isManualSwitch ? pLabel : "",
                    syncedLyrics: "",
                    plainLyrics: "",
                    manual: !!job.isManualSwitch,
                    switchedProvider: job.isManualSwitch ? job.providerId : ""
                }
                if (job.isManualSwitch) _putManual(job.bKey, errEntry)
                else _putCache(job.cKey, errEntry)
            } else if (data.status === "found" && data.entry) {
                const foundEntry = Object.assign({
                    status: "found",
                    manual: !!job.isManualSwitch,
                    switchedProvider: job.isManualSwitch ? job.providerId : ""
                }, data.entry)
                if (job.isManualSwitch) _putManual(job.bKey, foundEntry)
                else _putCache(job.cKey, foundEntry, job.cacheLimit)
            } else if (data.status === "instrumental" && data.entry) {
                const instEntry = Object.assign({
                    status: "instrumental",
                    message: "Instrumental",
                    manual: !!job.isManualSwitch,
                    switchedProvider: job.isManualSwitch ? job.providerId : ""
                }, data.entry)
                if (job.isManualSwitch) _putManual(job.bKey, instEntry)
                else _putCache(job.cKey, instEntry, job.cacheLimit)
            } else {
                // If Local LRC is ranked after online providers, check it before recording a miss.
                if (!job.isManualSwitch && job.localFallback) {
                    const localHit = tryLocalFile(job.title, job.artist, job.folder)
                    if (localHit) {
                        _putCache(job.cKey, localHit, job.cacheLimit)
                        _pump()
                        return
                    }
                }
                // Negative cache: keep misses in memory for the current session only.
                const emptyEntry = {
                    status: "empty",
                    message: job.isManualSwitch ? ("No lyrics found on " + pLabel) : "No lyrics found",
                    provider: job.isManualSwitch ? job.providerId : "",
                    providerLabel: job.isManualSwitch ? pLabel : "",
                    syncedLyrics: "",
                    plainLyrics: "",
                    manual: !!job.isManualSwitch,
                    switchedProvider: job.isManualSwitch ? job.providerId : ""
                }
                if (job.isManualSwitch) _putManual(job.bKey, emptyEntry)
                else _putCache(job.cKey, emptyEntry, job.cacheLimit)
            }
        }
        _pump()
    }

    function runSearch(queryTitle, queryArtist, duration, cfg, targetBaseKey, providerOverride) {
        const qt = String(queryTitle || "").trim()
        const qa = String(queryArtist || "").trim()
        if (!qt && !qa) return
        if (searching || !targetBaseKey) return
        const cap = cfg?.searchCacheLimit !== undefined ? Number(cfg.searchCacheLimit) : activeCacheLimit
        activeCacheLimit = cap
        searchTargetKey = targetBaseKey
        searching = true
        rememberSearch({key: targetBaseKey, title: qt, artist: qa, provider: providerOverride || "auto",
                        results: [], error: "", selected: -1})
        searchProc.command = buildSearchArgs(qt, qa, duration, cfg, providerOverride)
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
        saveCache()
        version += 1
    }

    function clearManual(targetBaseKey, cKey) {
        // Switching back to Auto must also discard late manual responses.
        const key = "prov:" + targetBaseKey
        if (activeJob?.inFlightKey === key) activeJob.discard = true
        queue = queue.filter(job => job.inFlightKey !== key)
        _setInFlight(key, false)
        let changed = false
        if (targetBaseKey && manualOverrides[targetBaseKey]) {
            const nextM = Object.assign({}, manualOverrides)
            delete nextM[targetBaseKey]
            manualOverrides = nextM
            changed = true
        }
        if (cKey && cache[cKey]) {
            const nextC = Object.assign({}, cache)
            delete nextC[cKey]
            cache = nextC
            changed = true
        }
        if (changed) saveCache()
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
        onFinished: store.finishSearch(data, "")
        onFailed: store.finishSearch(null, "Search timed out")
    }

    readonly property Connections quitWatcher: Connections {
        target: Qt.application
        function onAboutToQuit() {
            for (const p of [store.fetchProc, store.searchProc]) {
                if (p && p.running) {
                    try {
                        if (typeof p.kill === "function") p.kill()
                        else if (typeof p.stop === "function") p.stop()
                    } catch (_) {}
                }
            }
        }
    }

    Component.onCompleted: loadCache()
}
