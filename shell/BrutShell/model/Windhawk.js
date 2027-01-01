.pragma library

// ==================== WINDHAWK WINDOWS 11 TASKBAR STYLER ====================
var windhawkPresets = [
    { id: "floating", name: "Brutalist Floating Dock", desc: "Centered auto-width island with ink outline, optional hard slab shadow & bold active tiles" },
    { id: "pill", name: "Brutalist Pill Dock", desc: "Rounded capsule dock centered above the bottom edge with vivid accent indicators" },
    { id: "strip", name: "Brutalist Full Strip", desc: "Full-width bottom bar matching Yasbrutalist Connected & Frame bars with a crisp top ink edge" },
    { id: "acrylic", name: "Brutalist Acrylic Glass", desc: "Frosted Win11 Acrylic floating dock tinted to your theme with hard neo-brutalist outlines" }
]
var windhawkPresetIds = windhawkPresets.map(p => p.id)

function windhawkSettings(state) {
    const d = state?.dock ?? {}
    const w = d.windhawk ?? {}
    const preset = windhawkPresetIds.includes(w.preset) ? w.preset : "floating"
    const defRadius = preset === "pill" ? 20 : preset === "strip" ? 0 : 12
    const defMargin = preset === "strip" ? 0 : 6
    const showTray = w.showTray !== undefined ? !!w.showTray : (w.hideTray !== undefined ? !w.hideTray : false)
    const showWidgets = w.showWidgets !== undefined ? !!w.showWidgets : (w.hideExtras !== undefined ? !w.hideExtras : false)
    const showSearch = w.showSearch !== undefined ? !!w.showSearch : (w.hideExtras !== undefined ? !w.hideExtras : false)
    return {
        taskbarMode: d.taskbarMode === "windhawk" ? "windhawk" : "dock",
        preset: preset,
        colorMode: ["active", "paper", "night"].includes(w.colorMode) ? w.colorMode : "active",
        radius: Number.isInteger(w.radius) ? Math.max(0, Math.min(24, w.radius)) : defRadius,
        borderWidth: Number.isInteger(w.borderWidth) ? Math.max(1, Math.min(4, w.borderWidth)) : 2,
        hardShadow: w.hardShadow !== false,
        height: Number.isInteger(w.height) ? Math.max(40, Math.min(60, w.height)) : 48,
        bottomMargin: Number.isInteger(w.bottomMargin) ? Math.max(0, Math.min(20, w.bottomMargin)) : defMargin,
        showTray: showTray,
        showWidgets: showWidgets,
        showSearch: showSearch
    }
}

