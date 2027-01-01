pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"

// Neo-brutalist Windows Power Plan & Power Mode switcher widget using native Yasb PowerPlans & PowerModes.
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
        property bool showLabel: true
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.onFill
    }

    readonly property string activeName: {
        const plans = PowerPlans.plans ?? []
        const found = plans.find(p => p.id === PowerPlans.activeId)
        return found?.name ?? "Power"
    }
    readonly property string shortLabel: {
        const n = activeName.toLowerCase()
        if (n.includes("ultimate")) return "Ultimate"
        if (n.includes("high") || n.includes("perf")) return "High Perf"
        if (n.includes("saver") || n.includes("eco") || n.includes("low")) return "Saver"
        if (n.includes("balanced")) return "Balanced"
        return activeName.length > 10 ? activeName.slice(0, 9) + "…" : activeName
    }
    readonly property string planGlyph: {
        const n = activeName.toLowerCase()
        if (n.includes("high") || n.includes("ultimate") || n.includes("perf")) return "\ue945"
        if (n.includes("saver") || n.includes("eco")) return "\uebc0"
        return "\uec4a"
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
        if (!PowerPlans.loading) PowerPlans.refresh()
        if (PowerModes.supported && !PowerModes.loading) PowerModes.refresh()
        placePopup()
        popup.open()
        Qt.callLater(() => { if (popup.visible) root.placePopup() })
    }

    Component.onDestruction: popup.hide()

    implicitWidth: barContent.implicitWidth
    implicitHeight: barContent.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Power plan · " + activeName
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    GridLayout {
        id: barContent
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : 2
        rowSpacing: 2
        columnSpacing: 6

        Text {
            Layout.alignment: Qt.AlignCenter
            text: root.planGlyph
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }

        Text {
            visible: root.settings.showLabel && !root.bar.vertical
            Layout.alignment: Qt.AlignCenter
            text: root.shortLabel
            font: root.theme.bar.font
            color: root.settings.textColor
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.togglePopup()
    }

    MotionPopup {
        id: popup
        objectName: "powerplan-popup"
        title: "Power plan"
        anchor: root
        theme: root.theme
        backdropItem: card.backdropTarget
        width: 336 + (Skin.popupConnected ? 0 : root.look.shadow)
        height: card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow)
        onHeightChanged: if (visible) root.placePopup()
        onVisibleChanged: if (visible) Qt.callLater(() => { if (popup.visible) root.placePopup() })

        Card {
            id: card
            width: 336
            height: implicitHeight
            look: root.look
            attachEdge: root.bar.edge
            spacing: 12

            Item {
                width: parent.width; height: 30
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Power plan"; font: root.look.titleFont; color: root.look.text }
                Raised {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    look: root.look; height: 28; glyph: "\ue72c"; label: "Refresh"
                    fill: root.look.face
                    onClicked: { PowerPlans.refresh(); if (PowerModes.supported) PowerModes.refresh() }
                }
            }

            Column {
                width: parent.width; spacing: 8
                Repeater {
                    model: PowerPlans.plans ?? []
                    delegate: Raised {
                        required property var modelData
                        readonly property bool active: modelData.id === PowerPlans.activeId
                        objectName: "powerplan-item-" + modelData.id
                        look: root.look
                        width: parent.width; height: 38
                        glyph: active ? "\ue73e" : "\ue945"
                        label: modelData.name ?? "Power plan"
                        fill: active ? root.look.yellow : root.look.face
                        onClicked: PowerPlans.selectPlan(modelData.id)
                    }
                }
                Text {
                    visible: (PowerPlans.plans ?? []).length === 0
                    width: parent.width
                    text: PowerPlans.error || "Loading Windows power plans…"
                    font: root.look.smallFont; color: root.look.secondary
                }
            }

            // Optional Windows 11 Power Mode section (AC plugged-in mode)
            Column {
                visible: PowerModes.supported && (PowerModes.modes ?? []).length > 0
                width: parent.width; spacing: 8

                Rectangle { width: parent.width; height: 2; color: root.look.ink }
                Text { text: "Windows 11 power mode"; font: root.look.strongFont; color: root.look.text }

                Flow {
                    width: parent.width; spacing: 6
                    Repeater {
                        model: PowerModes.modes ?? []
                        delegate: Raised {
                            required property var modelData
                            readonly property bool active: modelData.id === PowerModes.acModeId
                            look: root.look; height: 30
                            label: modelData.name ?? ""
                            fill: active ? root.look.green : root.look.paper
                            onClicked: PowerModes.setMode("ac", modelData.id)
                        }
                    }
                }
            }
        }
    }
}
