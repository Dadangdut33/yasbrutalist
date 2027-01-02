.pragma library
.import "../../Model.js" as Model

function background(bar, widgetName, draft, skin) {
    const key = (bar?.style !== "frame") ? (Model.groupOf(bar, widgetName)?.[0] ?? widgetName) : widgetName
    const keyType = Model.widgetType(key)
    const custom = bar?.paint?.[key]?.background
    if (custom) return Model.resolvedColor(skin.current, custom, "face")
    const vivid = draft?.colorfulWidgets && Model.colorfulTone(keyType)
    if (vivid && skin.current[vivid]) return skin.current[vivid]
    if (keyType === "Divider") return skin.current.inset
    if (keyType === "ControlCenter" || keyType === "Performance") return skin.current.face
    const darkNeutral = ["Clipboard", "ClipboardPlus", "Notes", "Tasks", "Weather",
        "WallpaperChooser", "NetworkTraffic", "PowerPlan", "Bluetooth", "Display", "Accessibility", "AirplaneMode", "RecycleBin", "VolumeBrightness",
        "KomorebiControl", "GlazeWmControl", "MotionWmControl", "MotionWmKeybinds"]
    if (skin.isDark && darkNeutral.includes(keyType)) return skin.current.face
    return skin.current[Model.meta(keyType).tone] ?? skin.current.face
}

function foreground(bar, widgetName, chipBg, skin) {
    const custom = bar?.paint?.[widgetName]?.foreground
    if (custom) return Model.resolvedColor(skin.current, custom, "text")
    return skin.chipText(chipBg)
}
