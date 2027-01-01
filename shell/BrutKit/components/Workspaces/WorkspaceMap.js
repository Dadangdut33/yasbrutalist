// Match the owning bar to a monitor before filtering the WebSocket snapshot.
// Qt may report logical pixels while the window manager reports physical ones.
function monitorBounds(m) {
    if (!m || typeof m !== "object") return null
    const rect = m.rect ?? m.bounds ?? m.workArea ?? m.work_area ?? null
    const x = Number(m.x ?? rect?.x ?? rect?.left)
    const y = Number(m.y ?? rect?.y ?? rect?.top)
    const w = Number(m.width ?? rect?.width ?? (rect && rect.right !== undefined && rect.left !== undefined ? (rect.right - rect.left) : NaN))
    const h = Number(m.height ?? rect?.height ?? (rect && rect.bottom !== undefined && rect.top !== undefined ? (rect.bottom - rect.top) : NaN))
    if (!isFinite(x) || !isFinite(y)) return null
    return { x: x, y: y, w: isFinite(w) ? w : 0, h: isFinite(h) ? h : 0 }
}

function matchMonitor(monitors, screenName, screens, fallbackScreen) {
    if (!monitors || !monitors.length) return null
    if (monitors.length === 1) return monitors[0]
    const scr = screens.find(s => s.name === screenName)
        ?? fallbackScreen
        ?? null
    const nameCandidates = [
        String(screenName || ""),
        String(scr?.name || ""),
        String(scr?.model || ""),
        String(scr?.serialNumber || "")
    ].map(s => s.trim().toLowerCase()).filter(Boolean)

    // 1. Name / deviceName / hardwareId match
    if (nameCandidates.length) {
        const byName = monitors.find(m => {
            const fields = [
                m.deviceName, m.device_name, m.name, m.hardwareId, m.hardware_id,
                m.friendlyName, m.friendly_name, m.model, m.serialNumber
            ].map(v => String(v ?? "").trim().toLowerCase()).filter(Boolean)
            return fields.some(f => nameCandidates.some(c =>
                f === c || f.endsWith("\\" + c) || c.endsWith("\\" + f) || f.endsWith(c) || c.endsWith(f)))
        })
        if (byName) return byName
    }

    // 2. Geometry match (logical Qt coordinates and Win32 physical DPI-scaled coordinates)
    if (scr) {
        const dpr = Number(scr.devicePixelRatio) || 1
        const sx = Number(scr.virtualX) || 0
        const sy = Number(scr.virtualY) || 0
        const sw = Number(scr.width) || 0
        const sh = Number(scr.height) || 0
        let best = null
        let bestScore = Infinity
        for (const m of monitors) {
            const b = monitorBounds(m)
            if (!b) continue
            const mScale = Number(m.scaleFactor ?? m.scale_factor ?? (m.dpi ? Number(m.dpi) / 96 : 0)) || dpr
            const diffs = [
                Math.abs(b.x - sx) + Math.abs(b.y - sy) + (b.w > 0 ? Math.abs(b.w - sw) + Math.abs(b.h - sh) : 0),
                Math.abs(b.x - sx * dpr) + Math.abs(b.y - sy * dpr) + (b.w > 0 ? Math.abs(b.w - sw * dpr) + Math.abs(b.h - sh * dpr) : 0),
                Math.abs(b.x - sx * mScale) + Math.abs(b.y - sy * mScale) + (b.w > 0 ? Math.abs(b.w - sw * mScale) + Math.abs(b.h - sh * mScale) : 0),
                (Math.abs(b.x - sx) + Math.abs(b.y - sy)) * 2 + 24,
                (Math.abs(b.x - sx * dpr) + Math.abs(b.y - sy * dpr)) * 2 + 24
            ]
            const score = Math.min(...diffs)
            if (score < bestScore) {
                bestScore = score
                best = m
            }
        }
        if (best && bestScore <= 96) return best
    }

    // 3. Spatial order match when monitor count equals Qt screen count
    if (scr && screens.length === monitors.length) {
        const sortedScreens = screens.slice().sort((a, b) =>
            (Number(a.virtualX) || 0) - (Number(b.virtualX) || 0)
            || (Number(a.virtualY) || 0) - (Number(b.virtualY) || 0)
            || String(a.name).localeCompare(String(b.name)))
        const sortedMons = monitors.slice().sort((a, b) => {
            const ba = monitorBounds(a) ?? { x: 0, y: 0 }
            const bb = monitorBounds(b) ?? { x: 0, y: 0 }
            return ba.x - bb.x || ba.y - bb.y || String(a.id ?? "").localeCompare(String(b.id ?? ""))
        })
        const idx = sortedScreens.indexOf(scr)
        if (idx >= 0 && idx < sortedMons.length) return sortedMons[idx]
    }

    // 4. Primary monitor fallback when this screen sits at origin (0, 0)
    if (scr && (Number(scr.virtualX) || 0) === 0 && (Number(scr.virtualY) || 0) === 0) {
        const primary = monitors.find(m => {
            const b = monitorBounds(m)
            return !!(m.isPrimary ?? m.is_primary) || (b && b.x === 0 && b.y === 0)
        })
        if (primary) return primary
    }
    return null
}

