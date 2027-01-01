import QtQuick
import Yasb
import ".."
import "../Model.js" as Model

// One local WMI reader, shared only while at least one bar requests it.
QtObject {
    id: service
    property int clients: 0
    property var readings: ({})
    property string provider: Model.hardwareProvider(Shell.state)
    property string activeProvider: ""
    property bool checked: false
    readonly property bool needed: clients > 0 && provider !== "off" && !Shell.shuttingDown
    property bool restarting: false
    onNeededChanged: refresh()
    onProviderChanged: if (clients > 0) refresh()
    function refresh() {
        readings = {}
        activeProvider = ""
        checked = false
        if (reader.running) {
            restarting = needed
            reader.kill()
        } else if (needed) start()
    }
    function stopped() {
        readings = {}
        activeProvider = ""
        checked = true
        if (restarting) {
            restarting = false
            Qt.callLater(start)
        }
    }
    function start() {
        if (!needed || reader.running) return
        reader.command = ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", decodeURIComponent(Qt.resolvedUrl("../scripts/hardware_sensors.ps1").toString().replace("file:///", "")),
            "-Report", "-Provider", provider]
        reader.run()
    }
    readonly property Timer retry: Timer {
        interval: 15000
        repeat: true
        running: service.needed && !reader.running
        onTriggered: service.start()
    }
    readonly property Process reader: Process {
        format: "lines"
        timeout: 0
        onReceived: line => {
            if (!service.needed || service.restarting) return
            try {
                const result = JSON.parse(String(line).trim())
                service.readings = result.readings ?? {}
                service.activeProvider = result.provider || ""
            } catch (_) {
                service.readings = {}
                service.activeProvider = ""
            }
            service.checked = true
        }
        onFailed: service.stopped()
        onFinished: service.stopped()
    }
}
