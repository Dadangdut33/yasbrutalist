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

    readonly property int vertInnerWidth: Math.max(20, Math.min(34, (root.bar.width || 44) - 12))
    readonly property int horizSlotWidth: settings.consistentWidth
        ? Math.max(54, Math.floor((Math.max(80, settings.minWidth) - settings.iconSize - 16) / (settings.showUpload ? 2 : 1)))
        : 0
    implicitWidth: shown
        ? (root.bar.vertical ? vertContent.implicitWidth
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

    // Crisp vertical stacked readout with fluent network badge + centered tabular values (zero edge clipping).
    Column {
        id: vertContent
        objectName: "net-vertical-content"
        visible: root.bar.vertical
        anchors.centerIn: parent
        width: root.vertInnerWidth
        spacing: 3

        Text {
            objectName: "net-vertical-icon"
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "\ueda3"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: Math.max(12, Math.min(15, root.settings.iconSize))
            color: root.settings.textColor
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "↓" + root.formatSpeed(root.downRate, true)
            font.family: "Cascadia Mono"
            font.pixelSize: 10
            font.weight: Font.Bold
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 7
            color: root.settings.textColor
        }

        Rectangle {
            visible: root.settings.showUpload
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(12, parent.width - 6)
            height: 1
            color: root.settings.textColor
            opacity: 0.35
        }

        Text {
            visible: root.settings.showUpload
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "↑" + root.formatSpeed(root.upRate, true)
            font.family: "Cascadia Mono"
            font.pixelSize: 10
            font.weight: Font.Bold
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 7
            color: root.settings.textColor
            opacity: 0.9
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.togglePopup()
    }

    BackdropPopup {
        id: popup
        objectName: "traffic-popup"
        title: "Network traffic"
        anchor: root
        theme: root.theme
        backdropItem: card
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
                    Text { text: "Network traffic"; font: root.look.titleFont; color: root.look.text }
                    Text {
                        text: (monitor.data?.profileName || monitor.data?.adapterName || "Active interface")
                            + (monitor.data?.ipAddress ? ("  ·  " + monitor.data.ipAddress) : "")
                        font: root.look.smallFont; color: root.look.secondary
                    }
                }
                Raised {
                    objectName: "traffic-reset"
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
                        Text { text: "DOWNLOAD"; font: root.look.smallFont; color: root.look.onFill }
                        Text { text: root.formatSpeed(root.downRate, false); font: root.look.titleFont; color: root.look.onFill }
                    }
                }
                Rectangle {
                    width: (parent.width - 10) / 2; height: 68; radius: 10
                    color: root.look.purple; border.width: 2; border.color: root.look.ink
                    Column {
                        x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Text { text: "UPLOAD"; font: root.look.smallFont; color: root.look.onFill }
                        Text { text: root.formatSpeed(root.upRate, false); font: root.look.titleFont; color: root.look.onFill }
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
