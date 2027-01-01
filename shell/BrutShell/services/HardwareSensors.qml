import QtQuick
import Yasb
import ".."

// One local WMI reader, shared only while at least one bar requests it.
QtObject {
    id: service
    property int clients: 0
    property var readings: ({})
    readonly property bool needed: clients > 0 && !Shell.shuttingDown
    onNeededChanged: {
        if (needed) start()
        else {
            if (reader.running) reader.kill()
            readings = {}
        }
    }
    function start() {
        if (!needed || reader.running) return
        reader.command = ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", decodeURIComponent(Qt.resolvedUrl("../scripts/hardware_sensors.ps1").toString().replace("file:///", ""))]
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
            if (!service.needed) return
            try { service.readings = JSON.parse(String(line).trim()) }
            catch (_) { service.readings = {} }
        }
        onFailed: service.readings = ({})
        onFinished: service.readings = ({})
    }
}
