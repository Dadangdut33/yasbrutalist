const fs = require("node:fs")
const vm = require("node:vm")
const assert = require("node:assert/strict")
const m = require("../shell/BrutShell/model/load.cjs")
const state = m.defaults()
const yaml = m.render(state)
if (process.argv.includes("--defaults")) fs.writeFileSync("config.yaml", yaml)
assert.equal(fs.readFileSync("config.yaml","utf8").replaceAll("\r\n","\n"), yaml)
assert.deepEqual(m.parse(yaml.replaceAll("\n","\r\n")), state)
assert.equal(m.parse(yaml + "# external change"), null)
assert.equal(m.parse("garbage"), null)
assert.equal(m.normalize("\ufeff" + yaml.replaceAll("\n", "\r\n")), m.normalize(yaml))
// Existing layouts keep the original sweep. Wallpaper and theme effects share
// a catalog, but their choices and random pools are saved independently.
const themeState = m.defaults()
const themeDefaults = m.themeTransitionSettings(themeState)
assert.equal(themeDefaults.transition, "sweep")
assert.equal(themeDefaults.duration, 420)
assert.deepEqual(themeDefaults.randomPool, m.allTransitionIds)
for (const { id } of m.transitionChoices) {
    themeState.themeTransition = { transition: id, duration: 650, randomPool: ["circle", "split"], differentTransitionPerMonitor: true }
    assert.equal(m.validate(themeState), "")
    assert.deepEqual(m.themeTransitionSettings(m.parse(m.render(themeState))), themeState.themeTransition)
}
assert.equal(m.wallpaperSettings(themeState).shared.duration, 800)
assert.equal(m.themeTransitionSettings({themeTransition: {transition: "wrong", randomPool: []}}).transition, "sweep")
assert.equal(m.themeTransitionSettings({themeTransition: {duration: 0}}).duration, 0)
for (const bad of [{duration: -1}, {duration: 3001}, {randomPool: []}, {randomPool: ["invalid"]}, {transition: "unknown"}])
    assert.match(m.validate({...themeState, themeTransition: bad}), /theme/i)
const layout = m.defaults()
layout.bars[0].edge = "left"
layout.dock.enabled = true
layout.dock.edge = "right"
for (const style of m.styles) {
    layout.bars[0].style = style
    const restored = m.parse(m.render(layout))
    assert.deepEqual(restored, layout)
    assert.equal(m.surfaces(restored).length, style === "frame" ? 4 : 2)
}
layout.dock.enabled = false
layout.bars[0].screen = "Unplugged"
assert.ok(m.validate(layout, ["Primary"]))
assert.ok(!m.surfaces(layout).some(b => b.id === "dock"))
m.addBar(state)
const [a,b] = state.bars
a.settings.BrutClock = {format:"HH:mm:ss"}
assert.equal(b.settings.BrutClock, undefined)
m.move(b,"center",0,"left",0)
assert.equal(b.left[0],"BrutClock")
assert.equal(b.center.length,0)
b.style = "frame"
assert.equal(m.surfaces(state).length,4)
state.dock.enabled = true
assert.equal(m.validate(state), "")
assert.equal(m.surfaces(state).length,4)
const legacy = m.render(state, true)
assert.match(legacy, /length: auto/)
assert.equal(m.render(m.parse(legacy), true), legacy)
assert.match(m.render(state), /length: "100%"/)
b.frameColor = "#8040ff"
b.frameRadius = 3
b.title = "Main controls"
b.autoHide = "maximized"
assert.equal(m.title(b), b.title)
assert.equal(m.surfaces(state).find(s => s.id === "dock").frame.color, b.frameColor)
assert.match(m.render(state), /bar-1:\n[^]*?reserve_space: false[^]*?auto_hide: maximized/)
assert.equal(m.parse(m.render(state)).bars[1].id, "bar-1")
a.title = b.title.toUpperCase()
assert.ok(m.validate(state))
delete a.title
b.left.push("Performance")
b.settings.Performance = {cpu:false, memory:false}
assert.ok(m.validate(state))
b.settings.Performance.gpu = true
assert.equal(m.validate(state), "")
const release = vm.createContext({})
vm.runInContext(fs.readFileSync("shell/BrutShell/Release.js","utf8"), release)
assert.equal(release.compare("v1.10.0", "1.9.9"), 1)
assert.equal(release.compare("1.0.0", "1.0.1"), -1)
assert.equal(release.compare("v1.0.0-beta", "1.0.0"), null)
const version = JSON.parse(fs.readFileSync("manifest.json","utf8")).shellVersion
assert.equal(release.compare("v"+version, version), version.includes("-") ? null : 0)
state.desktop.push(m.newTile("Note"))
state.desktop[0].text = "Hello\nworld # : 🙂"
assert.equal(m.render(m.parse(m.render(state))), m.render(state))
b.edge = a.edge
assert.ok(m.validate(state))
b.screen = "primary"
a.screen = "Secondary"
state.dock.enabled = false
assert.equal(m.validate(state, ["Main", "Secondary"]), "")
a.screen = "Main"
assert.ok(m.validate(state, ["Main", "Secondary"]))
for (const kind of ["NetworkHistory", "ScreenTime"]) {
    const tile = m.newTile(kind)
    assert.equal(tile.historyDays, 7)
    assert.equal(m.validate({...m.defaults(), desktop:[{...tile, historyDays:30}]}), "")
    assert.match(m.validate({...m.defaults(), desktop:[{...tile, historyDays:0}]}), /history range/)
}
assert.deepEqual(m.desktopCatalog.map(item => item.kind).sort(), [...m.desktopKinds].sort())
const card = m.newTile("Note")
m.editTile(card, 2000, -10, 200, 1920, 1080)
assert.equal(card.size, 150)
assert.equal(card.x, 1506)
assert.equal(card.y, 0)
const custom = m.defaults()
custom.bars[0].center.push("SpeakerWave")
custom.bars[0].paint = {SpeakerWave:{foreground:"#123456",background:"pink"}}
custom.quickTiles = ["Wi-Fi", "Screenshot"]
const modern = m.parse(m.render(custom))
assert.equal(modern.bars[0].paint.Visualizer.foreground, "#123456")
assert.equal(m.validate(modern), "")
const changelog = JSON.parse(fs.readFileSync("changelog.json", "utf8"))
assert.equal(changelog.current, version)
assert.equal(changelog.releases[0].version, version)
assert.equal(changelog.releases[0].tag, "v" + version)
assert.equal(release.compare("v0.1.0", "0.1.0"), 0)
assert.equal(release.compare("v0.1.1", "0.1.0"), 1)
assert.equal(m.label("BrutClock"), "Clock")
assert.equal(m.label("Visualizer"), "Audio visualizer")
assert.equal(m.speed("Off"), 0)
modern.animation = "Slow"
modern.tileSizes = {"Wi-Fi": "Wide", Screenshot: "Compact"}
assert.equal(m.tileSpan(modern, "Wi-Fi"), 4)
assert.equal(m.tileSpan(modern, "Screenshot"), 1)
const main = modern.bars[0]
m.combine(main, "Media", "Visualizer")
m.combine(main, "Media", "Volume")
assert.equal(main.left.slice(2,5).join(","), "Media,Visualizer,Volume")
assert.equal(m.validate(modern), "")
assert.equal(m.render(m.parse(m.render(modern))), m.render(modern))
m.move(main,"left",3,"left",2)
assert.equal(m.groupOf(main,"Visualizer")[0], "Visualizer")
assert.equal(m.validate(modern), "")
m.move(main,"left",2,"right",0)
assert.equal(m.groupOf(main, "Visualizer"), undefined)
assert.equal(m.validate(modern), "")
assert.equal(m.parse(m.render(state,"inset")).bars[1].style,"frame")
assert.match(m.render(state), /bar-1:\n[^]*?thickness: 48\n/)

assert.equal(m.tileOrder(m.parse(m.render(custom))).join(","),"Wi-Fi,Screenshot")
const compact = m.defaults()
const thin = compact.bars[0]
thin.thickness = 24
thin.frameRadius = 48
thin.settings.BrutClock = {format:"HH.mm.ss",dateFormat:"dd MMM yyyy"}
compact.desktop.push(m.newTile("Clock"),m.newTile("Date"))
compact.desktop[1].dateFormat = "yyyy-MM-dd"
assert.equal(m.desktopFormat(compact.desktop[1]),"yyyy-MM-dd")
for (const style of m.styles) for (const edge of m.edges) {
    thin.style = style
    thin.edge = edge
    assert.equal(m.validate(compact), "")
    assert.deepEqual(m.parse(m.render(compact)), m.copy(compact))
    if (style === "frame") {
        const all = m.surfaces(compact)
        assert.equal(all.length,4)
        assert.equal(all[0].frame.start.radius,48)
        assert.equal(all[0].frame.end.width,8)
        assert.equal(all.filter(b => Object.values(b.trim).includes(24)).length,2)
    }
}
thin.thickness = 23
assert.match(m.validate(compact),/24/)
thin.thickness = 24
const moved = m.copy(compact)
moved.desktop[0].x = 420
moved.bars[0].thickness = 28
const pending = {...compact.desktop[0],format:"hh:mm:ss AP"}
assert.equal(m.mergeWidget(compact,moved,0,pending),"")
assert.equal(moved.desktop[0].format,pending.format)
assert.equal(moved.desktop[0].x,420)
assert.equal(moved.bars[0].thickness,28)
assert.match(m.mergeWidget(compact,moved,0,{...pending,format:"h:mm"}),/format changed/)
const pair = m.defaults()
pair.bars[0].edge = "left"
pair.bars[0].thickness = 44
m.addBar(pair)
const [left,top] = pair.bars
assert.equal(top.edge,"top")
const oldConfig = m.render(pair,"unordered")
assert.equal(m.render(m.parse(oldConfig)),m.render(pair))
assert.match(m.render(pair),/bar-1:\n[^]*?left: 56\n/)
assert.equal(m.surfaces(pair)[1].trim.left,50)
m.moveBar(pair,1,-1)
assert.equal(m.surfaces(pair)[1].trim.top,54)
assert.equal(m.surfaces(pair)[0].trim.left,0)
top.screen = "Office"
assert.equal(m.surfaces(pair)[1].trim.top,0)
assert.equal(m.extraTrim(m.surfaces(pair),left,"top","Office","Office"),54)
assert.equal(m.extraTrim(m.surfaces(pair),left,"top","Other","Office"),0)
top.screen = "**"
top.frameColor = "pink"
top.frameRadius = 38
m.setBarStyle(pair,top,"frame")
m.setBarStyle(pair,left,"frame")
left.frameColor = "green"
const joined = m.surfaces(pair)
assert.equal(joined.length,4)
assert.ok(joined.every(b=>b.frame.color==="pink" && b.frame.radius===38))
assert.equal(joined[1].trim.top,48)
assert.equal(joined[1].frame.start.width,0)
assert.equal(joined[0].frame.start.width,44)
top.joinFrame = false
assert.equal(m.surfaces(pair)[1].frame.color,"green")
m.moveBar(pair,1,-1)
assert.equal(left.joinFrame,false)
m.setBarStyle(pair,left,"island")
assert.equal(m.surfaces(pair)[0].style,"island")
assert.equal(m.surfaces(pair)[1].trim.left,58)
assert.equal(m.extraTrim(m.surfaces(pair),m.surfaces(pair)[1],"left"),0)
assert.equal(m.surfaces(pair)[1].frame.start.width,-50)
assert.equal(m.render(m.parse(m.render(pair))),m.render(pair))

// Bar spacing and orientation-aware 4-side padding
const spaced = m.defaults()
const sb = spaced.bars[0]
sb.widgetGap = 14
sb.padStart = 20
sb.padEnd = 12
sb.padOuter = 4
sb.padInner = 10
assert.equal(m.validate(spaced), "")
assert.deepEqual(m.parse(m.render(spaced)), m.copy(spaced))
assert.equal(m.edgePaddingRows("top").map(r => r.key).join(","), "padOuter,padInner,padStart,padEnd")
assert.equal(m.edgePaddingRows("bottom").map(r => r.key).join(","), "padInner,padOuter,padStart,padEnd")
assert.equal(m.edgePaddingRows("left").map(r => r.key).join(","), "padStart,padEnd,padOuter,padInner")
assert.equal(m.edgePaddingRows("right").map(r => r.key).join(","), "padStart,padEnd,padInner,padOuter")
sb.widgetGap = 99
assert.match(m.validate(spaced), /Widget spacing/)
sb.widgetGap = 14
sb.padStart = -1
assert.match(m.validate(spaced), /end padding/)
sb.padStart = 20
sb.padOuter = 30
assert.match(m.validate(spaced), /side padding/)
sb.padOuter = 4

// Desktop grid snapping, scaling validation, auto-show, safe insets, and click-through tiles
spaced.desktopGrid = { enabled: true, size: 48 }
assert.equal(m.validate(spaced), "")
assert.deepEqual(JSON.parse(JSON.stringify(m.gridSettings(spaced))), { enabled: true, size: 48, autoShow: true })
spaced.desktopGrid.autoShow = false
assert.equal(m.gridSettings(spaced).autoShow, false)
assert.equal(m.stepGridSize(32, 1), 48)
assert.equal(m.stepGridSize(32, -1), 24)
assert.equal(m.stepGridSize(4, -1), 1)
assert.equal(m.stepGridSize(1, -1), 1)
assert.equal(m.stepGridSize(160, 1), 160)
const insetDemo = m.defaults()
insetDemo.bars[0].edge = "top"
insetDemo.bars[0].thickness = 44
insetDemo.bars[0].style = "frame"
m.addBar(insetDemo)
insetDemo.bars[1].edge = "left"
insetDemo.bars[1].thickness = 48
insetDemo.bars[1].style = "frame"
const safe = m.safeInsets(insetDemo, "Primary", "Primary")
assert.equal(safe.top, 44)
assert.equal(safe.left, 48)
assert.equal(safe.right, 8)
assert.equal(safe.bottom, 8)
const snappedTile = m.newTile("Clock")
snappedTile.clickThrough = true
m.editTile(snappedTile, 107, 139, 100, 1920, 1080, spaced.desktopGrid)
assert.equal(snappedTile.x, 96)
assert.equal(snappedTile.y, 144)
const weatherTile = m.newTile("Weather")
assert.equal(weatherTile.kind, "Weather")
assert.equal(weatherTile.units, "metric")
assert.equal(m.tileBaseHeight("Weather"), 156)
spaced.desktop.push(snappedTile, weatherTile)
assert.deepEqual(m.parse(m.render(spaced)), m.copy(spaced))
spaced.desktopGrid.size = 1
assert.equal(m.validate(spaced), "")
spaced.desktopGrid.size = 0
assert.match(m.validate(spaced), /grid size/)
spaced.desktopGrid.size = 48

