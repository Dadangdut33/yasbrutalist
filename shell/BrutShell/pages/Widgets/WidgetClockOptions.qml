pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../Model.js" as Model
import "../../../BrutKit"

Column {
    required property var page
    visible: page.activeWidget === "BrutClock"
    width: parent.width
    spacing: 14

    Text { text: "Clock & date format"; font: page.kit.strongFont; color: page.kit.text }

    Grid {
        id: clkFmtGrid
        width: parent.width
        columns: width >= 430 ? 2 : 1
        columnSpacing: 12
        rowSpacing: 12
        readonly property real cellW: Math.floor((width - columnSpacing * (columns - 1)) / columns)
        Repeater {
            model: [
                { key: "format", caption: "Bar & popup time format", fallback: Model.options.BrutClock.format[0], presets: Model.options.BrutClock.format },
                { key: "dateFormat", caption: "Popup date format", fallback: Model.options.BrutClock.dateFormat[0], presets: Model.options.BrutClock.dateFormat }
            ]
            delegate: Column {
                id: clkField
                required property var modelData
                readonly property string currentText: page.bar.settings.BrutClock?.[modelData.key] ?? modelData.fallback
                width: clkFmtGrid.cellW
                spacing: 6

                Text { text: clkField.modelData.caption; font: page.kit.smallFont; color: page.kit.secondary }
                BrutField {
                    objectName: "custom-" + clkField.modelData.key
                    look: page.kit
                    width: parent.width
                    maximumLength: 96
                    Accessible.name: clkField.modelData.caption
                    text: clkField.currentText
                    onTextEdited: page.setWidgetOption("BrutClock", clkField.modelData.key, text)
                    onEditingFinished: if (!text.trim()) page.setWidgetOption("BrutClock", clkField.modelData.key, clkField.modelData.fallback)
                }
                Rectangle {
                    width: parent.width; height: 28; radius: 7
                    color: page.kit.inset; border.width: 1; border.color: page.kit.ink
                    Text {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight; textFormat: Text.PlainText
                        text: "Preview:  " + Qt.formatDateTime(new Date(), clkField.currentText || clkField.modelData.fallback)
                        font: page.kit.smallFont; color: page.kit.text
                    }
                }
                Flow {
                    width: parent.width; spacing: 6
                    Repeater {
                        model: clkField.modelData.presets
                        delegate: Raised {
                            required property string modelData
                            look: page.kit; height: 28
                            label: modelData
                            fill: clkField.currentText === modelData ? page.kit.yellow : page.kit.paper
                            onClicked: page.setWidgetOption("BrutClock", clkField.modelData.key, modelData)
                        }
                    }
                }
            }
        }
    }

    Column {
        width: parent.width; spacing: 8
        Text { text: "Popup orientation"; font: page.kit.strongFont; color: page.kit.text }
        Flow {
            width: parent.width
            spacing: 8
            Repeater {
                model: [
                    { id: "vertical", label: "Vertical (Stacked)" },
                    { id: "horizontal", label: "Horizontal (Wide)" },
                    { id: "auto", label: "Auto (match bar)" }
                ]
                delegate: Raised {
                    required property var modelData
                    objectName: "pill-BrutClock-orientation-" + modelData.id
                    look: page.kit; height: 32
                    label: modelData.label
                    fill: (page.bar.settings.BrutClock?.orientation ?? "vertical") === modelData.id ? page.kit.yellow : page.kit.paper
                    onClicked: page.setWidgetOption("BrutClock", "orientation", modelData.id)
                }
            }
        }
    }

    Column {
        width: parent.width; spacing: 8
        Text { text: "Left-click action"; font: page.kit.strongFont; color: page.kit.text }
        Flow {
            width: parent.width
            spacing: 10
            Repeater {
                model: [
                    { id: "dashboard", label: "Open Dashboard" },
                    { id: "popup", label: "Open Clock & Calendar popup" }
                ]
                delegate: Raised {
                    required property var modelData
                    objectName: "pill-BrutClock-clickAction-" + modelData.id
                    look: page.kit; height: 32
                    label: modelData.label
                    fill: (page.bar.settings.BrutClock?.clickAction ?? "dashboard") === modelData.id ? page.kit.yellow : page.kit.paper
                    onClicked: page.setWidgetOption("BrutClock", "clickAction", modelData.id)
                }
            }
        }
    }

    Column {
        width: parent.width; spacing: 8
        Text { text: "Popup sections"; font: page.kit.strongFont; color: page.kit.text }
        Grid {
            id: clkSecGrid
            width: parent.width; columns: width >= 430 ? 2 : 1; columnSpacing: 10; rowSpacing: 10
            readonly property real cellW: Math.floor((width - columnSpacing * (columns - 1)) / columns)
            Repeater {
                model: [
                    { key: "showAnalog", label: "Show analog clock dial", def: true },
                    { key: "showCalendar", label: "Show interactive calendar", def: true },
                    { key: "showPopupWeather", label: "Show weather card", def: true },
                    { key: "showWorldClocks", label: "Show world clocks strip", def: false }
                ]
                delegate: Rectangle {
                    id: clkSw
                    required property var modelData
                    readonly property bool val: page.bar.settings.BrutClock?.[modelData.key] ?? modelData.def
                    width: clkSecGrid.cellW; height: 44; radius: 9
                    color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                    Text {
                        x: 12; width: parent.width - 72; anchors.verticalCenter: parent.verticalCenter
                        text: clkSw.modelData.label; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight
                    }
                    BrutSwitch {
                        objectName: "setting-BrutClock-" + clkSw.modelData.key
                        look: page.kit; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        checked: clkSw.val
                        onClicked: page.setWidgetOption("BrutClock", clkSw.modelData.key, !checked)
                    }
                }
            }
        }
    }

    Column {
        width: parent.width; spacing: 6
        Text { text: "Weather units"; font: page.kit.smallFont; color: page.kit.secondary }
        WidgetOptionPills {
            kit: page.kit
            widgetName: "BrutClock"
            optionKey: "units"
            values: Model.options.BrutClock.units
            currentValue: page.bar.settings.BrutClock?.units ?? Model.options.BrutClock.units[0]
            onPicked: val => page.setWidgetOption("BrutClock", "units", val)
        }
    }
}
