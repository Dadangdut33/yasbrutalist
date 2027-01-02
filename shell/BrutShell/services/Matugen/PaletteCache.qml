pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import "../.."

// Newest first. Store only the mapped colors, never images or raw Matugen output.
QtObject {
    id: cache
    required property int limit
    readonly property ShellData store: ShellData {}
    readonly property string file: store.file("matugen-palettes-v1.json")
    property var entries: []
    property int sizeBytes: 0
    property bool loaded: false
    property bool writeFailed: false
    readonly property string sizeLabel: sizeBytes < 1024 ? sizeBytes + " B"
        : sizeBytes < 1048576 ? (sizeBytes / 1024).toFixed(1) + " KB" : (sizeBytes / 1048576).toFixed(2) + " MB"

    function key(path, scheme, mode) {
        return JSON.stringify([String(path).replace(/\\/g, "/").toLowerCase(), scheme, mode])
    }

    function restore() {
        let raw = ""
        try {
            raw = FileStore.read(file) || ""
            const list = JSON.parse(raw || "[]")
            if (Array.isArray(list)) entries = list.filter(entry =>
                typeof entry?.key === "string" && entry.theme?.id === "matugen"
                && typeof entry.theme.source === "string" && entry.theme.source
                && ["paper", "ink", "face", "text", "accent", "frame", "slab", "green"].every(
                    token => /^#[0-9a-f]{6}$/i.test(entry.theme[token])))
        } catch (_) { entries = [] }
        loaded = true
        sizeBytes = unescape(encodeURIComponent(raw)).length
        if (raw && (entries.length > limit || !entries.length)) save(entries)
    }

    function save(list) {
        writer.stop()
        entries = list.slice(0, limit)
        const raw = entries.length ? JSON.stringify(entries) : ""
        try { writeFailed = !FileStore.write(file, raw) }
        catch (_) { writeFailed = true }
        if (!writeFailed) sizeBytes = unescape(encodeURIComponent(raw)).length
    }

    function clear() { save([]) }

    function lookup(path, scheme, mode) {
        if (!limit || !path) return null
        const id = key(path, scheme, mode)
        const index = entries.findIndex(e => e.key === id)
        if (index < 0) return null
        const hit = entries[index]
        if (index > 0) {
            entries = [hit].concat(entries.filter(e => e.key !== id))
            writer.restart()
        }
        return hit.theme
    }

    function put(theme, scheme, mode) {
        if (!limit || !theme?.source) return
        const id = key(theme.source, scheme, mode)
        entries = [{ key: id, theme: theme }].concat(entries.filter(e => e.key !== id)).slice(0, limit)
        writer.restart()
    }

    // Avoid serializing the cache on the frame that starts the transition.
    readonly property Timer writer: Timer {
        interval: 400
        onTriggered: cache.save(cache.entries)
    }
    onLimitChanged: if (loaded && entries.length > limit) save(entries)
    Component.onCompleted: restore()
    Component.onDestruction: if (writer.running) save(entries)
}
