pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import "../Model.js" as Model

TileContent {
    id: weatherRoot
    readonly property string weatherStyle: Model.desktopWeatherStyleIds.includes(spec.weatherStyle) ? spec.weatherStyle : "classic"
    readonly property WeatherForecast forecast: WeatherForecast {
        locationId: "weather"
        units: weatherRoot.spec.units === "imperial" ? "imperial" : "metric"
        hideDecimal: true
    }

    function weatherPicture(condition) {
        const files = {
            sunnyDay: "sunny-day", clearNight: "clear-night",
            cloudyDay: "cloudy-day", cloudyNight: "cloudy-night",
            foggyDay: "foggy", foggyNight: "foggy",
            drizzleDay: "drizzle", drizzleNight: "drizzle",
            rainyDay: "rainy-day", rainyNight: "rainy-night",
            snowyDay: "snowy", snowyNight: "snowy",
            thunderstormDay: "thunderstorm", thunderstormNight: "thunderstorm"
        }
        return Qt.resolvedUrl("../../BrutClock/icons/" + (files[condition] ?? "sunny-day") + ".svg")
    }


    readonly property string cityText: {
        const custom = String(Model.desktopCaption(weatherRoot.spec) ?? "").trim()
        if (custom) return custom.replace(/^'(.*)'$/, "$1")
        return weatherRoot.forecast?.location?.name || "Weather"
    }
    readonly property string tempText: weatherRoot.forecast?.ready ? (weatherRoot.forecast.values.temp ?? "--") : "--"
    component Temperature: Column {
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: -3 * weatherRoot.factor
        Text {
            anchors.right: parent.right
            text: weatherRoot.tempText
            font.family: "Segoe UI"; font.pixelSize: Math.max(18, Math.round(26 * weatherRoot.factor)); font.weight: Font.Black
            color: weatherRoot.fgColor
        }
        Text {
            objectName: "desktop-feels-like"
            anchors.right: parent.right
            visible: !!weatherRoot.feels
            text: "Feels like " + weatherRoot.feels
            font.family: "Segoe UI"; font.pixelSize: Math.max(9, Math.round(11 * weatherRoot.factor)); font.weight: Font.DemiBold
            color: weatherRoot.fgColor
        }
    }
    readonly property string feels: weatherRoot.forecast?.ready ? String(weatherRoot.forecast.values.feelslike ?? weatherRoot.forecast.values.apparent_temperature ?? "") : ""
    readonly property string condText: weatherRoot.forecast?.ready
        ? (weatherRoot.forecast.values.condition_text ?? "")
        : (weatherRoot.forecast?.hasLocation ? "Loading forecast…" : "Right-click to set city")
    readonly property var hourlySlice: {
        const up = Array.from(weatherRoot.forecast?.upcoming ?? [])
        const d0 = Array.from(weatherRoot.forecast?.hours?.[0] ?? [])
        const src = up.length >= d0.length ? up : d0
        return src.slice(0, 6)
    }
    readonly property var daySlice: Array.from(weatherRoot.forecast?.days ?? []).slice(0, 4)

    function hourTemp(item) {
        if (!item) return NaN
        if (typeof item.temperature === "number" && isFinite(item.temperature)) return item.temperature
        const p = parseFloat(String(item.temperatureText ?? "").replace(/[^\d.\-]/g, ""))
        return isFinite(p) ? p : NaN
    }

    // ---- LOOK 1: CLASSIC ----
    Item {
        objectName: "desktop-weather-classic"
        anchors.fill: parent
        visible: weatherRoot.weatherStyle === "classic"

        Text {
            id: weatherCity
            objectName: "desktop-weather-heading"
            width: parent.width
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: weatherRoot.cityText
            font.family: "Segoe UI"
            font.pixelSize: Math.max(11, Math.round(13 * weatherRoot.factor))
            font.weight: Font.Bold
            font.letterSpacing: 0.6
            color: weatherRoot.fgColor
        }

        Row {
            anchors { top: weatherCity.bottom; topMargin: 6; left: parent.left; right: parent.right }
            height: Math.round(56 * weatherRoot.factor)
            spacing: Math.round(10 * weatherRoot.factor)

            Image {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(46 * weatherRoot.factor)
                height: Math.round(46 * weatherRoot.factor)
                sourceSize: Qt.size(92, 92)
                source: weatherRoot.weatherPicture(weatherRoot.forecast?.condition ?? "")
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - Math.round(56 * weatherRoot.factor)
                spacing: 2

                Text {
                    objectName: "desktop-weather-temp"
                    width: parent.width
                    elide: Text.ElideRight
                    text: weatherRoot.tempText
                    textFormat: Text.PlainText
                    font.family: "Segoe UI"
                    font.pixelSize: Math.max(22, Math.round(34 * weatherRoot.factor))
                    font.weight: Font.Black
                    color: weatherRoot.fgColor
                }

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: weatherRoot.condText
                    textFormat: Text.PlainText
                    font.family: "Segoe UI"
                    font.pixelSize: Math.max(10, Math.round(12 * weatherRoot.factor))
                    font.weight: Font.Bold
                    color: weatherRoot.fgColor
                    opacity: 0.88
                }
            }
        }

        Text {
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: weatherRoot.forecast?.ready
                ? ("H " + (weatherRoot.forecast.values.max_temp ?? "") + " · L " + (weatherRoot.forecast.values.min_temp ?? "")
                    + (weatherRoot.feels ? "   ·   Feels " + weatherRoot.feels : "   ·   " + (weatherRoot.forecast.values.humidity ?? "")))
                : (weatherRoot.spec.units === "imperial" ? "Imperial (°F)" : "Metric (°C)")
            font.family: "Segoe UI"
            font.pixelSize: Math.max(10, Math.round(11 * weatherRoot.factor))
            font.weight: Font.Bold
            color: weatherRoot.fgColor
            opacity: 0.85
        }
    }

    // ---- LOOK 2: HOURLY GRAPH ----
    Item {
        id: graphLook
        objectName: "desktop-weather-graph"
        anchors.fill: parent
        visible: weatherRoot.weatherStyle === "graph"

        // Keep the condition separate from the temperature readout.
        Item {
            id: graphTop
            width: parent.width
            height: Math.round(44 * weatherRoot.factor)

            Row {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                spacing: Math.round(8 * weatherRoot.factor)
                Image {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(34 * weatherRoot.factor); height: Math.round(34 * weatherRoot.factor)
                    sourceSize: Qt.size(68, 68)
                    source: weatherRoot.weatherPicture(weatherRoot.forecast?.condition ?? "")
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0
                    Text {
                        width: Math.max(1, graphTop.width - graphTopTemp.width - Math.round(50 * weatherRoot.factor)); elide: Text.ElideRight; text: weatherRoot.cityText
                        font.family: "Segoe UI"; font.pixelSize: Math.max(10, Math.round(11 * weatherRoot.factor)); font.weight: Font.Bold
                        color: weatherRoot.fgColor
                    }
                    Text {
                        width: Math.max(1, graphTop.width - graphTopTemp.width - Math.round(50 * weatherRoot.factor)); elide: Text.ElideRight; text: weatherRoot.condText
                        font.family: "Segoe UI"; font.pixelSize: Math.max(9, Math.round(11 * weatherRoot.factor)); font.weight: Font.DemiBold
                        color: weatherRoot.fgColor
                    }
                }
            }
            Temperature { id: graphTopTemp }
        }

        // Neo-brutalist inset chart card with Catmull-Rom temperature curve
        Rectangle {
            id: graphFrame
            anchors { top: graphTop.bottom; topMargin: 8; left: parent.left; right: parent.right; bottom: parent.bottom }
            radius: 9
            color: weatherRoot.paletteSet.paper
            border.width: 2; border.color: weatherRoot.paletteSet.ink
            clip: true

            readonly property var pts: {
                if (weatherRoot.hourlySlice.length >= 2) {
                    return weatherRoot.hourlySlice.map((h, i) => ({
                        temp: weatherRoot.hourTemp(h),
                        tempLabel: h.temperatureText ?? (isFinite(weatherRoot.hourTemp(h)) ? (Math.round(weatherRoot.hourTemp(h)) + "°") : "--"),
                        timeLabel: h.now ? "Now" : String(h.timeText ?? ("+" + i + "h")).replace(/:00\s*/g, "")
                    }))
                }
                return [
                    { temp: 22, tempLabel: "22°", timeLabel: "Now" },
                    { temp: 24, tempLabel: "24°", timeLabel: "+2h" },
                    { temp: 26, tempLabel: "26°", timeLabel: "+4h" },
                    { temp: 25, tempLabel: "25°", timeLabel: "+6h" },
                    { temp: 23, tempLabel: "23°", timeLabel: "+8h" },
                    { temp: 21, tempLabel: "21°", timeLabel: "+10h" }
                ]
            }

            Canvas {
                id: wGraphCanvas
                anchors { fill: parent; topMargin: Math.round(18 * weatherRoot.factor); bottomMargin: Math.round(18 * weatherRoot.factor); leftMargin: 8; rightMargin: 8 }
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    const arr = graphFrame.pts
                    if (!arr || arr.length < 2 || width < 20 || height < 14) return
                    const nums = arr.map(p => p.temp).filter(Number.isFinite)
                    const lo = nums.length ? Math.min(...nums) : 0
                    const hi = nums.length ? Math.max(...nums) : 30
                    const span = Math.max(2, hi - lo)
                    const topY = 8
                    const botY = Math.max(topY + 8, height - 8)
                    const stepX = width / Math.max(1, arr.length)
                    const coords = []
                    for (let i = 0; i < arr.length; ++i) {
                        const v = Number.isFinite(arr[i].temp) ? arr[i].temp : (lo + span / 2)
                        const norm = (v - lo) / span
                        coords.push({ x: stepX * (i + 0.5), y: botY - norm * (botY - topY) })
                    }
                    const strokeCol = String(weatherRoot.paletteSet.accent)
                    const inkCol = String(weatherRoot.paletteSet.ink)
                    const hiCol = String(weatherRoot.paletteSet.yellow)
                    // Shaded area fill
                    ctx.beginPath()
                    ctx.moveTo(coords[0].x, height)
                    ctx.lineTo(coords[0].x, coords[0].y)
                    for (let i = 0; i < coords.length - 1; ++i) {
                        const p0 = coords[Math.max(0, i - 1)]
                        const p1 = coords[i]
                        const p2 = coords[i + 1]
                        const p3 = coords[Math.min(coords.length - 1, i + 2)]
                        ctx.bezierCurveTo(
                            p1.x + (p2.x - p0.x) * 0.18, Math.max(topY - 3, Math.min(botY + 3, p1.y + (p2.y - p0.y) * 0.18)),
                            p2.x - (p3.x - p1.x) * 0.18, Math.max(topY - 3, Math.min(botY + 3, p2.y - (p3.y - p1.y) * 0.18)),
                            p2.x, p2.y
                        )
                    }
                    ctx.lineTo(coords[coords.length - 1].x, height)
                    ctx.closePath()
                    const grad = ctx.createLinearGradient(0, topY, 0, height)
                    grad.addColorStop(0, Qt.alpha(weatherRoot.paletteSet.accent, 0.38))
                    grad.addColorStop(1, Qt.alpha(weatherRoot.paletteSet.accent, 0.04))
                    ctx.fillStyle = grad
                    ctx.fill()
                    // Curve stroke
                    ctx.beginPath()
                    ctx.moveTo(coords[0].x, coords[0].y)
                    for (let i = 0; i < coords.length - 1; ++i) {
                        const p0 = coords[Math.max(0, i - 1)]
                        const p1 = coords[i]
                        const p2 = coords[i + 1]
                        const p3 = coords[Math.min(coords.length - 1, i + 2)]
                        ctx.bezierCurveTo(
                            p1.x + (p2.x - p0.x) * 0.18, Math.max(topY - 3, Math.min(botY + 3, p1.y + (p2.y - p0.y) * 0.18)),
                            p2.x - (p3.x - p1.x) * 0.18, Math.max(topY - 3, Math.min(botY + 3, p2.y - (p3.y - p1.y) * 0.18)),
                            p2.x, p2.y
                        )
                    }
                    ctx.strokeStyle = strokeCol
                    ctx.lineWidth = 2.5
                    ctx.lineCap = "round"
                    ctx.stroke()
                    // Nodes
                    for (let i = 0; i < coords.length; ++i) {
                        ctx.beginPath()
                        ctx.arc(coords[i].x, coords[i].y, i === 0 ? 4.5 : 3, 0, Math.PI * 2)
                        ctx.fillStyle = i === 0 ? hiCol : strokeCol
                        ctx.fill()
                        ctx.lineWidth = 1.5
                        ctx.strokeStyle = inkCol
                        ctx.stroke()
                    }
                }
                Connections {
                    target: weatherRoot
                    function onWeatherStyleChanged() { wGraphCanvas.requestPaint() }
                    function onPaletteSetChanged() { wGraphCanvas.requestPaint() }
                    function onWidthChanged() { wGraphCanvas.requestPaint() }
                    function onHeightChanged() { wGraphCanvas.requestPaint() }
                    function onHourlySliceChanged() { wGraphCanvas.requestPaint() }
                }
            }

            // Top temperature labels + bottom hour labels
            Row {
                id: graphTopLabels
                anchors { top: parent.top; topMargin: 3; left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8 }
                Repeater {
                    model: graphFrame.pts
                    delegate: Text {
                        required property var modelData
                        required property int index
                        width: graphTopLabels.width / Math.max(1, graphFrame.pts.length)
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.tempLabel
                        font.family: "Segoe UI"; font.pixelSize: Math.max(9, Math.round(10 * weatherRoot.factor))
                        font.weight: index === 0 ? Font.Black : Font.Bold
                        color: weatherRoot.paletteSet.text
                    }
                }
            }
            Row {
                id: graphBotLabels
                anchors { bottom: parent.bottom; bottomMargin: 3; left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8 }
                Repeater {
                    model: graphFrame.pts
                    delegate: Text {
                        required property var modelData
                        required property int index
                        width: graphBotLabels.width / Math.max(1, graphFrame.pts.length)
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.timeLabel
                        font.family: "Segoe UI"; font.pixelSize: Math.max(8, Math.round(9 * weatherRoot.factor))
                        font.weight: index === 0 ? Font.Black : Font.Medium
                        color: index === 0 ? weatherRoot.paletteSet.text : weatherRoot.paletteSet.secondary
                    }
                }
            }
        }
    }

    // ---- LOOK 3: 5-DAY OUTLOOK ----
    Item {
        objectName: "desktop-weather-forecast"
        anchors.fill: parent
        visible: weatherRoot.weatherStyle === "forecast"

        Item {
            id: fcTop
            width: parent.width; height: Math.round(44 * weatherRoot.factor)
            Row {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                spacing: Math.round(8 * weatherRoot.factor)
                Image {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(34 * weatherRoot.factor); height: Math.round(34 * weatherRoot.factor)
                    sourceSize: Qt.size(68, 68)
                    source: weatherRoot.weatherPicture(weatherRoot.forecast?.condition ?? "")
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text { width: Math.max(1, fcTop.width - fcTopTemp.width - Math.round(50 * weatherRoot.factor)); elide: Text.ElideRight; text: weatherRoot.cityText; font.family: "Segoe UI"; font.pixelSize: Math.max(10, Math.round(12 * weatherRoot.factor)); font.weight: Font.Black; color: weatherRoot.fgColor }
                    Text { width: Math.max(1, fcTop.width - fcTopTemp.width - Math.round(50 * weatherRoot.factor)); elide: Text.ElideRight; text: weatherRoot.condText; font.family: "Segoe UI"; font.pixelSize: Math.max(9, Math.round(10 * weatherRoot.factor)); font.weight: Font.Bold; color: weatherRoot.fgColor }
                }
            }
            Temperature { id: fcTopTemp }
        }

        Rectangle {
            id: fcCard
            anchors { top: fcTop.bottom; topMargin: 8; left: parent.left; right: parent.right; bottom: parent.bottom }
            radius: 9
            color: weatherRoot.paletteSet.paper
            border.width: 2; border.color: weatherRoot.paletteSet.ink

            readonly property var rows: weatherRoot.daySlice.length > 0 ? weatherRoot.daySlice : [
                { label: "Today", condition: "sunnyDay", lowText: "24°", highText: "30°", low: 24, high: 30 },
                { label: "Thu", condition: "cloudyDay", lowText: "23°", highText: "29°", low: 23, high: 29 },
                { label: "Fri", condition: "rainyDay", lowText: "22°", highText: "27°", low: 22, high: 27 },
                { label: "Sat", condition: "sunnyDay", lowText: "24°", highText: "31°", low: 24, high: 31 }
            ]
            readonly property real wLo: {
                const ns = rows.map(r => Number(r.low)).filter(Number.isFinite)
                return ns.length ? Math.min(...ns) : 0
            }
            readonly property real wHi: {
                const ns = rows.map(r => Number(r.high)).filter(Number.isFinite)
                return ns.length ? Math.max(...ns) : 30
            }

            Column {
                id: fcCol
                anchors { fill: parent; margins: 8 }
                spacing: Math.max(3, Math.round(4 * weatherRoot.factor))
                Repeater {
                    model: fcCard.rows
                    delegate: Item {
                        id: fRow
                        required property var modelData
                        required property int index
                        readonly property real span: Math.max(1, fcCard.wHi - fcCard.wLo)
                        readonly property real sF: Number.isFinite(Number(modelData.low)) ? Math.max(0, Math.min(1, (Number(modelData.low) - fcCard.wLo) / span)) : 0
                        readonly property real eF: Number.isFinite(Number(modelData.high)) ? Math.max(sF + 0.12, Math.min(1, (Number(modelData.high) - fcCard.wLo) / span)) : 1
                        width: fcCol.width
                        height: Math.max(20, Math.floor((fcCol.height - 12) / 4))

                        Text {
                            x: 0; width: Math.round(42 * weatherRoot.factor); anchors.verticalCenter: parent.verticalCenter
                            text: fRow.index === 0 ? "Today"
                                : (typeof fRow.modelData.weekday === "number"
                                    ? Qt.locale().dayName(fRow.modelData.weekday, Locale.ShortFormat)
                                    : (fRow.modelData.label || fRow.modelData.dayName || ("D+" + fRow.index)))
                            font.family: "Segoe UI"; font.pixelSize: Math.max(9, Math.round(11 * weatherRoot.factor))
                            font.weight: fRow.index === 0 ? Font.Black : Font.Bold
                            color: weatherRoot.paletteSet.text
                        }
                        Image {
                            x: Math.round(46 * weatherRoot.factor); anchors.verticalCenter: parent.verticalCenter
                            width: Math.round(18 * weatherRoot.factor); height: Math.round(18 * weatherRoot.factor)
                            sourceSize: Qt.size(36, 36)
                            source: weatherRoot.weatherPicture(fRow.modelData.condition ?? "")
                        }
                        Text {
                            x: Math.round(68 * weatherRoot.factor); width: Math.round(28 * weatherRoot.factor); anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            text: fRow.modelData.lowText ?? (Number.isFinite(Number(fRow.modelData.low)) ? (Math.round(Number(fRow.modelData.low)) + "°") : "--")
                            font.family: "Segoe UI"; font.pixelSize: Math.max(9, Math.round(10 * weatherRoot.factor)); font.weight: Font.Bold
                            color: weatherRoot.paletteSet.secondary
                        }
                        Rectangle {
                            x: Math.round(102 * weatherRoot.factor)
                            width: Math.max(24, parent.width - Math.round(140 * weatherRoot.factor))
                            height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter
                            color: weatherRoot.paletteSet.inset; border.width: 1; border.color: weatherRoot.paletteSet.ink
                            Rectangle {
                                x: 1 + Math.round((parent.width - 2) * fRow.sF); y: 1
                                width: Math.max(6, Math.round((parent.width - 2) * (fRow.eF - fRow.sF)))
                                height: parent.height - 2; radius: 2
                                color: fRow.index === 0 ? weatherRoot.paletteSet.accent : weatherRoot.paletteSet.sky
                            }
                        }
                        Text {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            width: Math.round(30 * weatherRoot.factor); horizontalAlignment: Text.AlignRight
                            text: fRow.modelData.highText ?? (Number.isFinite(Number(fRow.modelData.high)) ? (Math.round(Number(fRow.modelData.high)) + "°") : "--")
                            font.family: "Segoe UI"; font.pixelSize: Math.max(9, Math.round(11 * weatherRoot.factor)); font.weight: Font.Black
                            color: weatherRoot.paletteSet.text
                        }
                    }
                }
            }
        }
    }

    // ---- LOOK 4: MINIMAL ----
    Item {
        objectName: "desktop-weather-minimal"
        anchors.fill: parent
        visible: weatherRoot.weatherStyle === "minimal"

        Row {
            anchors.centerIn: parent
            spacing: Math.round(10 * weatherRoot.factor)

            Image {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(44 * weatherRoot.factor); height: Math.round(44 * weatherRoot.factor)
                sourceSize: Qt.size(88, 88)
                source: weatherRoot.weatherPicture(weatherRoot.forecast?.condition ?? "")
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0
                Text {
                    text: weatherRoot.tempText
                    font.family: "Segoe UI"; font.pixelSize: Math.max(26, Math.round(38 * weatherRoot.factor)); font.weight: Font.Black
                    color: weatherRoot.fgColor
                }
                Text {
                    text: weatherRoot.cityText
                    font.family: "Segoe UI"; font.pixelSize: Math.max(10, Math.round(11 * weatherRoot.factor)); font.weight: Font.Bold
                    color: weatherRoot.fgColor; opacity: 0.85
                }
            }
        }
    }
}
