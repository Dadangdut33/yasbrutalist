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
import "."

// Neo-brutalist task checklist widget with priorities, due tags and local persistence.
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

    property string filter: "open"
    property int newPriority: 0
    readonly property var priorityNames: ["Normal", "Med", "High"]
    readonly property var shown: TasksStore.tasks.filter(t =>
        filter === "all" ? true : filter === "done" ? !!t.done : !t.done)

    readonly property bool popupOpen: popup.visible

    function placePopup() {
        Shell.placePopup(popup, root, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        placePopup()
        popup.open()
        Qt.callLater(() => { if (popup.visible) root.placePopup() })
    }

    function submitTask() {
        if (!taskField.text.trim()) return
        TasksStore.add(taskField.text, newPriority, "")
        taskField.text = ""
        newPriority = 0
    }

    Component.onDestruction: popup.hide()

    implicitWidth: barContent.implicitWidth
    implicitHeight: barContent.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Tasks (" + TasksStore.openCount + " open)"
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
            text: "\ue73a"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }
        Text {
            Layout.alignment: Qt.AlignCenter
            visible: root.settings.showCount && TasksStore.openCount > 0
            text: String(TasksStore.openCount)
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
        objectName: "tasks-popup"
        property real reveal: 0
        readonly property real maxH: Math.max(320, (root.Screen?.desktopAvailableHeight ?? 800) - 24)
        title: "Tasks"
        width: 382 + (Skin.popupConnected ? 0 : root.look.shadow)
        height: Math.min(card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow), maxH)
        anchor: root
        theme: root.theme
        font: root.look.strongFont
        backdropItem: surface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: Motion.ms(140); easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: Motion.ms(100); easing.type: Easing.InCubic }
        onHeightChanged: if (visible) root.placePopup()
        onVisibleChanged: {
            if (!visible) reveal = 0
            else Qt.callLater(root.placePopup)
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
                width: 382
                look: root.look
                attachEdge: root.bar.edge
                spacing: 10

                // Header + Filter pills
                Item {
                    width: parent.width
                    height: 32
                    Row {
                        spacing: 8
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: "Tasks"; font: root.look.titleFont; color: root.look.text; anchors.verticalCenter: parent.verticalCenter }
                        Tag { look: root.look; label: TasksStore.openCount + " open"; fill: root.look.green }
                    }
                    Row {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 5
                        Repeater {
                            model: [{ id: "open", label: "Open" }, { id: "done", label: "Done" }, { id: "all", label: "All" }]
                            delegate: Raised {
                                required property var modelData
                                look: root.look
                                height: 26
                                label: modelData.label
                                fill: root.filter === modelData.id ? root.look.yellow : root.look.face
                                onClicked: root.filter = modelData.id
                            }
                        }
                    }
                }

                // Quick add bar
                Row {
                    width: parent.width
                    spacing: 6
                    BrutField {
                        id: taskField
                        objectName: "tasks-input"
                        width: parent.width - 134
                        look: root.look
                        placeholderText: "Add a task..."
                        onAccepted: root.submitTask()
                    }
                    Raised {
                        look: root.look
                        width: 56; height: 34
                        label: ["Low", "Med", "High"][root.newPriority]
                        fill: [root.look.face, root.look.yellow, root.look.coral][root.newPriority]
                        Accessible.name: "New task priority"
                        onClicked: root.newPriority = (root.newPriority + 1) % 3
                    }
                    Raised {
                        objectName: "tasks-add"
                        look: root.look
                        width: 66; height: 34
                        label: "+ Add"
                        fill: root.look.green
                        onClicked: root.submitTask()
                    }
                }

                // Task list
                Flickable {
                    id: taskListScroll
                    width: parent.width
                    height: Math.min(310, Math.max(88, taskCol.implicitHeight + 4))
                    contentWidth: width
                    contentHeight: taskCol.implicitHeight + 4
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: BrutScrollBar { look: root.look }
                    SmoothWheel { flickable: taskListScroll; step: 92 }

                    Column {
                        id: taskCol
                        width: parent.width
                        spacing: 8

                        Text {
                            visible: root.shown.length === 0
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            topPadding: 26
                            text: root.filter === "done" ? "No completed tasks yet." : "All clear! Add a task above."
                            font: root.look.smallFont
                            color: root.look.secondary
                        }

                        Repeater {
                            model: root.shown
                            delegate: Rectangle {
                                id: taskRow
                                required property var modelData
                                readonly property int prio: modelData.priority ?? 0

                                width: taskCol.width
                                height: Math.max(48, taskBody.implicitHeight + 18)
                                radius: 9
                                color: modelData.done ? root.look.paper : root.look.inset
                                opacity: modelData.done ? 0.72 : 1
                                border.width: 2
                                border.color: root.look.ink

                                // Neo-brutalist checkbox
                                AbstractButton {
                                    x: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 24; height: 24
                                    Accessible.name: taskRow.modelData.done ? "Mark open" : "Mark done"
                                    onClicked: TasksStore.toggleDone(taskRow.modelData.uid)
                                    background: Rectangle {
                                        radius: 6
                                        color: taskRow.modelData.done ? root.look.green : root.look.face
                                        border.width: 2; border.color: root.look.ink
                                        Text {
                                            visible: taskRow.modelData.done
                                            anchors.centerIn: parent
                                            text: "\ue73e"
                                            font.family: root.look.iconFont.family
                                            font.pixelSize: 13
                                            color: root.look.onFill
                                        }
                                    }
                                }

                                Column {
                                    id: taskBody
                                    x: 42; y: 8
                                    width: parent.width - 146
                                    spacing: 3
                                    Text {
                                        width: parent.width
                                        text: taskRow.modelData.text
                                        textFormat: Text.PlainText
                                        wrapMode: Text.WordWrap
                                        font.family: root.look.strongFont.family
                                        font.pixelSize: root.look.strongFont.pixelSize
                                        font.weight: root.look.strongFont.weight
                                        font.strikeout: !!taskRow.modelData.done
                                        color: root.look.text
                                    }
                                    Row {
                                        spacing: 6
                                        visible: taskRow.prio > 0 || (taskRow.modelData.due ?? "") !== ""
                                        Rectangle {
                                            visible: taskRow.prio > 0
                                            width: pLbl.implicitWidth + 10; height: 18; radius: 5
                                            color: taskRow.prio === 2 ? root.look.coral : root.look.yellow
                                            border.width: 1; border.color: root.look.ink
                                            Text {
                                                id: pLbl
                                                anchors.centerIn: parent
                                                text: taskRow.prio === 2 ? "HIGH" : "MED"
                                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                                color: root.look.onFill
                                            }
                                        }
                                        Rectangle {
                                            visible: (taskRow.modelData.due ?? "") !== ""
                                            width: dLbl.implicitWidth + 10; height: 18; radius: 5
                                            color: root.look.accent
                                            border.width: 1; border.color: root.look.ink
                                            Text {
                                                id: dLbl
                                                anchors.centerIn: parent
                                                text: taskRow.modelData.due ?? ""
                                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Bold
                                                color: root.look.onFill
                                            }
                                        }
                                    }
                                }

                                Row {
                                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                    spacing: 4
                                    Raised {
                                        look: root.look
                                        width: 28; height: 28
                                        glyph: "\ue7c1"
                                        fill: taskRow.prio === 2 ? root.look.coral : taskRow.prio === 1 ? root.look.yellow : root.look.face
                                        Accessible.name: "Cycle priority"
                                        onClicked: TasksStore.cyclePriority(taskRow.modelData.uid)
                                    }
                                    Raised {
                                        look: root.look
                                        width: 28; height: 28
                                        glyph: "\ue787"
                                        fill: (taskRow.modelData.due ?? "") !== "" ? root.look.accent : root.look.face
                                        Accessible.name: "Cycle due date"
                                        onClicked: TasksStore.cycleDue(taskRow.modelData.uid)
                                    }
                                    Raised {
                                        look: root.look
                                        width: 28; height: 28
                                        label: "×"
                                        fill: root.look.coral
                                        Accessible.name: "Delete task"
                                        onClicked: TasksStore.remove(taskRow.modelData.uid)
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    visible: TasksStore.doneCount > 0
                    width: parent.width
                    height: 30
                    Raised {
                        anchors.right: parent.right
                        look: root.look
                        height: 28
                        label: "Clear completed (" + TasksStore.doneCount + ")"
                        fill: root.look.paper
                        onClicked: TasksStore.clearDone()
                    }
                }
            }
        }
    }
}
