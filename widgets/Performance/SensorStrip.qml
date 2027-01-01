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
    visible: sensors.length > 0
    columns: bar.vertical ? 1 : Math.max(1, sensors.length)
    rowSpacing: 9
    columnSpacing: 12

    Repeater {
        model: strip.sensors
        delegate: SensorMeter {
            required property var modelData
            Layout.alignment: Qt.AlignCenter
            bar: strip.bar
            settings: strip.settings
            spec: modelData
        }
    }
}
