pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "../../shell/BrutShell/Model.js" as Model

GridLayout {
    id: strip
    required property var bar
    required property var settings
    required property string widget
    property var gpuMeta: ({})
    readonly property var sensors: Model.sensorOptions(widget, settings).filter(s => s.enabled)
    readonly property bool needsProvider: sensors.some(s => !s.device.startsWith("gpu"))
    property bool subscribed: false
    function subscribe(want) {
        if (subscribed === want) return
        subscribed = want
        Shell.hardwareSensors.clients += want ? 1 : -1
    }
    Component.onCompleted: subscribe(needsProvider)
    onNeedsProviderChanged: subscribe(needsProvider)
    Component.onDestruction: subscribe(false)
    visible: sensors.length > 0
    columns: bar.vertical ? 1 : Math.max(1, sensors.length)
    rowSpacing: 9
    columnSpacing: 12

    Repeater {
        model: strip.sensors
        delegate: Meter {
            id: meter
            required property var modelData
            objectName: "sensor-" + modelData.key
            readonly property real reading: {
                if (!modelData.device.startsWith("gpu"))
                    return Shell.hardwareSensors.readings[modelData.key] ?? -1
                const gpu = strip.gpuMeta[modelData.device.slice(3)]
                const v = modelData.power ? gpu?.power : gpu?.temp
                return gpu?.available && v > 0 ? v : -1
            }
            property var history: []
            Timer {
                running: meter.visible
                interval: Math.max(1000, strip.settings.updateInterval)
                repeat: true
                triggeredOnStart: true
                onTriggered: meter.history = meter.valid ? meter.history.concat(meter.percent).slice(-60) : []
            }
            Layout.alignment: Qt.AlignCenter
            vertical: strip.bar.vertical
            name: modelData.label
            glyph: modelData.icon
            mode: modelData.mode === "inherit" ? strip.settings.display : modelData.mode
            iconFont: strip.bar.theme.bar.iconFont
            labelFont: strip.bar.theme.bar.font
            ink: modelData.color ? Model.resolvedColor(Skin.current, modelData.color, "text") : strip.settings.textColor
            percent: reading < 0 ? -1 : Math.min(100, reading * 100 / modelData.scale)
            label: valid ? Math.round(reading) + modelData.unit : "N/A"
            samples: history
        }
    }
}
