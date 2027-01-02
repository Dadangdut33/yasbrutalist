.pragma library
.import "Widgets.js" as Widgets

var labels = {
    Recording: "Recording · OBS", KeyboardInput: "Keyboard input", ActiveKeys: "Lock keys", Battery: "Battery", Reminder: "Reminders", Agenda: "Calendar", ScreenTime: "Screen time", FileShelf: "File shelf", AiUsage: "AI Usage", GitHub: "GitHub",
    PowerMenu: "Power menu", WindowsDesktops: "Workspaces", KomorebiWorkspaces: "Komorebi workspaces",
    KomorebiControl: "Komorebi control", GlazewmWorkspaces: "GlazeWM workspaces", GlazeWmControl: "GlazeWM control",
    MotionWmWorkspaces: "MotionWM workspaces", MotionWmControl: "MotionWM control",
    MotionWmKeybinds: "MotionWM keybinds", ActiveWindow: "Active window",
    Media: "Media player", Lyrics: "Lyrics", Visualizer: "Audio visualizer", ControlCenter: "Control center",
    Cpu: "CPU", Memory: "Memory", Gpu: "GPU", Disk: "Storage", Performance: "System monitor",
    Systray: "System tray", Volume: "Volume", VolumeBrightness: "Volume + Brightness", Network: "Network",
    Bluetooth: "Bluetooth", Display: "Display projection", Accessibility: "Accessibility", AirplaneMode: "Airplane mode",
    BrutTheme: "Theme picker", BrutClock: "Clock", Divider: "Divider", Notifications: "Notifications", Clipboard: "Clipboard", ClipboardPlus: "Clipboard+",
    Notes: "Notes", Tasks: "Tasks", Weather: "Weather", WallpaperChooser: "Wallpaper chooser",
    Pomodoro: "Pomodoro timer", NetworkTraffic: "Network traffic", Privacy: "Privacy indicator", PowerPlan: "Power plan",
    RecycleBin: "Recycle Bin", Dashboard: "Dashboard", Launcher: "App Launcher", Taskbar: "Taskbar"
}
var widgetMeta = {
    Battery: {icon: "\ue83f", tone: "green", desc: "Charge level, time remaining and low battery alerts"},
    KeyboardInput: {icon: "\ue765", tone: "teal", desc: "Change the input language and keyboard layout for the active window"},
    ActiveKeys: {icon: "\ue765", tone: "sky", desc: "Caps, Num, Scroll and Insert key status"},
    Recording: {icon: "\ue7c8", tone: "coral", desc: "OBS Studio recording & streaming timer via built-in obs-websocket (port 4455)."},
    Reminder: {icon: "\uea8f", tone: "yellow", desc: "Schedule one-off or repeating reminders"},
    ScreenTime: {icon: "\ue916", tone: "teal", desc: "Active computer time, daily limit, per-app usage and trend"},
    FileShelf: {icon: "\ue8b7", tone: "sky", desc: "Recent downloads, screenshots & subfolder-tagged files"},
    AiUsage: {icon: "\ue99a", tone: "purple", desc: "Local Codex, Claude Code & Antigravity quota, tokens and turns"},
    GitHub: {icon: "github", tone: "green", desc: "Contribution heatmap, streak, repos, PRs & notifications"},
    Agenda: {icon: "\ue787", tone: "sky", desc: "Your schedule, recurring events and iCalendar feeds"},
    PowerMenu: {icon: "\ue7e8", tone: "yellow", desc: "Shutdown, restart, sleep and lock actions"},
    WindowsDesktops: {icon: "\ue7f4", tone: "face", desc: "Switch and rename virtual desktops"},
    KomorebiWorkspaces: {icon: "\ue7f4", tone: "face", desc: "Komorebi tiling workspaces with app icons, scroll switching & layer badges"},
    KomorebiControl: {icon: "\ue8a9", tone: "purple", desc: "Live Komorebi layout icon, visual layout picker, start/stop & whkd hotkeys"},
    GlazewmWorkspaces: {icon: "\ue7f4", tone: "face", desc: "GlazeWM v3 tiling workspaces with app icons"},
    GlazeWmControl: {icon: "\ue8a9", tone: "teal", desc: "GlazeWM v3 split direction, binding mode & window controls"},
    MotionWmWorkspaces: {icon: "\ue7f4", tone: "face", desc: "Dedicated MotionWM per-monitor workspaces over direct IPC"},
    MotionWmControl: {icon: "\ue8a9", tone: "teal", desc: "MotionWM live layout icon, 9-layout picker, Niri/Hyprland & window controls"},
    MotionWmKeybinds: {icon: "\ue765", tone: "yellow", desc: "Searchable MotionWM keybind cheat sheet read directly from config.toml"},
    ActiveWindow: {icon: "\ue737", tone: "face", desc: "Focused window title and quick window actions"},
    Media: {icon: "\ue8d6", tone: "pink", desc: "Now playing info, artwork and playback controls"},
    Lyrics: {icon: "\ue8d6", tone: "pink", desc: "Live synced lyric line on the bar with progress underline & search"},
    Visualizer: {icon: "\ue995", tone: "face", desc: "Live audio spectrum — click to open Now Playing"},
    ControlCenter: {icon: "\ue9e9", tone: "accent", desc: "Quick toggles, volume, brightness, media and optional bar status icons"},
    Cpu: {icon: "\ue950", tone: "green", desc: "Processor usage meter and history"},
    Memory: {icon: "\ue964", tone: "purple", desc: "RAM usage meter and breakdown"},
    Gpu: {icon: "\ue7f4", tone: "face", desc: "Graphics utilization and memory"},
    Disk: {icon: "\ueda2", tone: "face", desc: "Drive space usage meter"},
    Performance: {icon: "\ue9d9", tone: "green", desc: "Multi-GPU CPU, RAM, VRAM, disk monitor & processes"},
    Systray: {icon: "\ue70e", tone: "tray", desc: "Pinned bar tray apps and overflow system tray popup"},
    Volume: {icon: "\ue767", tone: "face", desc: "Master volume, app mixer and output switcher"},
    VolumeBrightness: {icon: "\ue706", tone: "yellow", desc: "Combined speaker volume & display brightness with custom scroll steps"},
    Network: {icon: "\ue701", tone: "face", desc: "Wi-Fi and Ethernet status and switcher"},
    Bluetooth: {icon: "\ue702", tone: "accent", desc: "Bluetooth toggle, paired devices, battery & quick connect"},
    Display: {icon: "\ue7f4", tone: "sky", desc: "Win+P display projection modes and Display settings shortcut"},
    Accessibility: {icon: "\ue776", tone: "purple", desc: "Windows Accessibility menu (Magnifier, Narrator, Color filters, Live captions, Mono audio, Voice access, Sticky keys)"},
    AirplaneMode: {icon: "\ue709", tone: "yellow", desc: "Toggle Wi-Fi & Bluetooth radios with restore memory and Airplane settings link"},
    BrutTheme: {icon: "\ue790", tone: "slab", desc: "Palette switcher and Shell Settings shortcut"},
    BrutClock: {icon: "\ue823", tone: "accent", desc: "Time display with analog clock, weather and calendar"},
    Divider: {icon: "\ue949", tone: "inset", desc: "Clean line, dotted, dashed, pill or blank visual separator"},
    Notifications: {icon: "\uea8f", tone: "coral", desc: "Notification badge and history"},
    Clipboard: {icon: "\ue77f", tone: "sky", desc: "Categorized clipboard history (text, images, colors, links, code, files)"},
    ClipboardPlus: {icon: "\uf0e3", tone: "sky", desc: "Full-screen Clipboard+, sticky notes canvas, pinned items & ToDo workspace"},
    Notes: {icon: "\ue70b", tone: "yellow", desc: "Quick sticky notes saved locally across bars"},
    Tasks: {icon: "\ue73a", tone: "teal", desc: "To-do checklist with priorities and due dates"},
    Weather: {icon: "\ue753", tone: "sky", desc: "Live temperature, hourly forecast and city search"},
    WallpaperChooser: {icon: "\ue91b", tone: "teal", desc: "Visual wallpaper gallery, search and monitor switcher"},
    Pomodoro: {icon: "\ue916", tone: "coral", desc: "Focus timer, breaks and stopwatch synced with desktop"},
    NetworkTraffic: {icon: "\ueda3", tone: "sky", desc: "Live transfer rates, session totals and usage history"},
    Privacy: {icon: "\ue72e", tone: "coral", desc: "Windows microphone, camera, location and screen capture activity"},
    PowerPlan: {icon: "\ue945", tone: "yellow", desc: "Switch Windows power plans and Win11 power modes"},
    RecycleBin: {icon: "\ue74d", tone: "orange", desc: "Recycle Bin item count, size, open and safe empty"},
    Dashboard: {icon: "\ue8a9", tone: "accent", desc: "Slide-down Overview, Media, Performance & Weather hub"},
    Launcher: {icon: "\ue721", tone: "yellow", desc: "App launcher with Everything file search, calculator & commands"},
    Taskbar: {icon: "\ue8a1", tone: "accent", desc: "Pinned apps, launcher button, running windows & process previews"}
}
var optionMeta = {
    showCapture: {label: "Watch screen capture"},
    hideWhenOff: {label: "Hide when Bluetooth is off"},
    hideOnAC: {label: "Hide on AC power"},
    showEstimate: {label: "Time remaining"},
    showStreaming: {label: "Show streaming"},
    showDuration: {label: "Elapsed time"},
    openPopupOnClick: {label: "Open popup instead of toggling keys on click"},
    showCaps: {label: "Caps Lock"},
    showNum: {label: "Num Lock"},
    showScroll: {label: "Scroll Lock"},
    showInsert: {label: "Insert"},
    lowThreshold: {label: "Low battery", unit: "%", control: "slider", min: 5, max: 50, step: 5},
    showLyrics: {label: "Fetch lyrics"},
    showPomodoro: {label: "Show Pomodoro timer"},
    popupWidth: {label: "Popup content width", unit: "px", control: "slider", min: 260, max: 560, step: 10},
    popupLayout: {label: "Popup layout", choices: {classic: "Classic", compact: "Compact"}},
    maxWidth: {label: "Max lyrics width", unit: "px", control: "slider", min: 80, max: 640, step: 10},
    fixedWidth: {label: "Keep fixed width"},
    align: {label: "Text alignment", choices: {left: "Left", center: "Center", right: "Right"}, order: ["left", "center", "right"]},
    scrollLong: {label: "Scroll long lyric lines"},
    showRomanization: {label: "Show romanization on bar when available"},
    missingText: {label:"No lyrics", choices:{track:"Track title", icon:"Icon only", message:"No lyrics", hide:"Hide"}},
    idleText: {label:"Paused or idle", choices:{track:"Track title", icon:"Icon only", message:"Nothing playing", hide:"Hide"}},
    verticalMode: {label: "On vertical bar", choices: {icon: "Icon only", hide: "Hide"}},
    host: {label: "OBS WebSocket host", control: "text", placeholder: "localhost"},
    port: {label: "OBS WebSocket port", control: "number", min: 1024, max: 65535},
    password: {label: "OBS WebSocket password", control: "password", placeholder: "Leave blank if auth is off or using OBS_PASSWORD"},
    iconSize: {label: "Icon size", unit: "px", control: "slider", min: 12, max: 28, step: 1},
    squareSize: {label: "Tile size", unit: "px", control: "slider", min: 14, max: 32, step: 1},
    tileStyle: {label: "Workspace style", choices: {brutal: "Brutal", pill: "Pill", flat: "Flat", dot: "Dot", underline: "Underline"}, order: ["brutal", "pill", "flat", "dot", "underline"]},
    scrollSwitching: {label: "Scroll to switch desktops"},
    hideWhenOtherWmConnected: {label: "Hide when Komorebi, GlazeWM, or MotionWM is connected"},
    motionWM: {label: "Assume MotionWM if the server reports no version"},
    serverUri: {label: "IPC WebSocket URI", control: "text", placeholder: "ws://localhost:6123"},
    configPath: {label: "MotionWM config.toml path", control: "text", placeholder: "Auto (%APPDATA%\\MotionWM\\config.toml)"},
    showDefaults: {label: "Include built-in default shortcuts"},
    hideIfOffline: {label: "Hide when WM is offline"},
    hideEmptyWorkspaces: {label: "Hide empty workspaces"},
    showLabels: {label: "Show workspace numbers / names"},
    showAppIcons: {label: "Show window app icons"},
    maxIcons: {label: "Max app icons", control: "slider", min: 1, max: 8, step: 1},
    hideDuplicates: {label: "Deduplicate app icons"},
    hideFloating: {label: "Ignore floating windows"},
    showWorkspaceLayer: {label: "Show tiling / floating badge"},
    enableScrollSwitching: {label: "Scroll wheel switches workspace"},
    reverseScrollDirection: {label: "Reverse scroll direction"},
    withWhkd: {label: "Start/stop whkd with Komorebi"},
    withMasir: {label: "Start/stop masir with Komorebi"},
    withBar: {label: "Start/stop komorebi-bar"},
    showBindingMode: {label: "Show active binding mode badge"},
    maxLength: {label: "Max title length", unit: "chars", control: "slider", min: 8, max: 80, step: 2},
    monitorExclusive: {label: "Only windows on this display"},
    hideEmpty: {label: "Hide when empty"},
    hidePaused: {label: "Hide when paused"},
    showThumbnail: {label: "Show album art"},
    showTitle: {label: "Show track title"},
    showArtist: {label: "Show artist name"},
    showProgress: {label: "Show progress line"},
    controls: {label: "Playback buttons", choices: {none: "None", play: "Play", all: "All"}, order: ["none", "play", "all"]},
    verticalTitle: {label: "Rotate title on vertical bar"},
    maxLabelWidth: {label: "Max label width", unit: "px", control: "slider", min: 80, max: 480, step: 10},
    style: {label: "Visualizer style", choices: {wave: "Wave", bars: "Bars", dots: "Dots", spectrum: "Spectrum", steps: "Steps", ribbon: "Ribbon", mirror: "Mirror", orbit: "Orbit"}},
    length: {label: "Visualizer length", unit: "px", control: "slider", min: 32, max: 600, step: 4},
    sensitivity: {label: "Sensitivity", unit: "%", control: "slider", min: 1, max: 100, step: 1},
    hideIdle: {label: "Hide when nothing is playing"},
    hideNoMedia: {label: "Require active media playback"},
    idleAfter: {label: "Idle hide delay", unit: "ms", control: "slider", min: 500, max: 10000, step: 100},
    framerate: {label: "Frame rate", unit: "fps", control: "combo"},
    showNetwork: {label: "Show network icon"},
    showVolume: {label: "Show volume icon"},
    showVolumePercent: {label: "Show volume percentage"},
    showBluetooth: {label: "Show Bluetooth icon"},
    showBattery: {label: "Show battery indicator"},
    showBatteryPercent: {label: "Show battery percentage"},
    menuPower: {label: "Show power button in menu"},
    menuSpeaker: {label: "Show speaker slider in menu"},
    menuBrightness: {label: "Show brightness slider in menu"},
    menuTiles: {label: "Show quick tiles in menu"},
    menuWeather: {label: "Show weather card in menu"},
    menuMedia: {label: "Show now playing card in menu"},
    labelPosition: {label: "Chevron position", choices: {left: "Before pinned icons", right: "After pinned icons"}, order: ["left", "right"]},
    pinModifier: {label: "Quick-pin shortcut", choices: {alt: "Alt + Click", ctrl: "Ctrl + Click", shift: "Shift + Click"}, order: ["alt", "ctrl", "shift"]},
    display: {label: "Display style", control: "combo"},
    updateInterval: {label: "Refresh interval", unit: "ms", control: "combo"},
    graphGrid: {label: "Show graph grid"},
    gpuIndex: {label: "GPU index"},
    drive: {label: "Drive letter", control: "combo"},
    iconsPerRow: {label: "Icons per row", control: "slider", min: 2, max: 12, step: 1},
    scrollStep: {label: "Scroll volume step", unit: "%", control: "slider", min: 1, max: 20, step: 1},
    showValue: {label: "Show volume percentage on bar"},
    volumeStep: {label: "Volume scroll step", unit: "%", control: "slider", min: 1, max: 20, step: 1},
    brightnessStep: {label: "Brightness scroll step", unit: "%", control: "slider", min: 1, max: 25, step: 1},
    showValues: {label: "Show percentage values on bar"},
    invertWheel: {label: "Invert scroll wheel"},
    orientation: {label: "Popup orientation", choices: {auto: "Auto", horizontal: "Horizontal", vertical: "Vertical"}, order: ["auto", "horizontal", "vertical"]},
    showEmpty: {label: "Show placeholder when no window is active"},
    emptyText: {label: "Placeholder text"},
    emptyIcon: {label: "Placeholder icon"},
    dividerStyle: {label: "Divider style", control: "combo", choices: {line: "Line", dots: "Dots", dash: "Dashed", pill: "Pill", spacer: "Spacer"}},
    autoHide: {label: "Auto-hide when no visible widgets on both sides"},
    thickness: {label: "Line thickness", unit: "px", control: "slider", min: 1, max: 8, step: 1},
    opacity: {label: "Opacity", unit: "%", control: "slider", min: 10, max: 100, step: 5},
    hideIfEthernet: {label: "Hide on wired Ethernet"},
    signalInterval: {label: "Signal refresh", unit: "ms", control: "combo"},
    units: {label: "Weather units", choices: {metric: "Metric (°C)", imperial: "Imperial (°F)"}},
    clickAction: {label: "On left click", choices: {popup: "Clock popup", dashboard: "Open Dashboard"}},
    showAnalog: {label: "Show analog clock face in popup"},
    showCalendar: {label: "Show month calendar in popup"},
    showPopupWeather: {label: "Show weather card in popup"},
    onlyThisScreen: {label: "Only apps on this display"},
    grouping: {label: "Group app windows"},
    showIndicator: {label: "Show active app indicator"},
    middleClick: {label: "Middle-click action", choices: {launch: "Launch new instance", close: "Close window", none: "Do nothing"}},
    launcherEnabled: {label: "Show App Launcher button on dock"},
    launcherPosition: {label: "Launcher button position", choices: {start: "Start (Left / Top)", center: "Center", end: "End (Right / Bottom)"}},
    launcherMode: {label: "Launcher button style", choices: {popup: "Anchored popup", overlay: "Centered overlay"}, order: ["popup", "overlay"]},
    displayMode: {label: "Launcher style", choices: {popup: "Anchored popup", overlay: "Centered overlay"}, order: ["popup", "overlay"]},
    everythingSearch: {label: "Enable Everything file search in Launcher"},
    everythingBackend: {label: "File search engine", choices: {auto: "Auto (Everything + Disk)", everything: "Everything only", disk: "Windows Disk"}},
    preview: {label: "Show live window previews"},
    showProcessStats: {label: "Show CPU, RAM, GPU & process count on preview"},
    previewWidth: {label: "Preview card width", unit: "px", control: "slider", min: 180, max: 420, step: 10},
    previewDelay: {label: "Preview hover delay", unit: "ms", control: "slider", min: 0, max: 1500, step: 50},
    peek: {label: "Aero peek on preview hover"},
    hoverOpen: {label: "Open dashboard on hover"},
    maxItems: {label: "History limit", unit: "items", control: "slider", min: 10, max: 500, step: 5},
    openMode: {label: "Left-click action", choices: {popup: "Compact popup", workspace: "Clipboard+ workspace"}},
    showCount: {label: "Show item count on bar"},
    autoCapture: {label: "Auto-capture Windows clipboard"},
    showCountry: {label: "Show country code on horizontal bars"},
    showInputMethod: {label: "Show input method (IME)"},
    showIcon: {label: "Show icon"},
    showTemp: {label: "Show temperature"},
    showCondition: {label: "Show condition text"},
    hours: {label: "Forecast hours", unit: "hrs", control: "slider", min: 3, max: 12, step: 1},
    consistentWidth: {label: "Use consistent fixed width"},
    minWidth: {label: "Fixed width", unit: "px", control: "slider", min: 96, max: 280, step: 4},
    showMic: {label: "Watch microphone access"},
    showCamera: {label: "Watch camera access"},
    showLocation: {label: "Watch location access"},
    showLabel: {label: "Show text label"},
    focusMinutes: {label: "Focus length", unit: "min", control: "slider", min: 5, max: 90, step: 5},
    shortBreakMinutes: {label: "Short break", unit: "min", control: "slider", min: 1, max: 30, step: 1},
    longBreakMinutes: {label: "Long break", unit: "min", control: "slider", min: 5, max: 60, step: 5},
    showMode: {label: "Show mode tag on bar"},
    notifyOnFinish: {label: "Notify when session finishes"},
    unitBits: {label: "Display in bits/sec (Mbps)"},
    hideWhenIdle: {label: "Hide when idle"},
    showUpload: {label: "Show upload speed on bar"},
    downloadColor: {label: "Download speed color"},
    uploadColor: {label: "Upload speed color"},
    showSize: {label: "Show total size on bar"},
    hideWhenEmpty: {label: "Hide when Recycle Bin is empty"},
    showRule: {label: "Visibility rule", choices: {always: "Always show (neither)", either: "Either (items or size)", both: "Both (items and size)", items: "Item count only", size: "Total size only"}, order: ["always", "either", "both", "items", "size"]},
    minItems: {label: "Show at item count", unit: "items", control: "slider", min: 1, max: 500, step: 1},
    minSizeMB: {label: "Show at total size", unit: "MB", control: "slider", min: 1, max: 4096, step: 5},
    viewMode: {label: "Display style", choices: {bars: "Quota bars", summary: "Summary", compact: "Compact", icon: "Icon only", streak: "Streak", today: "Today", sparkline: "Contribution heatmap", notifications: "Notifications"}},
    showMonths: {label: "Month labels on heatmap and popup"},
    heatmapDays: {label: "Days in heatmap", control: "slider", min: 1, max: 112, step: 1},
    barFormat: {label: "Custom bar text", control: "text", placeholder: "e.g. {streak}d · +{today} (leave blank for default)"},
    showCodex: {label: "Show Codex"},
    showClaude: {label: "Show Claude Code"},
    showAntigravity: {label: "Show Antigravity"},
    showResetTime: {label: "Show quota reset countdown"}
}

