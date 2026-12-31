pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../BrutKit"
import "../BrutSkin"
import "Activity.js" as Activity
import "NetworkLog.js" as Traffic

Item {
    id: root
    required property Look kit
    property bool network: false
    property bool detailsButton: true
    signal manage()

    implicitHeight: summary.implicitHeight
    height: implicitHeight

    // Android-style scrollable wheel tumbler column (hours or minutes)
    component WheelCol: Item {
        id: wCol
        required property var values
        required property string suffix
        property int currentIndex: 0
        readonly property int count: values.length
        readonly property int prevIndex: (currentIndex - 1 + count) % count
        readonly property int nextIndex: (currentIndex + 1) % count
        width: 96; height: 126

        function step(delta) {
            if (count <= 0) return
            currentIndex = (currentIndex + delta + count) % count
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const dy = event.angleDelta.y || event.pixelDelta.y
                if (dy > 0) wCol.step(-1)
                else if (dy < 0) wCol.step(1)
                event.accepted = true
            }
        }

        // Top (previous) row — click to step up
        Item {
            y: 0; width: parent.width; height: 40
            Text {
                anchors.centerIn: parent
                text: wCol.values[wCol.prevIndex] + " " + wCol.suffix
                font.family: "Segoe UI"; font.pixelSize: 14; font.weight: Font.DemiBold
                color: root.kit.secondary; opacity: 0.7
            }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: wCol.step(-1)
            }
        }

        // Center selected row framed by crisp horizontal accent rules (Android style)
        Rectangle { y: 40; width: parent.width; height: 2; color: root.kit.ink; opacity: 0.8 }
        Item {
            y: 42; width: parent.width; height: 42
            Rectangle {
                anchors { fill: parent; topMargin: 2; bottomMargin: 2 }
                radius: 6
                color: Qt.alpha(root.kit.yellow, Skin.isDark ? 0.16 : 0.25)
            }
            Text {
                anchors.centerIn: parent
                text: wCol.values[wCol.currentIndex] + " " + wCol.suffix
                font.family: "Segoe UI"; font.pixelSize: 17; font.weight: Font.Black
                color: root.kit.text
            }
        }
        Rectangle { y: 84; width: parent.width; height: 2; color: root.kit.ink; opacity: 0.8 }

        // Bottom (next) row — click to step down
        Item {
            y: 86; width: parent.width; height: 40
            Text {
                anchors.centerIn: parent
                text: wCol.values[wCol.nextIndex] + " " + wCol.suffix
                font.family: "Segoe UI"; font.pixelSize: 14; font.weight: Font.DemiBold
                color: root.kit.secondary; opacity: 0.7
            }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: wCol.step(1)
            }
        }
    }

    Column {
        id: summary
        width: root.width
        readonly property bool compact: root.width < 470
        readonly property var clock: Shell.screenTime
        readonly property var log: Shell.networkLog
        property int span: 7
        property int selected: -1
        property int hovering: -1
        property bool infoDismissed: false
        property string pickerAppId: ""
        property string pickerAppName: ""
        property int pickerCurrentMin: 0
        readonly property int focusDay: hovering >= 0 ? hovering : selected
        readonly property var days: root.network ? Traffic.period(log.samples(), log.now, span).buckets : clock.days.slice(-span)
        readonly property int activeIndex: focusDay >= 0 && focusDay < days.length ? focusDay : Math.max(0, days.length - 1)
        readonly property var today: days[days.length - 1]
        readonly property var current: days[activeIndex] ?? today
        readonly property real ceiling: Math.max(1, ...days.map(day => total(day)))
        readonly property real progress: Math.min(1, clock.today / Math.max(1, clock.goal))
        readonly property bool showStatusPill: root.network || !clock.recording
        readonly property string stateText: root.network
            ? (log.recording ? "Recording" : "Paused")
            : "Paused"
        readonly property var dayApps: root.network ? [] : Activity.appsForDay(clock.apps, current.stamp, clock.timers)
        readonly property var appPalette: [root.kit.teal, root.kit.sky, root.kit.pink, root.kit.yellow, root.kit.purple, root.kit.coral, root.kit.orange, root.kit.green]

        function total(day) { return root.network ? day.down + day.up : day.ms }
        function amount(day) { return root.network ? Traffic.size(total(day)) : Activity.duration(day.ms) }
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
        }
        function fmtTimer(mins) {
            if (!mins) return "Off"
            if (mins < 60) return mins + "m"
            const h = Math.floor(mins / 60), m = mins % 60
            return m ? (h + "h " + m + "m") : (h + "h")
        }
        function openTimerPicker(appId, appName, curMin) {
            pickerAppId = appId
            pickerAppName = appName
            pickerCurrentMin = curMin || 0
            const totalM = curMin > 0 ? curMin : 30
            hourWheel.currentIndex = Math.max(0, Math.min(23, Math.floor(totalM / 60)))
            minWheel.currentIndex = Math.max(0, Math.min(11, Math.round((totalM % 60) / 5) % 12))
        }
        function closeTimerPicker() {
            pickerAppId = ""
            pickerAppName = ""
            pickerCurrentMin = 0
        }

        spacing: 12
        component LabelText: Text {
            font: root.kit.smallFont; color: root.kit.secondary
            elide: Text.ElideRight
        }

        // Header
        Row {
            width: parent.width; spacing: 8
            Text {
                width: Math.max(80, parent.width - controls.width - 8); anchors.verticalCenter: parent.verticalCenter
                font: root.kit.titleFont; color: root.kit.text; elide: Text.ElideRight
                text: root.network ? "Network history" : "Screen time"
            }
            Row {
                id: controls; spacing: 6
                Rectangle {
                    visible: summary.showStatusPill
                    width: Math.min(140, statusText.implicitWidth + 18); height: 28; radius: 6
                    color: (root.network && summary.log.recording) ? root.kit.green : root.kit.inset
                    border.width: 1; border.color: root.kit.ink
                    LabelText {
                        id: statusText; anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - 14)
                        text: summary.stateText
                        color: Skin.readable(parent.color, root.kit.text)
                    }
                }
                Raised {
                    visible: root.detailsButton
                    height: 28; look: root.kit; label: summary.compact ? "Open" : "View settings"
                    objectName: "usage-settings"; fill: root.kit.yellow
                    onClicked: root.manage()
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
                    height: 74; radius: 9; border.width: 2; border.color: root.kit.ink
                    color: [root.network ? root.kit.sky : root.kit.teal, root.kit.inset, root.kit.purple][index]
                    readonly property color ink: Skin.readable(color, index === 1 ? root.kit.text : root.kit.onFill)
                    Column {
                        anchors.verticalCenter: parent.verticalCenter; x: 12; spacing: 3; width: parent.width - 24
                        LabelText {
                            width: parent.width; color: metric.ink
                            text: (root.network ? ["Today", "Downloaded", "Uploaded"] : ["Today", "Current session", "Yesterday"])[metric.index]
                        }
                        Text {
                            width: parent.width; color: metric.ink
                            font.family: "Segoe UI"; font.pixelSize: 21; font.weight: Font.Black
                            minimumPixelSize: 13; fontSizeMode: Text.HorizontalFit
                            text: metric.index === 0 ? summary.amount(summary.today) : root.network
                                ? Traffic.size(metric.index === 1 ? summary.today.down : summary.today.up)
                                : Activity.duration(metric.index === 1 ? summary.clock.session : summary.clock.days[28].ms)
                        }
                    }
                }
            }
        }

        // Daily limit bar
        Column {
            visible: !root.network; width: parent.width; spacing: 6
            Item {
                width: parent.width; height: 18
                LabelText { text: "Daily limit  ·  " + summary.clock.policy.goal + "h" }
                LabelText {
                    anchors.right: parent.right
                    text: summary.clock.today > summary.clock.goal
                        ? Activity.duration(summary.clock.today - summary.clock.goal) + " over limit"
                        : Activity.duration(summary.clock.goal - summary.clock.today) + " left"
                }
            }
            Rectangle {
                width: parent.width; height: 10; radius: 5; color: root.kit.inset
                border.width: 1; border.color: root.kit.ink
                Rectangle {
                    height: parent.height - 2; y: 1; x: 1; radius: 4
                    width: Math.max(0, summary.progress * (parent.width - 2))
                    color: summary.progress >= 1 ? root.kit.coral : summary.progress >= 0.8 ? root.kit.yellow : root.kit.teal
                }
            }
        }

        // 7-day / 30-day chart card with Y-axis guide lines
        Rectangle {
            width: parent.width; height: summary.compact ? 160 : 190
            color: root.kit.inset; radius: 10; border.color: root.kit.ink; border.width: 2
            Row {
                id: ranges; anchors { top: parent.top; right: parent.right; margins: 12 } spacing: 6
                Repeater {
                    model: summary.compact ? [7] : [7, 30]
                    delegate: Raised {
                        required property int modelData
                        objectName: "usage-days-" + modelData; look: root.kit; height: 26
                        label: modelData + " days"; fill: summary.span === modelData ? root.kit.yellow : root.kit.face
                        onClicked: { summary.selected = -1; summary.hovering = -1; summary.span = modelData }
                    }
                }
            }
            LabelText {
                x: 14; y: 15; width: Math.max(80, ranges.x - 22)
                text: Qt.formatDateTime(new Date(summary.current.stamp), "ddd, d MMM") + "   "
                    + (root.network ? summary.amount(summary.current) : Activity.durationLong(summary.current.ms))
                    + (root.network ? "      ↓ " + Traffic.size(summary.current.down) + "   ↑ " + Traffic.size(summary.current.up) : "")
                font: root.kit.strongFont; color: root.kit.text
            }
            LabelText {
                anchors.centerIn: parent
                visible: !plot.visible
                text: root.network ? "No transfers saved for these days" : "No active time recorded for these days"
            }
            Item {
                id: plot
                visible: summary.ceiling > 1
                anchors { fill: parent; leftMargin: 12; rightMargin: root.network ? 12 : 48; topMargin: 52; bottomMargin: 30 }

                // Subtle horizontal guide lines + right-hand hour scale
                Repeater {
                    model: root.network ? 0 : 3
                    delegate: Item {
                        required property int index
                        readonly property real frac: index / 2.0
                        y: Math.round(plot.height * (1 - frac))
                        width: plot.width + 42; height: 1
                        Rectangle { width: plot.width; height: 1; color: Qt.alpha(root.kit.text, 0.12) }
                        Text {
                            x: plot.width + 6; y: -7
                            text: frac === 0 ? "0h" : Activity.duration(summary.ceiling * frac)
                            font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Bold
                            color: root.kit.secondary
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
                        background: Rectangle { radius: 5; color: bin.highlight ? Qt.alpha(root.kit.text, 0.09) : "transparent" }
                        contentItem: Item {
                            Rectangle {
                                anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
                                width: Math.max(3, Math.min(parent.width - 6, 44))
                                height: Math.max(3, bin.point ? plot.height * summary.total(bin.point) / summary.ceiling : 0)
                                radius: Math.min(5, height / 2)
                                color: bin.highlight ? root.kit.yellow : root.network ? root.kit.sky : root.kit.teal
                                border.width: height > 4 ? 1.5 : 0; border.color: root.kit.ink
                            }
                            LabelText {
                                anchors.horizontalCenter: parent.horizontalCenter; y: parent.height + 5
                                visible: summary.span === 7 || bin.index % 3 === 0
                                text: bin.point ? Qt.formatDateTime(new Date(bin.point.stamp), summary.span === 7 ? "ddd" : "d") : ""
                                color: bin.highlight ? root.kit.text : root.kit.secondary
                            }
                        }
                    }
                }
            }
        }

        // Android-style Day Switcher + Dismissible Timer Info Alert + Per-App Activity Breakdown
        Column {
            id: appBreakdown
            objectName: "wellbeing-app-breakdown"
            visible: !root.network
            width: parent.width
            spacing: 10

            // Day selector (<  Today · Thu, Dec 31  >) + optional info button when alert is dismissed
            Item {
                width: parent.width; height: 30
                Raised {
                    objectName: "wellbeing-prev-day"
                    look: root.kit; width: 30; height: 28; label: "‹"
                    enabled: summary.activeIndex > 0
                    onClicked: summary.stepDay(-1)
                }
                Row {
                    anchors.centerIn: parent; spacing: 6
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: (summary.activeIndex === summary.days.length - 1 ? "Today · " : "")
                            + Qt.formatDateTime(new Date(summary.current.stamp), "ddd, MMM d")
                            + "  (" + summary.dayApps.length + (summary.dayApps.length === 1 ? " app)" : " apps)")
                        font: root.kit.strongFont; color: root.kit.text
                    }
                    Raised {
                        visible: summary.infoDismissed
                        anchors.verticalCenter: parent.verticalCenter
                        look: root.kit; width: 22; height: 22; label: "?"
                        Accessible.name: "About app timers"
                        onClicked: summary.infoDismissed = false
                    }
                }
                Raised {
                    objectName: "wellbeing-next-day"
                    anchors.right: parent.right
                    look: root.kit; width: 30; height: 28; label: "›"
                    enabled: summary.activeIndex < summary.days.length - 1
                    onClicked: summary.stepDay(1)
                }
            }

            // Dismissible Android-style informational alert explaining daily app timers
            Rectangle {
                id: timerInfoBanner
                objectName: "wellbeing-timer-info"
                visible: !summary.infoDismissed && summary.clock.policy.trackApps
                width: parent.width
                height: infoRow.implicitHeight + 20
                radius: 10
                color: Skin.isDark ? Qt.alpha(root.kit.yellow, 0.14) : Qt.alpha(root.kit.yellow, 0.24)
                border.width: 2
                border.color: root.kit.ink

                Row {
                    id: infoRow
                    x: 12; y: 10
                    width: parent.width - 24
                    spacing: 10

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28; height: 28; radius: 7
                        color: root.kit.yellow; border.width: 1.5; border.color: root.kit.ink
                        Text {
                            anchors.centerIn: parent
                            text: "\ue916"
                            font.family: root.kit.iconFont.family; font.pixelSize: 13
                            color: Skin.readable(parent.color, root.kit.onFill)
                        }
                    }

                    Column {
                        width: Math.max(80, parent.width - 72)
                        spacing: 2
                        Text {
                            width: parent.width
                            text: "Set timers for your apps"
                            font: root.kit.strongFont; color: root.kit.text
                        }
                        Text {
                            width: parent.width; wrapMode: Text.Wrap
                            text: "Pick a daily limit for any app using the timer button. When time runs out, you'll get a reminder notification — your app stays open and timers reset at midnight."
                            font: root.kit.smallFont; color: root.kit.secondary
                        }
                    }

                    Raised {
                        objectName: "wellbeing-timer-info-close"
                        anchors.top: parent.top
                        look: root.kit; width: 24; height: 24; label: "✕"
                        Accessible.name: "Dismiss app timers info"
                        onClicked: summary.infoDismissed = true
                    }
                }
            }

            // Stacked top-app share bar
            Rectangle {
                visible: summary.dayApps.length > 0
                width: parent.width; height: 12; radius: 6
                color: root.kit.inset; border.width: 2; border.color: root.kit.ink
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
                color: root.kit.inset; border.width: 2; border.color: root.kit.ink
                Text {
                    anchors.centerIn: parent; width: parent.width - 24; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                    font: root.kit.smallFont; color: root.kit.secondary
                    text: !summary.clock.policy.trackApps
                        ? "Per-app activity tracking is off. Enable it in Settings → Screen time."
                        : "No app usage recorded for this day yet. Foreground apps appear automatically."
                }
            }

            // Ranked per-app list with browser-style chained scroll & hourglass daily timer trigger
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
                ScrollBar.vertical: BrutScrollBar { look: root.kit }
                SmoothWheel { flickable: appScroll; step: 84 }

                Column {
                    id: appListCol
                    width: appScroll.width - (appScroll.interactive ? 12 : 0)
                    spacing: 6

                    Repeater {
                        model: summary.dayApps.slice(0, 15)
                        delegate: Rectangle {
                            id: appRow
                            required property var modelData
                            required property int index
                            readonly property color badgeColor: summary.appPalette[index % summary.appPalette.length]
                            objectName: "wellbeing-app-" + modelData.id
                            width: appListCol.width
                            height: appInnerRow.implicitHeight + 16
                            radius: 10
                            color: root.kit.inset
                            border.width: 2
                            border.color: modelData.overLimit ? root.kit.coral : root.kit.ink

                            Row {
                                id: appInnerRow
                                x: 10; y: 8
                                width: parent.width - 20
                                spacing: 10

                                // Neo-brutalist colored app emblem badge
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 34; height: 34; radius: 9
                                    color: appRow.badgeColor
                                    border.width: 2; border.color: root.kit.ink
                                    Text {
                                        anchors.centerIn: parent
                                        text: summary.appInitials(appRow.modelData.name)
                                        font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                                        color: Skin.readable(appRow.badgeColor, root.kit.onFill)
                                    }
                                }

                                // App name, duration, share + proportional usage strip
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(80, parent.width - 44 - timerBtn.width - 31)
                                    spacing: 3
                                    Text {
                                        width: parent.width
                                        text: appRow.modelData.name
                                        textFormat: Text.PlainText; elide: Text.ElideRight
                                        font: root.kit.strongFont; color: root.kit.text
                                    }
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: Activity.durationLong(appRow.modelData.ms)
                                            + "  ·  " + Math.max(1, Math.round(appRow.modelData.share * 100)) + "%"
                                            + (appRow.modelData.timerMin > 0 ? ("  ·  Limit " + summary.fmtTimer(appRow.modelData.timerMin)) : "")
                                        font: root.kit.smallFont
                                        color: appRow.modelData.overLimit ? (Skin.isDark ? root.kit.coral : "#B91C1C") : root.kit.secondary
                                    }
                                    Rectangle {
                                        width: parent.width; height: 5; radius: 3
                                        color: root.kit.face; border.width: 1; border.color: root.kit.ink
                                        Rectangle {
                                            x: 1; y: 1; height: parent.height - 2; radius: 2
                                            width: Math.max(4, Math.round((parent.width - 2) * appRow.modelData.share))
                                            color: appRow.modelData.overLimit ? root.kit.coral : appRow.badgeColor
                                        }
                                    }
                                }

                                // Subtle vertical divider like Android Digital Wellbeing
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 1; height: 26
                                    color: Qt.alpha(root.kit.text, 0.22)
                                }

                                // Android-style hourglass daily app timer button (opens wheel picker modal)
                                Raised {
                                    id: timerBtn
                                    objectName: "wellbeing-timer-" + appRow.modelData.id
                                    anchors.verticalCenter: parent.verticalCenter
                                    look: root.kit; height: 30
                                    glyph: "\ue916"; glyphSize: 12
                                    label: appRow.modelData.timerMin > 0 ? summary.fmtTimer(appRow.modelData.timerMin) : ""
                                    width: appRow.modelData.timerMin > 0 ? Math.max(54, implicitWidth) : 34
                                    fill: appRow.modelData.overLimit ? root.kit.coral
                                        : appRow.modelData.timerMin > 0 ? root.kit.yellow : root.kit.face
                                    Accessible.name: "Set daily timer for " + appRow.modelData.name
                                    onClicked: summary.openTimerPicker(appRow.modelData.id, appRow.modelData.name, appRow.modelData.timerMin)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Only show footer note for Network history or if Screen time encounters a real storage error
        LabelText {
            visible: root.network || !!summary.clock.problem
            width: parent.width; wrapMode: Text.Wrap
            text: root.network
                ? (summary.log.problem || "Saved transfers across adapters. Open Network settings for hourly totals and peak speeds.")
                : summary.clock.problem
        }
    }

    // Android-inspired Neo-Brutalist "Set app timer" Wheel Picker Modal Overlay
    Rectangle {
        id: timerModalOverlay
        objectName: "wellbeing-timer-dialog"
        visible: summary.pickerAppId !== ""
        anchors.fill: parent
        radius: 10
        color: Qt.alpha(root.kit.ink, 0.52)
        z: 40

        MouseArea {
            anchors.fill: parent
            onClicked: summary.closeTimerPicker()
        }

        Rectangle {
            id: modalShadow
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: 5
            anchors.verticalCenterOffset: 5
            width: modalCard.width; height: modalCard.height
            radius: 14; color: root.kit.ink
        }

        Rectangle {
            id: modalCard
            anchors.centerIn: parent
            width: Math.min(316, root.width - 20)
            height: modalCol.implicitHeight + 32
            radius: 14
            color: root.kit.face
            border.width: 2; border.color: root.kit.ink

            // Absorb clicks inside the dialog
            MouseArea { anchors.fill: parent }

            Column {
                id: modalCol
                x: 18; y: 16
                width: parent.width - 36
                spacing: 12

                Column {
                    width: parent.width; spacing: 3
                    Text {
                        text: "Set app timer"
                        font: root.kit.titleFont; color: root.kit.text
                    }
                    Text {
                        width: parent.width; wrapMode: Text.Wrap
                        text: "This app timer for " + summary.pickerAppName + " will reset at midnight"
                        font: root.kit.smallFont; color: root.kit.secondary
                    }
                }

                // Dual Hours / Minutes scrollable tumbler wheels
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 18

                    WheelCol {
                        id: hourWheel
                        objectName: "wellbeing-wheel-hours"
                        values: [0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23]
                        suffix: "hr"
                    }

                    WheelCol {
                        id: minWheel
                        objectName: "wellbeing-wheel-mins"
                        values: [0,5,10,15,20,25,30,35,40,45,50,55]
                        suffix: "min"
                    }
                }

                // Action buttons: Remove (if set), Cancel, OK
                Item {
                    width: parent.width; height: 32
                    Raised {
                        visible: summary.pickerCurrentMin > 0
                        objectName: "wellbeing-timer-remove"
                        look: root.kit; height: 30; label: "Remove"; fill: root.kit.coral
                        onClicked: {
                            summary.clock.setAppTimer(summary.pickerAppId, 0)
                            summary.closeTimerPicker()
                        }
                    }
                    Row {
                        anchors.right: parent.right; spacing: 8
                        Raised {
                            objectName: "wellbeing-timer-cancel"
                            look: root.kit; height: 30; label: "Cancel"
                            onClicked: summary.closeTimerPicker()
                        }
                        Raised {
                            objectName: "wellbeing-timer-ok"
                            look: root.kit; height: 30; label: "OK"; fill: root.kit.yellow
                            readonly property int pickedMin: hourWheel.values[hourWheel.currentIndex] * 60 + minWheel.values[minWheel.currentIndex]
                            enabled: pickedMin >= 5
                            onClicked: {
                                summary.clock.setAppTimer(summary.pickerAppId, pickedMin)
                                summary.closeTimerPicker()
                            }
                        }
                    }
                }
            }
        }
    }
}
