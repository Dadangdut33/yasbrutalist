pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"

// Standalone neo-brutalist weather widget sharing locationId "weather" with Clock,
// Desktop Weather, and Control Center.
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
        property string locationId: "weather"
        property string units: "metric"
        property bool showIcon: true
        property bool showTemp: true
        property bool showCondition: false
        property int hours: 5
        property color textColor: root.look.onFill
    }

    function picture(condition) {
        const files = {
            sunnyDay: "sunny-day", clearNight: "clear-night",
            cloudyDay: "cloudy-day", cloudyNight: "cloudy-night",
            foggyDay: "foggy", foggyNight: "foggy",
            drizzleDay: "drizzle", drizzleNight: "drizzle",
            rainyDay: "rainy-day", rainyNight: "rainy-night",
            snowyDay: "snowy", snowyNight: "snowy",
            thunderstormDay: "thunderstorm", thunderstormNight: "thunderstorm"
        }
        return Qt.resolvedUrl("../BrutClock/icons/" + (files[condition] ?? "sunny-day") + ".svg")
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
        popup.picking = false
        placePopup()
        popup.open()
        Qt.callLater(() => { if (popup.visible) root.placePopup() })
    }

    WeatherForecast {
        id: forecast
        locationId: root.settings.locationId
        units: root.settings.units
        hideDecimal: true
    }

    Connections {
        target: root.Window.window
        function onVisibleChanged() {
            if (!root.Window.window?.visible) popup.hide()
        }
        function onXChanged() { if (popup.visible) root.placePopup() }
        function onYChanged() { if (popup.visible) root.placePopup() }
    }

    implicitWidth: face.implicitWidth
    implicitHeight: face.implicitHeight

    GridLayout {
        id: face
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : 3
        rowSpacing: 2
        columnSpacing: 6

        Image {
            visible: root.settings.showIcon
            Layout.alignment: Qt.AlignCenter
            Layout.preferredWidth: root.bar.vertical ? 18 : 20
            Layout.preferredHeight: root.bar.vertical ? 18 : 20
            sourceSize: Qt.size(40, 40)
            source: root.picture(forecast.condition)
        }

        Text {
            visible: root.settings.showTemp || !root.settings.showIcon
            Layout.alignment: Qt.AlignCenter
            text: forecast.ready ? (forecast.values.temp || "--")
                : (forecast.hasLocation ? "…" : "--")
            textFormat: Text.PlainText
            font: root.theme.bar.font
            color: root.settings.textColor
        }

        Text {
            visible: !root.bar.vertical && root.settings.showCondition && forecast.ready && !!(forecast.values.condition_text)
            Layout.alignment: Qt.AlignCenter
            Layout.maximumWidth: 112
            elide: Text.ElideRight
            text: forecast.values.condition_text ?? ""
            textFormat: Text.PlainText
            font: root.look.smallFont
            color: root.settings.textColor
        }
    }

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: forecast.ready
        ? ("Weather " + (forecast.location.name ?? "") + " " + (forecast.values.temp ?? ""))
        : "Weather"
    Accessible.onPressAction: togglePopup()
    Keys.onSpacePressed: togglePopup()
    Keys.onReturnPressed: togglePopup()

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.togglePopup()
    }

    Component.onDestruction: popup.hide()

    BackdropPopup {
        id: popup
        objectName: "weather-popup"
        property bool picking: false
        property int activeTab: 0 // 0 = Today / Overview, 1 = Detailed Forecast
        property int selectedHour: 0
        property int expandedDay: -1
        property bool flushLeft: false
        property bool flushRight: false
        property bool flushTop: false
        property bool flushBottom: false
        readonly property bool searching: picking || !forecast.hasLocation
        readonly property real maxH: Math.max(340, (root.Screen?.desktopAvailableHeight ?? 840) - 24)

        function tempNumber(item) {
            if (!item) return NaN
            if (typeof item.temperature === "number" && isFinite(item.temperature)) return item.temperature
            const parsed = parseFloat(String(item.temperatureText ?? "").replace(/[^\d.\-]/g, ""))
            return isFinite(parsed) ? parsed : NaN
        }

        function chanceText(item) {
            if (!item) return ""
            const v = item.precipitationChance ?? item.rainChance ?? item.snowChance
            return Number.isFinite(Number(v)) ? (Math.round(Number(v)) + "%") : ""
        }

        readonly property var todayHours: {
            // Native QVariantList is an indexed QML sequence, not always a JS Array.
            const upcoming = Array.from(forecast.upcoming ?? [])
            const today = Array.from(forecast.hours?.[0] ?? [])
            const src = upcoming.length ? upcoming : today
            return src.slice(0, Math.max(12, Math.min(24, root.settings.hours)))
        }

        title: "Weather"
        anchor: root
        theme: root.theme
        backdropItem: card
        width: 392 + (Skin.popupConnected ? 0 : root.look.shadow)
        height: Math.min(card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow), maxH)
        onHeightChanged: if (visible) root.placePopup()
        onVisibleChanged: {
            if (visible) {
                selectedHour = 0
                Qt.callLater(() => { if (popup.visible) root.placePopup() })
            }
        }

        Card {
            id: card
            width: 392
            look: root.look
            attachEdge: root.bar.edge
            flushLeft: popup.flushLeft
            flushRight: popup.flushRight
            flushTop: popup.flushTop
            flushBottom: popup.flushBottom
            spacing: 12

            // Header row
            Item {
                width: parent.width
                height: 32

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 116
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: forecast.hasLocation ? (forecast.location.name || "Weather") : "Weather"
                        textFormat: Text.PlainText
                        font: root.look.titleFont
                        color: root.look.text
                    }
                    Text {
                        visible: forecast.hasLocation && !popup.searching
                        text: root.settings.units === "imperial" ? "Imperial (°F)" : "Metric (°C)"
                        font: root.look.smallFont
                        color: root.look.secondary
                    }
                }

                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 6

                    Raised {
                        objectName: "weather-refresh"
                        look: root.look
                        width: 32; height: 28
                        glyph: "\ue72c"
                        Accessible.name: "Refresh weather"
                        onClicked: forecast.refresh()
                    }
                    Raised {
                        objectName: "weather-city-toggle"
                        look: root.look
                        height: 28
                        label: popup.searching ? "Back" : "City"
                        fill: popup.searching ? root.look.yellow : root.look.face
                        enabled: forecast.hasLocation || !popup.searching
                        onClicked: {
                            popup.picking = !popup.picking
                            if (popup.picking) cityQuery.forceActiveFocus()
                        }
                    }
                }
            }

            // City search panel
            Column {
                visible: popup.searching
                width: parent.width
                spacing: 10

                Text {
                    text: "Choose a city"
                    font: root.look.strongFont
                    color: root.look.text
                }

                BrutField {
                    id: cityQuery
                    objectName: "weather-city-input"
                    width: parent.width
                    look: root.look
                    placeholderText: "Type a city name…"
                    Accessible.name: "City search"
                    onTextChanged: forecast.search(text)
                }

                Text {
                    visible: text !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: forecast.searching ? "Searching…" : forecast.searchError
                    font: root.look.smallFont
                    color: root.look.secondary
                }

                Repeater {
                    model: forecast.searchResults.slice(0, 4)
                    delegate: Raised {
                        required property var modelData
                        look: root.look
                        width: parent.width - 3
                        label: {
                            const full = modelData.country ? modelData.name + ", " + modelData.country : modelData.name
                            return full.length > 36 ? full.slice(0, 35) + "…" : full
                        }
                        onClicked: {
                            forecast.setLocation(modelData)
                            popup.picking = false
                            cityQuery.text = ""
                        }
                    }
                }
            }

            // Forecast display (Today + Detailed Forecast tabs)
            Column {
                visible: !popup.searching
                width: parent.width
                spacing: 12

                // Tab bar: Today vs Detailed Forecast
                Row {
                    width: parent.width
                    spacing: 8
                    Raised {
                        objectName: "weather-tab-today"
                        look: root.look; height: 28
                        width: Math.floor((parent.width - 8) / 2)
                        label: "Today"
                        fill: popup.activeTab === 0 ? root.look.yellow : root.look.face
                        onClicked: popup.activeTab = 0
                    }
                    Raised {
                        objectName: "weather-tab-forecast"
                        look: root.look; height: 28
                        width: Math.floor((parent.width - 8) / 2)
                        label: "Detailed forecast"
                        fill: popup.activeTab === 1 ? root.look.yellow : root.look.face
                        onClicked: popup.activeTab = 1
                    }
                }

                // --- TAB 0: TODAY OVERVIEW & UPCOMING HOURS ---
                Column {
                    visible: popup.activeTab === 0
                    width: parent.width
                    spacing: 12

                    RowLayout {
                        width: parent.width
                        spacing: 10

                        Image {
                            Layout.preferredWidth: 58
                            Layout.preferredHeight: 58
                            sourceSize: Qt.size(116, 116)
                            source: root.picture(forecast.condition)
                        }

                        Text {
                            text: forecast.values.temp ?? "--"
                            font.family: "Segoe UI"
                            font.pixelSize: 40
                            font.weight: Font.Black
                            color: root.look.text
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                elide: Text.ElideRight
                                text: forecast.values.condition_text ?? ""
                                textFormat: Text.PlainText
                                font: root.look.strongFont
                                color: root.look.text
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignRight
                                text: forecast.ready ? ("H " + (forecast.values.max_temp ?? "") + "   L " + (forecast.values.min_temp ?? "")) : ""
                                font: root.look.smallFont
                                color: root.look.secondary
                            }
                        }
                    }

                    Row {
                        spacing: 8
                        Tag {
                            look: root.look
                            fill: root.look.sky
                            label: "Humidity " + (forecast.values.humidity ?? "—")
                        }
                        Tag {
                            look: root.look
                            fill: root.look.face
                            label: "Wind " + (forecast.values.wind ?? "—")
                        }
                    }

                    // Interactive draggable / scrubbable hourly temperature curve + forecast strip
                    Rectangle {
                        id: hourlyBox
                        objectName: "weather-hourly-graph"
                        width: parent.width
                        height: 174
                        radius: 10
                        color: root.look.inset
                        border.width: 2
                        border.color: root.look.ink
                        clip: true

                        readonly property var hrs: popup.todayHours
                        readonly property int safeIdx: hrs.length > 0 ? Math.max(0, Math.min(hrs.length - 1, popup.selectedHour)) : 0
                        readonly property var activeHour: hrs.length > 0 ? hrs[safeIdx] : null
                        readonly property real slotW: Math.max(66, Math.floor((width - 12) / Math.min(5, Math.max(1, hrs.length))))
                        readonly property real totalW: Math.max(width - 12, hrs.length * slotW)
                        readonly property bool canPan: totalW > (width - 12) + 2
                        readonly property var temps: hrs.map(h => popup.tempNumber(h))
                        readonly property real minT: {
                            const valid = temps.filter(Number.isFinite)
                            return valid.length ? Math.min(...valid) : 0
                        }
                        readonly property real maxT: {
                            const valid = temps.filter(Number.isFinite)
                            return valid.length ? Math.max(...valid) : 30
                        }

                        // Selected hour live readout header (updates smoothly while scrubbing/dragging)
                        Item {
                            id: hourReadout
                            visible: forecast.ready && hourlyBox.activeHour !== null
                            x: 10; y: 6
                            width: parent.width - 20
                            height: 24

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 7
                                Tag {
                                    objectName: "weather-hour-badge"
                                    look: root.look
                                    fill: root.look.yellow
                                    label: hourlyBox.activeHour?.now ? "Now" : (hourlyBox.activeHour?.timeText ?? "")
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: hourlyBox.activeHour?.temperatureText ?? (Number.isFinite(popup.tempNumber(hourlyBox.activeHour)) ? (Math.round(popup.tempNumber(hourlyBox.activeHour)) + "°") : "--")
                                    font: root.look.strongFont
                                    color: root.look.text
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 118
                                    elide: Text.ElideRight
                                    text: hourlyBox.activeHour?.text ?? (forecast.values.condition_text ?? "")
                                    font: root.look.smallFont
                                    color: root.look.secondary
                                }
                            }

                            Text {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                text: popup.chanceText(hourlyBox.activeHour)
                                    ? ("💧 " + popup.chanceText(hourlyBox.activeHour))
                                    : "Drag to scrub"
                                font: root.look.smallFont
                                color: root.look.secondary
                            }
                        }

                        // Horizontally scrollable & mouse-draggable hourly graph + icons
                        Flickable {
                            id: hourFlick
                            objectName: "weather-hour-flick"
                            visible: forecast.ready && hourlyBox.hrs.length > 0
                            anchors { top: hourReadout.bottom; topMargin: 4; left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 6; rightMargin: 6; bottomMargin: 10 }
                            contentWidth: hourlyBox.totalW
                            contentHeight: height
                            interactive: false
                            boundsBehavior: Flickable.StopAtBounds
                            clip: true

                            // Smooth Catmull-Rom temperature curve + gradient fill + interactive active dot
                            Canvas {
                                id: tempCurve
                                objectName: "weather-temp-canvas"
                                width: hourlyBox.totalW
                                height: 64
                                y: 4
                                property var pts: hourlyBox.temps
                                property int sel: hourlyBox.safeIdx
                                property color strokeCol: root.look.accent
                                property color fillCol: root.look.sky
                                property color inkCol: root.look.ink
                                property color hiCol: root.look.yellow
                                onPtsChanged: requestPaint()
                                onSelChanged: requestPaint()
                                onStrokeColChanged: requestPaint()
                                onWidthChanged: requestPaint()
                                Component.onCompleted: requestPaint()
                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    const hrs = hourlyBox.hrs
                                    if (!hrs || hrs.length === 0) return
                                    const span = Math.max(2, hourlyBox.maxT - hourlyBox.minT)
                                    const topY = 18
                                    const botY = height - 8
                                    const coords = []
                                    for (let i = 0; i < hrs.length; ++i) {
                                        const v = hourlyBox.temps[i]
                                        const norm = Number.isFinite(v) ? (v - hourlyBox.minT) / span : 0.5
                                        coords.push({
                                            x: (i + 0.5) * hourlyBox.slotW,
                                            y: botY - norm * (botY - topY)
                                        })
                                    }
                                    if (coords.length >= 2) {
                                        // Gradient area fill under smooth spline
                                        ctx.beginPath()
                                        ctx.moveTo(coords[0].x, height)
                                        ctx.lineTo(coords[0].x, coords[0].y)
                                        for (let i = 0; i < coords.length - 1; ++i) {
                                            const p0 = coords[Math.max(0, i - 1)]
                                            const p1 = coords[i]
                                            const p2 = coords[i + 1]
                                            const p3 = coords[Math.min(coords.length - 1, i + 2)]
                                            const cp1x = p1.x + (p2.x - p0.x) * 0.18
                                            const cp1y = Math.max(topY - 4, Math.min(botY + 4, p1.y + (p2.y - p0.y) * 0.18))
                                            const cp2x = p2.x - (p3.x - p1.x) * 0.18
                                            const cp2y = Math.max(topY - 4, Math.min(botY + 4, p2.y - (p3.y - p1.y) * 0.18))
                                            ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, p2.x, p2.y)
                                        }
                                        ctx.lineTo(coords[coords.length - 1].x, height)
                                        ctx.closePath()
                                        const grad = ctx.createLinearGradient(0, topY, 0, height)
                                        grad.addColorStop(0, Qt.alpha(fillCol, 0.42))
                                        grad.addColorStop(1, Qt.alpha(fillCol, 0.02))
                                        ctx.fillStyle = grad
                                        ctx.fill()

                                        // Crisp curve stroke
                                        ctx.beginPath()
                                        ctx.moveTo(coords[0].x, coords[0].y)
                                        for (let i = 0; i < coords.length - 1; ++i) {
                                            const p0 = coords[Math.max(0, i - 1)]
                                            const p1 = coords[i]
                                            const p2 = coords[i + 1]
                                            const p3 = coords[Math.min(coords.length - 1, i + 2)]
                                            const cp1x = p1.x + (p2.x - p0.x) * 0.18
                                            const cp1y = Math.max(topY - 4, Math.min(botY + 4, p1.y + (p2.y - p0.y) * 0.18))
                                            const cp2x = p2.x - (p3.x - p1.x) * 0.18
                                            const cp2y = Math.max(topY - 4, Math.min(botY + 4, p2.y - (p3.y - p1.y) * 0.18))
                                            ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, p2.x, p2.y)
                                        }
                                        ctx.strokeStyle = strokeCol
                                        ctx.lineWidth = 2.5
                                        ctx.lineCap = "round"
                                        ctx.stroke()
                                    }
                                    // Vertical guide line at selected hour
                                    const active = coords[sel]
                                    if (active) {
                                        ctx.beginPath()
                                        ctx.moveTo(active.x, active.y + 5)
                                        ctx.lineTo(active.x, height)
                                        ctx.strokeStyle = Qt.alpha(inkCol, 0.45)
                                        ctx.lineWidth = 1.5
                                        ctx.stroke()
                                    }
                                    // Points
                                    for (let i = 0; i < coords.length; ++i) {
                                        const isSel = i === sel
                                        ctx.beginPath()
                                        ctx.arc(coords[i].x, coords[i].y, isSel ? 5 : 3, 0, Math.PI * 2)
                                        ctx.fillStyle = isSel ? hiCol : strokeCol
                                        ctx.fill()
                                        ctx.lineWidth = isSel ? 2 : 1.2
                                        ctx.strokeStyle = inkCol
                                        ctx.stroke()
                                    }
                                }
                            }

                            // Per-hour labels, temperature above node, icon & time below
                            Row {
                                anchors.fill: parent
                                Repeater {
                                    model: hourlyBox.hrs
                                    delegate: Item {
                                        id: hourItem
                                        required property var modelData
                                        required property int index
                                        readonly property bool isSel: index === hourlyBox.safeIdx
                                        width: hourlyBox.slotW
                                        height: hourFlick.height

                                        Rectangle {
                                            visible: hourItem.isSel
                                            anchors { fill: parent; margins: 2 }
                                            radius: 7
                                            color: Qt.alpha(root.look.yellow, Skin.isDark ? 0.16 : 0.24)
                                            border.width: 1.5; border.color: root.look.ink
                                            z: -1
                                        }

                                        Text {
                                            width: parent.width
                                            y: 2
                                            horizontalAlignment: Text.AlignHCenter
                                            text: hourItem.modelData.temperatureText ?? (Number.isFinite(popup.tempNumber(hourItem.modelData)) ? (Math.round(popup.tempNumber(hourItem.modelData)) + "°") : "--")
                                            font.family: "Segoe UI"
                                            font.pixelSize: 11
                                            font.weight: hourItem.isSel ? Font.Black : Font.Bold
                                            color: root.look.text
                                        }

                                        Image {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 72
                                            width: 24; height: 24
                                            sourceSize: Qt.size(48, 48)
                                            source: root.picture(hourItem.modelData.condition)
                                        }

                                        Text {
                                            width: parent.width
                                            y: 100
                                            horizontalAlignment: Text.AlignHCenter
                                            text: hourItem.modelData.now ? "Now" : (hourItem.modelData.timeText ?? "")
                                            font.family: "Segoe UI"
                                            font.pixelSize: 10
                                            font.weight: hourItem.isSel || hourItem.modelData.now ? Font.Black : Font.Medium
                                            color: hourItem.isSel ? root.look.text : root.look.secondary
                                        }

                                        Text {
                                            visible: popup.chanceText(hourItem.modelData) !== ""
                                            width: parent.width
                                            y: 116
                                            horizontalAlignment: Text.AlignHCenter
                                            text: popup.chanceText(hourItem.modelData)
                                            font.family: "Segoe UI"; font.pixelSize: 9; font.bold: true
                                            color: root.look.accent
                                        }
                                    }
                                }
                            }
                        }

                        // Viewport-anchored drag-to-pan & click/scrub handler:
                        // Drag horizontally with mouse to pan smoothly across hours (or scrub hours when all fit),
                        // click any slot to inspect it, or scroll wheel to pan.
                        MouseArea {
                            id: hourScrub
                            objectName: "weather-hour-scrub"
                            visible: hourFlick.visible
                            anchors.fill: hourFlick
                            z: 4
                            hoverEnabled: true
                            preventStealing: true
                            acceptedButtons: Qt.LeftButton
                            cursorShape: pressed ? Qt.ClosedHandCursor : (hourlyBox.canPan ? Qt.OpenHandCursor : Qt.PointingHandCursor)
                            property real dragStartX: 0
                            property real startContentX: 0
                            property bool didDrag: false
                            function pickAtViewX(viewX) {
                                if (hourlyBox.hrs.length === 0) return
                                const contentPos = hourFlick.contentX + viewX
                                const idx = Math.max(0, Math.min(hourlyBox.hrs.length - 1, Math.floor(contentPos / hourlyBox.slotW)))
                                popup.selectedHour = idx
                            }
                            onPressed: mouse => {
                                dragStartX = mouse.x
                                startContentX = hourFlick.contentX
                                didDrag = false
                                if (!hourlyBox.canPan) pickAtViewX(mouse.x)
                            }
                            onPositionChanged: mouse => {
                                if (!pressed) return
                                const dx = mouse.x - dragStartX
                                if (hourlyBox.canPan) {
                                    if (Math.abs(dx) >= 4) didDrag = true
                                    const maxScroll = Math.max(0, hourFlick.contentWidth - hourFlick.width)
                                    hourFlick.contentX = Math.max(0, Math.min(maxScroll, startContentX - dx))
                                    // Keep the spotlight synced cleanly to the hour under the drag pointer
                                    pickAtViewX(mouse.x)
                                } else {
                                    pickAtViewX(mouse.x)
                                }
                            }
                            onReleased: mouse => {
                                if (!didDrag) pickAtViewX(mouse.x)
                            }
                            onWheel: wheel => {
                                const maxScroll = Math.max(0, hourFlick.contentWidth - hourFlick.width)
                                if (maxScroll <= 0) return
                                const delta = wheel.angleDelta.y || wheel.angleDelta.x
                                hourFlick.contentX = Math.max(0, Math.min(maxScroll, hourFlick.contentX - (delta > 0 ? hourlyBox.slotW : -hourlyBox.slotW)))
                                wheel.accepted = true
                            }
                        }

                        // Thin horizontal pan indicator bar along bottom of hourly graph
                        Rectangle {
                            visible: hourFlick.visible && hourlyBox.canPan
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 10; rightMargin: 10; bottomMargin: 4 }
                            height: 4; radius: 2
                            color: Qt.alpha(root.look.ink, 0.18)
                            Rectangle {
                                readonly property real ratio: hourFlick.contentWidth > 0 ? Math.min(1, hourFlick.width / hourFlick.contentWidth) : 1
                                readonly property real maxScroll: Math.max(1, hourFlick.contentWidth - hourFlick.width)
                                width: Math.max(24, parent.width * ratio)
                                height: parent.height; radius: 2
                                x: (parent.width - width) * (hourFlick.contentX / maxScroll)
                                color: root.look.accent
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 16
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            objectName: "weather-hour-status"
                            visible: !forecast.ready || hourlyBox.hrs.length === 0
                            text: forecast.error || (!forecast.ready || forecast.loading
                                ? "Loading forecast…" : "Hourly forecast unavailable. Try Refresh or check Detailed forecast.")
                            font: root.look.smallFont
                            color: root.look.secondary
                        }
                    }
                }

                // --- TAB 1: DETAILED FORECAST (ATMOSPHERICS + COLLAPSIBLE 7-DAY BREAKDOWN) ---
                Column {
                    objectName: "weather-detailed-pane"
                    visible: popup.activeTab === 1
                    width: parent.width
                    spacing: 10

                    // Detailed metrics grid (Feels like, UV, Rain chance, Wind, Pressure, Sunrise/Sunset)
                    Grid {
                        width: parent.width
                        columns: 3
                        columnSpacing: 8
                        rowSpacing: 8
                        Repeater {
                            model: [
                                { k: "Feels like", v: forecast.values.feelslike || forecast.values.temp || "—" },
                                { k: "Rain", v: forecast.values.rain_chance || forecast.values.precipitation_probability || "0%" },
                                { k: "UV Index", v: forecast.values.uv || "—" },
                                { k: "Humidity", v: forecast.values.humidity || "—" },
                                { k: "Wind", v: (forecast.values.wind || "—") + (forecast.values.wind_dir ? (" " + forecast.values.wind_dir) : "") },
                                { k: "Pressure", v: forecast.values.pressure || "—" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                width: Math.floor((parent.width - 16) / 3)
                                height: 48; radius: 8
                                color: root.look.inset
                                border.width: 1.5; border.color: root.look.ink
                                Column {
                                    anchors.centerIn: parent
                                    width: parent.width - 10
                                    spacing: 1
                                    Text {
                                        width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                        text: modelData.v; textFormat: Text.PlainText
                                        font: root.look.strongFont; color: root.look.text
                                    }
                                    Text {
                                        width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                        text: modelData.k.toUpperCase()
                                        font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black; font.letterSpacing: 0.5
                                        color: root.look.secondary
                                    }
                                }
                            }
                        }
                    }

                    // Sunrise & Sunset strip when provided by forecast
                    Row {
                        visible: !!(forecast.values.sunrise || forecast.values.sunset)
                        width: parent.width; spacing: 8
                        Tag { look: root.look; fill: root.look.yellow; label: "Sunrise " + (forecast.values.sunrise || "—") }
                        Tag { look: root.look; fill: root.look.orange; label: "Sunset " + (forecast.values.sunset || "—") }
                    }

                    // Collapsible 7-day forecast accordion list with week-normalized range bars + per-day drilldown
                    Rectangle {
                        id: dayContainer
                        width: parent.width
                        height: Math.min(296, Math.max(76, dayCol.implicitHeight + 14))
                        radius: 10
                        color: root.look.inset
                        border.width: 2; border.color: root.look.ink
                        clip: true

                        readonly property var dayItems: Array.from(forecast.days ?? [])
                        readonly property real weekLow: {
                            const vals = dayItems.map(d => Number(d.low)).filter(Number.isFinite)
                            return vals.length ? Math.min(...vals) : 0
                        }
                        readonly property real weekHigh: {
                            const vals = dayItems.map(d => Number(d.high)).filter(Number.isFinite)
                            return vals.length ? Math.max(...vals) : 30
                        }

                        Flickable {
                            id: dayScroll
                            anchors { fill: parent; margins: 7 }
                            contentWidth: width
                            contentHeight: dayCol.implicitHeight
                            interactive: contentHeight > height + 1
                            boundsBehavior: Flickable.StopAtBounds
                            clip: true
                            ScrollBar.vertical: BrutScrollBar { look: root.look }
                            SmoothWheel { flickable: dayScroll; step: 72 }

                            Column {
                                id: dayCol
                                width: dayScroll.width - (dayScroll.contentHeight > dayScroll.height + 1 ? 14 : 0)
                                spacing: 5

                                Text {
                                    visible: (forecast.days ?? []).length === 0
                                    width: parent.width; topPadding: 18
                                    horizontalAlignment: Text.AlignHCenter
                                    text: forecast.ready ? "Multi-day forecast unavailable for this location." : "Loading multi-day forecast…"
                                    font: root.look.smallFont; color: root.look.secondary
                                }

                                Repeater {
                                    model: Array.from(forecast.days ?? []).slice(0, 7)
                                    delegate: Rectangle {
                                        id: dRow
                                        required property var modelData
                                        required property int index
                                        readonly property bool expanded: popup.expandedDay === index
                                        readonly property var dayHours: {
                                            const raw = index === 0
                                                ? popup.todayHours
                                                : Array.from(forecast.hours?.[index] ?? [])
                                            if (raw.length <= 6) return raw
                                            const step = Math.max(1, Math.floor(raw.length / 6))
                                            const out = []
                                            for (let i = 0; i < raw.length && out.length < 6; i += step) out.push(raw[i])
                                            return out
                                        }
                                        readonly property real span: Math.max(1, dayContainer.weekHigh - dayContainer.weekLow)
                                        readonly property real startFrac: Number.isFinite(Number(modelData.low))
                                            ? Math.max(0, Math.min(1, (Number(modelData.low) - dayContainer.weekLow) / span)) : 0
                                        readonly property real endFrac: Number.isFinite(Number(modelData.high))
                                            ? Math.max(startFrac + 0.08, Math.min(1, (Number(modelData.high) - dayContainer.weekLow) / span)) : 1

                                        objectName: "weather-day-" + index
                                        width: dayCol.width
                                        height: dInner.implicitHeight + 8
                                        radius: 8
                                        color: expanded ? root.look.face : (index === 0 ? Qt.alpha(root.look.face, 0.7) : "transparent")
                                        border.width: expanded || index === 0 ? 1.5 : 0
                                        border.color: root.look.ink
                                        clip: true

                                        Column {
                                            id: dInner
                                            x: 6; y: 4
                                            width: parent.width - 12
                                            spacing: 8

                                            // Clickable summary row
                                            Item {
                                                width: parent.width; height: 28

                                                MouseArea {
                                                    objectName: "weather-day-toggle-" + dRow.index
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: popup.expandedDay = (popup.expandedDay === dRow.index ? -1 : dRow.index)
                                                }

                                                RowLayout {
                                                    anchors.fill: parent
                                                    spacing: 7

                                                    Text {
                                                        Layout.preferredWidth: 12
                                                        text: dRow.expanded ? "▾" : "▸"
                                                        font.pixelSize: 11; font.bold: true
                                                        color: root.look.secondary
                                                    }

                                                    Text {
                                                        Layout.preferredWidth: 44
                                                        text: dRow.index === 0 ? "Today"
                                                            : (typeof dRow.modelData.weekday === "number"
                                                                ? Qt.locale().dayName(dRow.modelData.weekday, Locale.ShortFormat)
                                                                : (dRow.modelData.dayName || ("Day " + (dRow.index + 1))))
                                                        font: root.look.strongFont; color: root.look.text
                                                    }

                                                    Image {
                                                        Layout.preferredWidth: 20; Layout.preferredHeight: 20
                                                        sourceSize: Qt.size(40, 40)
                                                        source: root.picture(dRow.modelData.condition ?? "")
                                                    }

                                                    Text {
                                                        Layout.preferredWidth: 30
                                                        horizontalAlignment: Text.AlignRight
                                                        text: dRow.modelData.lowText ?? (Number.isFinite(Number(dRow.modelData.low)) ? (Math.round(dRow.modelData.low) + "°") : "--")
                                                        font: root.look.smallFont; color: root.look.secondary
                                                    }

                                                    // Proportional week temperature range bar
                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.preferredHeight: 7
                                                        radius: 3.5
                                                        color: root.look.paper
                                                        border.width: 1; border.color: root.look.ink
                                                        Rectangle {
                                                            x: 1 + Math.round((parent.width - 2) * dRow.startFrac)
                                                            y: 1
                                                            width: Math.max(8, Math.round((parent.width - 2) * (dRow.endFrac - dRow.startFrac)))
                                                            height: parent.height - 2
                                                            radius: 2.5
                                                            color: dRow.index === 0 ? root.look.accent : root.look.sky
                                                        }
                                                    }

                                                    Text {
                                                        Layout.preferredWidth: 32
                                                        horizontalAlignment: Text.AlignRight
                                                        text: dRow.modelData.highText ?? (Number.isFinite(Number(dRow.modelData.high)) ? (Math.round(dRow.modelData.high) + "°") : "--")
                                                        font: root.look.strongFont; color: root.look.text
                                                    }
                                                }
                                            }

                                            // Collapsible per-day detailed breakdown
                                            Column {
                                                objectName: "weather-day-details-" + dRow.index
                                                visible: dRow.expanded
                                                width: parent.width
                                                bottomPadding: 6
                                                spacing: 8

                                                Rectangle { width: parent.width; height: 1; color: root.look.ink; opacity: 0.2 }

                                                Flow {
                                                    width: parent.width; spacing: 6
                                                    Tag {
                                                        visible: !!(dRow.modelData.text)
                                                        look: root.look; fill: root.look.yellow
                                                        label: dRow.modelData.text ?? ""
                                                    }
                                                    Tag {
                                                        visible: Number.isFinite(Number(dRow.modelData.precipitationChance))
                                                        look: root.look; fill: root.look.sky
                                                        label: "Rain " + Math.round(Number(dRow.modelData.precipitationChance)) + "%"
                                                    }
                                                    Tag {
                                                        look: root.look; fill: root.look.paper
                                                        label: "Range " + (dRow.modelData.lowText ?? (Math.round(Number(dRow.modelData.low || 0)) + "°"))
                                                            + " – " + (dRow.modelData.highText ?? (Math.round(Number(dRow.modelData.high || 0)) + "°"))
                                                    }
                                                }

                                                // Compact hourly breakdown for the expanded day when available
                                                Row {
                                                    id: hourlyBreakdown
                                                    visible: dRow.dayHours.length > 0
                                                    width: parent.width
                                                    spacing: 4
                                                    Repeater {
                                                        model: dRow.dayHours
                                                        delegate: Rectangle {
                                                            required property var modelData
                                                            width: Math.floor((hourlyBreakdown.width - 4 * Math.max(0, dRow.dayHours.length - 1)) / Math.max(1, dRow.dayHours.length))
                                                            height: 58; radius: 6
                                                            color: root.look.inset
                                                            border.width: 1; border.color: root.look.ink
                                                            Column {
                                                                anchors.centerIn: parent; spacing: 2
                                                                Text {
                                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                                    text: modelData.now ? "Now" : (modelData.timeText ?? "")
                                                                    font.family: "Segoe UI"; font.pixelSize: 9; font.bold: true
                                                                    color: root.look.secondary
                                                                }
                                                                Image {
                                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                                    width: 18; height: 18; sourceSize: Qt.size(36, 36)
                                                                    source: root.picture(modelData.condition ?? "")
                                                                }
                                                                Text {
                                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                                    text: modelData.temperatureText ?? (Number.isFinite(popup.tempNumber(modelData)) ? (Math.round(popup.tempNumber(modelData)) + "°") : "--")
                                                                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                                                    color: root.look.text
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
                        }
                    }
                }
            }
        }
    }
}
