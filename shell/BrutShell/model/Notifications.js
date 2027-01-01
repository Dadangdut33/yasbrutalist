.pragma library
.import "Wallpaper.js" as Wallpaper

var osdPositions = [
    { id: "top-center", name: "Top Center" },
    { id: "top-left", name: "Top Left" },
    { id: "top-right", name: "Top Right" },
    { id: "bottom-center", name: "Bottom Center" },
    { id: "bottom-left", name: "Bottom Left" },
    { id: "bottom-right", name: "Bottom Right" },
    { id: "left-center", name: "Left Center" },
    { id: "right-center", name: "Right Center" }
]
var osdPositionIds = osdPositions.map(p => p.id)
var osdKinds = ["volume", "brightness", "media", "dnd", "locks"]

function osdPosition(cfg, kind) {
    const key = kind === "lock-on" || kind === "lock-off" ? "locks" : kind
    return cfg.positions?.[key] ?? cfg.position ?? "bottom-center"
}

var osdStyles = [
    { id: "pill", name: "Pill" },
    { id: "card", name: "Card" },
    { id: "vertical", name: "Vertical Bar" }
]
var osdStyleIds = osdStyles.map(s => s.id)
var osdSoundStyles = [
    { id: "pop", name: "Droplet" },
    { id: "marimba", name: "Chime" },
    { id: "glass", name: "Message" }
]
var osdSoundStyleIds = osdSoundStyles.map(s => s.id)
var notificationPositions = [
    { id: "top-right", name: "Top Right" },
    { id: "top-left", name: "Top Left" },
    { id: "top-center", name: "Top Center" },
    { id: "bottom-right", name: "Bottom Right" },
    { id: "bottom-left", name: "Bottom Left" },
    { id: "bottom-center", name: "Bottom Center" }
]
var notificationPositionIds = notificationPositions.map(p => p.id)
var notificationSounds = [
    { id: "none", name: "Silent" },
    { id: "default", name: "Message" },
    { id: "chime", name: "Instant Alert" },
    { id: "pop", name: "Soft Droplet" },
    { id: "alert", name: "Chime" }
]
var notificationSoundIds = notificationSounds.map(s => s.id)

function osdSettings(state) {
    const o = state?.osd ?? {}
    const positions = {}
    for (const key of osdKinds) {
        if (osdPositionIds.includes(o.positions?.[key])) positions[key] = o.positions[key]
    }
    return {
        positions: positions,
        enabled: o.enabled !== false,
        screen: typeof o.screen === "string" && o.screen.trim() !== "" ? o.screen : "cursor",
        position: osdPositionIds.includes(o.position) ? o.position : "bottom-center",
        style: osdStyleIds.includes(o.style) ? o.style : "pill",
        duration: Number.isInteger(o.duration) ? Math.max(600, Math.min(8000, o.duration)) : 1800,
        offset: Number.isInteger(o.offset) ? Math.max(8, Math.min(180, o.offset)) : 48,
        showPercent: o.showPercent !== false,
        showBar: o.showBar !== false,
        sound: !!o.sound,
        soundStyle: osdSoundStyleIds.includes(o.soundStyle) ? o.soundStyle : "pop",
        soundVolume: o.soundVolume !== false,
        soundBrightness: o.soundBrightness !== false,
        soundMedia: o.soundMedia === true,
        soundDnd: o.soundDnd !== false,
        soundLocks: o.soundLocks !== false,
        volume: o.volume !== false,
        brightness: o.brightness !== false,
        media: o.media !== false,
        dnd: o.dnd !== false,
        capslock: o.capslock !== false,
        numlock: o.numlock !== false,
        scrolllock: o.scrolllock !== false,
        insertKey: o.insertKey !== false,
        hideWindowsOsd: o.hideWindowsOsd !== false
    }
}

function notificationSettings(state) {
    const n = state?.notifications ?? {}
    const backdrop = Wallpaper.backdropModeIds.includes(n.backdrop) ? n.backdrop : "none"
    return {
        enabled: n.enabled !== false,
        screen: typeof n.screen === "string" && n.screen.trim() !== "" ? n.screen : "primary",
        position: notificationPositionIds.includes(n.position) ? n.position : "top-right",
        maxVisible: Number.isInteger(n.maxVisible) ? Math.max(1, Math.min(8, n.maxVisible)) : 4,
        width: Number.isInteger(n.width) ? Math.max(260, Math.min(480, n.width)) : 356,
        timeout: Number.isInteger(n.timeout) ? Math.max(0, Math.min(30000, n.timeout)) : 5000,
        offset: Number.isInteger(n.offset) ? Math.max(8, Math.min(120, n.offset)) : 20,
        spacing: Number.isInteger(n.spacing) ? Math.max(4, Math.min(28, n.spacing)) : 10,
        connectedStack: n.connectedStack !== false,
        backdrop: backdrop,
        opacity: Number.isInteger(n.opacity) ? Math.max(50, Math.min(100, n.opacity)) : 94,
        respectDnd: n.respectDnd !== false,
        pauseOnHover: n.pauseOnHover !== false,
        showProgress: n.showProgress !== false,
        connectToFrame: n.connectToFrame !== false,
        hideOnFullscreen: n.hideOnFullscreen !== false,
        hideWindowsToasts: n.hideWindowsToasts !== false,
        clickAction: (n.clickAction === "dismiss" || n.clickAction === "openCenter" || n.clickAction === "openApp") ? n.clickAction : "openApp",
        sound: notificationSoundIds.includes(n.sound) ? n.sound : "none"
    }
}

function validateNotifications(state) {
    if (state.osd !== undefined) {
        const o = state.osd
        if (o.position !== undefined && !osdPositionIds.includes(o.position)) return "Choose a valid OSD position."
        if (o.positions !== undefined && (!o.positions || typeof o.positions !== "object" || Array.isArray(o.positions)
                || Object.keys(o.positions).some(k => !osdKinds.includes(k) || !osdPositionIds.includes(o.positions[k]))))
            return "Choose a valid position for each OSD event."
        if (o.style !== undefined && !osdStyleIds.includes(o.style)) return "Choose a valid OSD style."
        if (o.duration !== undefined && (!Number.isInteger(o.duration) || o.duration < 600 || o.duration > 8000))
            return "OSD duration must be between 600 and 8000 ms."
    }
    if (state.notifications !== undefined) {
        const n = state.notifications
        if (n.position !== undefined && !notificationPositionIds.includes(n.position)) return "Choose a valid notification toast position."
        if (n.sound !== undefined && !notificationSoundIds.includes(n.sound)) return "Choose a valid notification sound."
        if (n.maxVisible !== undefined && (!Number.isInteger(n.maxVisible) || n.maxVisible < 1 || n.maxVisible > 8))
            return "Max visible toasts must be between 1 and 8."
        if (n.width !== undefined && (!Number.isInteger(n.width) || n.width < 260 || n.width > 480))
            return "Notification toast width must be between 260 and 480 px."
    }
    return ""
}
