pragma ComponentBehavior: Bound

import QtQuick
import "../BrutSkin"
import "Model.js" as Model

// Pre-created click-through scalable grid overlay. Stays alive with opacity 0
// when hidden so showing it mid-drag never cancels a desktop widget's pointer grab.
Window {
    id: overlay

    required property var modelData
    readonly property var safeScreen: modelData ?? Qt.application.screens[0]
    readonly property int step: Shell.gridSize
    readonly property var paletteSet: Skin.current
    readonly property var insets: Model.safeInsets(Shell.state, safeScreen?.name ?? "", Qt.application.screens[0]?.name)
    readonly property int safeMargin: 16
    readonly property bool shown: Shell.gridVisible && !Shell.shuttingDown
        && (Shell.gridPinned || !Shell.gridAutoShow || !Shell.dragScreen || Shell.dragScreen === safeScreen)
    readonly property bool activeSurface: shown || opacity > 0.01
    readonly property int safeX: (safeScreen?.virtualX ?? 0) + Math.max(0, insets.left)
    readonly property int safeY: (safeScreen?.virtualY ?? 0) + Math.max(0, insets.top)
    readonly property int safeW: Math.max(64, (safeScreen?.width ?? 1280) - Math.max(0, insets.left) - Math.max(0, insets.right))
    // Always leave >= 4 px clear of the bottom monitor edge and collapse to 1x1 while idle so
    // Windows Explorer never classifies DesktopGrid as a fullscreen RUDEAPP window (which demotes
    // Shell_TrayWnd and blocks the auto-hidden taskbar on the primary display).
    readonly property int safeH: Math.max(64, (safeScreen?.height ?? 720) - Math.max(0, insets.top) - Math.max(4, insets.bottom))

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
    Behavior on opacity { enabled: Motion.speed > 0; NumberAnimation { duration: Motion.ms(140); easing.type: Easing.OutCubic } }

    onStepChanged: if (shown) canvas.requestPaint()
    onWidthChanged: if (shown) canvas.requestPaint()
    onHeightChanged: if (shown) canvas.requestPaint()
    onPaletteSetChanged: if (shown) canvas.requestPaint()
    onShownChanged: if (shown) {
        // Resizing an always-bottom window can otherwise put the mesh over the tiles.
        lower()
        canvas.requestPaint()
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        visible: overlay.opacity > 0.01
        onPaint: {
            if (overlay.opacity <= 0.01) return
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const rawStep = Math.max(1, overlay.step)
            // Keep exact 1..7px snapping while rendering a clean, fast visual mesh (16px for 1-2px, >=8px otherwise).
            const s = rawStep >= 8 ? rawStep : (rawStep <= 2 ? 16 : rawStep * Math.ceil(8 / rawStep))
            const dark = overlay.paletteSet.dark !== undefined
                ? !!overlay.paletteSet.dark
                : (overlay.paletteSet.id === "night" || overlay.paletteSet.id === "frappe"
                    || overlay.paletteSet.id === "macchiato" || overlay.paletteSet.id === "mocha")
            const minor = Qt.alpha(dark ? overlay.paletteSet.text : overlay.paletteSet.ink, dark ? 0.22 : 0.20)
            const major = Qt.alpha(overlay.paletteSet.slab, dark ? 0.55 : 0.48)
            const dot = Qt.alpha(overlay.paletteSet.accent, 0.72)

            ctx.lineWidth = 1
            for (let x = 0, col = 0; x <= width; x += s, ++col) {
                const pos = Math.round(x) + 0.5
                ctx.strokeStyle = col % 4 === 0 ? major : minor
                ctx.beginPath()
                ctx.moveTo(pos, 0)
                ctx.lineTo(pos, height)
                ctx.stroke()
            }
            for (let y = 0, row = 0; y <= height; y += s, ++row) {
                const pos = Math.round(y) + 0.5
                ctx.strokeStyle = row % 4 === 0 ? major : minor
                ctx.beginPath()
                ctx.moveTo(0, pos)
                ctx.lineTo(width, pos)
                ctx.stroke()
            }
            ctx.fillStyle = dot
            const majorStep = s * 4
            for (let x = majorStep; x < width; x += majorStep) {
                for (let y = majorStep; y < height; y += majorStep) {
                    ctx.fillRect(Math.round(x) - 2, Math.round(y) - 2, 4, 4)
                }
            }
        }
    }

    // Passive mirror of the HUD shown strictly while dragging, at the exact same
    // safe-inset position as DesktopGridHud (already offset by safeX/safeY).
    Item {
        visible: overlay.shown && Shell.draggingDesktop
        width: previewRow.implicitWidth + 24
        height: 40
        x: Math.max(overlay.safeMargin, overlay.width - width - overlay.safeMargin - 4)
        y: overlay.safeMargin

        Rectangle {
            x: 3; y: 3
            width: parent.width; height: parent.height
            radius: 10
            color: overlay.paletteSet.ink
        }
        Rectangle {
            anchors.fill: parent
            radius: 10
            color: overlay.paletteSet.paper
            border.width: 2
            border.color: overlay.paletteSet.ink

            Row {
                id: previewRow
                anchors.centerIn: parent
                spacing: 6

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: previewLabel.implicitWidth + 18
                    height: 26; radius: 6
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
                            anchors.centerIn: parent
                            text: modelData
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
                        anchors.centerIn: parent
                        text: "×"
                        font.family: "Segoe UI"; font.pixelSize: 14; font.weight: Font.Black
                        color: overlay.paletteSet.text
                    }
                }
            }
        }
    }
}
