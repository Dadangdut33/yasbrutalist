pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "../../shell/BrutShell/Model.js" as Model
import "../../shell/BrutShell/NetworkLog.js" as Log

// Neo-brutalist live Network Traffic monitor widget using native Yasb NetworkTrafficMonitor.
Item {
    id: root

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Look look: Look {
        theme: root.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    readonly property QtObject settings: QtObject {
        property int updateInterval: 1500
        property bool unitBits: false
        property bool hideWhenIdle: false
        property bool showIcon: true
        property bool showUpload: true
        property bool consistentWidth: false
        property int minWidth: 148
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.text
        property string downloadColor: ""
        property string uploadColor: ""
    }

    readonly property color resolvedDownloadColor: settings.downloadColor
        ? Model.resolvedColor(Skin.current, settings.downloadColor, "text")
        : settings.textColor
    readonly property color resolvedUploadColor: settings.uploadColor
        ? Model.resolvedColor(Skin.current, settings.uploadColor, "text")
        : settings.textColor

    property var downSamples: []
    property var upSamples: []
    property real peakDown: 1024
    property real peakUp: 1024

    NetworkTrafficMonitor {
        id: monitor
        interfaceName: "auto"
        updateInterval: root.settings.updateInterval
        onDataChanged: root.recordSample()
    }

    function recordSample() {
        const d = Math.max(0, Number(monitor.data?.downloadRate) || 0)
        const u = Math.max(0, Number(monitor.data?.uploadRate) || 0)
        const nextD = downSamples.concat([d]).slice(-36)
        const nextU = upSamples.concat([u]).slice(-36)
        downSamples = nextD
        upSamples = nextU
        peakDown = Math.max(1024, ...nextD)
        peakUp = Math.max(1024, ...nextU)
    }

    readonly property list<real> downPercentHistory: {
        const scale = Math.max(1024, peakDown)
        return downSamples.map(v => Math.max(0, Math.min(100, (v / scale) * 100)))
    }
    readonly property list<real> upPercentHistory: {
        const scale = Math.max(1024, peakUp)
        return upSamples.map(v => Math.max(0, Math.min(100, (v / scale) * 100)))
    }

    readonly property real downRate: Math.max(0, Number(monitor.data?.downloadRate) || 0)
    readonly property real upRate: Math.max(0, Number(monitor.data?.uploadRate) || 0)
    readonly property bool isIdle: downRate < 1000 && upRate < 1000
    readonly property bool shown: !settings.hideWhenIdle || !isIdle

    function formatSpeed(bytesPerSec, compact) {
        const bits = root.settings.unitBits
        const base = bits ? 1000 : 1024
        const units = bits
            ? (compact ? ["b", "K", "M", "G"] : ["bps", "Kbps", "Mbps", "Gbps"])
            : (compact ? ["B", "K", "M", "G"] : ["B/s", "KB/s", "MB/s", "GB/s"])
        let v = Math.max(0, Number(bytesPerSec) || 0) * (bits ? 8 : 1)
        let i = 0
        while (v >= base && i < units.length - 1) { v /= base; ++i }
        const num = v === 0 ? "0" : (v >= (compact ? 10 : 100) || i === 0 ? v.toFixed(0) : v.toFixed(1))
        return compact ? (num + units[i]) : (num + " " + units[i])
    }

    function formatTotal(bytes) {
        const units = ["B", "KB", "MB", "GB", "TB"]
        let v = Math.max(0, Number(bytes) || 0)
        let i = 0
        while (v >= 1000 && i < units.length - 1) { v /= 1000; ++i }
        return (i === 0 ? Math.floor(v) : v.toFixed(1)) + " " + units[i]
    }

    readonly property bool popupOpen: popup.visible

    function placePopup() {
        Shell.placePopup(popup, root, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        placePopup()
        popup.open()
        Qt.callLater(() => { if (popup.visible) root.placePopup() })
    }

    Component.onCompleted: recordSample()
    Component.onDestruction: popup.hide()

    readonly property int vertInnerWidth: Math.max(10, Math.min(34, (bar.chipCrossSize ?? bar.width) - 2 * (bar.chipOutline ?? 2) - 4))
    readonly property int horizSlotWidth: settings.consistentWidth
        ? Math.max(54, Math.floor((Math.max(80, settings.minWidth) - (settings.showIcon ? settings.iconSize + 8 : 0) - 8) / (settings.showUpload ? 2 : 1)))
        : 0
    implicitWidth: shown
        ? (root.bar.vertical ? vertInnerWidth
            : (settings.consistentWidth ? Math.max(settings.minWidth, horizContent.implicitWidth) : horizContent.implicitWidth))
        : 0
    implicitHeight: shown ? (root.bar.vertical ? vertContent.implicitHeight : horizContent.implicitHeight) : 0
    visible: shown
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Network traffic · Down " + formatSpeed(downRate, false) + ", Up " + formatSpeed(upRate, false)
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    Row {
        id: horizContent
        visible: !root.bar.vertical
        anchors.centerIn: parent
        spacing: 6

        Text {
            objectName: "net-horiz-icon"
            visible: root.settings.showIcon
            anchors.verticalCenter: parent.verticalCenter
            text: "\ueda3"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }

        Text {
            objectName: "net-down-text"
            anchors.verticalCenter: parent.verticalCenter
            width: root.settings.consistentWidth ? root.horizSlotWidth : implicitWidth
            horizontalAlignment: root.settings.consistentWidth ? Text.AlignRight : Text.AlignLeft
            elide: Text.ElideRight
            text: "↓" + root.formatSpeed(root.downRate, false)
            font: root.theme.bar.font
            color: root.resolvedDownloadColor
        }

        Text {
            objectName: "net-up-text"
            visible: root.settings.showUpload
            anchors.verticalCenter: parent.verticalCenter
            width: root.settings.consistentWidth ? root.horizSlotWidth : implicitWidth
            horizontalAlignment: root.settings.consistentWidth ? Text.AlignRight : Text.AlignLeft
            elide: Text.ElideRight
            text: "↑" + root.formatSpeed(root.upRate, false)
            font: root.theme.bar.font
            color: root.resolvedUploadColor
            opacity: root.settings.uploadColor ? 1 : 0.85
        }
    }

    // Give the direction its own line when icons are on; hide arrows in No-Icon mode for a crisp stacked readout.
    component Rate: Column {
        id: rate
        required property string arrow
        required property real speed
        required property string direction
        readonly property color rateColor: rate.direction === "up" ? root.resolvedUploadColor : root.resolvedDownloadColor
        width: vertContent.width
        Text {
            visible: root.settings.showIcon
            width: rate.width
            horizontalAlignment: Text.AlignHCenter
            text: rate.arrow
            font.family: "Segoe UI Symbol"
            font.pixelSize: 12
            font.bold: true
            color: rate.rateColor
        }
        Text {
            objectName: "net-rate-" + rate.direction
            width: rate.width
            horizontalAlignment: Text.AlignHCenter
            text: root.formatSpeed(rate.speed, true)
            font.family: root.settings.showIcon ? "Segoe UI" : "Cascadia Mono"
            font.pixelSize: root.settings.showIcon ? 11 : 10
            font.weight: Font.Bold
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 7
            scale: Math.min(1, width / Math.max(1, contentWidth))
            color: rate.rateColor
            opacity: !root.settings.showIcon && rate.direction === "up" && !root.settings.uploadColor ? 0.78 : 1
        }
    }

    Column {
        id: vertContent
        objectName: "net-vertical-content"
        visible: root.bar.vertical
        anchors.centerIn: parent
        width: root.vertInnerWidth
        spacing: root.settings.showIcon ? 2 : 1

        Rate { direction: "down"; arrow: "↓"; speed: root.downRate }
        Rectangle {
            visible: root.settings.showUpload && root.settings.showIcon
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 4
            height: 1
            color: root.settings.textColor
            opacity: 0.35
        }
        Rate { visible: root.settings.showUpload; direction: "up"; arrow: "↑"; speed: root.upRate }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.togglePopup()
    }

    MotionPopup {
        id: popup
        objectName: "traffic-popup"
        title: "Network traffic"
        anchor: root
        theme: root.theme
        backdropItem: card.backdropTarget
        width: 368 + (Skin.popupConnected ? 0 : root.look.shadow)
        height: card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow)
        onHeightChanged: if (visible) root.placePopup()
        onVisibleChanged: if (visible) Qt.callLater(() => { if (popup.visible) root.placePopup() })

        Card {
            id: card
            width: 368
            height: implicitHeight
            look: root.look
            attachEdge: root.bar.edge
            spacing: 12

            Item {
                width: parent.width; height: 30
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - resetButton.width - 8
                    Text { text: "Network traffic"; font: root.look.titleFont; color: root.look.text }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: (monitor.data?.profileName || monitor.data?.adapterName || "Active interface")
                            + (monitor.data?.ipAddress ? ("  ·  " + monitor.data.ipAddress) : "")
                        font: root.look.smallFont; color: root.look.secondary
                    }
                }
                Raised {
                    id: resetButton; objectName: "traffic-reset"
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    look: root.look; height: 28; label: "Reset"
                    fill: root.look.face
                    onClicked: {
                        monitor.reset()
                        root.downSamples = []
                        root.upSamples = []
                        root.peakDown = 1024
                        root.peakUp = 1024
                    }
                }
            }

            // Live speed cards
            Row {
                width: parent.width; spacing: 10
                Rectangle {
                    width: (parent.width - 10) / 2; height: 68; radius: 10
                    color: root.look.sky; border.width: 2; border.color: root.look.ink
                    Column {
                        x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Text { text: "DOWNLOAD"; font: root.look.smallFont; color: Skin.readable(parent.parent.color) }
                        Text { text: root.formatSpeed(root.downRate, false); font: root.look.titleFont; color: Skin.readable(parent.parent.color) }
                    }
                }
                Rectangle {
                    width: (parent.width - 10) / 2; height: 68; radius: 10
                    color: root.look.purple; border.width: 2; border.color: root.look.ink
                    Column {
                        x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Text { text: "UPLOAD"; font: root.look.smallFont; color: Skin.readable(parent.parent.color) }
                        Text { text: root.formatSpeed(root.upRate, false); font: root.look.titleFont; color: Skin.readable(parent.parent.color) }
                    }
                }
            }

            // Download history graph
            Column {
                width: parent.width; spacing: 4
                Item {
                    width: parent.width; height: 18
                    Text { text: "Download history"; font: root.look.smallFont; color: root.look.secondary }
                    Text {
                        anchors.right: parent.right
                        text: "Peak " + root.formatSpeed(root.peakDown, false)
                        font: root.look.smallFont; color: root.look.tertiary
                    }
                }
                Graph {
                    width: parent.width; implicitHeight: 62
                    look: root.look
                    fill: root.look.sky
                    grid: true
                    history: root.downPercentHistory
                }
            }

            // Upload history graph
            Column {
                width: parent.width; spacing: 4
                Item {
                    width: parent.width; height: 18
                    Text { text: "Upload history"; font: root.look.smallFont; color: root.look.secondary }
                    Text {
                        anchors.right: parent.right
                        text: "Peak " + root.formatSpeed(root.peakUp, false)
                        font: root.look.smallFont; color: root.look.tertiary
                    }
                }
                Graph {
                    width: parent.width; implicitHeight: 54
                    look: root.look
                    fill: root.look.purple
                    grid: true
                    history: root.upPercentHistory
                }
            }

            // 7-day adapter usage card with labeled daily bars & hover breakdown
            Rectangle {
                id: weekly
                width: parent.width
                height: 112
                radius: 10
                color: root.look.inset
                border.width: 2
                border.color: root.look.ink
                property int hoveredDay: -1
                readonly property var report: popup.visible ? Log.period(Log.nativeRows(monitor.history?.daily), Date.now(), 7) : null
                readonly property var buckets: report?.buckets ?? []
                readonly property bool hasData: buckets.some(b => b.samples)
                readonly property var activeDay: hoveredDay >= 0 && hoveredDay < buckets.length ? buckets[hoveredDay] : null
                readonly property real scaleMax: Math.max(1, report?.max ?? 1)

                Item {
                    id: weeklyHead
                    x: 12; y: 9; width: parent.width - 24; height: 32
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - historyBtn.width - 8
                        spacing: 1
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: weekly.activeDay
                                ? (Qt.formatDateTime(new Date(weekly.activeDay.stamp), "ddd, d MMM") + "  ·  " + (weekly.activeDay.samples ? Log.size(weekly.activeDay.down + weekly.activeDay.up) : "No data"))
                                : ("Last 7 days  ·  " + (weekly.hasData ? Log.size((weekly.report?.down ?? 0) + (weekly.report?.up ?? 0)) : "No data"))
                            color: root.look.text; font: root.look.strongFont
                        }
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: weekly.activeDay
                                ? (weekly.activeDay.samples ? ("↓ " + Log.size(weekly.activeDay.down) + "   ↑ " + Log.size(weekly.activeDay.up)) : "Hover bars to inspect each day")
                                : (weekly.hasData ? ("↓ " + Log.size(weekly.report?.down ?? 0) + "   ↑ " + Log.size(weekly.report?.up ?? 0) + "   ·   Active adapter") : "Daily totals reported by this adapter")
                            color: root.look.secondary; font: root.look.smallFont
                        }
                    }
                    Raised {
                        id: historyBtn
                        objectName: "traffic-history"; label: "History →"; look: root.look; height: 28; fill: root.look.yellow
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        onClicked: { popup.close(); Shell.openSettingsPage(19) }
                    }
                }

                Row {
                    id: spark
                    x: 12; y: 47
                    width: parent.width - 24
                    height: 54
                    spacing: 6
                    Repeater {
                        model: weekly.buckets
                        delegate: Item {
                            id: dayBar
                            required property var modelData
                            required property int index
                            readonly property real total: modelData.down + modelData.up
                            readonly property real barH: Math.max(3, Math.round(36 * total / weekly.scaleMax))
                            readonly property real downH: total > 0 ? Math.round(barH * modelData.down / total) : 0
                            readonly property real upH: Math.max(0, barH - downH)
                            readonly property bool isHover: weekly.hoveredDay === index
                            width: (spark.width - 6 * 6) / 7
                            height: spark.height

                            Rectangle {
                                anchors.fill: parent
                                radius: 5
                                color: dayBar.isHover ? Qt.alpha(root.look.text, 0.1) : "transparent"
                            }
                            Item {
                                anchors { horizontalCenter: parent.horizontalCenter; bottom: dayLbl.top; bottomMargin: 3 }
                                width: Math.max(12, parent.width - 8)
                                height: 36
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: dayBar.modelData.samples ? dayBar.barH : 3
                                    radius: 3
                                    color: dayBar.modelData.samples ? root.look.sky : Qt.alpha(root.look.text, 0.16)
                                    border.width: dayBar.modelData.samples ? 1 : 0
                                    border.color: root.look.ink
                                    clip: true
                                    Rectangle {
                                        visible: dayBar.modelData.samples && dayBar.upH >= 2
                                        anchors { top: parent.top; left: parent.left; right: parent.right }
                                        height: dayBar.upH
                                        color: root.look.purple
                                    }
                                }
                            }
                            Text {
                                id: dayLbl
                                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                                text: Qt.formatDateTime(new Date(dayBar.modelData.stamp), "ddd").slice(0, 2)
                                font.family: "Segoe UI"; font.pixelSize: 9
                                font.weight: dayBar.isHover || dayBar.index === 6 ? Font.Black : Font.DemiBold
                                color: dayBar.isHover || dayBar.index === 6 ? root.look.text : root.look.secondary
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                onEntered: weekly.hoveredDay = dayBar.index
                                onExited: if (weekly.hoveredDay === dayBar.index) weekly.hoveredDay = -1
                            }
                        }
                    }
                }
            }
            // Session totals
            Rectangle {
                width: parent.width; height: 48; radius: 10
                color: root.look.inset; border.width: 2; border.color: root.look.ink
                Row {
                    anchors.centerIn: parent; spacing: 22
                    Text {
                        text: "Session ↓ " + root.formatTotal(monitor.data?.sessionDownloaded)
                        font: root.look.strongFont; color: root.look.text
                    }
                    Text {
                        text: "↑ " + root.formatTotal(monitor.data?.sessionUploaded)
                        font: root.look.strongFont; color: root.look.text
                    }
                }
            }
        }
    }
}
