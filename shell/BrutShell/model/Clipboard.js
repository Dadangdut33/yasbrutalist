.pragma library
.import "Wallpaper.js" as Wallpaper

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

function clipboardSettings(state) {
    const c = state?.clipboard ?? {}
    const backdrop = Wallpaper.backdropModeIds.includes(c.backdrop) ? c.backdrop : "blur"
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

function validateClipboard(state) {
    if (state.clipboard !== undefined) {
        const c = state.clipboard
        if (c.initialFocus !== undefined && !clipboardTabZoneIds.includes(c.initialFocus)) return "Choose a Clipboard+ focus area."
        if (c.pasteOnSelect !== undefined && typeof c.pasteOnSelect !== "boolean") return "Choose a Clipboard+ selection action."
        if (c.pasteDelayMs !== undefined && (!Number.isInteger(c.pasteDelayMs) || c.pasteDelayMs < 0 || c.pasteDelayMs > 1000))
            return "Clipboard+ paste delay must be between 0 and 1000 ms."
        if (c.backdrop !== undefined && !Wallpaper.backdropModeIds.includes(c.backdrop))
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
    return ""
}
