pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQml.Models
import Yasb
import Yasb.Bar
import Yasb.Common
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "../../shell/BrutShell/Model.js" as Model

// Combined multi-GPU system monitor with live history graphs and a Processes tab.
Item {
    id: root
    required property BarBase bar
    property string only: ""
    readonly property Look look: Look {
        theme: root.bar.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }
    readonly property QtObject settings: QtObject {
        property color textColor: root.look.text
        property bool cpu: true
        property bool memory: true
        property bool gpu: false
        property bool vram: false
        property bool disk: false
        property string drive: "C"
        property var drives: []
        property int gpuIndex: 0
        property var gpus: []
        property int updateInterval: 2000
        property string display: "icon + text"
        property string cpuMode: "inherit"
        property string memoryMode: "inherit"
        property string gpuMode: "inherit"
        property string vramMode: "inherit"
        property string diskMode: "inherit"
        property string cpuColor: ""
        property string memoryColor: ""
        property string gpuColor: ""
        property string gpu1Color: ""
        property string vramColor: ""
        property string diskColor: ""
        property string cpuIcon: ""
        property string memoryIcon: ""
        property string gpuIcon: ""
        property string vramIcon: ""
        property string diskIcon: ""
        property var sensors: ({})
        property var gpuStyles: ({})
    }

    function gpuCfg(idx) {
        return Model.gpuStyle(settings, idx)
    }

    function metricGlyph(entry) {
        if (entry.kind === "gpu" && entry.gpuIdx >= 0) {
            const per = gpuCfg(entry.gpuIdx).icon
            if (per) return per
        }
        const custom = settings[entry.kind + "Icon"]
        if (custom) return custom
        return glyphs[entry.kind] ?? "\ue9d9"
    }

    function metricMode(entry) {
        if (entry.kind === "gpu" && entry.gpuIdx >= 0) {
            const per = gpuCfg(entry.gpuIdx).mode
            if (per && per !== "inherit") return per
        }
        const ov = settings[entry.kind + "Mode"]
        return ov && ov !== "inherit" ? ov : settings.display
    }

    function metricColor(entry, fallback) {
        let custom = ""
        if (entry.kind === "gpu" && entry.gpuIdx >= 0) {
            custom = gpuCfg(entry.gpuIdx).color || (entry.gpuIdx === 0 ? settings.gpuColor : (entry.gpuIdx === 1 ? settings.gpu1Color : ""))
        } else if (entry.kind === "vram" && entry.gpuIdx >= 0) {
            custom = gpuCfg(entry.gpuIdx).vramColor || settings.vramColor
        } else {
            custom = settings[entry.kind + "Color"] ?? ""
        }
        if (custom) return Model.resolvedColor(Skin.current, custom, "accent")
        if (fallback !== undefined) return fallback
        if (entry.kind === "cpu") return root.look.green
        if (entry.kind === "memory") return root.look.purple
        if (entry.kind === "gpu") return [root.look.accent, root.look.teal, root.look.sky, root.look.orange][Math.max(0, entry.gpuIdx) % 4]
        if (entry.kind === "vram") return [root.look.pink, root.look.purple, root.look.coral, root.look.yellow][Math.max(0, entry.gpuIdx) % 4]
        return root.look.yellow
    }

    function enabledMetric(key) {
        return only ? only === key : !!settings[key]
    }

    readonly property string widgetType: only === "gpu" ? "Gpu" : only === "disk" ? "Disk" : "Performance"
    readonly property bool gpuSensors: Model.sensorOptions(widgetType, settings).some(s => s.enabled && s.device.startsWith("gpu"))
    readonly property var activeGpus: {
        if (only === "gpu") return [Math.max(0, Math.min(3, settings.gpuIndex))]
        if (Array.isArray(settings.gpus) && settings.gpus.length > 0) {
            const clean = settings.gpus.filter((n, i, a) => Number.isInteger(n) && n >= 0 && n <= 3 && a.indexOf(n) === i)
            if (clean.length > 0) return clean
        }
        return [Math.max(0, Math.min(3, settings.gpuIndex))]
    }

    readonly property var activeDrives: {
        if (only === "disk") return [String(settings.drive || "C").toUpperCase()]
        return Model.selectedDrives(settings)
    }

    readonly property var metrics: {
        const list = []
        if (enabledMetric("cpu")) list.push({ id: "cpu", kind: "cpu", gpuIdx: -1, driveLetter: "" })
        if (enabledMetric("memory")) list.push({ id: "memory", kind: "memory", gpuIdx: -1, driveLetter: "" })
        if (enabledMetric("gpu")) {
            for (const g of activeGpus) list.push({ id: "gpu-" + g, kind: "gpu", gpuIdx: g, driveLetter: "" })
        }
        if (enabledMetric("vram")) {
            for (const g of activeGpus) list.push({ id: "vram-" + g, kind: "vram", gpuIdx: g, driveLetter: "" })
        }
        if (enabledMetric("disk")) {
            for (const d of activeDrives) list.push({ id: "disk-" + d, kind: "disk", gpuIdx: -1, driveLetter: d })
        }
        return list
    }

    readonly property var glyphs: ({ cpu: "\ueea1", memory: "\ueea0", gpu: "\uf211", vram: "\ue7f4", disk: "\ueda2" })
    property var series: ({})
    property var gpuMeta: ({})
    property var driveMeta: ({})
    property int activeTab: 0
    property string processSort: "latest"
    property var processes: []
    property bool loadingProcesses: false
    property string processError: ""
    readonly property string procScript: decodeURIComponent(Qt.resolvedUrl("processes.ps1").toString().replace("file:///", ""))

    onMetricsChanged: Qt.callLater(refreshSources)
    onGpuSensorsChanged: Qt.callLater(refreshSources)

    function barLabel(entry) {
        if (entry.kind === "cpu") return "CPU"
        if (entry.kind === "memory") return "RAM"
        if (entry.kind === "disk") return (entry.driveLetter || settings.drive) + ":"
        if (entry.kind === "gpu") {
            const customLbl = gpuCfg(entry.gpuIdx).label
            if (customLbl) return customLbl
            return activeGpus.length > 1 ? "G" + entry.gpuIdx : "GPU"
        }
        if (entry.kind === "vram") {
            const customLbl = gpuCfg(entry.gpuIdx).label
            if (customLbl) return "V·" + customLbl
            return activeGpus.length > 1 ? "V" + entry.gpuIdx : "VRAM"
        }
        return entry.id
    }

    function popupLabel(entry) {
        if (entry.kind === "cpu") return "CPU"
        if (entry.kind === "memory") return "RAM"
        if (entry.kind === "disk") {
            const ltr = entry.driveLetter || settings.drive
            const dm = driveMeta[ltr]
            const lbl = dm?.label ? ("  ·  " + dm.label) : ""
            return "Drive " + ltr + ":" + lbl
        }
        const info = gpuMeta[entry.gpuIdx]
        const customLbl = gpuCfg(entry.gpuIdx).label
        const suffix = info?.name ? "  ·  " + info.name : ""
        if (entry.kind === "gpu") return (customLbl || (activeGpus.length > 1 ? "GPU " + entry.gpuIdx : "GPU")) + suffix
        if (entry.kind === "vram") return ((customLbl ? ("VRAM · " + customLbl) : (activeGpus.length > 1 ? "VRAM " + entry.gpuIdx : "VRAM"))) + suffix
        return entry.id
    }

    function gpuDetailNote(entry) {
        if (entry.kind === "disk") {
            const dm = driveMeta[entry.driveLetter || settings.drive]
            if (!dm || !(dm.total > 0)) return ""
            const toGB = b => b >= 1099511627776 ? (b / 1099511627776).toFixed(2) + " TB" : (b / 1073741824).toFixed(0) + " GB"
            return toGB(dm.used) + " / " + toGB(dm.total)
        }
        if (entry.kind !== "gpu" && entry.kind !== "vram") return ""
        const info = gpuMeta[entry.gpuIdx]
        if (!info || !info.available) return ""
        const parts = []
        if (entry.kind === "vram" && info.memTotal > 0) {
            const toGB = b => b >= 1073741824 ? (b / 1073741824).toFixed(1) + " GB" : Math.round(b / 1048576) + " MB"
            parts.push(toGB(info.memUsed) + " / " + toGB(info.memTotal))
        }
        if (info.temp > 0) parts.push(Math.round(info.temp) + "°C")
        if (info.power > 0) parts.push(info.power.toFixed(0) + " W")
        return parts.join("  ·  ")
    }

    function refreshSources() {
        for (let i = 0; i < gpuSources.count; ++i) gpuSources.objectAt(i)?.collect()
        diskSource.object?.collect()
    }

    function sample(key, value, aliasKey) {
        const clean = typeof value === "number" && isFinite(value) && value >= 0 ? Math.min(value, 100) : -1
        const previous = series[key]?.history ?? []
        const history = clean < 0 ? [] : previous.concat(clean).slice(-60)
        const entry = { value: clean, history: history }
        series[key] = entry
        if (aliasKey) series[aliasKey] = entry
        seriesChanged()
    }

    function extractProcesses(raw) {
        let src = raw
        if (typeof src === "string") {
            const trimmed = src.replace(/^\ufeff/, "").trim()
            if (!trimmed) return []
            const start = trimmed.search(/[\[{]/)
            try { src = JSON.parse(start > 0 ? trimmed.slice(start) : trimmed) } catch (_) { return [] }
        }
        if (src && typeof src === "object" && src.items !== undefined) src = src.items
        if (!src || typeof src !== "object") return []
        const len = typeof src.length === "number" ? src.length : 0
        const out = []
        for (let i = 0; i < len; ++i) {
            const row = src[i]
            if (row && (row.name || row.pid !== undefined)) out.push(row)
        }
        return out
    }

    function fetchProcesses() {
        if (!popup.visible || activeTab !== 1 || procRunner.running) return
        loadingProcesses = true
        processError = ""
        procRunner.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", procScript, "-Sort", processSort, "-Limit", "15"
        ]
        if (typeof procRunner.run === "function") procRunner.run()
        else if (typeof procRunner.start === "function") procRunner.start()
        else loadingProcesses = false
    }

    // Create non-visual services only for the selected metrics.
    Instantiator {
        model: root.enabledMetric("cpu") ? 1 : 0
        delegate: CpuMonitor {
            updateInterval: root.settings.updateInterval
            onDataChanged: root.sample("cpu", data.percent?.total)
            Component.onCompleted: root.sample("cpu", data.percent?.total)
        }
    }
    Instantiator {
        model: root.enabledMetric("memory") ? 1 : 0
        delegate: MemoryMonitor {
            updateInterval: root.settings.updateInterval
            onDataChanged: root.sample("memory", data.virtual?.percent)
            Component.onCompleted: root.sample("memory", data.virtual?.percent)
        }
    }
    Instantiator {
        id: gpuSources
        model: (root.enabledMetric("gpu") || root.enabledMetric("vram") || root.gpuSensors) ? root.activeGpus : []
        delegate: GpuMonitor {
            id: gm
            required property int modelData
            readonly property bool isPrimary: modelData === root.activeGpus[0]
            updateInterval: root.settings.updateInterval
            gpuIndex: modelData
            function collect() {
                const d = data ?? {}
                root.gpuMeta = Object.assign({}, root.gpuMeta, { [modelData]: {
                    available: available,
                    name: d.name ?? "",
                    temp: d.temp ?? 0,
                    power: d.power_draw ?? 0,
                    memUsed: d.mem_used ?? 0,
                    memTotal: d.mem_total ?? 0
                } })
                if (root.enabledMetric("gpu"))
                    root.sample("gpu-" + modelData, available ? d.utilization : null, isPrimary ? "gpu" : "")
                if (root.enabledMetric("vram"))
                    root.sample("vram-" + modelData, available && d.mem_total > 0 ? d.mem_used * 100 / d.mem_total : null, isPrimary ? "vram" : "")
            }
            onDataChanged: collect()
            onAvailableChanged: collect()
            Component.onCompleted: collect()
        }
    }
    Instantiator {
        id: diskSource
        model: root.enabledMetric("disk") ? 1 : 0
        delegate: DiskMonitor {
            updateInterval: root.settings.updateInterval
            readonly property var letters: root.activeDrives
            onLettersChanged: collect()
            function collect() {
                const list = letters ?? ["C"]
                for (let i = 0; i < list.length; ++i) {
                    const ltr = list[i]
                    const info = (drives ?? []).find(d => String(d.letter || "").toUpperCase() === ltr)
                    root.driveMeta[ltr] = {
                        label: info?.label ?? info?.name ?? "",
                        used: info?.used ?? 0,
                        total: info?.total ?? 0
                    }
                    root.sample("disk-" + ltr, info?.percent, i === 0 ? "disk" : "")
                }
                root.driveMetaChanged()
            }
            onDrivesChanged: collect()
            Component.onCompleted: collect()
        }
    }

    Process {
        id: procRunner
        format: "json"
        timeout: 8000
        onFinished: {
            root.loadingProcesses = false
            let parsed = root.extractProcesses(data)
            if (!parsed.length) parsed = root.extractProcesses(output)
            root.processes = parsed
            if (!parsed.length && error) root.processError = error
        }
        onFailed: err => {
            root.loadingProcesses = false
            root.processError = err ? String(err) : "Unable to query processes."
        }
    }

    Process {
        id: taskMgr
        command: "taskmgr"
    }

    Timer {
        interval: 3000
        repeat: true
        running: popup.visible && root.activeTab === 1
        onTriggered: root.fetchProcesses()
    }

    implicitWidth: meters.implicitWidth
    implicitHeight: meters.implicitHeight
    GridLayout {
        id: meters
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : root.metrics.length + 1
        rowSpacing: 9
        columnSpacing: 12
        Repeater {
            model: root.metrics
            delegate: Meter {
                required property var modelData
                Layout.alignment: Qt.AlignCenter
                vertical: root.bar.vertical
                name: root.barLabel(modelData)
                glyph: root.metricGlyph(modelData)
                mode: root.metricMode(modelData)
                iconFont: root.bar.theme.bar.iconFont
                labelFont: root.bar.theme.bar.font
                ink: root.metricColor(modelData, root.settings.textColor)
                percent: root.series[modelData.id]?.value ?? -1
                samples: root.series[modelData.id]?.history ?? []
            }
        }
        SensorStrip {
            bar: root.bar
            widget: root.widgetType
            settings: root.settings
            gpuMeta: root.gpuMeta
            Layout.alignment: Qt.AlignCenter
        }
    }

    readonly property bool popupOpen: popup.visible

    function placePopup() {
        Shell.placePopup(popup, root, bar, "center")
    }

    function toggle() {
        if (popup.visible) popup.close()
        else {
            placePopup()
            popup.open()
            if (activeTab === 1) fetchProcesses()
            Qt.callLater(() => { if (popup.visible) root.placePopup() })
        }
    }
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "System monitor"
    Accessible.onPressAction: toggle()
    Keys.onSpacePressed: toggle()
    Keys.onReturnPressed: toggle()
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggle()
    }
    Component.onDestruction: popup.hide()

    MotionPopup {
        id: popup
        objectName: "perf-popup"
        readonly property real maxH: Math.max(340, (root.Screen?.desktopAvailableHeight ?? 840) - 24)
        title: "System monitor"
        anchor: root
        theme: root.bar.theme
        backdropItem: panel.backdropTarget
        width: 386 + (Skin.popupConnected ? 0 : root.look.shadow)
        height: Math.min(panel.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow), maxH)
        onHeightChanged: if (visible) root.placePopup()
        onVisibleChanged: if (visible) Qt.callLater(() => { if (popup.visible) root.placePopup() })

        Card {
            id: panel
            width: 386
            look: root.look
            attachEdge: root.bar.edge
            spacing: 12

            // Header + Tab switcher
            Item {
                width: parent.width
                height: 32
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "System monitor"
                    font: root.look.titleFont
                    color: root.look.text
                }
                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    Raised {
                        objectName: "perf-tab-overview"
                        look: root.look
                        height: 28
                        label: "Overview"
                        fill: root.activeTab === 0 ? root.look.yellow : root.look.face
                        onClicked: root.activeTab = 0
                    }
                    Raised {
                        objectName: "perf-tab-processes"
                        look: root.look
                        height: 28
                        label: "Processes"
                        fill: root.activeTab === 1 ? root.look.yellow : root.look.face
                        onClicked: {
                            root.activeTab = 1
                            root.fetchProcesses()
                        }
                    }
                }
            }

            // Tab 1: Overview & Multi-GPU history graphs
            Flickable {
                id: overviewScroll
                visible: root.activeTab === 0
                width: parent.width
                height: Math.min(460, overviewCol.implicitHeight + 2)
                contentWidth: width
                contentHeight: overviewCol.implicitHeight + 2
                clip: true
                layer.enabled: interactive
                interactive: contentHeight > height + 1
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: BrutScrollBar { look: root.look }
                SmoothWheel { flickable: overviewScroll; step: 96 }

                Column {
                    id: overviewCol
                    width: parent.width
                    spacing: 12

                    Repeater {
                        model: root.metrics
                        delegate: Column {
                            id: detail
                            required property var modelData
                            readonly property var reading: root.series[modelData.id]
                            readonly property string extra: root.gpuDetailNote(modelData)
                            width: overviewCol.width
                            spacing: 4

                            Item {
                                width: parent.width
                                height: 20
                                Row {
                                    width: parent.width - 84
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8
                                    Rectangle {
                                        width: 22; height: 22; radius: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: root.metricColor(detail.modelData)
                                        border.width: 1.5; border.color: root.look.ink
                                        Text {
                                            anchors.centerIn: parent
                                            text: root.metricGlyph(detail.modelData)
                                            font.family: root.look.iconFont.family; font.pixelSize: 11
                                            color: Skin.readable(parent.color, root.look.onFill)
                                        }
                                    }
                                    Text {
                                        width: parent.width - 30
                                        elide: Text.ElideRight
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.popupLabel(detail.modelData)
                                        textFormat: Text.PlainText
                                        font: root.look.strongFont
                                        color: root.look.text
                                    }
                                }
                                Text {
                                    anchors.right: parent.right
                                    text: detail.reading?.value >= 0 ? Math.round(detail.reading.value) + "% used" : "N/A"
                                    font: root.look.strongFont
                                    color: detail.reading?.value >= 85 ? root.look.danger : root.look.secondary
                                }
                            }
                            Text {
                                visible: detail.extra !== ""
                                text: detail.extra
                                font: root.look.smallFont
                                color: root.look.secondary
                            }
                            Graph {
                                width: parent.width
                                height: 48
                                look: root.look
                                history: detail.reading?.history ?? []
                                fill: root.metricColor(detail.modelData)
                            }
                        }
                    }
                }
            }

            // Tab 2: Processes (Latest started / Top CPU / Top RAM)
            Column {
                visible: root.activeTab === 1
                width: parent.width
                spacing: 10

                Item {
                    width: parent.width
                    height: 30
                    Row {
                        spacing: 6
                        anchors.verticalCenter: parent.verticalCenter
                        Repeater {
                            model: [
                                { id: "latest", label: "Latest" },
                                { id: "cpu", label: "CPU" },
                                { id: "ram", label: "RAM" }
                            ]
                            delegate: Raised {
                                required property var modelData
                                objectName: "proc-sort-" + modelData.id
                                look: root.look
                                height: 28
                                label: modelData.label
                                fill: root.processSort === modelData.id ? root.look.accent : root.look.face
                                onClicked: {
                                    root.processSort = modelData.id
                                    root.fetchProcesses()
                                }
                            }
                        }
                    }
                    Row {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        Raised {
                            objectName: "proc-refresh"
                            look: root.look
                            height: 28; width: 32
                            glyph: "\ue72c"
                            Accessible.name: "Refresh processes"
                            onClicked: root.fetchProcesses()
                        }
                        Raised {
                            look: root.look
                            height: 28
                            label: "Task Mgr"
                            fill: root.look.face
                            onClicked: {
                                if (typeof taskMgr.start === "function") taskMgr.start()
                                else if (typeof taskMgr.run === "function") taskMgr.run()
                            }
                        }
                    }
                }

                // Table header
                Rectangle {
                    width: parent.width
                    height: 26
                    radius: 6
                    color: root.look.inset
                    border.width: 1; border.color: root.look.ink
                    Row {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        Text { width: 158; anchors.verticalCenter: parent.verticalCenter; text: "PROCESS"; font: root.look.smallFont; color: root.look.secondary }
                        Text { width: 52; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: "PID"; font: root.look.smallFont; color: root.look.secondary }
                        Text { width: 64; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: "RAM"; font: root.look.smallFont; color: root.look.secondary }
                        Text { width: 60; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: root.processSort === "latest" ? "START" : "CPU"; font: root.look.smallFont; color: root.look.secondary }
                    }
                }

                Flickable {
                    id: procScroll
                    width: parent.width
                    height: 310
                    contentWidth: width
                    contentHeight: Math.max(height, procCol.implicitHeight + 4)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: BrutScrollBar { look: root.look }
                    SmoothWheel { flickable: procScroll; step: 96 }

                    Column {
                        id: procCol
                        width: parent.width
                        spacing: 6

                        Text {
                            visible: root.processes.length === 0
                            width: parent.width
                            topPadding: 36
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            text: root.loadingProcesses ? "Loading processes..."
                                : root.processError ? root.processError
                                : "No process list available."
                            font: root.look.smallFont
                            color: root.look.secondary
                        }

                        Repeater {
                            model: root.processes
                            delegate: Rectangle {
                                required property var modelData
                                width: procCol.width
                                height: 34
                                radius: 7
                                color: root.look.face
                                border.width: 1
                                border.color: root.look.ink
                                Row {
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                    Text {
                                        width: 158
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.name ?? ""
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        font: root.look.strongFont
                                        color: root.look.text
                                    }
                                    Text {
                                        width: 52
                                        anchors.verticalCenter: parent.verticalCenter
                                        horizontalAlignment: Text.AlignRight
                                        text: String(modelData.pid ?? "")
                                        font: root.look.smallFont
                                        color: root.look.secondary
                                    }
                                    Text {
                                        width: 64
                                        anchors.verticalCenter: parent.verticalCenter
                                        horizontalAlignment: Text.AlignRight
                                        text: Math.round(modelData.ram ?? 0) + " MB"
                                        font: root.look.smallFont
                                        color: root.look.text
                                    }
                                    Text {
                                        width: 60
                                        anchors.verticalCenter: parent.verticalCenter
                                        horizontalAlignment: Text.AlignRight
                                        text: root.processSort === "latest"
                                            ? (modelData.started || "—")
                                            : (modelData.cpu ?? 0) + " s"
                                        font: root.look.smallFont
                                        color: root.look.secondary
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
