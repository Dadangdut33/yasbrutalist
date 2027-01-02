.pragma library
.import "Bars.js" as Bars
.import "Config.js" as Config
.import "Widgets.js" as Widgets
.import "Performance.js" as Performance
.import "WidgetEditor.js" as WidgetEditor
.import "Dashboard.js" as Dashboard
.import "Appearance.js" as Appearance
.import "Desktop.js" as Desktop
.import "Wallpaper.js" as Wallpaper
.import "Hotzones.js" as Hotzones
.import "Notifications.js" as Notifications
.import "Lyrics.js" as Lyrics
.import "Clipboard.js" as Clipboard
.import "BarMenu.js" as BarMenu
.import "QuickControl.js" as QuickControl
.import "Hotkeys.js" as Hotkeys

function validateBars(state, screens) {
    if (!state.bars.length) return "Keep at least one bar."
    if (screens && !state.bars.some(b => ["**", "primary"].concat(screens).includes(b.screen)))
        return "Keep a bar on a connected display."
    const list = state.bars.slice()
    if (state.dock.enabled) list.push(state.dock)
    for (const bar of list) {
        if (bar !== state.dock) {
            if (!Number.isInteger(bar.thickness) || bar.thickness < Bars.minThickness || bar.thickness > Bars.maxThickness)
                return "Bar thickness must be between " + Bars.minThickness + " and " + Bars.maxThickness + " px."
            if ((bar.frameRadius ?? 0) < 0 || bar.frameRadius > Bars.maxFrameRadius)
                return "Frame radius must be between 0 and " + Bars.maxFrameRadius + " px."
            if (bar.widgetGap !== undefined && (!Number.isInteger(bar.widgetGap) || bar.widgetGap < 0 || bar.widgetGap > Bars.maxWidgetGap))
                return "Widget spacing must be between 0 and " + Bars.maxWidgetGap + " px."
            for (const key of ["padStart", "padEnd"]) {
                if (bar[key] !== undefined && (!Number.isInteger(bar[key]) || bar[key] < 0 || bar[key] > Bars.maxEndPad))
                    return "Bar end padding must be between 0 and " + Bars.maxEndPad + " px."
            }
            for (const key of ["padOuter", "padInner"]) {
                if (bar[key] !== undefined && (!Number.isInteger(bar[key]) || bar[key] < 0 || bar[key] > Bars.maxCrossPad))
                    return "Bar side padding must be between 0 and " + Bars.maxCrossPad + " px."
            }
            if (state.bars.some(b => b !== bar && Bars.title(b).toLowerCase() === Bars.title(bar).toLowerCase()))
                return "Choose a unique name for each bar."
            const names = Widgets.placed(bar)
            const members = []
            for (const group of bar.groups ?? []) {
                const contiguous = Bars.slots.some(s => {
                    const start = bar[s].indexOf(group[0])
                    return start >= 0 && group.every((n, i) => bar[s][start + i] === n)
                })
                if (!contiguous || group.length < 2 || group.some(n => members.includes(n)))
                    return "Keep grouped widgets together on " + Bars.title(bar) + "."
                members.push(...group)
            }
            for (const widget of ["Performance", "Cpu", "Gpu", "Memory", "Disk"]) {
                if (!Performance.validSensors(bar.settings[widget]?.sensors)) return "Invalid hardware sensor settings on " + Bars.title(bar) + "."
            }
            const perf = bar.settings.Performance ?? {}
            if (perf.gpus !== undefined && (!Array.isArray(perf.gpus) || !perf.gpus.length
                || perf.gpus.some((g, i, a) => !Number.isInteger(g) || g < 0 || g > 3 || a.indexOf(g) !== i)))
                return "Choose valid GPU indices (0-3) on " + Bars.title(bar) + "."
            if (perf.gpuStyles !== undefined) {
                if (!perf.gpuStyles || typeof perf.gpuStyles !== "object" || Array.isArray(perf.gpuStyles))
                    return "Invalid per-GPU styles on " + Bars.title(bar) + "."
                for (const gk of Object.keys(perf.gpuStyles)) {
                    if (!["0","1","2","3"].includes(gk)) return "Invalid GPU style index on " + Bars.title(bar) + "."
                    const gs = perf.gpuStyles[gk]
                    if (!gs || typeof gs !== "object" || Array.isArray(gs)) return "Invalid GPU style entry on " + Bars.title(bar) + "."
                    if (gs.mode !== undefined && !Performance.meterModes.includes(gs.mode)) return "Invalid GPU meter mode on " + Bars.title(bar) + "."
                }
            }
            if (names.includes("Performance") && !(perf.cpu ?? true) && !(perf.memory ?? true)
                && !perf.gpu && !perf.vram && !perf.disk && !Performance.sensorOptions("Performance", perf).some(s => s.enabled))
                return "Select at least one system monitor meter on " + Bars.title(bar) + "."
            for (const gw of ["GlazewmWorkspaces", "GlazeWmControl", "MotionWmWorkspaces", "MotionWmControl"]) {
                const uri = bar.settings?.[gw]?.serverUri
                if (uri !== undefined && String(uri).trim() !== "" && !/^wss?:\/\/\S+$/.test(String(uri).trim()))
                    return "Enter a valid ws:// or wss:// server URI for " + WidgetEditor.label(gw) + " on " + Bars.title(bar) + "."
            }
            if (!names.length) return "Add a widget to " + bar.id + "."
            if (names.some((n, i) => {
                const base = Widgets.widgetType(n)
                if (!Widgets.options[base]) return true
                if (n !== base && (!Widgets.isRepeatable(base) || Widgets.widgetInstanceIndex(n) < 2 || n !== base + "#" + Widgets.widgetInstanceIndex(n))) return true
                if (names.indexOf(n) !== i) return true
                if (!Widgets.isRepeatable(base) && names.findIndex(m => Widgets.widgetType(m) === base) !== i) return true
                return false
            }))
                return "Choose distinct widgets for " + bar.id + "."
        }
        if (bar.enabled === false) continue
        for (const other of list) {
            if (other === bar || other.enabled === false) continue
            const resolve = s => s === "primary" && screens ? screens[0] : s
            const same = bar.screen === other.screen
            const overlap = same || [bar.screen, other.screen].includes("**")
                || resolve(bar.screen) === resolve(other.screen)
            if (!overlap) continue
            if (bar.edge === other.edge) return "The " + bar.edge + " edge is already in use on this display."
            if (bar.style === "frame" && !same)
                return "Use the same display target for all edges of a frame."
        }
    }
    if (!state.bars.some(b => b.enabled !== false) && !state.dock?.enabled)
        return "Keep at least one bar or dock enabled."
    return ""
}

// Report the first error in the same order as earlier versions.
function validate(state, screens) {
    return Config.validateConfig(state)
        || Performance.validateHardwareProvider(state)
        || Dashboard.validateDashboard(state)
        || Appearance.validateAppearance(state)
        || Desktop.validateDesktop(state)
        || Wallpaper.validateWallpaper(state)
        || Hotzones.validateHotzones(state)
        || Notifications.validateNotifications(state)
        || Lyrics.validateLyrics(state)
        || Clipboard.validateClipboard(state)
        || Appearance.validatePopupStyle(state)
        || BarMenu.validateBarMenu(state)
        || Hotkeys.validateHotkeys(state)
        || QuickControl.validateQuickTiles(state)
        || validateBars(state, screens)
}
