pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import Yasb.Bar

Item {
    id: wave
    required property BarBase bar
    readonly property QtObject settings: QtObject {
        property string style: "wave"
        property int length: 84
        property int sensitivity: 65
        property int smoothness: 32
        property bool autoGain: true
        property bool autoStretch: false
        property int barCount: 21
        property int framerate: 0
        property bool hideIdle: true
        property bool hideNoMedia: false
        property int idleAfter: 2000
        property color textColor: wave.bar.theme.colors.text
    }
    readonly property bool hasMedia: mediaState.available && mediaState.playing && !!(mediaState.title || mediaState.artist || mediaState.playing)
    readonly property bool popupOpen: !!(standalone.item?.popupOpen)
    readonly property bool shown: (!settings.hideIdle || graph.playing)
        && (!settings.hideNoMedia || hasMedia)
    readonly property int span: {
        if (!settings.autoStretch) return settings.length
        // Compute the fair share without using the slot's own allocated length.
        // Its allocation depends on this widget's implicit size.
        const vertical = bar.vertical
        const available = vertical ? bar.height - bar.topPadding - bar.bottomPadding
                                   : bar.width - bar.leftPadding - bar.rightPadding
        let room = available, own = -1
        const others = []
        for (const slot of bar.slots) {
            let used = 0, count = 0, here = false
            for (const loader of slot.content.children) {
                if (loader.item === wave) { here = true; ++count; continue }
                if (!loader.item || !loader.visible) continue
                used += vertical ? loader.height : loader.width
                ++count
            }
            used += Math.max(0, count - 1) * slot.spacing
            if (here) own = used
            else others.push(used)
        }
        if (own < 0) return settings.length
        others.sort((a,b) => b-a)
        let sections = others.length + 1
        for (const n of others) {
            if (n > room / sections) { room -= n; --sections }
        }
        return Math.max(16, Math.floor(room / sections - own))
    }
    implicitWidth: shown ? (bar.vertical ? 22 : span) : 0
    implicitHeight: shown ? (bar.vertical ? span : 22) : 0
    visible: shown
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Audio visualizer · Now playing"
    Accessible.onPressAction: togglePlayer()
    Keys.onReturnPressed: togglePlayer()
    Keys.onSpacePressed: togglePlayer()

    // Reuse the player's session and popup when it already lives on this bar.
    function togglePlayer() {
        for (const slot of bar.slots) {
            for (const loader of slot.content.children) {
                if (loader.modelData?.name === "Media" && loader.item?.togglePopup) {
                    loader.item.togglePopup(wave)
                    return
                }
            }
        }
        if (!standalone.item) standalone.setSource(Qt.resolvedUrl("../Media/Media.qml"), {bar: bar})
        standalone.item?.togglePopup(wave)
    }
    Loader { id: standalone; objectName: "standalone-player"; visible: false }
    NowPlaying {
        id: mediaState
        objectName: "visualizer-media"
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: wave.togglePlayer()
    }
    Spectrum {
        id: graph
        anchors.centerIn: parent
        width: wave.span
        height: Math.max(4, Math.min(24, (wave.bar.vertical ? wave.width : wave.height) - 4))
        rotation: wave.bar.vertical ? 90 : 0
        options: wave.settings
        ink: wave.settings.textColor
        listening: wave.bar.visible
    }
}
