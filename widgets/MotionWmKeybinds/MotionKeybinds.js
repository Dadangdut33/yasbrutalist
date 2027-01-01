.pragma library

// Pure JS parser for MotionWM's %APPDATA%\MotionWM\config.toml keybindings.
// Supports [layout] style ("niri" | "hyprland"), [input] drag_with_win,
// [bindings], [niri.bindings], [hyprland.bindings], "unbind" removals, and [modes.<name>].

function normalizeKey(raw) {
    return String(raw || "")
        .trim()
        .replace(/\s*\+\s*/g, "+")
        .split("+")
        .filter(Boolean)
        .map(tok => {
            const low = tok.toLowerCase()
            if (low === "win" || low === "lwin" || low === "super" || low === "meta") return "Win"
            if (low === "rwin") return "RWin"
            if (low === "alt" || low === "lalt") return "Alt"
            if (low === "ctrl" || low === "control" || low === "lctrl") return "Ctrl"
            if (low === "shift" || low === "lshift") return "Shift"
            if (low === "pageup" || low === "pgup" || low === "page_up") return "PgUp"
            if (low === "pagedown" || low === "pgdn" || low === "page_down") return "PgDn"
            if (low === "escape" || low === "esc") return "Esc"
            if (low === "return" || low === "enter") return "Enter"
            if (low === "tab") return "Tab"
            if (low === "space") return "Space"
            if (low === "left") return "←"
            if (low === "right") return "→"
            if (low === "up") return "↑"
            if (low === "down") return "↓"
            if (low === "arrows" || low === "arrow") return "Arrows"
            if (low === "wheel") return "Wheel"
            if (tok.length === 1) return tok.toUpperCase()
            return tok.charAt(0).toUpperCase() + tok.slice(1)
        })
        .join("+")
}

function splitKeycaps(combo) {
    const raw = String(combo || "").trim()
    if (!raw) return []
    const parts = []
    let cur = ""
    for (let i = 0; i < raw.length; ++i) {
        const ch = raw[i]
        if (ch === "+" && cur.length > 0 && !(i + 1 < raw.length && raw[i + 1] === " " && cur.endsWith(" "))) {
            parts.push(cur.trim())
            cur = ""
        } else {
            cur += ch
        }
    }
    if (cur.trim()) parts.push(cur.trim())
    return parts.filter(Boolean)
}

function canonicalLookupKey(combo) {
    return normalizeKey(combo).toLowerCase()
}

