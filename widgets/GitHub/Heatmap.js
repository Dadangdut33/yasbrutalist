.import "../../shell/BrutShell/Model.js" as Model

function colors(settings, palette, dark) {
    if (settings.heatmapPalette === "custom") return settings.heatmapColors
    if (settings.heatmapPalette === "github") return dark ? Model.githubNightGreens : Model.githubGreens
    // Darken active cells on light themes, lighten them on dark themes.
    const base = palette.inset
    const accent = dark ? palette.green : Qt.darker(palette.green, 2.4)
    return [base, Qt.tint(base, Qt.alpha(accent, 0.28)), Qt.tint(base, Qt.alpha(accent, 0.52)),
        Qt.tint(base, Qt.alpha(accent, 0.76)), accent]
}

function level(day) {
    return Math.max(0, Math.min(4, Math.round(Number(day?.level ?? day) || 0)))
}

function sample(count) {
    const pattern = [1, 0, 2, 1, 3, 4, 0, 0, 1, 3, 2, 4, 3, 2, 2, 4, 3, 0, 1, 2, 3]
    return Array.from({length: count}, (_, i) => pattern[i % pattern.length])
}