// Audio visualizer hiding options and widget metadata helpers
assert.equal(m.options.Visualizer.hideIdle.join(","), "true,false")
assert.equal(m.options.Visualizer.hideNoMedia.join(","), "false,true")
assert.equal(m.optionLabel("hideIdle"), "Hide when nothing is playing")
assert.equal(m.formatOptionValue("idleAfter", 2000), "2 s")
assert.equal(m.meta("Visualizer").icon, "\ue995")

// Expanded color presets, bar outline color, new widgets (Clipboard, Notes, Tasks), multi-GPU, Matugen & Wallpapers
assert.equal(m.colors.length, 16)
assert.ok(m.colors.includes("teal") && m.colors.includes("sky") && m.colors.includes("ink") && m.colors.includes("orange"))
const rich = m.defaults()
rich.bars[0].borderColor = "#ff00aa"
rich.bars[0].frameColor = "teal"
rich.bars[0].right.push("Clipboard", "Notes", "Tasks")
if (!m.placed(rich.bars[0]).includes("Weather")) rich.bars[0].right.push("Weather")
if (!m.placed(rich.bars[0]).includes("Performance")) rich.bars[0].center.push("Performance")
rich.bars[0].settings.Performance = { cpu: true, memory: true, gpu: true, vram: true, gpus: [0, 1] }
rich.bars[0].settings.Weather = { units: "imperial", showCondition: true, hours: 6 }
assert.equal(m.selectedGpus(rich.bars[0].settings.Performance).join(","), "0,1")
assert.equal(m.label("Weather"), "Weather")
assert.equal(m.meta("Weather").icon, "\ue753")
rich.matugen = { enabled: true, mode: "dark", scheme: "scheme-vibrant", monitor: "MSI G27C4X", autoSwitch: true }
assert.equal(m.matugenSettings(rich).monitor, "MSI G27C4X")
assert.equal(m.matugenSettings(rich).cacheLimit, 100)
assert.equal(m.matugenSettings(rich).syncTransitions, false)
rich.matugen.syncTransitions = true
assert.equal(m.matugenSettings(m.parse(m.render(rich))).syncTransitions, true)
rich.matugen.syncTransitions = "false"
assert.match(m.validate(rich), /wait for Matugen/)
delete rich.matugen.syncTransitions
for (const limit of [0, 25, 1000]) {
    rich.matugen.cacheLimit = limit
    assert.equal(m.matugenSettings(m.parse(m.render(rich))).cacheLimit, limit)
}
for (const limit of [-1, 0.5, 1001]) {
    rich.matugen.cacheLimit = limit
    assert.match(m.validate(rich), /Matugen cache limit/)
}
rich.matugen.cacheLimit = 25
rich.wallpaper = {
    shared: {
        enabled: true, folder: "C:\\Wallpapers", interval: 30, transition: "random",
        randomPool: ["circle", "diamond"], duration: 900,
        differentImagePerMonitor: true, differentTransitionPerMonitor: true
    },
    monitors: {
        "MSI G27C4X": { custom: true, enabled: true, folder: "D:\\Vertical", interval: 5, transition: "sweep", randomPool: ["sweep"], duration: 600 },
        "ASUS VG249": { custom: false, enabled: true, folder: "", interval: 15, transition: "random", randomPool: ["circle"], duration: 800 }
    }
}
assert.equal(m.validate(rich), "")
assert.deepEqual(m.parse(m.render(rich)), m.copy(rich))
assert.equal(m.wallpaperSettings(rich).shared.differentImagePerMonitor, true)
assert.equal(m.wallpaperSettings(rich).shared.differentTransitionPerMonitor, true)
assert.equal(m.wallpaperSettings(rich).engine, "windows")
assert.equal(m.wallpaperSettings(rich).syncWindows, false)
assert.equal(m.wallpaperSettings(rich).cachePreview, true)
rich.wallpaper.cachePreview = false
assert.equal(m.wallpaperSettings(m.parse(m.render(rich))).cachePreview, false)
assert.equal(m.wallpaperSettings(rich).fillMode, "cover")
rich.wallpaper.engine = "shell"
rich.wallpaper.syncWindows = true
rich.wallpaper.fillMode = "contain"
assert.equal(m.validate(rich), "")
assert.equal(m.wallpaperSettings(m.parse(m.render(rich))).engine, "shell")
assert.equal(m.wallpaperSettings(m.parse(m.render(rich))).syncWindows, true)
assert.equal(m.wallpaperSettings(m.parse(m.render(rich))).fillMode, "contain")
rich.wallpaper.engine = "bogus"
assert.match(m.validate(rich), /wallpaper engine/)
rich.wallpaper.engine = "shell"
rich.wallpaper.fillMode = "bogus"
assert.match(m.validate(rich), /fit mode/)
rich.wallpaper.engine = "windows"
rich.wallpaper.syncWindows = false
rich.wallpaper.fillMode = "cover"
assert.equal(m.monitorWallpaper(rich, "MSI G27C4X").interval, 5)
assert.equal(m.monitorWallpaper(rich, "ASUS VG249").interval, 30)
// Auto frame color stays undefined when inheriting from frame leader and resolves to theme frame/paper
const autoFrame = m.defaults()
m.setBarStyle(autoFrame, autoFrame.bars[0], "frame")
m.addBar(autoFrame)
m.setBarStyle(autoFrame, autoFrame.bars[1], "frame")
assert.equal(autoFrame.bars[0].frameColor, undefined)
assert.equal(autoFrame.bars[1].frameColor, undefined)
assert.equal(m.surfaces(autoFrame)[0].frame.color, "frame")
assert.equal(m.resolvedColor({ paper: "#111111", frame: "#050505", slab: "#ff00aa" }, "frame", "frame"), "#050505")
assert.equal(m.resolvedColor({ paper: "#111111", slab: "#ff00aa" }, "frame", "frame"), "#111111")
assert.ok(["circle", "diamond"].includes(m.pickTransition(rich.wallpaper.shared, 0.1)))
assert.equal(m.pickTransition(rich.wallpaper.shared, 0.9), "diamond")
assert.equal(m.pickTransition(m.monitorWallpaper(rich, "MSI G27C4X")), "sweep")
rich.bars[0].settings.Performance.gpus = [9]
assert.match(m.validate(rich), /GPU indices/)
rich.bars[0].settings.Performance.gpus = [0, 1]
rich.wallpaper.shared.randomPool = []
assert.match(m.validate(rich), /random pool/)
rich.wallpaper.shared.randomPool = ["circle"]
rich.matugen.mode = "neon"
assert.match(m.validate(rich), /Matugen mode/)
rich.matugen.mode = "dark"

// WallpaperChooser widget, Surface backdrop/opacity, Connected popups, Hotzones, and disabled-by-default Global Hotkeys
assert.equal(m.label("WallpaperChooser"), "Wallpaper chooser")
assert.equal(m.meta("WallpaperChooser").icon, "\ue91b")
assert.equal(m.hotkeySettings(m.defaults()).enabled, false)
assert.equal(m.popupStyle(m.defaults()), "floating")
rich.bars[0].right.push("WallpaperChooser")
rich.popupStyle = "connected"
rich.backdrop = { mode: "acrylic", blur: true, barOpacity: 76, popupOpacity: 84, settingsOpacity: 88 }
rich.hotzones = { enabled: true, zones: m.defaultHotzoneList() }
assert.equal(m.hotzoneSettings(rich).zones.length, 0)
const extraHz0 = m.newHotzone(rich.hotzones.zones, "dashboard", "top", "center")
rich.hotzones.zones.push(extraHz0)
rich.hotkeys = {
    enabled: true,
    items: {
        wallpapers: { enabled: true, keys: "Alt+Shift+W" },
        volume: { enabled: true, keys: "Alt+Shift+V" },
        notes: { enabled: false, keys: "Alt+Shift+N" }
    }
}
assert.equal(m.validate(rich), "")
assert.match(m.render(rich), /backdrop: true/)
assert.deepEqual(m.parse(m.render(rich)), m.copy(rich))
assert.equal(m.popupStyle(rich), "connected")
assert.equal(m.backdropSettings(rich).mode, "acrylic")
assert.equal(m.backdropSettings(m.defaults()).mode, "none")
assert.equal(m.hotzoneSettings(rich).zones.length, 1)
assert.equal(m.hotkeySettings(rich).enabled, true)
assert.equal(m.hotkeySettings(rich).items.wallpapers.keys, "Alt+Shift+W")
assert.equal(m.hotkeySettings(rich).items.notes.enabled, false)
// Legacy flat hotkeys upgrade cleanly with enabled=false by default
assert.equal(m.hotkeySettings({ hotkeys: { wallpapers: "Alt+B" } }).enabled, false)
assert.equal(m.hotkeySettings({ hotkeys: { wallpapers: "Alt+B" } }).items.wallpapers.keys, "Alt+B")
const extraHz = m.newHotzone(rich.hotzones.zones, "wallpapers")
assert.equal(extraHz.popup, "wallpapers")
rich.hotkeys.items.brightness = { enabled: true, keys: "alt+shift+w" }
assert.match(m.validate(rich), /Duplicate hotkey/)
delete rich.hotkeys.items.brightness
rich.popupStyle = "invalid"
assert.match(m.validate(rich), /popup style/)
rich.popupStyle = "connected"
rich.backdrop.barOpacity = 10
assert.match(m.validate(rich), /Bar opacity/)
rich.backdrop.barOpacity = 76
assert.equal(m.validate(rich), "")

// Hotkey normalization, screen targeting, and new widgets (Pomodoro, NetworkTraffic, PowerPlan, RecycleBin)
assert.equal(m.normalizeHotkey("Control + Shift + W"), "ctrl+shift+w")
assert.equal(m.normalizeHotkey("Meta+Y"), "win+y")
assert.equal(m.normalizeHotkey("Shift+Win+Y"), "win+shift+y")
assert.equal(m.normalizeHotkey("Win+Shift+Y"), "win+shift+y")
assert.equal(m.normalizeHotkey("Win+"), "")
assert.equal(m.normalizeHotkey("Win+Shift"), "")
assert.equal(m.normalizeHotkey("Win+XY"), "")
assert.equal(m.normalizeHotkey("Super + Return"), "win+enter")
assert.equal(m.hotkeySettings(m.defaults()).screen, "cursor")
rich.hotkeys.screen = "active"
assert.equal(m.hotkeySettings(rich).screen, "active")
for (const w of ["Pomodoro", "NetworkTraffic", "PowerPlan", "RecycleBin", "ClipboardPlus", "Dashboard"]) {
    assert.ok(m.options[w], "Missing options for " + w)
    assert.ok(m.labels[w], "Missing label for " + w)
    assert.ok(m.meta(w).icon && m.meta(w).desc, "Missing metadata for " + w)
}
assert.ok(m.hotzonePopupIds.includes("clipboardPlus"))
assert.ok(m.hotzonePopupIds.includes("dashboard"))
assert.ok(m.hotkeyActionIds.includes("clipboardPlus"))
assert.ok(m.hotkeyActionIds.includes("dashboard"))
assert.deepEqual(Array.from(m.options.Clipboard.openMode), ["popup", "workspace"])

// Corner hotzones, presets, BrutHotkeys YAML injection, and Dock hideWindowsTaskbar / process stats
assert.ok(m.isCorner("top-left") && m.isCorner("bottom-right") && !m.isCorner("top"))
const corners = m.hotzonePreset("corners")
assert.equal(corners.length, 4)
assert.ok(corners.every(z => m.isCorner(z.edge)))
const dashPreset = m.hotzonePreset("dashboard")
assert.equal(dashPreset[0].popup, "dashboard")
rich.hotzones = { enabled: true, zones: corners }
rich.dock.hideWindowsTaskbar = true
rich.dock.settings.Taskbar.showProcessStats = true
assert.equal(m.validate(rich), "")
const renderedWithHk = m.render(rich)
assert.match(renderedWithHk, /"BrutHotkeys"/)
assert.deepEqual(m.parse(renderedWithHk), m.copy(rich))
// Defaults always mount zero-size BrutHotkeys so newly registered hotkeys bind immediately without bar reload
assert.ok(m.render(m.defaults()).includes('"BrutHotkeys"'))
// Backwards-compatible parse for legacy configs saved without BrutHotkeys
const legacyNoHk = m.render(rich, "hostFullscreen").replace('"BrutHotkeys",', '')
assert.equal(m.parse(legacyNoHk).hotkeys.enabled, true)

// New 18-item additions: Divider, VolumeBrightness, Volume.showValue, BrutClock.orientation,
// Empty/Unassigned/Free hotzones, OSD & Notification Toast settings
for (const w of ["Divider", "VolumeBrightness"]) {
    assert.ok(m.options[w], "Missing options for " + w)
    assert.ok(m.labels[w], "Missing label for " + w)
    assert.ok(m.meta(w).icon && m.meta(w).desc, "Missing meta for " + w)
}
assert.deepEqual(Array.from(m.options.Volume.showValue), [false, true])
assert.deepEqual(Array.from(m.options.BrutClock.orientation), ["vertical", "horizontal", "auto"])
assert.deepEqual(Array.from(m.options.Divider.dividerStyle), ["line", "dots", "dash", "pill", "spacer"])
assert.deepEqual(Array.from(m.options.VolumeBrightness.volumeStep), [2, 1, 5, 10])
assert.deepEqual(Array.from(m.options.VolumeBrightness.brightnessStep), [5, 2, 10, 15])
assert.deepEqual(Array.from(m.defaultHotzoneList()), [])
const unassignedHz = m.newHotzone([], "", "top", "center")
assert.equal(unassignedHz.popup, "")
assert.equal(unassignedHz.enabled, false)
const freeHz = m.newFreeHotzone([unassignedHz], "notes")
assert.equal(freeHz.edge, "free")
assert.equal(m.isFree(freeHz.edge), true)
assert.equal(freeHz.popup, "notes")
assert.equal(freeHz.enabled, true)
rich.hotzones = { enabled: true, zones: [unassignedHz, freeHz] }
rich.osd = {
    enabled: true, screen: "primary", position: "top-center", style: "card",
    duration: 2400, offset: 60, showPercent: true, showBar: true, sound: true,
    volume: true, brightness: true, media: false, dnd: true
}
rich.notifications = {
    enabled: true, screen: "primary", position: "bottom-right", maxVisible: 5,
    width: 380, timeout: 6000, offset: 24, spacing: 12, respectDnd: true,
    pauseOnHover: true, showProgress: true, clickAction: "openCenter", sound: "chime"
}
assert.equal(m.validate(rich), "")
assert.deepEqual(m.parse(m.render(rich)), m.copy(rich))
assert.equal(m.osdSettings(m.defaults()).style, "pill")
assert.equal(m.notificationSettings(m.defaults()).position, "top-right")
rich.osd.style = "bogus"
assert.match(m.validate(rich), /OSD style/)
rich.osd.style = "card"
rich.notifications.sound = "airhorn"
assert.match(m.validate(rich), /notification sound/i)
rich.notifications.sound = "chime"
assert.equal(m.validate(rich), "")