function humanizeCommand(cmd) {
    const raw = String(cmd || "").trim()
    if (!raw) return { label: "Custom action", category: "System" }
    const low = raw.toLowerCase()
    if (low === "unbind") return { label: "Unbound", category: "System" }
    if (low === "toggle-overview") return { label: "Toggle workspace overview", category: "Workspaces" }
    if (low === "toggle-floating") return { label: "Toggle float / tile", category: "Windows" }
    if (low === "toggle-fullscreen") return { label: "Toggle fullscreen", category: "Windows" }
    if (low === "toggle-minimized") return { label: "Minimize window", category: "Windows" }
    if (low === "toggle-pin") return { label: "Pin / unpin window", category: "Windows" }
    if (low === "toggle-taskbar") return { label: "Show / hide Windows taskbar", category: "System" }
    if (low === "toggle-tiling-direction") return { label: "Flip split direction", category: "Layouts" }
    if (low === "toggle-monocle") return { label: "Toggle monocle layout", category: "Layouts" }
    if (low === "wm-toggle-pause" || low === "toggle-pause") return { label: "Pause / resume tiling", category: "System" }
    if (low === "reload" || low === "wm-reload-config") return { label: "Reload MotionWM config", category: "System" }
    if (low === "quit" || low === "stop") return { label: "Stop tiling & restore windows", category: "System" }
    if (low === "save-layout") return { label: "Save current layout", category: "Layouts" }
    if (low === "load-layout") return { label: "Load saved layout", category: "Layouts" }
    if (low === "unstack") return { label: "Unstack window", category: "Windows" }
    if (low === "center-column") return { label: "Center focused column", category: "Layouts" }

    if (/^mode\s+/i.test(raw)) {
        const m = raw.replace(/^mode\s+/i, "").trim()
        return { label: m.toLowerCase() === "default" ? "Exit submode" : ("Enter " + m + " mode"), category: "Modes" }
    }
    if (/^focus\s+--toggle-floating/i.test(raw)) return { label: "Switch focus: tiled / floating", category: "Navigation" }
    if (/^focus\s+--direction\s+(\w+)/i.test(raw)) {
        const d = raw.match(/^focus\s+--direction\s+(\w+)/i)[1]
        return { label: "Focus " + d, category: "Navigation" }
    }
    if (/^focus\s+--workspace\s+(.+)/i.test(raw)) {
        const ws = raw.match(/^focus\s+--workspace\s+(\S+)/i)[1]
        const extra = raw.includes(";") ? (" + " + raw.split(";").slice(1).join(";").trim()) : ""
        return { label: "Focus workspace " + ws + extra, category: "Workspaces" }
    }
    if (/^move\s+--direction\s+(\w+)/i.test(raw)) {
        const d = raw.match(/^move\s+--direction\s+(\w+)/i)[1]
        return { label: "Move window " + d, category: "Windows" }
    }
    if (/^move-workspace\s+--monitor\s+(\S+)/i.test(raw)) {
        const m = raw.match(/^move-workspace\s+--monitor\s+(\S+)/i)[1]
        return { label: "Move workspace to monitor " + m, category: "Workspaces" }
    }
    if (/^stack\s+--direction\s+(\w+)/i.test(raw)) {
        const d = raw.match(/^stack\s+--direction\s+(\w+)/i)[1]
        return { label: "Stack window " + d, category: "Windows" }
    }
    if (/^cycle-stack\s+(\w+)/i.test(raw)) {
        const d = raw.match(/^cycle-stack\s+(\w+)/i)[1]
        return { label: "Cycle stack (" + d + ")", category: "Windows" }
    }
    if (/^layout\s+(.+)/i.test(raw)) {
        const l = raw.match(/^layout\s+(.+)/i)[1].trim().replace(/_/g, " ")
        return { label: "Layout: " + l, category: "Layouts" }
    }
    if (/^launch\s+(.+)/i.test(raw)) {
        const app = raw.match(/^launch\s+(.+)/i)[1].trim()
        return { label: "Launch " + app, category: "System" }
    }

    const cat = /workspace|monitor|overview/i.test(raw) ? "Workspaces"
        : /focus|prev|next/i.test(raw) ? "Navigation"
        : /layout|column|split|scroll|monocle/i.test(raw) ? "Layouts"
        : /float|move|resize|stack|pin|fullscreen|minimiz|close/i.test(raw) ? "Windows"
        : "System"
    const clean = raw.charAt(0).toUpperCase() + raw.slice(1)
    return { label: clean, category: cat }
}

