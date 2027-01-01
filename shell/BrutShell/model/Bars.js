.pragma library
.import "Widgets.js" as Widgets

var edges = ["top", "right", "bottom", "left"]
var styles = ["island", "separated", "connected", "frame"]
var slots = ["left", "center", "right"]

var hideModes = ["never", "maximized", "always"]
var minThickness = 24
var maxThickness = 128
var maxFrameRadius = 64
var maxWidgetGap = 32
var maxEndPad = 48
var maxCrossPad = 24

function edgePaddingRows(edge) {
    if (edge === "left") return [
        {key: "padStart", caption: "Top padding · px", max: maxEndPad, kind: "end"},
        {key: "padEnd", caption: "Bottom padding · px", max: maxEndPad, kind: "end"},
        {key: "padOuter", caption: "Left padding (outer) · px", max: maxCrossPad, kind: "cross"},
        {key: "padInner", caption: "Right padding (inner) · px", max: maxCrossPad, kind: "cross"}
    ]
    if (edge === "right") return [
        {key: "padStart", caption: "Top padding · px", max: maxEndPad, kind: "end"},
        {key: "padEnd", caption: "Bottom padding · px", max: maxEndPad, kind: "end"},
        {key: "padInner", caption: "Left padding (inner) · px", max: maxCrossPad, kind: "cross"},
        {key: "padOuter", caption: "Right padding (outer) · px", max: maxCrossPad, kind: "cross"}
    ]
    if (edge === "bottom") return [
        {key: "padInner", caption: "Top padding (inner) · px", max: maxCrossPad, kind: "cross"},
        {key: "padOuter", caption: "Bottom padding (outer) · px", max: maxCrossPad, kind: "cross"},
        {key: "padStart", caption: "Left padding · px", max: maxEndPad, kind: "end"},
        {key: "padEnd", caption: "Right padding · px", max: maxEndPad, kind: "end"}
    ]
    return [
        {key: "padOuter", caption: "Top padding (outer) · px", max: maxCrossPad, kind: "cross"},
        {key: "padInner", caption: "Bottom padding (inner) · px", max: maxCrossPad, kind: "cross"},
        {key: "padStart", caption: "Left padding · px", max: maxEndPad, kind: "end"},
        {key: "padEnd", caption: "Right padding · px", max: maxEndPad, kind: "end"}
    ]
}

function safeInsets(state, screenName, primaryName) {
    const insets = { top: 0, bottom: 0, left: 0, right: 0 }
    if (!state) return insets
    const list = surfaces(state)
    for (const b of list) {
        const applies = b.screen === "**"
            || b.screen === screenName
            || (b.screen === "primary" && (!primaryName || screenName === primaryName))
        if (!applies) continue
        const d = depth(b)
        if (d > (insets[b.edge] ?? 0)) insets[b.edge] = d
    }
    return insets
}

// Group members stay in native slots so each keeps its own settings and pointer actions.
function groupOf(bar, name) {
    return bar?.groups?.find(g => g.includes(name))
}
function detach(bar, name) {
    if (!bar.groups) return
    bar.groups = bar.groups.map(g => g.filter(n => n !== name)).filter(g => g.length > 1)
    if (!bar.groups.length) delete bar.groups
}
function combine(bar, first, next) {
    const slot = slots.find(s => bar[s].includes(first))
    if (!slot || first === next || !Widgets.options[Widgets.widgetType(next)]) return
    detach(bar, next)
    for (const s of slots) bar[s] = bar[s].filter(n => n !== next)
    const group = groupOf(bar, first) ?? [first]
    if (group.length === 1) bar.groups = (bar.groups ?? []).concat([group])
    bar[slot].splice(bar[slot].indexOf(group[group.length - 1]) + 1, 0, next)
    group.push(next)
}
function newBar(id, edge) {
    return {id: id, edge: edge, screen: "**", style: "island", thickness: 48, gap: 6,
        reserve: true, left: ["PowerMenu"], center: ["BrutClock"], right: ["Volume"], settings: {}}
}

// Display names can change without breaking YASB IDs or per-widget settings.
function title(bar) { return bar.title?.trim() || bar.id }

function addBar(state) {
    let n = 1
    while (state.bars.some(b => b.id === "bar-" + n)) ++n
    state.bars.push(newBar("bar-" + n, edges.find(e => !state.bars.some(b => b.edge === e)
        && !(state.dock.enabled && state.dock.edge === e)) || "top"))
}

function move(bar, source, index, target, position) {
    const name = bar[source][index]
    const current = groupOf(bar, name)
    if (source === target && current?.includes(bar[target][position])) {
        const start = bar[source].indexOf(current[0])
        current.splice(index - start, 1)
        current.splice(position - start, 0, name)
        bar[source].splice(start, current.length, ...current)
        return
    }
    bar[source].splice(index, 1)
    detach(bar, name)
    const neighbor = groupOf(bar, bar[target][position])
    if (neighbor && neighbor.includes(bar[target][position - 1]))
        position = position < index ? bar[target].indexOf(neighbor[0])
            : bar[target].indexOf(neighbor[neighbor.length - 1]) + 1
    bar[target].splice(position, 0, name)
}

