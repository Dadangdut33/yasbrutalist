// CPU is the share of total machine capacity between two snapshots.
function measure(rows, timestamp, cores, previous) {
    const elapsed = timestamp - previous.time
    const counters = {}
    for (const row of rows) {
        const key = row.pid + "/" + row.ticks
        const last = previous.counters?.[key]
        row.cpu = null
        if (!row.ticks || typeof row.cpuMs !== "number") continue
        counters[key] = row.cpuMs
        if (last !== undefined && elapsed > 0 && row.cpuMs >= last)
            row.cpu = Math.min(100, (row.cpuMs - last) * 100 / elapsed / Math.max(1, cores))
    }
    return {time:timestamp, counters}
}

function visibleRows(rows, query, grouped, column, descending) {
    const key = query.trim().toLowerCase()
    const matches = rows.filter(r => !key || r.name.toLowerCase().includes(key) || String(r.pid).includes(key))
    const groups = new Map()
    if (grouped) {
        for (const row of matches) {
            const id = row.name.toLowerCase()
            const group = groups.get(id)
            if (!group) {
                groups.set(id, Object.assign({count:1}, row))
                continue
            }
            group.count++
            group.pid = null
            group.threads += row.threads || 0
            group.ram += row.ram
            if (row.cpu != null) group.cpu = (group.cpu || 0) + row.cpu
            if (row.ticks > group.ticks) {
                group.ticks = row.ticks
                group.started = row.started
            }
        }
    }
    const result = grouped ? Array.from(groups.values()) : matches
    const direction = descending ? -1 : 1
    return result.sort((a,b) => {
        const x = a[column], y = b[column]
        if (x == null || y == null) return x == null ? (y == null ? a.name.localeCompare(b.name) : 1) : -1
        const cmp = typeof x === "string" ? x.localeCompare(y) : x - y
        return (cmp * direction) || a.name.localeCompare(b.name) || (a.pid - b.pid)
    })
}