const pomoBar = m.newBar("bar-tools", "bottom")
pomoBar.left = ["Pomodoro", "PowerPlan"]
pomoBar.center = ["NetworkTraffic"]
pomoBar.right = ["RecycleBin"]
pomoBar.settings = { Pomodoro: { focusMinutes: 30, showMode: true }, RecycleBin: { showSize: true } }
rich.bars.push(pomoBar)
const pomoDesktop = m.newTile("Pomodoro")
assert.equal(pomoDesktop.kind, "Pomodoro")
assert.equal(m.tileBaseHeight("Pomodoro"), 172)
rich.desktop.push(pomoDesktop)
assert.equal(m.validate(rich), "")
assert.deepEqual(m.parse(m.render(rich)), m.copy(rich))

// Item 1-16 additions: Dashboard rename, Clipboard settings, Gallery & Collage desktop widgets, Clock clickAction, Dock Launcher & Everything
assert.equal(m.hotzonePopups.find(p => p.id === "dashboard").name, "Dashboard")
assert.equal(m.hotkeyActions.find(a => a.id === "dashboard").name, "Dashboard")
assert.ok(m.hotzonePopupIds.includes("launcher") && m.hotkeyActionIds.includes("launcher"))
assert.ok(m.hotzonePopupIds.includes("quickDeck") && m.hotkeyActionIds.includes("quickDeck") && m.barMenuActionIds.includes("quickDeck"))
assert.equal(m.hotzonePopups.find(p => p.id === "quickDeck").name, "Quick Control")
assert.equal(m.hotkeyActions.find(a => a.id === "quickDeck").name, "Quick Control")
assert.equal(m.barMenuActions.find(a => a.id === "quickDeck").label, "Quick Control")
const defQc = m.quickControlSettings(m.defaults())
assert.equal(defQc.backdropScrim, true)
assert.equal(defQc.clickOutsideClose, true)
assert.equal(defQc.width, 476)
assert.equal(defQc.scrollStep, 2)
assert.equal(defQc.showMixer, true)
assert.deepEqual(defQc.actions, m.quickControlDefaultActions)
assert.ok(defQc.actions.includes("palette"))
assert.equal(m.screenshotSettings({}).mode, "snip")
assert.equal(m.themeSwitchSettings({}).light, "paper")
assert.equal(m.themeSwitchSettings({}).dark, "night")
const sharedControls = m.defaults()
sharedControls.screenshot = { mode: "command", command: "" }
assert.match(m.validate(sharedControls), /screenshot command/i)
sharedControls.screenshot.command = "capture.exe --region"
sharedControls.themeSwitch = { light: "mint", dark: "nord" }
sharedControls.quickTiles = ["Theme", "Screenshot", "launch:example"]
sharedControls.quickControl = { actions: ["palette", "launch:example"], shortcuts: [
    { id: "launch:example", name: "Terminal", command: "wt.exe" }
] }
assert.equal(m.validate(sharedControls), "")
const controlsRoundTrip = m.parse(m.render(sharedControls))
assert.equal(m.tileTitle(controlsRoundTrip, "launch:example"), "Terminal")
assert.equal(m.screenshotSettings(controlsRoundTrip).command, "capture.exe --region")
assert.equal(m.themeSwitchSettings(controlsRoundTrip).dark, "nord")
assert.equal(m.themeSwitchSettings(controlsRoundTrip).light, "mint")
const customQc = m.quickControlSettings({
    quickControl: {
        width: 999,
        scrollStep: 99,
        backdropScrim: false,
        actions: ["dnd", "launch:1", "lock", "bogus", "dnd"],
        shortcuts: [
            { id: "dnd", icon: "\ue734" },
            { id: "launch:1", name: "Terminal", command: "wt.exe", icon: "\ue756" }
        ]
    }
})
assert.equal(customQc.width, 620)
assert.equal(customQc.backdropScrim, false)
assert.equal(customQc.scrollStep, 20)
assert.equal(m.quickControlSettings({ quickControl: { scrollStep: 0 } }).scrollStep, 1)
assert.equal(m.quickControlSettings({ quickControl: { scrollStep: 6 } }).scrollStep, 6)
assert.deepEqual(customQc.actions, ["dnd", "launch:1", "lock"])
const resolvedQc = m.quickControlResolvedActions({ quickControl: customQc })
assert.equal(resolvedQc.length, 3)
assert.equal(resolvedQc[0].icon, "\ue734")
assert.equal(resolvedQc[1].name, "Terminal")
assert.equal(resolvedQc[1].command, "wt.exe")
assert.equal(resolvedQc[1].icon, "\ue756")
assert.equal(m.screenRecovery(m.defaults()), true)
assert.equal(m.screenRecovery(m.parse(m.render({...m.defaults(), screenRecovery: false}))), false)
assert.equal(m.autoUpdateCheck(m.defaults()), true)
assert.equal(m.autoUpdateCheck({ autoUpdateCheck: false }), false)
assert.equal(m.autoUpdateOnStartup(m.defaults()), true)
assert.equal(m.autoUpdateOnStartup({ autoUpdateOnStartup: false }), false)
assert.equal(m.autoUpdateIntervalHours(m.defaults()), 24)
assert.equal(m.autoUpdateIntervalHours({ autoUpdateIntervalHours: 0 }), 0)
assert.equal(m.autoUpdateIntervalHours({ autoUpdateIntervalHours: 6 }), 6)
assert.equal(m.autoUpdateIntervalHours({ autoUpdateIntervalHours: 12 }), 12)
assert.equal(m.autoUpdateIntervalHours({ autoUpdateIntervalHours: 168 }), 168)
assert.equal(m.autoUpdateIntervalHours({ autoUpdateIntervalHours: 99 }), 24)
assert.equal(m.validate(Object.assign(m.defaults(), { autoUpdateOnStartup: false, autoUpdateIntervalHours: 12 })), "")
assert.match(m.validate(Object.assign(m.defaults(), { autoUpdateOnStartup: "yes" })), /on startup/)
assert.match(m.validate(Object.assign(m.defaults(), { autoUpdateIntervalHours: 99 })), /update check interval/)
assert.ok(m.render(Object.assign(m.defaults(), { autoUpdateCheck: false })).includes("\nupdate_check: false\n"))
assert.ok(m.render(m.defaults()).includes("\nupdate_check: true\n"))
assert.equal(m.label("Launcher"), "App Launcher")
assert.deepEqual(Array.from(m.options.BrutClock.clickAction), ["dashboard", "popup"])
assert.deepEqual(Array.from(m.options.Taskbar.launcherPosition), ["start", "center", "end"])
assert.deepEqual(Array.from(m.options.Taskbar.everythingBackend), ["auto", "everything", "disk"])

const defClip = m.clipboardSettings(m.defaults())
assert.equal(defClip.maxItems, 100)
assert.equal(defClip.maxAgeDays, 0)
assert.equal(defClip.backdrop, "blur")
assert.equal(defClip.coverBars, true)
assert.equal(defClip.clickOutsideToClose, true)
rich.clipboard = {
    maxItems: 150, maxAgeDays: 14, maxTextKb: 256, maxImageMb: 12, autoCapture: true,
    backdrop: "mica", scrimOpacity: 55, panelOpacity: 92, coverBars: true,
    maxWidth: 1600, maxHeight: 900, clickOutsideToClose: true
}
assert.equal(m.validate(rich), "")
assert.deepEqual(m.parse(m.render(rich)), m.copy(rich))
rich.clipboard.maxItems = 5
assert.match(m.validate(rich), /clipboard max items/i)
rich.clipboard.maxItems = 150

// Gallery & Collage desktop widgets + deep array mergeWidget safety
const gal = m.newTile("Gallery")
gal.images = ["C:\\img1.png", "C:\\img2.png"]
gal.interval = 15
const col = m.newTile("Collage")
assert.equal(col.frameless, false)
col.frameless = true
col.preset = "scrapbook"
col.images = ["C:\\a.png", "C:\\b.png", "C:\\c.png"]
assert.equal(m.tileBaseWidth("Collage"), 344)
assert.equal(m.tileBaseHeight("Collage"), 256)
assert.equal(m.tileBaseHeight("Gallery"), 236)
{
    const state = m.defaults()
    const canvas = {...gal, galleryLayout:"canvas", canvasWidth:640, canvasHeight:380,
        frames:[m.galleryFrame(-50, 20, 430, 850, 1, -37), m.galleryFrame(800, 500, 300, 600, 0)]}
    state.desktop.push(canvas)
    assert.equal(canvas.frames[0].x, 0)
    assert.equal(canvas.frames[1].x, 700)
    assert.equal(canvas.frames[1].y, 400)
    assert.equal(m.validate(state), "")
    const saved = m.parse(m.render(state)).desktop[0]
    assert.equal(m.tileBaseWidth("Gallery",saved), 640)
    assert.equal(m.tileBaseHeight("Gallery",saved), 380)
    assert.deepEqual(saved.frames, m.copy(canvas.frames))
    assert.equal(saved.frames[0].rotation, -37)
    assert.equal(m.rotatedPhoto(160,90,2,90,true).width, 90)
    assert.ok(Math.abs(m.rotatedPhoto(160,90,2,90,false).height-160)<1e-6)
    canvas.frames[0].rotation = 181
    assert.ok(m.validate(state))
    canvas.frames[0].rotation = 0
    canvas.canvasHeight = 0
    assert.match(m.validate(state), /dimensions/)
    canvas.canvasHeight = 380
    canvas.frames[0].x = 999
    assert.match(m.validate(state), /within the canvas/)
}
assert.equal(m.collagePresets.length, 7)
assert.equal(gal.showCounter, true)
assert.equal(m.photoUrl('"C:\\Family #1\\100% summer.jpg"'), "file:///C:/Family%20%231/100%25%20summer.jpg")
assert.equal(m.photoUrl("file:///C:/Family%20%231/100%25%20summer.jpg"), "file:///C:/Family%20%231/100%25%20summer.jpg")
assert.equal(m.photoUrl("\\\\server\\pics\\a b.png"), "file://server/pics/a%20b.png")
{
    const photoConfig = m.defaults()
    const custom = {...m.newTile("Collage"), preset:"custom", customBands:[1,3,2], customWeights:[2,1,1], photoLimit:5, folder:"C:\\Pictures"}
    photoConfig.desktop.push(custom, {...gal,showCounter:false})
    assert.equal(m.validate(photoConfig), "")
    assert.deepEqual(m.parse(m.render(photoConfig)).desktop, m.copy(photoConfig.desktop))
    assert.equal(m.collageCapacity(custom), 6)
    assert.equal(m.collageRects(custom,300,200,6,45).length, 5)
    assert.equal(m.collageRects(custom,300,200,6,2).length, 2)
    assert.equal(m.collageRects(custom,300,200,6,45)[4].w, 300)
    assert.ok(m.collageRects(custom,300,200,6,45)[0].h > m.collageRects(custom,300,200,6,45)[1].h)
    for (const customColumns of [false,true]) {
        for (const preset of m.collagePresetIds.filter(p => p !== "scrapbook")) {
            const spec = {...custom, preset, customColumns, customBands:[6,6,6,6,6,6],customWeights:[6,1,2,6,3,1]}
            for (let limit = 1; limit <= m.collageCapacity(spec); ++limit) {
                const layout = m.collageRects({...spec,photoLimit:limit}, 232, 124, 16, 40)
                assert.equal(layout.length, limit)
                for (const slot of layout) {
                    assert.ok(slot.x >= 0 && slot.y >= 0 && slot.w >= 12 && slot.h >= 12)
                    assert.ok(slot.x + slot.w <= 232 && slot.y + slot.h <= 124)
                }
            }
        }
    }
    custom.customBands = [0,7]
    assert.match(m.validate(photoConfig), /rows or columns/)
}
rich.desktop.push(gal, col)
assert.equal(m.parse(m.render(rich)).desktop.at(-1).frameless, true)
assert.equal(m.validate(rich), "")
const baseForMerge = m.copy(rich)
const latestForMerge = m.copy(rich)
latestForMerge.desktop[rich.desktop.length - 1].x = 220
const editedCol = m.copy(col)
editedCol.caption = "Holiday Book"
assert.equal(m.mergeWidget(baseForMerge, latestForMerge, rich.desktop.length - 1, editedCol), "")
assert.equal(latestForMerge.desktop[rich.desktop.length - 1].x, 220)
assert.equal(latestForMerge.desktop[rich.desktop.length - 1].caption, "Holiday Book")

// OEM hotkey punctuation normalization (Win+\ -> win+backslash, etc.)
assert.equal(m.normalizeHotkey("Win+\\"), "win+backslash")
assert.equal(m.normalizeHotkey("Ctrl+Alt+/"), "ctrl+alt+slash")
assert.equal(m.normalizeHotkey("Alt+-"), "alt+minus")
assert.equal(m.normalizeHotkey("Ctrl+="), "ctrl+equal")
assert.equal(m.normalizeHotkey("Win+`"), "win+grave")
assert.equal(m.normalizeHotkey("Ctrl+["), "ctrl+bracketleft")
assert.equal(m.normalizeHotkey("Ctrl+]"), "ctrl+bracketright")
assert.equal(m.normalizeHotkey("Alt+Space"), "alt+space")

// Multi-monitor OSD & Toasts ("all"), native suppression opt-ins, and toast frame-connection
const defOsd = m.osdSettings(m.defaults())
const defNotif = m.notificationSettings(m.defaults())
assert.equal(defOsd.hideWindowsOsd, true)
assert.equal(defNotif.hideWindowsToasts, true)
assert.equal(defNotif.connectToFrame, true)
rich.osd = Object.assign({}, defOsd, { screen: "all", hideWindowsOsd: true })
rich.notifications = Object.assign({}, defNotif, { screen: "all", hideWindowsToasts: true, connectToFrame: true })
assert.equal(m.validate(rich), "")
assert.deepEqual(m.parse(m.render(rich)), m.copy(rich))
rich.notifications.connectToFrame = false
assert.equal(m.validate(rich), "")
assert.deepEqual(m.parse(m.render(rich)), m.copy(rich))

