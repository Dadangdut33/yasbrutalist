pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Yasb
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "ProcessRows.js" as Rows

Item {
    id: view
    required property Look kit
    required property var monitor
    objectName: "process-monitor"
    property bool paused: false
    property bool grouped: false
    property bool descending: true
    property string sortKey: "cpu"
    property string message: ""
    property var previous: ({})
    property var selected: null
    property bool confirming: false
    readonly property bool compact: width < 510
    readonly property var rows: Rows.visibleRows(monitor.processes, search.text, grouped, sortKey, descending)
    readonly property var command: ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
        "-File", decodeURIComponent(Qt.resolvedUrl("processes.ps1").toString().replace("file:///", ""))]
    readonly property real nameWidth: width - 26 - 72 - 86 - (compact ? 0 : 68 + 74 + 88)

    function refresh() {
        if (!query.running && !confirming) query.run()
    }
    function sort(key) {
        descending = key === sortKey ? !descending : key !== "name"
        sortKey = key
        table.positionViewAtBeginning()
    }
    function choose(row) {
        if (row.count > 1) {
            grouped = false
            search.text = row.name
            return
        }
        confirming = false
        selected = row
    }
    function formatRam(mb) {
        return mb >= 1024 ? (mb / 1024).toFixed(1) + " GB" : Math.round(mb) + " MB"
    }
    Component.onCompleted: refresh()
    Component.onDestruction: if (query.running) query.kill()
    onGroupedChanged: {
        selected = null
        confirming = false
        table.positionViewAtBeginning()
    }
    Process {
        id: query
        command: view.command
        format: "json"
        timeout: 8000
        onFinished: {
            if (!data?.ok) {
                view.message = "Could not read processes. Try refreshing."
                return
            }
            const samples = view.monitor.extractProcesses(data).map(r => Object.assign({}, r))
            view.previous = Rows.measure(samples, Number(data.sampledAt), Number(data.cores), view.previous)
            const scroll = table.contentY - table.originY
            view.monitor.processes = samples
            table.forceLayout()
            table.contentY = table.originY + Math.max(0, Math.min(scroll, table.contentHeight - table.height))
            if (!view.confirming && view.selected)
                view.selected = samples.find(p => p.pid === view.selected.pid && p.ticks === view.selected.ticks) ?? null
            view.message = ""
        }
        onFailed: err => view.message = String(err || "Could not read processes.")
    }
    Process {
        id: endTask
        format: "json"
        timeout: 8000
        onFinished: {
            view.confirming = false
            if (!data?.ok) view.message = String(data?.error || "Unable to end task.")
            else { view.selected = null; view.refresh() }
        }
        onFailed: err => { view.confirming = false; view.message = String(err) }
    }
    Process { id: taskMgr; command: "taskmgr" }
    Timer {
        interval: 3000
        running: !view.paused && !view.confirming && !endTask.running
        repeat: true
        onTriggered: view.refresh()
    }

    Row {
        id: toolbar
        spacing: 8
        width: parent.width
        BrutField {
            id: search
            objectName: "proc-search"
            width: toolbar.width - actions.width - 8
            placeholderText: "Search name or PID"
            Accessible.name: placeholderText
            look: view.kit
            onTextChanged: {
                view.selected = null
                view.confirming = false
                table.positionViewAtBeginning()
            }
            Keys.onDownPressed: { table.forceActiveFocus(); table.currentIndex = 0 }
        }
        Row {
            id: actions
            spacing: 8
            Raised {
                objectName: "proc-group"
                label: view.compact ? "" : "Group"
                glyph: "\ue8fd"
                Accessible.name: "Group by process name"
                look: view.kit
                fill: view.grouped ? view.kit.accent : view.kit.face
                onClicked: view.grouped = !view.grouped
            }
            Raised {
                objectName: "proc-pause"
                look: view.kit
                label: view.compact ? "" : view.paused ? "Resume" : "Pause"
                glyph: view.paused ? "\ue768" : "\ue769"
                Accessible.name: view.paused ? "Resume updates" : "Pause updates"
                fill: view.paused ? view.kit.yellow : view.kit.face
                onClicked: { view.paused = !view.paused; if (!view.paused) view.refresh() }
            }
            Raised {
                objectName: "proc-refresh"
                look: view.kit
                glyph: "\ue72c"
                Accessible.name: "Refresh processes"
                enabled: !query.running && !view.confirming
                onClicked: view.refresh()
            }
        }
    }

    component ColumnButton: AbstractButton {
        required property string key
        required property string caption
        objectName: "proc-sort-" + key
        height: 30
        hoverEnabled: true
        Accessible.name: "Sort by " + caption
        onClicked: view.sort(key)
        background: Rectangle {
            color: parent.hovered || parent.visualFocus ? view.kit.highlight : "transparent"
            radius: 5
        }
        contentItem: Text {
            text: parent.caption + (view.sortKey === parent.key ? (view.descending ? " ↓" : " ↑") : "")
            font: view.kit.strongFont
            color: view.kit.text
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: parent.key === "name" ? Text.AlignLeft : Text.AlignHCenter
        }
    }
    Row {
        id: header
        x: 10; y: 43
        ColumnButton { key: "name"; caption: "Process"; width: view.nameWidth }
        ColumnButton { key: "pid"; caption: "PID"; width: 68; visible: !view.compact }
        ColumnButton { key: "cpu"; caption: "CPU"; width: 72 }
        ColumnButton { key: "ram"; caption: "RAM"; width: 86 }
        ColumnButton { key: "threads"; caption: "Threads"; width: 74; visible: !view.compact }
        ColumnButton { key: "ticks"; caption: "Started"; width: 88; visible: !view.compact }
    }

    component Cell: Text {
        height: 30
        font: view.kit.smallFont
        color: view.kit.text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    component UsageCell: Item {
        required property real ratio
        required property string value
        required property color tone
        height: 30
        Rectangle {
            x: 3; y: 4; height: 22
            width: (parent.width - 6) * Math.min(1, Math.max(0, parent.ratio))
            color: parent.tone
            opacity: 0.32
            radius: 4
        }
        Cell { width: parent.width; text: parent.value; font: view.kit.strongFont }
    }
    ListView {
        id: table
        objectName: "proc-list"
        anchors { top: header.bottom; bottom: footer.top; left: parent.left; right: parent.right; topMargin: 6; bottomMargin: 8 }
        clip: true
        model: view.rows
        reuseItems: true
        spacing: 3
        activeFocusOnTab: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: BrutScrollBar { look: view.kit }
        SmoothWheel { flickable: table; step: 99 }
        Keys.onReturnPressed: if (currentItem) view.choose(currentItem.modelData)
        delegate: AbstractButton {
            id: row
            required property var modelData
            required property int index
            width: table.width - 8
            height: 30
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            Accessible.name: modelData.name + " " + (modelData.pid ?? "group")
            onClicked: view.choose(modelData)
            background: Rectangle {
                color: row.hovered || (table.activeFocus && table.currentIndex === row.index)
                    || (view.selected && view.selected.pid === row.modelData.pid)
                    ? view.kit.highlight : row.index % 2 ? view.kit.paper : view.kit.inset
                radius: 6
            }
            contentItem: Item {
                Row {
                    x: 10
                    Cell {
                        width: view.nameWidth
                        horizontalAlignment: Text.AlignLeft
                        text: row.modelData.name + (row.modelData.count > 1 ? "  ×" + row.modelData.count : "")
                        font: view.kit.strongFont
                    }
                    Cell { width: 68; visible: !view.compact; text: row.modelData.pid ?? "—" }
                    UsageCell {
                        width: 72; tone: view.kit.green
                        value: row.modelData.cpu == null ? "—" : row.modelData.cpu.toFixed(1) + "%"
                        ratio: (row.modelData.cpu ?? 0) / 100
                    }
                    UsageCell {
                        width: 86; tone: view.kit.purple
                        value: view.formatRam(row.modelData.ram)
                        ratio: row.modelData.ram / view.peakRam
                    }
                    Cell { width: 74; visible: !view.compact; text: row.modelData.threads ?? "—" }
                    Cell { width: 88; visible: !view.compact; text: row.modelData.started || "—" }
                }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: table.count === 0
            text: query.running ? "Reading processes…" : search.text ? "No matching processes" : "No process data"
            color: view.kit.secondary
            font: view.kit.strongFont
        }
    }
    readonly property real peakRam: rows.reduce((peak, row) => Math.max(peak, row.ram), 1)
    Item {
        id: footer
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 34
        Text {
            width: parent.width - buttons.width - 10
            anchors.verticalCenter: parent.verticalCenter
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            textFormat: Text.PlainText
            font: view.kit.smallFont
            color: view.kit.text
            text: view.confirming && view.selected ? "End " + view.selected.name + " (" + view.selected.pid + ")? Unsaved work may be lost."
                : view.message || (view.selected ? view.selected.name + "  ·  PID " + view.selected.pid + "  ·  " + (view.selected.started || "Unknown start")
                : view.rows.length + (view.grouped ? " groups" : " processes") + (view.paused ? "  ·  Paused" : "  ·  Live every 3s"))
        }
        Row {
            id: buttons
            anchors.right: parent.right
            spacing: 8
            Raised {
                visible: !!view.selected
                objectName: "proc-clear"
                label: view.confirming ? "Cancel" : "Clear"
                look: view.kit
                enabled: !endTask.running
                onClicked: { view.confirming = false; view.selected = null; view.message = "" }
            }
            Raised {
                visible: !!view.selected
                label: view.confirming ? "Confirm end" : "End task"
                objectName: "proc-end"
                enabled: !!view.selected?.ticks && !endTask.running
                look: view.kit
                fill: view.confirming ? view.kit.coral : view.kit.face
                onClicked: {
                    if (!view.confirming) { view.confirming = true; return }
                    endTask.command = view.command.concat(["-EndId", String(view.selected.pid), "-StartedTicks", view.selected.ticks])
                    endTask.run()
                }
            }
            Raised {
                visible: !view.selected
                look: view.kit
                label: "Task Manager"
                glyph: "\ue9d9"
                onClicked: taskMgr.run()
            }
        }
    }
}