function toXamlHex(col, fallback) {
    const s = String(col ?? "").trim()
    if (/^#[0-9a-fA-F]{8}$/.test(s)) return s.toUpperCase()
    if (/^#[0-9a-fA-F]{6}$/.test(s)) return "#FF" + s.slice(1).toUpperCase()
    return fallback || "#FFF7F4EE"
}

function buildWindhawkConfig(opts, activePalette) {
    const cfg = opts || {}
    const preset = windhawkPresetIds.includes(cfg.preset) ? cfg.preset : "floating"
    const colorMode = ["active", "paper", "night"].includes(cfg.colorMode) ? cfg.colorMode : "active"
    const paperPal = { paper: "#F7F4EE", face: "#FFFFFF", ink: "#141210", accent: "#6F88FF", yellow: "#FFD23F" }
    const nightPal = { paper: "#18171C", face: "#23212A", ink: "#0B0A0D", accent: "#8DA4FF", yellow: "#F6C945" }
    const pal = colorMode === "paper" ? paperPal : colorMode === "night" ? nightPal : (activePalette || paperPal)

    const bgHex = toXamlHex(pal.paper, "#FFF7F4EE")
    const faceHex = toXamlHex(pal.face, "#FFFFFFFF")
    const inkHex = toXamlHex(pal.ink, "#FF141210")
    const accentHex = toXamlHex(pal.accent, "#FF6F88FF")
    const yellowHex = toXamlHex(pal.yellow, "#FFFFD23F")

    const isStrip = preset === "strip"
    const isAcrylic = preset === "acrylic"
    const radius = Number.isInteger(cfg.radius) ? Math.max(0, Math.min(24, cfg.radius)) : (preset === "pill" ? 20 : isStrip ? 0 : 12)
    const btnRadius = Math.max(0, Math.min(14, radius > 4 ? radius - 4 : radius))
    const bw = Number.isInteger(cfg.borderWidth) ? Math.max(1, Math.min(4, cfg.borderWidth)) : 2
    const hardShadow = cfg.hardShadow !== false
    const height = Number.isInteger(cfg.height) ? Math.max(40, Math.min(60, cfg.height)) : 48
    const bottomMargin = isStrip ? 0 : (Number.isInteger(cfg.bottomMargin) ? Math.max(0, Math.min(20, cfg.bottomMargin)) : 6)
    const showTray = cfg.showTray !== undefined ? !!cfg.showTray : (cfg.hideTray !== undefined ? !cfg.hideTray : false)
    const showWidgets = cfg.showWidgets !== undefined ? !!cfg.showWidgets : (cfg.hideExtras !== undefined ? !cfg.hideExtras : false)
    const showSearch = cfg.showSearch !== undefined ? !!cfg.showSearch : (cfg.hideExtras !== undefined ? !cfg.hideExtras : false)

    const frameBorder = isStrip
        ? ("0," + bw + ",0,0")
        : (hardShadow ? (bw + "," + bw + "," + (bw + 3) + "," + (bw + 3)) : String(bw))

    const dockBrush = isAcrylic
        ? ("<AcrylicBrush TintColor=\"" + bgHex + "\" TintOpacity=\"0.78\" FallbackColor=\"" + bgHex + "\" />")
        : ("<SolidColorBrush Color=\"" + bgHex + "\" />")

    // Windhawk's LoadStyleConstants lets user styleConstants override DockLike's DockBackground / DockTopGap / DockBottomGap
    // directly while preserving DockLike's exact Win11 22H2-26H2 centering & TrayInFrame layout math!
    const constants = isStrip ? [
        "BrutBg=" + bgHex,
        "BrutFace=" + faceHex,
        "BrutInk=" + inkHex,
        "BrutAccent=" + accentHex,
        "BrutYellow=" + yellowHex
    ] : [
        "DockBackground=" + dockBrush,
        "DockTopGap=2",
        "DockBottomGap=" + bottomMargin,
        "BrutBg=" + bgHex,
        "BrutFace=" + faceHex,
        "BrutInk=" + inkHex,
        "BrutAccent=" + accentHex,
        "BrutYellow=" + yellowHex
    ]

    const rules = []
    if (!isStrip) {
        // NEVER override TaskbarFrame/Grid#RootGrid/TaskbarFrameRepeater margins or backgrounds on DockLike;
        // DockLike paints the centered dock pill on Taskbar.TaskbarBackground > Grid using exact $DockOffset math.
        if (height !== 48) {
            rules.push({
                target: "Taskbar.TaskbarFrame",
                styles: ["Height=" + height]
            })
        }
        rules.push({
            target: "Taskbar.TaskbarFrame > Grid#RootGrid > Taskbar.TaskbarBackground > Grid",
            styles: [
                "Background:=$DockBackground",
                "BorderBrush:=<SolidColorBrush Color=\"$BrutInk\" />",
                "BorderThickness=" + frameBorder,
                "CornerRadius=" + radius
            ]
        })
    } else {
        if (height !== 48) {
            rules.push({
                target: "Taskbar.TaskbarFrame",
                styles: ["Height=" + height]
            })
        }
        rules.push({
            target: "Taskbar.TaskbarFrame > Grid#RootGrid > Taskbar.TaskbarBackground > Grid",
            styles: [
                "BorderBrush:=<SolidColorBrush Color=\"$BrutInk\" />",
                "BorderThickness=" + frameBorder
            ]
        })
        rules.push({
            target: "Taskbar.TaskbarFrame > Grid#RootGrid > Taskbar.TaskbarBackground > Grid > Rectangle#BackgroundFill",
            styles: ["Fill:=<SolidColorBrush Color=\"$BrutBg\" />"]
        })
        rules.push({
            target: "Rectangle#BackgroundStroke",
            styles: ["Visibility=Collapsed"]
        })
    }

    // Start button (dual selector matches both Win11 22H2/23H2 and Win11 24H2/25H2/26H2 XAML trees)
    rules.push({
        target: "Taskbar.ExperienceToggleButton#LaunchListButton[AutomationProperties.AutomationId=StartButton] > Taskbar.TaskListButtonPanel#ExperienceToggleButtonRootPanel > Grid > Border#BackgroundElement, Taskbar.ExperienceToggleButton#LaunchListButton[AutomationProperties.AutomationId=StartButton] > Taskbar.TaskListButtonPanel#ExperienceToggleButtonRootPanel > Border#BackgroundElement",
        styles: [
            "CornerRadius=" + btnRadius,
            "Background:=<SolidColorBrush Color=\"$BrutYellow\" />",
            "BorderBrush:=<SolidColorBrush Color=\"$BrutInk\" />",
            "BorderThickness=" + bw
        ]
    })

    // Taskbar app buttons (dual selector + real Win11 @CommonStates state names)
    rules.push({
        target: "Taskbar.TaskListButtonPanel@CommonStates > Grid > Border#BackgroundElement, Taskbar.TaskListButtonPanel@CommonStates > Border#BackgroundElement",
        styles: [
            "CornerRadius=" + btnRadius,
            "BorderBrush:=<SolidColorBrush Color=\"$BrutInk\" />",
            "BorderThickness@ActiveNormal=" + bw,
            "BorderThickness@ActivePointerOver=" + bw,
            "BorderThickness@InactivePointerOver=" + bw,
            "BorderThickness@ActivePressed=" + bw,
            "BorderThickness@InactivePressed=" + bw,
            "BorderThickness@InactiveNormal=0",
            "Background@ActiveNormal:=<SolidColorBrush Color=\"$BrutFace\" />",
            "Background@ActivePointerOver:=<SolidColorBrush Color=\"$BrutYellow\" />",
            "Background@InactivePointerOver:=<SolidColorBrush Color=\"$BrutYellow\" />",
            "Background@ActivePressed:=<SolidColorBrush Color=\"$BrutYellow\" />",
            "Background@InactivePressed:=<SolidColorBrush Color=\"$BrutYellow\" />",
            "Background@InactiveNormal=Transparent"
        ]
    })

    // Bold accent running indicator pill
    rules.push({
        target: "Rectangle#RunningIndicator",
        styles: [
            "Fill:=<SolidColorBrush Color=\"$BrutAccent\" />",
            "Height=4",
            "RadiusX=2",
            "RadiusY=2"
        ]
    })

    // Right System Tray, Clock & Quick Settings island
    if (showTray) {
        rules.push({
            target: "StackPanel#SystemTrayFrameGrid, Grid#SystemTrayFrameGrid",
            styles: [
                isStrip ? "Background:=<SolidColorBrush Color=\"$BrutFace\" />" : "Background:=$DockBackground",
                "BorderBrush:=<SolidColorBrush Color=\"$BrutInk\" />",
                "BorderThickness=" + frameBorder,
                "CornerRadius=" + (isStrip ? btnRadius : radius),
                isStrip ? "Margin=4,3,8,3" : ("Margin=0,2,8," + bottomMargin),
                "Padding=8,0,8,0",
                "BackgroundSizing=OuterBorderEdge"
            ]
        })
    } else {
        rules.push({
            target: "Taskbar.TaskbarExtensionElement > ContentPresenter > SystemTray.SystemTrayFrame",
            styles: ["Visibility=Collapsed", "Width=0"]
        })
        rules.push({
            target: "StackPanel#SystemTrayFrameGrid, Grid#SystemTrayFrameGrid",
            styles: ["Visibility=Collapsed"]
        })
    }

    // Left Windows Widgets button
    if (showWidgets) {
        rules.push({
            target: "Taskbar.AugmentedEntryPointButton#AugmentedEntryPointButton > Taskbar.TaskListButtonPanel#ExperienceToggleButtonRootPanel",
            styles: [
                isStrip ? "Background:=<SolidColorBrush Color=\"$BrutFace\" />" : "Background:=$DockBackground",
                "BorderBrush:=<SolidColorBrush Color=\"$BrutInk\" />",
                "BorderThickness=" + frameBorder,
                "CornerRadius=" + (isStrip ? btnRadius : radius),
                "Padding=6,0,6,0"
            ]
        })
    } else {
        rules.push({
            target: "Taskbar.AugmentedEntryPointButton#AugmentedEntryPointButton",
            styles: ["Visibility=Collapsed", "Width=0"]
        })
    }

    // Windows Search button
    if (showSearch) {
        rules.push({
            target: "SearchUx.SearchUI.SearchButtonRootGrid#SearchBoxButtonRootPanel@CommonStates > Grid > Border#BackgroundElement, SearchUx.SearchUI.SearchButtonRootGrid#SearchBoxButtonRootPanel@CommonStates > Border#BackgroundElement",
            styles: [
                "CornerRadius=" + btnRadius,
                "Background:=<SolidColorBrush Color=\"$BrutFace\" />",
                "BorderBrush:=<SolidColorBrush Color=\"$BrutInk\" />",
                "BorderThickness=" + bw
            ]
        })
    } else {
        rules.push({
            target: "Taskbar.SearchBoxButton",
            styles: ["Visibility=Collapsed"]
        })
    }

    const out = { theme: isStrip ? "" : "DockLike" }
    for (let i = 0; i < constants.length; ++i) {
        out["styleConstants[" + i + "]"] = constants[i]
    }
    for (let i = 0; i < rules.length; ++i) {
        out["controlStyles[" + i + "].target"] = rules[i].target
        for (let j = 0; j < rules[i].styles.length; ++j) {
            out["controlStyles[" + i + "].styles[" + j + "]"] = rules[i].styles[j]
        }
    }
    return out
}

function buildWindhawkJson(opts, activePalette) {
    return JSON.stringify(buildWindhawkConfig(opts, activePalette), null, 2)
}
