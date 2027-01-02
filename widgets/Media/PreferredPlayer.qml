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
    readonly property var config: Shell.playbackSources
    readonly property string mediaApp: config.mediaApp
    readonly property string lyricsApp: config.lyricsApp
    readonly property string mediaRule: config.mediaRule
    readonly property string lyricsRule: config.lyricsRule
    readonly property string type: forLyrics && lyricsApp ? "lyrics" : "media"
    readonly property string activeRule: config[type + "Rule"]
    readonly property var order: Model.playbackOrder(config, type)
    readonly property string preferred: (order[0] ?? "").toLowerCase()
    readonly property bool enforced: activeRule === "enforce" && !!preferred
    readonly property int rank: order.findIndex(app => Model.matchesMediaApp(
        app, sourcePlayer.appName, sourcePlayer.appId, sourcePlayer.process))
    readonly property bool matches: rank >= 0
    readonly property bool blocked: enforced && !matches
    readonly property bool allowPlayback: !blocked
    readonly property int sessions: sourcePlayer.available ? sourcePlayer.sessionCount : 0
    readonly property string preferenceKey: JSON.stringify([activeRule, order])
    readonly property string identity: sourcePlayer.available
        ? JSON.stringify([sourcePlayer.appName, sourcePlayer.appId, sourcePlayer.process]) : ""
    property bool manual: false
    property bool ready: false
    property bool selecting: false
    property int step: 0
    property int bestStep: 0
    property int bestRank: -1
    property bool returning: false

    function remember() {
        if (sourcePlayer?.available) LyricsStore.rememberSession(sourcePlayer)
    }
    function selectPreferred() {
        if (!ready) return
        remember()
        scan.stop()
        step = 0
        bestStep = 0
        bestRank = -1
        returning = false
        selecting = (!manual || enforced) && !!preferred && sessions > 1 && rank !== 0
        if (selecting) scan.start()
    }
    function choose(delta) {
        manual = true
        scan.stop()
        selecting = false
        sourcePlayer.switchSession(delta)
        if (enforced) selectPreferred()
    }

    // NowPlaying exposes relative switching only. Check each session once,
    // then return to the highest-ranked match or the original Windows session.
    readonly property Timer scan: Timer {
        interval: 140
        onTriggered: {
            session.remember()
            if (session.returning || session.rank === 0 || session.sessions <= 1) {
                session.selecting = false
                return
            }
            if (session.rank >= 0 && (session.bestRank < 0 || session.rank < session.bestRank)) {
                session.bestRank = session.rank
                session.bestStep = session.step
            }
            if (session.step < session.sessions - 1) {
                session.step++
                session.sourcePlayer.switchSession(1)
            } else {
                session.returning = true
                // Complete the lap if there is no match, otherwise revisit the best index.
                const delta = session.bestStep ? session.bestStep - session.step : 1
                if (!delta) { session.selecting = false; return }
                session.sourcePlayer.switchSession(delta)
            }
            restart()
        }
    }
    onPreferenceKeyChanged: { manual = false; selectPreferred() }
    onSessionsChanged: { manual = false; selectPreferred() }
    onIdentityChanged: {
        remember()
        if (!selecting && (!manual || enforced)) selectPreferred()
    }
    readonly property bool playing: sourcePlayer.playing
    onPlayingChanged: remember()
    Component.onCompleted: { ready = true; selectPreferred() }
}