function label(name) {
    const base = Widgets.widgetType(name)
    const text = labels[base] ?? base
    const idx = Widgets.widgetInstanceIndex(name)
    return idx >= 2 ? text + " " + idx : text
}
// Shared by the bar and its editor. Leave the tray and app icons on their original surfaces.
var extraTones = { ActiveWindow:"purple", Gpu:"orange", Disk:"teal", Volume:"yellow",
    Network:"green", NetworkTraffic:"teal", Weather:"sky", Lyrics:"purple", ClipboardPlus:"pink",
    KomorebiControl:"purple", GlazeWmControl:"teal", MotionWmControl:"teal", MotionWmKeybinds:"yellow", AiUsage:"purple", GitHub:"green" }
function colorfulTone(name) {
    const base = Widgets.widgetType(name)
    const tone = extraTones[base] ?? meta(base).tone
    return ["face","tray","inset","slab"].includes(tone) ? "" : tone
}
function meta(name) {
    const base = Widgets.widgetType(name)
    return widgetMeta[base] ?? {icon: "\ueca5", tone: "face", desc: ""}
}
function optionLabel(key) { return optionMeta[key]?.label ?? key.replace(/([a-z])([A-Z])/g, "$1 $2").replace(/^./, c => c.toUpperCase()) }
function formatOptionValue(key, value) {
    const info = optionMeta[key]
    if (key === "framerate" && value === 0) return "Match display"
    if (info?.choices && info.choices[value] !== undefined) return info.choices[value]
    if (info?.unit === "ms" && typeof value === "number") return value >= 1000 ? (Math.round(value / 100) / 10) + " s" : value + " ms"
    if (info?.unit && typeof value === "number") return value + " " + info.unit
    if (typeof value === "boolean") return value ? "On" : "Off"
    return String(value)
}
function sortedOptionValues(key, values) {
    const list = Array.from(values ?? [])
    const info = optionMeta[key]
    if (Array.isArray(info?.order)) {
        return info.order.filter(v => list.includes(v)).concat(list.filter(v => !info.order.includes(v)))
    }
    if (list.length > 1 && list.every(v => typeof v === "number")) {
        return list.slice().sort((a, b) => a - b)
    }
    if (key === "drive") {
        return list.slice().sort()
    }
    return list
}
function optionControlSpec(widgetName, key, values) {
    const info = optionMeta[key] ?? {}
    const ordered = sortedOptionValues(key, values)
    const fallback = values?.[0]
    let control = info.control ?? (ordered.length > 4 ? "combo" : "pills")
    let min = info.min ?? 0
    let max = info.max ?? 100
    let step = info.step ?? 1
    const baseWidget = Widgets.widgetType(widgetName)
    if (baseWidget === "Taskbar" && key === "iconSize") {
        min = 16; max = 40; step = 1
    }
    if (baseWidget === "Divider" && key === "length") {
        min = 6; max = 48; step = 2
    }
    if (baseWidget === "Battery" && key === "lowThreshold") {
        min = 5; max = 50; step = 5
    }
    return {
        control: control,
        values: ordered,
        fallback: fallback,
        min: min,
        max: max,
        step: step,
        unit: info.unit ?? "",
        placeholder: info.placeholder ?? ""
    }
}
