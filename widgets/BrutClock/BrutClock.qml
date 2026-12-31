pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../BrutKit"
import "../Agenda"
import "../BrutSkin"
import "../BrutShell"

// Neo-brutalist Clock widget:
// - Customizable popup sections: Hero Time (+ optional Analog Dial), World Clocks, Interactive Calendar, and Weather
// - Configurable left-click action: open Clock popup OR open the Dashboard directly (right/middle-click opens the alternate)
Label {
    id: root

    component Settings: QtObject {
        required property Theme theme

        property string format: "HH:mm"
        property string dateFormat: "dddd, MMM d"
        property string orientation: "vertical" // Popup orientation: "vertical", "horizontal", "auto"
        property string clickAction: "dashboard" // "dashboard" or "popup"
        property bool showAnalog: true
        property bool showCalendar: true
        property bool showPopupWeather: true
        // "" for Windows' language
        property string locale: ""
        // The same id as YASB's Weather widget, so both show one place
        property string locationId: "weather"
        // metric or imperial
        property string units: "metric"
        property int hours: 5
        property int cardWidth: 364
        property int shadow: 6
        property color barTextColor: theme.colors.textOnAccent
        property color faceColor: theme.colors.card
        property color insetColor: theme.colors.backgroundSecondary
        property color inkColor: theme.popup.border
        property color textColor: theme.colors.text
        property color secondaryColor: theme.colors.textSecondary
        property color tertiaryColor: theme.colors.textTertiary
        property color accentColor: theme.colors.accent
        property color handColor: theme.colors.critical
        property real popupGap: theme.popup.gap
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        property font popupFont
        popupFont.family: theme.popup.font.family
        popupFont.pixelSize: 13
        property font timeFont
        timeFont.family: theme.popup.font.family
        timeFont.pixelSize: 46
        timeFont.weight: 800
        property font temperatureFont
        temperatureFont.family: theme.popup.font.family
        temperatureFont.pixelSize: 40
        temperatureFont.weight: 800
        property font titleFont
        titleFont.family: theme.popup.font.family
        titleFont.pixelSize: 17
        titleFont.weight: 800
        property font strongFont
        strongFont.family: theme.popup.font.family
        strongFont.pixelSize: 13
        strongFont.weight: 700
        property font smallFont
        smallFont.family: theme.popup.font.family
        smallFont.pixelSize: 11
        smallFont.weight: 600
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: root.theme
    }

    readonly property Look look: Look {
        theme: root.theme
    }

    property date now: new Date()
    readonly property bool popupOpen: popup.visible || (settings.clickAction === "dashboard" && !!(Shell.dashboardDrawer?.visible))
    readonly property bool stacked: bar.vertical
    readonly property bool widePopup: (settings.orientation === "horizontal" || (settings.orientation === "auto" && !bar.vertical))
        && (settings.showCalendar || settings.showPopupWeather)
    readonly property var shownLocale: settings.locale ? Qt.locale(settings.locale) : Qt.locale()

    function stamp(pattern: string): string {
        return now.toLocaleString(shownLocale, pattern)
    }

    function popupTimeText(): string {
        return stamp(settings.format || "HH:mm")
    }

    function greeting(): string {
        const hour = now.getHours()
        if (hour < 5)
            return qsTr("Good night")
        if (hour < 12)
            return qsTr("Good morning")
        if (hour < 18)
            return qsTr("Good afternoon")
        return qsTr("Good evening")
    }

    // The ISO week: the one that holds this week's Thursday
    function weekNumber(date: date): int {
        const day = new Date(date.getFullYear(), date.getMonth(), date.getDate())
        day.setDate(day.getDate() + 3 - (day.getDay() + 6) % 7)
        const first = new Date(day.getFullYear(), 0, 4)
        return 1 + Math.round(((day - first) / 86400000 - 3 + (first.getDay() + 6) % 7) / 7)
    }

    function dayOfYear(date: date): int {
        const start = new Date(date.getFullYear(), 0, 0)
        return Math.floor((date - start) / 86400000)
    }

    function picture(condition: string): url {
        const files = {
            sunnyDay: "sunny-day", clearNight: "clear-night", cloudyDay: "cloudy-day", cloudyNight: "cloudy-night",
            foggyDay: "foggy", foggyNight: "foggy", drizzleDay: "drizzle", drizzleNight: "drizzle",
            rainyDay: "rainy-day", rainyNight: "rainy-night", snowyDay: "snowy", snowyNight: "snowy",
            thunderstormDay: "thunderstorm", thunderstormNight: "thunderstorm"
        }
        return Qt.resolvedUrl(`icons/${files[condition] ?? "sunny-day"}.svg`)
    }

    function placePopup() {
        Shell.placePopup(popup, root, bar, "center")
    }

    function openDashboardFromClock() {
        if (popup.visible) popup.close()
        const scrs = Qt.application.screens
        const disp = scrs.find(s => s.name === bar.screenName) ?? scrs[0]
        const point = root.mapToGlobal(0, 0)
        Shell.openDashboard(disp, bar.edge, "center", true, Qt.rect(point.x, point.y, root.width, root.height))
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        now = new Date()
        popup.month = now.getMonth()
        popup.year = now.getFullYear()
        popup.selectedDate = new Date(now.getFullYear(), now.getMonth(), now.getDate())
        popup.picking = false
        popup.syncingCalendar = false
        placePopup()
        popup.open()
        Qt.callLater(() => {
            if (popup.visible)
                root.placePopup()
        })
    }

    function activatePrimary() {
        if (settings.clickAction === "dashboard") openDashboardFromClock()
        else togglePopup()
    }

    function activateAlternate() {
        if (settings.clickAction === "dashboard") togglePopup()
        else openDashboardFromClock()
    }

    horizontalAlignment: Text.AlignHCenter
    textFormat: Text.PlainText
    readonly property string formatted: stamp(settings.format || "HH:mm")
    text: stacked ? formatted.replace(/[: ]/g, "\n") : formatted
    lineHeight: stacked ? 0.90 : 1.0
    fontSizeMode: stacked ? Text.Fit : Text.FixedSize
    minimumPixelSize: 8
    color: settings.barTextColor
    verticalAlignment: Text.AlignVCenter
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: settings.clickAction === "dashboard"
        ? (formatted + " — Open Dashboard")
        : (formatted + " — Open Clock & Calendar")
    Accessible.onPressAction: activatePrimary()
    Keys.onReturnPressed: activatePrimary()
    Keys.onSpacePressed: activatePrimary()

    Component.onDestruction: popup.hide()

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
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
            if (!root.Window.window?.visible)
                popup.hide()
        }
        function onXChanged() { if (popup.visible) root.placePopup() }
        function onYChanged() { if (popup.visible) root.placePopup() }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) root.activateAlternate()
            else root.activatePrimary()
        }
    }

    MotionPopup {
        id: popup
        objectName: "clock-popup"
        title: "Clock"

        property int month: 0
        property int year: 2000
        property date selectedDate: new Date()
        property bool picking: false
        readonly property bool searching: picking || !forecast.hasLocation
        readonly property bool viewingTodayMonth: month === root.now.getMonth() && year === root.now.getFullYear()

        function showMonth(offset: int) {
            const shown = new Date(year, month + offset, 1)
            month = shown.getMonth()
            year = shown.getFullYear()
        }

        function jumpToday() {
            const d = new Date()
            month = d.getMonth()
            year = d.getFullYear()
            selectedDate = new Date(d.getFullYear(), d.getMonth(), d.getDate())
        }

        readonly property int colGap: Skin.popupConnected ? 8 : 12
        readonly property int totalCardWidth: root.widePopup ? (root.settings.cardWidth * 2 + colGap) : root.settings.cardWidth
        readonly property real maxPopupHeight: Math.max(340, (root.Screen?.desktopAvailableHeight ?? 900) - 24)
        property bool flushLeft: false
        property bool flushRight: false
        property bool flushTop: false
        property bool flushBottom: false
        width: totalCardWidth + (Skin.popupConnected ? 0 : root.settings.shadow)
        height: Math.min(cards.implicitHeight + (Skin.popupConnected ? 0 : root.settings.shadow), maxPopupHeight)
        anchor: root
        theme: root.theme
        font: root.settings.popupFont
        backdropItem: backdropProxy
        property bool syncingCalendar: false
        onHeightChanged: if (visible) root.placePopup()
        onWidthChanged: if (visible) root.placePopup()
        onVisibleChanged: {
            if (!visible)
                reveal = 0
            else
                Qt.callLater(root.placePopup)
        }

        Item {
            id: surface

            anchors.fill: parent

            Rectangle {
                id: backdropProxy
                width: popup.totalCardWidth
                height: Math.max(0, popup.height - (Skin.popupConnected ? 0 : root.settings.shadow))
                color: "transparent"
                radius: root.look.radius
                readonly property bool conn: Skin.popupConnected
                topLeftRadius: conn && (root.bar.edge === "top" || root.bar.edge === "left" || popup.flushTop || popup.flushLeft) ? 0 : radius
                topRightRadius: conn && (root.bar.edge === "top" || root.bar.edge === "right" || popup.flushTop || popup.flushRight) ? 0 : radius
                bottomLeftRadius: conn && (root.bar.edge === "bottom" || root.bar.edge === "left" || popup.flushBottom || popup.flushLeft) ? 0 : radius
                bottomRightRadius: conn && (root.bar.edge === "bottom" || root.bar.edge === "right" || popup.flushBottom || popup.flushRight) ? 0 : radius
            }

            Flickable {
                id: clockScroll
                anchors.fill: parent
                contentWidth: width
                contentHeight: cards.implicitHeight + (Skin.popupConnected ? 0 : root.settings.shadow)
                interactive: contentHeight > height + 1
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                ScrollBar.vertical: BrutScrollBar { look: root.look }
                SmoothWheel { flickable: clockScroll; step: 92 }

                // Vertical stacked column OR balanced 2-column Horizontal landscape bento!
                Grid {
                    id: cards
                    objectName: "clock-popup-cards"
                    columns: root.widePopup ? 2 : 1
                    columnSpacing: popup.colGap
                    rowSpacing: popup.colGap
                    width: popup.totalCardWidth
                    onImplicitHeightChanged: if (popup.visible) Qt.callLater(root.placePopup)

                    Column {
                        id: primaryCol
                        width: root.settings.cardWidth
                        spacing: popup.colGap

                    // ==================== 1. HERO TIME CARD ====================
                    Card {
                        look: root.look
                        width: root.settings.cardWidth
                        attachEdge: root.bar.edge
                        flushLeft: popup.flushLeft
                        flushTop: popup.flushTop
                        flushBottom: popup.flushBottom
                        spacing: 10

                        // Top header bar: Greeting & Calendar week/day info
                        RowLayout {
                            width: parent.width
                            spacing: 6

                            Column {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    text: root.greeting().toUpperCase()
                                    font.family: root.settings.smallFont.family
                                    font.pixelSize: 10
                                    font.weight: Font.Black
                                    font.letterSpacing: 1
                                    color: root.settings.secondaryColor
                                }
                                Text {
                                    text: qsTr("Week %1 · Day %2").arg(root.weekNumber(root.now)).arg(root.dayOfYear(root.now))
                                    font: root.settings.smallFont
                                    color: root.settings.tertiaryColor
                                }
                            }
                        }

                        // Main Digital Time + Optional Neo-Brutalist Analog Face
                        RowLayout {
                            width: parent.width
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.topMargin: 2
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 8
                                    clip: true

                                    Text {
                                        objectName: "clock-hero-time"
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        Layout.alignment: Qt.AlignVCenter
                                        textFormat: Text.PlainText
                                        text: root.popupTimeText()
                                        font: root.settings.timeFont
                                        fontSizeMode: Text.HorizontalFit
                                        minimumPixelSize: 16
                                        elide: Text.ElideRight
                                        color: root.settings.textColor
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    text: root.stamp(root.settings.dateFormat || "dddd, MMM d")
                                    font: root.settings.strongFont
                                    color: root.settings.textColor
                                }
                            }

                            // Crisp neo-brutalist analog clock dial
                            Item {
                                id: face
                                objectName: "clock-analog-dial"
                                visible: root.settings.showAnalog
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: 86
                                implicitHeight: 86

                                Rectangle {
                                    x: 3; y: 3
                                    width: parent.width; height: parent.height
                                    radius: width / 2
                                    color: root.settings.inkColor
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: width / 2
                                    color: root.settings.insetColor
                                    border.width: 3
                                    border.color: root.settings.inkColor
                                }

                                Repeater {
                                    model: 12
                                    delegate: Item {
                                        required property int index
                                        anchors.fill: parent
                                        rotation: index * 30
                                        Rectangle {
                                            x: (parent.width - width) / 2
                                            y: 6
                                            width: parent.index % 3 === 0 ? 4 : 2
                                            height: parent.index % 3 === 0 ? 7 : 4
                                            radius: width / 2
                                            color: parent.index % 3 === 0 ? root.settings.accentColor : root.settings.textColor
                                        }
                                    }
                                }

                                Repeater {
                                    model: [
                                        { angle: (root.now.getHours() % 12 + root.now.getMinutes() / 60) * 30, length: 22, thickness: 4, second: false },
                                        { angle: root.now.getMinutes() * 6, length: 30, thickness: 3, second: false },
                                        { angle: root.now.getSeconds() * 6, length: 34, thickness: 2, second: true }
                                    ]
                                    delegate: Item {
                                        id: hand
                                        required property var modelData
                                        anchors.fill: parent
                                        rotation: modelData.angle
                                        Rectangle {
                                            x: (parent.width - width) / 2
                                            y: parent.height / 2 - height
                                            width: hand.modelData.thickness
                                            height: hand.modelData.length
                                            radius: width / 2
                                            antialiasing: true
                                            color: hand.modelData.second ? root.settings.handColor : root.settings.textColor
                                        }
                                    }
                                }

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 9; height: 9; radius: 4.5
                                    color: root.settings.handColor
                                    border.width: 2; border.color: root.settings.inkColor
                                }
                            }
                        }
                    }

                    // ==================== 2. WEATHER CARD (stays in left column beside Calendar in Horizontal mode) ====================
                    Card {
                        objectName: "clock-weather-card"
                        visible: root.settings.showPopupWeather && root.widePopup
                        look: root.look
                        width: root.settings.cardWidth
                        attachEdge: Skin.popupConnected ? "none" : ""
                        flushLeft: popup.flushLeft
                        flushBottom: popup.flushBottom

                        Column {
                            width: parent.width
                            spacing: 10

                            RowLayout {
                                width: parent.width
                                spacing: 10
                                Image {
                                    Layout.preferredWidth: 46; Layout.preferredHeight: 46
                                    sourceSize: Qt.size(92, 92)
                                    source: root.picture(forecast.condition)
                                }
                                Text {
                                    text: forecast.values.temp
                                    font.family: root.settings.temperatureFont.family; font.pixelSize: 34; font.weight: 800
                                    color: root.settings.textColor
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 2
                                    Text {
                                        Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
                                        text: forecast.values.condition_text
                                        font: root.settings.strongFont; color: root.settings.textColor
                                    }
                                    Text {
                                        Layout.fillWidth: true; horizontalAlignment: Text.AlignRight
                                        text: (forecast.values.feelslike ? qsTr("Feels %1  ").arg(forecast.values.feelslike) : "") + `H ${forecast.values.max_temp}  L ${forecast.values.min_temp}`
                                        font: root.settings.smallFont; color: root.settings.secondaryColor
                                    }
                                }
                            }

                            RowLayout {
                                width: parent.width; spacing: 8
                                Tag { look: root.look; label: qsTr("Humidity %1").arg(forecast.values.humidity) }
                                Tag { look: root.look; label: qsTr("Wind %1").arg(forecast.values.wind) }
                                Item { Layout.fillWidth: true }
                                Tag { look: root.look; fill: root.look.face; label: forecast.location.name || qsTr("City") }
                            }
                        }
                    }
                    } // end primaryCol

                    Column {
                        id: secondaryCol
                        width: root.settings.cardWidth
                        spacing: popup.colGap

                    // ==================== 2. INTERACTIVE CALENDAR CARD ====================
                    Card {
                        objectName: "clock-calendar-card"
                        visible: root.settings.showCalendar
                        look: root.look
                        width: root.settings.cardWidth
                        attachEdge: root.widePopup ? root.bar.edge : ""
                        flushRight: popup.flushRight

                        Column {
                            width: parent.width
                            spacing: 10

                            RowLayout {
                                width: parent.width - 3
                                spacing: 6

                                Text {
                                    Layout.fillWidth: true
                                    text: `${root.shownLocale.standaloneMonthName(popup.month)} ${popup.year}`
                                    font: root.settings.titleFont
                                    color: root.settings.textColor
                                }

                                Raised {
                                    objectName: "clock-cal-today"
                                    visible: !popup.viewingTodayMonth
                                    look: root.look; height: 26
                                    label: "Today"
                                    fill: root.look.yellow
                                    onClicked: popup.jumpToday()
                                }

                                Raised {
                                    look: root.look; height: 26; width: 28
                                    glyph: "\ue76b"; glyphSize: 11
                                    Accessible.name: "Previous month"
                                    onClicked: popup.showMonth(-1)
                                }

                                Raised {
                                    look: root.look; height: 26; width: 28
                                    glyph: "\ue76c"; glyphSize: 11
                                    Accessible.name: "Next month"
                                    onClicked: popup.showMonth(1)
                                }
                            }

                            Raised {
                                objectName: "clock-calendar-sync"
                                look: root.look; width: parent.width; height: 28
                                label: popup.syncingCalendar ? "Close calendar sync" : "Sync calendars"
                                onClicked: popup.syncingCalendar = !popup.syncingCalendar
                            }
                            Loader {
                                active: popup.syncingCalendar
                                visible: active
                                width: parent.width
                                sourceComponent: AgendaPanel { kit: root.look; feeds: true; feedsOnly: true }
                            }
                            DayOfWeekRow {
                                width: parent.width
                                locale: root.shownLocale

                                delegate: Text {
                                    required property string shortName
                                    text: shortName.toUpperCase()
                                    font.family: root.settings.smallFont.family
                                    font.pixelSize: 10
                                    font.weight: Font.Black
                                    color: root.settings.tertiaryColor
                                    horizontalAlignment: Text.AlignHCenter
                                }
                            }

                            MonthGrid {
                                id: grid

                                width: parent.width
                                height: 6 * 32
                                month: popup.month
                                year: popup.year
                                locale: root.shownLocale

                                delegate: Item {
                                    id: day
                                    required property var model
                                    readonly property bool today: model.date.getDate() === root.now.getDate()
                                        && model.date.getMonth() === root.now.getMonth()
                                        && model.date.getFullYear() === root.now.getFullYear()
                                    readonly property bool isSelected: model.date.getDate() === popup.selectedDate.getDate()
                                        && model.date.getMonth() === popup.selectedDate.getMonth()
                                        && model.date.getFullYear() === popup.selectedDate.getFullYear()
                                    readonly property bool inMonth: model.month === grid.month

                                    Rectangle {
                                        x: number.x + 2; y: number.y + 2
                                        width: number.width; height: number.height
                                        radius: number.radius
                                        visible: day.today || day.isSelected
                                        color: root.settings.inkColor
                                    }

                                    Rectangle {
                                        id: number
                                        anchors.centerIn: parent
                                        width: 30; height: 28; radius: 8
                                        color: day.today ? root.settings.accentColor
                                            : day.isSelected ? root.look.yellow
                                            : dayMouse.containsMouse ? root.look.highlight
                                            : "transparent"
                                        border.width: day.today || day.isSelected || dayMouse.containsMouse ? 2 : 0
                                        border.color: root.settings.inkColor

                                        Text {
                                            anchors.centerIn: parent
                                            text: day.model.day
                                            font: root.settings.strongFont
                                            color: day.today || day.isSelected ? root.look.onFill
                                                : day.inMonth ? root.settings.textColor : root.settings.tertiaryColor
                                            opacity: day.inMonth ? 1 : 0.45
                                        }
                                    }

                                    MouseArea {
                                        id: dayMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            popup.selectedDate = day.model.date
                                            if (!day.inMonth) {
                                                popup.month = day.model.date.getMonth()
                                                popup.year = day.model.date.getFullYear()
                                            }
                                        }
                                    }
                                }
                            }

                            Column {
                                width: parent.width; spacing: 4
                                readonly property var events: {
                                    const rev = AgendaStore.revision
                                    return AgendaStore.itemsFor(popup.selectedDate)
                                }
                                Repeater {
                                    model: parent.events.slice(0, 3)
                                    delegate: Text {
                                        required property var modelData
                                        width: parent.width
                                        color: root.look.text; font: root.look.strongFont; textFormat: Text.PlainText
                                        text: (modelData.allDay ? "All day" : Qt.formatTime(new Date(modelData.start), "HH:mm")) + "   " + modelData.title
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                            // Selected date summary strip
                            Rectangle {
                                width: parent.width; height: 30; radius: 8
                                color: root.settings.insetColor
                                border.width: 1.5; border.color: root.settings.inkColor
                                Text {
                                    x: 10; anchors.verticalCenter: parent.verticalCenter
                                    text: popup.selectedDate.toLocaleString(root.shownLocale, "ddd, d MMM yyyy")
                                    font: root.settings.smallFont; color: root.settings.textColor
                                }
                                Text {
                                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                    text: qsTr("Week %1").arg(root.weekNumber(popup.selectedDate))
                                    font: root.settings.smallFont; color: root.settings.secondaryColor
                                }
                            }
                        }
                    }

                    // ==================== 3. WEATHER CARD (Vertical mode) ====================
                    Card {
                        objectName: "clock-weather-card"
                        visible: root.settings.showPopupWeather && !root.widePopup
                        look: root.look
                        width: root.settings.cardWidth

                        Column {
                            width: parent.width
                            spacing: 10

                            Column {
                                visible: popup.searching
                                width: parent.width
                                spacing: 10

                                RowLayout {
                                    width: parent.width
                                    Text {
                                        Layout.fillWidth: true
                                        text: qsTr("Weather for which city?")
                                        font: root.settings.titleFont
                                        color: root.settings.textColor
                                    }
                                    Raised {
                                        visible: forecast.hasLocation
                                        look: root.look
                                        glyph: "\ue711"
                                        onClicked: popup.picking = false
                                    }
                                }

                                BrutField {
                                    id: query
                                    width: parent.width - 3
                                    look: root.look
                                    placeholderText: qsTr("Type a city name")
                                    onTextChanged: forecast.search(text)
                                }

                                Text {
                                    visible: text !== ""
                                    width: parent.width
                                    wrapMode: Text.Wrap
                                    text: forecast.searching ? qsTr("Searching...") : forecast.searchError
                                    font: root.settings.smallFont
                                    color: root.settings.secondaryColor
                                }

                                Repeater {
                                    model: forecast.searchResults.slice(0, 4)
                                    delegate: Raised {
                                        required property var modelData
                                        look: root.look
                                        width: parent.width - 3
                                        label: {
                                            const full = modelData.country ? `${modelData.name}, ${modelData.country}` : modelData.name
                                            return full.length > 34 ? `${full.slice(0, 33)}…` : full
                                        }
                                        onClicked: {
                                            forecast.setLocation(modelData)
                                            popup.picking = false
                                            query.text = ""
                                        }
                                    }
                                }
                            }

                            Column {
                                visible: !popup.searching
                                width: parent.width
                                spacing: 10

                                RowLayout {
                                    width: parent.width
                                    spacing: 10

                                    Image {
                                        Layout.preferredWidth: 52
                                        Layout.preferredHeight: 52
                                        sourceSize: Qt.size(104, 104)
                                        source: root.picture(forecast.condition)
                                    }

                                    Text {
                                        text: forecast.values.temp
                                        font: root.settings.temperatureFont
                                        color: root.settings.textColor
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignRight
                                            elide: Text.ElideRight
                                            text: forecast.values.condition_text
                                            font: root.settings.strongFont
                                            color: root.settings.textColor
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignRight
                                            text: (forecast.values.feelslike ? qsTr("Feels %1  ").arg(forecast.values.feelslike) : "") + `H ${forecast.values.max_temp}  L ${forecast.values.min_temp}`
                                            font: root.settings.smallFont
                                            color: root.settings.secondaryColor
                                        }
                                    }
                                }

                                RowLayout {
                                    width: parent.width
                                    spacing: 8
                                    Tag { look: root.look; label: qsTr("Humidity %1").arg(forecast.values.humidity) }
                                    Tag { look: root.look; label: qsTr("Wind %1").arg(forecast.values.wind) }
                                    Item { Layout.fillWidth: true }
                                    Raised {
                                        look: root.look; height: 24
                                        label: forecast.location.name || qsTr("City")
                                        onClicked: {
                                            popup.picking = true
                                            query.forceActiveFocus()
                                        }
                                    }
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 82
                                    radius: 10
                                    color: root.settings.insetColor
                                    border.width: 2
                                    border.color: root.settings.inkColor

                                    Row {
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        Repeater {
                                            model: Array.from(forecast.upcoming ?? []).slice(0, root.settings.hours)
                                            delegate: Column {
                                                id: hour
                                                required property var modelData
                                                width: parent.width / root.settings.hours
                                                spacing: 2
                                                Text {
                                                    width: parent.width
                                                    horizontalAlignment: Text.AlignHCenter
                                                    text: hour.modelData.now ? qsTr("Now") : hour.modelData.timeText
                                                    font: root.settings.smallFont
                                                    color: root.settings.secondaryColor
                                                }
                                                Image {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: 28; height: 28
                                                    sourceSize: Qt.size(56, 56)
                                                    source: root.picture(hour.modelData.condition)
                                                }
                                                Text {
                                                    width: parent.width
                                                    horizontalAlignment: Text.AlignHCenter
                                                    text: hour.modelData.temperatureText
                                                    font: root.settings.strongFont
                                                    color: root.settings.textColor
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        width: parent.width - 16
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.Wrap
                                        visible: !forecast.ready
                                        text: forecast.error || qsTr("Loading the forecast...")
                                        font: root.settings.smallFont
                                        color: root.settings.secondaryColor
                                    }
                                }
                            }
                        }
                    }
                    } // end secondaryCol
                }
            }
        }
    }
}
