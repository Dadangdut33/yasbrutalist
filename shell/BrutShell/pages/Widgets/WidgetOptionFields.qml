pragma ComponentBehavior: Bound
import QtQuick
import "../../Model.js" as Model
import "../../../BrutKit"

Column {
    required property var page
    visible: page.activeWidget !== "Visualizer" && page.activeWidget !== "" && page.activeWidget !== "BrutClock" && page.activeWidget !== "Performance"
    width: parent.width
    spacing: 14

    readonly property string activeType: Model.widgetType(page.activeWidget)
    readonly property var wsColorKeys: ["focusedTone", "activeTone", "populatedTone", "emptyTone", "borderTone"]
    readonly property var ntColorKeys: ["downloadColor", "uploadColor"]
    readonly property var allKeys: activeType === "Visualizer" ? [] : Object.keys(Model.options[activeType] ?? {}).filter(k =>
        !(activeType === "GitHub" && k === "heatmapDays" && (page.bar.settings.GitHub?.viewMode ?? "sparkline") !== "sparkline") &&
        !(activeType === "ActiveWindow" && (k === "emptyText" || k === "emptyIcon"))
        && !wsColorKeys.includes(k) && !ntColorKeys.includes(k))
    readonly property var boolKeys: allKeys.filter(k => typeof Model.options[activeType][k][0] === "boolean")
    readonly property var choiceKeys: allKeys.filter(k => typeof Model.options[activeType][k][0] !== "boolean")

    Text {
        visible: page.activeWidget === "Media" || page.activeWidget === "Lyrics"
        width: parent.width; wrapMode: Text.WordWrap
        font: page.kit.smallFont; color: page.kit.secondary
        text: page.activeWidget === "Lyrics"
            ? "Hide when empty hides the widget when there’s no track. Choose what appears during playback under No lyrics. Manage providers and manual search in Settings → Lyrics."
            : "Manage lyric providers, caching and manual search in Settings → Lyrics."
    }
    Text {
        visible: page.activeWidget === "GlazewmWorkspaces" || page.activeWidget === "GlazeWmControl"
            || page.activeWidget === "MotionWmWorkspaces" || page.activeWidget === "MotionWmControl"
        width: parent.width; wrapMode: Text.WordWrap
        font: page.kit.smallFont; color: page.kit.secondary
        text: "Detects GlazeWM or MotionWM on the configured WebSocket. For MotionWM, trust the full path to yasb.exe under bar_compat and restart MotionWM."
    }
    Text {
        visible: page.activeWidget === "KomorebiWorkspaces" || page.activeWidget === "KomorebiControl"
        width: parent.width; wrapMode: Text.WordWrap
        font: page.kit.smallFont; color: page.kit.secondary
        text: "Connects to Komorebi via YASB's live state model and komorebic commands. Middle-click Komorebi control on the bar to toggle Monocle mode."
    }

    Text {
        visible: page.activeWidget === "GitHub"
        width: parent.width
        wrapMode: Text.WordWrap
        font: page.kit.smallFont
        color: page.kit.secondary
        text: "Set your account and heatmap colors in Shell Settings → GitHub. The heatmap shows the latest days on this bar. Enable the label to show their total, or enter custom text."
    }

    // OBS WebSocket setup guide card for Recording · OBS
    Rectangle {
        id: obsGuideCard
        objectName: "obs-setup-guide"
        visible: page.activeWidget === "Recording"
        width: parent.width
        implicitHeight: obsGuideCol.implicitHeight + 24
        radius: 10
        color: page.kit.inset
        border.width: 2
        border.color: page.kit.ink

        Column {
            id: obsGuideCol
            x: 14; y: 12
            width: parent.width - 28
            spacing: 8

            Row {
                spacing: 8
                Tag {
                    look: page.kit
                    fill: page.kit.coral
                    label: "OBS 28+"
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "How to enable OBS WebSocket"
                    font: page.kit.strongFont
                    color: page.kit.text
                }
            }

            Repeater {
                model: [
                    "1. Open OBS Studio and go to Tools → WebSocket Server Settings.",
                    "2. Check Enable WebSocket server and verify Server Port (default 4455) matches below.",
                    "3. If Enable Authentication is on, click Show Connect Info, copy Server Password, and paste it into OBS WebSocket password below (or leave it blank to use the OBS_PASSWORD environment variable).",
                    "4. Click Apply / OK in OBS, then click Apply in Shell Settings."
                ]
                delegate: Text {
                    required property string modelData
                    width: obsGuideCol.width
                    wrapMode: Text.WordWrap
                    text: modelData
                    font: page.kit.smallFont
                    color: page.kit.text
                }
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Note: A password entered here is stored in your local config.yaml. If you share your config, leave this blank and set OBS_PASSWORD in Windows Environment Variables instead."
                font: page.kit.smallFont
                color: page.kit.secondary
            }
        }
    }

    // Boolean options as a responsive 1/2-column switch grid
    Grid {
        id: boolGrid
        visible: parent.boolKeys.length > 0
        width: parent.width
        columns: width >= 430 ? 2 : 1
        columnSpacing: 10
        rowSpacing: 10
        readonly property real cellW: Math.floor((width - columnSpacing * (columns - 1)) / columns)
        Repeater {
            model: parent.parent.boolKeys
            delegate: Rectangle {
                id: swRow
                required property string modelData
                readonly property bool current: page.bar.settings[page.activeWidget]?.[modelData]
                    ?? Model.options[Model.widgetType(page.activeWidget)][modelData][0]
                width: boolGrid.cellW
                height: 46
                radius: 9
                color: page.kit.inset
                border.width: 2
                border.color: page.kit.ink

                Text {
                    x: 12
                    width: parent.width - 74
                    anchors.verticalCenter: parent.verticalCenter
                    text: Model.optionLabel(swRow.modelData)
                    font: page.kit.strongFont
                    color: page.kit.text
                    elide: Text.ElideRight
                }
                BrutSwitch {
                    objectName: "setting-" + page.activeWidget + "-" + swRow.modelData
                    look: page.kit
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    activeFocusOnTab: true
                    Accessible.name: Model.optionLabel(swRow.modelData)
                    checked: swRow.current
                    Keys.onSpacePressed: clicked()
                    onClicked: page.setWidgetOption(page.activeWidget, swRow.modelData, !checked)
                }
            }
        }
    }

    // Typed numeric, dropdown, and segmented options driven by Model.optionControlSpec
    Flow {
        visible: parent.choiceKeys.length > 0
        width: parent.width
        spacing: 16
        Repeater {
            model: parent.parent.choiceKeys
            delegate: Column {
                id: optCol
                required property string modelData
                readonly property var vals: Model.options[Model.widgetType(page.activeWidget)]?.[modelData] ?? []
                readonly property var spec: Model.optionControlSpec(page.activeWidget, optCol.modelData, optCol.vals)
                readonly property var cur: page.bar.settings[page.activeWidget]?.[modelData] ?? spec.fallback
                property bool secretShown: false
                width: spec.control === "text" || spec.control === "password"
                    ? parent.width
                    : spec.control === "slider"
                    ? (parent.width >= 480 ? Math.floor((parent.width - 16) / 2) : parent.width)
                    : spec.control === "pills"
                        ? Math.max(200, Math.min(parent.width, spec.values.length * 102))
                        : Math.min(parent.width, 220)
                spacing: 6
                Connections {
                    target: page
                    function onActiveWidgetChanged() { optCol.secretShown = false }
                }

                Item {
                    width: parent.width
                    height: optLbl.implicitHeight
                    Text {
                        id: optLbl
                        text: Model.optionLabel(optCol.modelData)
                        font: page.kit.smallFont
                        color: page.kit.secondary
                    }
                    Text {
                        visible: optCol.spec.control === "slider"
                        anchors.right: parent.right
                        text: Model.formatOptionValue(optCol.modelData, optCol.cur)
                        font: page.kit.strongFont
                        color: page.kit.text
                    }
                }

                Row {
                    visible: optCol.spec.control === "slider"
                    width: parent.width
                    spacing: 8
                    BrutSlider {
                        id: optSlider
                        objectName: "slider-" + page.activeWidget + "-" + optCol.modelData
                        look: page.kit
                        width: parent.width
                        anchors.verticalCenter: parent.verticalCenter
                        from: optCol.spec.min
                        to: optCol.spec.max
                        stepSize: optCol.spec.step
                        value: Math.max(optCol.spec.min, Math.min(optCol.spec.max, Number(optCol.cur ?? optCol.spec.fallback ?? optCol.spec.min)))
                        Accessible.name: Model.optionLabel(optCol.modelData)
                        onMoved: page.setWidgetOption(page.activeWidget, optCol.modelData, Math.round(value / optCol.spec.step) * optCol.spec.step)
                    }
                }

                BrutField {
                    id: optText
                    objectName: "text-" + page.activeWidget + "-" + optCol.modelData
                    visible: optCol.spec.control === "text"
                    look: page.kit
                    width: Math.min(parent.width, 360)
                    placeholderText: optCol.spec.placeholder || String(optCol.spec.fallback ?? "")
                    text: String(optCol.cur ?? optCol.spec.fallback ?? "")
                    Accessible.name: Model.optionLabel(optCol.modelData)
                    onTextEdited: page.setWidgetOption(page.activeWidget, optCol.modelData, text.trim())
                    onEditingFinished: if (!text.trim() && optCol.spec.fallback) page.setWidgetOption(page.activeWidget, optCol.modelData, optCol.spec.fallback)
                }

                Row {
                    visible: optCol.spec.control === "password"
                    width: parent.width
                    spacing: 8

                    BrutField {
                        id: optPassword
                        objectName: "password-" + page.activeWidget + "-" + optCol.modelData
                        look: page.kit
                        width: Math.min(Math.max(200, parent.width - revealBtn.width - (clearSecretBtn.visible ? clearSecretBtn.width + 16 : 8)), 380)
                        echoMode: optCol.secretShown ? TextInput.Normal : TextInput.Password
                        passwordCharacter: "•"
                        placeholderText: optCol.spec.placeholder || "Enter password"
                        text: String(optCol.cur ?? "")
                        Accessible.name: Model.optionLabel(optCol.modelData)
                        onTextEdited: page.setWidgetOption(page.activeWidget, optCol.modelData, text)
                    }

                    Raised {
                        id: revealBtn
                        objectName: "password-reveal-" + page.activeWidget + "-" + optCol.modelData
                        look: page.kit
                        height: optPassword.implicitHeight
                        glyph: optCol.secretShown ? "\ued1a" : "\ue7b3"
                        label: optCol.secretShown ? "Hide" : "Show"
                        fill: optCol.secretShown ? page.kit.yellow : page.kit.paper
                        Accessible.name: (optCol.secretShown ? "Hide " : "Show ") + Model.optionLabel(optCol.modelData)
                        onClicked: optCol.secretShown = !optCol.secretShown
                    }

                    Raised {
                        id: clearSecretBtn
                        objectName: "password-clear-" + page.activeWidget + "-" + optCol.modelData
                        visible: String(optCol.cur ?? "") !== ""
                        look: page.kit
                        height: optPassword.implicitHeight
                        label: "Clear"
                        fill: page.kit.face
                        Accessible.name: "Clear " + Model.optionLabel(optCol.modelData)
                        onClicked: {
                            optCol.secretShown = false
                            page.setWidgetOption(page.activeWidget, optCol.modelData, "")
                        }
                    }
                }

                Flow {
                    visible: optCol.spec.control === "text" && page.activeWidget === "GitHub" && optCol.modelData === "barFormat"
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: [
                            { label: "Streak + Today", val: "{streak}d · +{today}" },
                            { label: "Today", val: "+{today} today" },
                            { label: "Week", val: "+{week} wk" },
                            { label: "User + Streak", val: "@{user} · {streak}d" },
                            { label: "Stars", val: "★ {stars}" },
                            { label: "Year", val: "{year}/yr" },
                            { label: "Reset default", val: "" }
                        ]
                        delegate: Raised {
                            required property var modelData
                            look: page.kit; height: 24
                            label: modelData.label
                            fill: String(optCol.cur ?? "") === modelData.val && modelData.val !== "" ? page.kit.yellow : page.kit.face
                            onClicked: page.setWidgetOption("GitHub", "barFormat", modelData.val)
                        }
                    }
                }

                Text {
                    visible: optCol.spec.control === "text" && page.activeWidget === "GitHub" && optCol.modelData === "barFormat"
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "Tokens: {streak} {longest} {today} {week} {year} {unread} {stars} {repos} {followers} {user}"
                    font: page.kit.smallFont; color: page.kit.secondary
                }

                BrutField {
                    id: optNum
                    objectName: "number-" + page.activeWidget + "-" + optCol.modelData
                    visible: optCol.spec.control === "number"
                    look: page.kit
                    width: 140
                    text: String(optCol.cur ?? optCol.spec.fallback ?? "")
                    validator: IntValidator { bottom: optCol.spec.min; top: optCol.spec.max }
                    Accessible.name: Model.optionLabel(optCol.modelData)
                    onEditingFinished: {
                        if (acceptableInput) page.setWidgetOption(page.activeWidget, optCol.modelData, parseInt(text, 10))
                        else text = String(optCol.cur ?? optCol.spec.fallback ?? "")
                    }
                }

                WidgetOptionPills {

                    kit: page.kit
                    visible: optCol.spec.control === "pills"
                    widgetName: page.activeWidget
                    optionKey: optCol.modelData
                    values: optCol.spec.values
                    currentValue: optCol.cur
                    onPicked: val => page.setWidgetOption(page.activeWidget, optCol.modelData, val)
                }

                BrutCombo {
                    id: optDrop
                    objectName: "setting-" + page.activeWidget + "-" + optCol.modelData
                    visible: optCol.spec.control === "combo"
                    look: page.kit
                    width: 210; height: 36
                    model: optCol.spec.values
                    currentIndex: Math.max(0, model.indexOf(optCol.cur))
                    labelFormatter: v => Model.formatOptionValue(optCol.modelData, v)
                    Accessible.name: Model.optionLabel(optCol.modelData)
                    onActivated: idx => page.setWidgetOption(page.activeWidget, optCol.modelData, model[idx])
                }
            }
        }
    }
}