// 26-item batch additions: OSD lock keys + soundStyle, Toast backdrop + connectedStack, Privacy widget,
// NetworkTraffic consistentWidth, ActiveWindow placeholder, Performance per-metric colors, Collage/Gallery folder & Scrapbook options
assert.equal(defOsd.capslock, true)
assert.equal(defOsd.numlock, true)
assert.equal(defOsd.scrolllock, true)
assert.equal(defOsd.insertKey, true)
assert.equal(defOsd.soundStyle, "pop")
assert.equal(defNotif.connectedStack, true)
assert.equal(defNotif.backdrop, "none")
assert.equal(defNotif.opacity, 94)
rich.osd = Object.assign({}, defOsd, { sound: true, soundStyle: "marimba", capslock: true, numlock: false, scrolllock: true, insertKey: true })
rich.notifications = Object.assign({}, defNotif, { connectedStack: true, backdrop: "acrylic", opacity: 88 })
assert.equal(m.label("Privacy"), "Privacy indicator")
assert.ok(m.options.Privacy && m.options.Privacy.hideWhenIdle)
assert.ok(m.options.NetworkTraffic.consistentWidth && m.options.NetworkTraffic.minWidth)
assert.ok(m.options.ActiveWindow.showEmpty && m.options.ActiveWindow.emptyText && m.options.ActiveWindow.emptyIcon)
assert.ok(m.options.Performance.cpuColor && m.options.Performance.gpu1Color)
const scCol = m.newTile("Collage")
assert.equal(scCol.folder, "")
assert.equal(scCol.scrapbookCount, 4)
assert.equal(scCol.scrapbookScale, 52)
assert.equal(scCol.scrapbookTilt, 4)
assert.equal(scCol.scrapbookFrame, 6)
assert.equal(scCol.scrapbookTape, true)
assert.equal(scCol.transition, "fade")
const galFolder = m.newTile("Gallery")
assert.equal(galFolder.folder, "")
assert.equal(galFolder.random, false)
assert.equal(galFolder.transition, "fade")
assert.equal(defNotif.hideOnFullscreen, true)
rich.notifications.hideOnFullscreen = false
assert.equal(m.validate(rich), "")
assert.deepEqual(m.parse(m.render(rich)), m.copy(rich))

// FUNDING.yml parser for About page Support Me links
const fundingRaw = fs.readFileSync(".github/FUNDING.yml", "utf8")
const funding = m.parseFundingYaml(fundingRaw)
assert.equal(funding.length, 2)
assert.equal(funding[0].platform, "ko_fi")
assert.equal(funding[0].label, "Ko-fi")
assert.equal(funding[0].url, "https://ko-fi.com/dadangdut33")
assert.equal(funding[1].platform, "custom")
assert.equal(funding[1].label, "PayPal")
assert.equal(funding[1].url, "https://paypal.me/dadangdut33")
const multiFunding = m.parseFundingYaml("github: [alice, bob]\npatreon: carol\ncustom:\n  - https://buymeacoffee.com/dev\n  - saweria.co/dev\n")
assert.equal(multiFunding.length, 5)
assert.equal(multiFunding[0].url, "https://github.com/sponsors/alice")
assert.equal(multiFunding[1].url, "https://github.com/sponsors/bob")
assert.equal(multiFunding[2].url, "https://www.patreon.com/carol")
assert.equal(multiFunding[3].label, "Buy Me a Coffee")
assert.equal(multiFunding[4].label, "Saweria")

// 16-item batch additions: Clipboard+ tabOrder, Free hotzone 1% bounds, volumeBrightness hotzone,
// Performance multi-drive, Dashboard perf toggles, toast clickAction=openApp, Clock world clocks removed
assert.equal(m.options.BrutClock.showWorldClocks, undefined)
assert.ok(m.hotzonePopupIds.includes("volumeBrightness"))
const defClip2 = m.clipboardSettings(m.defaults())
assert.deepEqual(Array.from(defClip2.tabOrder), ["search", "history", "pinned", "todo", "notes"])
const customOrder = m.normalizeTabOrder(["notes", "history", "invalid", "notes"])
assert.deepEqual(Array.from(customOrder), ["notes", "history", "search", "pinned", "todo"])
const slimFree = m.normalizeHotzone({ edge: "free", popup: "volumeBrightness", fx: 0.01, fy: 0.01, fw: 0.01, fh: 0.01 }, "hz-slim")
assert.equal(slimFree.fx, 0.01)
assert.equal(slimFree.fw, 0.01)
assert.equal(slimFree.fh, 0.01)
assert.deepEqual(Array.from(m.selectedDrives({ drive: "C", drives: ["c", "G", "g"] })), ["C", "G"])
const defDashPerf = m.dashboardPerfSettings(m.defaults())
assert.equal(defDashPerf.cpu, true)
assert.equal(defDashPerf.storage, true)
assert.deepEqual(Array.from(defDashPerf.drives), [])
rich.dashboardPerf = { cpu: true, memory: true, gpu: false, storage: true, network: false, drives: ["C", "G"] }
rich.clipboard.tabOrder = ["history", "search", "pinned", "todo", "notes"]
rich.notifications.clickAction = "openApp"
rich.hotzones.zones.push(slimFree)
assert.equal(m.validate(rich), "")
assert.deepEqual(m.parse(m.render(rich)), m.copy(rich))

// Bar right-click menu customization + Windhawk Windows 11 Taskbar Styler tests
const defMenu = m.barMenuSettings(m.defaults())
assert.equal(defMenu.width, 248)
assert.equal(defMenu.maxHeight, 480)
assert.equal(defMenu.showHeaders, true)
assert.equal(defMenu.showIcons, true)
assert.equal(defMenu.widgetContextMenu, true)
assert.ok(defMenu.items.length >= 15)
assert.ok(defMenu.items.some(it => it.type === "builtin" && it.action === "launcher"))
assert.deepEqual(
    Array.from(defMenu.items.filter(it => it.enabled && it.type === "builtin").map(it => it.action)),
    ["wallpapers", "nextWallpaper", "addDesktopWidget", "takeScreenshot", "taskManager", "settings", "reloadYasb", "exitYasb"]
)
assert.equal(defMenu.items.filter(it => it.enabled && it.action === "takeScreenshot").length, 1)
assert.equal(m.barMenuActionMeta("takeScreenshot").label, "Take Screenshot")
const customCmd = m.newBarMenuEntry(defMenu.items, "custom", { label: "Terminal", glyph: "\ue756", kind: "command", command: "wt.exe" })
assert.equal(customCmd.type, "custom")
assert.equal(customCmd.kind, "command")
assert.equal(customCmd.command, "wt.exe")
const customUrl = m.newBarMenuEntry(defMenu.items, "custom", { label: "Display", glyph: "\ue7f4", kind: "url", url: "ms-settings:display" })
assert.equal(customUrl.kind, "url")
rich.barMenu = {
    width: 280,
    maxHeight: 520,
    showHeaders: true,
    showIcons: true,
    items: defMenu.items.concat([
        m.newBarMenuEntry(defMenu.items, "header", { label: "My Tools" }),
        customCmd,
        customUrl,
        m.newBarMenuEntry(defMenu.items, "separator")
    ])
}
assert.equal(m.validate(rich), "")
const badMenu = m.copy(rich)
assert.ok(m.barMenuSettings(m.parse(m.render(rich))).items.some(it => it.action === "takeScreenshot"))
badMenu.barMenu.width = 120
assert.ok(m.validate(badMenu).includes("width"))
const badItem = m.copy(rich)
badItem.barMenu.items.push({ id: "x", type: "invalid" })
assert.ok(m.validate(badItem).includes("entry type"))

// Windhawk Windows 11 Taskbar Styler JSON generation across presets (real DockLike & Win11 24H2-26H2 selectors)
for (const preset of ["floating", "pill", "strip", "acrylic"]) {
    const rawJson = m.buildWindhawkJson({
        preset, colorMode: "paper", hardShadow: true,
        showTray: preset === "strip", showWidgets: preset === "pill", showSearch: preset === "acrylic",
        height: 48, bottomMargin: 6
    })
    const parsed = JSON.parse(rawJson)
    assert.equal(parsed.theme, preset === "strip" ? "" : "DockLike")
    const vals = Object.values(parsed)
    assert.ok(vals.includes("Taskbar.TaskbarFrame > Grid#RootGrid > Taskbar.TaskbarBackground > Grid"))
    assert.ok(vals.some(v => typeof v === "string" && v.includes("Taskbar.TaskListButtonPanel@CommonStates > Grid > Border#BackgroundElement")))
    assert.ok(vals.includes("Rectangle#RunningIndicator"))
    if (preset !== "strip") {
        // Must NEVER clobber Grid#RootGrid or TaskbarFrameRepeater on DockLike (keeps DockLike centering math intact)
        assert.ok(!vals.includes("Taskbar.TaskbarFrame > Grid#RootGrid"))
        assert.ok(String(parsed["styleConstants[0]"]).startsWith("DockBackground="))
        assert.equal(parsed["styleConstants[2]"], "DockBottomGap=6")
    }
    if (preset === "acrylic") assert.ok(vals.some(v => typeof v === "string" && v.includes("AcrylicBrush")))
    if (preset === "floating") assert.ok(vals.includes("BorderThickness=2,2,5,5"))
    if (preset === "strip") assert.ok(vals.includes("StackPanel#SystemTrayFrameGrid, Grid#SystemTrayFrameGrid") && vals.includes("BackgroundSizing=OuterBorderEdge"))
    else assert.ok(vals.includes("Taskbar.TaskbarExtensionElement > ContentPresenter > SystemTray.SystemTrayFrame"))
    if (preset === "pill") assert.ok(vals.includes("Taskbar.AugmentedEntryPointButton#AugmentedEntryPointButton > Taskbar.TaskListButtonPanel#ExperienceToggleButtonRootPanel"))
    if (preset === "acrylic") assert.ok(vals.some(v => typeof v === "string" && v.includes("SearchUx.SearchUI.SearchButtonRootGrid#SearchBoxButtonRootPanel")))
}
// OSD per-event sound toggles default to true and round-trip cleanly
const defOsdSnd = m.osdSettings(m.defaults())
assert.equal(defOsdSnd.soundVolume, true)
assert.equal(defOsdSnd.soundBrightness, true)
assert.equal(defOsdSnd.soundMedia, false)
assert.equal(defOsdSnd.soundDnd, true)
assert.equal(defOsdSnd.soundLocks, true)
rich.osd.sound = true
rich.osd.soundVolume = false
rich.osd.soundLocks = true
rich.dock.taskbarMode = "windhawk"
rich.dock.windhawk = { preset: "pill", colorMode: "night", radius: 20, borderWidth: 2, hardShadow: true, height: 48, bottomMargin: 8, showTray: true, showWidgets: true, showSearch: false }
assert.equal(m.validate(rich), "")
assert.deepEqual(m.parse(m.render(rich)), m.copy(rich))

// Notification click action defaults to opening the sending app
assert.equal(m.notificationSettings(m.defaults()).clickAction, "openApp")
assert.equal(m.notificationSettings({ notifications: { clickAction: "dismiss" } }).clickAction, "dismiss")

// Decorative bottom frame border renders non-topmost so Windows auto-hide taskbar can always unhide,
// while legacy configs with always_on_top: true on bottom borders still parse seamlessly.
const frameState = m.defaults()
frameState.bars[0].edge = "left"
frameState.bars[0].style = "frame"
const frameYaml = m.render(frameState)
assert.equal(frameYaml.match(/hide_on_fullscreen: false/g).length, 4)
const hostFullscreen = frameYaml.replaceAll("hide_on_fullscreen: false", "hide_on_fullscreen: true")
assert.deepEqual(m.parse(hostFullscreen), frameState)
assert.equal(m.render(m.parse(hostFullscreen)), frameYaml)
assert.equal(m.parse(frameYaml.replace("hide_on_fullscreen: false", "hide_on_fullscreen: true")), null)
assert.ok(m.isStarterConfig(m.render(m.defaults(), "hostFullscreen")))
assert.ok(!m.isStarterConfig(hostFullscreen))
const bottomBlock = frameYaml.split("yasb-bar-bottom:")[1]
assert.ok(bottomBlock && bottomBlock.includes("always_on_top: false"), "Bottom frame border must render always_on_top: false")
assert.ok(frameYaml.split("yasb-bar-right:")[1].split("yasb-bar-bottom:")[0].includes("always_on_top: true"))
const legacyBorderYaml = m.render(frameState, "borderTop")
assert.ok(legacyBorderYaml.split("yasb-bar-bottom:")[1].includes("always_on_top: true"))
assert.deepEqual(m.parse(legacyBorderYaml), m.copy(frameState))

// Custom shell shortcuts + Windows default keybind blocker
const hkState = m.defaults()
hkState.hotkeys = {
    enabled: true,
    screen: "cursor",
    items: { launcher: { enabled: true, keys: "Alt+Space" } },
    custom: [
        m.newCustomHotkey([], { name: "Terminal", command: "wt.exe", keys: "Alt+Shift+T" })
    ],
    blocked: [
        m.newBlockedHotkey([], "Win+W", "Widgets Board"),
        m.newBlockedHotkey([], "Win+V", "Windows Clipboard")
    ]
}
assert.equal(m.validate(hkState), "")
assert.equal(m.hasActiveHotkeys(hkState), true)
assert.equal(m.hotkeySettings(hkState).custom.length, 1)
assert.equal(m.hotkeySettings(hkState).blocked.length, 2)
assert.deepEqual(m.parse(m.render(hkState)), m.copy(hkState))
const dupHk = m.copy(hkState)
dupHk.hotkeys.custom[0].keys = "Alt+Space"
assert.ok(m.validate(dupHk).includes("Duplicate hotkey"))
const blockOnly = m.defaults()
blockOnly.hotkeys = { enabled: true, screen: "cursor", items: {}, custom: [], blocked: [m.newBlockedHotkey([], "Win+C", "Copilot")] }
assert.equal(m.hasActiveHotkeys(blockOnly), true)

// Desktop Weather looks + Frameless Gallery dimensions & defaults
assert.equal(m.newTile("Weather").weatherStyle, "classic")
assert.equal(m.newTile("Gallery").frameless, false)
assert.equal(m.tileBaseWidth("Weather", { weatherStyle: "graph" }), 344)
assert.equal(m.tileBaseHeight("Weather", { weatherStyle: "graph" }), 216)
assert.equal(m.tileBaseWidth("Weather", { weatherStyle: "forecast" }), 336)
assert.equal(m.tileBaseWidth("Weather", { weatherStyle: "minimal" }), 216)
assert.equal(m.tileBaseHeight("Weather", { weatherStyle: "minimal" }), 124)

