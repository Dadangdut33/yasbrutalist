pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell/Model.js" as Model
import "../Notes"

Item {
    id: sticky
    required property Look kit
    required property Item canvas
    signal raised()
    signal copyRequested(string text)
    signal toneRequested(string uid, string current)
    required property string noteId
    readonly property var modelData: NotesStore.find(noteId) ?? {}
    required property int index
    property bool editingTitle: false
    readonly property color headTone: Model.resolvedColor(Skin.current, modelData.tone, "yellow")
    readonly property color bodyTone: Skin.isDark
        ? Qt.tint(sticky.kit.face, Qt.alpha(headTone, 0.16))
        : Qt.tint("#FFFDF7", Qt.alpha(headTone, 0.24))

    objectName: "cp-note-" + index
    x: Math.max(4, Math.min(modelData.x ?? 36, Math.max(4, canvas.width - width - 4)))
    y: Math.max(48, Math.min(modelData.y ?? 64, Math.max(48, canvas.height - height - 4)))
    width: Math.max(220, Math.min(640, modelData.width ?? 300))
    height: Math.max(150, Math.min(520, modelData.height ?? 220))
    z: 10 + Math.max(0, NotesStore.count - index)

    function bringToFront() {
        raised()
    }

    function flushText() {
        saveDebounce.stop()
        if (modelData.uid && noteBody.text !== modelData.text)
            NotesStore.updateNote(noteId, {text: noteBody.text})
    }

    // Neo-brutalist hard shadow
    Rectangle {
        x: 5; y: 5
        width: parent.width; height: parent.height
        radius: 12
        color: sticky.kit.ink
    }

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: sticky.bodyTone
        border.width: 2; border.color: sticky.kit.ink
        clip: true

        // Absorb clicks on the sticky note body so they never close the overlay
        MouseArea { anchors.fill: parent; onPressed: mouse => { sticky.bringToFront(); mouse.accepted = false } }

        // Colored draggable header strip: ENTIRE left/center strip drags; double-click renames inline!
        Rectangle {
            id: noteHeader
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 2; rightMargin: 2; topMargin: 2 }
            height: 36
            topLeftRadius: 10
            topRightRadius: 10
            color: sticky.headTone
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 2; color: sticky.kit.ink }

            // Non-interactive title display (visible while not renaming; never steals drag presses!)
            Row {
                visible: !sticky.editingTitle
                x: 10; anchors.verticalCenter: parent.verticalCenter
                width: Math.max(40, noteActions.x - 18)
                spacing: 6
                Text {
                    text: "\ue700"
                    font.family: sticky.kit.iconFont.family; font.pixelSize: 12
                    color: sticky.kit.onFill; opacity: 0.72
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    width: Math.max(20, parent.width - 20)
                    anchors.verticalCenter: parent.verticalCenter
                    text: sticky.modelData.title || "Note"
                    elide: Text.ElideRight
                    font.family: "Segoe UI"; font.pixelSize: 13; font.weight: Font.Bold
                    color: sticky.kit.onFill
                }
            }

            // Full-width drag handle across the ENTIRE header left of the action icons
            MouseArea {
                id: dragHandle
                objectName: "cp-note-drag-" + sticky.index
                visible: !sticky.editingTitle
                anchors { left: parent.left; right: noteActions.left; top: parent.top; bottom: parent.bottom }
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                hoverEnabled: true
                preventStealing: true
                ToolTip.visible: containsMouse && !pressed
                ToolTip.text: "Drag anywhere on header to move · Double-click to rename"
                ToolTip.delay: 650
                property real sx: 0
                property real sy: 0
                property real ox: 0
                property real oy: 0
                property bool moved: false
                onPressed: mouse => {
                    sticky.bringToFront()
                    const pt = mapToItem(canvas, mouse.x, mouse.y)
                    sx = pt.x; sy = pt.y
                    ox = sticky.x; oy = sticky.y
                    moved = false
                }
                onPositionChanged: mouse => {
                    if (!pressed) return
                    const pt = mapToItem(canvas, mouse.x, mouse.y)
                    if (Math.abs(pt.x - sx) > 2 || Math.abs(pt.y - sy) > 2) moved = true
                    sticky.x = Math.max(4, Math.min(canvas.width - sticky.width - 4, ox + (pt.x - sx)))
                    sticky.y = Math.max(48, Math.min(canvas.height - sticky.height - 4, oy + (pt.y - sy)))
                }
                onReleased: {
                    if (moved)
                        NotesStore.updateNote(sticky.modelData.uid, { x: Math.round(sticky.x), y: Math.round(sticky.y) })
                }
                onDoubleClicked: {
                    sticky.editingTitle = true
                    noteTitleInput.text = sticky.modelData.title || "Note"
                    noteTitleInput.forceActiveFocus()
                    noteTitleInput.selectAll()
                }
            }

            // Inline title editor (only active after double-clicking the header)
            Rectangle {
                visible: sticky.editingTitle
                x: 8; anchors.verticalCenter: parent.verticalCenter
                width: Math.max(60, noteActions.x - 16); height: 26; radius: 6
                color: sticky.kit.paper
                border.width: 2; border.color: sticky.kit.ink
                TextInput {
                    id: noteTitleInput
                    anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                    verticalAlignment: TextInput.AlignVCenter
                    text: sticky.modelData.title || "Note"
                    font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Bold
                    color: sticky.kit.text
                    selectByMouse: true
                    clip: true
                    onActiveFocusChanged: {
                        if (activeFocus) sticky.bringToFront()
                        else if (sticky.editingTitle) {
                            NotesStore.updateNote(sticky.modelData.uid, { title: text.trim() || "Note" })
                            sticky.editingTitle = false
                        }
                    }
                    Keys.onEscapePressed: {
                        text = sticky.modelData.title || "Note"
                        sticky.editingTitle = false
                    }
                    onAccepted: {
                        NotesStore.updateNote(sticky.modelData.uid, { title: text.trim() || "Note" })
                        sticky.editingTitle = false
                    }
                }
            }

            Row {
                id: noteActions
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                spacing: 6

                // Cycle note color
                AbstractButton {
                    width: 24; height: 24; padding: 0
                    Accessible.name: "Change note color"
                    onClicked: sticky.toneRequested(sticky.modelData.uid, sticky.modelData.tone ?? "yellow")
                    background: Rectangle { radius: 6; color: parent.hovered ? Qt.rgba(0,0,0,0.16) : "transparent" }
                    contentItem: Text {
                        text: "\ue790"; font.family: sticky.kit.iconFont.family; font.pixelSize: 13
                        color: sticky.kit.onFill; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }
                }

                // Copy note text
                AbstractButton {
                    width: 24; height: 24; padding: 0
                    Accessible.name: "Copy note text"
                    onClicked: sticky.copyRequested(sticky.modelData.text)
                    background: Rectangle { radius: 6; color: parent.hovered ? Qt.rgba(0,0,0,0.16) : "transparent" }
                    contentItem: Text {
                        text: "\ue8c8"; font.family: sticky.kit.iconFont.family; font.pixelSize: 13
                        color: sticky.kit.onFill; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }
                }

                // Delete note
                AbstractButton {
                    width: 24; height: 24; padding: 0
                    Accessible.name: "Delete note"
                    onClicked: NotesStore.remove(sticky.modelData.uid)
                    background: Rectangle { radius: 6; color: parent.hovered ? Qt.rgba(0,0,0,0.18) : "transparent" }
                    contentItem: Text {
                        text: "\ue74d"; font.family: sticky.kit.iconFont.family; font.pixelSize: 13
                        color: sticky.kit.onFill; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }

        // Editable body
        Flickable {
            id: noteBodyScroll
            anchors { top: noteHeader.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
            contentWidth: width
            contentHeight: Math.max(height, noteBody.implicitHeight + 8)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: BrutScrollBar { look: sticky.kit }
            SmoothWheel { flickable: noteBodyScroll; step: 78 }

            TextArea {
                id: noteBody
                objectName: "cp-note-body-" + sticky.index
                width: parent.width
                height: Math.max(parent.height, implicitHeight)
                readonly property string savedText: sticky.modelData.text ?? ""
                text: savedText
                wrapMode: TextArea.Wrap
                selectByMouse: true
                font.family: "Cascadia Mono"
                font.pixelSize: 12
                color: sticky.kit.text
                placeholderText: "Type note or snippet…"
                placeholderTextColor: sticky.kit.secondary
                background: null
                onActiveFocusChanged: if (activeFocus) sticky.bringToFront()
                onTextChanged: {
                    if (text !== sticky.modelData.text)
                        saveDebounce.restart()
                }
                Timer {
                    id: saveDebounce
                    interval: 350
                    onTriggered: sticky.flushText()
                }
            }
        }

        // Bottom-right corner resize grip
        Rectangle {
            anchors { right: parent.right; bottom: parent.bottom; margins: 6 }
            width: 16; height: 16; radius: 4
            color: Qt.alpha(sticky.headTone, 0.85)
            border.width: 1.5; border.color: sticky.kit.ink
            Text {
                anchors.centerIn: parent
                text: "↘"; font.pixelSize: 10; font.bold: true
                color: sticky.kit.onFill
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.SizeFDiagCursor
                property real sx: 0; property real sy: 0
                property real ow: 0; property real oh: 0
                onPressed: mouse => {
                    sticky.bringToFront()
                    const pt = mapToItem(canvas, mouse.x, mouse.y)
                    sx = pt.x; sy = pt.y
                    ow = sticky.width; oh = sticky.height
                }
                onPositionChanged: mouse => {
                    if (!pressed) return
                    const pt = mapToItem(canvas, mouse.x, mouse.y)
                    sticky.width = Math.max(220, Math.min(640, ow + (pt.x - sx)))
                    sticky.height = Math.max(150, Math.min(520, oh + (pt.y - sy)))
                }
                onReleased: {
                    NotesStore.updateNote(sticky.modelData.uid, {
                        width: Math.round(sticky.width),
                        height: Math.round(sticky.height)
                    })
                }
            }
        }
    }
}
