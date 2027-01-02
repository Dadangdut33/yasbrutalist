.pragma library

// Shared 2D canvas renderer used by both the live Visualizer widget and its Bar Widgets preview.
function paint(ctx, w, h, data, mode, count, ink) {
    ctx.clearRect(0, 0, w, h)
    if (!data || !data.length || w < 1 || h < 1) return
    const mid = h / 2
    const n = Math.min(count, Math.max(4, Math.floor(w / 2)))
    const step = w / n
    const thick = Math.max(1, Math.floor(step * 0.72))
    ctx.strokeStyle = ink
    ctx.fillStyle = ink
    ctx.lineWidth = Math.max(1.5, Math.min(4, h / 12))
    ctx.lineJoin = "round"
    ctx.lineCap = "round"
    ctx.beginPath()
    if (mode === "wave") ctx.moveTo(0, mid)
    if (mode === "ribbon") ctx.moveTo(0, h)
    for (let i = 0; i < n; ++i) {
        // A provider can return fewer FFT bins than requested. Preserve
        // short peaks when combining bins, and lift quiet treble bands.
        const lo = Math.floor(i * data.length / n)
        const hi = Math.max(lo + 1, Math.floor((i + 1) * data.length / n))
        let peak = 0
        for (let j = lo; j < hi; ++j) peak = Math.max(peak, data[j] || 0)
        const v = Math.sqrt(Math.min(1, peak))
        const x = (i + 0.5) * step
        const left = Math.round(x - thick / 2)
        const a = Math.max(1, v * (mid - 1))
        const b = Math.max(2, v * (h - 2))
        if (mode === "bars") ctx.fillRect(left, mid - a, thick, a * 2)
        else if (mode === "spectrum") ctx.fillRect(left, h - b, thick, b)
        else if (mode === "mirror") {
            ctx.fillRect(left, 0, thick, a)
            ctx.fillRect(left, h - a, thick, a)
        } else if (mode === "dots" || mode === "steps") {
            const unit = Math.max(2, Math.min(thick, h / 7))
            for (let y = 0; y < b; y += unit + 2) {
                if (mode === "steps") ctx.fillRect(left, h - unit - y, thick, unit)
                else {
                    ctx.moveTo(x + unit / 2, h - unit / 2 - y)
                    ctx.arc(x, h - unit / 2 - y, unit / 2, 0, Math.PI * 2)
                }
            }
        } else if (mode === "orbit") {
            const angle = i * 2 * Math.PI / n
            const dx = Math.cos(angle) * (w / 2 - 2), dy = Math.sin(angle) * (mid - 2)
            ctx.moveTo(w / 2 + dx * 0.35, mid + dy * 0.35)
            ctx.lineTo(w / 2 + dx * (0.4 + v * 0.6), mid + dy * (0.4 + v * 0.6))
        } else if (mode === "ribbon") ctx.lineTo(x, h - b)
        else ctx.lineTo(x, mid + (i % 2 ? a : -a))
    }
    if (mode === "wave") ctx.lineTo(w, mid)
    if (mode === "ribbon") { ctx.lineTo(w, h); ctx.closePath() }
    if (mode === "ribbon" || mode === "dots") ctx.fill()
    else if (mode === "wave" || mode === "orbit") ctx.stroke()
}
