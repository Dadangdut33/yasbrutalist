pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../BrutKit"
import "../BrutSkin"
import "Activity.js" as Activity
import "NetworkLog.js" as Traffic

Column {
    id: summary
    required property Look kit
    property bool network: false
    property bool detailsButton: true
    signal manage()
    readonly property bool compact: width < 470
    readonly property var clock: Shell.screenTime
    readonly property var log: Shell.networkLog
    property int span: 7
    property int selected: -1
    property int hovering: -1
    property string editingTimerApp: ""
    readonly property int focusDay: hovering >= 0 ? hovering : selected
    readonly property var days: network ? Traffic.period(log.samples(), log.now, span).buckets : clock.days.slice(-span)
    readonly property int activeIndex: focusDay >= 0 && focusDay < days.length ? focusDay : Math.max(0, days.length - 1)
    readonly property var today: days[days.length - 1]
    readonly property var current: days[activeIndex] ?? today
    readonly property real ceiling: Math.max(1, ...days.map(day => total(day)))
    readonly property real progress: Math.min(1, clock.today / Math.max(1, clock.goal))
    readonly property string stateText: network
        ? (log.recording ? "Recording" : "Paused")
        : (clock.status === "Active" && clock.activeAppName ? ("Active · " + clock.activeAppName) : clock.status)
    readonly property var dayApps: network ? [] : Activity.appsForDay(clock.apps, current.stamp, clock.timers)
    readonly property var appPalette: [kit.teal, kit.sky, kit.pink, kit.yellow, kit.purple, kit.coral, kit.orange, kit.green]

    function total(day) { return network ? day.down + day.up : day.ms }
    function amount(day) { return network ? Traffic.size(total(day)) : Activity.duration(day.ms) }
    function appInitials(name) {
        const clean = String(name || "?").trim()
        const words = clean.split(/[\s\-_]+/).filter(Boolean)
        if (words.length >= 2) return (words[0][0] + words[1][0]).toUpperCase()
        return clean.slice(0, 2).toUpperCase()
    }
    function stepDay(delta) {
        const cur = selected >= 0 ? selected : (days.length - 1)
        const next = Math.max(0, Math.min(days.length - 1, cur + delta))
        selected = next === days.length - 1 ? -1 : next
        hovering = -1
        editingTimerApp = ""
    }
    function fmtTimer(mins) {
        if (!mins) return "Off"
        if (mins < 60) return mins + "m"
        const h = Math.floor(mins / 60), m = mins % 60
        return m ? (h + "h " + m + "m") : (h + "h")
    }

    spacing: 12
    component LabelText: Text {
        font: summary.kit.smallFont; color: summary.kit.secondary
        elide: Text.ElideRight
    }

    // Header
    Row {
        width: parent.width; spacing: 8
        Text {
            width: Math.max(80, parent.width - controls.width - 8); anchors.verticalCenter: parent.verticalCenter
            font: summary.kit.titleFont; color: summary.kit.text; elide: Text.ElideRight
            text: summary.network ? "Network history" : summary.compact ? "Screen time" : "Digital wellbeing"
        }
        Row {
            id: controls; spacing: 6
            Rectangle {
                width: Math.min(180, statusText.implicitWidth + 18); height: 28; radius: 6
                color: (summary.stateText === "Recording" || summary.stateText.startsWith("Active")) ? summary.kit.green : summary.kit.inset
                border.width: 1; border.color: summary.kit.ink
                LabelText {
                    id: statusText; anchors { centerIn: parent }
                    width: Math.min(implicitWidth, parent.width - 14)
                    text: summary.stateText
                    color: Skin.readable(parent.color, summary.kit.text)
                }
            }
            Raised {
                visible: summary.detailsButton
                height: 28; look: summary.kit; label: summary.compact ? "Open" : "View settings"
                objectName: "usage-settings"; fill: summary.kit.yellow
                onClicked: summary.manage()
            }
        }
    }

    // Hero metric cards
    Row {
        width: parent.width; spacing: 10
        Repeater {
            model: summary.compact ? 2 : 3
            delegate: Rectangle {
                id: metric
                required property int index
                width: (summary.width - (summary.compact ? 10 : 20)) / (summary.compact ? 2 : 3)
                height: 74; radius: 9; border.width: 2; border.color: summary.kit.ink
                color: [summary.network ? summary.kit.sky : summary.kit.teal, summary.kit.inset, summary.kit.purple][index]
                readonly property color ink: Skin.readable(color, index === 1 ? summary.kit.text : summary.kit.onFill)
                Column {
                    anchors.verticalCenter: parent.verticalCenter; x: 12; spacing: 3; width: parent.width - 24
                    LabelText {
                        width: parent.width; color: metric.ink
                        text: (summary.network ? ["Today", "Downloaded", "Uploaded"] : ["Today", "Current session", "Yesterday"])[metric.index]
                    }
                    Text {
                        width: parent.width; color: metric.ink
                        font.family: "Segoe UI"; font.pixelSize: 21; font.weight: Font.Black
                        minimumPixelSize: 13; fontSizeMode: Text.HorizontalFit
                        text: metric.index === 0 ? summary.amount(summary.today) : summary.network
                            ? Traffic.size(metric.index === 1 ? summary.today.down : summary.today.up)
                            : Activity.duration(metric.index === 1 ? summary.clock.session : summary.clock.days[28].ms)
                    }
                }
            }
        }
    }

    // Daily goal bar
    Column {
        visible: !summary.network; width: parent.width; spacing: 6
        Item {
            width: parent.width; height: 18
            LabelText { text: "Daily goal  ·  " + summary.clock.policy.goal + "h" }
            LabelText {
                anchors.right: parent.right
                text: summary.clock.today > summary.clock.goal
                    ? Activity.duration(summary.clock.today - summary.clock.goal) + " over goal"
                    : Activity.duration(summary.clock.goal - summary.clock.today) + " left"
            }
        }
        Rectangle {
            width: parent.width; height: 10; radius: 5; color: summary.kit.inset
            border.width: 1; border.color: summary.kit.ink
            Rectangle {
                height: parent.height - 2; y: 1; x: 1; radius: 4
                width: Math.max(0, summary.progress * (parent.width - 2))
                color: summary.progress >= 1 ? summary.kit.coral : summary.progress >= 0.8 ? summary.kit.yellow : summary.kit.teal
            }
        }
    }

    // 7-day / 30-day chart card with Y-axis guide lines
    Rectangle {
        width: parent.width; height: summary.compact ? 160 : 190
        color: summary.kit.inset; radius: 10; border.color: summary.kit.ink; border.width: 2
        Row {
            id: ranges; anchors { top: parent.top; right: parent.right; margins: 12 } spacing: 6
            Repeater {
                model: summary.compact ? [7] : [7, 30]
                delegate: Raised {
                    required property int modelData
                    objectName: "usage-days-" + modelData; look: summary.kit; height: 26
                    label: modelData + " days"; fill: summary.span === modelData ? summary.kit.yellow : summary.kit.face
                    onClicked: { summary.selected = -1; summary.hovering = -1; summary.span = modelData }
                }
            }
        }
        LabelText {
            x: 14; y: 15; width: Math.max(80, ranges.x - 22)
            text: Qt.formatDateTime(new Date(summary.current.stamp), "ddd, d MMM") + "   "
                + (summary.network ? summary.amount(summary.current) : Activity.durationLong(summary.current.ms))
                + (summary.network ? "      ↓ " + Traffic.size(summary.current.down) + "   ↑ " + Traffic.size(summary.current.up) : "")
            font: summary.kit.strongFont; color: summary.kit.text
        }
        LabelText {
            anchors.centerIn: parent
            visible: !plot.visible
            text: summary.network ? "No transfers saved for these days" : "No active time recorded for these days"
        }
        Item {
            id: plot
            visible: summary.ceiling > 1
            anchors { fill: parent; leftMargin: 12; rightMargin: summary.network ? 12 : 48; topMargin: 52; bottomMargin: 30 }

            // Subtle horizontal guide lines + right-hand hour scale for Wellbeing (like Android Digital Wellbeing)
            Repeater {
                model: summary.network ? 0 : 3
                delegate: Item {
                    required property int index
                    readonly property real frac: index / 2.0
                    y: Math.round(plot.height * (1 - frac))
                    width: plot.width + 42; height: 1
                    Rectangle { width: plot.width; height: 1; color: Qt.alpha(summary.kit.text, 0.12) }
                    Text {
                        x: plot.width + 6; y: -7
                        text: frac === 0 ? "0h" : Activity.duration(summary.ceiling * frac)
                        font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Bold
                        color: summary.kit.secondary
                    }
                }
            }

            Repeater {
                model: summary.days.length
                delegate: AbstractButton {
                    id: bin
                    required property int index
                    readonly property var point: summary.days[index]
                    readonly property bool highlight: point === summary.current || visualFocus
                    width: plot.width / summary.days.length; height: plot.height
                    x: width * index; padding: 0; hoverEnabled: true
                    Accessible.name: point ? Qt.formatDateTime(new Date(point.stamp), "d MMM") + " " + summary.amount(point) : ""
                    onHoveredChanged: {
                        if (hovered) summary.hovering = index
                        else if (summary.hovering === index) summary.hovering = -1
                    }
                    onClicked: summary.selected = summary.selected === index ? -1 : index
                    onVisualFocusChanged: if (visualFocus) summary.selected = index
                    background: Rectangle { radius: 5; color: bin.highlight ? Qt.alpha(summary.kit.text, 0.09) : "transparent" }
                    contentItem: Item {
                        Rectangle {
                            anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.max(3, Math.min(parent.width - 6, 44))
                            height: Math.max(3, bin.point ? plot.height * summary.total(bin.point) / summary.ceiling : 0)
                            radius: Math.min(5, height / 2)
                            color: bin.highlight ? summary.kit.yellow : summary.network ? summary.kit.sky : summary.kit.teal
                            border.width: height > 4 ? 1.5 : 0; border.color: summary.kit.ink
                        }
                        LabelText {
                            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height + 5
                            visible: summary.span === 7 || bin.index % 3 === 0
                            text: bin.point ? Qt.formatDateTime(new Date(bin.point.stamp), summary.span === 7 ? "ddd" : "d") : ""
                            color: bin.highlight ? summary.kit.text : summary.kit.secondary
                        }
                    }
                }
            }
        }
    }

    // Android-style Day Switcher + Per-App Activity Breakdown (Digital Wellbeing only)
    Column {
        id: appBreakdown
        objectName: "wellbeing-app-breakdown"
        visible: !summary.network
        width: parent.width
        spacing: 10

        // Day selector (<  Thu, Dec 31  >)
        Item {
            width: parent.width; height: 30
            Raised {
                objectName: "wellbeing-prev-day"
                look: summary.kit; width: 30; height: 28; label: "‹"
                enabled: summary.activeIndex > 0
                onClicked: summary.stepDay(-1)
            }
            Text {
                anchors.centerIn: parent
                text: (summary.activeIndex === summary.days.length - 1 ? "Today · " : "")
                    + Qt.formatDateTime(new Date(summary.current.stamp), "ddd, MMM d")
                    + "  (" + summary.dayApps.length + (summary.dayApps.length === 1 ? " app)" : " apps)")
                font: summary.kit.strongFont; color: summary.kit.text
            }
            Raised {
                objectName: "wellbeing-next-day"
                anchors.right: parent.right
                look: summary.kit; width: 30; height: 28; label: "›"
                enabled: summary.activeIndex < summary.days.length - 1
                onClicked: summary.stepDay(1)
            }
        }

        // Stacked top-app share bar
        Rectangle {
            visible: summary.dayApps.length > 0
            width: parent.width; height: 12; radius: 6
            color: summary.kit.inset; border.width: 2; border.color: summary.kit.ink
            clip: true
            Row {
                anchors { fill: parent; margins: 1 }
                spacing: 1
                Repeater {
                    model: summary.dayApps.slice(0, 6)
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        height: parent.height
                        width: Math.max(4, Math.floor((parent.width - 5) * modelData.share))
                        color: summary.appPalette[index % summary.appPalette.length]
                    }
                }
            }
        }

        // Empty app list message
        Rectangle {
            visible: summary.dayApps.length === 0
            width: parent.width; height: 58; radius: 10
            color: summary.kit.inset; border.width: 2; border.color: summary.kit.ink
            Text {
                anchors.centerIn: parent; width: parent.width - 24; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                font: summary.kit.smallFont; color: summary.kit.secondary
                text: !summary.clock.policy.trackApps
                    ? "Per-app activity tracking is off. Enable it in Settings → Screen time."
                    : "No app usage recorded for this day yet. Active foreground apps appear automatically."
            }
        }

        // Ranked per-app list with Android-style hourglass daily app timers
        Flickable {
            id: appScroll
            visible: summary.dayApps.length > 0
            width: parent.width
            height: summary.compact ? Math.min(210, appListCol.implicitHeight + 2) : Math.min(280, appListCol.implicitHeight + 2)
            contentWidth: width
            contentHeight: appListCol.implicitHeight + 2
            interactive: contentHeight > height + 1
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            ScrollBar.vertical: BrutScrollBar { look: summary.kit }
            SmoothWheel { flickable: appScroll; step: 84 }

            Column {
                id: appListCol
                width: appScroll.width - (appScroll.interactive ? 10 : 0)
                spacing: 6

                Repeater {
                    model: summary.dayApps.slice(0, 15)
                    delegate: Rectangle {
                        id: appRow
                        required property var modelData
                        required property int index
                        readonly property bool isNow: summary.activeIndex === summary.days.length - 1
                            && summary.clock.activeAppId === modelData.id && summary.clock.status === "Active"
                        readonly property bool timerOpen: summary.editingTimerApp === modelData.id
                        readonly property color badgeColor: summary.appPalette[index % summary.appPalette.length]
                        objectName: "wellbeing-app-" + modelData.id
                        width: appListCol.width
                        height: appInnerCol.implicitHeight + 16
                        radius: 10
                        color: summary.kit.inset
                        border.width: 2
                        border.color: modelData.overLimit ? summary.kit.coral : summary.kit.ink

                        Column {
                            id: appInnerCol
                            x: 10; y: 8
                            width: parent.width - 20
                            spacing: 8

                            Row {
                                width: parent.width; spacing: 10

                                // Neo-brutalist colored app emblem badge
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 34; height: 34; radius: 9
                                    color: appRow.badgeColor
                                    border.width: 2; border.color: summary.kit.ink
                                    Text {
                                        anchors.centerIn: parent
                                        text: summary.appInitials(appRow.modelData.name)
                                        font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                                        color: Skin.readable(appRow.badgeColor, summary.kit.onFill)
                                    }
                                }

                                // App name, duration, share + proportional usage strip
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(80, parent.width - 44 - timerBtn.width - 31)
                                    spacing: 3
                                    Row {
                                        width: parent.width; spacing: 6
                                        Text {
                                            width: Math.min(implicitWidth, parent.width - (nowPill.visible ? 42 : 0))
                                            text: appRow.modelData.name
                                            textFormat: Text.PlainText; elide: Text.ElideRight
                                            font: summary.kit.strongFont; color: summary.kit.text
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Rectangle {
                                            id: nowPill
                                            visible: appRow.isNow
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 34; height: 16; radius: 4
                                            color: summary.kit.green; border.width: 1; border.color: summary.kit.ink
                                            Text {
                                                anchors.centerIn: parent; text: "Now"
                                                font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                                                color: Skin.readable(parent.color, summary.kit.onFill)
                                            }
                                        }
                                    }
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: Activity.durationLong(appRow.modelData.ms)
                                            + "  ·  " + Math.max(1, Math.round(appRow.modelData.share * 100)) + "%"
                                            + (appRow.modelData.timerMin > 0 ? ("  ·  Limit " + summary.fmtTimer(appRow.modelData.timerMin)) : "")
                                        font: summary.kit.smallFont
                                        color: appRow.modelData.overLimit ? (Skin.isDark ? summary.kit.coral : "#B91C1C") : summary.kit.secondary
                                    }
                                    Rectangle {
                                        width: parent.width; height: 5; radius: 3
                                        color: summary.kit.face; border.width: 1; border.color: summary.kit.ink
                                        Rectangle {
                                            x: 1; y: 1; height: parent.height - 2; radius: 2
                                            width: Math.max(4, Math.round((parent.width - 2) * appRow.modelData.share))
                                            color: appRow.modelData.overLimit ? summary.kit.coral : appRow.badgeColor
                                        }
                                    }
                                }

                                // Subtle vertical divider like Android Digital Wellbeing
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 1; height: 26
                                    color: Qt.alpha(summary.kit.text, 0.22)
                                }

                                // Android-style hourglass daily app timer button
                                Raised {
                                    id: timerBtn
                                    objectName: "wellbeing-timer-" + appRow.modelData.id
                                    anchors.verticalCenter: parent.verticalCenter
                                    look: summary.kit; height: 30
                                    glyph: "\ue916"; glyphSize: 12
                                    label: appRow.modelData.timerMin > 0 ? summary.fmtTimer(appRow.modelData.timerMin) : ""
                                    width: appRow.modelData.timerMin > 0 ? Math.max(54, implicitWidth) : 34
                                    fill: appRow.modelData.overLimit ? summary.kit.coral
                                        : appRow.modelData.timerMin > 0 ? summary.kit.yellow : summary.kit.face
                                    Accessible.name: "Set daily timer for " + appRow.modelData.name
                                    onClicked: summary.editingTimerApp = (summary.editingTimerApp === appRow.modelData.id ? "" : appRow.modelData.id)
                                }
                            }

                            // Inline quick daily timer picker
                            Flow {
                                visible: appRow.timerOpen
                                width: parent.width; spacing: 6
                                Text {
                                    height: 26; verticalAlignment: Text.AlignVCenter
                                    text: "Daily timer:"
                                    font: summary.kit.smallFont; color: summary.kit.secondary
                                }
                                Repeater {
                                    model: [0, 15, 30, 60, 120, 180, 240]
                                    delegate: Raised {
                                        required property int modelData
                                        objectName: "wellbeing-set-timer-" + appRow.modelData.id + "-" + modelData
                                        look: summary.kit; height: 26
                                        label: summary.fmtTimer(modelData)
                                        fill: appRow.modelData.timerMin === modelData ? summary.kit.yellow : summary.kit.face
                                        onClicked: {
                                            summary.clock.setAppTimer(appRow.modelData.id, modelData)
                                            summary.editingTimerApp = ""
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

    LabelText {
        width: parent.width; wrapMode: Text.Wrap
        text: summary.network
            ? summary.log.problem || "Saved transfers across adapters. Open Network settings for hourly totals and peak speeds."
            : summary.clock.problem || "Pauses after " + summary.clock.policy.idle + " min without input or when Windows locks. App timers notify without closing apps."
    }
}
