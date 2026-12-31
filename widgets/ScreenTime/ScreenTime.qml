pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Yasb.Bar
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"
import "../BrutShell/Activity.js" as Activity

// Neo-brutalist Screen Time bar widget:
// - Circular daily-limit gauge ring wrapping a crisp hourglass glyph
// - Horizontal label mode pairs bold duration with a clean micro daily-limit fill bar directly below
// - Icon-only / vertical mode collapses cleanly to just the 20x20 limit gauge with ZERO leftover space
Item {
    id: chip
    required property BarBase bar
    readonly property string heading: "Screen time"
    readonly property QtObject settings: QtObject {
        property bool showLabel: true
        property bool hideWhenIdle: false
        property color textColor: chip.kit.text
    }
    readonly property Look kit: Look {
        theme: chip.bar.theme
        titleFont.family: "Segoe UI"; titleFont.weight: Font.Bold
        strongFont.family: "Segoe UI"; strongFont.pixelSize: 14
        smallFont.family: "Segoe UI"; smallFont.pixelSize: 12
    }
    readonly property var log: Shell.screenTime
    readonly property alias popupOpen: popup.visible
    readonly property bool showText: settings.showLabel && !bar.vertical
    readonly property real progress: Math.max(0, Math.min(1, log.today / Math.max(1, log.goal)))
    readonly property bool overLimit: log.today >= log.goal && log.policy.enabled
    readonly property color gaugeAccent: !log.policy.enabled ? Qt.alpha(settings.textColor, 0.45)
        : overLimit ? (Skin.isDark ? kit.coral : "#B91C1C")
        : progress >= 0.8 ? (Skin.isDark ? kit.yellow : "#B45309")
        : settings.textColor
    readonly property string timeText: log.policy.enabled ? Activity.duration(log.today) : "Off"
    readonly property bool shown: !settings.hideWhenIdle || log.status === "Active"

    visible: shown || popupOpen
    implicitWidth: shown || popupOpen ? barContent.implicitWidth : 0
    implicitHeight: shown || popupOpen ? barContent.implicitHeight : 0
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Screen time " + timeText
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()
    Component.onDestruction: popup.hide()

    function togglePopup() {
        if (popup.visible) { popup.close(); return }
        Shell.placePopup(popup, chip, bar, "center")
        popup.open()
    }
    function closePopup() { popup.close() }

    Item {
        id: barContent
        anchors.centerIn: parent
        implicitWidth: chip.showText ? (ringBox.width + 6 + labelCol.implicitWidth) : ringBox.width
        implicitHeight: Math.max(ringBox.height, chip.showText ? labelCol.implicitHeight : 0)
        width: implicitWidth
        height: implicitHeight

        // Circular daily-limit gauge ring + hourglass glyph
        Item {
            id: ringBox
            x: 0
            anchors.verticalCenter: parent.verticalCenter
            width: 20; height: 20

            Canvas {
                id: limitRing
                anchors.fill: parent
                readonly property real pct: chip.progress
                readonly property color arcCol: chip.gaugeAccent
                readonly property color trackCol: Qt.alpha(chip.settings.textColor, 0.24)
                onPctChanged: requestPaint()
                onArcColChanged: requestPaint()
                onTrackColChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    const cx = width / 2, cy = height / 2, r = Math.min(cx, cy) - 2
                    ctx.lineWidth = 2.6
                    ctx.lineCap = "round"
                    ctx.beginPath()
                    ctx.arc(cx, cy, r, 0, Math.PI * 2)
                    ctx.strokeStyle = trackCol
                    ctx.stroke()
                    if (pct > 0.005) {
                        ctx.beginPath()
                        ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * pct)
                        ctx.strokeStyle = arcCol
                        ctx.stroke()
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                text: "\ue916"
                font.family: chip.kit.iconFont.family
                font.pixelSize: 10
                color: chip.settings.textColor
            }
        }

        // Bold time + sleek micro daily-limit fill bar directly below (no confusing floating dot)
        Column {
            id: labelCol
            visible: chip.showText
            x: ringBox.width + 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                id: durTxt
                text: chip.timeText
                textFormat: Text.PlainText
                font.family: chip.bar.theme.bar.font.family
                font.pixelSize: Math.max(11, (chip.bar.theme.bar.font.pixelSize || 12))
                font.weight: Font.Black
                color: chip.settings.textColor
            }

            Rectangle {
                width: Math.max(26, durTxt.implicitWidth)
                height: 3.5
                radius: 2
                color: Qt.alpha(chip.settings.textColor, 0.22)
                Rectangle {
                    height: parent.height
                    radius: 2
                    width: chip.log.policy.enabled ? Math.max(3, Math.round(parent.width * chip.progress)) : 0
                    color: chip.gaugeAccent
                }
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: chip.togglePopup()
        ToolTip.visible: containsMouse && !chip.popupOpen
        ToolTip.delay: 420
        ToolTip.text: chip.log.policy.enabled
            ? ("Screen time: " + Activity.durationLong(chip.log.today) + " / " + chip.log.policy.goal + "h daily limit")
            : "Screen time tracking is paused"
    }

    MotionPopup {
        id: popup
        objectName: "screentime-popup"
        title: chip.heading
        anchor: chip
        theme: chip.bar.theme
        backdropItem: panel.backdropTarget
        width: Math.min(432, (chip.bar.screen?.width ?? 900) - (chip.bar.vertical ? chip.bar.width : 0) - 40) + (Skin.popupConnected ? 0 : chip.kit.shadow)
        height: panel.implicitHeight + (Skin.popupConnected ? 0 : chip.kit.shadow)
        onHeightChanged: if (visible) Shell.placePopup(popup, chip, chip.bar, "center")

        Card {
            id: panel
            width: popup.width - (Skin.popupConnected ? 0 : chip.kit.shadow)
            look: chip.kit
            spacing: 12
            attachEdge: chip.bar.edge

            UsageSummary {
                width: parent.width
                kit: chip.kit
                onManage: { chip.closePopup(); Shell.openSettingsPage(20) }
            }
        }
    }
}
