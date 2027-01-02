pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../components"
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

// DMS-inspired neo-brutalist Bars settings page:
// - Top Bar Manager Hub with live multi-bar preview, priority controls & quick selector
// - Clean sub-tabs (Layout & Position | Style & Frame | Size & Padding | Colors)
// - Visual 4-edge and 4-style monitor diagram pickers
Column {
    id: page

    required property var win
    required property Look kit

    property int subTab: 0
    readonly property var bar: win.bar
    readonly property var leader: win.leader
    readonly property var frameSettings: win.frameSettings
    readonly property bool vertical: win.vertical

    spacing: 16

    component CardBox: Rectangle {
        id: box
        default property alias content: inner.data
        property string heading: ""
        property string subtitle: ""
        width: page.width
        implicitHeight: inner.implicitHeight + 34
        color: page.kit.face
        border.color: page.kit.ink
        border.width: 2
        radius: 14
        Column {
            id: inner
            x: 20; y: 16
            width: parent.width - 40
            spacing: 14
            Column {
                visible: box.heading !== ""
                width: parent.width
                spacing: 2
                Text { text: box.heading; font: page.kit.titleFont; color: page.kit.text }
                Text { visible: box.subtitle !== ""; width: parent.width; wrapMode: Text.WordWrap; text: box.subtitle; font: page.kit.smallFont; color: page.kit.secondary }
            }
        }
    }

    component SliderRow: Row {
        id: sr
        required property var target
        required property string keyName
        required property string caption
        property int min: 0
        property int max: 32
        property int fallback: 0
        readonly property int current: target[keyName] ?? fallback
        width: parent.width; height: 34; spacing: 12
        Text { width: 192; text: sr.caption; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight }
        BrutSlider {
            objectName: "slider-" + sr.keyName
            width: Math.max(120, sr.width - 280)
            anchors.verticalCenter: parent.verticalCenter
            look: page.kit
            activeFocusOnTab: true
            Accessible.name: sr.caption
            from: sr.min; to: sr.max; stepSize: 1; value: sr.current
            onMoved: page.win.setValue(sr.target, sr.keyName, Math.round(value))
        }
        BrutField {
            objectName: "input-" + sr.keyName
            width: 64
            horizontalAlignment: TextInput.AlignHCenter
            leftPadding: 6; rightPadding: 6
            look: page.kit
            Accessible.name: sr.caption
            text: String(sr.current)
            validator: IntValidator { bottom: sr.min; top: sr.max }
            onTextEdited: if (acceptableInput) sr.target[sr.keyName] = Number(text)
            onEditingFinished: {
                if (acceptableInput) page.win.setValue(sr.target, sr.keyName, Number(text))
                text = Qt.binding(() => String(sr.current))
            }
            onActiveFocusChanged: if (!activeFocus && !acceptableInput) text = Qt.binding(() => String(sr.current))
        }
    }

    component ColorRow: Column {
        id: cr
        required property var target
        required property string keyName
        required property string caption
        property string fallback: "paper"
        property bool allowDefault: true
        readonly property string rawValue: target[keyName] ?? ""
        readonly property string chosen: rawValue || (allowDefault ? "" : fallback)
        spacing: 8
        width: parent.width

        function applyColor(val) {
            if (!val && allowDefault) {
                delete target[keyName]
                page.win.refresh()
                return
            }
            page.win.setValue(target, keyName, val)
        }

        Row {
            width: parent.width; spacing: 10
            Text { width: parent.width - 260; text: cr.caption; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
            ComboBox {
                id: cb
                objectName: "choice-" + cr.keyName
                width: 112; height: 34; leftPadding: 12; rightPadding: 28
                model: (cr.allowDefault ? ["Auto"] : []).concat(Model.colors)
                currentIndex: model.indexOf(cr.chosen === "" ? "Auto" : (cr.chosen.startsWith("#") ? "Custom" : cr.chosen))
                font: page.kit.strongFont
                onActivated: idx => cr.applyColor(model[idx] === "Auto" ? "" : model[idx])
                background: Rectangle { radius: 7; color: cb.hovered ? page.kit.highlight : page.kit.paper; border.width: 2; border.color: page.kit.ink }
                contentItem: Text {
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: cr.chosen === "" ? "Auto" : (cr.chosen.startsWith("#") ? "Custom" : cr.chosen)
                    color: page.kit.text; font: cb.font; elide: Text.ElideRight
                }
                indicator: Text { x: cb.width - 22; anchors.verticalCenter: parent.verticalCenter; text: "▾"; color: page.kit.text }
                delegate: ItemDelegate {
                    required property var modelData
                    width: cb.width - 8; height: 30
                    contentItem: Text { text: modelData; color: page.kit.text; font: cb.font; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 5; color: parent.hovered || parent.highlighted ? page.kit.highlight : page.kit.face }
                }
                popup: Popup {
                    y: cb.height + 4; width: cb.width; height: Math.min(220, cLv.contentHeight + 10); padding: 4
                    contentItem: ListView {
                        id: cLv; clip: true; implicitHeight: contentHeight
                        model: cb.popup.visible ? cb.delegateModel : null
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: BrutScrollBar { look: page.kit }
                        SmoothWheel { flickable: cLv; step: 84 }
                    }
                    background: Rectangle { radius: 8; color: page.kit.face; border.width: 2; border.color: page.kit.ink }
                }
            }
            BrutField {
                objectName: "hex-" + cr.keyName
                width: 96; height: 34; look: page.kit
                placeholderText: cr.allowDefault ? "Auto" : "#RRGGBB"
                text: cr.chosen ? String(Model.resolvedColor(Skin.current, cr.chosen, cr.fallback)) : ""
                validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                onTextEdited: if (acceptableInput) cr.applyColor(text)
                onActiveFocusChanged: if (!activeFocus && !acceptableInput) text = Qt.binding(() => cr.chosen ? String(Model.resolvedColor(Skin.current, cr.chosen, cr.fallback)) : "")
            }
            ColorPickButton {
                objectName: "picker-" + cr.keyName
                look: page.kit
                swatchSize: 34
                dialogTitle: cr.caption
                currentColor: Model.resolvedColor(Skin.current, cr.chosen, cr.fallback)
                onPicked: hex => cr.applyColor(hex)
            }
        }
        Flow {
            width: parent.width; spacing: 6
            Raised {
                objectName: "swatch-" + cr.keyName + "-auto"
                visible: cr.allowDefault
                look: page.kit; height: 26; width: 64
                label: "Auto"
                fill: cr.chosen === "" ? page.kit.yellow : page.kit.paper
                onClicked: cr.applyColor("")
            }
            Repeater {
                model: Model.colors
                delegate: AbstractButton {
                    id: sw
                    required property string modelData
                    objectName: "swatch-" + cr.keyName + "-" + modelData
                    width: 26; height: 26
                    ToolTip.visible: hovered; ToolTip.text: modelData; ToolTip.delay: 250
                    onClicked: cr.applyColor(modelData)
                    background: Rectangle {
                        radius: 6
                        color: Model.resolvedColor(Skin.current, sw.modelData, cr.fallback)
                        border.color: page.kit.ink
                        border.width: cr.chosen === sw.modelData ? 3 : sw.hovered ? 2 : 1
                    }
                }
            }
        }
    }

    // ==================== 1. BAR HUB & LIVE PREVIEW CARD ====================
    CardBox {
        Item {
            width: parent.width
            height: Math.max(154, barListCol.implicitHeight)

            // Left: Bar instances & priority
            Column {
                id: barListCol
                width: parent.width - 284
                spacing: 8

                Item {
                    width: parent.width; height: 30
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Configured bars (" + page.win.draft.bars.length + ")"
                        font: page.kit.titleFont; color: page.kit.text
                    }
                    Raised {
                        objectName: "add-bar"
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: page.kit; height: 28
                        glyph: "\ue710"; glyphSize: 11
                        label: "Add bar"
                        fill: page.kit.green
                        onClicked: {
                            Model.addBar(page.win.draft)
                            page.win.refresh()
                            page.win.selected = page.win.draft.bars.length - 1
                        }
                    }
                }

                Repeater {
                    model: page.win.draft.bars.length
                    delegate: Rectangle {
                        id: bRow
                        required property int index
                        readonly property var entry: page.win.draft.bars[index] ?? page.bar
                        readonly property bool active: page.win.selected === index
                        readonly property bool barOn: entry.enabled !== false
                        objectName: "select-" + entry.id
                        width: barListCol.width
                        height: 46; radius: 10
                        color: active ? page.kit.yellow : bArea.containsMouse ? page.kit.highlight : page.kit.paper
                        opacity: barOn ? 1 : 0.62
                        border.width: active ? 3 : 2; border.color: page.kit.ink

                        MouseArea {
                            id: bArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: page.win.selectBar(bRow.index)
                        }

                        Row {
                            x: 10; anchors.verticalCenter: parent.verticalCenter
                            spacing: 10
                            Rectangle {
                                width: 24; height: 24; radius: 6
                                anchors.verticalCenter: parent.verticalCenter
                                color: bRow.active ? page.kit.paper : page.kit.inset
                                border.width: 2; border.color: page.kit.ink
                                Text {
                                    anchors.centerIn: parent
                                    text: String(bRow.index + 1)
                                    font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                                    color: page.kit.text
                                }
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Text {
                                    text: Model.title(bRow.entry)
                                    font: page.kit.strongFont
                                    color: bRow.active ? page.kit.onFill : page.kit.text
                                }
                                Text {
                                    text: page.win.friendly(bRow.entry.edge) + "  ·  " + page.win.friendly(bRow.entry.style) + "  ·  " + page.win.pretty(bRow.entry.screen) + "  ·  " + bRow.entry.thickness + " px"
                                    font: page.kit.smallFont
                                    color: bRow.active ? page.kit.onFill : page.kit.secondary
                                    opacity: bRow.active ? 0.88 : 1
                                }
                            }
                        }

                        Row {
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            spacing: 8

                            Tag {
                                visible: !bRow.barOn
                                anchors.verticalCenter: parent.verticalCenter
                                look: page.kit; fill: page.kit.coral
                                label: "Disabled"
                            }
                            Tag {
                                visible: bRow.barOn && bRow.index === 0 && page.win.draft.bars.length > 1
                                anchors.verticalCenter: parent.verticalCenter
                                look: page.kit; fill: page.kit.green
                                label: "Owns corners"
                            }
                            BrutSwitch {
                                objectName: "bar-enabled-" + bRow.entry.id
                                look: page.kit
                                anchors.verticalCenter: parent.verticalCenter
                                checked: bRow.barOn
                                Accessible.name: "Enable " + Model.title(bRow.entry)
                                ToolTip.visible: hovered
                                ToolTip.text: checked ? "Bar enabled (click to disable)" : "Bar disabled (click to enable)"
                                ToolTip.delay: 200
                                onClicked: {
                                    const nextOn = !checked
                                    if (!nextOn) {
                                        delete bRow.entry.enabled
                                        bRow.entry.enabled = false
                                    } else {
                                        delete bRow.entry.enabled
                                    }
                                    page.win.refresh()
                                }
                            }
                        }
                    }
                }

                Item {
                    width: parent.width; height: 30
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Raised {
                            objectName: "earlier-bar"
                            visible: page.win.draft.bars.length > 1
                            look: page.kit; height: 28; width: 88
                            label: "↑ Earlier"
                            enabled: page.win.selected > 0
                            onClicked: page.win.moveSelected(-1)
                        }
                        Raised {
                            objectName: "later-bar"
                            visible: page.win.draft.bars.length > 1
                            look: page.kit; height: 28; width: 84
                            label: "↓ Later"
                            enabled: page.win.selected < page.win.draft.bars.length - 1
                            onClicked: page.win.moveSelected(1)
                        }
                    }
                    Raised {
                        objectName: "remove-bar"
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: page.kit; height: 28
                        glyph: "\ue74d"; glyphSize: 11
                        label: "Remove"
                        fill: page.kit.coral
                        enabled: page.win.draft.bars.length > 1
                        ToolTip.visible: hovered
                        ToolTip.text: "Remove selected bar"
                        ToolTip.delay: 250
                        onClicked: {
                            const index = page.win.selected
                            const removed = page.win.draft.bars[index]
                            page.win.askConfirm(
                                "Remove bar?",
                                "Remove \"" + Model.title(removed) + "\" (" + page.win.friendly(removed.edge) + ") and its widget configuration?",
                                "Remove bar",
                                () => {
                                    page.win.selected = 0
                                    const first = Model.frameLeader(page.win.draft, removed)
                                    page.win.draft.bars.splice(index, 1)
                                    Model.transferFrame(first, Model.frameLeader(page.win.draft, removed))
                                    page.win.refresh()
                                }
                            )
                        }
                    }
                }
            }

            // Right: Live Multi-Bar Preview Monitor
            Column {
                anchors { right: parent.right; top: parent.top }
                width: 266
                spacing: 6
                BarPreview {
                    width: 266; height: 146
                    spec: page.bar
                    state: page.win.draft
                }
                Text {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    text: "Priority #1 keeps corners; later bars yield."
                    font: page.kit.smallFont; color: page.kit.secondary
                }
            }
        }
    }

    // ==================== 2. SEGMENTED SUB-TAB BAR ====================
    Rectangle {
        width: parent.width; height: 46; radius: 12
        color: page.kit.inset; border.width: 2; border.color: page.kit.ink
        Row {
            anchors { fill: parent; margins: 5 }
            spacing: 6
            Repeater {
                model: [
                    { icon: "\ue7f4", label: "Layout & Position" },
                    { icon: "\ue8a9", label: "Style & Frame" },
                    { icon: "\ue740", label: "Size & Padding" },
                    { icon: "\ue790", label: "Colors & Border" }
                ]
                delegate: AbstractButton {
                    id: subBtn
                    required property var modelData
                    required property int index
                    readonly property bool active: page.subTab === index
                    objectName: "bars-subtab-" + index
                    width: Math.floor((parent.width - 18) / 4)
                    height: parent.height
                    onClicked: page.subTab = index
                    background: Rectangle {
                        radius: 8
                        color: subBtn.active ? page.kit.yellow : subBtn.hovered ? page.kit.highlight : "transparent"
                        border.width: subBtn.active ? 2 : 0; border.color: page.kit.ink
                    }
                    contentItem: Item {
                        anchors.fill: parent
                        Row {
                            anchors.centerIn: parent; spacing: 6
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: subBtn.modelData.icon
                                font.family: page.kit.iconFont.family; font.pixelSize: 13
                                color: subBtn.active ? page.kit.onFill : page.kit.text
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: subBtn.modelData.label
                                font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                                color: subBtn.active ? page.kit.onFill : page.kit.text
                            }
                        }
                    }
                }
            }
        }
    }

    // ==================== SUB-TAB 0: LAYOUT & POSITION ====================
    Column {
        visible: page.subTab === 0
        width: parent.width; spacing: 16

        CardBox {
            heading: "Identity & Display"
            Row {
                width: parent.width; spacing: 16
                Column {
                    width: Math.floor((parent.width - 16) * 0.44); spacing: 6
                    Text { text: "Bar name"; font: page.kit.smallFont; color: page.kit.secondary }
                    BrutField {
                        objectName: "bar-name"
                        width: parent.width; height: 36; look: page.kit; maximumLength: 32
                        placeholderText: page.bar.id
                        text: page.bar.title ?? ""
                        onTextEdited: page.win.setValue(page.bar, "title", text)
                    }
                }
                Column {
                    width: Math.floor((parent.width - 16) * 0.56); spacing: 6
                    Text { text: "Target display"; font: page.kit.smallFont; color: page.kit.secondary }
                    Flow {
                        width: parent.width; spacing: 6
                        Repeater {
                            model: page.win.monitors
                            delegate: Raised {
                                required property string modelData
                                look: page.kit; height: 34
                                label: page.win.pretty(modelData)
                                fill: page.bar.screen === modelData ? page.kit.yellow : page.kit.paper
                                onClicked: page.win.setValue(page.bar, "screen", modelData)
                            }
                        }
                    }
                }
            }
        }

        CardBox {
            heading: "Screen Edge"
            subtitle: "Choose which monitor edge this bar sits on. Visual diagrams show orientation."

            Row {
                width: parent.width; spacing: 12
                Repeater {
                    model: Model.edges
                    delegate: AbstractButton {
                        id: edgeCard
                        required property string modelData
                        readonly property bool active: page.bar.edge === modelData
                        objectName: "bar-edge-" + modelData
                        width: Math.floor((parent.width - 36) / 4)
                        height: 102
                        onClicked: page.win.setValue(page.bar, "edge", modelData)
                        background: Rectangle {
                            radius: 11
                            color: edgeCard.active ? page.kit.yellow : edgeCard.hovered ? page.kit.highlight : page.kit.paper
                            border.width: edgeCard.active ? 3 : 2; border.color: page.kit.ink
                        }
                        contentItem: Item {
                            anchors.fill: parent
                            Column {
                                anchors.centerIn: parent; spacing: 8
                                // Mini monitor diagram
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 68; height: 44; radius: 6
                                    color: page.kit.paper; border.width: 2; border.color: page.kit.ink
                                    Rectangle {
                                        radius: 3
                                        color: edgeCard.active ? page.kit.accent : page.kit.secondary
                                        border.width: 1; border.color: page.kit.ink
                                        x: edgeCard.modelData === "right" ? parent.width - 12 : 4
                                        y: edgeCard.modelData === "bottom" ? parent.height - 12 : 4
                                        width: edgeCard.modelData === "left" || edgeCard.modelData === "right" ? 8 : parent.width - 8
                                        height: edgeCard.modelData === "top" || edgeCard.modelData === "bottom" ? 8 : parent.height - 8
                                    }
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: page.win.friendly(edgeCard.modelData)
                                    font: page.kit.strongFont
                                    color: edgeCard.active ? page.kit.onFill : page.kit.text
                                }
                            }
                        }
                    }
                }
            }
        }

        CardBox {
            heading: "Visibility & Space Reservation"
            Row {
                width: parent.width; height: 36; spacing: 12
                Column {
                    width: parent.width - 280; anchors.verticalCenter: parent.verticalCenter
                    Text { text: "Auto-hide mode"; font: page.kit.strongFont; color: page.kit.text }
                    Text { text: "Keep bar always visible, dodge maximized windows, or hide until hovered."; font: page.kit.smallFont; color: page.kit.secondary }
                }
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Repeater {
                        model: Model.hideModes
                        delegate: Raised {
                            required property string modelData
                            look: page.kit; height: 32
                            label: page.win.friendly(modelData)
                            fill: (page.bar.autoHide ?? "never") === modelData ? page.kit.yellow : page.kit.paper
                            onClicked: page.win.setValue(page.bar, "autoHide", modelData)
                        }
                    }
                }
            }

            Row {
                visible: !page.bar.autoHide || page.bar.autoHide === "never"
                width: parent.width; height: 36; spacing: 12
                Column {
                    width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter
                    Text { text: "Reserve desktop space (AppBar)"; font: page.kit.strongFont; color: page.kit.text }
                    Text { text: "Prevents maximized windows from overlapping this bar."; font: page.kit.smallFont; color: page.kit.secondary }
                }
                BrutSwitch {
                    objectName: "toggle-reserve"
                    look: page.kit; anchors.verticalCenter: parent.verticalCenter
                    checked: page.bar.reserve !== false
                    onClicked: page.win.setValue(page.bar, "reserve", !checked)
                }
            }
        }
    }

    // ==================== SUB-TAB 1: STYLE & FRAME ====================
    Column {
        visible: page.subTab === 1
        width: parent.width; spacing: 16

        CardBox {
            heading: "Bar Style"
            subtitle: ["Each widget group floats on its own paper island.",
                "Every individual widget stands alone on its own raised chip.",
                "One continuous bar strip connects all left, center and right widgets.",
                "Perimeter frame wraps the whole screen; widgets sit directly inside the frame edge."][Math.max(0, Model.styles.indexOf(page.bar.style))]

            Row {
                width: parent.width; spacing: 12
                Repeater {
                    model: Model.styles
                    delegate: AbstractButton {
                        id: stCard
                        required property string modelData
                        readonly property bool active: page.bar.style === modelData
                        objectName: "style-" + modelData
                        width: Math.floor((parent.width - 36) / 4)
                        height: 110
                        onClicked: { Model.setBarStyle(page.win.draft, page.bar, modelData); page.win.refresh() }
                        background: Rectangle {
                            radius: 11
                            color: stCard.active ? page.kit.yellow : stCard.hovered ? page.kit.highlight : page.kit.paper
                            border.width: stCard.active ? 3 : 2; border.color: page.kit.ink
                        }
                        contentItem: Item {
                            anchors.fill: parent
                            Column {
                                anchors.centerIn: parent; spacing: 8
                                // Visual diagram of each bar style
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 78; height: 48; radius: 6
                                    color: stCard.modelData === "frame" ? (stCard.active ? page.kit.accent : page.kit.secondary) : page.kit.paper
                                    border.width: 2; border.color: page.kit.ink
                                    // Inner desktop cutout for Frame mode
                                    Rectangle {
                                        visible: stCard.modelData === "frame"
                                        anchors { fill: parent; topMargin: 12; leftMargin: 5; rightMargin: 5; bottomMargin: 5 }
                                        radius: 5; color: page.kit.paper; border.width: 1; border.color: page.kit.ink
                                    }
                                    // Connected strip
                                    Rectangle {
                                        visible: stCard.modelData === "connected"
                                        x: 4; y: 4; width: parent.width - 8; height: 11; radius: 3
                                        color: stCard.active ? page.kit.accent : page.kit.secondary
                                        border.width: 1; border.color: page.kit.ink
                                    }
                                    // Island 3 pills
                                    Row {
                                        visible: stCard.modelData === "island"
                                        x: 4; y: 4; spacing: 4
                                        Rectangle { width: 20; height: 11; radius: 4; color: stCard.active ? page.kit.accent : page.kit.secondary; border.width: 1; border.color: page.kit.ink }
                                        Rectangle { width: 22; height: 11; radius: 4; color: stCard.active ? page.kit.accent : page.kit.secondary; border.width: 1; border.color: page.kit.ink }
                                        Rectangle { width: 20; height: 11; radius: 4; color: stCard.active ? page.kit.accent : page.kit.secondary; border.width: 1; border.color: page.kit.ink }
                                    }
                                    // Separated chips
                                    Row {
                                        visible: stCard.modelData === "separated"
                                        x: 5; y: 5; spacing: 4
                                        Repeater { model: 5; Rectangle { width: 10; height: 9; radius: 3; color: stCard.active ? page.kit.accent : page.kit.secondary; border.width: 1; border.color: page.kit.ink } }
                                    }
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: page.win.friendly(stCard.modelData)
                                    font: page.kit.strongFont
                                    color: stCard.active ? page.kit.onFill : page.kit.text
                                }
                            }
                        }
                    }
                }
            }
        }

        CardBox {
            visible: page.bar.style === "frame"
            heading: "Frame Connection & Inner Corners"
            subtitle: page.leader.joinFrame === false
                ? "Independent frame edges: each frame bar keeps its own color and inner corner radius with an ink divider."
                : "Joined frame edges: all frame bars share the color and inner corner radius of " + Model.title(page.leader) + "."

            Row {
                width: parent.width; height: 36; spacing: 12
                Column {
                    width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter
                    Text { text: "Join frame edges across bars"; font: page.kit.strongFont; color: page.kit.text }
                    Text { text: "Seamlessly blends adjoining frame bars into one continuous perimeter."; font: page.kit.smallFont; color: page.kit.secondary }
                }
                BrutSwitch {
                    objectName: "toggle-joinFrame"
                    look: page.kit; anchors.verticalCenter: parent.verticalCenter
                    checked: page.leader.joinFrame !== false
                    onClicked: page.win.setValue(page.leader, "joinFrame", !checked)
                }
            }

            ColorRow {
                caption: "Frame surface color"
                target: page.frameSettings
                keyName: "frameColor"
                fallback: "frame"
                allowDefault: true
            }

            SliderRow {
                caption: "Inner corner radius · px"
                target: page.frameSettings
                keyName: "frameRadius"
                min: 0; max: Model.maxFrameRadius
            }
        }
    }

    // ==================== SUB-TAB 2: SIZE & PADDING ====================
    Column {
        visible: page.subTab === 2
        width: parent.width; spacing: 16

        CardBox {
            heading: "Bar Dimensions"
            SliderRow {
                caption: "Bar thickness · px"
                target: page.bar; keyName: "thickness"
                min: Model.minThickness; max: Model.maxThickness
            }
            Row {
                spacing: 8
                Text { text: "Quick presets:"; font: page.kit.smallFont; color: page.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                Repeater {
                    model: [28, 36, 44, 52, 64]
                    delegate: Raised {
                        required property int modelData
                        look: page.kit; height: 26
                        label: modelData + " px"
                        fill: page.bar.thickness === modelData ? page.kit.yellow : page.kit.paper
                        onClicked: page.win.setValue(page.bar, "thickness", modelData)
                    }
                }
            }
            SliderRow {
                visible: page.bar.style !== "frame"
                caption: "Outer screen gap · px"
                target: page.bar; keyName: "gap"
                min: 0; max: 32
            }
            SliderRow {
                caption: "Widget spacing · px"
                target: page.bar; keyName: "widgetGap"
                min: 0; max: Model.maxWidgetGap
                fallback: page.bar.thickness < 40 ? 5 : 8
            }
        }

        CardBox {
            heading: "Edge Padding (" + page.win.friendly(page.bar.edge) + " bar)"
            subtitle: "Fine-tune inner margins between bar edges and widgets. Automatically adapts to horizontal or vertical orientation."

            Raised {
                objectName: "reset-bar-padding"
                look: page.kit; height: 30
                label: "Reset padding defaults"
                visible: page.bar.widgetGap !== undefined || page.bar.padStart !== undefined
                    || page.bar.padEnd !== undefined || page.bar.padOuter !== undefined || page.bar.padInner !== undefined
                onClicked: {
                    delete page.bar.widgetGap
                    delete page.bar.padStart
                    delete page.bar.padEnd
                    delete page.bar.padOuter
                    delete page.bar.padInner
                    page.win.refresh()
                }
            }

            Repeater {
                model: Model.edgePaddingRows(page.bar.edge)
                delegate: SliderRow {
                    required property var modelData
                    caption: modelData.caption
                    target: page.bar; keyName: modelData.key
                    min: 0; max: modelData.max
                    fallback: modelData.kind === "end"
                        ? (page.bar.style === "island" ? 0 : 6)
                        : (page.bar.thickness < 40 ? Math.max(2, Math.floor((page.bar.thickness - 14) / 5)) : 6)
                }
            }
        }
    }

    // ==================== SUB-TAB 3: COLORS & BORDER ====================
    Column {
        visible: page.subTab === 3
        width: parent.width; spacing: 16

        CardBox {
            heading: "Bar Surface & Border"
            subtitle: "Auto follows your active palette or Matugen wallpaper colors. Pick any swatch or hex code to override this bar."

            ColorRow {
                visible: page.bar.style !== "frame"
                caption: "Bar background color"
                target: page.bar; keyName: "color"; fallback: "paper"; allowDefault: true
            }

            ColorRow {
                caption: "Outside line / border color"
                target: page.bar; keyName: "borderColor"; fallback: "ink"; allowDefault: true
            }

            SliderRow {
                caption: page.bar.style === "frame" ? "Widget chip radius · px" : "Bar corner radius · px"
                target: page.bar; keyName: "radius"
                min: 0; max: 32; fallback: 12
            }
        }
    }
}
