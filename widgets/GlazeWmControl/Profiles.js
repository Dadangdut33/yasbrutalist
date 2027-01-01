.pragma library

// MotionWM profile order. Each tile is [left, top, width, height] on a 12 × 12 grid.
var profiles = [
    {key: "equal_columns", label: qsTr("Columns"), tiles: [[0,0,4,12],[4,0,4,12],[8,0,4,12]]},
    {key: "rows", label: qsTr("Rows"), tiles: [[0,0,12,4],[0,4,12,4],[0,8,12,4]]},
    {key: "grid", label: qsTr("Grid"), tiles: [[0,0,6,6],[6,0,6,6],[0,6,6,6],[6,6,6,6]]},
    {key: "vertical_stack", label: qsTr("Main left"), tiles: [[0,0,7,12],[7,0,5,6],[7,6,5,6]]},
    {key: "horizontal_stack", label: qsTr("Main top"), tiles: [[0,0,12,7],[0,7,6,5],[6,7,6,5]]},
    {key: "right_main_vertical_stack", label: qsTr("Main right"), tiles: [[5,0,7,12],[0,0,5,6],[0,6,5,6]]},
    {key: "bottom_main_horizontal_stack", label: qsTr("Main bottom"), tiles: [[0,5,12,7],[0,0,6,5],[6,0,6,5]]},
    {key: "dwindle", label: qsTr("Dwindle"), tiles: [[0,0,6,12],[6,0,6,6],[6,6,3,6],[9,6,3,6]]},
    {key: "scrolling", label: qsTr("Scrolling"), tiles: [[3,0,6,12],[0,0,3,12],[9,0,3,12]]},
    {key: "monocle", label: qsTr("Monocle"), tiles: [[0,0,12,12]]}
]

function profile(key) {
    return profiles.find(p => p.key === key) ?? null
}

// The WebSocket reports the active layout but not the configured style.
function style(config) {
    const section = config.split(/^\s*\[layout\]\s*(?:#.*)?$/m)[1]?.split(/^\s*\[/m)[0] ?? ""
    return section.match(/^\s*style\s*=\s*["'](niri|hyprland)["']/m)?.[1] ?? ""
}

// Update style = "niri" | "hyprland" inside [layout] while preserving comments and other sections.
function setStyle(config, nextStyle) {
    if (nextStyle !== "niri" && nextStyle !== "hyprland") return ""
    const raw = String(config ?? "")
    const eol = raw.includes("\r\n") ? "\r\n" : "\n"
    const header = raw.match(/^[ \t]*\[layout\][ \t]*(?:#[^\r\n]*)?(?:\r?\n|$)/m)
    if (!header) {
        const prefix = raw.length && !raw.endsWith("\n") ? raw + eol + eol : raw
        return prefix + "[layout]" + eol + 'style = "' + nextStyle + '"' + eol
    }
    const secStart = header.index + header[0].length
    const rest = raw.slice(secStart)
    const nextHeader = rest.match(/^[ \t]*\[/m)
    const secEnd = nextHeader ? secStart + nextHeader.index : raw.length
    const body = raw.slice(secStart, secEnd)
    const styleRe = /^([ \t]*style[ \t]*=[ \t]*)(["'])(niri|hyprland)\2/m
    const nextBody = styleRe.test(body)
        ? body.replace(styleRe, "$1$2" + nextStyle + "$2")
        : 'style = "' + nextStyle + '"' + eol + body
    return raw.slice(0, secStart) + nextBody + raw.slice(secEnd)
}
