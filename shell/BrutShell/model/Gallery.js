.pragma library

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
