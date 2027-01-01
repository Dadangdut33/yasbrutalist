pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import "../../shell/BrutKit"

StatusChip {
    id: chip
    heading: "OBS Studio"
    readonly property QtObject settings: QtObject {
        property bool hideWhenIdle: true
        property bool showStreaming: true
        property bool showDuration: true
        property int port: 4455
    }
    ObsStudio {
        id: studio
        host: "localhost"; port: chip.settings.port
        password: Environment.value("OBS_PASSWORD") || ""
    }
    readonly property bool recording: studio.connected && !!studio.recording?.active
    readonly property bool streaming: studio.connected && !!studio.streaming?.active
    readonly property bool paused: recording && !!studio.recording.paused
    readonly property bool live: recording || (streaming && settings.showStreaming)
    function clock(ms) {
        const n = Math.floor((ms || 0) / 1000)
        return [Math.floor(n / 3600), Math.floor(n / 60) % 60, n % 60].slice(n >= 3600 ? 0 : 1).map(x => String(x).padStart(2,"0")).join(":")
    }
    shown: live || !settings.hideWhenIdle
    glyph: paused ? "\ue769" : "\ue7c8"
    accent: live ? paused ? kit.yellow : kit.coral : kit.face
    foreground: live ? kit.onFill : kit.text
    label: !live ? "OBS" : settings.showDuration ? clock((recording ? studio.recording : studio.streaming).duration).split(":").join(bar.vertical ? "\n" : ":") : recording ? "REC" : "LIVE"
    details: Column {
        spacing: 10
        Text { width: parent.width; wrapMode: Text.WordWrap; font: chip.kit.strongFont; color: chip.kit.text
            text: studio.connected ? "Scene · " + studio.scene : "Enable the WebSocket server in OBS on port " + chip.settings.port + ". Set OBS_PASSWORD in your environment if required." }
        Repeater {
            model: [["Recording", studio.recording], ["Streaming", studio.streaming]]
            delegate: Row {
                required property var modelData
                Text { width: 155; text: parent.modelData[0]; font: chip.kit.strongFont; color: chip.kit.text }
                Tag { look: chip.kit; fill: parent.modelData[1]?.active ? chip.kit.coral : chip.kit.face
                    label: parent.modelData[1]?.active ? (parent.modelData[1].paused ? "Paused " : "") + chip.clock(parent.modelData[1].duration) : "Idle" }
            }
        }
    }
}
