pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import Yasb.Common
import "Activity.js" as Activity

QtObject {
    id: log
    required property var policy
    required property bool ready
    readonly property DataFolder folder: DataFolder {}
    readonly property string path: folder.file("screen-time.json")
    readonly property string location: String(FileStore.resolve(path) || path).replace(/^file:\/\/\//,"").replace(/\//g,"\\")
    property var hours: []
    property real now: Date.now()
    property real previous: 0
    property real session: 0
    property int diskBytes: 0
    property bool started: false
    property bool unreadable: false
    property bool dirty: false
    property string problem: ""
    property string activity: "Waiting"
    readonly property bool recording: started && ready && policy.enabled && !unreadable
    readonly property string status: !recording ? "Paused" : activity
    readonly property var days: Activity.days(hours,now)
    readonly property real today: days[29].ms
    readonly property real goal: policy.goal * 3600000
    function start() {
        if (started) return
        try {
            const raw = FileStore.read(path)
            if (raw || FileStore.exists(path)) {
                diskBytes = raw.length
                hours = Activity.decode(raw)
            }
        } catch (_) {
            unreadable = true
            problem = "Screen time file unreadable. Clear it to resume tracking."
        }
        started = true
        flush()
    }
    function capture(idle, stamp) {
        if (!recording) return
        now = stamp
        activity = idle === -2 ? "Unavailable" : idle < 0 ? "Locked" : idle >= policy.idle*60000 ? "Idle" : "Active"
        const active = activity === "Active"
        const ms = Activity.elapsed(previous,stamp,active)
        previous = active ? stamp : 0
        session = ms ? session + ms : 0
        if (!ms) return
        const oldCount = hours.length
        hours = Activity.add(hours,stamp,ms)
        dirty = true
        if (hours.length !== oldCount) flush()
    }
    function flush() {
        if (!started || unreadable) return
        now = Date.now()
        const keep = Activity.trim(hours, now, policy.days)
        if (keep.length !== hours.length) { hours = keep; dirty = true }
        if (!dirty) return
        const raw = JSON.stringify({version:1,hours})
        if (!FileStore.write(path, raw)) {
            problem = "Could not save screen time."
            return
        }
        diskBytes = raw.length
        dirty = false
        problem = ""
    }
    function clear() {
        const raw = JSON.stringify({version:1,hours:[]})
        if (!FileStore.write(path, raw)) {
            problem = "Could not clear screen time."
            return
        }
        hours = []; previous = 0; session = 0; diskBytes = raw.length; dirty = false; problem = ""; unreadable = false
    }
    onPolicyChanged: if (started) flush()
    onRecordingChanged: {
        previous = 0; session = 0; activity = "Waiting"
        if (!recording) flush()
    }
    readonly property Timer checkpoint: Timer {
        running: log.started
        interval: 300000; repeat: true
        onTriggered: log.flush()
    }
}
