pragma ComponentBehavior: Bound
import QtQuick
import ".."
import Yasb
import Yasb.Common
import "../Activity.js" as Activity

QtObject {
    id: log
    required property var policy
    required property bool ready
    readonly property ShellData folder: ShellData { scope: "BrutShell" }
    readonly property string path: folder.file("screen-time.json")
    readonly property string location: String(FileStore.resolve(path) || path).replace(/^file:\/\/\//,"").replace(/\//g,"\\")
    readonly property ScreenTimeIcons icons: ScreenTimeIcons {}
    property var hours: []
    property var apps: ({})
    property var timers: ({})
    property bool timerInfoDismissed: false
    property var notifiedLimits: ({})
    property real now: Date.now()
    property real previous: 0
    property real session: 0
    property int diskBytes: 0
    property bool started: false
    property bool unreadable: false
    property bool dirty: false
    property string problem: ""
    property string activity: "Waiting"
    property string activeAppId: ""
    property string activeAppName: ""
    signal appLimitReached(string appId, string appName, int limitMinutes)

    readonly property bool recording: started && ready && policy.enabled && !unreadable
    readonly property string status: !recording ? "Paused" : activity
    readonly property var days: Activity.days(hours, now)
    readonly property real todayStamp: days[29].stamp
    readonly property real today: days[29].ms
    readonly property real dailyLimit: policy.dailyLimit * 3600000
    readonly property var todayApps: Activity.appsForDay(apps, todayStamp, timers)
    readonly property var topApp: todayApps.length ? todayApps[0] : null

    function appsForDay(dayStamp) {
        return Activity.appsForDay(apps, dayStamp, timers)
    }

    function setAppTimer(appId, minutes) {
        const id = String(appId || "").trim().toLowerCase()
        if (!id) return
        const next = Object.assign({}, timers || {})
        const mins = Math.round(Number(minutes) || 0)
        if (mins >= 1 && mins <= 1440) next[id] = mins
        else delete next[id]
        timers = next
        // Clear today's notified flag so changing a limit re-arms the reminder
        const dayKey = String(Activity.startDay(Date.now(), 0))
        const notifyKey = dayKey + ":" + id
        if (notifiedLimits[notifyKey]) {
            const nextNotif = Object.assign({}, notifiedLimits)
            delete nextNotif[notifyKey]
            notifiedLimits = nextNotif
        }
        dirty = true
        flush()
        // If today's recorded usage already meets/exceeds the new limit, remind right away!
        if (mins >= 1) {
            const entry = apps?.[dayKey]?.[id]
            if (entry && (entry.ms ?? 0) >= mins * 60000) {
                const nextNotif = Object.assign({}, notifiedLimits)
                nextNotif[notifyKey] = true
                notifiedLimits = nextNotif
                appLimitReached(id, String(entry.name || id), mins)
            }
        }
    }

    function setTimerInfoDismissed(dismissed) {
        const next = !!dismissed
        if (timerInfoDismissed === next) return
        timerInfoDismissed = next
        dirty = true
        flush()
    }

    function start() {
        if (started) return
        try {
            const raw = FileStore.read(path)
            if (raw || FileStore.exists(path)) {
                diskBytes = raw.length
                const parsed = Activity.decodeFull(raw)
                hours = parsed.hours
                apps = parsed.apps
                timers = parsed.timers
                timerInfoDismissed = !!parsed.timerInfoDismissed
            }
        } catch (_) {
            unreadable = true
            problem = "Screen time file unreadable. Clear it to resume tracking."
        }
        started = true
        flush()
    }

    function capture(idle, stamp, appId, appName, appPath) {
        if (!recording) return
        now = stamp
        activity = idle === -2 ? "Unavailable" : idle < 0 ? "Locked" : idle >= policy.idle * 60000 ? "Idle" : "Active"
        const active = activity === "Active"
        const ms = Activity.elapsed(previous, stamp, active)
        previous = active ? stamp : 0
        session = ms ? session + ms : 0
        if (active && policy.trackApps && appId) {
            activeAppId = String(appId).toLowerCase()
            activeAppName = String(appName || appId)
        } else if (!active) {
            activeAppId = ""
            activeAppName = ""
        }
        if (!ms) return
        const oldCount = hours.length
        hours = Activity.add(hours, stamp, ms)
        if (policy.trackApps && appId) {
            const id = String(appId).trim().toLowerCase()
            const dayKey = String(Activity.startDay(stamp, 0))
            const prevMs = apps?.[dayKey]?.[id]?.ms ?? 0
            apps = Activity.addApp(apps, stamp, id, appName || id, appPath || "", ms)
            const curMs = apps?.[dayKey]?.[id]?.ms ?? 0
            const limitMin = Number(timers?.[id] || 0)
            const notifyKey = dayKey + ":" + id
            if (limitMin > 0 && curMs >= limitMin * 60000 && !notifiedLimits[notifyKey]) {
                const nextNotif = Object.assign({}, notifiedLimits)
                nextNotif[notifyKey] = true
                notifiedLimits = nextNotif
                appLimitReached(id, String(appName || id), limitMin)
            }
        }
        dirty = true
        if (hours.length !== oldCount) flush()
    }

    function flush() {
        if (!started || unreadable) return
        now = Date.now()
        const keep = Activity.trim(hours, now, policy.days)
        if (keep.length !== hours.length) { hours = keep; dirty = true }
        const keepApps = Activity.trimApps(apps, now, policy.days)
        if (Object.keys(keepApps).length !== Object.keys(apps || {}).length) { apps = keepApps; dirty = true }
        if (!dirty) return
        const raw = JSON.stringify({ version: 2, hours: hours, apps: apps, timers: timers, timerInfoDismissed: timerInfoDismissed })
        if (!FileStore.write(path, raw)) {
            problem = "Could not save screen time."
            return
        }
        diskBytes = raw.length
        dirty = false
        problem = ""
    }

    function clear() {
        const raw = JSON.stringify({ version: 2, hours: [], apps: {}, timers: timers, timerInfoDismissed: timerInfoDismissed })
        if (!FileStore.write(path, raw)) {
            problem = "Could not clear screen time."
            return
        }
        icons.clear()
        hours = []; apps = ({}); notifiedLimits = ({}); previous = 0; session = 0
        activeAppId = ""; activeAppName = ""
        diskBytes = raw.length; dirty = false; problem = ""; unreadable = false
    }

    onPolicyChanged: if (started) flush()
    onRecordingChanged: {
        previous = 0; session = 0; activity = "Waiting"; activeAppId = ""; activeAppName = ""
        if (!recording) flush()
    }
    readonly property Timer checkpoint: Timer {
        running: log.started
        interval: 300000; repeat: true
        onTriggered: log.flush()
    }
}
