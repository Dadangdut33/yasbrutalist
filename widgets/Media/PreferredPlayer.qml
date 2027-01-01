pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import "../../shell/BrutShell"
import "../../shell/BrutShell/Model.js" as Model

QtObject {
    id: session
    objectName: "player-selection"
    required property var sourcePlayer
    property bool forLyrics: false
    readonly property var config: Model.lyricsSettings(Shell.state)
    readonly property string mediaApp: LyricsStore.runtimeMedia ?? config.mediaApp
    readonly property string lyricsApp: LyricsStore.runtimeLyrics ?? config.lyricsApp
    readonly property string preferred: (forLyrics && lyricsApp ? lyricsApp : mediaApp).trim().toLowerCase()
    readonly property bool matches: !!preferred && [sourcePlayer.appName, sourcePlayer.appId, sourcePlayer.process].some(s =>
        String(s || "").toLowerCase().replace(/\.exe$/, "") === preferred.replace(/\.exe$/, ""))
    property int remaining: 0
    property bool manual: false
    property bool ready: false
    readonly property bool selecting: remaining > 0
    function selectPreferred() {
        if (!ready) return
        scan.stop()
        remaining = !manual && preferred && sourcePlayer.available && !matches && sourcePlayer.sessionCount > 1 ? sourcePlayer.sessionCount : 0
        if (remaining) scan.restart()
    }
    function choose(delta) {
        manual = true
        scan.stop()
        remaining = 0
        sourcePlayer.switchSession(delta)
    }
    // NowPlaying exposes relative switching only. One complete lap returns
    // to the original session if the requested application isn't running.
    readonly property Timer scan: Timer {
        interval: 140
        onTriggered: {
            if (!session.remaining || session.matches) { session.remaining = 0; return }
            session.remaining--
            session.sourcePlayer.switchSession(1)
            if (session.remaining) restart()
        }
    }
    onPreferredChanged: { manual = false; selectPreferred() }
    onMatchesChanged: if (matches) { remaining = 0; scan.stop() }
    // Native NowPlaying shares a single playerChanged signal across fields.
    // Only restart selection for an actual change to session availability.
    readonly property int sessions: sourcePlayer.available ? sourcePlayer.sessionCount : 0
    onSessionsChanged: { manual = false; selectPreferred() }
    Component.onCompleted: { ready = true; selectPreferred() }
}
