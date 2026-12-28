pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"
import "../BrutShell/Model.js" as Model
import "."

// Neo-brutalist quick sticky notes widget shared across all bars.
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
        property bool showCount: true
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.onFill
    }

    property string query: ""
    property string editingUid: ""
    property string draftText: ""
    property string draftTone: "yellow"
    readonly property var tones: ["yellow", "pink", "green", "sky", "purple", "paper"]
    readonly property var filtered: NotesStore.notes.filter(n => {
        const q = query.trim().toLowerCase()
        return !q || n.text.toLowerCase().includes(q)
    })

    readonly property bool popupOpen: popup.visible

    function placePopup() {
        Shell.placePopup(popup, root, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) {
            saveActiveDraft()
            popup.close()
            return
        }
        editingUid = ""
        query = ""
        placePopup()
        popup.open()
        Qt.callLater(() => { if (popup.visible) root.placePopup() })
    }

    function startNew() {
        const uid = NotesStore.add("", "yellow")
        openNote(uid)
    }

    function openNote(uid) {
        const note = NotesStore.find(uid)
        if (!note) return
        editingUid = uid
        draftText = note.text
        draftTone = note.tone || "yellow"
        Qt.callLater(() => noteInput.forceActiveFocus())
    }

    function saveActiveDraft() {
        if (!editingUid) return
        if (draftText.trim() === "") NotesStore.remove(editingUid)
        else NotesStore.update(editingUid, draftText, draftTone)
        editingUid = ""
    }

    Component.onDestruction: popup.hide()

    implicitWidth: barContent.implicitWidth
    implicitHeight: barContent.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Notes (" + NotesStore.count + ")"
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    GridLayout {
        id: barContent
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : 2
        rowSpacing: 2
        columnSpacing: 5
        Text {
            Layout.alignment: Qt.AlignCenter
            text: "\ue70b"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }
        Text {
            Layout.alignment: Qt.AlignCenter
            visible: root.settings.showCount && NotesStore.count > 0
            text: String(NotesStore.count)
            font: root.theme.bar.font
            color: root.settings.textColor
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.togglePopup()
    }

    Connections {
        target: root.Window.window
        function onVisibleChanged() { if (!root.Window.window?.visible) popup.hide() }
        function onXChanged() { if (popup.visible) root.placePopup() }
        function onYChanged() { if (popup.visible) root.placePopup() }
    }

    BackdropPopup {
        id: popup
        objectName: "notes-popup"
        property real reveal: 0
        readonly property real maxH: Math.max(320, (root.Screen?.desktopAvailableHeight ?? 800) - 24)
        title: "Notes"
        width: 372 + (Skin.popupConnected ? 0 : root.look.shadow)
        height: Math.min(card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow), maxH)
        anchor: root
        theme: root.theme
        font: root.look.strongFont
        backdropItem: surface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: Motion.ms(140); easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: Motion.ms(100); easing.type: Easing.InCubic }
        onHeightChanged: if (visible) root.placePopup()
        onVisibleChanged: {
            if (!visible) {
                root.saveActiveDraft()
                reveal = 0
            } else {
                Qt.callLater(root.placePopup)
            }
        }

        Item {
            id: surface
            anchors.fill: parent
            opacity: popup.reveal
            transform: Translate {
                x: root.bar.edge === "left" ? (1 - popup.reveal) * -12 : root.bar.edge === "right" ? (1 - popup.reveal) * 12 : 0
                y: root.bar.edge === "top" ? (1 - popup.reveal) * -12 : root.bar.edge === "bottom" ? (1 - popup.reveal) * 12 : 0
            }

            Card {
                id: card
                width: 372
                look: root.look
                attachEdge: root.bar.edge
                spacing: 10

                // Header
                Item {
                    width: parent.width
                    height: 32
                    Row {
                        spacing: 8
                        anchors.verticalCenter: parent.verticalCenter
                        Raised {
                            visible: root.editingUid !== ""
                            look: root.look
                            height: 28; width: 64
                            label: "← Back"
                            onClicked: root.saveActiveDraft()
                        }
                        Text {
                            text: root.editingUid ? "Edit note" : "Notes"
                            font: root.look.titleFont
                            color: root.look.text
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Tag { visible: !root.editingUid; look: root.look; label: String(NotesStore.count); fill: root.look.yellow }
                    }
                    Raised {
                        objectName: "notes-new"
                        visible: !root.editingUid
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: root.look
                        height: 28
                        label: "+ New note"
                        fill: root.look.green
                        onClicked: root.startNew()
                    }
                    Raised {
                        visible: !!root.editingUid
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: root.look
                        height: 28
                        label: "Delete"
                        fill: root.look.coral
                        onClicked: {
                            const id = root.editingUid
                            root.editingUid = ""
                            NotesStore.remove(id)
                        }
                    }
                }

                // Editor view
                Column {
                    visible: root.editingUid !== ""
                    width: parent.width
                    spacing: 10

                    Row {
                        spacing: 8
                        Text { text: "Color"; font: root.look.smallFont; color: root.look.secondary; anchors.verticalCenter: parent.verticalCenter }
                        Repeater {
                            model: root.tones
                            delegate: AbstractButton {
                                id: sw
                                required property string modelData
                                width: 24; height: 24
                                Accessible.name: "Note color " + modelData
                                onClicked: root.draftTone = modelData
                                background: Rectangle {
                                    radius: 6
                                    color: Model.resolvedColor(Skin.current, sw.modelData, "yellow")
                                    border.color: root.look.ink
                                    border.width: root.draftTone === sw.modelData ? 3 : 1
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 196
                        radius: 10
                        color: Model.resolvedColor(Skin.current, root.draftTone, "yellow")
                        border.width: 2
                        border.color: root.look.ink
                        Flickable {
                            id: noteEditScroll
                            anchors { fill: parent; margins: 10 }
                            contentWidth: width
                            contentHeight: Math.max(height, noteInput.implicitHeight)
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: BrutScrollBar { look: root.look }
                            SmoothWheel { flickable: noteEditScroll; step: 78 }
                            TextArea {
                                id: noteInput
                                objectName: "notes-editor"
                                width: parent.width
                                height: Math.max(parent.height, implicitHeight)
                                wrapMode: TextEdit.Wrap
                                placeholderText: "Write your note here..."
                                text: root.draftText
                                font: root.look.strongFont
                                color: root.draftTone === "paper" ? root.look.text : root.look.onFill
                                placeholderTextColor: Qt.alpha(color, 0.55)
                                background: Item {}
                                onTextChanged: root.draftText = text
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        spacing: 8
                        Raised {
                            objectName: "notes-save"
                            look: root.look
                            height: 30; width: 96
                            label: "Save"
                            fill: root.look.green
                            onClicked: root.saveActiveDraft()
                        }
                    }
                }

                // List view
                Column {
                    visible: root.editingUid === ""
                    width: parent.width
                    spacing: 10

                    BrutField {
                        width: parent.width
                        look: root.look
                        placeholderText: "Search notes..."
                        text: root.query
                        onTextEdited: root.query = text
                    }

                    Flickable {
                        id: notesListScroll
                        width: parent.width
                        height: Math.min(320, Math.max(92, notesCol.implicitHeight + 4))
                        contentWidth: width
                        contentHeight: notesCol.implicitHeight + 4
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: BrutScrollBar { look: root.look }
                        SmoothWheel { flickable: notesListScroll; step: 92 }

                        Column {
                            id: notesCol
                            width: parent.width
                            spacing: 8

                            Text {
                                visible: root.filtered.length === 0
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                topPadding: 26
                                text: NotesStore.count === 0 ? "No notes yet. Click + New note to jot something down." : "No matching notes."
                                font: root.look.smallFont
                                color: root.look.secondary
                                wrapMode: Text.WordWrap
                            }

                            Repeater {
                                model: root.filtered
                                delegate: Rectangle {
                                    id: noteCard
                                    required property var modelData
                                    readonly property string firstLine: (modelData.text.split(/\r?\n/)[0] || "Untitled note")
                                    readonly property string restText: modelData.text.split(/\r?\n/).slice(1).join(" ").trim()
                                    readonly property bool paperTone: (modelData.tone || "yellow") === "paper"
                                    readonly property color inkFg: paperTone ? root.look.text : root.look.onFill

                                    width: notesCol.width
                                    height: Math.max(58, noteColInner.implicitHeight + 18)
                                    radius: 9
                                    color: Model.resolvedColor(Skin.current, modelData.tone || "yellow", "yellow")
                                    border.width: noteArea.containsMouse ? 3 : 2
                                    border.color: root.look.ink

                                    MouseArea {
                                        id: noteArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.openNote(noteCard.modelData.uid)
                                    }

                                    Column {
                                        id: noteColInner
                                        x: 11; y: 9
                                        width: parent.width - 84
                                        spacing: 2
                                        Text {
                                            width: parent.width
                                            text: noteCard.firstLine
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            font: root.look.strongFont
                                            color: noteCard.inkFg
                                        }
                                        Text {
                                            visible: noteCard.restText !== ""
                                            width: parent.width
                                            text: noteCard.restText
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            font: root.look.smallFont
                                            color: noteCard.inkFg
                                            opacity: 0.78
                                        }
                                        Text {
                                            text: (noteCard.modelData.pinned ? "Pinned  ·  " : "") + Qt.formatDateTime(new Date(noteCard.modelData.updated), "d MMM, HH:mm")
                                            font: root.look.smallFont
                                            color: noteCard.inkFg
                                            opacity: 0.65
                                        }
                                    }

                                    Row {
                                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                        spacing: 5
                                        Raised {
                                            look: root.look
                                            width: 28; height: 28
                                            glyph: "\ue718"
                                            fill: noteCard.modelData.pinned ? root.look.accent : root.look.face
                                            Accessible.name: noteCard.modelData.pinned ? "Unpin note" : "Pin note"
                                            onClicked: NotesStore.togglePin(noteCard.modelData.uid)
                                        }
                                        Raised {
                                            look: root.look
                                            width: 28; height: 28
                                            label: "×"
                                            fill: root.look.coral
                                            Accessible.name: "Delete note"
                                            onClicked: NotesStore.remove(noteCard.modelData.uid)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
