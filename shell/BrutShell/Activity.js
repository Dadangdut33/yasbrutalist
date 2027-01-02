// Durations and local hour/day boundaries are stored as milliseconds.
function duration(ms) {
    const mins = Math.floor(ms / 60000)
    if (!mins) return ms > 0 ? "<1m" : "0m"
    return mins < 60 ? mins + "m" : Math.floor(mins/60) + "h " + String(mins%60).padStart(2,"0") + "m"
}
function durationLong(ms) {
    const mins = Math.floor(ms / 60000)
    if (!mins) return ms > 0 ? "< 1 min" : "0 min"
    if (mins < 60) return mins + (mins === 1 ? " min" : " min")
    const h = Math.floor(mins / 60), m = mins % 60
    return m ? (h + " hr, " + m + " min") : (h + " hr")
}
function decode(raw) {
    const file = JSON.parse(raw)
    if ((file.version !== 1 && file.version !== 2) || !Array.isArray(file.hours) || file.hours.some((r,i) =>
            !Array.isArray(r) || r.length !== 2 || !r.every(Number.isSafeInteger)
            || r[0] < 0 || r[1] < 0 || r[1] > 3600000 || (i && r[0] <= file.hours[i-1][0])))
        throw Error("Invalid screen time file")
    return file.hours
}
function decodeFull(raw) {
    const hours = decode(raw)
    const file = JSON.parse(raw)
    const apps = {}
    if (file.apps && typeof file.apps === "object" && !Array.isArray(file.apps)) {
        for (const dayKey of Object.keys(file.apps)) {
            const stamp = Number(dayKey)
            if (!Number.isSafeInteger(stamp) || stamp < 0) continue
            const bucket = file.apps[dayKey]
            if (!bucket || typeof bucket !== "object" || Array.isArray(bucket)) continue
            const cleanDay = {}
            for (const aid of Object.keys(bucket)) {
                const e = bucket[aid]
                if (!e || typeof e !== "object" || !Number.isFinite(e.ms) || e.ms <= 0) continue
                cleanDay[aid] = {
                    name: String(e.name || aid).slice(0, 64),
                    ms: Math.min(86400000, Math.round(e.ms)),
                    path: String(e.path || "")
                }
            }
            if (Object.keys(cleanDay).length) apps[String(stamp)] = cleanDay
        }
    }
    const timers = {}
    if (file.timers && typeof file.timers === "object" && !Array.isArray(file.timers)) {
        for (const aid of Object.keys(file.timers)) {
            const mins = Number(file.timers[aid])
            if (Number.isInteger(mins) && mins >= 5 && mins <= 1440) timers[aid] = mins
        }
    }
    return { hours, apps, timers, timerInfoDismissed: !!file.timerInfoDismissed }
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
function trimApps(appsMap, now, keepDays) {
    const out = {}
    const cutoff = keepDays === 0 ? -Infinity : startDay(now, -(Math.max(1, Number.isInteger(keepDays) ? keepDays : 30) - 1))
    for (const key of Object.keys(appsMap || {})) {
        const stamp = Number(key)
        if (!Number.isSafeInteger(stamp) || stamp < cutoff || stamp > now) continue
        out[key] = appsMap[key]
    }
    return out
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
function addApp(appsMap, stamp, appId, appName, appPath, ms) {
    const id = String(appId || "").trim().toLowerCase()
    if (!id || ms <= 0) return appsMap
    const dayKey = String(startDay(stamp, 0))
    const next = Object.assign({}, appsMap || {})
    const day = Object.assign({}, next[dayKey] || {})
    const prev = day[id] || { name: appName || id, ms: 0, path: appPath || "" }
    day[id] = {
        name: String(appName || prev.name || id).slice(0, 64),
        ms: Math.min(86400000, prev.ms + Math.round(ms)),
        path: String(appPath || prev.path || "")
    }
    next[dayKey] = day
    return next
}
function appsForDay(appsMap, dayStamp, timers) {
    const bucket = appsMap?.[String(dayStamp)]
    if (!bucket) return []
    const list = []
    let total = 0
    for (const id of Object.keys(bucket)) {
        const e = bucket[id]
        if (!e || e.ms <= 0) continue
        total += e.ms
        const timerMin = Number(timers?.[id] || 0)
        list.push({
            id: id,
            name: e.name || id,
            path: e.path || "",
            ms: e.ms,
            timerMin: timerMin,
            overLimit: timerMin > 0 && e.ms >= timerMin * 60000
        })
    }
    list.sort((a, b) => b.ms - a.ms || a.name.localeCompare(b.name))
    for (const item of list) item.share = total > 0 ? item.ms / total : 0
    return list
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
