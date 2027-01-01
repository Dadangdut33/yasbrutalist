pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Common

// Shared rich multi-type clipboard store across all bars, compact popups, and Clipboard+ Workspace.
// Captures Windows Images (PNG thumbnails), Files (Explorer drops), Colors, Links, Code, and Text.
QtObject {
    id: store

    readonly property DataFolder dataFolder: DataFolder {}
    readonly property string path: dataFolder.file("clipboard.json")
    readonly property string payloadPath: dataFolder.file("clipboard-copy-payload.json")
    readonly property string imageDir: {
        const clean = String(path).replace(/^file:\/\/\//, "")
        const idx = Math.max(clean.lastIndexOf("/"), clean.lastIndexOf("\\"))
        return (idx >= 0 ? clean.slice(0, idx) : clean) + "/images"
    }
    readonly property string bridgeScript: decodeURIComponent(Qt.resolvedUrl("clipboard_bridge.ps1").toString().replace("file:///", ""))

    readonly property var categories: [
        { id: "all", label: "All", icon: "\uf0e2", tone: "accent" },
        { id: "text", label: "Text", icon: "\ue8a5", tone: "face" },
        { id: "image", label: "Image", icon: "\ue91b", tone: "pink" },
        { id: "color", label: "Color", icon: "\ue790", tone: "yellow" },
        { id: "link", label: "Link", icon: "\ue71b", tone: "sky" },
        { id: "code", label: "Code", icon: "\ue943", tone: "purple" },
        { id: "files", label: "Files", icon: "\ue8b7", tone: "teal" }
    ]

    readonly property var emojiGroups: [
        { id: "smileys", icon: "😀", label: "Smileys", items: [
            ["😀","grin happy"],["😂","joy laugh lol"],["🥹","tears touched"],["😊","blush smile"],["😍","heart eyes love"],
            ["🥰","smiling hearts"],["😎","cool sunglasses"],["🤩","star struck"],["🤔","thinking hmm"],["🤨","raised eyebrow"],
            ["😐","neutral"],["😏","smirk"],["🙄","eye roll"],["😴","sleep zzz"],["🤯","mind blown explode"],
            ["🥳","party celebrate"],["🥺","pleading puppy"],["😢","cry sad"],["😭","sob loud cry"],["😤","triumph huff"],
            ["😡","angry mad"],["🤬","swear curse"],["😱","scream shock"],["🥵","hot sweat"],["🥶","cold freeze"],
            ["🫠","melting"],["🫡","salute"],["🤫","shush quiet"],["🤭","giggle hand"],["🤡","clown"],["👻","ghost"],["💀","skull dead"]
        ]},
        { id: "gestures", icon: "👍", label: "Gestures", items: [
            ["👍","thumbs up yes ok"],["👎","thumbs down no"],["👏","clap applause"],["🙌","raised hands hooray"],["🙏","pray please thanks"],
            ["🤝","handshake deal"],["👌","ok hand"],["✌️","peace victory"],["🤞","crossed fingers luck"],["🤟","love you"],
            ["🤘","rock metal"],["🤙","call me shaka"],["👋","wave hello bye"],["💪","muscle strong flex"],["👀","eyes look"],
            ["🫶","heart hands"],["🫰","finger heart"],["✍️","writing"],["🫵","pointing you"],["🧠","brain smart"]
        ]},
        { id: "hearts", icon: "❤️", label: "Hearts & Vibes", items: [
            ["❤️","red heart love"],["🧡","orange heart"],["💛","yellow heart"],["💚","green heart"],["🩵","light blue heart"],
            ["💙","blue heart"],["💜","purple heart"],["🖤","black heart"],["🤍","white heart"],["🩷","pink heart"],
            ["💔","broken heart"],["💖","sparkling heart"],["🔥","fire lit hot"],["✨","sparkles magic"],["⭐","star"],
            ["🌟","glowing star"],["💫","dizzy star"],["⚡","zap lightning fast"],["💥","boom collision"],["🎉","tada confetti party"],
            ["🎊","confetti ball"],["🏆","trophy win"],["🎯","target bullseye"],["💯","100 hundred"]
        ]},
        { id: "tech", icon: "💻", label: "Work & Tech", items: [
            ["💻","laptop computer code"],["🖥️","desktop monitor"],["⌨️","keyboard"],["🖱️","mouse"],["📱","phone mobile"],
            ["📷","camera photo"],["🎧","headphones music"],["🎵","music note"],["🎬","clapper movie"],["🎮","game controller"],
            ["🚀","rocket launch ship"],["⚙️","gear settings"],["🔧","wrench tool fix"],["🔨","hammer build"],["📦","package box"],
            ["📁","folder files"],["📄","document page"],["📝","memo note edit"],["📋","clipboard paste"],["📌","pushpin pin"],
            ["🔒","lock secure"],["🔑","key password"],["🔍","search magnifying"],["💡","bulb idea"],["🔔","bell notify"],["⏰","alarm clock"]
        ]},
        { id: "nature", icon: "🌿", label: "Nature", items: [
            ["☀️","sun sunny"],["🌤️","partly cloudy"],["☁️","cloud"],["🌧️","rain"],["⛈️","thunderstorm"],
            ["❄️","snow cold"],["🌈","rainbow"],["🌙","crescent moon night"],["🌸","cherry blossom sakura"],["🌺","hibiscus"],
            ["🌻","sunflower"],["🌿","herb leaf"],["🍀","four leaf clover luck"],["🌲","evergreen tree"],["🌊","ocean wave"],
            ["🐱","cat"],["🐶","dog"],["🦊","fox"],["🐼","panda"],["🦋","butterfly"],["🐝","bee"],["🐙","octopus"]
        ]},
        { id: "food", icon: "☕", label: "Food & Drink", items: [
            ["☕","coffee espresso"],["🍵","tea matcha"],["🧋","boba bubble tea"],["🍺","beer"],["🍷","wine"],
            ["🍕","pizza"],["🍔","burger"],["🍟","fries"],["🍜","ramen noodles"],["🍣","sushi"],
            ["🌮","taco"],["🍩","donut"],["🍪","cookie"],["🍰","cake"],["🍫","chocolate"],["🍓","strawberry"],["🍑","peach"],["🥑","avocado"]
        ]},
        { id: "symbols", icon: "✅", label: "Symbols", items: [
            ["✅","check mark done ok"],["❌","cross x cancel"],["⚠️","warning alert"],["ℹ️","info"],["❓","question"],
            ["❗","exclamation"],["➕","plus add"],["➖","minus"],["➡️","arrow right"],["⬅️","arrow left"],
            ["⬆️","arrow up"],["⬇️","arrow down"],["🔄","refresh reload"],["♾️","infinity"],["©️","copyright"],["™️","trademark"]
        ]}
    ]

    property var entries: []
    property var recentEmojis: ["🔥", "✨", "👍", "❤️", "😂", "🚀", "✅", "🎉"]
    property int maxItems: 100
    property int maxAgeDays: 0
    property int maxTextKb: 256
    property int maxImageMb: 10
    property int maxPinned: 100
    property int pasteDelayMs: 50
    property var fastPasteHandler: null
    property bool paused: false
    property bool autoCapture: true

    function applyConfig(cfg) {
        if (!cfg) return
        if (cfg.maxItems !== undefined && maxItems !== cfg.maxItems) maxItems = cfg.maxItems
        if (cfg.maxAgeDays !== undefined && maxAgeDays !== cfg.maxAgeDays) maxAgeDays = cfg.maxAgeDays
        if (cfg.maxTextKb !== undefined && maxTextKb !== cfg.maxTextKb) maxTextKb = cfg.maxTextKb
        if (cfg.maxImageMb !== undefined && maxImageMb !== cfg.maxImageMb) maxImageMb = cfg.maxImageMb
        if (cfg.pasteDelayMs !== undefined && pasteDelayMs !== cfg.pasteDelayMs) pasteDelayMs = cfg.pasteDelayMs
        if (cfg.autoCapture !== undefined && autoCapture !== cfg.autoCapture) autoCapture = !!cfg.autoCapture
    }
    property string lastSeen: ""
    property int lastSeq: -1
    property string lastCopiedUid: ""
    property var pollerOwner: null

    readonly property int count: entries.length
    readonly property var pinnedEntries: entries.filter(e => !!e.pinned)
    readonly property int pinnedCount: pinnedEntries.length
    readonly property var countsByType: {
        const counts = { all: entries.length, text: 0, image: 0, color: 0, link: 0, code: 0, files: 0 }
        for (let i = 0; i < entries.length; ++i) {
            const t = entries[i].type || "text"
            if (counts[t] !== undefined) counts[t] += 1
            else counts.text += 1
        }
        return counts
    }

    onMaxItemsChanged: { entries = _trim(entries); save() }
    onMaxAgeDaysChanged: { entries = _trim(entries); save() }

    function recordEmojiUse(ch) {
        if (!ch) return
        const next = [ch].concat((recentEmojis ?? []).filter(e => e !== ch)).slice(0, 24)
        recentEmojis = next
        save()
    }

    function claimPoller(owner) {
        if (!pollerOwner) pollerOwner = owner
    }
    function releasePoller(owner) {
        if (pollerOwner === owner) pollerOwner = null
    }

    function categoryMeta(typeId) {
        return categories.find(c => c.id === typeId) ?? categories[1]
    }

    function formatBadgeCount(n) {
        return n > 99 ? "99+" : String(n)
    }

    function parseColorHex(raw) {
        const s = String(raw ?? "").trim()
        if (/^#[0-9a-fA-F]{6}$/.test(s)) return s.toLowerCase()
        if (/^#[0-9a-fA-F]{3}$/.test(s)) {
            return "#" + s[1] + s[1] + s[2] + s[2] + s[3] + s[3]
        }
        if (/^#[0-9a-fA-F]{8}$/.test(s)) return s.slice(0, 7).toLowerCase()
        const rgb = s.match(/^rgba?\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})(?:\s*,\s*[\d.]+)?\s*\)$/i)
        if (rgb) {
            const hex = v => Math.max(0, Math.min(255, parseInt(v, 10))).toString(16).padStart(2, "0")
            return "#" + hex(rgb[1]) + hex(rgb[2]) + hex(rgb[3])
        }
        const hsl = s.match(/^hsla?\(\s*(\d{1,3})\s*,\s*(\d{1,3})%\s*,\s*(\d{1,3})%(?:\s*,\s*[\d.]+)?\s*\)$/i)
        if (hsl) {
            const h = (parseInt(hsl[1], 10) % 360) / 360
            const sat = Math.max(0, Math.min(100, parseInt(hsl[2], 10))) / 100
            const l = Math.max(0, Math.min(100, parseInt(hsl[3], 10))) / 100
            const hue2rgb = (p, q, t) => {
                if (t < 0) t += 1; if (t > 1) t -= 1
                if (t < 1/6) return p + (q - p) * 6 * t
                if (t < 1/2) return q
                if (t < 2/3) return p + (q - p) * (2/3 - t) * 6
                return p
            }
            const q = l < 0.5 ? l * (1 + sat) : l + sat - l * sat
            const p = 2 * l - q
            const toHex = c => Math.round(Math.max(0, Math.min(1, c)) * 255).toString(16).padStart(2, "0")
            return "#" + toHex(hue2rgb(p, q, h + 1/3)) + toHex(hue2rgb(p, q, h)) + toHex(hue2rgb(p, q, h - 1/3))
        }
        return ""
    }

    function classifyText(text) {
        const s = String(text ?? "").trim()
        if (!s) return { type: "text", colorHex: "" }

        // 1. Color strings (#RRGGBB, #RGB, rgb(), hsl())
        const colorHex = parseColorHex(s)
        if (colorHex) return { type: "color", colorHex: colorHex }

        // 2. Links / URLs
        if (/^(https?:\/\/|ftp:\/\/|mailto:|www\.)\S+$/i.test(s) && !s.includes("\n"))
            return { type: "link", colorHex: "" }

        // 3. Local Windows file paths (single or newline-separated)
        if (!s.includes("http") && /^([A-Za-z]:\\[^\r\n<>|?*"]+[\r\n]*)+$/.test(s))
            return { type: "files", colorHex: "" }

        // 4. Code snippets (syntax patterns, braces, declarations, markup, shell/SQL)
        const lines = s.split(/\r?\n/)
        const hasCodeKeyword = /\b(function|const|let|var|import|export|class|def|return|async|await|public|private|struct|enum|SELECT|FROM|WHERE|CREATE|INSERT|layer-rule|pragma|property)\b/.test(s)
        const hasBraces = /\{[\s\S]*\}/.test(s) && (lines.length >= 2 || /[:;=]/.test(s))
        const hasArrowOrTag = /=>|::|!==|===|<\/[a-zA-Z][\w-]*>|^\s*#include\b|^\s*\$[A-Za-z_]/m.test(s)
        if (hasBraces || hasArrowOrTag || (hasCodeKeyword && (lines.length >= 2 || /[();=]/.test(s))))
            return { type: "code", colorHex: "" }

        return { type: "text", colorHex: "" }
    }

    function _sort(list) {
        const pinned = list.filter(e => !!e.pinned).sort((a, b) => (b.created ?? 0) - (a.created ?? 0))
        const rest = list.filter(e => !e.pinned).sort((a, b) => (b.created ?? 0) - (a.created ?? 0))
        return pinned.concat(rest)
    }

    function _trim(list) {
        const pinned = list.filter(e => !!e.pinned).slice(0, Math.max(10, maxPinned))
        const restLimit = Math.max(5, maxItems)
        const cutoff = maxAgeDays > 0 ? (Date.now() - maxAgeDays * 86400000) : 0
        const rest = list.filter(e => !e.pinned && (cutoff === 0 || (e.created ?? Date.now()) >= cutoff)).slice(0, restLimit)
        return pinned.concat(rest)
    }

    function save() {
        FileStore.write(path, JSON.stringify({ version: 3, entries: entries, recentEmojis: recentEmojis }, null, 2))
    }

    function _normalizeEntry(e) {
        if (!e || typeof e !== "object") return null
        let type = e.type === "emoji" ? "text" : (e.type || "")
        let colorHex = e.colorHex || ""
        if (!type || (type === "text" && !colorHex)) {
            const info = classifyText(e.text ?? "")
            if (!type || type === "text") {
                type = info.type
                colorHex = info.colorHex
            }
        }
        return {
            uid: e.uid || (Date.now().toString(36) + Math.random().toString(36).slice(2, 7)),
            type: type || "text",
            text: String(e.text ?? ""),
            imagePath: String(e.imagePath ?? ""),
            imageWidth: Number(e.imageWidth ?? 0),
            imageHeight: Number(e.imageHeight ?? 0),
            sizeBytes: Number(e.sizeBytes ?? 0),
            files: Array.isArray(e.files) ? e.files : [],
            colorHex: colorHex,
            hash: String(e.hash ?? ""),
            created: Number(e.created ?? Date.now()),
            pinned: !!e.pinned
        }
    }

    function record(text) {
        if (typeof text !== "string" || text.trim() === "") return false
        if (text.length > Math.max(16, maxTextKb) * 1024) return false
        if (text === lastSeen) return false
        lastSeen = text
        const info = classifyText(text)
        const filesList = info.type === "files"
            ? text.split(/\r?\n/).map(s => s.trim()).filter(Boolean)
            : []
        return recordRich({
            type: info.type,
            text: text,
            colorHex: info.colorHex,
            files: filesList
        })
    }

    function recordRich(raw) {
        if (!raw) return false
        const norm = _normalizeEntry(raw)
        if (!norm) return false
        if (norm.type === "image" && !norm.imagePath) return false
        if (norm.type !== "image" && norm.type !== "files" && !norm.text.trim()) return false

        const now = Date.now()
        const matchFn = e => {
            if (norm.type === "image" && norm.hash && e.hash) return e.hash === norm.hash
            if (norm.type === "files" && norm.files.length && Array.isArray(e.files))
                return e.files.join("|") === norm.files.join("|")
            return e.type === norm.type && e.text === norm.text
        }
        const existing = entries.find(matchFn)
        let next = entries.filter(e => !matchFn(e))
        next.unshift(Object.assign({}, norm, {
            uid: existing?.uid ?? (now.toString(36) + Math.random().toString(36).slice(2, 7)),
            created: now,
            pinned: !!existing?.pinned
        }))
        entries = _trim(_sort(next))
        save()
        return true
    }

    function togglePin(uid) {
        entries = _trim(_sort(entries.map(e => e.uid === uid ? Object.assign({}, e, { pinned: !e.pinned }) : e)))
        save()
    }

    function remove(uid) {
        entries = entries.filter(e => e.uid !== uid)
        save()
    }

    function clearUnpinned() {
        entries = entries.filter(e => !!e.pinned)
        save()
    }

    function clearAll() {
        entries = []
        save()
    }

    property bool pastePending: false

    property bool notifyCopy: false
    property string pendingCopyId: ""
    readonly property Timer copyTimeout: Timer {
        interval: 6000
        onTriggered: { store.pendingCopyId = ""; store.copyResult(null) }
    }
    function finishFastCopy(msg) {
        if (msg.seq !== pendingCopyId) return
        copyTimeout.stop()
        pendingCopyId = ""
        copyResult({ok: msg.ok, seq: msg.clipSeq, pasted: msg.pasted})
    }

    function copyEntry(entry, destination, paste, acknowledge) {
        if (!entry || pendingCopyId || copyRunner.running) return false
        notifyCopy = !!acknowledge
        const kind = entry.type || "text"
        const target = paste && destination > 0 ? destination : 0
        if (kind !== "image" && kind !== "files" && entry.text && typeof fastPasteHandler === "function") {
            pastePending = !!paste
            const request = fastPasteHandler(entry.text, target, pasteDelayMs, !!paste)
            if (request) {
                pendingCopyId = request
                copyTimeout.restart()
                lastCopiedUid = entry.uid || ""
                lastSeen = entry.text || ""
                return true
            }
            pastePending = false
        }
        if (!FileStore.write(payloadPath, JSON.stringify({
            type: kind,
            text: entry.text || "",
            imagePath: entry.imagePath || "",
            files: entry.files || []
        }))) return false
        lastCopiedUid = entry.uid || ""
        if (kind !== "image" && kind !== "files") lastSeen = entry.text || ""
        pastePending = !!paste
        copyRunner.command = [
            "powershell.exe", "-STA", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", bridgeScript, "-Action", "copy", "-PayloadFile", payloadPath,
            "-PasteDelayMs", String(Math.max(0, Math.min(1000, pasteDelayMs))),
            "-PasteTo", String(target)
        ]
        copyRunner.run()
        return true
    }

    function copyResult(data) {
        if (typeof data?.seq === "number") lastSeq = data.seq
        if (!data?.ok)
            Notifier.toast("Clipboard+", "Could not put this item on the clipboard.")
        else if (pastePending && !data.pasted)
            Notifier.toast("Clipboard+", "Couldn’t paste into the original window. Check its focus and permissions.")
        else if (!pastePending && notifyCopy)
            Notifier.toast("Clipboard+", "Copied to clipboard.")
        notifyCopy = false
        pastePending = false
    }

    function openTarget(target) {
        if (!target || openRunner.running) return
        openRunner.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", bridgeScript, "-Action", "open", "-Target", String(target)
        ]
        if (typeof openRunner.run === "function") openRunner.run()
        else if (typeof openRunner.start === "function") openRunner.start()
    }

    function _handleCapturePayload(data) {
        if (!data || typeof data !== "object" || !data.ok) return
        if (typeof data.seq === "number") store.lastSeq = data.seq
        if (!data.changed || store.paused || !store.autoCapture) return
        if (data.type === "image" && data.imagePath) {
            store.recordRich({
                type: "image",
                text: data.text || "Image",
                imagePath: data.imagePath,
                imageWidth: data.imageWidth || 0,
                imageHeight: data.imageHeight || 0,
                sizeBytes: data.sizeBytes || 0,
                hash: data.hash || ""
            })
        } else if (data.type === "files" && Array.isArray(data.files) && data.files.length > 0) {
            store.recordRich({
                type: "files",
                text: data.text || (data.files.length + " file(s)"),
                files: data.files
            })
        } else if (data.text) {
            store.record(data.text)
        }
    }

    property bool shuttingDown: false
    readonly property bool wantWatcher: !shuttingDown && !paused && autoCapture && pollerOwner !== null
    onWantWatcherChanged: syncWatcher()
    onMaxImageMbChanged: {
        if (watchRunner.running) {
            watchRunner.kill()
            if (wantWatcher) watchRetry.restart()
        }
    }

    function stopWatcher() {
        shuttingDown = true
        watchRetry.stop()
        if (watchRunner.running) watchRunner.kill()
    }

    function syncWatcher() {
        if (wantWatcher) {
            startWatcher()
        } else {
            watchRetry.stop()
            if (watchRunner.running) watchRunner.kill()
        }
    }

    function startWatcher() {
        if (!wantWatcher || watchRunner.running) return
        watchRunner.command = [
            "powershell.exe", "-STA", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", bridgeScript, "-Action", "watch", "-LastSeq", String(lastSeq), "-ImageDir", imageDir,
            "-MaxImageMb", String(Math.max(1, maxImageMb))
        ]
        if (typeof watchRunner.run === "function") watchRunner.run()
        else if (typeof watchRunner.start === "function") watchRunner.start()
    }

    function pollWindowsClipboard() {
        if (paused || !autoCapture || pollRunner.running) return
        // Event-driven watcher already captures clipboard changes in real time;
        // only run a one-shot capture on explicit refresh (lastSeq < 0) or if watcher is down.
        if (watchRunner.running && lastSeq >= 0) return
        pollRunner.command = [
            "powershell.exe", "-STA", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", bridgeScript, "-Action", "capture", "-LastSeq", String(lastSeq), "-ImageDir", imageDir,
            "-MaxImageMb", String(Math.max(1, maxImageMb))
        ]
        if (typeof pollRunner.run === "function") pollRunner.run()
        else if (typeof pollRunner.start === "function") pollRunner.start()
    }

    readonly property Process watchRunner: Process {
        id: watchRunner
        format: "lines"
        timeout: 0
        onReceived: line => {
            const text = String(line ?? "").trim()
            if (!text.startsWith("{")) return
            try { store._handleCapturePayload(JSON.parse(text)) } catch (_) {}
        }
        onFinished: if (store.wantWatcher) store.watchRetry.restart()
        onFailed: if (store.wantWatcher) store.watchRetry.restart()
    }

    readonly property Timer watchRetry: Timer {
        id: watchRetry
        interval: 10000
        onTriggered: store.startWatcher()
    }

    readonly property Process pollRunner: Process {
        id: pollRunner
        format: "json"
        timeout: 6000
        onFinished: store._handleCapturePayload(data)
    }

    readonly property Process copyRunner: Process {
        id: copyRunner
        format: "json"
        timeout: 6000
        onFinished: store.copyResult(data)
        onFailed: store.copyResult(null)
    }

    readonly property Process openRunner: Process {
        id: openRunner
        format: "json"
        timeout: 6000
    }

    function load() {
        try {
            const raw = FileStore.read(path)
            if (!raw) return
            const parsed = JSON.parse(raw)
            if (Array.isArray(parsed.recentEmojis) && parsed.recentEmojis.length)
                recentEmojis = parsed.recentEmojis
            if (Array.isArray(parsed.entries)) {
                entries = _trim(_sort(parsed.entries.map(_normalizeEntry).filter(Boolean)))
                const firstText = entries.find(e => e.type !== "image" && e.type !== "files")
                if (firstText) lastSeen = firstText.text
            }
        } catch (_) {}
    }

    Component.onCompleted: {
        load()
        syncWatcher()
    }
}