function defaultBindings(style, dragWithWin) {
    const isNiri = style === "niri"
    const list = []
    const add = (combo, label, category, command) => {
        list.push({
            combo: normalizeKey(combo),
            keycaps: splitKeycaps(normalizeKey(combo)),
            label: label,
            category: category,
            command: command || "",
            source: "default",
            mode: ""
        })
    }

    // Navigation
    if (isNiri) {
        add("Win+Arrows", "Focus neighboring window or column", "Navigation", "focus --direction")
        add("Win+Shift+Arrows", "Move window across columns or workspaces", "Windows", "move --direction")
        add("Win+Wheel", "Scroll horizontally across columns", "Navigation", "scroll-columns")
        add("Win+Shift+Wheel", "Switch workspaces vertically", "Workspaces", "scroll-workspaces")
    } else {
        add("Win+H/J/K/L", "Focus left / down / up / right", "Navigation", "focus --direction")
        add("Win+Shift+H/J/K/L", "Move or swap window", "Windows", "move --direction")
    }
    add("Alt+Shift+T", "Switch focus between tiled and floating", "Navigation", "focus --toggle-floating")

    // Workspaces
    add("Win+O", "Toggle workspace overview", "Workspaces", "toggle-overview")
    add("Win+1…0", "Switch to workspace 1–10 on this display", "Workspaces", "focus --workspace")
    add("Win+Shift+1…0", "Take focused app to workspace 1–10", "Workspaces", "move-to-workspace --follow")
    add("Win+Alt+1…0", "Send focused app to workspace 1–10", "Workspaces", "move-to-workspace")
    add("Win+PgUp / PgDn", "Previous / next workspace", "Workspaces", "focus --prev/next-workspace")
    add("Win+Shift+PgUp / PgDn", "Take app to previous / next workspace", "Workspaces", "move-to-workspace --prev/next")

    // Windows & Resizing
    add("Alt+T", "Float or tile focused window", "Windows", "toggle-floating")
    add("Alt+Shift+F", "Toggle fullscreen (fill display)", "Windows", "toggle-fullscreen")
    add("Alt+Shift+E", "Interactive resize mode (Esc to finish)", "Windows", "mode resize")
    add("Alt+= / -", "Resize window wider / narrower", "Windows", "resize width")
    add(isNiri ? "Win+Shift++ / -" : "Alt+Shift++ / -", "Resize window taller / shorter", "Windows", "resize height")
    add("Win+Alt+Arrows", "Group / stack window with neighbor", "Windows", "stack --direction")
    if (dragWithWin !== false) {
        add("Win+Left Drag", "Move window from anywhere inside", "Windows", "drag-move")
        add("Win+Right Drag", "Resize window from anywhere inside", "Windows", "drag-resize")
    }

    // Layouts
    if (!isNiri) {
        add("Win+[ / ]", "Cycle workspace layout profile", "Layouts", "layout prev / next")
    }
    add("Win+Alt+S", "Toggle scrolling columns on workspace", "Layouts", "layout scrolling")
    add("Win+Alt+W", "Cycle scrolling column width preset", "Layouts", "cycle-column-width")
    add("Win+Alt+C", "Center focused column", "Layouts", "center-column")

    // System
    add("Alt+P", "Pause or resume tiling", "System", "wm-toggle-pause")
    add("Alt+Shift+B", "Show or hide Windows taskbar", "System", "toggle-taskbar")
    add("Alt+Shift+O", "Reload MotionWM configuration", "System", "reload")
    add("Alt+Shift+Q", "Stop tiling and restore all windows", "System", "quit")

    return list
}

