pragma ComponentBehavior: Bound
import QtQuick
import "../BrutKit"
import "Model.js" as Model

Column {
    id: panel
    required property Look kit
    required property var options
    property bool desktop: false
    property bool vertical: false
    signal edited(string field, var value)
    spacing: 12

    component Caption: Text {
        font: panel.kit.strongFont
        color: panel.kit.text
    }
    Caption { text: "Visualizer style" }
    Flow {
        width: parent.width; spacing: 8
        Repeater {
            model: Model.spectrumStyles
            delegate: Raised {
                required property string modelData
                objectName: "visual-style-" + modelData
                look: panel.kit; height: 30
                label: modelData[0].toUpperCase() + modelData.slice(1)
                fill: (panel.options.style ?? (panel.desktop ? "spectrum" : "wave")) === modelData ? panel.kit.yellow : panel.kit.face
                onClicked: panel.edited("style", modelData)
            }
        }
    }

    component SwitchLine: Row {
        id: lineSwitch
        required property string field
        required property string title
        property bool initial: false
        spacing: 8
        BrutSwitch {
            objectName: "setting-Visualizer-" + lineSwitch.field
            look: panel.kit
            checked: panel.options[lineSwitch.field] ?? lineSwitch.initial
            Accessible.name: lineSwitch.title
            activeFocusOnTab: true
            onClicked: panel.edited(lineSwitch.field, !checked)
        }
        Caption { text: lineSwitch.title; anchors.verticalCenter: parent.verticalCenter }
    }
    SwitchLine {
        visible: !panel.desktop
        field: "autoStretch"; title: "Auto stretch to fill this bar section"
    }
    SwitchLine { visible: panel.desktop; field: "hideIdle"; title: "Fade out when silent" }
    SwitchLine { visible: panel.desktop; field: "hideNoMedia"; title: "Show only for playing media" }
    SwitchLine { visible: panel.desktop; field: "frameless"; title: "Frameless" }

    Grid {
        id: ranges
        width: parent.width
        columns: width > 530 ? 2 : 1
        columnSpacing: 22; rowSpacing: 12
        component RangeLine: Column {
            id: line
            required property string field
            required property string title
            required property int fallback
            required property int low
            required property int high
            property int step: 1
            property string suffix: ""
            width: (ranges.width - (ranges.columns - 1) * ranges.columnSpacing) / ranges.columns
            spacing: 3
            Row {
                width: parent.width
                Caption { width: parent.width - 82; text: line.title }
                Caption {
                    width: 82; horizontalAlignment: Text.AlignRight
                    text: line.field === "idleAfter" ? (slider.value / 1000).toFixed(1) + " s" : Math.round(slider.value) + line.suffix
                }
            }
            BrutSlider {
                id: slider
                objectName: "visual-slider-" + line.field
                width: parent.width
                look: panel.kit; from: line.low; to: line.high; stepSize: line.step
                value: panel.options[line.field] ?? line.fallback
                Accessible.name: line.title
                onMoved: panel.edited(line.field, Math.round(value))
            }
        }
        RangeLine {
            visible: panel.desktop || !panel.options.autoStretch
            field: "length"; title: panel.vertical ? "Height" : "Width"; suffix: " px"
            fallback: panel.desktop ? 356 : 84; low: panel.desktop ? 128 : 32; high: panel.desktop ? 900 : 600
        }
        RangeLine { visible: panel.desktop; field: "graphHeight"; title: "Height"; suffix: " px"; low: 64; high: 480; fallback: 152 }
        RangeLine { field: "barCount"; title: "Bars / samples"; low: 4; high: 128; fallback: panel.desktop ? 40 : 21 }
        RangeLine { field: "sensitivity"; title: "Sensitivity"; low: 1; high: 100; suffix: "%"; fallback: 65 }
        RangeLine { field: "smoothness"; title: "Smoothing"; low: 0; high: 100; suffix: "%"; fallback: 32 }
        RangeLine { visible: (panel.options.hideIdle ?? !panel.desktop); field: "idleAfter"; title: "Idle delay"; low: 500; high: 10000; step: 100; fallback: 2000 }
    }

    Flow {
        width: parent.width; spacing: 14
        SwitchLine { field: "autoGain"; title: "Auto gain"; initial: true }
        SwitchLine { visible: !panel.desktop; field: "hideIdle"; title: "Hide when silent"; initial: true }
        SwitchLine { visible: !panel.desktop; field: "hideNoMedia"; title: "Require a playing media session" }
    }
    Caption { text: "Frame rate limit" }
    Flow {
        width: parent.width; spacing: 8
        Repeater {
            model: Model.spectrumRates
            delegate: Raised {
                required property int modelData
                objectName: "visual-rate-" + modelData
                look: panel.kit; height: 30
                label: modelData ? modelData + " fps" : "Match display"
                fill: (panel.options.framerate ?? 0) === modelData ? panel.kit.yellow : panel.kit.face
                onClicked: panel.edited("framerate", modelData)
            }
        }
    }
    Text {
        width: parent.width; wrapMode: Text.Wrap
        font: panel.kit.smallFont; color: panel.kit.secondary
        text: "Uses the Windows default output. Lower smoothing follows beats faster. The audio service may deliver fewer frames than requested."
    }
}