// Monitor children establish order. A newer workspace snapshot supplies focus and window counts.
function workspaceList(all, mons, matchedMon) {
    const wsById = {}
    for (const w of all) {
        if (w && w.id !== undefined && w.id !== null) wsById[String(w.id)] = w
    }
    let filtered = []
    if (matchedMon) {
        const monId = String(matchedMon.id ?? "")
        const monHandle = matchedMon.handle !== undefined && matchedMon.handle !== null ? String(matchedMon.handle) : ""
        const monName = String(matchedMon.deviceName ?? matchedMon.device_name ?? matchedMon.name ?? "").toLowerCase()
        const kids = Array.isArray(matchedMon.children)
            ? matchedMon.children.filter(c => c && (c.type === "workspace" || c.name !== undefined))
            : []
        if (kids.length > 0) {
            filtered = kids.map(c => {
                const fresh = (c.id !== undefined && wsById[String(c.id)]) || null
                return fresh ? Object.assign({}, c, fresh) : c
            })
        } else {
            filtered = all.filter(w => {
                const pid = String(w.parentId ?? w.parent_id ?? w.monitorId ?? w.monitor_id ?? "")
                const wh = w.monitorHandle !== undefined && w.monitorHandle !== null ? String(w.monitorHandle) : ""
                const wmName = String(w.monitorName ?? w.monitor_name ?? "").toLowerCase()
                if (monId && pid && pid === monId) return true
                if (monHandle && wh && wh === monHandle) return true
                if (monName && wmName && (wmName === monName || wmName.endsWith(monName))) return true
                return false
            })
        }
    }
    if (!filtered.length) {
        if (all.length) {
            filtered = all
        } else if (mons.length) {
            for (const m of mons) {
                for (const c of (m.children ?? [])) {
                    if (c && (c.type === "workspace" || c.name !== undefined)) filtered.push(c)
                }
            }
        }
    }
    return filtered.map(w => {
        const kids = Array.isArray(w.children) ? w.children : []
        const wCount = typeof w.windowCount === "number" ? w.windowCount
            : typeof w.window_count === "number" ? w.window_count
            : kids.length
        return {
            name: String(w.name ?? ""),
            displayName: String(w.displayName ?? w.display_name ?? w.name ?? ""),
            focused: !!(w.hasFocus ?? w.has_focus ?? w.focused),
            displayed: !!(w.isDisplayed ?? w.is_displayed ?? w.displayed),
            windowCount: wCount,
            status: wCount > 0 ? "populated" : "empty",
            icons: []
        }
    })
}