function unquoteToml(raw) {
    const s = String(raw || "").trim()
    if (s.length >= 2 && s[0] === '"' && s[s.length - 1] === '"') {
        return s.slice(1, -1).replace(/\\(["\\])/g, "$1")
    }
    if (s.length >= 2 && s[0] === "'" && s[s.length - 1] === "'") {
        return s.slice(1, -1)
    }
    return s
}

function stripTomlComment(line) {
    let inSingle = false
    let inDouble = false
    let esc = false
    for (let i = 0; i < line.length; ++i) {
        const ch = line[i]
        if (esc) { esc = false; continue }
        if (inDouble && ch === "\\") { esc = true; continue }
        if (!inSingle && ch === '"') { inDouble = !inDouble; continue }
        if (!inDouble && ch === "'") { inSingle = !inSingle; continue }
        if (!inSingle && !inDouble && ch === "#") return line.slice(0, i)
    }
    return line
}

function parseKeyVal(cleanLine) {
    let inSingle = false
    let inDouble = false
    let esc = false
    let eqIdx = -1
    for (let i = 0; i < cleanLine.length; ++i) {
        const ch = cleanLine[i]
        if (esc) { esc = false; continue }
        if (inDouble && ch === "\\") { esc = true; continue }
        if (!inSingle && ch === '"') { inDouble = !inDouble; continue }
        if (!inDouble && ch === "'") { inSingle = !inSingle; continue }
        if (!inSingle && !inDouble && ch === "=") { eqIdx = i; break }
    }
    if (eqIdx <= 0) return null
    const k = unquoteToml(cleanLine.slice(0, eqIdx))
    const v = unquoteToml(cleanLine.slice(eqIdx + 1))
    if (!k) return null
    return { key: k, value: v }
}

function parseConfig(tomlText, includeDefaults) {
    const raw = String(tomlText || "")
    const wantDefaults = includeDefaults !== false
    let style = "hyprland"
    let dragWithWin = true
    let section = ""
    const sharedBindings = []
    const niriBindings = []
    const hyprBindings = []
    const modes = {}

    const lines = raw.split(/\r?\n/)
    for (let i = 0; i < lines.length; ++i) {
        const cleaned = stripTomlComment(lines[i]).trim()
        if (!cleaned) continue
        if (cleaned.startsWith("[[")) {
            section = ""
            continue
        }
        const secMatch = cleaned.match(/^\[([^\]]+)\]$/)
        if (secMatch) {
            section = secMatch[1].trim().toLowerCase()
            continue
        }
        const kv = parseKeyVal(cleaned)
        if (!kv) continue
        if (section === "layout" && kv.key.toLowerCase() === "style") {
            const sv = kv.value.toLowerCase()
            if (sv === "niri" || sv === "hyprland") style = sv
        } else if (section === "input" && kv.key.toLowerCase() === "drag_with_win") {
            dragWithWin = kv.value.toLowerCase() !== "false"
        } else if (section === "bindings") {
            sharedBindings.push(kv)
        } else if (section === "niri.bindings") {
            niriBindings.push(kv)
        } else if (section === "hyprland.bindings") {
            hyprBindings.push(kv)
        } else if (section.startsWith("modes.")) {
            const mName = section.slice(6).trim()
            if (mName) {
                if (!modes[mName]) modes[mName] = []
                modes[mName].push(kv)
            }
        }
    }

    const base = wantDefaults ? defaultBindings(style, dragWithWin) : []
    const byKey = {}
    const ordered = []
    for (const item of base) {
        const ck = canonicalLookupKey(item.combo)
        byKey[ck] = item
        ordered.push(item)
    }

    const unbound = []
    const applyLayer = (entries, layerName) => {
        for (const kv of entries) {
            const norm = normalizeKey(kv.key)
            const ck = canonicalLookupKey(norm)
            const val = String(kv.value || "").trim()
            if (val.toLowerCase() === "unbind") {
                if (byKey[ck]) {
                    const idx = ordered.indexOf(byKey[ck])
                    if (idx >= 0) ordered.splice(idx, 1)
                    delete byKey[ck]
                }
                unbound.push(norm)
                continue
            }
            const info = humanizeCommand(val)
            const entry = {
                combo: norm,
                keycaps: splitKeycaps(norm),
                label: info.label,
                category: info.category,
                command: val,
                source: layerName,
                mode: ""
            }
            if (byKey[ck]) {
                const idx = ordered.indexOf(byKey[ck])
                if (idx >= 0) ordered[idx] = entry
                else ordered.unshift(entry)
                byKey[ck] = entry
            } else {
                ordered.unshift(entry)
                byKey[ck] = entry
            }
        }
    }

    applyLayer(sharedBindings, "custom")
    applyLayer(style === "niri" ? niriBindings : hyprBindings, "custom")

    const modeNames = Object.keys(modes)
    for (const mName of modeNames) {
        for (const kv of modes[mName]) {
            const norm = normalizeKey(kv.key)
            const info = humanizeCommand(kv.value)
            ordered.push({
                combo: norm,
                keycaps: splitKeycaps(norm),
                label: info.label,
                category: "Modes",
                command: kv.value,
                source: "mode",
                mode: mName
            })
        }
    }

    const customCount = ordered.filter(e => e.source === "custom" || e.source === "mode").length
    return {
        style: style,
        dragWithWin: dragWithWin,
        entries: ordered,
        unbound: unbound,
        customCount: customCount,
        modes: modeNames
    }
}
