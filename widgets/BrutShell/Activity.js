// Durations and local hour boundaries are stored as milliseconds.
function duration(ms) {
    const mins = Math.floor(ms / 60000)
    if (!mins) return ms > 0 ? "<1m" : "0m"
    return mins < 60 ? mins + "m" : Math.floor(mins/60) + "h " + String(mins%60).padStart(2,"0") + "m"
}
function decode(raw) {
    const file = JSON.parse(raw)
    if (file.version !== 1 || !Array.isArray(file.hours) || file.hours.some((r,i) =>
            !Array.isArray(r) || r.length !== 2 || !r.every(Number.isSafeInteger)
            || r[0] < 0 || r[1] < 0 || r[1] > 3600000 || (i && r[0] <= file.hours[i-1][0])))
        throw Error("Invalid screen time file")
    return file.hours
}
function startDay(time, delta) {
    const day = new Date(time)
    day.setHours(0,0,0,0)
    day.setDate(day.getDate() + delta)
    return +day
}
function trim(hours, now, keepDays) {
    if (keepDays === 0) return hours.filter(row => row[0] <= now)
    const span = Number.isInteger(keepDays) && keepDays > 0 ? keepDays : 30
    const cutoff = startDay(now, -(span - 1))
    return hours.filter(row => row[0] >= cutoff && row[0] <= now)
}
// Never extrapolate through suspend, daemon restarts, time jumps or missing samples.
function elapsed(previous, stamp, active) {
    const gap = stamp - previous
    return active && previous > 0 && gap > 0 && gap <= 12000 ? gap : 0
}
function add(hours, stamp, ms) {
    const out = hours.slice()
    while (ms > 0) {
        const at = stamp-ms
        const dt = new Date(at)
        const start = at - ((dt.getMinutes()*60 + dt.getSeconds())*1000 + dt.getMilliseconds())
        const part = Math.min(ms, start+3600000-at)
        const last = out[out.length-1]
        if (last && start === last[0]) out[out.length-1] = [start,Math.min(3600000,last[1]+part)]
        else if (!last || start > last[0]) out.push([start,part])
        ms -= part
    }
    return out
}
function days(hours, now) {
    const buckets = Array.from({length:30}, (_,i) => ({stamp:startDay(now,i-29),ms:0}))
    let index = 0
    for (const [stamp,ms] of hours) {
        if (stamp < buckets[0].stamp || stamp > now) continue
        while (index < 29 && stamp >= buckets[index+1].stamp) ++index
        buckets[index].ms += ms
    }
    return buckets
}
