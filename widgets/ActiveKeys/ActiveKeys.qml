pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Yasb.Bar
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"

Item {
    id: chip
    required property BarBase bar
    readonly property string heading: "Lock keys"
    readonly property QtObject settings: QtObject {
        property bool hideWhenIdle: true
        property bool showCaps: true
        property bool showNum: true
        property bool showScroll: true
        property bool showInsert: false
    }
    readonly property Look kit: Look {
        theme: chip.bar.theme
        titleFont.family: "Segoe UI"; titleFont.weight: Font.Bold
        strongFont.family: "Segoe UI"; strongFont.pixelSize: 14
        smallFont.family: "Segoe UI"; smallFont.pixelSize: 12
    }
    readonly property alias popupOpen: popup.visible

    // Static metadata list so bar & popup delegates stay mounted (preserving hover, focus & switch animations)
    readonly property var keyDefs: [
        { id: "capslock",   name: "Caps Lock",   glyph: "\u21ea", iconFont: false },
        { id: "numlock",    name: "Num Lock",    glyph: "\ue8ef", iconFont: true },
        { id: "scrolllock", name: "Scroll Lock", glyph: "\ue8cb", iconFont: true },
        { id: "insertKey",  name: "Insert",      glyph: "\ue70f", iconFont: true }
    ]
    function isKeyEnabled(id) {
        if (id === "capslock") return settings.showCaps
        if (id === "numlock") return settings.showNum
        if (id === "scrolllock") return settings.showScroll
        if (id === "insertKey") return settings.showInsert
        return false
    }
    readonly property var keys: keyDefs.map(d => Object.assign({}, d, {
        on: !!Shell.lockState[d.id],
        enabled: isKeyEnabled(d.id)
    }))
    readonly property var activeKeys: keys.filter(k => k.enabled && k.on)
    readonly property var barKeys: settings.hideWhenIdle ? activeKeys : keys.filter(k => k.enabled)
    readonly property bool shown: barKeys.length > 0 || !settings.hideWhenIdle

    Component.onCompleted: ++Shell.lockWidgets
    Component.onDestruction: {
        --Shell.lockWidgets
        popup.hide()
    }

    function togglePopup() {
        if (popup.visible) { popup.close(); return }
        Shell.placePopup(popup, chip, bar, "center")
        popup.open()
    }
    function closePopup() { popup.close() }

    visible: shown || popupOpen
    implicitWidth: shown || popupOpen ? Math.max(24, barFlow.implicitWidth + (bar.vertical ? 2 : 4)) : 0
    implicitHeight: shown || popupOpen ? Math.max(24, barFlow.implicitHeight + (bar.vertical ? 4 : 2)) : 0
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Lock keys"
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    // Right-click anywhere on the widget opens the interactive Lock Keys popup
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: chip.togglePopup()
    }

    Grid {
        id: barFlow
        anchors.centerIn: parent
        columns: chip.bar.vertical ? 1 : Math.max(1, chip.barKeys.length + (chip.barKeys.length === 0 ? 1 : 0))
        spacing: 5
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        // Fallback keyboard icon when all enabled keys are off and hideWhenIdle is false
        Rectangle {
            visible: chip.barKeys.length === 0
            width: chip.bar.vertical ? 26 : 28
            height: 24
            radius: 6
            color: idleArea.containsMouse ? chip.kit.highlight : chip.kit.face
            border.width: 2
            border.color: chip.kit.ink
            Text {
                anchors.centerIn: parent
                text: "\ue765"
                font: chip.kit.iconFont
                color: Skin.readable(parent.color, chip.kit.text)
            }
            MouseArea {
                id: idleArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: chip.togglePopup()
            }
        }

        Repeater {
            model: chip.barKeys
            delegate: Rectangle {
                id: pill
                required property var modelData
                objectName: "lock-bar-" + modelData.id
                width: chip.bar.vertical ? 26 : 26
                height: 24
                radius: 6
                color: pillArea.containsMouse
                    ? chip.kit.highlight
                    : modelData.on ? chip.kit.yellow : chip.kit.inset
                border.width: 2
                border.color: chip.kit.ink
                opacity: modelData.on || pillArea.containsMouse ? 1 : 0.72
                ToolTip.visible: pillArea.containsMouse
                ToolTip.delay: 350
                ToolTip.text: modelData.name + ": " + (modelData.on ? "ON" : "OFF") + " (Click to toggle · Right-click for menu)"

                Text {
                    anchors.centerIn: parent
                    text: pill.modelData.glyph
                    font.family: pill.modelData.iconFont ? chip.kit.iconFont.family : "Segoe UI Symbol"
                    font.pixelSize: pill.modelData.iconFont ? 13 : 14
                    font.weight: Font.Black
                    color: Skin.readable(pill.color, pill.modelData.on ? chip.kit.onFill : chip.kit.text)
                }
                MouseArea {
                    id: pillArea
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) chip.togglePopup()
                        else Shell.toggleLockKey(pill.modelData.id)
                    }
                }
            }
        }
    }

    MotionPopup {
        id: popup
        objectName: "activekeys-popup"
        title: chip.heading
        anchor: chip
        theme: chip.bar.theme
        backdropItem: panel.backdropTarget
        width: 316 + (Skin.popupConnected ? 0 : chip.kit.shadow)
        height: panel.implicitHeight + (Skin.popupConnected ? 0 : chip.kit.shadow)
        onHeightChanged: if (visible) Shell.placePopup(popup, chip, chip.bar, "center")

        Card {
            id: panel
            width: 316
            look: chip.kit
            spacing: 10
            attachEdge: chip.bar.edge

            Column {
                width: parent.width; spacing: 2
                Text { text: "Lock keys"; color: chip.kit.text; font: chip.kit.titleFont }
                Text { text: "Click any key to toggle it immediately"; color: chip.kit.secondary; font: chip.kit.smallFont }
            }

            Column {
                width: parent.width
                spacing: 8
                Repeater {
                    model: chip.keyDefs
                    delegate: Rectangle {
                        id: kRow
                        required property var modelData
                        readonly property bool isOn: !!Shell.lockState[modelData.id]
                        width: parent.width
                        height: 44
                        radius: 9
                        color: rowArea.containsMouse ? chip.kit.highlight : chip.kit.inset
                        border.width: 2
                        border.color: chip.kit.ink

                        MouseArea {
                            id: rowArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Shell.toggleLockKey(kRow.modelData.id)
                        }

                        Row {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            spacing: 10

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 28; height: 28; radius: 7
                                color: kRow.isOn ? chip.kit.yellow : chip.kit.face
                                border.width: 1.5; border.color: chip.kit.ink
                                Text {
                                    anchors.centerIn: parent
                                    text: kRow.modelData.glyph
                                    font.family: kRow.modelData.iconFont ? chip.kit.iconFont.family : "Segoe UI Symbol"
                                    font.pixelSize: kRow.modelData.iconFont ? 14 : 15
                                    font.weight: Font.Black
                                    color: Skin.readable(parent.color, kRow.isOn ? chip.kit.onFill : chip.kit.text)
                                }
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 102
                                spacing: 1
                                Text {
                                    text: kRow.modelData.name
                                    font: chip.kit.strongFont
                                    color: chip.kit.text
                                }
                                Text {
                                    text: kRow.isOn ? "Active" : "Off"
                                    font: chip.kit.smallFont
                                    color: chip.kit.secondary
                                }
                            }

                            BrutSwitch {
                                objectName: "lock-toggle-" + kRow.modelData.id
                                anchors.verticalCenter: parent.verticalCenter
                                look: chip.kit
                                checked: kRow.isOn
                                activeFocusOnTab: true
                                Accessible.name: "Toggle " + kRow.modelData.name
                                Keys.onSpacePressed: clicked()
                                onClicked: Shell.toggleLockKey(kRow.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
