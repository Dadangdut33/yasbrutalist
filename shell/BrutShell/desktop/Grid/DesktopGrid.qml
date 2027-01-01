pragma ComponentBehavior: Bound
import QtQuick
import "../.."
import "../../../BrutSkin"
import "../../Model.js" as Model

// Pre-created click-through scalable grid overlay rendered with pure GPU scene-graph
// rectangles so it appears instantaneously on frame 0 of a desktop widget drag without
// Canvas repaint lag or missed paint triggers.
Window {
    id: overlay

    required property var modelData
    readonly property var safeScreen: modelData ?? Qt.application.screens[0]
    readonly property int step: Shell.gridSize
    readonly property var paletteSet: Skin.current
    readonly property var insets: Model.safeInsets(Shell.state, safeScreen?.name ?? "", Qt.application.screens[0]?.name)
    readonly property bool shown: Shell.gridVisible && !Shell.shuttingDown
        && (Shell.gridPinned || !Shell.gridAutoShow || !Shell.dragScreen || Shell.dragScreen === safeScreen)
    readonly property bool activeSurface: shown || opacity > 0.01
    readonly property int safeX: (safeScreen?.virtualX ?? 0) + Math.max(0, insets.left)
    readonly property int safeY: (safeScreen?.virtualY ?? 0) + Math.max(0, insets.top)
    readonly property int safeW: Math.max(64, (safeScreen?.width ?? 1280) - Math.max(0, insets.left) - Math.max(0, insets.right))
    // Leave >= 4 px clear of the bottom monitor edge and collapse to 1x1 while idle so
    // Windows Explorer never classifies DesktopGrid as a fullscreen window.
    readonly property int safeH: Math.max(64, (safeScreen?.height ?? 720) - Math.max(0, insets.top) - Math.max(4, insets.bottom))
    readonly property int meshStep: {
        const raw = Math.max(1, step)
        return raw >= 8 ? raw : (raw <= 2 ? 16 : raw * Math.ceil(8 / raw))
    }
    readonly property bool darkTheme: paletteSet.dark !== undefined
        ? !!paletteSet.dark
        : (paletteSet.id === "night" || paletteSet.id === "frappe"
            || paletteSet.id === "macchiato" || paletteSet.id === "mocha")
    readonly property color minorColor: Qt.alpha(darkTheme ? paletteSet.text : paletteSet.ink, darkTheme ? 0.24 : 0.20)
    readonly property color majorColor: Qt.alpha(paletteSet.slab, darkTheme ? 0.58 : 0.50)

    title: "Desktop grid"
    screen: safeScreen
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnBottomHint
        | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus | Qt.NoDropShadowWindowHint
    color: "transparent"
    x: activeSurface ? safeX : (safeScreen?.virtualX ?? 0)
    y: activeSurface ? safeY : (safeScreen?.virtualY ?? 0)
    width: activeSurface ? safeW : 1
    height: activeSurface ? safeH : 1
    visible: !!safeScreen && !Shell.shuttingDown
    opacity: shown ? 1 : 0
    Behavior on opacity { enabled: Motion.speed > 0; NumberAnimation { duration: Motion.ms(110); easing.type: Easing.OutCubic } }

    onShownChanged: if (shown) lower()

    Item {
        anchors.fill: parent
        visible: overlay.activeSurface && overlay.width >= 32 && overlay.height >= 32

        Repeater {
            model: overlay.activeSurface ? Math.min(360, Math.floor(overlay.safeW / overlay.meshStep) + 1) : 0
            delegate: Rectangle {
                required property int index
                x: index * overlay.meshStep
                y: 0
                width: 1
                height: overlay.height
                color: index % 4 === 0 ? overlay.majorColor : overlay.minorColor
            }
        }

        Repeater {
            model: overlay.activeSurface ? Math.min(240, Math.floor(overlay.safeH / overlay.meshStep) + 1) : 0
            delegate: Rectangle {
                required property int index
                x: 0
                y: index * overlay.meshStep
                width: overlay.width
                height: 1
                color: index % 4 === 0 ? overlay.majorColor : overlay.minorColor
            }
        }
    }

    // Pre-created topmost click-through mirror of the Grid HUD shown ONLY while actively
    // dragging a desktop widget, so controls always appear ABOVE desktop widgets without
    // showing a new window mid-drag (which on Windows cancels pointer grab).
    Window {
        id: dragHud
        readonly property bool activeDragHud: overlay.shown && Shell.draggingDesktop && !Shell.shuttingDown
        readonly property int safeMargin: 16
        readonly property int hudW: previewRow.implicitWidth + 24 + 4
        readonly property int hudH: 40 + 4
        title: "Desktop grid indicator"
        screen: overlay.safeScreen
        transientParent: null
        flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
            | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus | Qt.NoDropShadowWindowHint
        color: "transparent"
        x: activeDragHud
            ? (overlay.safeScreen?.virtualX ?? 0) + Math.max(overlay.insets.left + safeMargin, (overlay.safeScreen?.width ?? 1280) - hudW - overlay.insets.right - safeMargin)
            : (overlay.safeScreen?.virtualX ?? 0)
        y: activeDragHud
            ? (overlay.safeScreen?.virtualY ?? 0) + Math.min(Math.max(0, (overlay.safeScreen?.height ?? 720) - hudH - overlay.insets.bottom - safeMargin), overlay.insets.top + safeMargin)
            : (overlay.safeScreen?.virtualY ?? 0)
        width: activeDragHud ? hudW : 1
        height: activeDragHud ? hudH : 1
        visible: !!overlay.safeScreen && !Shell.shuttingDown
        opacity: activeDragHud ? 1 : 0
        onActiveDragHudChanged: if (activeDragHud) Qt.callLater(raise)

        Item {
            anchors.fill: parent
            visible: dragHud.activeDragHud
            Rectangle {
                x: 3; y: 3
                width: parent.width - 4; height: parent.height - 4
                radius: 10; color: overlay.paletteSet.ink
            }
            Rectangle {
                width: parent.width - 4; height: parent.height - 4
                radius: 10; color: overlay.paletteSet.paper
                border.width: 2; border.color: overlay.paletteSet.ink
                Row {
                    id: previewRow
                    anchors.centerIn: parent
                    spacing: 6
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: previewLabel.implicitWidth + 18; height: 26; radius: 6
                        color: overlay.paletteSet.yellow
                        border.width: 2; border.color: overlay.paletteSet.ink
                        Text {
                            id: previewLabel
                            anchors.centerIn: parent
                            text: "GRID  " + overlay.step + " × " + overlay.step + " px"
                            font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                            color: overlay.paletteSet.onFill
                        }
                    }
                    Repeater {
                        model: ["−", "+"]
                        delegate: Rectangle {
                            required property string modelData
                            width: 26; height: 26; radius: 6
                            color: overlay.paletteSet.face
                            border.width: 2; border.color: overlay.paletteSet.ink
                            Text {
                                anchors.centerIn: parent; text: modelData
                                font.family: "Segoe UI"; font.pixelSize: 14; font.weight: Font.Black
                                color: overlay.paletteSet.text
                            }
                        }
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: snapMirror.implicitWidth + 14; height: 26; radius: 6
                        color: Shell.gridEnabled ? overlay.paletteSet.green : overlay.paletteSet.face
                        border.width: 2; border.color: overlay.paletteSet.ink
                        Text {
                            id: snapMirror
                            anchors.centerIn: parent
                            text: Shell.gridEnabled ? "Snap: On" : "Snap: Off"
                            font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
                            color: Shell.gridEnabled ? overlay.paletteSet.onFill : overlay.paletteSet.text
                        }
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26; height: 26; radius: 6
                        color: overlay.paletteSet.face
                        border.width: 2; border.color: overlay.paletteSet.ink
                        Text {
                            anchors.centerIn: parent; text: "×"
                            font.family: "Segoe UI"; font.pixelSize: 14; font.weight: Font.Black
                            color: overlay.paletteSet.text
                        }
                    }
                }
            }
        }
    }
}
