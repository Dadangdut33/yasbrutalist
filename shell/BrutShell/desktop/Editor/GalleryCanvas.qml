pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../components"
import "../../../BrutKit"
import "../../../BrutSkin"
import "../../Model.js" as Model

Window {
    id: studio
    required property var editor
    required property var photos
    readonly property Look kit: editor.kit
    readonly property var spec: editor.draft
    property var boxes: Model.copy(Model.galleryFrames(spec))
    property int selected: 0
    readonly property var current: boxes[selected] ?? null
    property bool drawing: false
    property bool snap: true
    property bool previewing: false
    property var history: []
    property var future: []
    readonly property int outputWidth: Number(sizeX.text)
    readonly property int outputHeight: Number(sizeY.text)
    readonly property bool valid: sizeX.acceptableInput && sizeY.acceptableInput
    readonly property bool fits: outputWidth * spec.size / 100 <= screen.width && outputHeight * spec.size / 100 <= screen.height

    title: "Gallery canvas"
    objectName: "gallery-canvas-window"
    flags: Qt.Tool | Qt.WindowTitleHint | Qt.WindowCloseButtonHint | Qt.WindowStaysOnTopHint
    transientParent: editor; modality: Qt.WindowModal
    screen: editor.screen
    color: kit.paper
    width: Math.min(972, screen.width - 42)
    height: Math.min(706, screen.height - 90)
    minimumWidth: Math.min(680, screen.width - 42)
    minimumHeight: Math.min(470, screen.height - 90)
    Component.onCompleted: {
        x = screen.virtualX + (screen.width - width) / 2
        y = screen.virtualY + (screen.height - height) / 2
        show()
        requestActivate()
    }
    onClosing: {
        editor.requestActivate()
        Qt.callLater(() => editor.canvasOpen = false)
    }
    function commit() {
        if (!valid || !boxes.length) return
        editor.draft = Object.assign({}, spec, {galleryLayout:"canvas", frames:boxes,
            canvasWidth:outputWidth, canvasHeight:outputHeight})
        editor.problem = ""
        close()
    }
    function snapshot() { return {boxes, selected} }
    function saveStep() { history = history.slice(-39).concat(snapshot()); future = [] }
    function restore(back) {
        const stack = back ? history : future
        if (!stack.length) return
        const state = stack[stack.length-1]
        if (back) { future = future.concat(snapshot()); history = stack.slice(0,-1) }
        else { history = history.concat(snapshot()); future = stack.slice(0,-1) }
        boxes = state.boxes
        selected = state.selected
        drawing = false
    }
    function replace(frame) { boxes = boxes.map((f,i) => i === selected ? frame : f) }
    function add(frame) {
        if (boxes.length >= Model.maxGalleryFrames) return
        saveStep()
        boxes = boxes.concat(frame)
        selected = boxes.length-1
        drawing = false
    }
    function remove() {
        if (!current) return
        saveStep()
        const i = selected
        boxes = boxes.filter((_,j) => j !== i)
        selected = Math.min(i,boxes.length-1)
        drawing = !boxes.length
    }
    function turn(angle, remember) {
        if (!current) return
        if (remember) saveStep()
        const rotation = Math.round(angle)
        replace(Object.assign({}, current, {rotation:rotation > 180 ? rotation-360 : rotation < -180 ? rotation+360 : rotation}))
    }
    function stack(delta) {
        const i = selected, j = i + delta
        if (!current || !Number.isInteger(j) || i === j || j < 0 || j >= boxes.length) return
        saveStep()
        const a = boxes.slice()
        a.splice(j,0,a.splice(i,1)[0])
        boxes = a
        selected = j
    }
    function shift(dx,dy,resize) {
        if (!current || previewing) return
        saveStep()
        const f = current
        replace(resize ? Model.galleryFrame(f.x, f.y, Math.min(1000-f.x,f.w+dx), Math.min(1000-f.y,f.h+dy), f.photo, f.rotation)
                       : Model.galleryFrame(f.x+dx,f.y+dy,f.w,f.h,f.photo,f.rotation))
    }
    function point(v) { return Math.max(0, Math.min(1000, snap ? Math.round(v/25)*25 : Math.round(v))) }

    Shortcut { sequence: "Escape"; onActivated: studio.close() }
    Shortcut { sequence: "Ctrl+Z"; enabled: board.activeFocus; onActivated: studio.restore(true) }
    Shortcut { sequence: "Ctrl+Y"; enabled: board.activeFocus; onActivated: studio.restore(false) }
    component Button: Raised { look: studio.kit; height: 32 }
    component Label: Text { color: studio.kit.text; font: studio.kit.strongFont }
    component Dimension: BrutField {
        width: 70; height: 32; leftPadding: 8; rightPadding: 8; look: studio.kit
        validator: IntValidator { bottom: 120; top: 1920 }
        maximumLength: 4; horizontalAlignment: Text.AlignHCenter
        onAccepted: board.forceActiveFocus()
    }

    Row {
        x: 16; y: 16; spacing: 8
        Button {
            objectName: "canvas-select"; label: "Select"; glyph: "\ue7c9"
            fill: !studio.drawing && !studio.previewing ? studio.kit.sky : studio.kit.face
            onClicked: { studio.previewing = false; studio.drawing = false; board.forceActiveFocus() }
        }
        Button {
            objectName: "canvas-draw"; label: "Draw"; glyph: "\ue70f"
            enabled: studio.boxes.length < Model.maxGalleryFrames
            fill: studio.drawing && !studio.previewing ? studio.kit.yellow : studio.kit.face
            onClicked: { studio.previewing = false; studio.drawing = true; board.forceActiveFocus() }
        }
        Button {
            objectName: "canvas-snap"; label: "Snap"; fill: studio.snap ? studio.kit.green : studio.kit.face
            onClicked: studio.snap = !studio.snap
        }
        Button {
            objectName: "canvas-undo"; glyph: "\ue7a7"; width: 32; enabled: !!studio.history.length
            Accessible.name: "Undo frame change"; ToolTip.visible: hovered; ToolTip.text: Accessible.name
            onClicked: studio.restore(true)
        }
        Button {
            glyph: "\ue7a6"; width: 32; enabled: !!studio.future.length
            Accessible.name: "Redo frame change"; ToolTip.visible: hovered; ToolTip.text: Accessible.name
            onClicked: studio.restore(false)
        }
        Button {
            objectName: "canvas-preview"; label: studio.previewing ? "Edit" : "Preview"
            fill: studio.previewing ? studio.kit.yellow : studio.kit.face
            onClicked: studio.previewing = !studio.previewing
        }
    }
    Row {
        y: 16; anchors.right: parent.right; anchors.rightMargin: 18; spacing: 8
        Button { label: "Cancel"; onClicked: studio.close() }
        Button {
            objectName: "canvas-apply"; label: "Use layout"; fill: studio.kit.green
            enabled: studio.valid && !!studio.boxes.length; onClicked: studio.commit()
        }
    }
    Rectangle {
        id: workspace
        anchors { top: parent.top; topMargin: 66; left: parent.left; leftMargin: 16; bottom: parent.bottom; bottomMargin: 58; right: inspector.left; rightMargin: 14 }
        radius: 12; color: studio.kit.inset; border.width: 2; border.color: studio.kit.ink
        Item {
            id: board
            objectName: "canvas-board"
            anchors.centerIn: parent
            readonly property real ratio: studio.valid ? studio.outputWidth / studio.outputHeight : 1.5
            width: Math.min(parent.width - 32, (parent.height-32) * ratio); height: width / ratio
            focus: true; activeFocusOnTab: true
            Keys.onPressed: event => {
                const resize = !!(event.modifiers & Qt.ShiftModifier)
                const d = studio.snap ? 25 : 3
                if (event.key === Qt.Key_Delete) studio.remove()
                else if (event.key === Qt.Key_Left) studio.shift(-d,0,resize)
                else if (event.key === Qt.Key_Right) studio.shift(d,0,resize)
                else if (event.key === Qt.Key_Up) studio.shift(0,-d,resize)
                else if (event.key === Qt.Key_Down) studio.shift(0,d,resize)
                else return
                event.accepted = true
            }
            Rectangle {
                anchors.fill: parent
                color: studio.spec.frameless ? studio.kit.paper : Model.resolvedColor(Skin.current, studio.spec.fill, "paper")
                border.width: 1; border.color: studio.kit.ink
            }
            GalleryArt {
                anchors.fill: parent; photos: studio.photos; spec: studio.spec; frames: studio.boxes
            }
            Repeater {
                model: studio.snap && !studio.previewing && (studio.drawing || pointer.pressed) ? 18 : 0
                Rectangle {
                    required property int index
                    x: index < 9 ? (index+1)*board.width/10 : 0
                    y: index < 9 ? 0 : (index-8)*board.height/10
                    width: index < 9 ? 1 : board.width; height: index < 9 ? board.height : 1
                    color: studio.kit.ink; opacity: 0.27
                }
            }
            Repeater {
                model: studio.previewing ? 0 : studio.boxes.length
                Rectangle {
                    required property int index
                    readonly property var frame: studio.boxes[index]
                    x: (frame?.x ?? 0)*board.width/1000 + 6
                    y: (frame?.y ?? 0)*board.height/1000 + 6
                    width: 24; height: 21; radius: 5; color: index === studio.selected ? studio.kit.yellow : studio.kit.paper
                    border.color: studio.kit.ink; border.width: 2
                    Text { anchors.centerIn: parent; text: parent.index+1; font: studio.kit.smallFont; color: Skin.readable(parent.color) }
                }
            }
            Rectangle {
                id: outline
                readonly property var box: pointer.pending ?? studio.current
                visible: !!box && !studio.previewing && (!studio.drawing || !!pointer.pending)
                x: board.width*(box?.x ?? 0)/1000; y: board.height*(box?.y ?? 0)/1000
                width: board.width*(box?.w ?? 0)/1000; height: board.height*(box?.h ?? 0)/1000
                color: Qt.alpha(studio.kit.yellow, pointer.pending ? 0.45 : 0.10)
                border.width: 3; border.color: studio.kit.yellow
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        x: (index%2 ? outline.width : 0)-6; y: (index>=2 ? outline.height : 0)-6
                        width: 12; height: 12; color: studio.kit.yellow; border.width: 2; border.color: studio.kit.ink
                    }
                }
            }
            MouseArea {
                id: pointer
                anchors.fill: parent; anchors.margins: -8
                enabled: !studio.previewing
                hoverEnabled: true; preventStealing: true
                property int corner: -1
                property var original: null
                property var pending: null
                property point origin
                property bool moved: false
                function handle(x,y) {
                    if (!studio.current || studio.drawing) return -1
                    for (let i=0;i<4;++i) {
                        const dx = x-outline.x-(i%2 ? outline.width : 0)
                        const dy = y-outline.y-(i>=2 ? outline.height : 0)
                        if (Math.abs(dx)<10 && Math.abs(dy)<10) return i
                    }
                    return -1
                }
                cursorShape: {
                    const h = pressed ? corner : handle(mouseX-8,mouseY-8)
                    return studio.drawing ? Qt.CrossCursor : h < 0 ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                        : h===0 || h===3 ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                }
                onPressed: mouse => {
                    board.forceActiveFocus()
                    const x = mouse.x-8, y = mouse.y-8
                    corner = handle(x,y)
                    origin = Qt.point(x*1000/board.width, y*1000/board.height)
                    moved = false
                    if (!studio.drawing && corner < 0) {
                        let hit = -1
                        for (let i=studio.boxes.length-1; i>=0; i--) {
                            const f = studio.boxes[i]
                            if (origin.x>=f.x && origin.x<=f.x+f.w && origin.y>=f.y && origin.y<=f.y+f.h) { hit = i; break }
                        }
                        studio.selected = hit
                    }
                    original = studio.drawing ? null : studio.current
                }
                onPositionChanged: mouse => {
                    if (!pressed) return
                    const x = (mouse.x-8)*1000/board.width, y = (mouse.y-8)*1000/board.height
                    const px = studio.point(x), py = studio.point(y)
                    if (studio.drawing) {
                        const a = studio.point(origin.x), b = studio.point(origin.y)
                        pending = Model.galleryFrame(Math.min(a,px),Math.min(b,py),Math.abs(px-a),Math.abs(py-b),studio.boxes.length)
                        return
                    }
                    if (!original) return
                    if (!moved) { studio.saveStep(); moved = true }
                    const f = original
                    if (corner < 0) {
                        studio.replace(Model.galleryFrame(studio.point(f.x+x-origin.x),studio.point(f.y+y-origin.y),f.w,f.h,f.photo,f.rotation))
                    } else {
                        const l = corner%2 ? f.x : Math.min(px, f.x+f.w-40)
                        const t = corner>=2 ? f.y : Math.min(py, f.y+f.h-40)
                        const r = corner%2 ? Math.max(f.x+40,px) : f.x+f.w
                        const b = corner>=2 ? Math.max(f.y+40,py) : f.y+f.h
                        studio.replace(Model.galleryFrame(l,t,r-l,b-t,f.photo,f.rotation))
                    }
                }
                onReleased: {
                    if (pending) studio.add(pending)
                    pending = null; original = null
                }
                onCanceled: { pending = null; original = null }
            }
        }
    }
    Rectangle {
        id: inspector
        anchors { top: workspace.top; right: parent.right; rightMargin: 16; bottom: workspace.bottom }
        width: 226; color: studio.kit.face; radius: 12; border.width: 2; border.color: studio.kit.ink
        Flickable {
            anchors.fill: parent; anchors.margins: 12; contentHeight: tools.implicitHeight + 8; clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: BrutScrollBar { look: studio.kit }
            Column {
                id: tools; x: 3; width: parent.width - 14; spacing: 9
                Label { text: "Canvas size" }
                Row {
                    spacing: 6
                    Dimension { id: sizeX; objectName: "canvas-width"; text: studio.spec.canvasWidth ?? 480; Accessible.name: "Canvas width" }
                    Label { text: "×"; height: 32; verticalAlignment: Text.AlignVCenter }
                    Dimension { id: sizeY; objectName: "canvas-height"; text: studio.spec.canvasHeight ?? 320; Accessible.name: "Canvas height" }
                }
                Text {
                    width: parent.width; wrapMode: Text.Wrap; color: studio.kit.secondary; font: studio.kit.smallFont
                    text: !studio.valid ? "Use 120–1920 px per side." : !studio.fits ? "Larger than this display at current scale."
                        : "On desktop   " + Math.round(studio.outputWidth*studio.spec.size/100) + " × " + Math.round(studio.outputHeight*studio.spec.size/100) + " px"
                }
                Rectangle { width: parent.width; height: 1; color: studio.kit.ink }
                Row {
                    width: parent.width; spacing: 6
                    Label {
                        width: parent.width - 45; height: 30; verticalAlignment: Text.AlignVCenter
                        text: "Frames  ·  " + studio.boxes.length + " / " + Model.maxGalleryFrames
                    }
                    Button {
                        objectName: "canvas-clear"; glyph: "\ue894"; width: 32; height: 28
                        enabled: studio.boxes.length > 0
                        Accessible.name: "Clear frames and start drawing"
                        ToolTip.visible: hovered; ToolTip.text: Accessible.name
                        onClicked: {
                            studio.saveStep()
                            studio.selected = -1
                            studio.boxes = []
                            studio.drawing = true
                            studio.previewing = false
                            board.forceActiveFocus()
                        }
                    }
                }
                Flow {
                    width: parent.width; spacing: 7
                    Repeater {
                        model: studio.boxes.length
                        Button {
                            required property int index
                            width: 30; height: 28; label: String(index+1)
                            fill: studio.selected === index ? studio.kit.yellow : studio.kit.inset
                            onClicked: { studio.selected = index; studio.drawing = false; studio.previewing = false; board.forceActiveFocus() }
                        }
                    }
                }
                Button {
                    width: parent.width - 4; objectName: "canvas-add"
                    label: "Add frame"; glyph: "\ue710"; enabled: studio.boxes.length < Model.maxGalleryFrames
                    onClicked: { studio.previewing = false; studio.add(Model.galleryFrame(300,300,400,400,studio.boxes.length)); board.forceActiveFocus() }
                }
                Rectangle { width: parent.width; height: 1; color: studio.kit.ink }
                Column {
                    width: parent.width; spacing: 7; visible: !!studio.current
                    Row {
                        spacing: 6
                        Label { text: "Frame index"; width: 103; height: 32; verticalAlignment: Text.AlignVCenter }
                        Dimension {
                            id: indexInput; objectName: "canvas-index"
                            Accessible.name: "Move frame to index, 1 is backmost"
                            validator: IntValidator { bottom: 1; top: studio.boxes.length }
                            Binding { target: indexInput; property: "text"; value: String(studio.selected+1); when: !indexInput.activeFocus }
                            onEditingFinished: {
                                if (acceptableInput) studio.stack(Number(text)-1-studio.selected)
                                text = String(studio.selected+1)
                            }
                        }
                    }
                    Row {
                        spacing: 8
                        Button { label: "Back"; width: 84; enabled: studio.selected > 0; onClicked: studio.stack(-1) }
                        Button { label: "Forward"; width: 92; enabled: studio.selected < studio.boxes.length-1; onClicked: studio.stack(1) }
                    }
                    Label { text: "Rotation   " + (studio.current?.rotation ?? 0) + "°" }
                    BrutSlider {
                        id: angle; objectName: "canvas-rotation"; look: studio.kit
                        width: parent.width - 5
                        from: -180; to: 180; stepSize: 1; value: studio.current?.rotation ?? 0
                        Accessible.name: "Photo rotation in degrees"
                        onPressedChanged: if (pressed) studio.saveStep()
                        onMoved: studio.turn(value, !pressed)
                    }
                    Row {
                        spacing: 6
                        Button { objectName: "canvas-left"; width: 56; label: "−90°"; onClicked: studio.turn((studio.current?.rotation ?? 0)-90,true) }
                        Button { width: 58; label: "Reset"; onClicked: studio.turn(0,true) }
                        Button { objectName: "canvas-right"; width: 56; label: "+90°"; onClicked: studio.turn((studio.current?.rotation ?? 0)+90,true) }
                    }
                    Label { text: "Starting photo" }
                    Row {
                        spacing: 7
                        Repeater {
                            model: [-1,0,1]
                            Button {
                                required property int modelData
                                width: modelData ? 34 : 100
                                label: modelData === -1 ? "‹" : modelData === 1 ? "›" : studio.photos.length
                                    ? ((studio.current?.photo ?? 0) % studio.photos.length + 1) + " / " + studio.photos.length : "No photos"
                                enabled: !!modelData && studio.photos.length > 1
                                Accessible.name: modelData < 0 ? "Previous photo" : modelData > 0 ? "Next photo" : label
                                onClicked: {
                                    studio.saveStep()
                                    const n = studio.photos.length
                                    studio.replace(Object.assign({}, studio.current, {photo:(studio.current.photo+modelData+n)%n}))
                                }
                            }
                        }
                    }
                    Button {
                        label: "Remove frame"; glyph: "\ue74d"; fill: studio.kit.coral; width: parent.width - 4
                        onClicked: studio.remove()
                    }
                }
            }
        }
    }
    Text {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16 }
        color: studio.kit.text; font: studio.kit.smallFont; wrapMode: Text.Wrap
        text: studio.previewing ? "Photo area preview. The desktop editor adds the caption and counter."
            : studio.drawing ? "Drag anywhere to draw a photo frame. Overlapping frames stack from back to front."
            : "Drag a photo to move it or a corner to resize. Arrow keys move, Shift + arrows resize. Ctrl + Z undoes a change."
    }
}
