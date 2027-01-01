pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import ".."
import "../services"
import "../../BrutKit"
import "../Model.js" as Model

Column {
    id: page
    objectName: "system-monitor-page"
    required property var win
    required property Look kit
    spacing: 16
    readonly property string provider: Model.hardwareProvider(win.draft)
    readonly property bool shared: provider === Shell.hardwareSensors.provider
    readonly property var monitor: shared ? Shell.hardwareSensors : testReader
    readonly property bool disabled: provider === "off"
    readonly property string status: disabled ? "Off" : monitor.activeProvider ||
        (monitor.checked ? "No readings" : "Checking…")
    readonly property var targetBar: win.draft.bars.find(b => Model.placed(b).includes("Performance"))
    property bool subscribed: false

    function subscribe(want) {
        if (subscribed === want) return
        subscribed = want
        Shell.hardwareSensors.clients += want ? 1 : -1
    }
    Component.onCompleted: subscribe(shared)
    onSharedChanged: subscribe(shared)
    Component.onDestruction: subscribe(false)

    // Preview an unsaved provider choice without changing running meters.
    HardwareSensors {
        id: testReader
        provider: page.provider
        clients: page.shared ? 0 : 1
    }

    component Panel: Rectangle {
        default property alias contents: body.data
        width: page.width
        implicitHeight: body.implicitHeight + 32
        color: page.kit.face
        border.width: 2; border.color: page.kit.ink; radius: 12
        Column { id: body; x: 18; y: 16; width: parent.width - 36; spacing: 12 }
    }
    component Note: Text {
        width: parent.width
        wrapMode: Text.WordWrap
        font: page.kit.strongFont
        color: page.kit.secondary
    }
    Panel {
        Row {
            spacing: 12
            Text { text: "Hardware sensors"; color: page.kit.text; font: page.kit.titleFont }
            Tag {
                look: page.kit
                fill: page.monitor.activeProvider ? page.kit.green : page.kit.yellow
                label: page.status
            }
        }
        Note {
            text: "Choose a local WMI source for CPU, memory and storage readings on all bars. Automatic checks LibreHardwareMonitor first, then OpenHardwareMonitor."
        }
        Flow {
            width: parent.width
            spacing: 10
            BrutCombo {
                objectName: "monitor-provider"
                look: page.kit
                width: 246
                model: Model.hardwareProviders
                Accessible.name: "Hardware sensor provider"
                labelFormatter: key => key === "auto" ? "Automatic" : key === "off" ? "Off" : key
                currentIndex: model.indexOf(page.provider)
                onActivated: i => {
                    if (model[i] === "auto") delete page.win.draft.hardwareProvider
                    else page.win.draft.hardwareProvider = model[i]
                    page.win.refresh()
                }
            }
            Raised {
                objectName: "monitor-refresh"
                look: page.kit; label: "Check again"; fill: page.kit.sky
                enabled: !page.disabled
                onClicked: page.monitor.refresh()
            }
        }
        Note {
            visible: !page.disabled && page.monitor.checked && !page.monitor.activeProvider
            text: "No supported readings yet. Start your monitor, check that its sensors appear in WMI and try again."
        }
    }
    Panel {
        Text { text: "Live readings"; color: page.kit.text; font: page.kit.titleFont }
        Row {
            x: 14; width: parent.width - 28
            Text { width: parent.width * 0.44; text: "Device"; color: page.kit.secondary; font: page.kit.strongFont }
            Text { width: parent.width * 0.28; text: "Temperature"; color: page.kit.secondary; font: page.kit.strongFont }
            Text { width: parent.width * 0.28; text: "Power"; color: page.kit.secondary; font: page.kit.strongFont }
        }
        GpuMonitor { id: gpu; gpuIndex: 0; updateInterval: 2000 }
        Repeater {
            model: [{key:"cpu", label:"CPU"}, {key:"memory", label:"Memory"}, {key:"disk", label:"Storage"}, {key:"gpu", label:"GPU 0 · YASB"}]
            delegate: Rectangle {
                id: row
                required property var modelData
                width: parent.width; height: 42
                radius: 8; border.color: page.kit.ink; border.width: 2
                color: page.kit.inset
                function reading(power) {
                    const nativeGpu = modelData.key === "gpu"
                    const value = nativeGpu ? (gpu.available ? (power ? gpu.data?.power_draw : gpu.data?.temp) : null)
                        : page.monitor.readings[modelData.key + (power ? "Power" : "Temp")]
                    return Number.isFinite(value) && value >= 0 && (!nativeGpu || value > 0)
                        ? Math.round(value) + (power ? " W" : " °C") : "N/A"
                }
                Row {
                    x: 14; width: parent.width - 28; anchors.verticalCenter: parent.verticalCenter
                    Text { width: parent.width * 0.44; text: row.modelData.label; font: page.kit.strongFont; color: page.kit.text }
                    Text { width: parent.width * 0.28; text: row.reading(false); font: page.kit.strongFont; color: page.kit.text }
                    Text { width: parent.width * 0.28; text: row.reading(true); font: page.kit.strongFont; color: page.kit.text }
                }
            }
        }
        Note {
            text: "N/A means no reading is available. Memory and storage show the highest reported value. GPU readings come directly from YASB, even with WMI off."
        }
        Raised {
            look: page.kit; fill: page.kit.green
            label: page.targetBar ? "Edit system monitor meters" : "Browse bar widgets"
            onClicked: {
                if (page.targetBar) page.win.focusBarWidget(page.targetBar.id, "Performance")
                else { page.win.pendingCatalogQuery = "System monitor"; page.win.showSettingsPage(1) }
            }
        }
    }
    Panel {
        Text { text: "Set up a monitor"; font: page.kit.titleFont; color: page.kit.text }
        Note {
            text: "1. Download and run one of the monitors below. Keep it running while you use the meters.\n2. Confirm that your hardware reports temperature or power in the monitor.\n3. Choose the source above, check the readings and apply your changes."
        }
        Flow {
            width: parent.width; spacing: 10
            Raised {
                look: page.kit; label: "LibreHardwareMonitor ↗"; fill: page.kit.yellow
                onClicked: Qt.openUrlExternally("https://github.com/LibreHardwareMonitor/LibreHardwareMonitor/releases")
            }
            Raised {
                look: page.kit; label: "OpenHardwareMonitor ↗"; fill: page.kit.face
                onClicked: Qt.openUrlExternally("https://openhardwaremonitor.org/downloads/")
            }
        }
    }
}
