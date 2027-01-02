pragma Singleton
import QtQuick
import Yasb
import Yasb.Common

// The color sets and the one in use, shared by the theme, the layout and the widgets on every screen.
// "text" is for paper and neutral buttons, "onFill" for colored fills, "ink" for outlines and shadows.
// Includes classic, developer, and dynamic Matugen wallpaper-generated palettes.
QtObject {
    id: skin

    readonly property var staticThemes: [
        {
            id: "paper", name: "Paper", group: "classic",
            paper: "#F8EEE2", face: "#FFFAF3", inset: "#EEDFCF", ink: "#15110E",
            text: "#15110E", secondary: "#453D36", tertiary: "#756A61", disabled: "#A89C92", onFill: "#15110E",
            accent: "#8FBBFF", highlight: "#FFE08A", pressed: "#FFCF4D",
            success: "#2F7A34", warning: "#945F00", critical: "#C0362C",
            slab: "#FF7A45", yellow: "#FFD24A", pink: "#FFB7CD", green: "#B4EA9F", purple: "#CDBBFF", coral: "#FF9D8C",
            sky: "#7DD3FC", teal: "#5EEAD4", orange: "#FFA94D", lime: "#C8F560",
            tray: "#35302B", trayText: "#F8EEE2"
        },
        {
            id: "night", name: "Night", group: "classic",
            paper: "#34313E", face: "#474351", inset: "#292732", ink: "#0C0B10",
            text: "#F7F1E8", secondary: "#D8D2DD", tertiary: "#ADA6B7", disabled: "#7C7688", onFill: "#15110E",
            accent: "#8FBBFF", highlight: "#5D586B", pressed: "#69637A",
            success: "#8CE99A", warning: "#FFD43B", critical: "#FF8A80",
            slab: "#C4F042", yellow: "#FFD24A", pink: "#FF9EC4", green: "#9FE88D", purple: "#C3ADFF", coral: "#FF9485",
            sky: "#74C7EC", teal: "#63E6BE", orange: "#FFA94D", lime: "#C4F042",
            tray: "#1E1C25", trayText: "#F7F1E8"
        },
        {
            id: "mint", name: "Mint", group: "classic",
            paper: "#E2F6E9", face: "#FFFFFF", inset: "#C8EBD4", ink: "#0F2018",
            text: "#0F2018", secondary: "#2F4A3D", tertiary: "#5B786A", disabled: "#96AFA3", onFill: "#0F2018",
            accent: "#7FDDD2", highlight: "#FFF0A0", pressed: "#FFE45C",
            success: "#1F7A45", warning: "#8A5A00", critical: "#C2255C",
            slab: "#FF5CA8", yellow: "#FFE45C", pink: "#FF9ECF", green: "#A5E86A", purple: "#BCAAFF", coral: "#FF957A",
            sky: "#74D7F7", teal: "#4DD8C0", orange: "#FFB36B", lime: "#C9F269",
            tray: "#1F3A2E", trayText: "#E2F6E9"
        },
        {
            id: "bauhaus", name: "Bauhaus", group: "classic",
            paper: "#FAF6EE", face: "#FFFFFF", inset: "#EDE5D4", ink: "#111111",
            text: "#111111", secondary: "#3E3B36", tertiary: "#6E6A63", disabled: "#A39E95", onFill: "#111111",
            accent: "#60A5FA", highlight: "#FDE047", pressed: "#FACC15",
            success: "#16A34A", warning: "#CA8A04", critical: "#DC2626",
            slab: "#F43F5E", yellow: "#FACC15", pink: "#FDA4AF", green: "#86EFAC", purple: "#C4B5FD", coral: "#FB7185",
            sky: "#38BDF8", teal: "#2DD4BF", orange: "#FB923C", lime: "#A3E635",
            tray: "#1E1E1E", trayText: "#FAF6EE"
        },
        {
            id: "sunset", name: "Sunset", group: "classic",
            paper: "#FFF1E6", face: "#FFFBF7", inset: "#F7DEC9", ink: "#24140E",
            text: "#24140E", secondary: "#59382B", tertiary: "#8A6252", disabled: "#B89789", onFill: "#24140E",
            accent: "#7CC4FA", highlight: "#FFE082", pressed: "#FFCA28",
            success: "#2E7D32", warning: "#B26A00", critical: "#C62828",
            slab: "#FF6B6B", yellow: "#FFD166", pink: "#FF9EBB", green: "#95D5B2", purple: "#D0BFFF", coral: "#FF8A65",
            sky: "#80D8FF", teal: "#64DFDF", orange: "#FF9F43", lime: "#D4E157",
            tray: "#3A2218", trayText: "#FFF1E6"
        },
        {
            id: "cyber", name: "Cyber", group: "classic",
            paper: "#171429", face: "#231F3D", inset: "#0F0D1C", ink: "#05040A",
            text: "#F4F2FF", secondary: "#C8C2E6", tertiary: "#948CB8", disabled: "#635C82", onFill: "#0D0B18",
            accent: "#38BDF8", highlight: "#373061", pressed: "#49407D",
            success: "#4ADE80", warning: "#FDE047", critical: "#FB7185",
            slab: "#FF2E97", yellow: "#FDE047", pink: "#FF70B8", green: "#4ADE80", purple: "#C084FC", coral: "#FF6B6B",
            sky: "#22D3EE", teal: "#2DD4BF", orange: "#FB923C", lime: "#A3E635",
            tray: "#0B0914", trayText: "#F4F2FF"
        },
        {
            id: "mono", name: "Mono", group: "classic",
            paper: "#F4F4F0", face: "#FFFFFF", inset: "#E4E4DC", ink: "#0A0A0A",
            text: "#0A0A0A", secondary: "#3F3F46", tertiary: "#71717A", disabled: "#A1A1AA", onFill: "#0A0A0A",
            accent: "#93C5FD", highlight: "#E5E7EB", pressed: "#D4D4D8",
            success: "#15803D", warning: "#A16207", critical: "#B91C1C",
            slab: "#52525B", yellow: "#FDE68A", pink: "#FBCFE8", green: "#BBF7D0", purple: "#DDD6FE", coral: "#FECACA",
            sky: "#BAE6FD", teal: "#99F6E4", orange: "#FED7AA", lime: "#D9F99D",
            tray: "#18181B", trayText: "#F4F4F0"
        },
        {
            id: "latte", name: "Latte", group: "developer", catppuccin: true,
            paper: "#e6e9ef", face: "#eff1f5", inset: "#dce0e8", ink: "#4c4f69",
            text: "#4c4f69", secondary: "#5c5f77", tertiary: "#6c6f85", disabled: "#9ca0b0", onFill: "#11111b",
            accent: "#04a5e5", highlight: "#ccd0da", pressed: "#bcc0cc",
            success: "#40a02b", warning: "#df8e1d", critical: "#d20f39",
            slab: "#8839ef", yellow: "#df8e1d", pink: "#ea76cb", green: "#40a02b", purple: "#7287fd", coral: "#fe640b",
            sky: "#04a5e5", teal: "#179299", orange: "#fe640b", lime: "#85c742",
            tray: "#4c4f69", trayText: "#eff1f5"
        },
        {
            id: "frappe", name: "Frappé", group: "developer", catppuccin: true,
            paper: "#414559", face: "#51576d", inset: "#303446", ink: "#232634",
            text: "#c6d0f5", secondary: "#b5bfe2", tertiary: "#a5adce", disabled: "#737994", onFill: "#232634",
            accent: "#8caaee", highlight: "#626880", pressed: "#737994",
            success: "#a6d189", warning: "#e5c890", critical: "#e78284",
            slab: "#ef9f76", yellow: "#e5c890", pink: "#f4b8e4", green: "#a6d189", purple: "#ca9ee6", coral: "#e78284",
            sky: "#99d1db", teal: "#81c8be", orange: "#ef9f76", lime: "#b8e086",
            tray: "#232634", trayText: "#c6d0f5"
        },
        {
            id: "macchiato", name: "Macchiato", group: "developer", catppuccin: true,
            paper: "#363a4f", face: "#494d64", inset: "#24273a", ink: "#181926",
            text: "#cad3f5", secondary: "#b8c0e0", tertiary: "#a5adcb", disabled: "#6e738d", onFill: "#181926",
            accent: "#8aadf4", highlight: "#5b6078", pressed: "#6e738d",
            success: "#a6da95", warning: "#eed49f", critical: "#ed8796",
            slab: "#8bd5ca", yellow: "#eed49f", pink: "#f5bde6", green: "#a6da95", purple: "#c6a0f6", coral: "#f5a97f",
            sky: "#91d7e3", teal: "#8bd5ca", orange: "#f5a97f", lime: "#b8e994",
            tray: "#181926", trayText: "#cad3f5"
        },
        {
            id: "mocha", name: "Mocha", group: "developer", catppuccin: true,
            paper: "#313244", face: "#45475a", inset: "#1e1e2e", ink: "#11111b",
            text: "#cdd6f4", secondary: "#bac2de", tertiary: "#a6adc8", disabled: "#6c7086", onFill: "#11111b",
            accent: "#89b4fa", highlight: "#585b70", pressed: "#6c7086",
            success: "#a6e3a1", warning: "#f9e2af", critical: "#f38ba8",
            slab: "#cba6f7", yellow: "#f9e2af", pink: "#f5c2e7", green: "#a6e3a1", purple: "#b4befe", coral: "#fab387",
            sky: "#89dceb", teal: "#94e2d5", orange: "#fab387", lime: "#b8f28a",
            tray: "#11111b", trayText: "#cdd6f4"
        },
        {
            id: "gruvbox", name: "Gruvbox", group: "developer",
            paper: "#282828", face: "#3c3836", inset: "#1d2021", ink: "#0e0f10",
            text: "#ebdbb2", secondary: "#d5c4a1", tertiary: "#a89984", disabled: "#665c54", onFill: "#1d2021",
            accent: "#83a598", highlight: "#504945", pressed: "#665c54",
            success: "#b8bb26", warning: "#fabd2f", critical: "#fb4934",
            slab: "#fe8019", yellow: "#fabd2f", pink: "#d3869b", green: "#b8bb26", purple: "#d3869b", coral: "#fb4934",
            sky: "#83a598", teal: "#8ec07c", orange: "#fe8019", lime: "#b8bb26",
            tray: "#1d2021", trayText: "#ebdbb2"
        },
        {
            id: "nord", name: "Nord", group: "developer",
            paper: "#2e3440", face: "#3b4252", inset: "#242933", ink: "#13161d",
            text: "#eceff4", secondary: "#d8dee9", tertiary: "#9aa5ba", disabled: "#616e88", onFill: "#1b1f27",
            accent: "#88c0d0", highlight: "#4c566a", pressed: "#5c687f",
            success: "#a3be8c", warning: "#ebcb8b", critical: "#bf616a",
            slab: "#81a1c1", yellow: "#ebcb8b", pink: "#b48ead", green: "#a3be8c", purple: "#b48ead", coral: "#d08770",
            sky: "#88c0d0", teal: "#8fbcbb", orange: "#d08770", lime: "#a3be8c",
            tray: "#1d2129", trayText: "#eceff4"
        },
        {
            id: "rosepine", name: "Rosé Pine", group: "developer",
            paper: "#191724", face: "#26233a", inset: "#1f1d2e", ink: "#0b0a10",
            text: "#e0def4", secondary: "#c4c0dc", tertiary: "#908caa", disabled: "#6e6a86", onFill: "#191724",
            accent: "#9ccfd8", highlight: "#403d52", pressed: "#524f67",
            success: "#9ccfd8", warning: "#f6c177", critical: "#eb6f92",
            slab: "#ebbcba", yellow: "#f6c177", pink: "#ebbcba", green: "#9ccfd8", purple: "#c4a7e7", coral: "#eb6f92",
            sky: "#9ccfd8", teal: "#56949f", orange: "#f6c177", lime: "#b8e1c8",
            tray: "#12101a", trayText: "#e0def4"
        },
        {
            id: "tokyonight", name: "Tokyo Night", group: "developer",
            paper: "#1a1b26", face: "#24283b", inset: "#16161e", ink: "#090a10",
            text: "#c0caf5", secondary: "#a9b1d6", tertiary: "#787c99", disabled: "#565f89", onFill: "#15161e",
            accent: "#7aa2f7", highlight: "#3b4261", pressed: "#4e577e",
            success: "#9ece6a", warning: "#e0af68", critical: "#f7768e",
            slab: "#bb9af7", yellow: "#e0af68", pink: "#f7768e", green: "#9ece6a", purple: "#bb9af7", coral: "#ff9e64",
            sky: "#7dcfff", teal: "#73daca", orange: "#ff9e64", lime: "#b9f27c",
            tray: "#12131c", trayText: "#c0caf5"
        }
    ]

    property var matugenTheme: null
    property var customThemes: []
    readonly property var themes: staticThemes.concat(matugenTheme ? [matugenTheme] : [], customThemes)
    property string currentId: "paper"
    readonly property var current: themes.find(entry => entry.id === currentId) ?? staticThemes[0]
    property bool _ready: false
    readonly property int transitionMs: _ready ? Motion.ms(300) : 0
    readonly property var _tokenKeys: [
        "paper", "frame", "face", "inset", "ink", "text", "secondary", "tertiary", "disabled",
        "onFill", "accent", "highlight", "pressed", "success", "warning", "critical", "slab",
        "yellow", "pink", "green", "purple", "coral", "sky", "teal", "orange", "lime", "tray", "trayText"
    ]
    property var _fromPalette: null
    property var _toPalette: null
    property bool _fromDark: false
    property bool _toDark: false
    property real blend: 1.0

    function _paletteColors(entry) {
        const src = entry ?? staticThemes[0]
        const paper = Qt.color(src.paper)
        const ink = Qt.color(src.ink)
        const accent = Qt.color(src.accent)
        const green = Qt.color(src.green)
        const slab = Qt.color(src.slab)
        return {
            paper: paper,
            frame: src.frame ? Qt.color(src.frame) : paper,
            face: Qt.color(src.face),
            inset: Qt.color(src.inset),
            ink: ink,
            text: Qt.color(src.text),
            secondary: Qt.color(src.secondary),
            tertiary: Qt.color(src.tertiary),
            disabled: Qt.color(src.disabled),
            onFill: Qt.color(src.onFill),
            accent: accent,
            highlight: Qt.color(src.highlight),
            pressed: Qt.color(src.pressed),
            success: Qt.color(src.success),
            warning: Qt.color(src.warning),
            critical: Qt.color(src.critical),
            slab: slab,
            yellow: Qt.color(src.yellow),
            pink: Qt.color(src.pink),
            green: green,
            purple: Qt.color(src.purple),
            coral: Qt.color(src.coral),
            sky: src.sky ? Qt.color(src.sky) : accent,
            teal: src.teal ? Qt.color(src.teal) : green,
            orange: src.orange ? Qt.color(src.orange) : slab,
            lime: src.lime ? Qt.color(src.lime) : green,
            tray: src.tray ? Qt.color(src.tray) : ink,
            trayText: src.trayText ? Qt.color(src.trayText) : paper
        }
    }

    function _snapshotLive() {
        const snap = {}
        for (let i = 0; i < _tokenKeys.length; ++i) {
            const k = _tokenKeys[i]
            snap[k] = Qt.color(live[k])
        }
        return snap
    }

    function lerpColor(a, b, t) {
        const c0 = Qt.color(a)
        const c1 = Qt.color(b)
        if (t <= 0) return c0
        if (t >= 1) return c1
        return Qt.rgba(
            c0.r + (c1.r - c0.r) * t,
            c0.g + (c1.g - c0.g) * t,
            c0.b + (c1.b - c0.b) * t,
            c0.a + (c1.a - c0.a) * t
        )
    }

    function _applyBlend(t) {
        const a = _fromPalette
        const b = _toPalette
        if (!a || !b) return
        for (let i = 0; i < _tokenKeys.length; ++i) {
            const k = _tokenKeys[i]
            const next = lerpColor(a[k], b[k], t)
            if (!Qt.colorEqual(live[k], next)) live[k] = next
        }
    }

    function _isDarkPalette(entry) {
        const cur = entry ?? staticThemes[0]
        if (cur.dark !== undefined) return !!cur.dark
        if (cur.mode) return cur.mode !== "light"
        return ["night", "cyber", "frappe", "macchiato", "mocha", "gruvbox", "nord", "rosepine", "tokyonight"].includes(cur.id)
    }

    function _snapToCurrent() {
        _themeAnim.stop()
        const target = _paletteColors(current)
        const dark = _isDarkPalette(current)
        _fromPalette = target
        _toPalette = target
        _fromDark = dark
        _toDark = dark
        blend = 1.0
        _applyBlend(1.0)
    }

    onCurrentChanged: {
        if (!_ready || transitionMs <= 0) {
            _snapToCurrent()
            return
        }
        _themeAnim.stop()
        _fromPalette = _fromPalette ? _snapshotLive() : _paletteColors(staticThemes[0])
        _fromDark = _toDark
        _toPalette = _paletteColors(current)
        _toDark = _isDarkPalette(current)
        blend = 0.0
        _themeAnim.restart()
    }

    onBlendChanged: _applyBlend(blend)

    readonly property NumberAnimation _themeAnim: NumberAnimation {
        target: skin
        property: "blend"
        from: 0.0
        to: 1.0
        duration: skin.transitionMs
        easing.type: Easing.OutCubic
    }

    // Animated palette tokens driven by a single shared NumberAnimation so theme
    // switches render smoothly without cascading 28 independent animation ticks.
    // Skin.current always holds the exact target palette immediately for exports & metadata.
    readonly property QtObject live: QtObject {
        property color paper: "#F8EEE2"
        property color frame: "#F8EEE2"
        property color face: "#FFFAF3"
        property color inset: "#EEDFCF"
        property color ink: "#15110E"
        property color text: "#15110E"
        property color secondary: "#453D36"
        property color tertiary: "#756A61"
        property color disabled: "#A89C92"
        property color onFill: "#15110E"
        property color accent: "#8FBBFF"
        property color highlight: "#FFE08A"
        property color pressed: "#FFCF4D"
        property color success: "#2F7A34"
        property color warning: "#945F00"
        property color critical: "#C0362C"
        property color slab: "#FF7A45"
        property color yellow: "#FFD24A"
        property color pink: "#FFB7CD"
        property color green: "#B4EA9F"
        property color purple: "#CDBBFF"
        property color coral: "#FF9D8C"
        property color sky: "#7DD3FC"
        property color teal: "#5EEAD4"
        property color orange: "#FFA94D"
        property color lime: "#C8F560"
        property color tray: "#35302B"
        property color trayText: "#F8EEE2"

        // Smoothly interpolates light/dark role swaps (e.g. pink -> face) without
        // snapping when Skin.isDark flips at the start of a transition.
        function adaptive(lightKey, darkKey) {
            const t = skin.blend
            const a = skin._fromPalette
            const b = skin._toPalette
            if (!a || !b) return skin.live[skin.isDark ? darkKey : lightKey]
            const c0 = a[skin._fromDark ? darkKey : lightKey] ?? a.face
            const c1 = b[skin._toDark ? darkKey : lightKey] ?? b.face
            return skin.lerpColor(c0, c1, t)
        }
    }

    readonly property string dataConfigId: {
        try {
            const raw = FileStore.read(Qt.resolvedUrl("../../manifest.json"))
            if (raw) {
                const id = String(JSON.parse(raw).id || "").trim()
                if (/^[a-z0-9-]+\.[a-z][a-z0-9]*$/i.test(id)) return id
            }
        } catch (_) {}
        return "dadangdut33.yasbrutalist"
    }
    function dataFile(name: string): string {
        const clean = String(name || "").trim()
        if (!clean || clean.includes("..") || clean.includes(":")) return ""
        const template = "%LOCALAPPDATA%\\YASB\\data\\" + dataConfigId + "\\BrutSkin\\" + clean
        const resolved = FileStore.resolve(template)
        return (resolved && resolved !== template) ? resolved : clean
    }
    readonly property string file: dataFile("theme.json")
    readonly property string matugenFile: dataFile("matugen.json")
    readonly property string customThemesFile: dataFile("custom_themes.json")

    function luminance(value) {
        const c = Qt.color(value)
        const linear = x => x <= 0.04045 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4)
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }
    function chipText(fill) {
        return readable(fill, luminance(fill) > 0.179 ? "#141210" : "#f7f4ee")
    }
    function readable(fill, preferred) {
        const bg = luminance(fill)
        const fg = luminance(preferred ?? current.onFill)
        if ((Math.max(bg, fg) + 0.05) / (Math.min(bg, fg) + 0.05) >= 4.5)
            return preferred ?? current.onFill
        return bg > 0.179 ? "#000000" : "#ffffff"
    }

    function select(id: string) {
        currentId = id
        FileStore.write(file, JSON.stringify({ theme: id }))
    }

    function next() {
        select(themes[(themes.indexOf(current) + 1) % themes.length].id)
    }

    // Build a legible neo-brutalist theme object from matugen 3.x or 4.x JSON output.
    function buildMatugenTheme(raw, mode, sourcePath) {
        const colors = raw?.colors ?? {}
        const palettes = raw?.palettes ?? {}
        const dark = mode !== "light"
        function pick(role, fallback) {
            const entry = colors[role]
            if (typeof entry === "string") return entry
            if (entry?.[mode]?.color) return entry[mode].color
            if (entry?.default?.color) return entry.default.color
            if (colors[mode]?.[role]) return colors[mode][role]
            return fallback
        }
        function tone(family, level, fallback) {
            return palettes?.[family]?.[String(level)]?.color ?? fallback
        }
        const primary = pick("primary", dark ? "#8FBBFF" : "#3B82F6")
        const secondary = pick("secondary", dark ? "#CDBBFF" : "#A855F7")
        const tertiary = pick("tertiary", dark ? "#FFB7CD" : "#F472B6")
        const error = pick("error", dark ? "#FF8A80" : "#DC2626")
        const pCont = pick("primary_container", dark ? "#2D3648" : primary)
        const sCont = pick("secondary_container", dark ? "#383247" : secondary)
        const tCont = pick("tertiary_container", dark ? "#2F3D39" : tertiary)
        const eCont = pick("error_container", dark ? "#4A2528" : error)
        const pFixed = pick("primary_fixed", primary)
        const sFixed = pick("secondary_fixed", secondary)
        const tFixed = pick("tertiary_fixed", tertiary)
        const surface = pick("surface", dark ? "#24222D" : "#F8EEE2")
        const surfaceLow = pick("surface_container_low", surface)
        const surfaceHigh = pick("surface_container_high", dark ? "#34313E" : "#FFFFFF")
        const surfaceHighest = pick("surface_container_highest", dark ? "#444052" : "#EEDFCF")
        const surfaceLowest = pick("surface_container_lowest", dark ? "#141218" : "#FFFFFF")
        const onSurface = pick("on_surface", dark ? "#F7F1E8" : "#15110E")
        const onSurfaceVar = pick("on_surface_variant", dark ? "#D0CAD8" : "#453D36")
        const outline = pick("outline", dark ? "#9A93A6" : "#756A61")
        const ink = dark ? tone("neutral", 5, "#0B0A10") : tone("neutral", 10, "#15110E")
        const onFill = dark ? "#121016" : "#15110E"
        const vivid = (lightHex, darkHex) => dark ? darkHex : lightHex
        return {
            id: "matugen",
            name: "Wallpaper (Matugen)",
            group: "dynamic",
            source: sourcePath || "",
            mode: dark ? "dark" : "light",
            dark: dark,
            paper: dark ? surfaceLow : surface,
            frame: dark ? surfaceLowest : surface,
            face: dark ? surfaceHigh : surfaceLowest,
            inset: dark ? surfaceLowest : surfaceHighest,
            ink: ink,
            text: onSurface,
            secondary: onSurfaceVar,
            tertiary: outline,
            disabled: pick("outline_variant", outline),
            onFill: onFill,
            accent: vivid(pFixed, primary),
            highlight: dark ? surfaceHighest : tone("primary", 90, "#FFE08A"),
            pressed: pick("secondary_container", surfaceHighest),
            success: dark ? tone("tertiary", 80, tertiary) : "#2F7A34",
            warning: dark ? tone("secondary", 80, secondary) : "#945F00",
            critical: error,
            slab: vivid(tone("tertiary", 70, tertiary), tertiary),
            yellow: vivid(tone("secondary", 85, sFixed), tone("secondary", 80, secondary)),
            pink: vivid(tFixed, tertiary),
            green: vivid(tone("tertiary", 85, tFixed), tone("tertiary", 80, tertiary)),
            purple: vivid(sFixed, secondary),
            coral: vivid(tone("error", 80, error), error),
            sky: vivid(pFixed, pCont),
            teal: vivid(tone("tertiary", 80, tFixed), tCont),
            orange: vivid(tone("primary", 80, pFixed), sCont),
            lime: vivid(tone("secondary", 90, sFixed), tone("primary", 80, primary)),
            tray: dark ? surfaceLowest : ink,
            trayText: dark ? onSurface : "#F8EEE2"
        }
    }

    function applyMatugen(themeObj, switchTo) {
        if (!themeObj || themeObj.id !== "matugen") return false
        matugenTheme = themeObj
        FileStore.write(matugenFile, JSON.stringify(themeObj))
        if (switchTo !== false) select("matugen")
        return true
    }

    function validHex(val, fallback) {
        const s = String(val ?? "").trim()
        return /^#[0-9a-fA-F]{6}$/.test(s) ? s.toUpperCase() : fallback
    }

    function normalizeCustomTheme(raw, existingId) {
        const src = raw ?? {}
        const paper = validHex(src.paper, "#F8EEE2")
        const isDarkTheme = src.dark !== undefined ? !!src.dark : (luminance(paper) < 0.24)
        const base = isDarkTheme ? staticThemes[1] : staticThemes[0]
        const cleanName = String(src.name ?? "My Theme").trim().slice(0, 32) || "My Theme"
        let id = String(existingId || src.id || "").trim().toLowerCase().replace(/[^a-z0-9_-]/g, "-")
        if (!id || !id.startsWith("custom-")) {
            const slug = cleanName.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "") || "palette"
            id = "custom-" + slug
            let n = 2
            while (customThemes.some(t => t.id === id) || staticThemes.some(t => t.id === id)) {
                id = "custom-" + slug + "-" + n
                n++
            }
        }
        const pick = key => validHex(src[key], base[key])
        const tray = pick("tray")
        const text = pick("text")
        const yellow = pick("yellow")
        const green = pick("green")
        const coral = pick("coral")
        const accent = pick("accent")
        return {
            id: id,
            name: cleanName,
            group: "custom",
            custom: true,
            dark: isDarkTheme,
            paper: paper,
            frame: validHex(src.frame, isDarkTheme ? pick("inset") : paper),
            face: pick("face"),
            inset: pick("inset"),
            ink: pick("ink"),
            text: text,
            secondary: pick("secondary"),
            tertiary: validHex(src.tertiary, base.tertiary),
            disabled: validHex(src.disabled, base.disabled),
            onFill: validHex(src.onFill, base.onFill),
            accent: accent,
            highlight: validHex(src.highlight, isDarkTheme ? pick("face") : yellow),
            pressed: validHex(src.pressed, base.pressed),
            success: validHex(src.success, isDarkTheme ? green : base.success),
            warning: validHex(src.warning, isDarkTheme ? yellow : base.warning),
            critical: validHex(src.critical, isDarkTheme ? coral : base.critical),
            slab: pick("slab"),
            yellow: yellow,
            pink: pick("pink"),
            green: green,
            purple: pick("purple"),
            coral: coral,
            sky: pick("sky"),
            teal: pick("teal"),
            orange: pick("orange"),
            lime: validHex(src.lime, base.lime),
            tray: tray,
            trayText: validHex(src.trayText, luminance(tray) > 0.179 ? "#15110E" : "#F8EEE2")
        }
    }

    function persistCustomThemes(list) {
        customThemes = list
        FileStore.write(customThemesFile, JSON.stringify(list))
    }

    function saveCustomTheme(themeObj, switchTo) {
        const clean = normalizeCustomTheme(themeObj, themeObj?.id && String(themeObj.id).startsWith("custom-") ? themeObj.id : "")
        const next = customThemes.filter(t => t.id !== clean.id).concat([clean])
        persistCustomThemes(next)
        if (switchTo !== false) select(clean.id)
        return clean
    }

    function deleteCustomTheme(id) {
        if (!id || !String(id).startsWith("custom-")) return false
        const next = customThemes.filter(t => t.id !== id)
        if (next.length === customThemes.length) return false
        persistCustomThemes(next)
        if (currentId === id) select("paper")
        return true
    }

    function duplicateTheme(sourceId, newName) {
        const src = themes.find(t => t.id === sourceId) ?? current
        const copy = Object.assign({}, src, {
            id: "",
            name: (newName || (src.name + " Copy")).slice(0, 32),
            group: "custom",
            custom: true
        })
        return saveCustomTheme(copy, true)
    }

    property string backdropMode: "none"
    property bool blurEnabled: false
    property bool popupConnected: false
    property real barOpacity: 1.0
    property real popupOpacity: 1.0
    property real settingsOpacity: 1.0
    readonly property bool isDark: _isDarkPalette(current)

    Component.onCompleted: {
        try {
            const m = FileStore.read(matugenFile)
            if (m) {
                const parsed = JSON.parse(m)
                if (parsed && parsed.id === "matugen" && parsed.paper) {
                    if (parsed.dark === undefined) parsed.dark = (parsed.mode !== "light")
                    if (!parsed.frame) parsed.frame = parsed.dark ? (parsed.inset || parsed.paper) : parsed.paper
                    matugenTheme = parsed
                }
            }
        } catch (_) {}
        try {
            const c = FileStore.read(customThemesFile)
            if (c) {
                const arr = JSON.parse(c)
                if (Array.isArray(arr)) {
                    const loaded = []
                    for (const item of arr) {
                        if (item && item.paper) loaded.push(normalizeCustomTheme(item, item.id))
                    }
                    customThemes = loaded
                }
            }
        } catch (_) {}
        try {
            const saved = FileStore.read(file)
            if (saved) currentId = JSON.parse(saved).theme ?? "paper"
        } catch (_) {}
        _snapToCurrent()
        Qt.callLater(() => { skin._ready = true })
    }
}
