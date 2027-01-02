pragma ComponentBehavior: Bound
import QtQuick
import Yasb

// Scan on a dedicated player so detecting apps cannot change the chosen session.
Item {
    id: probe
    property int scanRemaining: 0
    readonly property bool scanningApps: scanRemaining > 0
    visible: false

    NowPlaying {
        id: probePlayer
        positionInterval: 0
        onAvailableChanged: if (available) LyricsStore.rememberSession(probePlayer)
        onAppNameChanged: if (available) LyricsStore.rememberSession(probePlayer)
        onProcessChanged: if (available) LyricsStore.rememberSession(probePlayer)
        onPlayingChanged: if (available) LyricsStore.rememberSession(probePlayer)
    }
    AudioOutput { id: probeAudio }
    Timer {
        id: scanTimer
        interval: 120
        onTriggered: {
            if (probePlayer.available) LyricsStore.rememberSession(probePlayer)
            if (probe.scanRemaining <= 0) return
            probe.scanRemaining -= 1
            if (typeof probePlayer.switchSession === "function") probePlayer.switchSession(1)
            if (probe.scanRemaining > 0) restart()
        }
    }
    function scanActiveApps() {
        if (probePlayer.available) LyricsStore.rememberSession(probePlayer)
        if (typeof probeAudio.refreshApps === "function") probeAudio.refreshApps()
        const count = probePlayer.available ? Math.max(0, Number(probePlayer.sessionCount) || 0) : 0
        if (count > 1 && typeof probePlayer.switchSession === "function") {
            scanRemaining = Math.min(count, 10)
            scanTimer.restart()
        }
    }
    Component.onCompleted: {
        if (probePlayer.available) LyricsStore.rememberSession(probePlayer)
        if (typeof probeAudio.refreshApps === "function") probeAudio.refreshApps()
    }
    Component.onDestruction: scanTimer.stop()

    // Merge live Windows SMTC sessions (LyricsStore.seenApps + probePlayer) and active AudioOutput apps.
    readonly property var detectedApps: {
        const seen = []
        const byKey = Object.create(null)
        const pushApp = (name, proc, appId, playing) => {
            const cleanName = String(name || "").trim()
            const cleanProc = String(proc || "").trim()
            const label = cleanName || cleanProc.replace(/\.exe$/i, "") || String(appId || "").trim()
            if (!label) return
            const lower = label.toLowerCase()
            if (lower === "system sounds" || lower === "windows shell experience host") return
            const key = (cleanProc || label).toLowerCase().replace(/\.exe$/, "")
            if (byKey[key]) {
                if (playing) byKey[key].playing = true
                return
            }
            const entry = {
                key: key,
                value: label,
                label: label,
                process: cleanProc,
                appId: String(appId || "").trim(),
                playing: !!playing
            }
            byKey[key] = entry
            seen.push(entry)
        }
        if (probePlayer.available)
            pushApp(probePlayer.appName, probePlayer.process, probePlayer.appId, probePlayer.playing)
        const stored = LyricsStore.seenApps || []
        for (let i = 0; i < stored.length; ++i) {
            const s = stored[i]
            if (s) pushApp(s.label || s.id, s.process, s.appId, s.playing)
        }
        const aList = probeAudio.apps
        if (aList && typeof aList.length === "number") {
            for (let i = 0; i < aList.length; ++i) {
                const a = aList[i]
                if (a) pushApp(a.name, a.process, a.appId, false)
            }
        }
        return seen
    }
}
