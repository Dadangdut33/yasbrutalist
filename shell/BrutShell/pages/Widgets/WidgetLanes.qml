pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../../BrutSkin"
import "../../Model.js" as Model
import "../../../BrutKit"

// Sticky Bar Layout Rail (Left column of Bar Widgets Studio).
// Displays Left/Center/Right (or Top/Center/Bottom) lanes vertically inside a hard-shadowed neo-brutalist
// paper canvas with live chip colors, drag-and-drop reordering & catalog drops, group links, and inline Up/Down/Remove.
Rectangle {
    id: railRoot
    required property var page
    readonly property alias lanes: laneRepeater
    readonly property alias railFlickable: railScroll

    radius: 14
    color: page.kit.face
    border.width: 2
    border.color: page.kit.ink

    Column {
        anchors { fill: parent; margins: 12 }
        spacing: 8

        // Mini canvas header
        Item {
            width: parent.width
            height: 26

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Bar layout"
                    font: page.kit.strongFont
                    color: page.kit.text
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "· " + page.placed.length + (page.placed.length === 1 ? " widget" : " widgets")
                    font: page.kit.smallFont
                    color: page.kit.secondary
                }
            }

            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 5
                Tag {
                    visible: page.bar.enabled === false
                    anchors.verticalCenter: parent.verticalCenter
                    look: page.kit
                    fill: page.kit.coral
                    label: "OFF"
                }
                Tag {
                    anchors.verticalCenter: parent.verticalCenter
                    look: page.kit
                    fill: page.kit.inset
                    label: page.win.friendly(page.bar.edge) + " · " + page.win.friendly(page.bar.style)
                }
            }
        }

        // Neo-brutalist hard-shadowed bar layout canvas
        Item {
            width: parent.width
            height: parent.height - 52

            Rectangle {
                x: 5; y: 5
                width: parent.width - 5
                height: parent.height - 5
                radius: 10
                color: page.dragFromCatalog ? page.kit.accent : page.kit.slab
                border.width: 2
                border.color: page.kit.ink
            }

            Rectangle {
                width: parent.width - 5
                height: parent.height - 5
                radius: 10
                color: page.kit.paper
                border.width: page.dragFromCatalog ? 2.5 : 2
                border.color: page.dragFromCatalog ? page.kit.accent : page.kit.ink
                clip: true

                Flickable {
                    id: railScroll
                    objectName: "widgets-live-rail"
                    anchors { fill: parent; margins: 7 }
                    contentWidth: width
                    contentHeight: lanesCol.implicitHeight + 6
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    ScrollBar.vertical: BrutScrollBar { look: page.kit }
                    SmoothWheel { flickable: railScroll; step: 84 }

                    Column {
                        id: lanesCol
                        width: railScroll.width - (railScroll.contentHeight > railScroll.height + 1 ? 12 : 0)
                        spacing: 8

                        Repeater {
                            id: laneRepeater
                            model: Model.slots
                            delegate: Rectangle {
                                id: lane
                                required property string modelData
                                required property int index
                                readonly property string slotName: modelData
                                readonly property alias chipContainer: chipCol
                                readonly property var slotList: page.bar[slotName] ?? []
                                readonly property bool dropTarget: page.dragWidget !== "" && page.dropSlot === slotName
                                readonly property bool activeAddSlot: page.catalogOpen && page.catalogSlot === slotName
                                readonly property color laneTone: [page.kit.yellow, page.kit.pink, page.kit.accent][index]

                                width: lanesCol.width
                                height: laneInner.implicitHeight + 14
                                radius: 9
                                color: dropTarget ? page.kit.highlight : page.kit.inset
                                border.width: dropTarget ? 2.5 : (activeAddSlot ? 2 : 1.5)
                                border.color: dropTarget ? page.kit.accent : page.kit.ink
                                Behavior on color { ColorAnimation { duration: Motion.ms(100) } }

                                Column {
                                    id: laneInner
                                    x: 7; y: 6
                                    width: parent.width - 14
                                    spacing: 4

                                    // Section lane header bar (colored tag + count + inline + button)
                                    Item {
                                        width: parent.width
                                        height: 24

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            height: 22
                                            width: slotHdrRow.implicitWidth + 14
                                            radius: 6
                                            color: lane.laneTone
                                            border.width: 1.5
                                            border.color: page.kit.ink

                                            Row {
                                                id: slotHdrRow
                                                anchors.centerIn: parent
                                                spacing: 4
                                                Text {
                                                    text: page.slotLabels[lane.index].toUpperCase()
                                                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.6
                                                    color: Skin.readable(lane.laneTone, page.kit.onFill)
                                                }
                                                Text {
                                                    text: "· " + lane.slotList.length
                                                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Bold
                                                    color: Skin.readable(lane.laneTone, page.kit.onFill)
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: page.catalogSlot = lane.slotName
                                            }
                                        }

                                        Text {
                                            visible: lane.activeAddSlot
                                            anchors { right: addSlotBtn.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                            text: "ADDING HERE"
                                            font.family: "Segoe UI"; font.pixelSize: 8; font.weight: Font.Black; font.letterSpacing: 0.5
                                            color: page.kit.secondary
                                        }

                                        AbstractButton {
                                            id: addSlotBtn
                                            objectName: "add-slot-" + lane.slotName
                                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                            width: 24; height: 22; padding: 0
                                            Accessible.name: "Add widget to " + page.slotLabels[lane.index]
                                            ToolTip.visible: hovered
                                            ToolTip.text: "Add widget to " + page.slotLabels[lane.index]
                                            ToolTip.delay: 250
                                            onClicked: {
                                                page.catalogSlot = lane.slotName
                                                page.catalogOpen = true
                                                page.win.grouping = false
                                            }
                                            background: Rectangle {
                                                radius: 6
                                                color: (lane.activeAddSlot || addSlotBtn.hovered) ? page.kit.green : page.kit.face
                                                border.width: 1.5; border.color: page.kit.ink
                                            }
                                            contentItem: Text {
                                                text: "+"
                                                font.family: "Segoe UI"; font.pixelSize: 13; font.weight: Font.Black
                                                color: (lane.activeAddSlot || addSlotBtn.hovered)
                                                    ? Skin.readable(page.kit.green, page.kit.onFill)
                                                    : page.kit.text
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                            }
                                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                                        }
                                    }

                                    // Empty section dropzone
                                    Rectangle {
                                        visible: lane.slotList.length === 0
                                        width: parent.width
                                        height: 30
                                        radius: 7
                                        color: lane.dropTarget ? page.kit.yellow : page.kit.paper
                                        border.width: lane.dropTarget ? 2 : 1
                                        border.color: lane.dropTarget ? page.kit.ink : Qt.alpha(page.kit.ink, 0.35)
                                        Text {
                                            anchors.centerIn: parent
                                            text: lane.dropTarget ? "Drop here to add" : "Empty — drag here or click +"
                                            font.family: "Segoe UI"; font.pixelSize: 11
                                            font.weight: lane.dropTarget ? Font.Black : Font.DemiBold
                                            color: lane.dropTarget ? Skin.readable(page.kit.yellow, page.kit.onFill) : page.kit.secondary
                                        }
                                    }

                                    // Vertical stack of tactile widget rows inside this section
                                    Column {
                                        id: chipCol
                                        width: parent.width
                                        spacing: 3

                                        Repeater {
                                            model: lane.slotList
                                            delegate: Item {
                                                id: rowWrap
                                                required property string modelData
                                                required property int index
                                                readonly property string widgetKey: modelData
                                                readonly property int chipIndex: index
                                                readonly property bool selected: !page.catalogOpen && page.activeWidget === modelData
                                                readonly property bool activeFocusRow: page.activeWidget === modelData
                                                readonly property bool isNew: modelData === page.justAddedKey
                                                readonly property var grp: Model.groupOf(page.bar, modelData)
                                                readonly property bool groupedNext: !!grp && index + 1 < lane.slotList.length
                                                    && grp.includes(lane.slotList[index + 1])
                                                readonly property bool isDisabled: Model.isWidgetDisabled(page.bar, modelData)
                                                readonly property bool isDragging: page.dragWidget === modelData
                                                readonly property bool isDropBefore: page.dragWidget !== "" && page.dragWidget !== modelData
                                                    && page.dropSlot === lane.slotName && page.dropIndex === index
                                                readonly property color chipBg: page.resolvedChipBg(modelData)
                                                readonly property color chipFg: page.resolvedChipFg(modelData)

                                                width: chipCol.width
                                                height: 33 + (groupedNext ? 5 : 0)
                                                opacity: isDragging ? 0.32 : (isDisabled && !selected ? 0.50 : 1.0)

                                                // Horizontal neo-brutalist drop indicator bar
                                                Rectangle {
                                                    visible: rowWrap.isDropBefore
                                                    x: 2; y: -3
                                                    width: parent.width - 4; height: 4; radius: 2
                                                    color: page.kit.slab
                                                    z: 4
                                                }

                                                // Vertical group chain connector to the next grouped widget
                                                Rectangle {
                                                    visible: rowWrap.groupedNext
                                                    x: 23; y: 31
                                                    width: 8; height: 10; radius: 2
                                                    color: page.kit.yellow
                                                    border.width: 1.5; border.color: page.kit.ink
                                                    z: 2
                                                }

                                                // Main row surface
                                                Rectangle {
                                                    id: rowBody
                                                    width: parent.width
                                                    height: 33
                                                    radius: 8
                                                    color: rowWrap.selected ? page.kit.yellow
                                                        : rowWrap.isNew ? Qt.alpha(page.kit.green, 0.32)
                                                        : chipArea.containsMouse ? page.kit.highlight
                                                        : rowWrap.activeFocusRow ? Qt.alpha(page.kit.yellow, 0.22)
                                                        : page.kit.paper
                                                    border.width: rowWrap.selected ? 2 : (rowWrap.isNew || rowWrap.activeFocusRow ? 1.5 : 1)
                                                    border.color: rowWrap.selected ? page.kit.ink : Qt.alpha(page.kit.ink, rowWrap.activeFocusRow || rowWrap.isNew ? 0.85 : 0.35)
                                                    Behavior on color { ColorAnimation { duration: Motion.ms(90) } }

                                                    // Left content: Drag grip + Real chip-color icon pill + Widget name
                                                    Row {
                                                        anchors {
                                                            verticalCenter: parent.verticalCenter
                                                            left: parent.left; leftMargin: 7
                                                            right: rowActions.visible ? rowActions.left : (rowBadge.visible ? rowBadge.left : parent.right)
                                                            rightMargin: 6
                                                        }
                                                        spacing: 7

                                                        Text {
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            text: "⠿"
                                                            font.pixelSize: 12
                                                            color: rowWrap.selected ? Skin.readable(page.kit.yellow, page.kit.onFill) : page.kit.secondary
                                                            opacity: 0.72
                                                        }

                                                        // Live mini-chip swatch showing the widget's real bar colors & icon
                                                        Rectangle {
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            width: 24; height: 24; radius: 6
                                                            color: rowWrap.chipBg
                                                            border.width: 1.5; border.color: page.kit.ink
                                                            IconGlyph {
                                                                anchors.centerIn: parent
                                                                glyph: Model.meta(rowWrap.modelData).icon
                                                                font.family: page.kit.iconFont.family
                                                                font.pixelSize: 12
                                                                color: rowWrap.chipFg
                                                            }
                                                        }

                                                        Text {
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            width: Math.max(30, parent.width - 48)
                                                            elide: Text.ElideRight
                                                            textFormat: Text.PlainText
                                                            text: Model.label(rowWrap.modelData)
                                                            font.family: "Segoe UI"
                                                            font.pixelSize: 12
                                                            font.weight: rowWrap.selected ? Font.Black : Font.DemiBold
                                                            font.strikeout: rowWrap.isDisabled
                                                            color: rowWrap.selected
                                                                ? Skin.readable(page.kit.yellow, page.kit.onFill)
                                                                : page.kit.text
                                                        }
                                                    }

                                                    // Subtle status pill (OFF / NEW / GROUP) when unselected
                                                    Rectangle {
                                                        id: rowBadge
                                                        visible: !rowWrap.selected && (rowWrap.isDisabled || rowWrap.isNew || !!rowWrap.grp)
                                                        anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                                        width: badgeTxt.implicitWidth + 10; height: 17; radius: 4
                                                        color: rowWrap.isDisabled ? page.kit.coral : rowWrap.isNew ? page.kit.green : page.kit.sky
                                                        border.width: 1; border.color: page.kit.ink
                                                        Text {
                                                            id: badgeTxt
                                                            anchors.centerIn: parent
                                                            text: rowWrap.isDisabled ? "OFF" : rowWrap.isNew ? "NEW" : "GRP"
                                                            font.family: "Segoe UI"; font.pixelSize: 8; font.weight: Font.Black
                                                            color: Skin.readable(parent.color, page.kit.onFill)
                                                        }
                                                    }

                                                    // Main click + vertical drag area (kept clear of inline action buttons!)
                                                    MouseArea {
                                                        id: chipArea
                                                        objectName: "widget-" + rowWrap.modelData
                                                        anchors {
                                                            left: parent.left
                                                            top: parent.top
                                                            bottom: parent.bottom
                                                            right: rowActions.visible ? rowActions.left : parent.right
                                                        }
                                                        hoverEnabled: true
                                                        preventStealing: true
                                                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                                        property point pressPos
                                                        property bool dragged
                                                        onPressed: mouse => {
                                                            pressPos = Qt.point(mouse.x, mouse.y)
                                                            dragged = false
                                                        }
                                                        onPositionChanged: mouse => {
                                                            if (!pressed) return
                                                            if (!dragged && Math.abs(mouse.x - pressPos.x) + Math.abs(mouse.y - pressPos.y) > 8) {
                                                                dragged = true
                                                                page.startDrag(rowWrap.modelData, lane.slotName, rowWrap.index, chipArea, mouse.x, mouse.y)
                                                            }
                                                            if (dragged) page.updateDrop(chipArea, mouse.x, mouse.y)
                                                        }
                                                        onCanceled: page.cancelDrag()
                                                        onReleased: {
                                                            if (dragged) page.finishDrag()
                                                            else page.selectWidget(rowWrap.modelData)
                                                            dragged = false
                                                        }
                                                    }

                                                    // Quick inline Up / Down / Remove controls on selected row (Bar Menu Studio style)
                                                    Row {
                                                        id: rowActions
                                                        visible: rowWrap.selected
                                                        z: 2
                                                        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                                                        spacing: 3

                                                        AbstractButton {
                                                            objectName: "widget-up-" + rowWrap.modelData
                                                            width: 22; height: 22; padding: 0
                                                            enabled: rowWrap.index > 0
                                                            opacity: enabled ? 1 : 0.35
                                                            Accessible.name: "Move " + Model.label(rowWrap.modelData) + " earlier"
                                                            ToolTip.visible: hovered; ToolTip.text: "Move earlier"; ToolTip.delay: 300
                                                            onClicked: page.moveInSlot(lane.slotName, rowWrap.index, -1)
                                                            background: Rectangle { radius: 5; color: parent.hovered ? page.kit.highlight : page.kit.face; border.width: 1.5; border.color: page.kit.ink }
                                                            contentItem: Text { text: "\ue70e"; font.family: page.kit.iconFont.family; font.pixelSize: 9; color: page.kit.text; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                                        }
                                                        AbstractButton {
                                                            objectName: "widget-down-" + rowWrap.modelData
                                                            width: 22; height: 22; padding: 0
                                                            enabled: rowWrap.index < lane.slotList.length - 1
                                                            opacity: enabled ? 1 : 0.35
                                                            Accessible.name: "Move " + Model.label(rowWrap.modelData) + " later"
                                                            ToolTip.visible: hovered; ToolTip.text: "Move later"; ToolTip.delay: 300
                                                            onClicked: page.moveInSlot(lane.slotName, rowWrap.index, 1)
                                                            background: Rectangle { radius: 5; color: parent.hovered ? page.kit.highlight : page.kit.face; border.width: 1.5; border.color: page.kit.ink }
                                                            contentItem: Text { text: "\ue70d"; font.family: page.kit.iconFont.family; font.pixelSize: 9; color: page.kit.text; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                                        }
                                                        AbstractButton {
                                                            objectName: "widget-remove-" + rowWrap.modelData
                                                            width: 22; height: 22; padding: 0
                                                            Accessible.name: "Remove " + Model.label(rowWrap.modelData)
                                                            ToolTip.visible: hovered; ToolTip.text: "Remove widget"; ToolTip.delay: 300
                                                            onClicked: page.requestRemove(rowWrap.modelData, lane.slotName, rowWrap.index)
                                                            background: Rectangle { radius: 5; color: page.kit.coral; border.width: 1.5; border.color: page.kit.ink }
                                                            contentItem: Text { text: "\ue8bb"; font.family: page.kit.iconFont.family; font.pixelSize: 8; color: Skin.readable(page.kit.coral, page.kit.onFill); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Bottom drop-indicator when dragging past the last item in a lane
                                        Rectangle {
                                            visible: page.dragWidget !== "" && page.dropSlot === lane.slotName && page.dropIndex >= lane.slotList.length && lane.slotList.length > 0
                                            width: parent.width - 4
                                            x: 2
                                            height: 4; radius: 2
                                            color: page.kit.slab
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Text {
            width: parent.width; elide: Text.ElideRight
            text: "Click to edit · Drag from catalogue or reorder · + adds"
            font: page.kit.smallFont
            color: page.kit.secondary
        }
    }
}
