pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "../../shell/BrutShell/Model.js" as Model

Meter {
    id: meter
    required property var bar
    required property var settings
    required property var spec
    property var gpuMeta: ({})
    readonly property bool needsProvider: !spec.device.startsWith("gpu")
    property bool subscribed: false
    function subscribe(want) {
        if (subscribed === want) return
        subscribed = want
        Shell.hardwareSensors.clients += want ? 1 : -1
    }
    Component.onCompleted: subscribe(needsProvider)
    onNeedsProviderChanged: subscribe(needsProvider)
    Component.onDestruction: subscribe(false)
    objectName: "sensor-" + spec.key
    readonly property real reading: {
        if (!spec.device.startsWith("gpu"))
            return Shell.hardwareSensors.readings[spec.key] ?? -1
        const gpu = meter.gpuMeta[spec.device.slice(3)]
        const v = spec.power ? gpu?.power : gpu?.temp
        return gpu?.available && v > 0 ? v : -1
    }
    property var history: []
    Timer {
        running: meter.visible
        interval: Math.max(1000, meter.settings.updateInterval)
        repeat: true
        triggeredOnStart: true
        onTriggered: meter.history = meter.valid ? meter.history.concat(meter.percent).slice(-60) : []
    }
    vertical: meter.bar.vertical
    name: spec.label
    glyph: spec.icon
    mode: spec.mode === "inherit" ? meter.settings.display : spec.mode
    iconFont: meter.bar.theme.bar.iconFont
    labelFont: meter.bar.theme.bar.font
    ink: spec.color ? Model.resolvedColor(Skin.current, spec.color, "text") : meter.settings.textColor
    percent: reading < 0 ? -1 : Math.min(100, reading * 100 / spec.scale)
    label: valid ? Math.round(reading) + spec.unit : "N/A"
    samples: history
}
