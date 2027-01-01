pragma ComponentBehavior: Bound
import QtQuick
import "../.."
import "../../../BrutSkin"
import "../../Model.js" as Model

// Interactive floating HUD for the desktop grid. Positioned strictly inside the
// monitor's safe insets so bars, docks, and frames never overlap it.
Window {
    id: hud

    required property var modelData
    readonly property var safeScreen: modelData ?? Qt.application.screens[0]
    readonly property var paletteSet: Skin.current
    readonly property var insets: Model.safeInsets(Shell.state, safeScreen?.name ?? "", Qt.application.screens[0]?.name)
    readonly property int safeMargin: 16
    readonly property int step: Shell.gridSize

    title: "Desktop grid controls"
    screen: safeScreen
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
        | Qt.WindowDoesNotAcceptFocus | Qt.NoDropShadowWindowHint
    color: "transparent"
    width: barRow.implicitWidth + 24 + 4
    height: 40 + 4
    x: (safeScreen?.virtualX ?? 0) + Math.max(insets.left + safeMargin, (safeScreen?.width ?? 1280) - width - insets.right - safeMargin)
    y: (safeScreen?.virtualY ?? 0) + Math.min(Math.max(0, (safeScreen?.height ?? 720) - height - insets.bottom - safeMargin), insets.top + safeMargin)
    visible: Shell.gridHudActive && !!safeScreen && !Shell.shuttingDown
    opacity: Shell.draggingDesktop ? 0.94 : 1
    onVisibleChanged: if (visible) Qt.callLater(raise)
    Connections {
        target: Shell
        function onDraggingDesktopChanged() {
            if (hud.visible) Qt.callLater(hud.raise)
        }
    }

    Component.onDestruction: {
        if (!Shell.shuttingDown) Shell.setGridHudHover(hud.safeScreen?.name ?? "", false)
    }

    Item {
        anchors.fill: parent

        HoverHandler {
            id: hudHover
            onHoveredChanged: if (!Shell.shuttingDown) Shell.setGridHudHover(hud.safeScreen?.name ?? "", hovered)
        }

        // Hard neo-brutalist offset shadow
        Rectangle {
            x: 3
            y: 3
            width: parent.width - 4
            height: parent.height - 4
            radius: 10
            color: hud.paletteSet.ink
        }

        // Main card surface
        Rectangle {
            width: parent.width - 4
            height: parent.height - 4
            radius: 10
            color: hud.paletteSet.paper
            border.width: 2
            border.color: hud.paletteSet.ink

            Row {
                id: barRow
                anchors.centerIn: parent
                spacing: 6

                // Size indicator pill
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: indicatorText.implicitWidth + 18
                    height: 26
                    radius: 6
                    color: hud.paletteSet.yellow
                    border.width: 2
                    border.color: hud.paletteSet.ink

                    Text {
                        id: indicatorText
                        anchors.centerIn: parent
                        text: "GRID  " + hud.step + " × " + hud.step + " px"
                        font.family: "Segoe UI"
                        font.pixelSize: 11
                        font.weight: Font.Black
                        color: hud.paletteSet.onFill
                    }
                }

                // Decrease grid size button
                Rectangle {
                    id: decBtn
                    objectName: "grid-hud-dec"
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26
                    height: 26
                    radius: 6
                    readonly property bool canDec: hud.step > Model.minGridSize
                    color: decArea.pressed ? hud.paletteSet.accent : decArea.containsMouse ? hud.paletteSet.inset : hud.paletteSet.face
                    border.width: 2
                    border.color: hud.paletteSet.ink
                    opacity: canDec ? 1 : 0.45

                    Text {
                        anchors.centerIn: parent
                        text: "−"
                        font.family: "Segoe UI"
                        font.pixelSize: 14
                        font.weight: Font.Black
                        color: hud.paletteSet.text
                    }
                    MouseArea {
                        id: decArea
                        anchors.fill: parent
                        enabled: decBtn.canDec && !Shell.draggingDesktop
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: Shell.stepGrid(-1)
                    }
                }

                // Increase grid size button
                Rectangle {
                    id: incBtn
                    objectName: "grid-hud-inc"
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26
                    height: 26
                    radius: 6
                    readonly property bool canInc: hud.step < Model.maxGridSize
                    color: incArea.pressed ? hud.paletteSet.accent : incArea.containsMouse ? hud.paletteSet.inset : hud.paletteSet.face
                    border.width: 2
                    border.color: hud.paletteSet.ink
                    opacity: canInc ? 1 : 0.45

                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        font.family: "Segoe UI"
                        font.pixelSize: 14
                        font.weight: Font.Black
                        color: hud.paletteSet.text
                    }
                    MouseArea {
                        id: incArea
                        anchors.fill: parent
                        enabled: incBtn.canInc && !Shell.draggingDesktop
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: Shell.stepGrid(1)
                    }
                }

                // Snap toggle pill
                Rectangle {
                    id: snapBtn
                    objectName: "grid-hud-snap"
                    anchors.verticalCenter: parent.verticalCenter
                    width: snapText.implicitWidth + 14
                    height: 26
                    radius: 6
                    color: Shell.gridEnabled ? hud.paletteSet.green : (snapArea.containsMouse ? hud.paletteSet.inset : hud.paletteSet.face)
                    border.width: 2
                    border.color: hud.paletteSet.ink

                    Text {
                        id: snapText
                        anchors.centerIn: parent
                        text: Shell.gridEnabled ? "Snap: On" : "Snap: Off"
                        font.family: "Segoe UI"
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: Shell.gridEnabled ? hud.paletteSet.onFill : hud.paletteSet.text
                    }
                    MouseArea {
                        id: snapArea
                        anchors.fill: parent
                        enabled: !Shell.draggingDesktop
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Shell.toggleGridSnap()
                    }
                }

                // Dismiss button
                Rectangle {
                    id: closeBtn
                    objectName: "grid-hud-close"
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26
                    height: 26
                    radius: 6
                    color: closeArea.containsMouse ? hud.paletteSet.coral : hud.paletteSet.face
                    border.width: 2
                    border.color: hud.paletteSet.ink

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        font.family: "Segoe UI"
                        font.pixelSize: 14
                        font.weight: Font.Black
                        color: closeArea.containsMouse ? hud.paletteSet.onFill : hud.paletteSet.text
                    }
                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        enabled: !Shell.draggingDesktop
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Shell.dismissGrid()
                    }
                }
            }
        }
    }
}
