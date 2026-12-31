pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"
import "../BrutShell/NetworkLog.js" as Log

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
        property bool showUpload: true
        property bool consistentWidth: false
        property int minWidth: 148
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.text
    }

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
        ? Math.max(54, Math.floor((Math.max(80, settings.minWidth) - settings.iconSize - 16) / (settings.showUpload ? 2 : 1)))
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
            color: root.settings.textColor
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
            color: root.settings.textColor
            opacity: 0.85
        }
    }

    // Give the direction its own line so the rate stays inside the painted chip.
    component Rate: Column {
        id: rate
        required property string arrow
        required property real speed
        required property string direction
        width: vertContent.width
        Text {
            width: rate.width
            horizontalAlignment: Text.AlignHCenter
            text: rate.arrow
            font.family: "Segoe UI Symbol"
            font.pixelSize: 12
            font.bold: true
            color: root.settings.textColor
        }
        Text {
            objectName: "net-rate-" + rate.direction
            width: rate.width
            horizontalAlignment: Text.AlignHCenter
            text: root.formatSpeed(rate.speed, true)
            font.family: "Segoe UI"
            font.pixelSize: 11
            font.weight: Font.Bold
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 7
            scale: Math.min(1, width / Math.max(1, contentWidth))
            color: root.settings.textColor
        }
    }

    Column {
        id: vertContent
        objectName: "net-vertical-content"
        visible: root.bar.vertical
        anchors.centerIn: parent
        width: root.vertInnerWidth
        spacing: 2

        Rate { direction: "down"; arrow: "↓"; speed: root.downRate }
        Rectangle {
            visible: root.settings.showUpload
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

            Item {
                id: weekly
                width: parent.width; height: 48
                readonly property var report: popup.visible ? Log.period(Log.nativeRows(monitor.history?.daily), Date.now(), 7) : null
                Row {
                    id: spark
                    spacing: 3; anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: weekly.report?.buckets ?? []
                        delegate: Item {
                            required property var modelData
                            width: 7; height: 34
                            Rectangle {
                                width: parent.width; height: Math.max(2, parent.height * (modelData.down + modelData.up) / (weekly.report?.max ?? 1))
                                anchors.bottom: parent.bottom; radius: 2
                                color: modelData.samples ? root.look.sky : root.look.inset
                            }
                        }
                    }
                }
                Column {
                    anchors.left: spark.right; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    Text { text: "Adapter · 7 days"; color: root.look.secondary; font: root.look.smallFont }
                    Text {
                        text: weekly.report?.buckets.some(b => b.samples) ? Log.size(weekly.report.down + weekly.report.up) : "No samples"
                        color: root.look.text; font: root.look.strongFont
                    }
                }
                Raised {
                    objectName: "traffic-history"; label: "History →"; look: root.look; fill: root.look.yellow
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    onClicked: { popup.close(); Shell.openSettingsPage(19) }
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
