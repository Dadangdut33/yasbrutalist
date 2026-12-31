pragma ComponentBehavior: Bound
import QtQuick
import "../BrutSkin"
import "../Pomodoro"
import "Model.js" as Model

Window {
    id: tile
    required property var modelData
    readonly property var safeScreen: modelData?.display ?? Qt.application.screens[0]
    property var spec: ({ size: 100, kind: 'Clock', x: 0, y: 0 })
    onModelDataChanged: {
        if (modelData && JSON.stringify(spec) !== JSON.stringify(modelData.tile))
            spec = Model.copy(modelData.tile)
    }
    readonly property real factor: spec.size / 100
    readonly property bool locked: !!spec.clickThrough
    property string problem: ""
    title: "Desktop widget · " + spec.kind
    screen: safeScreen
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnBottomHint
        | Qt.WindowDoesNotAcceptFocus | Qt.NoDropShadowWindowHint
        | (locked || (face.silent && face.opacity === 0) ? Qt.WindowTransparentForInput : 0)
    color: "transparent"
    width: Math.round(Model.tileBaseWidth(spec.kind, spec) * factor)
    height: Math.round(Model.tileBaseHeight(spec.kind, spec) * factor)
    x: (safeScreen?.virtualX ?? 0) + Math.max(0, Math.min(spec.x, (safeScreen?.width ?? 1280) - width))
    y: (safeScreen?.virtualY ?? 0) + Math.max(0, Math.min(spec.y, (safeScreen?.height ?? 720) - height))
    visible: !!safeScreen && !Shell.shuttingDown

    function edit() {
        if (!locked) Shell.editWidget(modelData.index, modelData.display)
    }
    TileFace {
        id: face
        objectName: "desktop-tile-face"
        anchors.fill: parent
        spec: tile.spec
        opacity: pointer.pressed && pointer.moved ? 0.86 : face.silent ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Motion.ms(face.isVisualizer ? 350 : 90); easing.type: Easing.OutCubic } }
    }
    // Passive PointHandler captures Qt's true OS global cursor coordinate (GetMessagePos / ClientToScreen
    // against the actual Win32 HWND position), eliminating the classic MouseArea.mapToGlobal move-feedback jump!
    PointHandler {
        id: globalPointer
        enabled: !tile.locked
        acceptedButtons: Qt.LeftButton
        target: null
    }

    MouseArea {
        id: pointer
        anchors.fill: parent
        enabled: !tile.locked
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        preventStealing: true
        property point start
        property var original
        property bool resizeMode
        property bool moved
        readonly property bool inCorner: mouseX > width - 32 && mouseY > height - 32
        cursorShape: (pressed ? resizeMode : inCorner) ? Qt.SizeFDiagCursor
            : pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

        function pointerGlobal(mx, my) {
            if (globalPointer.active) {
                const gp = globalPointer.point.globalPosition
                if (isFinite(gp.x) && isFinite(gp.y)) return gp
            }
            return mapToGlobal(mx, my)
        }

        onPressed: mouse => {
            // Let playback buttons and the lyrics scroll area receive their own presses.
            if (tile.spec.kind === "Music" && mouse.button === Qt.LeftButton && !inCorner
                && ((mouse.x / tile.factor > 184 && mouse.y / tile.factor > 84 && mouse.y / tile.factor < 134)
                    || (tile.spec.showLyrics && mouse.y / tile.factor > 144))) {
                mouse.accepted = false
                return
            }
            tile.problem = ""
            if (Shell.desktopEditor && !Shell.desktopEditor.pinned && Shell.desktopEditor.widgetIndex !== tile.modelData.index)
                Shell.desktopEditor.close()
            start = pointerGlobal(mouse.x, mouse.y)
            original = Object.assign({}, tile.spec, { x: tile.x - tile.screen.virtualX, y: tile.y - tile.screen.virtualY })
            resizeMode = inCorner
            moved = false
        }
        onPositionChanged: mouse => {
            if (!(pressedButtons & Qt.LeftButton) || !original) return
            const pos = pointerGlobal(mouse.x, mouse.y)
            const dx = Math.round(pos.x - start.x)
            const dy = Math.round(pos.y - start.y)
            if (!moved && Math.abs(dx) + Math.abs(dy) < 4) return
            if (!moved) {
                moved = true
                if (!resizeMode) Shell.startDesktopDrag(tile.safeScreen)
            }
            const next = Model.copy(original)
            const bw = Model.tileBaseWidth(next.kind, next) / 100
            const bh = Model.tileBaseHeight(next.kind, next) / 100
            const scaleDelta = Math.abs(dx) >= Math.abs(dy) ? dx / bw : dy / bh
            const grid = !resizeMode && Shell.gridEnabled ? { enabled: true, size: Shell.gridSize } : null
            Model.editTile(next, next.x + (resizeMode ? 0 : dx), next.y + (resizeMode ? 0 : dy),
                next.size + (resizeMode ? scaleDelta : 0), tile.screen.width, tile.screen.height, grid)
            if (next.x !== tile.spec.x || next.y !== tile.spec.y || next.size !== tile.spec.size)
                tile.spec = next
        }
        onCanceled: {
            if (moved && !resizeMode) Shell.endDesktopDrag()
            tile.spec = Model.copy(tile.modelData.tile)
            moved = false
        }
        onReleased: mouse => {
            const wasMove = moved && !resizeMode
            if (wasMove) Shell.endDesktopDrag()
            if (mouse.button === Qt.RightButton) { tile.edit(); return }
            if (!moved) {
                // Single click on bottom control strip of a desktop Pomodoro card toggles Start/Pause or Reset.
                if (tile.spec.kind === "Pomodoro" && mouse.button === Qt.LeftButton && mouse.y > height - Math.round(48 * tile.factor)) {
                    if (mouse.x < width * 0.56) PomodoroStore.toggle()
                    else PomodoroStore.reset()
                } else if (["Gallery","Collage"].includes(tile.spec.kind) && mouse.button === Qt.LeftButton && face.mediaImages.length > 1) {
                    face.advancePhoto(mouse.x < width * 0.35 ? -1 : 1)
                }
                return
            }
            moved = false
            const error = Shell.saveWidget(tile.modelData.index, tile.spec, tile.modelData.baseline)
            if (error) {
                tile.spec = Model.copy(tile.modelData.tile)
                tile.problem = error
            }
        }
        Component.onDestruction: {
            if (moved && !resizeMode && !Shell.shuttingDown) Shell.endDesktopDrag()
        }
        onDoubleClicked: mouse => { if (mouse.button === Qt.LeftButton) tile.edit() }
    }
    Rectangle {
        visible: pointer.pressed && pointer.moved && !pointer.resizeMode
        x: 10
        y: 10
        width: coordLabel.implicitWidth + 14
        height: 22
        radius: 6
        color: Skin.current.yellow
        border.width: 2
        border.color: Skin.current.ink
        Text {
            id: coordLabel
            anchors.centerIn: parent
            text: tile.spec.x + ", " + tile.spec.y + (Shell.gridEnabled ? "  ·  SNAP " + Shell.gridSize + "px" : "")
            font.family: "Segoe UI"
            font.pixelSize: 11
            font.weight: Font.Bold
            color: Skin.current.onFill
        }
    }
    Rectangle {
        x: parent.width - 35; y: parent.height - 35
        width: 26; height: 26; radius: 6
        color: Skin.current.face; border.width: 2; border.color: Skin.current.ink
        opacity: !tile.locked && (pointer.containsMouse || pointer.pressed) ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.ms(110) } }
        Text { anchors.centerIn: parent; text: "↘"; color: Skin.current.text; font.bold: true }
    }
    Rectangle {
        visible: !!tile.problem
        anchors.fill: parent
        color: Skin.current.coral
        Text { anchors.fill: parent; anchors.margins: 12; wrapMode: Text.Wrap; text: tile.problem; color: Skin.current.onFill }
    }
}