function isBarEnabled(bar) {
    return bar?.enabled !== false
}
function isWidgetDisabled(bar, name) {
    return Array.isArray(bar?.disabled) && bar.disabled.includes(name)
}
function setWidgetDisabled(bar, name, disabled) {
    if (!bar || !name) return
    const cur = Array.isArray(bar.disabled) ? bar.disabled.filter(n => n !== name) : []
    if (disabled) cur.push(name)
    if (cur.length) bar.disabled = cur
    else delete bar.disabled
}

// Array order is the corner priority. A frame has one leader per display target.
function frameLeader(state, bar) {
    return state.bars.find(b => b.enabled !== false && b.screen === bar.screen && b.style === "frame")
}

function setBarStyle(state, bar, style) {
    const leader = frameLeader(state, bar)
    if (style === "frame" && leader && leader !== bar) {
        bar.joinFrame = leader.joinFrame ?? true
        if (bar.joinFrame) {
            if (leader.frameColor !== undefined) bar.frameColor = leader.frameColor
            else delete bar.frameColor
            bar.frameRadius = leader.frameRadius ?? 0
        }
    }
    bar.style = style
    if (leader === bar && style !== "frame") transferFrame(leader, frameLeader(state, bar))
}

function transferFrame(first, leader) {
    if (!first || !leader || first === leader) return
    leader.joinFrame = first.joinFrame ?? true
    if (leader.joinFrame) {
        if (first.frameColor !== undefined) leader.frameColor = first.frameColor
        else delete leader.frameColor
        leader.frameRadius = first.frameRadius ?? 0
    }
}

function moveBar(state, index, delta) {
    const next = index + delta
    if (next < 0 || next >= state.bars.length) return index
    const bar = state.bars[index]
    const first = frameLeader(state, bar)
    state.bars.splice(index, 1)
    state.bars.splice(next, 0, bar)
    transferFrame(first, frameLeader(state, bar))
    return next
}

function sideEdges(edge) {
    return edge === "left" || edge === "right" ? ["top", "bottom"] : ["left", "right"]
}

function depth(bar) {
    return bar.thickness + (bar.style === "frame" || bar.style === "border" ? 0 : (bar.gap ?? 0) + (bar.frame ? 8 : 0))
}

// A common native margin covers every instance of a mirrored bar. When an
// earlier bar targets only one display, the layout applies the rest locally.
function clearance(list, bar, side, display, primary) {
    const term = selector => selector === "primary" ? primary : selector
    for (const prior of list) {
        if (prior.id === bar.id) break
        if (prior.edge !== side) continue
        if (prior.screen !== "**" && prior.screen !== bar.screen &&
            (!display || term(prior.screen) !== display)) continue
        return depth(prior)
    }
    return 0
}

function extraTrim(list, bar, side, display, primary) {
    if (!bar) return 0
    const offset = clearance(list, bar, side, display, primary)
    return Math.max(0, offset - (bar.trim?.[side] ?? 0))
}

// Fill only unoccupied edges. Several frame bars share one perimeter.
function surfaces(state, legacy) {
    const enabledBars = state.bars.filter(b => b.enabled !== false)
    const list = enabledBars.map(bar => Object.assign({}, bar))
    if (state.dock.enabled) list.push(Object.assign({}, state.dock, {
        id: "dock", style: "island", gap: state.dock.gap ?? 6, reserve: state.dock.autoHide === "never",
        left: [], center: ["Taskbar"], right: []
    }))
    for (const bar of enabledBars.filter(b => b.style === "frame")) {
        for (const edge of edges) {
            let surface = list.find(b => b.screen === bar.screen && b.edge === edge)
            if (!surface) {
                surface = {id: bar.id + "-" + edge, edge: edge, screen: bar.screen,
                    style: "border", thickness: 8, reserve: bar.reserve, left: [], center: [], right: []}
                list.push(surface)
            }
            if (!legacy && (!surface.frame || surface.id === bar.id)) {
                const first = frameLeader(state, bar)
                const joined = first.joinFrame !== false
                const paint = joined ? first : bar
                surface.frame = {color: paint.frameColor ?? "frame", radius: paint.frameRadius ?? 0, joined}
            }
        }
    }
    for (const bar of list) {
        bar.trim = {}
        for (const side of sideEdges(bar.edge)) bar.trim[side] = clearance(list, bar, side)
        if (!bar.frame) continue
        const edgeInfo = edge => {
            const neighbor = list.find(b => b.screen === bar.screen && b.edge === edge)
            if (!neighbor?.frame) return {width: 0, radius: 0, color: bar.frame.color}
            const owner = list.indexOf(bar) < list.indexOf(neighbor) ? bar : neighbor
            const band = neighbor.style === "frame" ? neighbor.thickness : 8
            // The earlier window owns the whole corner, including any frame
            // paint beneath a floating island. Offsets are local to the host.
            return { width: band - bar.trim[edge], covered: depth(neighbor) - band,
                capColor: neighbor.frame.color,
                radius: Math.min(maxFrameRadius, owner.frame.radius), color: owner.frame.color }
        }
        const vertical = ["left", "right"].includes(bar.edge)
        bar.frame.start = edgeInfo(vertical ? "top" : "left")
        bar.frame.end = edgeInfo(vertical ? "bottom" : "right")
    }
    return list
}