const panels = m.defaults()
assert.equal(m.wallpaperSettings(panels).shortcutEffects, true)
panels.wallpaper = {shortcutEffects:false}
assert.equal(m.wallpaperSettings(panels).shortcutEffects, false)
panels.wallpaper = {shortcutEffects:true}
assert.equal(m.wallpaperSettings(panels).shortcutEffects, true)
panels.dock.settings.Taskbar.everythingBackend = "disk"
assert.equal(m.launcherSettings(panels).backend, "disk")
panels.launcher = {files:false, backend:"auto", recent:false, remember:true}
assert.equal(m.launcherSettings(panels).backend, "auto")
assert.equal(m.quickMenu(panels, "dashboard").map(a => a.id).join(), "wallpapers,notes,tasks")
panels.quickMenus = {launcher:[], dashboard:["notes","notes","dashboard","unknown","volume","tasks","launcher"]}
assert.equal(m.quickMenu(panels, "launcher").length, 0)
assert.equal(m.quickMenu(panels, "dashboard").map(a => a.id).join(), "notes,volume,tasks,launcher")
assert.equal(m.quickMenu({quickMenus:{dashboard:["wallpapers","notes","tasks","launcher","volume","brightness","controlCenter","settings","taskmgr"]}}, "dashboard").length, 8)
assert.equal(m.dashboardChoices.find(t => t.id === "wellbeing").label, "Screen time")
const spectrum = m.newTile("Visualizer")
assert.equal(m.tileBaseWidth("Visualizer", spectrum), 356)
assert.equal(m.tileBaseHeight("Visualizer", spectrum), 152)
panels.desktop.push(spectrum)
panels.bars[0].left.push("Visualizer")
panels.bars[0].settings.Visualizer = {style:"dots", barCount:48, framerate:0, autoStretch:true, smoothness:20}
const savedPanels = m.parse(m.render(panels))
assert.equal(savedPanels.desktop[0].style, "spectrum")
assert.equal(savedPanels.bars[0].settings.Visualizer.barCount, 48)
assert.equal(savedPanels.bars[0].settings.Visualizer.autoStretch, true)
assert.equal(savedPanels.launcher.remember, true)
assert.equal(savedPanels.quickMenus.launcher.length, 0)
const withLaunch = m.defaults()
withLaunch.quickMenus = {dashboard:["launch:1","notes"],launcher:["notes"]}
withLaunch.dashboardShortcuts = [{id:"launch:1",name:"Terminal",command:'wt.exe -d "C:\\My Folder"',image:"C:/Icons/My App.png"}, {id:"notes",icon:"\ue8b7"}]
assert.equal(m.validate(withLaunch),"")
const dashboardSaved = m.quickMenu(m.parse(m.render(withLaunch)), "dashboard")
assert.equal(dashboardSaved[0].command,withLaunch.dashboardShortcuts[0].command)
assert.equal(dashboardSaved[0].image,"file:///C:/Icons/My%20App.png")
assert.equal(dashboardSaved[1].icon,"\ue8b7")
assert.notEqual(m.quickMenu(withLaunch,"launcher")[0].icon,"\ue8b7")
withLaunch.dashboardShortcuts[0].command = " "
assert.ok(m.validate(withLaunch))
assert.equal(defClip2.initialFocus, "history")
assert.equal(defClip2.pasteOnSelect, true)
assert.equal(defClip2.pasteDelayMs, 50)
assert.equal(m.lyricsSettings({}).dashboard, false)
assert.equal(m.lyricsSettings({}).underline, true)
assert.equal(m.lyricsSettings({}).fallback, true)
assert.equal(m.lyricsSettings({}).emptyMode, "compact")
assert.equal(m.lyricsSettings({}).collapsible, true)
assert.equal(m.lyricsSettings({}).underlineMode, "word")
assert.equal(m.lyricsSettings({}).manualOnly, false)
assert.equal(m.newTile("Visualizer").hideNoMedia, false)
assert.ok(m.options.Lyrics, "Missing options for Lyrics bar widget")
assert.ok(m.labels.Lyrics && m.meta("Lyrics").icon && m.meta("Lyrics").desc)
assert.equal(JSON.stringify(m.options.Media.popupLayout), JSON.stringify(["classic", "compact"]))
assert.equal(JSON.stringify(m.sortedOptionValues("squareSize", m.options.WindowsDesktops.squareSize)), JSON.stringify([16, 18, 20, 22]))
assert.equal(JSON.stringify(m.sortedOptionValues("updateInterval", m.options.Memory.updateInterval)), JSON.stringify([1000, 2000, 5000, 10000]))
assert.equal(m.optionControlSpec("Media", "popupWidth", m.options.Media.popupWidth).control, "slider")
assert.equal(m.optionControlSpec("Media", "maxLabelWidth", m.options.Media.maxLabelWidth).control, "slider")
assert.equal(m.optionControlSpec("Visualizer", "framerate", m.options.Visualizer.framerate).control, "combo")
assert.equal(m.optionControlSpec("Divider", "length", m.options.Divider.length).min, 6)
assert.equal(m.optionControlSpec("Divider", "length", m.options.Divider.length).max, 48)
assert.equal(JSON.stringify(m.sortedOptionValues("align", m.options.Lyrics.align)), JSON.stringify(["left", "center", "right"]))
assert.equal(m.optionControlSpec("Recording", "port", m.options.Recording.port).control, "number")
assert.equal(m.formatOptionValue("updateInterval", 1500), "1.5 s")
assert.equal(m.formatOptionValue("framerate", 0), "Match display")
assert.equal(JSON.stringify(m.lyricsSettings({}).providers), JSON.stringify(["lrclib", "netease", "petitlyrics", "kugou", "local"]))
assert.equal(m.lyricsSettings({}).romanization, true)
assert.equal(m.lyricsSettings({}).fallback, true)
assert.equal(m.lyricsSettings({}).searchCacheLimit, 30)
assert.equal(m.lyricsSettings({lyrics:{searchCacheLimit:0}}).searchCacheLimit, 0)
assert.equal(m.lyricsSettings({lyrics:{searchCacheLimit:250}}).searchCacheLimit, 250)
assert.equal(JSON.stringify(m.options.Tasks.showPomodoro), JSON.stringify([false, true]))
assert.ok(m.validate({...m.defaults(), lyrics: {source:"invalid"}}))
assert.ok(m.validate({...m.defaults(), lyrics: {offset: 5100}}))
assert.ok(m.validate({...m.defaults(), lyrics: {emptyMode: "bogus"}}))
assert.ok(m.validate({...m.defaults(), lyrics: {underlineMode: "bogus"}}))
assert.ok(m.validate({...m.defaults(), lyrics: {providers: ["lrclib", "nope"]}}))
assert.ok(m.validate({...m.defaults(), clipboard: {initialFocus:"invalid"}}))
assert.ok(m.validate({...m.defaults(), clipboard: {pasteDelayMs: 1500}}))
const extras = m.defaults()
extras.clipboard = {initialFocus:"notes", pasteOnSelect:false, pasteDelayMs:125}
assert.equal(m.lyricsSettings({}).mediaApp, "")
assert.equal(m.lyricsSettings({}).lyricsApp, "")
assert.ok(m.validate({...m.defaults(),lyrics:{lyricsApp:false}}))
extras.lyrics = {mediaApp:"Player A", lyricsApp:"Player B", romanization:true, source:"local", folder:"C:\\Lyrics", dashboard:true, offset:300, underline:false, underlineMode:"line", fallback:false, providers:["netease","lrclib","kugou","petitlyrics"], disabledProviders:["kugou"], emptyMode:"hide", collapsible:false, manualOnly:true}
extras.bars[0].left.push("Battery", "Recording", "ActiveKeys", "Reminder", "Agenda", "Lyrics")
extras.bars[0].settings.Media = {popupWidth:360, popupLayout:"compact", showLyrics:true}
extras.bars[0].settings.Lyrics = {maxWidth:320, fixedWidth:true, align:"left"}
extras.bars[0].settings.Tasks = {showPomodoro:true}
extras.desktop.push({...m.newTile("Music"), showLyrics:true}, {...m.newTile("Visualizer"), hideIdle:true, idleAfter:2800})
for (const effect of m.popupEffects) {
    extras.popupEffect = effect
    assert.equal(m.validate(extras), "")
    const roundTrip = m.parse(m.render(extras))
    assert.equal(roundTrip.popupEffect, effect)
    assert.equal(m.clipboardSettings(roundTrip).initialFocus, "notes")
    assert.equal(m.clipboardSettings(roundTrip).pasteOnSelect, false)
    assert.equal(m.clipboardSettings(roundTrip).pasteDelayMs, 125)
    assert.equal(m.lyricsSettings(roundTrip).offset, 300)
    assert.equal(m.lyricsSettings(roundTrip).mediaApp, "Player A")
    assert.equal(m.lyricsSettings(roundTrip).lyricsApp, "Player B")
    assert.equal(m.lyricsSettings(roundTrip).romanization, true)
    assert.equal(m.lyricsSettings(roundTrip).source, "local")
    assert.equal(m.lyricsSettings(roundTrip).underline, false)
    assert.equal(m.lyricsSettings(roundTrip).underlineMode, "line")
    assert.equal(m.lyricsSettings(roundTrip).dashboard, true)
    assert.equal(m.lyricsSettings(roundTrip).fallback, false)
    assert.equal(JSON.stringify(m.lyricsSettings(roundTrip).providers), JSON.stringify(["netease","lrclib","kugou","petitlyrics","local"]))
    assert.equal(JSON.stringify(m.lyricsSettings(roundTrip).disabledProviders), JSON.stringify(["kugou"]))
    assert.equal(m.lyricsSettings(roundTrip).emptyMode, "hide")
    assert.equal(m.lyricsSettings(roundTrip).collapsible, false)
    assert.equal(m.lyricsSettings(roundTrip).manualOnly, true)
    assert.equal(roundTrip.bars[0].settings.Media.popupWidth, 360)
    assert.equal(roundTrip.bars[0].settings.Media.popupLayout, "compact")
    assert.equal(roundTrip.bars[0].settings.Lyrics.maxWidth, 320)
    assert.equal(roundTrip.bars[0].settings.Lyrics.fixedWidth, true)
    assert.equal(roundTrip.bars[0].settings.Tasks.showPomodoro, true)
    assert.equal(roundTrip.desktop[0].showLyrics, true)
    assert.equal(roundTrip.desktop[1].idleAfter, 2800)
}
extras.popupEffect = "bad"
assert.ok(m.validate(extras))
// A weekly feed with an exception should populate only the two remaining dates.
const cal = vm.createContext({})
vm.runInContext(fs.readFileSync("widgets/Agenda/agenda.js", "utf8").replace(/^\.pragma library/m, ""), cal)
const feed = cal.parseIcs([
    "BEGIN:VCALENDAR", "VERSION:2.0", "BEGIN:VEVENT", "UID:review",
    "DTSTART:20270104T090000", "DTEND:20270104T093000", "SUMMARY:Design review",
    "RRULE:FREQ=WEEKLY;COUNT=3", "EXDATE:20270111T090000", "END:VEVENT", "END:VCALENDAR"
].join("\r\n"))
assert.equal(feed.events.length, 1)
const dates = cal.occurrenceStarts(feed.events[0], +new Date(2027, 0, 1), +new Date(2027, 1, 1))
assert.deepEqual(Array.from(dates, t => cal.dayKey(t)), ["2027-01-04", "2027-01-18"])
assert.ok(cal.parseIcs("invalid").error)
{
    const state = m.defaults()
    state.bars[0].right = ["NetworkTraffic"]
    assert.equal(m.networkSettings(state).enabled,true)
    assert.equal(m.networkSettings(state).days,30)
    assert.equal(m.networkSettings(state).kib,256)
    assert.equal(!!state.colorfulWidgets,false)
    state.networkHistory = {mode:"off",days:10,kib:64}
    state.colorfulWidgets = true
    assert.equal(m.validate(state),"")
    const config = m.parse(m.render(state))
    assert.equal(config.colorfulWidgets,true)
    assert.notEqual(m.colorfulTone("Volume"),m.colorfulTone("NetworkTraffic"))
    assert.deepEqual({...config.networkHistory},state.networkHistory)
    assert.equal(m.networkSettings(config).enabled,false)
    for (const invalid of [{days:731},{days:-1},{kib:4097},{kib:3},{kib:-1},{mode:"all"}]) {
        state.networkHistory = invalid
        assert.ok(m.validate(state))
    }
}
{
    const log = vm.createContext({})
    vm.runInContext(fs.readFileSync("shell/BrutShell/NetworkLog.js","utf8"),log)
    const now = +new Date(2026,11,31,15,14)
    const hour = log.hour(now)
    const start = log.snapshot({adapterName:"A", sessionDownloaded:200, sessionUploaded:100},now-5000)
    const next = {...start,at:now,down:300,up:120,downRate:50,upRate:4}
    const first = log.sample(start,next)
    assert.deepEqual([...first],[hour,100,20,50,4])
    for (const reset of [{adapter:"B"},{down:0},{up:0},{at:start.at},{at:now+100000}])
        assert.equal(log.sample(start,{...next,...reset},first),null)
    assert.deepEqual([...log.sample(next,{...next,at:now+5000,down:380,downRate:3},first)],[hour,180,20,50,4])
    const rows = Array.from({length:800},(_,i)=>[hour-(799-i)*3600000,30000,2000,i,300])
    const raw = log.encode(rows,now,90,4).raw
    assert.ok(Buffer.byteLength(raw)<=4096)
    const restored = log.decode(raw)
    assert.equal(restored.at(-1)[0],hour)
    assert.ok(restored.length>1 && restored.length<800)
    assert.equal(log.encode(rows,now,1,256).rows.length,24)
    assert.throws(()=>log.decode('{"version":1,"rows":[[1,2,-1,4,5]]}'))
    const week = log.period(rows,now,7)
    assert.equal(week.buckets.length,7)
    assert.equal(week.peakDown,799)
    assert.equal(week.buckets.at(-1).down,16*30000)
    assert.equal(log.period(log.nativeRows([{stamp:hour,downloaded:3,uploaded:7}]),now,1).up,7)
}
{
    const state = m.defaults()
    assert.equal(m.networkSettings(state).enabled,true)
    assert.equal(m.screenTimeSettings(state).enabled,true)
    if (!m.placed(state.bars[0]).includes("ScreenTime")) state.bars[0].right.push("ScreenTime")
    state.screenTime = {enabled:false,idle:2,goal:5}
    state.dashboardTabs = ["network","wellbeing","media"]
    state.desktop.push({...m.newTile("Gallery"),interval:10,random:true,randomInterval:true,minInterval:3})
    assert.equal(m.validate(state),"")
    const again = m.parse(m.render(state))
    assert.equal(m.screenTimeSettings(again).enabled,false)
    assert.equal(m.screenTimeSettings(again).dailyLimit, 5) // Legacy saved value
    assert.equal(m.screenTimeSettings({screenTime:{goal:5, dailyLimit:3}}).dailyLimit, 3)
    assert.match(m.validate({...state,screenTime:{dailyLimit:25}}), /daily limit/)
    assert.equal(again.desktop[0].minInterval,3)
    assert.deepEqual(Array.from(m.dashboardTabs(again),t => t.tab),[6,5,1])
    assert.ok(again.bars[0].right.includes("ScreenTime"))
    for (const ids of [[],["weather","weather"],["unknown"]]) {
        assert.ok(m.validate({...state,dashboardTabs:ids}))
    }
    assert.ok(m.validate({...state,screenTime:{goal:0}}))
    for (let i=0;i<100;++i) {
        const ms=m.photoDelay(again.desktop[0])
        assert.ok(ms >= 3000 && ms <= 10000)
        const photos = ["a","b","c","d","e"]
        const next = m.shuffledPhotos(photos,photos)
        assert.ok(next.every((v,i) => v !== photos[i]))
        assert.equal(new Set(next).size,5)
    }
    assert.equal(m.photoDelay({interval:0,randomInterval:true}),0)
    assert.equal(m.photoDelay({interval:10}),10000)
    state.desktop[0].minInterval=10
    assert.ok(m.validate(state))
    const activity=vm.createContext({})
    vm.runInContext(fs.readFileSync("shell/BrutShell/Activity.js","utf8"),activity)
    const midnight=+new Date(2026,11,31)
    const split=activity.add([],midnight+1000,5000)
    assert.equal(split[0][1],4000)
    assert.equal(activity.days(split,midnight+1000)[29].ms,1000)
    assert.equal(activity.trim(split,activity.startDay(midnight,29)).length,1)
    assert.equal(activity.elapsed(midnight,midnight+5000,true),5000)
    assert.equal(activity.elapsed(midnight,midnight+5000,false),0)
    assert.equal(activity.elapsed(midnight,midnight+300000,true),0)
    assert.throws(()=>activity.decode('{"version":1,"hours":[[10,-1]]}'))

    // Unlimited retention for Network history & Screen time, long gallery slider helpers, selective click-through, and File shelf
    assert.equal(m.formatPhotoInterval(0), "Off")
    assert.equal(m.formatPhotoInterval(3600), "1h")
    assert.equal(m.formatPhotoInterval(5400), "1h 30m")
    assert.equal(m.photoIntervalSteps[m.photoIntervalIndex(3600)], 3600)
    assert.ok(m.photoMinSteps(3600).includes(1800) && !m.photoMinSteps(3600).includes(3600))
    assert.equal(m.photoMinSteps(10).length, 9)

    const unlim = m.defaults()
    unlim.networkHistory = {mode:"always", days:0, kib:0}
    unlim.screenTime = {enabled:true, idle:5, dailyLimit:8, days:0}
    if (!m.placed(unlim.bars[0]).includes("FileShelf")) unlim.bars[0].right.push("FileShelf")
    unlim.dashboardTabs = ["overview", "files", "wellbeing", "network"]
    unlim.fileShelf = {
        categories: [
            {id:"downloads", name:"Downloads", path:"", icon:"\ue896", tone:"sky"},
            {id:"screenshots", name:"Screenshots", path:"%USERPROFILE%\\Pictures\\Screenshots", icon:"\ue722", tone:"pink"}
        ],
        maxPerCategory: 80, maxDepth: 4, showHidden: false, defaultView: "grouped"
    }
    unlim.desktop.push({...m.newTile("Music"), clickThrough: true, interactiveControls: true})
    assert.equal(m.validate(unlim), "")
    const unlimAgain = m.parse(m.render(unlim))
    assert.equal(m.networkSettings(unlimAgain).days, 0)
    assert.equal(m.networkSettings(unlimAgain).kib, 0)
    assert.equal(m.screenTimeSettings(unlimAgain).days, 0)
    assert.equal(m.fileShelfSettings(unlimAgain).categories.length, 2)
    assert.equal(m.fileShelfSettings(unlimAgain).defaultView, "grouped")
    assert.ok(m.dashboardTabs(unlimAgain).some(t => t.id === "files" && t.tab === 7))
    assert.equal(unlimAgain.desktop[0].interactiveControls, true)
    assert.ok(m.validate({...unlim, desktop: [{...m.newTile("Music"), interactiveControls: "yes"}]}))
    for (const kind of ["Gallery", "Collage"]) {
        const tile = {...m.newTile(kind), clickThrough:true, interactiveControls:true}
        assert.equal(tile.photoButtons, "always")
        assert.match(m.validate({...unlim, desktop:[{...tile, photoButtons:"bad"}]}), /photo buttons/)
        for (const photoButtons of ["hover", "hidden"]) {
            const layout = {...unlim, desktop:[{...tile, photoButtons}]}
            assert.equal(m.validate(layout), "")
            assert.equal(m.parse(m.render(layout)).desktop[0].photoButtons, photoButtons)
        }
    }
    assert.ok(m.validate({...unlim, fileShelf: {categories: []}}))
    // Higher File shelf limits (up to 1000 files per folder, depth 1-15)
    const deepShelf = m.defaults()
    deepShelf.fileShelf = {categories: [{id: "downloads", name: "Downloads", path: "", icon: "\ue896", tone: "sky"}], maxPerCategory: 1000, maxDepth: 15, showHidden: false, defaultView: "recent"}
    assert.equal(m.validate(deepShelf), "")
    assert.equal(m.fileShelfSettings(m.parse(m.render(deepShelf))).maxPerCategory, 1000)
    assert.equal(m.fileShelfSettings(m.parse(m.render(deepShelf))).maxDepth, 15)
    assert.ok(m.validate({...deepShelf, fileShelf: {...deepShelf.fileShelf, maxPerCategory: 1001}}))
    assert.ok(m.validate({...deepShelf, fileShelf: {...deepShelf.fileShelf, maxDepth: 16}}))

    deepShelf.fileShelf.categories[0].options = m.shelfOptions({maxDepth: 1, defaultView: "grouped"})
    const customShelf = m.fileShelfSettings(m.parse(m.render(deepShelf)))
    assert.equal(customShelf.maxDepth, 15)
    assert.equal(customShelf.categories[0].options.maxDepth, 1)
    assert.equal(customShelf.categories[0].options.defaultView, "grouped")
    deepShelf.fileShelf = {maxPerCategory:0, maxDepth:0, maxPerSubfolder:5}
    assert.equal(m.validate(deepShelf),"")
    const limits = m.fileShelfSettings(m.parse(m.render(deepShelf)))
    assert.equal(limits.maxPerCategory,0)
    assert.equal(limits.maxDepth,0)
    assert.equal(limits.maxPerSubfolder,5)
    assert.ok(m.validate({...deepShelf,fileShelf:{maxPerSubfolder:-1}}))

    // NetworkLog unlimited (days=0, kib=0) retains ancient rows without byte cap
    const netLog = vm.createContext({})
    vm.runInContext(fs.readFileSync("shell/BrutShell/NetworkLog.js","utf8"), netLog)
    const oldRows = [[midnight - 900 * 86400000, 1000, 500, 100, 50], [midnight, 2000, 800, 200, 80]]
    assert.equal(netLog.encode(oldRows, midnight + 1000, 0, 0).rows.length, 2)
    assert.equal(netLog.encode(oldRows, midnight + 1000, 30, 256).rows.length, 1)

    // Activity.trim unlimited (keepDays=0) keeps ancient hours
    const ancientAct = [[midnight - 400 * 86400000, 60000], [midnight, 120000]]
    assert.equal(activity.trim(ancientAct, midnight + 1000, 0).length, 2)
    assert.equal(activity.trim(ancientAct, midnight + 1000, 30).length, 1)

    // Per-app Digital Wellbeing tracking, timers, v1/v2 decodeFull, and trackApps setting
    assert.equal(m.screenTimeSettings(m.defaults()).trackApps, true)
    const noApps = m.defaults()
    noApps.screenTime = {enabled:true, idle:5, dailyLimit:8, days:30, trackApps:false}
    assert.equal(m.validate(noApps), "")
    assert.equal(m.screenTimeSettings(m.parse(m.render(noApps))).trackApps, false)
    assert.ok(m.validate({...noApps, screenTime: {trackApps: "yes"}}))
    assert.equal(activity.durationLong(96 * 60000), "1 hr, 36 min")
    assert.equal(activity.durationLong(28 * 60000), "28 min")
    let appMap = activity.addApp({}, midnight + 5000, "chrome", "Google Chrome", "C:\\Chrome\\chrome.exe", 96 * 60000)
    appMap = activity.addApp(appMap, midnight + 10000, "code", "VS Code", "C:\\VSCode\\Code.exe", 34 * 60000)
    const ranked = activity.appsForDay(appMap, midnight, {chrome: 60})
    assert.equal(ranked.length, 2)
    assert.equal(ranked[0].id, "chrome")
    assert.equal(ranked[0].overLimit, true)
    assert.equal(ranked[1].id, "code")
    assert.equal(ranked[1].overLimit, false)
    assert.ok(ranked[0].share > 0.7 && ranked[1].share > 0.2)
    const oldDayKey = String(midnight - 400 * 86400000)
    appMap[oldDayKey] = {notepad: {name: "Notepad", ms: 60000, path: ""}}
    assert.equal(Object.keys(activity.trimApps(appMap, midnight + 10000, 0)).length, 2)
    assert.equal(Object.keys(activity.trimApps(appMap, midnight + 10000, 30)).length, 1)
    const v2 = activity.decodeFull(JSON.stringify({version: 2, hours: [[midnight, 60000]], apps: appMap, timers: {chrome: 60}, timerInfoDismissed: true}))
    assert.equal(v2.timers.chrome, 60)
    assert.equal(v2.timerInfoDismissed, true)
    assert.equal(v2.apps[String(midnight)].chrome.name, "Google Chrome")
    const v1 = activity.decodeFull(JSON.stringify({version: 1, hours: [[midnight, 60000]]}))
    assert.equal(v1.hours.length, 1)
    assert.equal(v1.timerInfoDismissed, false)
    assert.equal(Object.keys(v1.apps).length, 0)

    // System monitor custom icons & per-GPU customization (gpuStyles)
    const perfCfg = m.defaults()
    if (!m.placed(perfCfg.bars[0]).includes("Performance")) perfCfg.bars[0].right.push("Performance")
    perfCfg.bars[0].settings.Performance = {
        cpu: true, memory: true, gpu: true, vram: true, gpus: [0, 1], gpuIndex: 0,
        cpuIcon: "\ue950", memoryIcon: "\ue964",
        gpuStyles: {
            "0": { label: "RTX", icon: "\ue7fc", color: "coral", mode: "ring", vramColor: "pink" },
            "1": { label: "iGPU", icon: "\ue7f4", color: "teal", mode: "graph", vramColor: "sky" }
        }
    }
    assert.equal(m.validate(perfCfg), "")
    const perfSaved = m.parse(m.render(perfCfg)).bars[0].settings.Performance
    assert.equal(perfSaved.cpuIcon, "\ue950")
    assert.equal(m.gpuStyle(perfSaved, 0).label, "RTX")
    assert.equal(m.gpuStyle(perfSaved, 0).color, "coral")
    assert.equal(m.gpuStyle(perfSaved, 1).label, "iGPU")
    assert.equal(m.gpuStyle(perfSaved, 1).icon, "\ue7f4")
    assert.equal(m.gpuStyle(perfSaved, 1).color, "teal")
    assert.equal(m.gpuStyle(perfSaved, 1).vramColor, "sky")
    perfCfg.bars[0].settings.Performance.gpuStyles = { "9": { color: "sky" } }
    assert.ok(m.validate(perfCfg))

    // Komorebi & GlazeWM v3 workspaces + control widgets and serverUri validation
    const wmCfg = m.defaults()
    wmCfg.bars[0].left.push("KomorebiWorkspaces", "KomorebiControl", "GlazewmWorkspaces", "GlazeWmControl")
    wmCfg.bars[0].settings.KomorebiWorkspaces = { showAppIcons: true, showWorkspaceLayer: true, hideEmptyWorkspaces: true }
    wmCfg.bars[0].settings.KomorebiControl = { showLabel: true, withWhkd: true, withMasir: true }
    wmCfg.bars[0].settings.GlazewmWorkspaces = { serverUri: "ws://127.0.0.1:6124", showAppIcons: true, monitorExclusive: false }
    wmCfg.bars[0].settings.GlazeWmControl = { motionWM: true, serverUri: "ws://127.0.0.1:6124", showLabel: true, showBindingMode: true }
    assert.equal(m.validate(wmCfg), "")
    const wmSaved = m.parse(m.render(wmCfg)).bars[0].settings
    assert.equal(wmSaved.GlazewmWorkspaces.serverUri, "ws://127.0.0.1:6124")
    assert.equal(wmSaved.GlazeWmControl.motionWM, true)
    assert.equal(wmSaved.GlazeWmControl.serverUri, "ws://127.0.0.1:6124")
    assert.equal(wmSaved.KomorebiControl.withMasir, true)
    assert.equal(m.colorfulTone("KomorebiControl"), "purple")
    assert.equal(m.colorfulTone("GlazeWmControl"), "teal")
    assert.equal(m.optionControlSpec("GlazeWmControl", "serverUri", m.options.GlazeWmControl.serverUri).control, "text")
    wmCfg.bars[0].settings.GlazeWmControl.serverUri = "http://bad-scheme:6123"
    assert.ok(m.validate(wmCfg))

    // Pomodoro & Note desktop caption defaults
    const pomoTile = m.newTile("Pomodoro")
    assert.equal(m.desktopCaption(pomoTile), "")
    pomoTile.captionFormat = "Deep Work"
    assert.equal(m.desktopCaption(pomoTile), "Deep Work")
    const noteTile = m.newTile("Note")
    assert.equal(m.desktopCaption(noteTile), "Note")
    noteTile.captionFormat = "'Legacy'"
    assert.equal(m.desktopCaption(noteTile), "Legacy")
}
{
    const state = m.defaults()
    state.bars[0].right.push("KeyboardInput")
    state.bars[0].settings.KeyboardInput = {showIcon:false,showCountry:true}
    assert.equal(m.validate(state),"")
    assert.equal(m.parse(m.render(state)).bars[0].settings.KeyboardInput.showCountry,true)
}
const compactDashboard = {...m.defaults(), dashboardCompactTabs:true}
assert.equal(m.validate(compactDashboard), "")
assert.equal(m.parse(m.render(compactDashboard)).dashboardCompactTabs,true)
assert.ok(m.validate({...compactDashboard, dashboardCompactTabs:1}))
{
    const dashboard = m.newTile("Dashboard")
    assert.ok(m.desktopKinds.includes("Dashboard") && dashboard.compactTabs)
    dashboard.startTab = "media"
    m.editTile(dashboard,1900,1050,85,1920,1080)
    assert.equal(dashboard.x + Math.round(m.tileBaseWidth("Dashboard")*.85),1920)
    assert.equal(dashboard.y + Math.round(m.tileBaseHeight("Dashboard")*.85),1080)
    const config = {...m.defaults(),desktop:[dashboard]}
    assert.equal(m.validate(config),"")
    assert.equal(m.parse(m.render(config)).desktop[0].startTab,"media")
    dashboard.startTab = "invalid"
    assert.ok(m.validate(config))
}
{
    const keys = m.defaults()
    keys.bars[0].right.push("ActiveKeys")
    keys.bars[0].settings.ActiveKeys = {openPopupOnClick:false}
    assert.equal(m.options.ActiveKeys.openPopupOnClick[0],true)
    assert.equal(m.parse(m.render(keys)).bars[0].settings.ActiveKeys.openPopupOnClick,false)
}
{
    // Bar & widget enable/disable toggles + slideOnly popup effect
    const toggled = m.defaults()
    toggled.popupEffect = "slideOnly"
    m.addBar(toggled)
    toggled.bars[1].enabled = false
    m.setWidgetDisabled(toggled.bars[0], "Weather", true)
    assert.equal(m.validate(toggled), "")
    const renderedToggled = m.render(toggled)
    assert.ok(!renderedToggled.includes("  bar-1:\n"))
    assert.ok(!renderedToggled.split("widgets:")[1].includes('"Weather"'))
    const parsedToggled = m.parse(renderedToggled)
    assert.equal(parsedToggled.bars[1].enabled, false)
    assert.equal(m.isWidgetDisabled(parsedToggled.bars[0], "Weather"), true)
    assert.equal(parsedToggled.popupEffect, "slideOnly")
}
// Both workspace widgets consume the same monitor snapshots. Keep the geometry independent of Qt.
{
    const map = vm.createContext({})
    vm.runInContext(fs.readFileSync("shell/BrutKit/components/Workspaces/WorkspaceMap.js", "utf8"), map)
    const left = { name: "Left", virtualX: -1280, virtualY: 0, width: 1280, height: 720, devicePixelRatio: 1.5 }
    const primary = { id: "main", x: 0, y: 0, isPrimary: true }
    const side = { id: "side", rect: { left: -1920, top: 0, right: 0, bottom: 1080 },
        children: [{ id: "a", name: "1", hasFocus: false }, { id: "b", name: "2" }] }
    const monitors = [primary, side]
    assert.equal(map.matchMonitor(monitors, "Left", [left], null), side)
    assert.equal(map.matchMonitor(monitors, "Removed", [], null), null)
    assert.equal(map.matchMonitor(monitors, "", [], left), side)
    const items = [{ id: "c", name: "1", parentId: "main" },
        { id: "a", name: "1", hasFocus: true, window_count: 2, parentId: "side" }]
    const visible = map.workspaceList(items, monitors, side)
    assert.equal(visible.length, 2)
    assert.equal(visible[0].focused, true)
    assert.equal(visible[0].windowCount, 2)
    assert.equal(visible[1].name, "2")
    assert.equal(side.children[0].hasFocus, false)
    assert.equal(map.workspaceList(items, monitors, primary).length, 1)
    assert.equal(map.workspaceList(items, monitors, null).length, 2)
    assert.equal(map.workspaceList([], [], null).length, 0)
}
{
    const cfg = m.defaults()
    assert.equal(m.options.GitHub.viewMode[0], "sparkline")
    assert.equal(m.options.GitHub.showLabel[0], false)
    assert.equal(m.options.GitHub.heatmapDays[0], 14)
    assert.equal(m.options.GitHub.showMonths[0], false)
    assert.equal(m.githubSettings(cfg).showMonths, true)
    const board = m.newTile("GitHub")
    assert.equal(m.tileBaseHeight("GitHub", board), m.tileBaseHeight("GitHub", {}))
    assert.match(m.validate({...cfg, desktop:[{...board,showStars:"no"}]}), /GitHub board/)
    cfg.desktop = [{...board,showMonths:false,showProfile:false,showStreak:false}]
    assert.equal(m.githubHeatmapDays(undefined), 14)
    assert.equal(m.githubHeatmapDays(0), 1)
    assert.equal(m.githubHeatmapDays(200), 112)
    assert.equal(m.githubSettings(cfg).heatmapPalette, "auto")
    cfg.github = {heatmapPalette: "unknown", heatmapColors: ["oops", "#abcdef"]}
    assert.equal(m.githubSettings(cfg).heatmapPalette, "auto")
    assert.equal(m.githubSettings(cfg).heatmapColors[0], m.githubGreens[0])
    assert.equal(m.githubSettings(cfg).heatmapColors[1], "#abcdef")
    m.addBar(cfg)
    cfg.github = {username: "octocat", showMonths: false, heatmapPalette: "custom",
        heatmapColors: ["#123456", "#223456", "#323456", "#423456", "#523456"]}
    cfg.bars[0].left.push("GitHub")
    cfg.bars[1].right.push("GitHub")
    cfg.bars[0].settings.GitHub = {viewMode: "sparkline", heatmapDays: 31, showMonths: true, showLabel: false}
    cfg.bars[1].settings.GitHub = {viewMode: "sparkline", heatmapDays: 7, showLabel: true}
    const restored = m.parse(m.render(cfg))
    assert.equal(m.githubSettings(restored).heatmapPalette, "custom")
    assert.deepEqual(Array.from(m.githubSettings(restored).heatmapColors), cfg.github.heatmapColors)
    assert.equal(m.githubSettings(restored).showMonths, false)
    assert.equal(restored.desktop[0].showProfile, false)
    assert.equal(restored.desktop[0].showMonths, false)
    assert.equal(restored.bars[0].settings.GitHub.showMonths, true)
    assert.equal(restored.bars[0].settings.GitHub.heatmapDays, 31)
    assert.equal(restored.bars[1].settings.GitHub.heatmapDays, 7)
    assert.equal(restored.bars[1].settings.GitHub.showLabel, true)
}
{
    const state = m.defaults()
    const zone = m.newFreeHotzone([], "")
    state.hotzones = {enabled: true, zones: [zone]}
    zone.enabled = true
    for (const action of m.motionHotzoneActions) {
        const scopes = action.id.startsWith("switcher ") ? ["", ...m.motionScopes] : [""]
        for (const scope of scopes) {
            zone.motionCommand = action.id + (scope ? " --scope " + scope : "")
            const saved = m.hotzoneSettings(m.parse(m.render(state))).zones[0]
            assert.equal(saved.motionCommand, zone.motionCommand)
            assert.equal(saved.popup, "")
            assert.ok(saved.enabled)
            assert.equal(m.hotzoneTarget(saved).id, action.id)
        }
    }
    zone.motionCommand = "switcher --next --scope invalid"
    assert.equal(m.hotzoneSettings(state).zones[0].enabled, false)
    assert.match(m.validate(state), /MotionWM/)
    zone.motionCommand = "toggle-overview"
    zone.popup = "dashboard"
    assert.match(m.validate(state), /MotionWM/)
    assert.equal(m.hotzoneSettings(state).zones[0].motionCommand, undefined)
}
// Repeatable widgets (e.g., Divider) can be placed multiple times with independent settings/paint.
{
    const state = m.defaults()
    const bar = state.bars[0]
    assert.equal(m.isRepeatable("Divider"), true)
    assert.equal(m.isRepeatable("BrutClock"), false)
    const d1 = m.nextWidgetKey(bar, "Divider")
    assert.equal(d1, "Divider")
    bar.left.push(d1)
    const d2 = m.nextWidgetKey(bar, "Divider")
    assert.equal(d2, "Divider#2")
    bar.center.push(d2)
    const d3 = m.nextWidgetKey(bar, "Divider")
    assert.equal(d3, "Divider#3")
    bar.right.push(d3)
    bar.settings.Divider = { dividerStyle: "line", length: 16 }
    bar.settings["Divider#2"] = { dividerStyle: "dots", length: 24 }
    bar.settings["Divider#3"] = { dividerStyle: "spacer", length: 12 }
    assert.equal(m.countWidget(bar, "Divider"), 3)
    assert.equal(m.label("Divider"), "Divider")
    assert.equal(m.label("Divider#2"), "Divider 2")
    assert.equal(m.label("Divider#3"), "Divider 3")
    assert.equal(m.widgetType("Divider#2"), "Divider")
    assert.equal(m.optionControlSpec("Divider#2", "length", m.options.Divider.length).max, 48)
    assert.equal(m.validate(state), "")

    const rendered = m.render(state)
    assert.match(rendered, /"Divider"/)
    assert.doesNotMatch(rendered, /\n\s+(left|center|right):.*Divider#2/)
    const parsed = m.parse(rendered)
    assert.ok(parsed)
    assert.equal(m.countWidget(parsed.bars[0], "Divider"), 3)
    assert.equal(parsed.bars[0].settings["Divider#2"].dividerStyle, "dots")
    assert.equal(parsed.bars[0].settings["Divider#3"].length, 12)

    // Disabling one copy omits only that copy from YAML.
    m.setWidgetDisabled(parsed.bars[0], "Divider#2", true)
    const disabledRender = m.render(parsed)
    assert.match(disabledRender, /left:.*Divider/)
    assert.doesNotMatch(disabledRender, /center:.*Divider/)
    assert.match(disabledRender, /right:.*Divider/)

    // Non-repeatable widgets still reject duplicates and invalid # suffixes.
    const bad = m.defaults()
    bad.bars[0].right.push("BrutClock")
    assert.match(m.validate(bad), /distinct widgets/i)
    const badSuffix = m.defaults()
    badSuffix.bars[0].right.push("BrutClock#2")
    assert.match(m.validate(badSuffix), /distinct widgets/i)
    const badIdx = m.defaults()
    badIdx.bars[0].right.push("Divider#1")
    assert.match(m.validate(badIdx), /distinct widgets/i)
}
// NetworkTraffic independent download/upload speed colors round-trip cleanly.
{
    const state = m.defaults()
    state.bars[0].settings.NetworkTraffic = { downloadColor: "green", uploadColor: "#ff6688" }
    assert.equal(m.validate(state), "")
    const parsed = m.parse(m.render(state))
    assert.equal(parsed.bars[0].settings.NetworkTraffic.downloadColor, "green")
    assert.equal(parsed.bars[0].settings.NetworkTraffic.uploadColor, "#ff6688")
}
// MotionWM style mode (Niri / Hyprland) config.toml parser and writer preserve comments and other sections.
{
    const prof = vm.createContext({ qsTr: s => s })
    vm.runInContext(fs.readFileSync("widgets/GlazeWmControl/Profiles.js", "utf8").replace(/^\.pragma library\s*/m, ""), prof)
    const sample = '# top comment\r\n[layout]\r\n# style comment\r\nstyle = "niri"\r\ndefault_mode = "equal_columns"\r\n\r\n[bar_compat]\r\nenabled = true\r\n'
    assert.equal(prof.style(sample), "niri")
    const hypr = prof.setStyle(sample, "hyprland")
    assert.equal(prof.style(hypr), "hyprland")
    assert.ok(hypr.includes("# style comment\r\nstyle = \"hyprland\"\r\n"))
    assert.ok(hypr.includes("[bar_compat]\r\nenabled = true"))
    const backToNiri = prof.setStyle(hypr, "niri")
    assert.equal(prof.style(backToNiri), "niri")
    const added = prof.setStyle("[other]\nfoo = 1\n", "niri")
    assert.equal(prof.style(added), "niri")
    assert.equal(prof.setStyle(sample, "invalid"), "")
}
assert.deepEqual(m.themeSyncSettings({themeSync:{colors:{vencord:{accent:"pink", ink:"#112233", face:"face", text:"oops", bad:"ink"}, fake:{ink:"text"}}}}).colors,
    {vencord:{accent:"pink", ink:"#112233"}})
const positioned = m.osdSettings({osd:{position:"bottom-left",positions:{volume:"top-right",locks:"top-center",media:"wrong"}}})
assert.equal(m.osdPosition(positioned,"volume"), "top-right")
assert.equal(m.osdPosition(positioned,"lock-off"), "top-center")
assert.equal(m.osdPosition(positioned,"brightness"), "bottom-left")
assert.equal(m.osdPosition(positioned,"media"), "bottom-left")
// Full per-function OSD overrides (style, screen, duration, offset, showPercent, showBar, sound, soundStyle)
const perKindOsd = m.osdSettings({
    osd: {
        position: "bottom-center", style: "pill", screen: "cursor", duration: 1800, offset: 48,
        showPercent: true, showBar: true, sound: false, soundStyle: "pop",
        overrides: {
            volume: { position: "right-center", style: "vertical", screen: "primary", duration: 1200, offset: 20, showPercent: false, showBar: true, sound: true, soundStyle: "glass" },
            media: { style: "card", position: "top-center", showBar: false }
        }
    }
})
assert.equal(m.osdHasOverrides(perKindOsd, "volume"), true)
assert.equal(m.osdOverrideCount(perKindOsd, "volume"), 9)
assert.equal(m.osdHasOverrides(perKindOsd, "brightness"), false)
const volCfg = m.osdConfigFor(perKindOsd, "volume")
assert.equal(volCfg.style, "vertical")
assert.equal(volCfg.position, "right-center")
assert.equal(volCfg.screen, "primary")
assert.equal(volCfg.duration, 1200)
assert.equal(volCfg.offset, 20)
assert.equal(volCfg.afterBars, false)
const barMargins = m.osdSettings({ osd: { afterBars: true, overrides: { volume: { afterBars: false } } } })
assert.equal(m.osdConfigFor(barMargins, "volume").afterBars, false)
assert.equal(m.osdConfigFor(barMargins, "brightness").afterBars, true)
assert.match(m.validate({ ...m.defaults(), osd: { afterBars: 1 } }), /bar spacing/)
assert.match(m.validate({ ...m.defaults(), osd: { overrides: { media: { afterBars: "yes" } } } }), /bar spacing/)
assert.equal(volCfg.offsetX, 20)
assert.equal(volCfg.offsetY, 20)
assert.equal(volCfg.showPercent, false)
assert.equal(volCfg.sound, true)
assert.equal(volCfg.soundStyle, "glass")
// Separate X/Y margins and center shifts with directional axis metadata
const xyOsd = m.osdSettings({
    osd: {
        position: "bottom-center", offset: 48, offsetX: 72, offsetY: 36, shiftX: -24, shiftY: 16,
        overrides: {
            volume: { position: "top-right", offsetX: 96, offsetY: 28 },
            brightness: { position: "left-center", offsetX: 60, shiftY: -40 }
        }
    }
})
assert.equal(m.validate({ ...m.defaults(), osd: xyOsd }), "")
assert.equal(m.osdConfigFor(xyOsd, "volume").offsetX, 96)
assert.equal(m.osdConfigFor(xyOsd, "volume").offsetY, 28)
assert.equal(m.osdConfigFor(xyOsd, "brightness").offsetX, 60)
assert.equal(m.osdConfigFor(xyOsd, "brightness").shiftY, -40)
assert.equal(m.osdConfigFor(xyOsd, "media").offsetX, 72)
assert.equal(m.osdConfigFor(xyOsd, "media").shiftX, -24)
assert.equal(m.osdAxisMeta("top-left").xEdge, "left")
assert.equal(m.osdAxisMeta("top-left").yEdge, "top")
assert.equal(m.osdAxisMeta("bottom-center").xEdge, "center")
assert.equal(m.osdAxisMeta("bottom-center").yEdge, "bottom")
assert.equal(m.osdAxisMeta("right-center").xEdge, "right")
assert.equal(m.osdAxisMeta("right-center").yEdge, "center")
assert.match(m.validate({ ...m.defaults(), osd: { offsetX: 999 } }), /horizontal margin/)
assert.match(m.validate({ ...m.defaults(), osd: { overrides: { volume: { shiftY: -999 } } } }), /vertical offset/)
const mediaCfg = m.osdConfigFor(perKindOsd, "media")
assert.equal(mediaCfg.style, "card")
assert.equal(mediaCfg.position, "top-center")
assert.equal(mediaCfg.showBar, false)
assert.equal(mediaCfg.duration, 1800)
const briCfg = m.osdConfigFor(perKindOsd, "brightness")
assert.equal(briCfg.style, "pill")
assert.equal(briCfg.position, "bottom-center")
assert.equal(briCfg.sound, false)
const badOsdOv = { ...m.defaults(), osd: { overrides: { volume: { style: "bogus" } } } }
assert.match(m.validate(badOsdOv), /OSD style/)
const badOsdDur = { ...m.defaults(), osd: { overrides: { media: { duration: 100 } } } }
assert.match(m.validate(badOsdDur), /duration/)
const goodOsdOv = { ...m.defaults(), osd: perKindOsd }
assert.equal(m.validate(goodOsdOv), "")
// ControlCenter quick-status indicator + menu visibility options and Systray pinning options
assert.deepEqual(Object.keys(m.options.ControlCenter), [
    "showNetwork", "showVolume", "showVolumePercent", "showBluetooth", "showBattery", "showBatteryPercent",
    "menuPower", "menuSpeaker", "menuBrightness", "menuTiles", "menuWeather", "menuMedia"
])
assert.equal(m.options.Systray.showBattery, undefined)
assert.ok(Array.isArray(m.options.Systray.labelPosition) && Array.isArray(m.options.Systray.pinModifier))
assert.deepEqual(m.options.RecycleBin.showRule, ["always", "either", "both", "items", "size"])
assert.ok(Array.isArray(m.options.RecycleBin.minItems) && Array.isArray(m.options.RecycleBin.minSizeMB))
const oldBin = m.defaults()
oldBin.bars[0].settings = { RecycleBin: { hideWhenEmpty: true, showCount: false } }
assert.deepEqual(m.parse(m.render(oldBin)).bars[0].settings.RecycleBin, { showRule: "items", showCount: false })
oldBin.bars[0].settings.RecycleBin.showRule = "always"
assert.equal(m.parse(m.render(oldBin)).bars[0].settings.RecycleBin.showRule, "always")
// Per-popup hotzone options and Launcher popup/overlay display modes
assert.deepEqual(m.options.Launcher.displayMode, ["popup", "overlay"])
assert.deepEqual(m.options.Taskbar.launcherMode, ["popup", "overlay"])
assert.equal(m.hotzoneHasOptions("volume"), true)
assert.equal(m.hotzoneHasOptions("launcher"), true)
assert.equal(m.hotzoneHasOptions("dashboard"), false)
assert.deepEqual(m.hotzonePopupOptions("launcher", {}), { launcherMode: "popup" })
assert.deepEqual(m.hotzonePopupOptions("volume", { volumeStep: 10, invertWheel: true, showDevices: false }), { volumeStep: 10, invertWheel: true, showDevices: false })
const ccDef = m.hotzonePopupOptions("controlCenter", {})
assert.equal(ccDef.showPower, true)
assert.equal(ccDef.showVolume, true)
assert.equal(ccDef.showTiles, true)
assert.equal(ccDef.showMedia, true)
assert.ok(Array.isArray(ccDef.tiles) && ccDef.tiles.length === 6)
const hzWithOpts = m.hotzoneSettings({
    hotzones: {
        enabled: true,
        zones: [
            { id: "z-vol", popup: "volume", edge: "right", options: { volumeStep: 10, invertWheel: true, launcherMode: "overlay" } },
            { id: "z-ln", popup: "launcher", edge: "top-left", options: { launcherMode: "overlay" } },
            { id: "z-cc", popup: "controlCenter", edge: "top-right", options: { volumeStep: 6, brightnessStep: 8, showWeather: false, showPower: false, tiles: ["Wi-Fi", "Palette"] } }
        ]
    }
})
assert.deepEqual(hzWithOpts.zones[0].options, { volumeStep: 10, invertWheel: true })
assert.deepEqual(hzWithOpts.zones[1].options, { launcherMode: "overlay" })
assert.deepEqual(hzWithOpts.zones[2].options, { volumeStep: 6, brightnessStep: 8, showPower: false, showWeather: false, tiles: ["Wi-Fi", "Palette"] })
assert.equal(m.validate({ ...m.defaults(), hotzones: hzWithOpts }), "")
assert.match(m.validate({ ...m.defaults(), hotzones: { enabled: true, zones: [{ id: "z1", popup: "volume", edge: "right", align: "center", options: { volumeStep: 99 } }] } }), /volume scroll step/)
assert.match(m.validate({ ...m.defaults(), hotzones: { enabled: true, zones: [{ id: "z2", popup: "launcher", edge: "left", align: "center", options: { launcherMode: "bogus" } }] } }), /Launcher display mode/)
assert.match(m.validate({ ...m.defaults(), hotzones: { enabled: true, zones: [{ id: "z3", popup: "notes", edge: "bottom", align: "center", options: { defaultTone: "neon" } }] } }), /quick-note color/)
assert.match(m.validate({ ...m.defaults(), hotzones: { enabled: true, zones: [{ id: "z4", popup: "controlCenter", edge: "top-right", options: { tiles: ["NotATile"] } }] } }), /quick tiles/)
for (const hardwareProvider of m.hardwareProviders) {
    const draft = {...m.defaults(), hardwareProvider}
    assert.equal(m.validate(draft), "")
    assert.equal(m.hardwareProvider(m.parse(m.render(draft))), hardwareProvider)
}
assert.equal(m.hardwareProvider(m.defaults()), "auto")
assert.match(m.validate({...m.defaults(), hardwareProvider:"unknown"}),/hardware monitor/)
const sensorState = m.defaults()
const meters = sensorState.bars[0].settings.Performance = {cpu:false,memory:false,gpus:[0,1],sensors:{
    gpu1Power:{enabled:true, mode:"graph + text",color:"#DD3344",scale:350},cpuTemp:{enabled:true}
}}
assert.equal(m.validate(sensorState),"")
assert.deepEqual(m.parse(m.render(sensorState)).bars[0].settings.Performance,meters)
assert.deepEqual(m.sensorOptions("Performance",meters).filter(s=>s.enabled).map(s=>s.key),["cpuTemp","gpu1Power"])
assert.equal(m.sensorOptions("Cpu",meters).length,2)
assert.equal(m.barMeters("Performance", meters).map(x => x.id).join(","), "cpuTemp,gpu1Power")
const grouped = {...meters, cpu:true, memory:true, gpu:true, gpuMode:"value only",disk:true, drives:["C","D"]}
const barReadings = m.barMeters("Performance", grouped)
assert.equal(barReadings.map(x => x.id).join(","), "cpu,cpuTemp,memory,gpu-0,gpu-1,gpu1Power,disk-C,disk-D")
assert.equal(m.meterMode(grouped,barReadings[4]),"value only")
assert.equal(m.meterMode(grouped,barReadings[5]),"graph + text")
const inherited = { display: "text", cpuMode: "graph", gpuMode: "ring", gpus: [0, 1],
    gpuStyles: { 0: { mode: "ring + text" } }, sensors: { gpu0Temp: { mode: "inherit", enabled: true } } }
const sensorModes = () => Object.fromEntries(m.sensorOptions("Performance", inherited)
    .map(sensor => [sensor.key, m.meterMode(inherited, { sensor })]))
assert.equal(sensorModes().cpuTemp, "graph")
assert.equal(sensorModes().gpu0Temp, "ring + text")
assert.equal(sensorModes().gpu0Power, "ring + text")
assert.equal(sensorModes().gpu1Temp, "ring")
assert.equal(sensorModes().memoryPower, "text")
assert.equal(sensorModes().diskTemp, "text")
inherited.gpuStyles[0].mode = "inherit"
assert.equal(sensorModes().gpu0Temp, "ring")
inherited.gpuMode = "inherit"
assert.equal(sensorModes().gpu0Temp, "text")
meters.sensors.cpuTemp.mode = "value only"
assert.equal(m.validate(sensorState),"")
assert.equal(m.parse(m.render(sensorState)).bars[0].settings.Performance.sensors.cpuTemp.mode,"value only")
meters.sensors.cpuTemp.scale = -42
assert.match(m.validate(sensorState),/sensor/)
{
    const processes = vm.createContext({})
    vm.runInContext(fs.readFileSync("widgets/Performance/ProcessRows.js","utf8"), processes)
    const rows = [{pid:7,name:"Editor",ticks:"123",cpuMs:200,ram:52,threads:6},
                  {pid:8,name:"Editor",ticks:"124",cpuMs:100,ram:17,threads:2}]
    const first = processes.measure(rows,1000,4,{})
    assert.equal(rows[0].cpu,null)
    rows[0].cpuMs += 2000
    rows[1].ticks = "125"
    processes.measure(rows,3000,4,first)
    assert.equal(rows[0].cpu,25)
    assert.equal(rows[1].cpu,null)
    const grouped = processes.visibleRows(rows,"edi",true,"ram",true)
    assert.equal(grouped.length,1)
    assert.equal(grouped[0].ram,69)
    assert.equal(grouped[0].threads,8)
    assert.equal(grouped[0].pid,null)
    assert.equal(processes.visibleRows(rows,"8",false,"cpu",true)[0].pid,8)
    assert.equal(processes.visibleRows(rows,"",false,"ticks",true)[0].pid,8)
}
{
    const obsState = m.defaults()
    obsState.bars[0].right.push("Recording")
    obsState.bars[0].settings.Recording = {hideWhenIdle:false, showStreaming:true, showDuration:true, host:"127.0.0.1", port:4456, password:"secret-obs-password"}
    assert.equal(m.validate(obsState), "")
    const obsRoundTrip = m.parse(m.render(obsState))
    assert.deepEqual(obsRoundTrip.bars[0].settings.Recording, obsState.bars[0].settings.Recording)
    assert.equal(m.optionControlSpec("Recording", "password", m.options.Recording.password).control, "password")
    assert.equal(m.optionControlSpec("Recording", "host", m.options.Recording.host).control, "text")
    assert.equal(m.optionControlSpec("Recording", "port", m.options.Recording.port).control, "number")
}
// FileShelf gallery default view + Lyrics playback source rules & app matching
{
    const fsState = m.defaults()
    fsState.fileShelf = Object.assign({}, m.fileShelfSettings(fsState), { defaultView: "gallery" })
    assert.equal(m.validate(fsState), "")
    assert.equal(m.fileShelfSettings(m.parse(m.render(fsState))).defaultView, "gallery")
    fsState.fileShelf.defaultView = "bogus"
    assert.ok(m.validate(fsState))

    const lyrState = m.defaults()
    const defLyr = m.lyricsSettings(lyrState)
    assert.equal(defLyr.mediaRule, "priority")
    assert.equal(defLyr.lyricsRule, "priority")
    lyrState.lyrics = Object.assign({}, defLyr, { mediaApp: "Spotify", mediaRule: "enforce", lyricsApp: "Apple Music", lyricsRule: "priority" })
    assert.equal(m.validate(lyrState), "")
    const lyrRoundTrip = m.lyricsSettings(m.parse(m.render(lyrState)))
    assert.equal(lyrRoundTrip.mediaApp, "Spotify")
    assert.equal(lyrRoundTrip.mediaRule, "enforce")
    assert.equal(lyrRoundTrip.lyricsApp, "Apple Music")
    assert.equal(lyrRoundTrip.lyricsRule, "priority")
    const playback = m.playbackSources({...lyrRoundTrip, mediaFallbacks:[" VLC ", "vlc.exe", "Spotify.exe", "mpv"],
        lyricsFallbacks:["Spotify", "VLC"]})
    assert.deepEqual(playback.mediaFallbacks, ["VLC", "mpv"])
    assert.deepEqual(m.playbackOrder(playback, "media"), ["Spotify"])
    lyrState.lyrics = {...playback, mediaRule:"priority"}
    const priorities = m.lyricsSettings(m.parse(m.render(lyrState)))
    assert.deepEqual(m.playbackOrder(priorities, "media"), ["Spotify", "VLC", "mpv"])
    assert.deepEqual(m.playbackOrder(priorities, "lyrics"), ["Apple Music", "Spotify", "VLC"])
    assert.deepEqual(m.playbackSources({...priorities, mediaApp:""}).mediaFallbacks, [])
    assert.match(m.validate({...lyrState, lyrics:{mediaFallbacks:"VLC"}}), /fallback apps/)
    assert.match(m.validate({...lyrState, lyrics:{lyricsFallbacks:[null]}}), /fallback apps/)
    lyrState.lyrics.mediaRule = "strict"
    assert.match(m.validate(lyrState), /Priority or Enforce/)

    assert.equal(m.matchesMediaApp("Spotify", "Spotify", "", "Spotify.exe"), true)
    assert.equal(m.matchesMediaApp("Spotify", "", "SpotifyAB.SpotifyMusic_zpdnekdrzrea0!Spotify", ""), true)
    assert.equal(m.matchesMediaApp("Apple Music", "", "AppleInc.AppleMusicWin_nzyj5cx40ttqa!App", ""), true)
    assert.equal(m.matchesMediaApp("Audio.exe", "Audio", "mock.app", ""), true)
    assert.equal(m.matchesMediaApp("Spotify", "Google Chrome", "chrome.exe", "chrome.exe"), false)
}
// Bluetooth, Display, Accessibility & AirplaneMode widgets + Control Center / Quick Control integration
{
    const sysState = m.defaults()
    for (const w of ["Bluetooth", "Display", "Accessibility", "AirplaneMode"]) {
        assert.ok(m.options[w], "Missing widget options for " + w)
        assert.ok(m.labels[w], "Missing widget label for " + w)
        assert.ok(m.meta(w).icon, "Missing widget meta icon for " + w)
        sysState.bars[0].right.push(w)
    }
    sysState.quickTiles = ["Wi-Fi", "Bluetooth", "Display", "Accessibility", "Airplane mode", "Palette"]
    sysState.quickControl = { actions: ["dnd", "wifi", "bt", "display", "accessibility", "airplane"] }
    assert.equal(m.validate(sysState), "")
    const rt = m.parse(m.render(sysState))
    assert.deepEqual(m.tileOrder(rt), sysState.quickTiles)
    assert.deepEqual(m.quickControlSettings(rt).actions, sysState.quickControl.actions)
}
console.log("Shell model tests passed")
