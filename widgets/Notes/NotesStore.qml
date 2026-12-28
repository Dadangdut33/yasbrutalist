pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Common

// Shared sticky notes store across all bars, Control Center Tools, and Clipboard+ freeform canvas.
QtObject {
    id: store

    readonly property DataFolder dataFolder: DataFolder {}
    readonly property string path: dataFolder.file("notes.json")

    property var notes: []
    readonly property int count: notes.length
    readonly property int maxNotes: 50

    function _sort(list) {
        const pinned = list.filter(n => !!n.pinned).sort((a, b) => (b.updated ?? 0) - (a.updated ?? 0))
        const rest = list.filter(n => !n.pinned).sort((a, b) => (b.updated ?? 0) - (a.updated ?? 0))
        return pinned.concat(rest)
    }

    function save() {
        FileStore.write(path, JSON.stringify({ version: 2, notes: notes }, null, 2))
    }

    function add(text, tone) {
        return addCanvasNote("", text, tone, -1, -1)
    }

    function addCanvasNote(title, text, tone, xPos, yPos) {
        if (notes.length >= maxNotes) return ""
        const now = Date.now()
        const uid = now.toString(36) + Math.random().toString(36).slice(2, 7)
        const idx = notes.length
        const defX = xPos >= 0 ? Math.round(xPos) : (36 + (idx % 4) * 44)
        const defY = yPos >= 0 ? Math.round(yPos) : (64 + (idx % 4) * 34)
        const item = {
            uid: uid,
            title: String(title ?? ""),
            text: String(text ?? ""),
            tone: tone || "yellow",
            x: defX,
            y: defY,
            width: 300,
            height: 220,
            created: now,
            updated: now,
            pinned: false
        }
        notes = _sort([item].concat(notes))
        save()
        return uid
    }

    function update(uid, text, tone) {
        updateNote(uid, { text: text, tone: tone })
    }

    function updateNote(uid, patch) {
        if (!uid || !patch) return
        const now = Date.now()
        let changed = false
        const next = notes.map(n => {
            if (n.uid !== uid) return n
            changed = true
            const merged = Object.assign({}, n)
            for (const k of Object.keys(patch)) {
                if (patch[k] !== undefined) merged[k] = patch[k]
            }
            if (patch.text !== undefined || patch.title !== undefined || patch.tone !== undefined)
                merged.updated = now
            return merged
        })
        if (!changed) return
        // Preserve visual canvas order during drag/resize; sort only when content/pin changes.
        notes = (patch.text !== undefined || patch.pinned !== undefined) ? _sort(next) : next
        save()
    }

    function autoArrange(canvasWidth, canvasHeight) {
        const w = 288
        const h = 210
        const gap = 18
        const cols = Math.max(1, Math.floor((Math.max(320, canvasWidth) - 40) / (w + gap)))
        notes = notes.map((n, i) => Object.assign({}, n, {
            x: 24 + (i % cols) * (w + gap),
            y: 64 + Math.floor(i / cols) * (h + gap),
            width: w,
            height: h
        }))
        save()
    }

    function togglePin(uid) {
        notes = _sort(notes.map(n => n.uid === uid ? Object.assign({}, n, { pinned: !n.pinned }) : n))
        save()
    }

    function remove(uid) {
        notes = notes.filter(n => n.uid !== uid)
        save()
    }

    function find(uid) {
        return notes.find(n => n.uid === uid) ?? null
    }

    function load() {
        try {
            const raw = FileStore.read(path)
            if (!raw) return
            const parsed = JSON.parse(raw)
            if (Array.isArray(parsed.notes)) {
                notes = _sort(parsed.notes.map((n, i) => Object.assign({
                    title: "",
                    x: 36 + (i % 4) * 44,
                    y: 64 + (i % 4) * 34,
                    width: 300,
                    height: 220
                }, n)))
            }
        } catch (_) {}
    }

    Component.onCompleted: load()
}
