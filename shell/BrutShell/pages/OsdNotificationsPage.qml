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
    readonly property string placement: Model.osdPosition(osd, placementKind)
    function setPlacement(position) {
        if (!placementKind) return setOsd("position", position)
        const overrides = Object.assign({}, osd.positions)
        if (position) overrides[placementKind] = position
        else delete overrides[placementKind]
        setOsd("positions", overrides)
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

        // Visual Position & Style Card
        CardBox {
            heading: "Placement & Style"
            subtitle: "Click any spot on the monitor to position the OSD, pick a visual layout, and choose which display shows it."

            Flow {
                width: parent.width
                spacing: 8
                BrutCombo {
                    objectName: "osd-placement-kind"
                    look: page.kit
                    width: 204
                    Accessible.name: "Position for OSD event"
                    model: [""].concat(Model.osdKinds)
                    currentIndex: model.indexOf(page.placementKind)
                    labelFormatter: k => ({"": "Default position", volume: "Volume", brightness: "Brightness", media: "Media", dnd: "Do not disturb", locks: "Lock keys"})[k] + (page.osd.positions[k] ? " •" : "")
                    onActivated: i => page.placementKind = model[i]
                }
                Raised {
                    objectName: "osd-reset-placement"
                    look: page.kit
                    visible: page.placementKind !== ""
                    enabled: !!page.osd.positions[page.placementKind]
                    label: enabled ? "Use default" : "Using default"
                    onClicked: page.setPlacement("")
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

                    Text {
                        anchors.centerIn: parent
                        text: Model.osdPositions.find(p => p.id === page.placement)?.name ?? page.placement
                        font: page.kit.strongFont; color: page.kit.secondary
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
                Text { text: "OSD layout style"; font: page.kit.strongFont; color: page.kit.text }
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
                            readonly property bool active: page.osd.style === modelData.id
                            objectName: "osd-style-" + modelData.id
                            width: Math.floor((parent.width - 20) / 3); height: 64; padding: 0
                            onClicked: page.setOsd("style", modelData.id)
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
                Text { text: "Show on monitor"; font: page.kit.strongFont; color: page.kit.text }
                Flow {
                    width: parent.width; spacing: 6
                    Repeater {
                        model: page.monitorChoices
                        delegate: Raised {
                            required property var modelData
                            objectName: "osd-screen-" + modelData.id
                            look: page.kit; height: 28
                            label: modelData.label
                            fill: page.osd.screen === modelData.id ? page.kit.yellow : page.kit.paper
                            onClicked: page.setOsd("screen", modelData.id)
                        }
                    }
                }
            }

            // Duration & Offset sliders
            Row {
                width: parent.width; height: 32; spacing: 12
                Text { width: 186; text: "Display duration · " + (page.osd.duration / 1000).toFixed(1) + " s"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    width: parent.width - 200; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 600; to: 6000; stepSize: 200
                    value: page.osd.duration
                    onMoved: page.setOsd("duration", Math.round(value))
                }
            }
            Row {
                width: parent.width; height: 32; spacing: 12
                Text { width: 186; text: "Edge margin offset · " + page.osd.offset + " px"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    width: parent.width - 200; anchors.verticalCenter: parent.verticalCenter
                    look: page.kit; from: 8; to: 180; stepSize: 4
                    value: page.osd.offset
                    onMoved: page.setOsd("offset", Math.round(value))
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

        // Visual Elements, Audio Feedback & Native Suppression
        CardBox {
            heading: "Visual Elements & Audio Feedback"
            subtitle: "Customize progress bars, percentages, soft tactile audio feedback, and native Windows OSD suppression."

            Grid {
                width: parent.width; columns: 2; columnSpacing: 12; rowSpacing: 10
                Repeater {
                    model: [
                        { key: "showPercent", label: "Show numeric percentage" },
                        { key: "showBar", label: "Show progress meter bar" },
                        { key: "sound", label: "Play subtle audio feedback" },
                        { key: "hideWindowsOsd", label: "Hide original Windows OSD" }
                    ]
                    delegate: Rectangle {
                        id: osdElSw
                        required property var modelData
                        width: Math.floor((parent.width - 12) / 2); height: 44; radius: 9
                        color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                        Text {
                            x: 12; width: parent.width - 72; anchors.verticalCenter: parent.verticalCenter
                            text: osdElSw.modelData.label; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight
                        }
                        BrutSwitch {
                            objectName: "osd-opt-" + osdElSw.modelData.key
                            look: page.kit; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            checked: !!page.osd[osdElSw.modelData.key]
                            onClicked: page.setOsd(osdElSw.modelData.key, !checked)
                        }
                    }
                }
            }

            Column {
                visible: !!page.osd.sound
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
                            fill: page.osd.soundStyle === modelData.id ? page.kit.yellow : page.kit.paper
                            onClicked: {
                                page.setOsd("soundStyle", modelData.id)
                                Shell.playUiSound(modelData.id === "marimba" ? "toggle_on" : modelData.id, false)
                            }
                        }
                    }
                }

                Column {
                    width: parent.width; spacing: 6
                    Text { text: "Play audio feedback for:"; font: page.kit.strongFont; color: page.kit.text }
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
