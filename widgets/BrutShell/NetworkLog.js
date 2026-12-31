// One numeric row per local hour: start, received bytes, sent bytes, peak receive/s, peak send/s.
// No adapter names, addresses or connection details go to disk.
function hour(time) {
    const dt = new Date(time)
    return time - ((dt.getMinutes()*60 + dt.getSeconds())*1000 + dt.getMilliseconds())
}

function snapshot(data, now) {
    if (!data || data.connected === false || !Number.isFinite(data.sessionDownloaded)
            || !Number.isFinite(data.sessionUploaded)) return null
    return {at:now, adapter:data.adapterName || "", down:data.sessionDownloaded, up:data.sessionUploaded,
        seconds:data.sessionSeconds, downRate:Math.round(Math.max(0, Number(data.downloadRate) || 0)),
        upRate:Math.round(Math.max(0, Number(data.uploadRate) || 0))}
}

function sample(previous, next, active) {
    if (!previous || !next || previous.adapter !== next.adapter || next.at <= previous.at
            || next.at - previous.at > 90000 || next.seconds < previous.seconds
            || next.down < previous.down || next.up < previous.up) return null
    const stamp = hour(next.at)
    const row = active?.[0] === stamp ? active : [stamp,0,0,0,0]
    return [stamp, row[1] + Math.round(next.down-previous.down), row[2] + Math.round(next.up-previous.up),
            Math.max(row[3],next.downRate), Math.max(row[4],next.upRate)]
}

function decode(raw) {
    const file = JSON.parse(raw)
    if (file.version !== 1 || !Array.isArray(file.rows) || file.rows.some((r,i) =>
        !Array.isArray(r) || r.length !== 5 || !r.every(v => Number.isSafeInteger(v) && v >= 0)
        || (i && r[0] <= file.rows[i-1][0]))) throw Error("Invalid network history")
    return file.rows
}

// Only digits and punctuation are serialized, so length is the UTF-8 byte count.
// Passing days === 0 disables age expiry; kib === 0 disables the file size cap.
function encode(rows, now, days, kib) {
    const start = days > 0 ? hour(now) - (days * 24 - 1) * 3600000 : -Infinity
    const maxBytes = kib > 0 ? kib * 1024 : Infinity
    let size = '{"version":1,"rows":[]}'.length
    const keep = []
    for (let i = rows.length-1; i >= 0; i--) {
        const row = rows[i]
        if (row[0] < start) break
        if (row[0] > now) continue
        size += JSON.stringify(row).length + (keep.length ? 1 : 0)
        if (size > maxBytes) break
        keep.push(row)
    }
    keep.reverse()
    return {rows:keep, raw:JSON.stringify({version:1, rows:keep})}
}

function period(rows, now, days) {
    const today = new Date(now)
    today.setHours(0,0,0,0)
    const start = new Date(today)
    start.setDate(start.getDate()-days+1)
    const byHour = days === 1
    const byMonth = days > 31
    const buckets = []
    const indices = new Map()
    if (byMonth) start.setDate(1)
    const end = new Date(today)
    end.setDate(end.getDate()+1)
    for (const d = new Date(start); d < end;) {
        indices.set(+d, buckets.length)
        buckets.push({stamp:+d,down:0,up:0,samples:0,peakDown:0,peakUp:0})
        if (byHour) d.setTime(+d+3600000)
        else if (byMonth) d.setMonth(d.getMonth()+1)
        else d.setDate(d.getDate()+1)
    }
    let down=0, up=0, peakDown=0, peakUp=0, max=1
    for (const row of rows) {
        if (row[0] < +start || row[0] > now) continue
        const dt = new Date(row[0])
        if (!byHour) dt.setHours(0,0,0,0)
        if (byMonth) dt.setDate(1)
        const b = buckets[indices.get(+dt)]
        if (!b) continue
        b.samples++
        b.down += row[1]; b.up += row[2]
        b.peakDown = Math.max(b.peakDown,row[3]); b.peakUp = Math.max(b.peakUp,row[4])
        down += row[1]; up += row[2]
        peakDown = Math.max(peakDown,row[3]); peakUp = Math.max(peakUp,row[4])
        max = Math.max(max,b.down+b.up)
    }
    return {buckets,down,up,peakDown,peakUp,max,byHour,byMonth}
}

function nativeRows(points) {
    return Array.from(points ?? []).filter(p => Number.isFinite(p.stamp)).map(p =>
        [p.stamp, Math.max(0,p.downloaded || 0), Math.max(0,p.uploaded || 0),0,0])
}

function size(bytes) {
    let n = Math.max(0,bytes || 0), unit = 0
    while (n >= 1024 && unit < 4) { n /= 1024; unit++ }
    return (unit === 0 ? String(n) : n.toFixed(n < 10 ? 2 : 1)) + " " + ["B","KiB","MiB","GiB","TiB"][unit]
}
