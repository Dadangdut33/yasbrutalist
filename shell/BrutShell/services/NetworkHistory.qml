pragma ComponentBehavior: Bound
import QtQuick
import ".."
import QtQml.Models
import Yasb
import Yasb.Common
import "../NetworkLog.js" as Log

QtObject {
    id: log
    required property var policy
    required property bool ready
    property bool started: false
    property bool inspecting: false
    readonly property ShellData folder: ShellData { scope: "BrutShell" }
    readonly property string path: folder.file("network-history.json")
    readonly property string location: String(FileStore.resolve(path) || path).replace(/^file:\/\/\//, "").replace(/\//g, "\\")
    property var rows: []
    property var current: null
    property var previous: null
    property int diskBytes: 0
    property bool dirty: false
    property bool unreadable: false
    property string problem: ""
    property real now: Date.now()
    readonly property bool recording: started && ready && policy.enabled && !unreadable
    readonly property var monitor: source.object
    readonly property Instantiator source: Instantiator {
        model: log.started && (log.recording || log.inspecting) ? 1 : 0
        delegate: NetworkTrafficMonitor {
            interfaceName: "auto"
            updateInterval: 5000
            onDataChanged: if (log.recording) log.capture(data, Date.now())
        }
    }
    function start() {
        if (started) return
        try {
            const raw = FileStore.read(path)
            if (raw || FileStore.exists(path)) {
                diskBytes = raw.length
                rows = Log.decode(raw)
                if (rows.length && rows[rows.length-1][0] === Log.hour(Date.now())) {
                    current = rows[rows.length-1]
                    rows = rows.slice(0,-1)
                }
            }
        } catch (_) {
            unreadable = true
            problem = "Could not read the network log. Recording paused to protect the file."
        }
        started = true
        flush()
    }
    function capture(data, stamp) {
        const next = Log.snapshot(data,stamp)
        const result = Log.sample(previous,next,current)
        previous = next
        if (!result) return
        now = stamp
        const rollover = !current || current[0] !== result[0]
        if (rollover) {
            if (current) rows = rows.concat([current])
            if (rows.length && rows[rows.length-1][0] >= result[0])
                rows = rows.filter(row => row[0] < result[0])
        }
        current = result
        dirty = true
        if (rollover) flush()
    }
    function samples() { return current ? rows.concat([current]) : rows }
    function flush() {
        if (!started || unreadable) return
        now = Date.now()
        const all = samples()
        if (!all.length && !dirty) return
        const file = Log.encode(all,now,policy.days,policy.kib)
        const overCap = policy.kib > 0 && diskBytes > policy.kib*1024
        if (dirty || file.rows.length !== all.length || overCap) {
            if (!FileStore.write(path,file.raw)) {
                problem = "Network history could not be saved."
                dirty = true
                return
            }
            diskBytes = file.raw.length
            dirty = false
            problem = ""
        }
        if (file.rows.length !== all.length) {
            if (current && file.rows[file.rows.length-1]?.[0] !== current[0]) current = null
            rows = current ? file.rows.slice(0,-1) : file.rows
        }
    }
    function clear() {
        if (!FileStore.write(path,Log.encode([],Date.now(),policy.days,policy.kib).raw)) {
            problem = "Could not clear saved network history."
            return
        }
        rows = []; current = null; previous = null; unreadable = false; dirty = false
        diskBytes = FileStore.read(path).length
        problem = ""
    }
    onPolicyChanged: if (started) flush()
    onRecordingChanged: previous = null
    readonly property Timer saveTimer: Timer {
        interval: 300000; running: log.started && !log.unreadable; repeat: true
        onTriggered: log.flush()
    }
}
