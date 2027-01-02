pragma ComponentBehavior: Bound
import QtQuick
import "../.."
import "../../../BrutSkin"
import "../../../../widgets/Pomodoro"
import "../../Model.js" as Model

Window {
    id: tile
    required property var modelData
    readonly property var safeScreen: modelData?.display ?? Qt.application.screens[0]
    property var spec: ({ size: 100, kind: 'Clock', x: 0, y: 0 })
    onModelDataChanged: {
        if (modelData && JSON.stringify(spec) !== JSON.stringify(modelData.tile))
            spec = Model.copy(modelData.tile)
    }
    readonly property bool isNote: spec.kind === "Note"
    property var noteDraft: null
    function beginNote() {
        if (noteDraft) return
        problem = ""
        noteDraft = { index: modelData.index, baseline: modelData.baseline, spec: Model.copy(spec) }
        const input = noteEditor.item.input
        input.Window.window.requestActivate()
        input.text = spec.text ?? ""
        input.forceActiveFocus()
        if (input.text === "Remember") input.selectAll()
        else input.cursorPosition = input.length
    }
    function finishNote(cancel) {
        const draft = noteDraft
        if (!draft) return
        const value = noteEditor.item.input.text
        problem = ""
        if (cancel || value === draft.spec.text) {
            noteDraft = null
            return
        }
        const error = Shell.saveWidget(draft.index, Object.assign({}, draft.spec, { text: value }), draft.baseline)
        if (error) problem = error
        else noteDraft = null
    }
    onActiveChanged: if (!active && !locked && noteEditor.item) finishNote(false)
    onLockedChanged: noteDraft = null
    onIsNoteChanged: if (!isNote) noteDraft = null
    onAllowControlsChanged: if (locked && !allowControls) noteDraft = null
    readonly property bool isDashboard: spec.kind === "Dashboard"
    readonly property real factor: isDashboard
        ? Math.min(spec.size / 100, safeScreen.width / Model.tileBaseWidth(spec.kind), safeScreen.height / Model.tileBaseHeight(spec.kind))
        : spec.size / 100
    readonly property bool locked: !!spec.clickThrough
    readonly property bool hasPhotos: (face.isGallery || face.isCollage) && face.mediaImages.length > 1
    readonly property bool photoRandom: !!spec.random
    readonly property bool allowControls: locked && !!spec.interactiveControls
        && (isNote || spec.kind === "Music" || spec.kind === "Pomodoro" || hasPhotos)
    property string problem: ""
    title: "Desktop widget · " + Model.desktopLabel(spec.kind)
    screen: safeScreen
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnBottomHint
        | ((isDashboard || isNote) && !locked ? 0 : Qt.WindowDoesNotAcceptFocus) | Qt.NoDropShadowWindowHint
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
        spec: tile.isDashboard ? Object.assign({}, tile.spec, {size: tile.factor * 100}) : tile.spec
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
        anchors.fill: parent
        enabled: tile.isDashboard && !tile.locked
        acceptedButtons: Qt.RightButton
        onClicked: tile.edit()
    }
    MouseArea {
        id: pointer
        containmentMask: tile.isDashboard ? dashboardHandles : null
        QtObject {
            id: dashboardHandles
            function contains(point: point): bool {
                return (point.x > tile.width - 32 && point.y > tile.height - 32)
                    || !!face.dashboard?.dragArea(point.x / tile.factor, point.y / tile.factor)
            }
        }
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
            if (tile.noteDraft) {
                tile.finishNote(false)
                if (tile.noteDraft) return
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
                if (!resizeMode) {
                    Shell.startDesktopDrag(tile.safeScreen)
                    tile.raise()
                }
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
                if (tile.isNote && !resizeMode) {
                    tile.beginNote()
                    return
                }
                // Single click on bottom control strip of a desktop Pomodoro card toggles Start/Pause or Reset.
                if (tile.spec.kind === "Pomodoro" && mouse.button === Qt.LeftButton && mouse.y > height - Math.round(48 * tile.factor)) {
                    if (mouse.x < width * 0.56) PomodoroStore.toggle()
                    else PomodoroStore.reset()
                } else if (tile.hasPhotos && mouse.button === Qt.LeftButton) {
                    face.advancePhoto(tile.photoRandom ? 1 : (mouse.x < width * 0.35 ? -1 : 1))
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
        onDoubleClicked: mouse => { if (!tile.isNote && mouse.button === Qt.LeftButton) tile.edit() }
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
        visible: !!tile.problem && !tile.noteDraft
        anchors.fill: parent
        color: Skin.current.coral
        Text { anchors.fill: parent; anchors.margins: 12; wrapMode: Text.Wrap; text: tile.problem; color: Skin.current.onFill }
    }

    Loader {
        id: noteEditor
        // A locked note receives keyboard focus only in its text area.
        parent: tile.isNote && tile.locked ? controlCatcherLoader.item?.contentItem ?? null : tile.contentItem
        z: 1
        anchors.fill: parent
        anchors.margins: tile.locked ? 0 : 5
        anchors.rightMargin: tile.locked ? 0 : 11
        anchors.bottomMargin: tile.locked ? 0 : 11
        active: !!parent && tile.isNote && !!tile.noteDraft
        focus: active
        sourceComponent: Rectangle {
            property alias input: noteInput
            color: Model.resolvedColor(Skin.current, tile.spec.fill, "yellow")
            radius: 8
            Text {
                x: 10; y: 6; width: parent.width - 20
                text: tile.problem || "Ctrl+Enter to save  ·  Esc to cancel"
                color: tile.problem ? Skin.current.ink : face.fgColor
                font.pixelSize: 11 * tile.factor
                font.bold: true
                elide: Text.ElideRight
            }
            Flickable {
                id: noteScroll
                anchors.fill: parent
                anchors.margins: 10
                anchors.topMargin: 28 * tile.factor
                contentHeight: noteInput.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                TextEdit {
                    id: noteInput
                    objectName: "desktop-note-input"
                    width: noteScroll.width
                    height: Math.max(noteScroll.height, contentHeight)
                    color: face.fgColor
                    font.pixelSize: 20 * tile.factor
                    font.weight: Font.Bold
                    Accessible.name: "Desktop note"
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    selectByMouse: true
                    onCursorRectangleChanged: {
                        const bottom = cursorRectangle.y + cursorRectangle.height
                        if (bottom > noteScroll.contentY + noteScroll.height)
                            noteScroll.contentY = bottom - noteScroll.height
                        else if (cursorRectangle.y < noteScroll.contentY)
                            noteScroll.contentY = cursorRectangle.y
                    }
                    Keys.onEscapePressed: tile.finishNote(true)
                    Keys.onPressed: event => {
                        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ControlModifier)) {
                            event.accepted = true
                            tile.finishNote(false)
                        }
                    }
                }
            }
        }
    }

    // Paint on the photo itself so the button cannot fall behind a bottom-most window.
    component PhotoTarget: MouseArea {
        required property int direction
        required property bool shuffleMode
        objectName: shuffleMode ? "clickthrough-photo-shuffle"
            : direction > 0 ? "clickthrough-photo-next" : "clickthrough-photo-prev"
        width: shuffleMode ? parent.width : parent.width / 2
        height: parent.height
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: shuffleMode
            ? (face.isCollage ? "Shuffle photos" : "Shuffle photo")
            : direction > 0 ? "Next photo" : "Previous photo"
        Accessible.onPressAction: face.advancePhoto(shuffleMode ? 1 : direction)
        onClicked: face.advancePhoto(shuffleMode ? 1 : direction)
    }
    component PhotoTargets: Row {
        anchors.fill: parent
        readonly property bool shuffleMode: tile.photoRandom
        readonly property int hoveredIndex: shuffleMode
            ? (shuffleBtn.containsMouse ? 0 : -1)
            : (prev.containsMouse ? 0 : next.containsMouse ? 1 : -1)
        PhotoTarget { id: shuffleBtn; visible: parent.shuffleMode; direction: 1; shuffleMode: true }
        PhotoTarget { id: prev; visible: !parent.shuffleMode; direction: -1; shuffleMode: false }
        PhotoTarget { id: next; visible: !parent.shuffleMode; direction: 1; shuffleMode: false }
    }
    Item {
        id: photoStrip
        visible: tile.hasPhotos && (!tile.locked || tile.allowControls)
        readonly property int hoveredIndex: !tile.locked ? directTargets.hoveredIndex
            : controlCatcherLoader.item?.photoHoverIndex ?? -1
        readonly property bool hovering: {
            if (hoveredIndex >= 0) return true
            if (!tile.locked) return pointer.containsMouse
            const point = Shell.photoPointer
            if (!point || !tile.safeScreen) return false
            // Windows reports physical pixels. Qt scales offsets from each monitor's native origin.
            const display = tile.safeScreen
            const scale = display.devicePixelRatio || 1
            const dx = (point.x - display.virtualX) / scale + display.virtualX - tile.x
            const dy = (point.y - display.virtualY) / scale + display.virtualY - tile.y
            return dx >= 0 && dy >= 0 && dx < tile.width && dy < tile.height
        }
        readonly property int inset: tile.spec.frameless ? 8 : 14
        width: Math.min(tile.photoRandom ? 34 : 64, Math.max(0, tile.width - 2 * inset))
        height: 26
        x: tile.width - width - inset
        y: Math.max(0, tile.height - height - Math.max(inset,
            (face.isGallery && tile.spec.caption) || !tile.locked ? 40 : 0))
        Rectangle {
            objectName: "photo-button-art"
            anchors.fill: parent
            opacity: tile.spec.photoButtons === "hidden" || (tile.spec.photoButtons === "hover" && !photoStrip.hovering) ? 0 : 1
            radius: 7
            color: Skin.current.paper
            border.width: 2; border.color: Skin.current.ink
            Row {
                id: arrows
                anchors.fill: parent
                anchors.margins: 2
                Repeater {
                    model: tile.photoRandom ? 1 : 2
                    delegate: Rectangle {
                        id: arrow
                        required property int index
                        readonly property bool hovered: photoStrip.hoveredIndex === index
                        width: arrows.width / (tile.photoRandom ? 1 : 2); height: arrows.height; radius: 5
                        color: hovered ? Skin.current.yellow : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: tile.photoRandom ? "\ue8b1" : (arrow.index ? "›" : "‹")
                            font.family: tile.photoRandom ? "Segoe MDL2 Assets" : "Segoe UI"
                            font.pixelSize: tile.photoRandom ? 12 : 18
                            font.weight: tile.photoRandom ? Font.Normal : Font.Black
                            color: arrow.hovered ? Skin.chipText(Skin.current.yellow) : Skin.current.text
                        }
                    }
                }
            }
        }
        PhotoTargets { id: directTargets; visible: !tile.locked }
    }

    // Only the controls intercept clicks on an otherwise input-transparent tile.
    Loader {
        id: controlCatcherLoader
        active: tile.allowControls && tile.visible && !Shell.shuttingDown
        sourceComponent: Window {
            id: zone
            objectName: "desktop-interactive-zone"
            title: "Desktop controls · " + Model.desktopLabel(tile.spec.kind)
            screen: tile.safeScreen
            transientParent: tile
            flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnBottomHint
                | (tile.isNote ? 0 : Qt.WindowDoesNotAcceptFocus) | Qt.NoDropShadowWindowHint
            color: "transparent"
            readonly property bool isMusic: tile.spec.kind === "Music"
            readonly property bool isPomo: tile.spec.kind === "Pomodoro"
            readonly property int photoHoverIndex: lockedTargets.hoveredIndex
            readonly property int noteTop: Model.desktopCaption(tile.spec) ? Math.round(16 + 20 * tile.factor) : 10
            x: tile.x + (isMusic ? Math.round(192 * tile.factor)
                : isPomo ? Math.round(14 * tile.factor)
                : tile.isNote ? 10 : photoStrip.x)
            y: tile.y + (isMusic ? Math.round(92 * tile.factor)
                : isPomo ? tile.height - Math.round(46 * tile.factor)
                : tile.isNote ? noteTop : photoStrip.y)
            width: isMusic ? Math.max(96, Math.round(128 * tile.factor))
                : isPomo ? Math.max(120, tile.width - Math.round(34 * tile.factor))
                : tile.isNote ? tile.width - 26 : photoStrip.width
            height: isMusic ? Math.max(30, Math.round(38 * tile.factor))
                : isPomo ? Math.max(24, Math.round(32 * tile.factor))
                : tile.isNote ? tile.height - noteTop - 16 : photoStrip.height
            visible: tile.visible && tile.allowControls && !Shell.shuttingDown
            onActiveChanged: if (!active && tile.isNote && noteEditor.item) tile.finishNote(false)

            Rectangle {
                visible: tile.isNote || tile.hasPhotos
                anchors.fill: parent
                color: "#01000000"
                PhotoTargets { id: lockedTargets; visible: tile.hasPhotos }
                MouseArea {
                    visible: tile.isNote && !tile.noteDraft
                    objectName: "clickthrough-note"
                    anchors.fill: parent
                    cursorShape: Qt.IBeamCursor
                    onClicked: tile.beginNote()
                }
            }

            // Music playback hit-targets
            Row {
                visible: zone.isMusic
                anchors.fill: parent
                spacing: Math.round(6 * tile.factor)
                Repeater {
                    model: 3
                    delegate: Rectangle {
                        id: mHit
                        required property int index
                        objectName: "clickthrough-music-" + index
                        width: Math.round((index === 1 ? 41 : 34) * tile.factor)
                        height: parent.height
                        radius: 8
                        color: mArea.containsMouse ? Qt.alpha(Skin.current.yellow, 0.24) : "#01000000"
                        border.width: mArea.containsMouse ? 2 : 0
                        border.color: Skin.current.ink
                        MouseArea {
                            id: mArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: face.triggerMusicControl(mHit.index)
                        }
                    }
                }
            }

            // Pomodoro Start/Pause & Reset hit-targets
            Row {
                visible: zone.isPomo
                anchors.fill: parent
                spacing: 8
                Rectangle {
                    objectName: "clickthrough-pomo-toggle"
                    width: (parent.width - 8) * 0.56
                    height: parent.height; radius: 7
                    color: pToggleArea.containsMouse ? Qt.alpha(Skin.current.yellow, 0.22) : "#01000000"
                    border.width: pToggleArea.containsMouse ? 2 : 0
                    border.color: Skin.current.ink
                    MouseArea {
                        id: pToggleArea
                        anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: PomodoroStore.toggle()
                    }
                }
                Rectangle {
                    objectName: "clickthrough-pomo-reset"
                    width: (parent.width - 8) * 0.44
                    height: parent.height; radius: 7
                    color: pResetArea.containsMouse ? Qt.alpha(Skin.current.yellow, 0.22) : "#01000000"
                    border.width: pResetArea.containsMouse ? 2 : 0
                    border.color: Skin.current.ink
                    MouseArea {
                        id: pResetArea
                        anchors.fill: parent; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: PomodoroStore.reset()
                    }
                }
            }
        }
    }
}
