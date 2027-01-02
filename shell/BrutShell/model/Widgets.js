.pragma library
.import "Performance.js" as Performance
.import "Appearance.js" as Appearance

var toggles = [true, false]

var mediaTransitions = [
    { id: "fade", name: "Fade" },
    { id: "slide", name: "Slide" },
    { id: "zoom", name: "Zoom" },
    { id: "none", name: "None" }
]
var mediaTransitionIds = mediaTransitions.map(t => t.id)

function widgetId(name) { return name === "SpeakerWave" ? "Visualizer" : name }

var spectrumStyles = ["wave", "bars", "dots", "spectrum", "steps", "ribbon", "mirror", "orbit"]
var spectrumRates = [0, 15, 24, 30, 48, 60, 75, 90, 120, 144, 165, 180, 240]
var workspaceTileStyles = ["brutal", "pill", "flat", "dot", "underline"]
var workspaceTileStyleOpts = {
    tileStyle: workspaceTileStyles,
    focusedTone: [""],
    activeTone: [""],
    populatedTone: [""],
    emptyTone: [""],
    borderTone: [""]
}
var options = {
    Battery: {hideOnAC: [false, true], showEstimate: [false, true], lowThreshold: [20, 15, 25, 30]},
    KeyboardInput: {showIcon: toggles, showCountry: [false, true], showInputMethod: toggles},
    ActiveKeys: {openPopupOnClick: toggles, hideWhenIdle: toggles, showCaps: toggles, showNum: toggles, showScroll: toggles, showInsert: [false,true]},
    Recording: {hideWhenIdle: toggles, showStreaming: toggles, showDuration: toggles, host: ["localhost"], port: [4455, 4444], password: [""], iconSize: [15, 18, 20, 22]},
    Reminder: {showLabel: toggles, hideWhenIdle: [false, true]},
    Agenda: {showLabel: toggles},
    ScreenTime: {showLabel: toggles, hideWhenIdle: [false, true]},
    FileShelf: {showLabel: toggles, showCount: toggles, iconSize: [15, 18, 20, 22]},
    AiUsage: {viewMode: ["bars", "summary", "compact", "icon"], showCodex: toggles, showClaude: toggles,
        showAntigravity: toggles, showResetTime: toggles, iconSize: [15, 18, 20, 22]},
    GitHub: {viewMode: ["sparkline", "streak", "today", "notifications", "icon"], heatmapDays: [14], showMonths: [false, true], barFormat: [""], showLabel: [false, true],
        iconSize: [15, 18, 20, 22]},
    PowerMenu: {iconSize: [15, 18, 20, 22]},
    WindowsDesktops: Object.assign({tileStyle: workspaceTileStyles, squareSize: [20, 16, 18, 22], scrollSwitching: toggles,
        hideWhenOtherWmConnected: [false, true], focusedTone: [""], populatedTone: [""], emptyTone: [""], borderTone: [""]}),
    KomorebiWorkspaces: Object.assign({tileStyle: workspaceTileStyles, squareSize: [22, 18, 20, 24, 28], showLabels: toggles, showAppIcons: [false, true],
        maxIcons: [3, 1, 2, 4, 6], hideDuplicates: toggles, hideFloating: toggles,
        hideEmptyWorkspaces: [false, true], showWorkspaceLayer: [false, true],
        enableScrollSwitching: toggles, reverseScrollDirection: [false, true], hideIfOffline: toggles,
        focusedTone: [""], populatedTone: [""], emptyTone: [""], borderTone: [""]}),
    KomorebiControl: {iconSize: [18, 14, 16, 20, 22], showLabel: [false, true], hideIfOffline: [false, true],
        withWhkd: toggles, withMasir: [false, true], withBar: [false, true]},
    GlazewmWorkspaces: Object.assign({tileStyle: workspaceTileStyles, serverUri: ["ws://localhost:6123"], monitorExclusive: toggles, squareSize: [22, 18, 20, 24, 28],
        showLabels: toggles, showAppIcons: [false, true], maxIcons: [3, 1, 2, 4, 6],
        hideDuplicates: toggles, hideFloating: [false, true],
        enableScrollSwitching: toggles, reverseScrollDirection: [false, true], hideIfOffline: toggles}, workspaceTileStyleOpts),
    GlazeWmControl: {motionWM: [false, true], serverUri: ["ws://localhost:6123"], iconSize: [18, 14, 16, 20, 22],
        showLabel: [false, true], showBindingMode: toggles, monitorExclusive: toggles, hideIfOffline: [false, true]},
    MotionWmWorkspaces: Object.assign({tileStyle: workspaceTileStyles, serverUri: ["ws://localhost:6123"], monitorExclusive: toggles, squareSize: [22, 18, 20, 24, 28],
        showLabels: toggles, enableScrollSwitching: toggles, reverseScrollDirection: [false, true], hideIfOffline: toggles}, workspaceTileStyleOpts),
    MotionWmControl: {serverUri: ["ws://localhost:6123"], iconSize: [18, 14, 16, 20, 22],
        showLabel: [false, true], hideIfOffline: [false, true]},
    MotionWmKeybinds: {configPath: [""], showDefaults: toggles, showLabel: [false, true],
        hideIfOffline: [false, true], iconSize: [16, 14, 18, 20, 22]},
    ActiveWindow: {maxLength: [32, 16, 24, 48], monitorExclusive: [false, true],
        showEmpty: [false, true], emptyText: ["Desktop", "Workspace", "Ready", ""],
        emptyIcon: ["\ue7f4", "\ue80f", "\ue737", "\ue734"]},
    Media: {popupWidth: [280, 320, 360, 420, 480], popupLayout: ["classic", "compact"], showLyrics: [false, true], hideEmpty: toggles, hidePaused: [false, true], showThumbnail: toggles,
        showTitle: toggles, showArtist: toggles, showProgress: [false, true],
        controls: ["play", "all", "none"], verticalTitle: [false, true], maxLabelWidth: [220, 100, 160, 280]},
    Lyrics: {maxWidth: [240, 140, 200, 320, 420], fixedWidth: [false, true], align: ["center", "left", "right"],
        showIcon: toggles, showProgress: toggles, scrollLong: toggles, showRomanization: [false, true],
        hideEmpty: [false, true],
        missingText: ["track", "icon", "message", "hide"], idleText: ["icon", "track", "message", "hide"],
        hidePaused: [false, true], verticalMode: ["icon", "hide"], iconSize: [15, 18, 20, 22]},
    Visualizer: {style: spectrumStyles, length: [84], barCount: [21], autoStretch: [false, true],
        sensitivity: [65], smoothness: [32], autoGain: toggles, hideIdle: toggles, hideNoMedia: [false, true],
        idleAfter: [2000], framerate: spectrumRates},
    ControlCenter: {showNetwork: [false, true], showVolume: [false, true], showVolumePercent: [false, true],
        showBluetooth: [false, true], showBattery: [false, true], showBatteryPercent: [false, true],
        menuPower: toggles, menuSpeaker: toggles, menuBrightness: toggles, menuTiles: toggles,
        menuWeather: toggles, menuMedia: toggles},
    Cpu: Object.assign({}, Performance.meterOptions, {graphGrid: toggles}),
    Memory: Object.assign({}, Performance.meterOptions, {updateInterval: [5000, 1000, 2000, 10000], graphGrid: toggles}),
    Gpu: Object.assign({}, Performance.meterOptions, {gpuIndex: [0, 1, 2, 3]}),
    Disk: Object.assign({}, Performance.meterOptions, {drive: Performance.drives}),
    Performance: Object.assign({}, Performance.meterOptions, {
        cpu: toggles, memory: toggles, gpu: [false, true], vram: [false, true],
        disk: [false, true], drive: Performance.drives, gpuIndex: [0, 1, 2, 3],
        cpuMode: Performance.meterModes, memoryMode: Performance.meterModes, gpuMode: Performance.meterModes,
        vramMode: Performance.meterModes, diskMode: Performance.meterModes,
        cpuColor: [""].concat(Appearance.colors), memoryColor: [""].concat(Appearance.colors),
        gpuColor: [""].concat(Appearance.colors), gpu1Color: [""].concat(Appearance.colors),
        vramColor: [""].concat(Appearance.colors), diskColor: [""].concat(Appearance.colors),
        cpuIcon: [""], memoryIcon: [""], gpuIcon: [""], vramIcon: [""], diskIcon: [""]
    }),
    Systray: {iconsPerRow: [5, 4, 6, 8], labelPosition: ["left", "right"], pinModifier: ["alt", "ctrl", "shift"]},
    Volume: {scrollStep: [2, 1, 5, 10], invertWheel: [false, true], showValue: [false, true]},
    VolumeBrightness: {volumeStep: [2, 1, 5, 10], brightnessStep: [5, 2, 10, 15], invertWheel: [false, true], showValues: [false, true], iconSize: [15, 18, 20, 22]},
    Network: {hideIfEthernet: [false, true], signalInterval: [1000, 2000, 5000]},
    Bluetooth: {showLabel: [false, true], showCount: [false, true], hideWhenOff: [false, true], iconSize: [15, 18, 20, 22]},
    Display: {showLabel: [false, true], iconSize: [15, 18, 20, 22]},
    Accessibility: {showLabel: [false, true], iconSize: [15, 18, 20, 22]},
    AirplaneMode: {showLabel: [false, true], iconSize: [15, 18, 20, 22]},
    BrutTheme: {iconSize: [15, 18, 20, 22]},
    BrutClock: {format: ["HH:mm", "HH:mm:ss", "h:mm AP"], dateFormat: ["dddd, MMM d", "yyyy-MM-dd", "ddd, d MMM yyyy"],
        orientation: ["vertical", "horizontal", "auto"], clickAction: ["dashboard", "popup"],
        showAnalog: toggles, showCalendar: toggles, showPopupWeather: toggles, units: ["metric", "imperial"]},
    Divider: {dividerStyle: ["line", "dots", "dash", "pill", "spacer"], autoHide: toggles, length: [16, 10, 20, 28], thickness: [2, 1, 3, 4], opacity: [65, 35, 85, 100]},
    Notifications: {hideEmpty: [false, true], iconSize: [15, 18, 20, 22]},
    Clipboard: {maxItems: [50, 25, 100, 200], openMode: ["popup", "workspace"], showCount: toggles, autoCapture: toggles, iconSize: [15, 18, 20, 22]},
    ClipboardPlus: {maxItems: [50, 25, 100, 200], showCount: toggles, showLabel: [false, true], autoCapture: toggles, iconSize: [15, 18, 20, 22]},
    Notes: {showCount: toggles, iconSize: [15, 18, 20, 22]},
    Tasks: {showCount: toggles, showPomodoro: [false, true], iconSize: [15, 18, 20, 22]},
    Weather: {units: ["metric", "imperial"], showIcon: toggles, showTemp: toggles, showCondition: [false, true], hours: [5, 3, 6, 8]},
    WallpaperChooser: {showLabel: [false, true], iconSize: [15, 18, 20, 22]},
    Pomodoro: {focusMinutes: [25, 15, 20, 30, 45, 50, 60], shortBreakMinutes: [5, 3, 10, 15],
        longBreakMinutes: [15, 10, 20, 30], showMode: [false, true], notifyOnFinish: toggles, iconSize: [15, 18, 20, 22]},
    NetworkTraffic: {updateInterval: [1500, 1000, 2000, 5000], unitBits: [false, true],
        hideWhenIdle: [false, true], showIcon: toggles, showUpload: toggles, consistentWidth: [false, true],
        minWidth: [148, 120, 168, 196], iconSize: [15, 18, 20, 22], downloadColor: [""], uploadColor: [""]},
    Privacy: {hideWhenIdle: toggles, showMic: toggles, showCamera: toggles, showLocation: toggles,
        showCapture: toggles, iconSize: [15, 18, 20, 22]},
    PowerPlan: {showLabel: toggles, iconSize: [15, 18, 20, 22]},
    RecycleBin: {showCount: toggles, showSize: [false, true],
        showRule: ["always", "either", "both", "items", "size"],
        minItems: [1, 5, 10, 25, 50, 100],
        minSizeMB: [100, 10, 50, 250, 500, 1024],
        iconSize: [15, 18, 20, 22]},
    Dashboard: {showLabel: [false, true], hoverOpen: toggles, iconSize: [15, 18, 20, 22]},
    Launcher: {displayMode: ["popup", "overlay"], showLabel: [false, true], iconSize: [15, 18, 20, 22]},
    Taskbar: {iconSize: [16, 20, 24, 28, 32], onlyThisScreen: [false, true], grouping: toggles,
        showCount: toggles, showIndicator: toggles, middleClick: ["launch", "close", "none"],
        launcherEnabled: toggles, launcherPosition: ["start", "center", "end"],
        launcherMode: ["popup", "overlay"],
        everythingSearch: toggles, everythingBackend: ["auto", "everything", "disk"],
        preview: toggles, showProcessStats: toggles, previewWidth: [240, 200, 280, 320],
        previewDelay: [300, 150, 400, 600], peek: toggles}
}

var repeatableWidgets = ["Divider"]
function widgetType(name) {
    const raw = String(name ?? "")
    const hash = raw.indexOf("#")
    return widgetId(hash >= 0 ? raw.slice(0, hash) : raw)
}
function widgetInstanceIndex(name) {
    const raw = String(name ?? "")
    const hash = raw.indexOf("#")
    if (hash < 0) return 1
    const n = parseInt(raw.slice(hash + 1), 10)
    return Number.isInteger(n) && n >= 2 ? n : 1
}
function isRepeatable(name) {
    return repeatableWidgets.includes(widgetType(name))
}
function nextWidgetKey(bar, baseName) {
    const base = widgetType(baseName)
    if (!isRepeatable(base)) return base
    const used = placed(bar)
    if (!used.includes(base)) return base
    let n = 2
    while (used.includes(base + "#" + n)) ++n
    return base + "#" + n
}
function countWidget(bar, baseName) {
    const base = widgetType(baseName)
    return placed(bar).filter(w => widgetType(w) === base).length
}
function firstWidgetKey(bar, baseName) {
    const base = widgetType(baseName)
    return placed(bar).find(w => widgetType(w) === base) ?? ""
}

function placed(bar) { return bar.left.concat(bar.center, bar.right) }
