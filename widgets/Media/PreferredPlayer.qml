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
    readonly property string mediaRule: LyricsStore.runtimeMediaRule ?? config.mediaRule
    readonly property string lyricsRule: LyricsStore.runtimeLyricsRule ?? config.lyricsRule
    readonly property string preferred: (forLyrics && lyricsApp ? lyricsApp : mediaApp).trim().toLowerCase()
    // When Lyrics follows Media player (lyricsApp is empty), inherit mediaRule; otherwise use lyricsRule.
    readonly property string activeRule: (forLyrics && lyricsApp) ? lyricsRule : mediaRule
    readonly property bool enforced: activeRule === "enforce" && !!preferred
    readonly property bool matches: !!preferred && Model.matchesMediaApp(
        preferred, sourcePlayer.appName, sourcePlayer.appId, sourcePlayer.process)
    readonly property bool blocked: enforced && !matches
    readonly property bool allowPlayback: !blocked
    property int remaining: 0
    property bool manual: false
    property bool ready: false
    readonly property bool selecting: remaining > 0

    function _remember() {
        if (sourcePlayer?.available) LyricsStore.rememberSession(sourcePlayer)
    }
    function selectPreferred() {
        if (!ready) return
        _remember()
        scan.stop()
        remaining = (!manual || enforced) && preferred && sourcePlayer.available && !matches && sourcePlayer.sessionCount > 1
            ? sourcePlayer.sessionCount : 0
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
            session._remember()
            if (!session.remaining || session.matches) { session.remaining = 0; return }
            session.remaining--
            session.sourcePlayer.switchSession(1)
            if (session.remaining) restart()
        }
    }
    onPreferredChanged: { manual = false; selectPreferred() }
    onActiveRuleChanged: { manual = false; selectPreferred() }
    onMatchesChanged: {
        _remember()
        if (matches) { remaining = 0; scan.stop() }
        else if (enforced && !selecting) selectPreferred()
    }
    // Native NowPlaying shares a single playerChanged signal across fields.
    // Only restart selection for an actual change to session availability.
    readonly property int sessions: sourcePlayer.available ? sourcePlayer.sessionCount : 0
    onSessionsChanged: { manual = false; selectPreferred() }
    readonly property string activeAppSig: sourcePlayer.available
        ? (String(sourcePlayer.appName || "") + "|" + String(sourcePlayer.process || "") + "|" + (sourcePlayer.playing ? "1" : "0")) : ""
    onActiveAppSigChanged: _remember()
    Component.onCompleted: { ready = true; selectPreferred() }
}
