pragma ComponentBehavior: Bound
import QtQuick
import ".."
import QtQuick.Controls.Basic
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model
import "../NetworkLog.js" as Log

Column {
    id: page
    objectName: "network-page"
    required property var win
    required property Look kit
    readonly property var log: Shell.networkLog
    readonly property var config: Model.networkSettings(win.draft)
    readonly property var monitor: log.monitor
    readonly property var live: monitor?.data ?? {}
    property bool saved: false
    property bool speeds: false
    readonly property bool peakChart: saved && speeds
    function measure(record, upload) {
        if (!record) return 0
        if (peakChart) return upload ? record.peakUp : record.peakDown
        return upload ? record.up : record.down
    }
    function display(record, upload) { return Log.size(measure(record, upload)) + (peakChart ? "/s" : "") }
    property int days: 7
    property int selected: -1
    property int hovered: -1
    readonly property int focusIndex: hovered >= 0 ? hovered : selected
    readonly property var report: {
        const now = log.now
        const points = days === 1 ? monitor?.history?.hourly : monitor?.history?.daily
        return Log.period(saved ? log.samples() : Log.nativeRows(points), now, days || log.policy.days)
    }
    readonly property var point: report.buckets[focusIndex] ?? null
    readonly property string periodFormat: report.byHour ? "HH:mm" : report.byMonth ? "MMM yyyy" : "ddd, d MMM"
    readonly property bool populated: report.buckets.some(b => b.samples > 0)
    spacing: 14
    Component.onCompleted: {
        log.start()
        log.inspecting = true
        log.flush()
        saved = !!(log.rows.length || log.current) && !log.unreadable
    }
    Component.onDestruction: if (log) log.inspecting = false
    onDaysChanged: resetFocus()
    onSavedChanged: { resetFocus(); if (!saved && !days) days = 7 }
    function resetFocus() { hovered = -1; selected = -1 }
    function change(key, value) {
        win.setValue(win.draft, "networkHistory", Object.assign({},win.draft.networkHistory ?? {},{[key]:value}))
    }
    component Title: Text { font: page.kit.strongFont; color: page.kit.text }
    component Hint: Text { font: page.kit.smallFont; color: page.kit.secondary; wrapMode: Text.Wrap }
    component Box: Rectangle {
        default property alias contents: body.data
        width: page.width; height: body.implicitHeight + 32
        color: page.kit.face; border.width: 2; border.color: page.kit.ink; radius: 12
        Column { id: body; x: 16; y: 16; width: parent.width-32; spacing: 12 }
    }

    Box {
        Row {
            width: parent.width; spacing: 9
            Column {
                width: parent.width - toggle.width - 13; spacing: 3
                Title {
                    text: page.live.connected === false ? "Disconnected" : page.live.profileName || page.live.adapterName || "Automatic interface"
                    width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                }
                Hint {
                    width: parent.width; elide: Text.ElideRight; maximumLineCount: 1
                    text: page.monitor?.error || ("Live   ↓ " + Log.size(page.live.downloadRate) + "/s     ↑ " + Log.size(page.live.uploadRate) + "/s")
                }
            }
            Row {
                id: toggle; spacing: 8
                Raised {
                    objectName: "network-adapter"; look: page.kit; label: "Active adapter"
                    fill: page.saved ? page.kit.inset : page.kit.yellow
                    onClicked: page.saved = false
                }
                Raised {
                    objectName: "network-saved"; look: page.kit; label: "Saved history"
                    fill: page.saved ? page.kit.yellow : page.kit.inset
                    onClicked: page.saved = true
                }
                Raised {
                    look: page.kit; glyph: "\ue895"; width: 32; Accessible.name: "Refresh usage"
                    ToolTip.visible: hovered; ToolTip.text: Accessible.name
                    onClicked: { page.log.flush(); page.monitor?.refresh() }
                }
            }
        }
        Row {
            width: parent.width; spacing: 10
            Repeater {
                model: ["Downloaded","Uploaded","Total transfer"]
                delegate: Rectangle {
                    required property string modelData
                    required property int index
                    width: (parent.width-20)/3; height: 70; radius: 9
                    color: [page.kit.sky,page.kit.purple,page.kit.inset][index]
                    border.width: 2; border.color: page.kit.ink
                    readonly property color fg: Skin.readable(color, index === 2 ? page.kit.text : page.kit.onFill)
                    Column {
                        x: 13; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                        Text { text: parent.parent.modelData; color: parent.parent.fg; font: page.kit.smallFont }
                        Text {
                            text: Log.size([page.report.down,page.report.up,page.report.down+page.report.up][parent.parent.index])
                            color: parent.parent.fg; font: page.kit.titleFont
                        }
                    }
                }
            }
        }
        Row {
            width: parent.width; spacing: 8
            Repeater {
                model: page.saved ? [1,7,30,0] : [1,7,30]
                Raised {
                    required property int modelData
                    objectName: "network-range-" + modelData
                    look: page.kit; height: 28
                    label: modelData === 0 ? "All saved" : modelData === 1 ? "Today" : modelData + " days"
                    fill: page.days === modelData ? page.kit.green : page.kit.inset
                    onClicked: page.days = modelData
                }
            }
            Raised {
                objectName: "network-peaks"; visible: page.saved
                look: page.kit; height: 28
                label: page.peakChart ? "✓ Peak speed" : "Peak speed"
                fill: page.peakChart ? page.kit.yellow : page.kit.inset
                onClicked: page.speeds = !page.speeds
            }
        }
        Rectangle {
            width: parent.width; height: 166; radius: 9; color: page.kit.inset
            Item {
                id: chart
                anchors { fill: parent; margins: 10; bottomMargin: 30 }
                Repeater {
                    model: page.report.buckets.length
                    delegate: AbstractButton {
                        id: bin
                        required property int index
                        readonly property var record: page.report.buckets[index]
                        readonly property bool current: page.focusIndex === index || visualFocus
                        width: chart.width / page.report.buckets.length; height: chart.height
                        x: index*width; padding: 0
                        Accessible.name: record ? Qt.formatDateTime(new Date(record.stamp), page.periodFormat)
                            + " down " + page.display(record,false) + " up " + page.display(record,true) : ""
                        background: Rectangle { color: bin.current ? Qt.alpha(page.kit.text,0.12) : "transparent"; radius: 4 }
                        onHoveredChanged: {
                            if (hovered) page.hovered = index
                            else if (page.hovered === index) page.hovered = -1
                        }
                        onVisualFocusChanged: if (visualFocus) page.selected = index
                        onClicked: page.selected = page.selected === index ? -1 : index
                        contentItem: Item {
                            Item {
                                readonly property real scaleMax: page.peakChart ? Math.max(1,page.report.peakDown,page.report.peakUp) : page.report.max
                                height: parent.height
                                anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom
                                width: Math.max(3, Math.min(48, parent.width - 4))
                                Rectangle {
                                    anchors.right: parent.right; anchors.bottom: page.peakChart ? parent.bottom : received.top
                                    width: received.width; height: chart.height * page.measure(bin.record,true) / parent.scaleMax
                                    color: page.kit.purple; border.color: page.kit.ink; border.width: height >= 3 ? 1 : 0
                                }
                                Rectangle {
                                    id: received; anchors.bottom: parent.bottom
                                    width: parent.width / (page.peakChart ? 2 : 1)
                                    height: chart.height * page.measure(bin.record,false) / parent.scaleMax
                                    color: page.kit.sky; border.color: page.kit.ink; border.width: height >= 3 ? 1 : 0
                                }
                            }
                            Rectangle {
                                anchors.bottom: parent.bottom; width: parent.width - 2; height: 1
                                color: page.kit.secondary
                            }
                            Hint {
                                anchors.horizontalCenter: parent.horizontalCenter; y: parent.height + 5
                                visible: bin.index % Math.max(1, Math.ceil(48 / bin.width)) === 0
                                text: bin.record ? Qt.formatDateTime(new Date(bin.record.stamp),page.report.byHour ? "HH" : page.report.byMonth ? "MMM" : "d") : ""
                            }
                        }
                    }
                }
                Column {
                    anchors.centerIn: parent; spacing: 6; visible: !page.populated
                    Title {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: page.saved ? page.log.recording ? "Waiting for traffic" : "No saved samples"
                            : page.monitor?.history?.loading ? "Reading adapter usage…" : "No adapter history for this period"
                    }
                    Hint {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: page.saved ? "New samples appear while recording is on." : "Try Saved history for traffic measured by the shell."
                    }
                }
            }
        }
        Title {
            width: parent.width; elide: Text.ElideRight
            text: page.point ? Qt.formatDateTime(new Date(page.point.stamp),page.periodFormat)
                + (page.point.samples ? "     ↓ " + page.display(page.point,false) + "     ↑ " + page.display(page.point,true) : "    No sample")
                : page.saved && page.populated ? "Peak speed     ↓ " + Log.size(page.report.peakDown) + "/s     ↑ " + Log.size(page.report.peakUp) + "/s"
                : "Select a bar to inspect " + (page.report.byHour ? "an hour" : page.report.byMonth ? "a month" : "a day")
        }
        Hint {
            width: parent.width
            text: page.saved ? "Hourly totals across active adapters while YASB was running. Peaks use 5-second samples."
                : "Usage reported by YASB for the current adapter. Saved history and its retention controls are separate."
        }
    }
    Box {
        Row {
            width: parent.width; spacing: 8
            BrutSwitch {
                objectName: "record-network"; look: page.kit; activeFocusOnTab: true
                checked: page.config.mode !== "off"; Accessible.name: "Record network history"
                anchors.verticalCenter: parent.verticalCenter
                Keys.onSpacePressed: clicked()
                onClicked: page.change("mode",checked ? "off" : "always")
            }
            Title { id: historyLabel; text: "Record network history"; height: 30; verticalAlignment: Text.AlignVCenter }
            Rectangle {
                id: recordBadge; width: badge.implicitWidth+18; height: 26; radius: 7
                anchors.verticalCenter: parent.verticalCenter
                color: page.log.recording ? page.kit.green : page.kit.inset
                Text {
                    id: badge; anchors.centerIn: parent; text: page.log.recording ? "Recording" : "Paused"
                    font: page.kit.smallFont; color: Skin.readable(parent.color, page.log.recording ? page.kit.onFill : page.kit.text)
                }
            }
            Item { width: parent.width - historyLabel.width - recordBadge.width - clearButton.width - 86; height: 1 }
            Raised {
                id: clearButton; objectName: "network-clear"; label: "Clear history"; look: page.kit; fill: page.kit.coral
                enabled: page.log.diskBytes > 0 || page.log.dirty || page.log.unreadable
                onClicked: page.win.askConfirm("Clear saved traffic?", "This deletes the shell’s saved totals and peaks. Adapter and session statistics stay available.",
                    "Clear history", () => page.log.clear())
            }
        }
        Row {
            spacing: 10; width: parent.width
            BrutCombo {
                objectName: "network-mode"; look: page.kit; width: Math.min(320,parent.width*0.5)
                enabled: page.config.mode !== "off"
                model: ["When the traffic widget is configured","Always while YASB runs"]
                currentIndex: page.config.mode === "widget" ? 0 : 1
                Accessible.name: "Record local history"
                onActivated: idx => page.change("mode",idx === 0 ? "widget" : "always")
            }
            Title {
                anchors.verticalCenter: parent.verticalCenter
                text: Log.size(page.log.diskBytes) + " on disk   /   " + (page.config.kib === 0 ? "Unlimited" : Log.size(page.config.kib*1024))
            }
        }
        Rectangle {
            width: parent.width; height: 10; radius: 5; color: page.kit.inset
            Rectangle {
                width: page.config.kib === 0 ? (page.log.diskBytes > 0 ? Math.min(parent.width, 28) : 0)
                    : parent.width * Math.min(1, page.log.diskBytes / (page.config.kib*1024))
                height: parent.height
                radius: 5; color: page.kit.teal
            }
        }
        Repeater {
            model: ["days","kib"]
            Row {
                id: limit
                required property string modelData
                readonly property bool age: modelData === "days"
                readonly property bool unlimited: page.config[limit.modelData] === 0
                width: parent.width; spacing: 10
                Title {
                    width: 118; text: limit.age ? "Maximum age" : "Size limit"
                    anchors.verticalCenter: parent.verticalCenter
                }
                BrutSlider {
                    objectName: "network-" + limit.modelData
                    width: Math.max(80, parent.width - 368); anchors.verticalCenter: parent.verticalCenter
                    enabled: !limit.unlimited
                    look: page.kit; from: limit.age ? 1 : 4; to: limit.age ? 730 : 4096
                    stepSize: 1; value: limit.unlimited ? (limit.age ? 30 : 256) : page.config[limit.modelData]
                    Accessible.name: limit.age ? "History age in days" : "File limit in KiB"
                    onMoved: page.change(limit.modelData, Math.round(value))
                }
                BrutField {
                    width: 70; look: page.kit; enabled: !limit.unlimited
                    text: limit.unlimited ? "∞" : String(page.config[limit.modelData])
                    Accessible.name: limit.age ? "Days" : "KiB"
                    validator: IntValidator { bottom: limit.age ? 1 : 4; top: limit.age ? 730 : 4096 }
                    onEditingFinished: {
                        if (!limit.unlimited && acceptableInput) page.change(limit.modelData, Number(text))
                        else text = Qt.binding(() => limit.unlimited ? "∞" : String(page.config[limit.modelData]))
                    }
                }
                Hint { width: 32; text: limit.age ? "days" : "KiB"; anchors.verticalCenter: parent.verticalCenter }
                Raised {
                    objectName: "network-unlimited-" + limit.modelData
                    look: page.kit; height: 30; width: 88
                    label: limit.unlimited ? "Unlimited" : "No limit"
                    fill: limit.unlimited ? page.kit.yellow : page.kit.face
                    onClicked: page.change(limit.modelData, limit.unlimited ? (limit.age ? 30 : 256) : 0)
                }
            }
        }
        Hint {
            width: parent.width
            text: page.log.problem || (page.config.days === 0 && page.config.kib === 0
                ? "Unlimited retention is active. Records are kept indefinitely until you clear history or set a limit."
                : "Oldest hours expire at either limit. Applying smaller limits can remove older records. The file updates every five minutes and on exit.")
        }
        Row {
            width: parent.width; spacing: 10
            BrutField {
                width: parent.width - 108; look: page.kit; readOnly: true; selectByMouse: true
                objectName: "network-log-path"; Accessible.name: "History file"; text: page.log.location
            }
            Raised {
                look: page.kit; label: "Defaults"; width: 94
                onClicked: page.win.setValue(page.win.draft,"networkHistory",{})
            }
        }
    }
}
