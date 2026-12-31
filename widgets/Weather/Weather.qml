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
        id: forecastService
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
            source: root.picture(forecastService.condition)
        }

        Text {
            visible: root.settings.showTemp || !root.settings.showIcon
            Layout.alignment: Qt.AlignCenter
            text: forecastService.ready ? (forecastService.values.temp || "--")
                : (forecastService.hasLocation ? "…" : "--")
            textFormat: Text.PlainText
            font: root.theme.bar.font
            color: root.settings.textColor
        }

        Text {
            visible: !root.bar.vertical && root.settings.showCondition && forecastService.ready && !!(forecastService.values.condition_text)
            Layout.alignment: Qt.AlignCenter
            Layout.maximumWidth: 112
            elide: Text.ElideRight
            text: forecastService.values.condition_text ?? ""
            textFormat: Text.PlainText
            font: root.look.smallFont
            color: root.settings.textColor
        }
    }

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: forecastService.ready
        ? ("Weather " + (forecastService.location.name ?? "") + " " + (forecastService.values.temp ?? ""))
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

    MotionPopup {
        id: popup
        objectName: "weather-popup"
        property alias picking: panel.picking
        property alias activeTab: panel.activeTab
        property alias selectedHour: panel.selectedHour
        property alias expandedDay: panel.expandedDay
        property bool flushLeft: false
        property bool flushRight: false
        property bool flushTop: false
        property bool flushBottom: false
        readonly property real maxH: Math.max(340, (root.Screen?.desktopAvailableHeight ?? 840) - 24)

        title: "Weather"
        anchor: root
        theme: root.theme
        backdropItem: card.backdropTarget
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

            ForecastPanel {
                id: panel
                width: parent.width
                look: root.look
                forecast: forecastService
                picture: root.picture
                hours: root.settings.hours
            }
        }
    }
}
