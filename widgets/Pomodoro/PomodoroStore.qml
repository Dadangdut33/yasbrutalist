pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Common

// Shared Pomodoro focus timer and stopwatch state synchronized across all bars and desktop widgets.
QtObject {
    id: store

    readonly property DataFolder dataFolder: DataFolder {}
    readonly property string path: dataFolder.file("pomodoro.json")

    // mode: "focus" | "short" | "long" | "stopwatch"
    property string mode: "focus"
    property bool running: false
    property int focusMinutes: 25
    property int shortBreakMinutes: 5
    property int longBreakMinutes: 15
    property bool notifyOnFinish: true
    property int remainingSeconds: 25 * 60
    property int elapsedSeconds: 0
    property int completedSessions: 0

    readonly property int totalSeconds: mode === "focus" ? focusMinutes * 60
        : mode === "short" ? shortBreakMinutes * 60
        : mode === "long" ? longBreakMinutes * 60 : 0

    readonly property real progress: {
        if (mode === "stopwatch") return (elapsedSeconds % 60) / 60
        if (totalSeconds <= 0) return 0
        return Math.max(0, Math.min(1, 1 - remainingSeconds / totalSeconds))
    }

    readonly property string modeLabel: mode === "focus" ? "Focus"
        : mode === "short" ? "Short break"
        : mode === "long" ? "Long break" : "Stopwatch"

    readonly property string displayTime: formatSeconds(mode === "stopwatch" ? elapsedSeconds : remainingSeconds)

    function formatSeconds(sec) {
        const s = Math.max(0, Math.floor(sec))
        const h = Math.floor(s / 3600)
        const m = Math.floor((s % 3600) / 60)
        const rem = s % 60
        const pad = n => n < 10 ? "0" + n : String(n)
        return h > 0 ? (h + ":" + pad(m) + ":" + pad(rem)) : (pad(m) + ":" + pad(rem))
    }

    function applyConfig(focusM, shortM, longM, notify) {
        const nf = Math.max(1, Math.min(120, Math.round(focusM || 25)))
        const ns = Math.max(1, Math.min(60, Math.round(shortM || 5)))
        const nl = Math.max(1, Math.min(90, Math.round(longM || 15)))
        const changed = nf !== focusMinutes || ns !== shortBreakMinutes || nl !== longBreakMinutes
        focusMinutes = nf
        shortBreakMinutes = ns
        longBreakMinutes = nl
        if (notify !== undefined) notifyOnFinish = !!notify
        if (changed && !running && mode !== "stopwatch")
            remainingSeconds = totalSeconds
    }

    function setMode(nextMode) {
        if (!["focus", "short", "long", "stopwatch"].includes(nextMode)) return
        running = false
        mode = nextMode
        if (mode === "stopwatch") elapsedSeconds = 0
        else remainingSeconds = totalSeconds
        save()
    }

    function toggle() {
        if (mode !== "stopwatch" && remainingSeconds <= 0)
            remainingSeconds = totalSeconds
        running = !running
    }

    function reset() {
        running = false
        if (mode === "stopwatch") elapsedSeconds = 0
        else remainingSeconds = totalSeconds
    }

    function adjustMinutes(delta) {
        if (mode === "stopwatch") return
        const next = Math.max(60, Math.min(180 * 60, remainingSeconds + delta * 60))
        remainingSeconds = next
    }

    function skip() {
        running = false
        if (mode === "focus") {
            completedSessions += 1
            mode = (completedSessions % 4 === 0) ? "long" : "short"
        } else {
            mode = "focus"
        }
        remainingSeconds = totalSeconds
        save()
    }

    function resetSessions() {
        completedSessions = 0
        save()
    }

    function save() {
        FileStore.write(path, JSON.stringify({
            version: 1,
            completedSessions: completedSessions,
            mode: mode
        }))
    }

    function load() {
        try {
            const raw = FileStore.read(path)
            if (!raw) return
            const parsed = JSON.parse(raw)
            if (typeof parsed.completedSessions === "number")
                completedSessions = Math.max(0, Math.floor(parsed.completedSessions))
        } catch (_) {}
    }

    readonly property Timer ticker: Timer {
        interval: 1000
        repeat: true
        running: store.running
        onTriggered: {
            if (store.mode === "stopwatch") {
                store.elapsedSeconds += 1
                return
            }
            if (store.remainingSeconds > 1) {
                store.remainingSeconds -= 1
                return
            }
            store.remainingSeconds = 0
            store.running = false
            const finishedMode = store.mode
            if (finishedMode === "focus") {
                store.completedSessions += 1
                store.mode = (store.completedSessions % 4 === 0) ? "long" : "short"
            } else {
                store.mode = "focus"
            }
            store.remainingSeconds = store.totalSeconds
            store.save()
            if (store.notifyOnFinish && typeof Notifier !== "undefined" && typeof Notifier.toast === "function") {
                const msg = finishedMode === "focus"
                    ? ("Focus session #" + store.completedSessions + " complete! Time for a " + store.modeLabel.toLowerCase() + ".")
                    : "Break finished! Ready for your next focus block."
                Notifier.toast("Pomodoro", msg)
            }
        }
    }

    Component.onCompleted: load()
}
