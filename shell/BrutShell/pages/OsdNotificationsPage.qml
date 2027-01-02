pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Controls.Basic
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

// Dedicated Neo-Brutalist OSD / Notifications settings page with live preview/test actions.
Column {
    id: page

    required property var win
    required property Look kit

    property string section: "" // "osd", "notifications", or "" (legacy tabbed)
    property int subTab: section === "notifications" ? 1 : 0
    readonly property bool showOsdSection: section === "osd" || (section === "" && subTab === 0)
    readonly property bool showNotifSection: section === "notifications" || (section === "" && subTab === 1)
    readonly property var osd: Model.osdSettings(win.draft)
    property string placementKind: ""
    readonly property var activeOsd: Model.osdConfigFor(osd, placementKind)
    readonly property string placement: activeOsd.position
    readonly property var axisMeta: Model.osdAxisMeta(placement)
    readonly property string xValueSummary: {
        if (axisMeta.xEdge === "left") return "Left " + activeOsd.offsetX + " px"
        if (axisMeta.xEdge === "right") return "Right " + activeOsd.offsetX + " px"
        const sx = activeOsd.shiftX ?? 0
        return sx === 0 ? "Centered" : (sx < 0 ? ("Left " + Math.abs(sx) + " px") : ("Right " + sx + " px"))
    }
    readonly property string yValueSummary: {
        if (axisMeta.yEdge === "top") return "Top " + activeOsd.offsetY + " px"
        if (axisMeta.yEdge === "bottom") return "Bottom " + activeOsd.offsetY + " px"
        const sy = activeOsd.shiftY ?? 0
        return sy === 0 ? "Centered" : (sy < 0 ? ("Up " + Math.abs(sy) + " px") : ("Down " + sy + " px"))
    }
    readonly property string activeAnchorTag: {
        const parts = []
        if (axisMeta.xEdge === "left") parts.push("Left")
        else if (axisMeta.xEdge === "right") parts.push("Right")
        if (axisMeta.yEdge === "top") parts.push("Top")
        else if (axisMeta.yEdge === "bottom") parts.push("Bottom")
        if (axisMeta.xEdge === "center") parts.push("X Center")
        if (axisMeta.yEdge === "center") parts.push("Y Center")
        return parts.join(" · ")
    }
    readonly property var kindLabels: ({
        "": "Default (All OSDs)",
        volume: "Volume",
        brightness: "Brightness",
        media: "Media",
        dnd: "Do not disturb",
        locks: "Lock keys"
    })
    readonly property string activeKindLabel: kindLabels[placementKind] ?? "Default (All OSDs)"
    readonly property int activeOverrideCount: Model.osdOverrideCount(osd, placementKind)

    function fieldOverridden(key) {
        if (!placementKind) return false
        const ov = osd.overrides?.[placementKind]
        if (ov && ov[key] !== undefined) return true
        if ((key === "offsetX" || key === "offsetY") && ov && ov.offset !== undefined) return true
        return key === "position" && !!osd.positions?.[placementKind]
    }

    function setActiveOsd(key, val) {
        if (!placementKind) {
            setOsd(key, val)
            return
        }
        const cur = Model.osdSettings(win.draft)
        const overrides = Object.assign({}, cur.overrides)
        const entry = Object.assign({}, overrides[placementKind] ?? {})
        if (val === undefined || val === null || val === "") {
            delete entry[key]
        } else {
            entry[key] = val
        }
        if (Object.keys(entry).length > 0) overrides[placementKind] = entry
        else delete overrides[placementKind]
        const positions = Object.assign({}, cur.positions)
        if (entry.position) positions[placementKind] = entry.position
        else delete positions[placementKind]
        cur.overrides = overrides
        cur.positions = positions
        win.draft.osd = cur
        win.refresh()
    }

    function resetActiveKind() {
        if (!placementKind) return
        const cur = Model.osdSettings(win.draft)
        const overrides = Object.assign({}, cur.overrides)
        const positions = Object.assign({}, cur.positions)
        delete overrides[placementKind]
        delete positions[placementKind]
        cur.overrides = overrides
        cur.positions = positions
        win.draft.osd = cur
        win.refresh()
    }

    function testActiveKind() {
        if (placementKind === "brightness") Shell.showOsd("brightness", "Brightness", 85, "Display", "\ue706", "")
        else if (placementKind === "media") Shell.showOsd("media", "Playing", -1, "Yasbrutalist Synthwave", "\uf5b0", "")
        else if (placementKind === "dnd") Shell.showOsd("dnd", "Do Not Disturb On", -1, "Notifications silenced", "\ue708", "")
        else if (placementKind === "locks") Shell.showOsd("lock-on", "Caps Lock On", -1, "Uppercase enabled", "\ue755", "")
        else Shell.showOsd("volume", "Volume", 72, "Speakers (Preview)", "\ue995", "")
    }

    function setPlacement(position) {
        setActiveOsd("position", position)
    }
    readonly property var notif: Model.notificationSettings(win.draft)
    readonly property var monitorChoices: [
        { id: "all", label: "All displays" },
        { id: "cursor", label: "Active / Cursor" },
        { id: "primary", label: "Primary" }
    ].concat(Qt.application.screens.map((s, i) => ({ id: s.name || ("display-" + i), label: s.name || ("Display " + (i + 1)) })))

    spacing: 16

    function setOsd(key, val) {
        const cur = Model.osdSettings(win.draft)
        cur[key] = val
        win.draft.osd = cur
        win.refresh()
    }

    function setNotif(key, val) {
        const cur = Model.notificationSettings(win.draft)
        cur[key] = val
        win.draft.notifications = cur
        win.refresh()
    }

    component CardBox: Rectangle {
        id: box
        default property alias content: inner.data
        property string heading: ""
        property string subtitle: ""
        width: page.width
        implicitHeight: inner.implicitHeight + 34
        color: page.kit.face
        border.width: 2; border.color: page.kit.ink
        radius: 14
        Column {
            id: inner
            x: 20; y: 16; width: parent.width - 40; spacing: 14
            Column {
                visible: box.heading !== ""
                width: parent.width; spacing: 2
                Text { text: box.heading; font: page.kit.titleFont; color: page.kit.text }
                Text { visible: box.subtitle !== ""; width: parent.width; wrapMode: Text.WordWrap; text: box.subtitle; font: page.kit.smallFont; color: page.kit.secondary }
            }
        }
    }

    // Sub-tab switcher header (only shown when rendered in legacy combined mode)
    Row {
        visible: page.section === ""
        width: parent.width; spacing: 10
        Raised {
            objectName: "osd-tab-osd"
            look: page.kit; height: 38
            glyph: "\ue767"; label: "On-Screen Display (OSD)"
            fill: page.subTab === 0 ? page.kit.yellow : page.kit.face
            onClicked: page.subTab = 0
        }
        Raised {
            objectName: "osd-tab-notifications"
            look: page.kit; height: 38
            glyph: "\uea8f"; label: "Notifications"
            fill: page.subTab === 1 ? page.kit.yellow : page.kit.face
            onClicked: page.subTab = 1
        }
    }

    // ==================== SECTION: ON-SCREEN DISPLAY (OSD) ====================
    Column {
        visible: page.showOsdSection
        width: parent.width; spacing: 16

        // Master + Live Test Bar
        CardBox {
            Item {
                width: parent.width; height: 42
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 140; spacing: 12
                    BrutSwitch {
                        objectName: "osd-master-enable"
                        look: page.kit; anchors.verticalCenter: parent.verticalCenter
                        checked: page.osd.enabled
                        Accessible.name: "Enable custom On-Screen Display"
                        onClicked: page.setOsd("enabled", !checked)
                    }
                    Column {
                        width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Text { text: "Enable On-Screen Display"; font: page.kit.strongFont; color: page.kit.text }
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: "Shows crisp volume, mute, brightness, media, and Do Not Disturb popups using your active theme."
                            font: page.kit.smallFont; color: page.kit.secondary
                        }
                    }
                }
                Tag {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    look: page.kit
                    fill: page.osd.enabled ? page.kit.green : page.kit.inset
                    label: page.osd.enabled ? "Active" : "Off"
                }
            }

            // Live Test / Preview buttons
            Rectangle {
                width: parent.width; height: testOsdCol.implicitHeight + 20; radius: 10
                color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                Column {
                    id: testOsdCol
                    x: 12; y: 10; width: parent.width - 24; spacing: 8
                    Text { text: "Live OSD preview (uses your current draft settings immediately)"; font: page.kit.smallFont; color: page.kit.secondary }
                    Flow {
                        width: parent.width; spacing: 8
                        Raised {
                            objectName: "osd-test-volume"
                            look: page.kit; height: 30; glyph: "\ue995"; label: "Volume 72%"; fill: page.kit.accent
                            onClicked: Shell.showOsd("volume", "Volume", 72, "Speakers (Preview)", "\ue995", "")
                        }
                        Raised {
                            objectName: "osd-test-mute"
                            look: page.kit; height: 30; glyph: "\ue74f"; label: "Muted"; fill: page.kit.coral
                            onClicked: Shell.showOsd("volume", "Muted", 0, "Speakers (Preview)", "\ue74f", "")
                        }
                        Raised {
                            objectName: "osd-test-brightness"
                            look: page.kit; height: 30; glyph: "\ue706"; label: "Brightness 85%"; fill: page.kit.yellow
                            onClicked: Shell.showOsd("brightness", "Brightness", 85, "Display", "\ue706", "")
                        }
                        Raised {
                            objectName: "osd-test-media"
                            look: page.kit; height: 30; glyph: "\uf5b0"; label: "Media"; fill: page.kit.pink
                            onClicked: Shell.showOsd("media", "Playing", -1, "Yasbrutalist Synthwave", "\uf5b0", "")
                        }
                        Raised {
                            objectName: "osd-test-dnd"
                            look: page.kit; height: 30; glyph: "\ue708"; label: "DND"; fill: page.kit.purple
                            onClicked: Shell.showOsd("dnd", "Do Not Disturb On", -1, "Notifications silenced", "\ue708", "")
                        }
                        Raised {
                            objectName: "osd-test-capslock"
                            look: page.kit; height: 30; glyph: "\ue755"; label: "Caps On"; fill: page.kit.green
                            onClicked: Shell.showOsd("lock-on", "Caps Lock On", -1, "Uppercase enabled", "\ue755", "")
                        }
                        Raised {
                            objectName: "osd-test-capslock-off"
                            look: page.kit; height: 30; glyph: "\ue755"; label: "Caps Off"; fill: page.kit.face
                            onClicked: Shell.showOsd("lock-off", "Caps Lock Off", -1, "Lowercase", "\ue755", "")
                        }
                    }
                }
            }
        }

        // Visual Position, Style, Monitor, Timing & Per-Function Selector Card
        CardBox {
            heading: "Placement, Style & Per-Function Config"
            subtitle: page.placementKind === ""
                ? "Editing shared defaults for all OSDs. Pick a specific function below to give it its own position, style, monitor, timing, visuals, or sound."
                : ("Customizing " + page.activeKindLabel + " independently. Any unchanged setting inherits from Default.")

            Rectangle {
                width: parent.width
                height: kindBar.implicitHeight + 16
                radius: 10
                color: page.placementKind !== "" ? Qt.alpha(page.kit.yellow, 0.18) : page.kit.inset
                border.width: 2; border.color: page.kit.ink

                Flow {
                    id: kindBar
                    x: 10; y: 8
                    width: parent.width - 20
                    spacing: 8

                    BrutCombo {
                        objectName: "osd-placement-kind"
                        look: page.kit
                        width: 220
                        Accessible.name: "OSD function to customize"
                        model: [""].concat(Model.osdKinds)
                        currentIndex: model.indexOf(page.placementKind)
                        labelFormatter: k => (page.kindLabels[k] ?? k) + (Model.osdHasOverrides(page.osd, k) ? " •" : "")
                        onActivated: i => page.placementKind = model[i]
                    }

                    Item {
                        height: 34; width: kindStatusTag.implicitWidth
                        Tag {
                            id: kindStatusTag
                            objectName: "osd-kind-status"
                            anchors.verticalCenter: parent.verticalCenter
                            look: page.kit
                            fill: page.placementKind === ""
                                ? page.kit.sky
                                : (page.activeOverrideCount > 0 ? page.kit.yellow : page.kit.paper)
                            label: page.placementKind === ""
                                ? "Editing defaults"
                                : (page.activeOverrideCount > 0
                                    ? (page.activeOverrideCount + (page.activeOverrideCount === 1 ? " override" : " overrides"))
                                    : "Inheriting defaults")
                        }
                    }

                    Raised {
                        objectName: "osd-reset-placement"
                        look: page.kit; height: 34
                        visible: page.placementKind !== ""
                        enabled: page.activeOverrideCount > 0
                        label: enabled ? "Reset to default" : "Using defaults"
                        fill: enabled ? page.kit.coral : page.kit.paper
                        onClicked: page.resetActiveKind()
                    }

                    Raised {
                        objectName: "osd-test-active-kind"
                        visible: page.placementKind !== ""
                        look: page.kit; height: 34
                        glyph: "\ue768"; glyphSize: 11
                        label: "Test " + page.activeKindLabel
                        fill: page.kit.accent
                        onClicked: page.testActiveKind()
                    }
                }
            }
            // Visual 8-point monitor placement picker
            Rectangle {
                width: parent.width; height: 186; radius: 12
                color: page.kit.inset; border.width: 2; border.color: page.kit.ink

                Rectangle {
                    id: osdMap
                    anchors.centerIn: parent
                    width: Math.min(500, parent.width - 36); height: 158; radius: 10
                    color: page.kit.paper; border.width: 3; border.color: page.kit.ink

                    // Active edge margin highlight bars on the monitor diagram
                    Rectangle {
                        objectName: "osd-edge-indicator-left"
                        visible: page.axisMeta.xEdge === "left"
                        x: 3; y: 12; width: 4; height: parent.height - 24; radius: 2
                        color: page.kit.accent
                    }
                    Rectangle {
                        objectName: "osd-edge-indicator-right"
                        visible: page.axisMeta.xEdge === "right"
                        x: parent.width - 7; y: 12; width: 4; height: parent.height - 24; radius: 2
                        color: page.kit.accent
                    }
                    Rectangle {
                        objectName: "osd-edge-indicator-top"
                        visible: page.axisMeta.yEdge === "top"
                        x: 12; y: 3; width: parent.width - 24; height: 4; radius: 2
                        color: page.kit.yellow
                    }
                    Rectangle {
                        objectName: "osd-edge-indicator-bottom"
                        visible: page.axisMeta.yEdge === "bottom"
                        x: 12; y: parent.height - 7; width: parent.width - 24; height: 4; radius: 2
                        color: page.kit.yellow
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 4
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 6
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Model.osdPositions.find(p => p.id === page.placement)?.name ?? page.placement
                                font: page.kit.strongFont; color: page.kit.text
                            }
                            Tag {
                                visible: page.fieldOverridden("position")
                                anchors.verticalCenter: parent.verticalCenter
                                look: page.kit; fill: page.kit.yellow; label: "Custom"
                            }
                        }
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            height: 22; width: mapMarginTxt.implicitWidth + 16; radius: 6
                            color: page.kit.inset
                            border.width: 1.5; border.color: page.kit.ink
                            Text {
                                id: mapMarginTxt
                                objectName: "osd-map-margins"
                                anchors.centerIn: parent
                                text: "X: " + page.xValueSummary + "  ·  Y: " + page.yValueSummary
                                font.family: "Cascadia Mono"; font.pixelSize: 10; font.weight: Font.Bold
                                color: page.kit.secondary
                            }
                        }
                    }

                    component PosSpot: Raised {
                        required property string posId
                        required property string shortName
                        objectName: "osd-pos-" + posId
                        look: page.kit; height: 28
                        label: shortName
                        fill: page.placement === posId ? page.kit.yellow : page.kit.face
                        onClicked: page.setPlacement(posId)
                    }

                    PosSpot { posId: "top-left"; shortName: "TL"; x: 10; y: 10; width: 62 }
                    PosSpot { posId: "top-center"; shortName: "Top"; anchors.horizontalCenter: parent.horizontalCenter; y: 10; width: 96 }
                    PosSpot { posId: "top-right"; shortName: "TR"; x: parent.width - 72; y: 10; width: 62 }
                    PosSpot { posId: "left-center"; shortName: "Left"; x: 10; anchors.verticalCenter: parent.verticalCenter; width: 62 }
                    PosSpot { posId: "right-center"; shortName: "Right"; x: parent.width - 72; anchors.verticalCenter: parent.verticalCenter; width: 62 }
                    PosSpot { posId: "bottom-left"; shortName: "BL"; x: 10; y: parent.height - 38; width: 62 }
                    PosSpot { posId: "bottom-center"; shortName: "Bottom"; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 38; width: 96 }
                    PosSpot { posId: "bottom-right"; shortName: "BR"; x: parent.width - 72; y: parent.height - 38; width: 62 }
                }
            }

            // Style cards
            Column {
                width: parent.width; spacing: 8
                Row {
                    spacing: 8
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "OSD layout style"; font: page.kit.strongFont; color: page.kit.text }
                    Tag { visible: page.fieldOverridden("style"); anchors.verticalCenter: parent.verticalCenter; look: page.kit; fill: page.kit.yellow; label: "Custom" }
                }
                Row {
                    width: parent.width; spacing: 10
                    Repeater {
                        model: [
                            { id: "pill", name: "Pill", desc: "Compact horizontal bar" },
                            { id: "card", name: "Card", desc: "Bold header + wide meter" },
                            { id: "vertical", name: "Vertical Bar", desc: "Tall upright side gauge" }
                        ]
                        delegate: AbstractButton {
                            id: stBtn
                            required property var modelData
                            readonly property bool active: page.activeOsd.style === modelData.id
                            objectName: "osd-style-" + modelData.id
                            width: Math.floor((parent.width - 20) / 3); height: 64; padding: 0
                            onClicked: page.setActiveOsd("style", modelData.id)
                            background: Rectangle {
                                radius: 10
                                color: stBtn.active ? page.kit.yellow : (stBtn.hovered ? page.kit.highlight : page.kit.paper)
                                border.width: stBtn.active ? 3 : 2; border.color: page.kit.ink
                            }
                            contentItem: Item {
                                Column {
                                    anchors.centerIn: parent; spacing: 2
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: stBtn.modelData.name; font: page.kit.strongFont; color: stBtn.active ? page.kit.onFill : page.kit.text }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: stBtn.modelData.desc; font: page.kit.smallFont; color: stBtn.active ? page.kit.onFill : page.kit.secondary }
                                }
                            }
                        }
                    }
                }
            }

            // Target monitor
            Column {
                width: parent.width; spacing: 8
                Row {
                    spacing: 8
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Show on monitor"; font: page.kit.strongFont; color: page.kit.text }
                    Tag { visible: page.fieldOverridden("screen"); anchors.verticalCenter: parent.verticalCenter; look: page.kit; fill: page.kit.yellow; label: "Custom" }
                }
                Flow {
                    width: parent.width; spacing: 6
                    Repeater {
                        model: page.monitorChoices
                        delegate: Raised {
                            required property var modelData
                            objectName: "osd-screen-" + modelData.id
                            look: page.kit; height: 28
                            label: modelData.label
                            fill: page.activeOsd.screen === modelData.id ? page.kit.yellow : page.kit.paper
                            onClicked: page.setActiveOsd("screen", modelData.id)
                        }
                    }
                }
            }

            // Duration slider
            Row {
                width: parent.width; height: 32; spacing: 12
                Text { width: 212; text: "Display duration · " + (page.activeOsd.duration / 1000).toFixed(1) + " s" + (page.fieldOverridden("duration") ? " •" : ""); font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight }
                BrutSlider {
                    objectName: "osd-duration-slider"
                    width: parent.width - 226; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 600; to: 6000; stepSize: 200
                    value: page.activeOsd.duration
                    onMoved: page.setActiveOsd("duration", Math.round(value))
                }
            }

            // Explicit X (Left / Right) and Y (Top / Bottom) edge margin & offset controls
            Rectangle {
                width: parent.width
                height: marginBoxCol.implicitHeight + 24
                radius: 10
                color: page.kit.inset
                border.width: 2; border.color: page.kit.ink

                Column {
                    id: marginBoxCol
                    x: 12; y: 12
                    width: parent.width - 24
                    spacing: 12

                    Item {
                        width: parent.width; height: 24
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Edge margins & position offset (X / Y)"
                            font: page.kit.strongFont; color: page.kit.text
                        }
                        Tag {
                            objectName: "osd-anchor-tag"
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            look: page.kit
                            fill: page.kit.paper
                            label: page.activeAnchorTag
                        }
                    }

                    Item {
                        width: parent.width
                        height: 32
                        Text {
                            id: barMarginLabel
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Measure margins from visible bars" + (page.fieldOverridden("afterBars") ? " •" : "")
                            font: page.kit.strongFont
                            color: page.kit.text
                        }
                        BrutSwitch {
                            id: barMarginSwitch
                            objectName: "osd-after-bars"
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            look: page.kit
                            Accessible.name: barMarginLabel.text
                            activeFocusOnTab: true
                            Keys.onSpacePressed: clicked()
                            Keys.onReturnPressed: clicked()
                            checked: page.activeOsd.afterBars
                            onClicked: page.setActiveOsd("afterBars", !checked)
                        }
                    }

                    // Horizontal (X) margin or center offset
                    Column {
                        width: parent.width; spacing: 5

                        Item {
                            width: parent.width; height: 26

                            Rectangle {
                                id: xAxisBadge
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                width: 82; height: 24; radius: 6
                                color: page.axisMeta.xEdge === "center" ? page.kit.sky : page.kit.accent
                                border.width: 2; border.color: page.kit.ink
                                Text {
                                    objectName: "osd-x-badge"
                                    anchors.centerIn: parent
                                    text: page.axisMeta.xBadge
                                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.4
                                    color: Skin.readable(parent.color, page.kit.onFill)
                                }
                            }

                            Text {
                                objectName: "osd-x-label"
                                anchors {
                                    left: xAxisBadge.right; leftMargin: 10
                                    right: xResetBtn.visible ? xResetBtn.left : parent.right
                                    rightMargin: xResetBtn.visible ? 8 : 0
                                    verticalCenter: parent.verticalCenter
                                }
                                text: page.axisMeta.xLabel + " · " + (page.axisMeta.xEdge === "center" ? page.xValueSummary : (page.activeOsd.offsetX + " px")) + (page.fieldOverridden(page.axisMeta.xField) ? " •" : "")
                                font: page.kit.strongFont; color: page.kit.text
                                elide: Text.ElideRight
                            }

                            Raised {
                                id: xResetBtn
                                objectName: "osd-shift-x-reset"
                                visible: page.axisMeta.xEdge === "center" && (page.activeOsd.shiftX ?? 0) !== 0
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                look: page.kit; height: 24; label: "Center"
                                fill: page.kit.paper
                                onClicked: page.setActiveOsd("shiftX", 0)
                            }
                        }

                        BrutSlider {
                            objectName: "osd-offset-x-slider"
                            visible: page.axisMeta.xEdge !== "center"
                            width: parent.width
                            look: page.kit; fill: page.kit.accent
                            from: 0; to: 320; stepSize: 4
                            value: page.activeOsd.offsetX
                            onMoved: page.setActiveOsd("offsetX", Math.round(value))
                        }

                        BrutSlider {
                            objectName: "osd-shift-x-slider"
                            visible: page.axisMeta.xEdge === "center"
                            width: parent.width
                            look: page.kit; fill: page.kit.sky
                            from: -320; to: 320; stepSize: 4
                            value: page.activeOsd.shiftX
                            onMoved: page.setActiveOsd("shiftX", Math.round(value))
                        }

                        Item {
                            width: parent.width; height: 15
                            Text {
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                text: page.axisMeta.xEdge === "center" ? "← Left (-320 px)" : "0 px (edge)"
                                font: page.kit.smallFont; color: page.kit.secondary
                            }
                            Text {
                                visible: page.axisMeta.xEdge === "center"
                                anchors.centerIn: parent
                                text: "Center (0)"
                                font: page.kit.smallFont; color: page.kit.secondary
                            }
                            Text {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                text: page.axisMeta.xEdge === "left" ? "Rightward → 320 px"
                                    : page.axisMeta.xEdge === "right" ? "← Leftward 320 px"
                                    : "Right (+320 px) →"
                                font: page.kit.smallFont; color: page.kit.secondary
                            }
                        }
                    }

                    Rectangle { width: parent.width; height: 1; color: Qt.alpha(page.kit.ink, 0.14) }

                    // Vertical (Y) margin or center offset
                    Column {
                        width: parent.width; spacing: 5

                        Item {
                            width: parent.width; height: 26

                            Rectangle {
                                id: yAxisBadge
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                width: 82; height: 24; radius: 6
                                color: page.axisMeta.yEdge === "center" ? page.kit.sky : page.kit.yellow
                                border.width: 2; border.color: page.kit.ink
                                Text {
                                    objectName: "osd-y-badge"
                                    anchors.centerIn: parent
                                    text: page.axisMeta.yBadge
                                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.4
                                    color: Skin.readable(parent.color, page.kit.onFill)
                                }
                            }

                            Text {
                                objectName: "osd-y-label"
                                anchors {
                                    left: yAxisBadge.right; leftMargin: 10
                                    right: yResetBtn.visible ? yResetBtn.left : parent.right
                                    rightMargin: yResetBtn.visible ? 8 : 0
                                    verticalCenter: parent.verticalCenter
                                }
                                text: page.axisMeta.yLabel + " · " + (page.axisMeta.yEdge === "center" ? page.yValueSummary : (page.activeOsd.offsetY + " px")) + (page.fieldOverridden(page.axisMeta.yField) ? " •" : "")
                                font: page.kit.strongFont; color: page.kit.text
                                elide: Text.ElideRight
                            }

                            Raised {
                                id: yResetBtn
                                objectName: "osd-shift-y-reset"
                                visible: page.axisMeta.yEdge === "center" && (page.activeOsd.shiftY ?? 0) !== 0
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                look: page.kit; height: 24; label: "Center"
                                fill: page.kit.paper
                                onClicked: page.setActiveOsd("shiftY", 0)
                            }
                        }

                        BrutSlider {
                            objectName: "osd-offset-y-slider"
                            visible: page.axisMeta.yEdge !== "center"
                            width: parent.width
                            look: page.kit; fill: page.kit.yellow
                            from: 0; to: 320; stepSize: 4
                            value: page.activeOsd.offsetY
                            onMoved: page.setActiveOsd("offsetY", Math.round(value))
                        }

                        BrutSlider {
                            objectName: "osd-shift-y-slider"
                            visible: page.axisMeta.yEdge === "center"
                            width: parent.width
                            look: page.kit; fill: page.kit.sky
                            from: -320; to: 320; stepSize: 4
                            value: page.activeOsd.shiftY
                            onMoved: page.setActiveOsd("shiftY", Math.round(value))
                        }

                        Item {
                            width: parent.width; height: 15
                            Text {
                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                text: page.axisMeta.yEdge === "center" ? "↑ Up (-320 px)" : "0 px (edge)"
                                font: page.kit.smallFont; color: page.kit.secondary
                            }
                            Text {
                                visible: page.axisMeta.yEdge === "center"
                                anchors.centerIn: parent
                                text: "Center (0)"
                                font: page.kit.smallFont; color: page.kit.secondary
                            }
                            Text {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                text: page.axisMeta.yEdge === "top" ? "Downward ↓ 320 px"
                                    : page.axisMeta.yEdge === "bottom" ? "↑ Upward 320 px"
                                    : "Down (+320 px) ↓"
                                font: page.kit.smallFont; color: page.kit.secondary
                            }
                        }
                    }
                }
            }

            // Per-function Visual Elements & Audio Feedback (follows the same function selector!)
            Rectangle {
                width: parent.width; height: 2; color: Qt.alpha(page.kit.ink, 0.16)
            }

            Column {
                width: parent.width; spacing: 10

                Item {
                    width: parent.width; height: 24
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Visual elements & audio"
                        font: page.kit.strongFont; color: page.kit.text
                    }
                    Tag {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: page.kit
                        fill: page.placementKind === "" ? page.kit.inset : page.kit.yellow
                        label: page.activeKindLabel
                    }
                }

                Grid {
                    width: parent.width; columns: 2; columnSpacing: 12; rowSpacing: 10
                    Repeater {
                        model: [
                            { key: "showPercent", label: "Show numeric percentage", perKind: true },
                            { key: "showBar", label: "Show progress meter bar", perKind: true },
                            { key: "sound", label: "Play subtle audio feedback", perKind: true },
                            { key: "hideWindowsOsd", label: "Hide original Windows OSD (global)", perKind: false }
                        ]
                        delegate: Rectangle {
                            id: osdElSw
                            required property var modelData
                            readonly property bool isCustom: modelData.perKind && page.fieldOverridden(modelData.key)
                            width: Math.floor((parent.width - 12) / 2); height: 44; radius: 9
                            color: isCustom ? Qt.alpha(page.kit.yellow, 0.16) : page.kit.inset
                            border.width: 2; border.color: page.kit.ink
                            Text {
                                x: 12; width: parent.width - 72; anchors.verticalCenter: parent.verticalCenter
                                text: osdElSw.modelData.label + (osdElSw.isCustom ? " •" : "")
                                font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight
                            }
                            BrutSwitch {
                                objectName: "osd-opt-" + osdElSw.modelData.key
                                look: page.kit; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                checked: osdElSw.modelData.perKind ? !!page.activeOsd[osdElSw.modelData.key] : !!page.osd[osdElSw.modelData.key]
                                onClicked: {
                                    if (osdElSw.modelData.perKind) page.setActiveOsd(osdElSw.modelData.key, !checked)
                                    else page.setOsd(osdElSw.modelData.key, !checked)
                                }
                            }
                        }
                    }
                }

                Column {
                    visible: !!page.activeOsd.sound
                    width: parent.width
                    spacing: 10

                    Row {
                        width: parent.width; spacing: 8
                        Text { text: "Sound style:"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                        Repeater {
                            model: Model.osdSoundStyles
                            delegate: Raised {
                                required property var modelData
                                objectName: "osd-sound-" + modelData.id
                                look: page.kit; height: 28
                                label: modelData.name
                                fill: page.activeOsd.soundStyle === modelData.id ? page.kit.yellow : page.kit.paper
                                onClicked: {
                                    page.setActiveOsd("soundStyle", modelData.id)
                                    Shell.playUiSound(modelData.id === "marimba" ? "toggle_on" : modelData.id, false)
                                }
                            }
                        }
                        Tag {
                            visible: page.fieldOverridden("soundStyle")
                            anchors.verticalCenter: parent.verticalCenter
                            look: page.kit; fill: page.kit.yellow; label: "Custom"
                        }
                    }

                    Column {
                        visible: page.placementKind === ""
                        width: parent.width; spacing: 6
                        Text { text: "Default audio feedback events:"; font: page.kit.strongFont; color: page.kit.text }
                        Flow {
                            width: parent.width; spacing: 8
                            Repeater {
                                model: [
                                    { key: "soundVolume", label: "Volume & Mute", icon: "\ue767" },
                                    { key: "soundBrightness", label: "Brightness", icon: "\ue706" },
                                    { key: "soundMedia", label: "Media", icon: "\ue8d6" },
                                    { key: "soundDnd", label: "Do Not Disturb", icon: "\ue708" },
                                    { key: "soundLocks", label: "Lock Keys (Caps/Num/Scroll/Ins)", icon: "\ue765" }
                                ]
                                delegate: Raised {
                                    required property var modelData
                                    readonly property bool active: !!page.osd[modelData.key]
                                    objectName: "osd-snd-ev-" + modelData.key
                                    look: page.kit; height: 28
                                    glyph: active ? "\ue73e" : modelData.icon
                                    label: modelData.label
                                    fill: active ? page.kit.green : page.kit.paper
                                    onClicked: page.setOsd(modelData.key, !active)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Which OSDs to show
        CardBox {
            heading: "Which OSDs to Show"
            subtitle: "Choose exactly which system events and keyboard lock keys trigger the On-Screen Display."

            Grid {
                width: parent.width; columns: 2; columnSpacing: 12; rowSpacing: 10
                Repeater {
                    model: [
                        { key: "volume", label: "Volume & mute changes" },
                        { key: "brightness", label: "Display brightness changes" },
                        { key: "media", label: "Media play / pause state" },
                        { key: "dnd", label: "Do Not Disturb toggle" },
                        { key: "capslock", label: "Caps Lock on / off" },
                        { key: "numlock", label: "Num Lock on / off" },
                        { key: "scrolllock", label: "Scroll Lock on / off" },
                        { key: "insertKey", label: "Insert / Overwrite key" }
                    ]
                    delegate: Rectangle {
                        id: osdSw
                        required property var modelData
                        width: Math.floor((parent.width - 12) / 2); height: 44; radius: 9
                        color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                        Text {
                            x: 12; width: parent.width - 72; anchors.verticalCenter: parent.verticalCenter
                            text: osdSw.modelData.label; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight
                        }
                        BrutSwitch {
                            objectName: "osd-opt-" + osdSw.modelData.key
                            look: page.kit; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            checked: !!page.osd[osdSw.modelData.key]
                            onClicked: page.setOsd(osdSw.modelData.key, !checked)
                        }
                    }
                }
            }
        }
    }

    // ==================== SECTION: NOTIFICATIONS ====================
    Column {
        visible: page.showNotifSection
        width: parent.width; spacing: 16

        // Master + Live Test Bar
        CardBox {
            Item {
                width: parent.width; height: 42
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 140; spacing: 12
                    BrutSwitch {
                        objectName: "notif-master-enable"
                        look: page.kit; anchors.verticalCenter: parent.verticalCenter
                        checked: page.notif.enabled
                        Accessible.name: "Enable custom Notifications"
                        onClicked: page.setNotif("enabled", !checked)
                    }
                    Column {
                        width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Text { text: "Enable Notifications"; font: page.kit.strongFont; color: page.kit.text }
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: "Displays incoming Windows & shell alerts in a customizable stack with hover-pause and sounds."
                            font: page.kit.smallFont; color: page.kit.secondary
                        }
                    }
                }
                Tag {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    look: page.kit
                    fill: page.notif.enabled ? page.kit.green : page.kit.inset
                    label: page.notif.enabled ? "Active" : "Off"
                }
            }

            // Live Test Notifications
            Rectangle {
                width: parent.width; height: testToastCol.implicitHeight + 20; radius: 10
                color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                Column {
                    id: testToastCol
                    x: 12; y: 10; width: parent.width - 24; spacing: 8
                    Text { text: "Send live test notifications (uses your current draft layout, timeout & sound)"; font: page.kit.smallFont; color: page.kit.secondary }
                    Flow {
                        width: parent.width; spacing: 8
                        Raised {
                            objectName: "notif-test-normal"
                            look: page.kit; height: 30; glyph: "\uea8f"; label: "Info notification"; fill: page.kit.accent
                            onClicked: Shell.showToast("Yasbrutalist", "Build complete", "Your desktop notification stack is live.", "normal", "\uea8f")
                        }
                        Raised {
                            objectName: "notif-test-warning"
                            look: page.kit; height: 30; glyph: "\ue7ba"; label: "Warning notification"; fill: page.kit.yellow
                            onClicked: Shell.showToast("System Monitor", "High memory usage", "RAM climbed past 85%. Click to inspect or dismiss.", "warning", "\ue7ba")
                        }
                        Raised {
                            objectName: "notif-test-critical"
                            look: page.kit; height: 30; glyph: "\ue783"; label: "Critical notification"; fill: page.kit.coral
                            onClicked: Shell.showToast("Power", "Battery critically low", "Plug in your charger soon to avoid sleep.", "critical", "\ue783")
                        }
                        Raised {
                            objectName: "notif-test-clear"
                            look: page.kit; height: 30; label: "Clear all"; fill: page.kit.paper
                            onClicked: Shell.clearToasts()
                        }
                    }
                }
            }
        }

        // Position, Monitor & Sizing Card
        CardBox {
            heading: "Stack Position, Monitor & Dimensions"
            subtitle: "Choose where notifications stack on screen, how wide they are, and how many appear at once."

            // 6-point monitor diagram
            Rectangle {
                width: parent.width; height: 170; radius: 12
                color: page.kit.inset; border.width: 2; border.color: page.kit.ink

                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(500, parent.width - 36); height: 142; radius: 10
                    color: page.kit.paper; border.width: 3; border.color: page.kit.ink

                    Text {
                        anchors.centerIn: parent
                        text: Model.notificationPositions.find(p => p.id === page.notif.position)?.name ?? page.notif.position
                        font: page.kit.strongFont; color: page.kit.secondary
                    }

                    component ToastSpot: Raised {
                        required property string posId
                        required property string shortName
                        objectName: "notif-pos-" + posId
                        look: page.kit; height: 28
                        label: shortName
                        fill: page.notif.position === posId ? page.kit.yellow : page.kit.face
                        onClicked: page.setNotif("position", posId)
                    }

                    ToastSpot { posId: "top-left"; shortName: "Top Left"; x: 10; y: 10; width: 112 }
                    ToastSpot { posId: "top-center"; shortName: "Top Center"; anchors.horizontalCenter: parent.horizontalCenter; y: 10; width: 112 }
                    ToastSpot { posId: "top-right"; shortName: "Top Right"; x: parent.width - 122; y: 10; width: 112 }
                    ToastSpot { posId: "bottom-left"; shortName: "Bottom Left"; x: 10; y: parent.height - 38; width: 112 }
                    ToastSpot { posId: "bottom-center"; shortName: "Bottom Ctr"; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 38; width: 112 }
                    ToastSpot { posId: "bottom-right"; shortName: "Bottom Right"; x: parent.width - 122; y: parent.height - 38; width: 112 }
                }
            }

            // Target display
            Column {
                width: parent.width; spacing: 8
                Text { text: "Show on monitor"; font: page.kit.strongFont; color: page.kit.text }
                Flow {
                    width: parent.width; spacing: 6
                    Repeater {
                        model: page.monitorChoices
                        delegate: Raised {
                            required property var modelData
                            objectName: "notif-screen-" + modelData.id
                            look: page.kit; height: 28
                            label: modelData.label
                            fill: page.notif.screen === modelData.id ? page.kit.yellow : page.kit.paper
                            onClicked: page.setNotif("screen", modelData.id)
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width; height: fullscreenText.implicitHeight + 22; radius: 9
                color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                Column {
                    id: fullscreenText
                    x: 12; width: parent.width - 88; spacing: 3
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        id: fullscreenLabel
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "Hide notifications on fullscreen displays"
                        font: page.kit.strongFont; color: page.kit.text
                    }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: "When an app or game fills a screen, notifications still appear on other selected displays."
                        font: page.kit.smallFont; color: page.kit.secondary
                    }
                }
                BrutSwitch {
                    objectName: "notif-opt-hideOnFullscreen"
                    look: page.kit
                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    checked: page.notif.hideOnFullscreen
                    Accessible.name: fullscreenLabel.text
                    activeFocusOnTab: true
                    Keys.onSpacePressed: clicked()
                    Keys.onReturnPressed: clicked()
                    onClicked: page.setNotif("hideOnFullscreen", !checked)
                    Rectangle {
                        anchors.fill: parent; anchors.margins: -4
                        visible: parent.activeFocus
                        color: "transparent"; radius: 12; border.width: 2; border.color: page.kit.text
                    }
                }
            }

            Row {
                width: parent.width; height: 32; spacing: 12
                Text { width: 196; text: "Auto-dismiss · " + (page.notif.timeout === 0 ? "Stay until dismissed" : ((page.notif.timeout / 1000).toFixed(1) + " s")); font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    width: parent.width - 210; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 0; to: 15000; stepSize: 500
                    value: page.notif.timeout
                    onMoved: page.setNotif("timeout", Math.round(value))
                }
            }
            Row {
                width: parent.width; height: 32; spacing: 12
                Text { width: 210; text: "Max stacked notifications · " + page.notif.maxVisible; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    width: parent.width - 224; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 1; to: 8; stepSize: 1
                    value: page.notif.maxVisible
                    onMoved: page.setNotif("maxVisible", Math.round(value))
                }
            }
            Row {
                width: parent.width; height: 32; spacing: 12
                Text { width: 210; text: "Notification width · " + page.notif.width + " px"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    width: parent.width - 224; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 260; to: 480; stepSize: 8
                    value: page.notif.width
                    onMoved: page.setNotif("width", Math.round(value))
                }
            }
            Row {
                width: parent.width; height: 32; spacing: 12
                Text { width: 210; text: "Screen offset · " + page.notif.offset + " px"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    width: parent.width - 224; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 8; to: 120; stepSize: 4
                    value: page.notif.offset
                    onMoved: page.setNotif("offset", Math.round(value))
                }
            }
            Row {
                visible: !page.notif.connectedStack
                width: parent.width; height: 32; spacing: 12
                Text { width: 210; text: "Gap between notifications · " + page.notif.spacing + " px"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    width: parent.width - 224; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 4; to: 28; stepSize: 2
                    value: page.notif.spacing
                    onMoved: page.setNotif("spacing", Math.round(value))
                }
            }
        }

        // Notification Backdrop & Surface Opacity Card
        CardBox {
            heading: "Notification Backdrop & Opacity"
            subtitle: "Give notifications their own translucent material and surface opacity independently of the bar."

            Column {
                width: parent.width; spacing: 8
                Text { text: "Notification backdrop material"; font: page.kit.strongFont; color: page.kit.text }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: Model.backdropModes
                        delegate: Raised {
                            required property var modelData
                            objectName: "notif-backdrop-" + modelData.id
                            look: page.kit; height: 30
                            label: modelData.name
                            fill: page.notif.backdrop === modelData.id ? page.kit.yellow : page.kit.paper
                            onClicked: page.setNotif("backdrop", modelData.id)
                        }
                    }
                }
            }

            Row {
                width: parent.width; height: 32; spacing: 12
                Text { width: 210; text: "Notification surface opacity · " + page.notif.opacity + "%"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    objectName: "notif-opacity-slider"
                    width: parent.width - 224; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 50; to: 100; stepSize: 2
                    value: page.notif.opacity
                    onMoved: page.setNotif("opacity", Math.round(value))
                }
            }
        }

        // Sound & Behavior Card
        CardBox {
            heading: "Sound & Interaction"
            subtitle: "Fine-tune alert audio, hover behavior, Do Not Disturb respect, and click actions."

            Column {
                width: parent.width; spacing: 8
                Text { text: "Notification sound"; font: page.kit.strongFont; color: page.kit.text }
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: Model.notificationSounds
                        delegate: Raised {
                            required property var modelData
                            objectName: "notif-sound-" + modelData.id
                            look: page.kit; height: 30
                            label: modelData.name
                            fill: page.notif.sound === modelData.id ? page.kit.yellow : page.kit.paper
                            onClicked: {
                                page.setNotif("sound", modelData.id)
                                if (modelData.id !== "none") Shell.playNotificationSound(modelData.id, true)
                            }
                        }
                    }
                }
            }

            Column {
                width: parent.width; spacing: 8
                Text { text: "When clicking a notification"; font: page.kit.strongFont; color: page.kit.text }
                Row {
                    spacing: 8
                    Repeater {
                        model: [
                            { id: "openApp", label: "Open sending app" },
                            { id: "dismiss", label: "Dismiss notification" },
                            { id: "openCenter", label: "Open Notification Center" }
                        ]
                        delegate: Raised {
                            required property var modelData
                            objectName: "notif-click-" + modelData.id
                            look: page.kit; height: 30
                            label: modelData.label
                            fill: page.notif.clickAction === modelData.id ? page.kit.yellow : page.kit.paper
                            onClicked: page.setNotif("clickAction", modelData.id)
                        }
                    }
                }
            }

            Grid {
                width: parent.width; columns: 2; columnSpacing: 12; rowSpacing: 10
                Repeater {
                    model: [
                        { key: "connectedStack", label: "Connect multiple notifications together" },
                        { key: "connectToFrame", label: "Connect to frame when enabled" },
                        { key: "hideWindowsToasts", label: "Hide original Windows notifications" },
                        { key: "respectDnd", label: "Respect Windows Do Not Disturb" },
                        { key: "pauseOnHover", label: "Pause countdown while hovered" },
                        { key: "showProgress", label: "Show countdown progress bar" }
                    ]
                    delegate: Rectangle {
                        id: nfSw
                        required property var modelData
                        width: Math.floor((parent.width - 12) / 2); height: 44; radius: 9
                        color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                        Text {
                            x: 12; width: parent.width - 72; anchors.verticalCenter: parent.verticalCenter
                            text: nfSw.modelData.label; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight
                        }
                        BrutSwitch {
                            objectName: "notif-opt-" + nfSw.modelData.key
                            look: page.kit; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            checked: !!page.notif[nfSw.modelData.key]
                            onClicked: page.setNotif(nfSw.modelData.key, !checked)
                        }
                    }
                }
            }
        }
    }
}
