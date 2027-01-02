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

    component WidgetRow: Item {
        id: rowWrap
        required property string widgetKey
        required property int chipIndex
        required property string slotName
        required property int slotCount
        property bool inGroup: false

        readonly property bool selected: !railRoot.page.catalogOpen && railRoot.page.activeWidget === widgetKey
        readonly property bool activeFocusRow: railRoot.page.activeWidget === widgetKey
        readonly property bool isNew: widgetKey === railRoot.page.justAddedKey
        readonly property bool isDisabled: Model.isWidgetDisabled(railRoot.page.bar, widgetKey)
        readonly property bool isDragging: railRoot.page.dragWidget === widgetKey
        readonly property bool isDropBefore: railRoot.page.dragWidget !== "" && railRoot.page.dragWidget !== widgetKey
            && railRoot.page.dropSlot === slotName && railRoot.page.dropIndex === chipIndex
        readonly property color chipBg: railRoot.page.resolvedChipBg(widgetKey)
        readonly property color chipFg: railRoot.page.resolvedChipFg(widgetKey)

        implicitHeight: inGroup ? 32 : 33
        height: implicitHeight
        opacity: isDragging ? 0.32 : (isDisabled && !selected ? 0.50 : 1.0)

        // Horizontal neo-brutalist drop indicator bar
        Rectangle {
            visible: rowWrap.isDropBefore
            x: 2; y: -3
            width: parent.width - 4; height: 4; radius: 2
            color: railRoot.page.kit.slab
            z: 4
        }

        // Main row surface
        Rectangle {
            id: rowBody
            anchors.fill: parent
            radius: rowWrap.inGroup ? 6 : 8
            color: rowWrap.selected ? railRoot.page.kit.yellow
                : rowWrap.isNew ? Qt.alpha(railRoot.page.kit.green, 0.32)
                : chipArea.containsMouse ? railRoot.page.kit.highlight
                : rowWrap.activeFocusRow ? Qt.alpha(railRoot.page.kit.yellow, 0.22)
                : railRoot.page.kit.paper
            border.width: rowWrap.selected ? 2 : (rowWrap.isNew || rowWrap.activeFocusRow ? 1.5 : 1)
            border.color: rowWrap.selected ? railRoot.page.kit.ink
                : Qt.alpha(railRoot.page.kit.ink, rowWrap.activeFocusRow || rowWrap.isNew ? 0.85 : (rowWrap.inGroup ? 0.45 : 0.35))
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
                    color: rowWrap.selected ? Skin.readable(railRoot.page.kit.yellow, railRoot.page.kit.onFill) : railRoot.page.kit.secondary
                    opacity: 0.72
                }

                // Live mini-chip swatch showing the widget's real bar colors & icon
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: rowWrap.inGroup ? 22 : 24
                    height: rowWrap.inGroup ? 22 : 24
                    radius: 6
                    color: rowWrap.chipBg
                    border.width: 1.5; border.color: railRoot.page.kit.ink
                    IconGlyph {
                        anchors.centerIn: parent
                        glyph: Model.meta(rowWrap.widgetKey).icon
                        font.family: railRoot.page.kit.iconFont.family
                        font.pixelSize: rowWrap.inGroup ? 11 : 12
                        color: rowWrap.chipFg
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(30, parent.width - (rowWrap.inGroup ? 46 : 48))
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: Model.label(rowWrap.widgetKey)
                    font.family: "Segoe UI"
                    font.pixelSize: 12
                    font.weight: rowWrap.selected ? Font.Black : Font.DemiBold
                    font.strikeout: rowWrap.isDisabled
                    color: rowWrap.selected
                        ? Skin.readable(railRoot.page.kit.yellow, railRoot.page.kit.onFill)
                        : railRoot.page.kit.text
                }
            }

            // Subtle status pill (OFF / NEW) when unselected
            Rectangle {
                id: rowBadge
                visible: !rowWrap.selected && (rowWrap.isDisabled || rowWrap.isNew)
                anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                width: badgeTxt.implicitWidth + 10; height: 17; radius: 4
                color: rowWrap.isDisabled ? railRoot.page.kit.coral : railRoot.page.kit.green
                border.width: 1; border.color: railRoot.page.kit.ink
                Text {
                    id: badgeTxt
                    anchors.centerIn: parent
                    text: rowWrap.isDisabled ? "OFF" : "NEW"
                    font.family: "Segoe UI"; font.pixelSize: 8; font.weight: Font.Black
                    color: Skin.readable(parent.color, railRoot.page.kit.onFill)
                }
            }

            // Main click + vertical drag area (kept clear of inline action buttons!)
            MouseArea {
                id: chipArea
                objectName: "widget-" + rowWrap.widgetKey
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
                        railRoot.page.startDrag(rowWrap.widgetKey, rowWrap.slotName, rowWrap.chipIndex, chipArea, mouse.x, mouse.y)
                    }
                    if (dragged) railRoot.page.updateDrop(chipArea, mouse.x, mouse.y)
                }
                onCanceled: railRoot.page.cancelDrag()
                onReleased: {
                    if (dragged) railRoot.page.finishDrag()
                    else railRoot.page.selectWidget(rowWrap.widgetKey)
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
                    objectName: "widget-up-" + rowWrap.widgetKey
                    width: 22; height: 22; padding: 0
                    enabled: rowWrap.chipIndex > 0
                    opacity: enabled ? 1 : 0.35
                    Accessible.name: "Move " + Model.label(rowWrap.widgetKey) + " earlier"
                    ToolTip.visible: hovered; ToolTip.text: "Move earlier"; ToolTip.delay: 300
                    onClicked: railRoot.page.moveInSlot(rowWrap.slotName, rowWrap.chipIndex, -1)
                    background: Rectangle { radius: 5; color: parent.hovered ? railRoot.page.kit.highlight : railRoot.page.kit.face; border.width: 1.5; border.color: railRoot.page.kit.ink }
                    contentItem: Text { text: "\ue70e"; font.family: railRoot.page.kit.iconFont.family; font.pixelSize: 9; color: railRoot.page.kit.text; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                }
                AbstractButton {
                    objectName: "widget-down-" + rowWrap.widgetKey
                    width: 22; height: 22; padding: 0
                    enabled: rowWrap.chipIndex < rowWrap.slotCount - 1
                    opacity: enabled ? 1 : 0.35
                    Accessible.name: "Move " + Model.label(rowWrap.widgetKey) + " later"
                    ToolTip.visible: hovered; ToolTip.text: "Move later"; ToolTip.delay: 300
                    onClicked: railRoot.page.moveInSlot(rowWrap.slotName, rowWrap.chipIndex, 1)
                    background: Rectangle { radius: 5; color: parent.hovered ? railRoot.page.kit.highlight : railRoot.page.kit.face; border.width: 1.5; border.color: railRoot.page.kit.ink }
                    contentItem: Text { text: "\ue70d"; font.family: railRoot.page.kit.iconFont.family; font.pixelSize: 9; color: railRoot.page.kit.text; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                }
                AbstractButton {
                    objectName: "widget-remove-" + rowWrap.widgetKey
                    width: 22; height: 22; padding: 0
                    Accessible.name: "Remove " + Model.label(rowWrap.widgetKey)
                    ToolTip.visible: hovered; ToolTip.text: "Remove widget"; ToolTip.delay: 300
                    onClicked: railRoot.page.requestRemove(rowWrap.widgetKey, rowWrap.slotName, rowWrap.chipIndex)
                    background: Rectangle { radius: 5; color: railRoot.page.kit.coral; border.width: 1.5; border.color: railRoot.page.kit.ink }
                    contentItem: Text { text: "\ue8bb"; font.family: railRoot.page.kit.iconFont.family; font.pixelSize: 8; color: Skin.readable(railRoot.page.kit.coral, railRoot.page.kit.onFill); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                }
            }
        }
    }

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
                                readonly property var slotEntries: {
                                    const list = lane.slotList ?? []
                                    const groups = page.bar.groups ?? []
                                    const out = []
                                    let i = 0
                                    while (i < list.length) {
                                        const key = list[i]
                                        const grp = groups.find(g => g.includes(key))
                                        if (grp && i + 1 < list.length && grp.includes(list[i + 1])) {
                                            const members = [{ key: key, index: i }]
                                            let j = i + 1
                                            while (j < list.length && grp.includes(list[j])) {
                                                members.push({ key: list[j], index: j })
                                                ++j
                                            }
                                            out.push({ grouped: true, members: members, startIndex: i })
                                            i = j
                                        } else {
                                            out.push({ grouped: false, members: [{ key: key, index: i }], startIndex: i })
                                            ++i
                                        }
                                    }
                                    return out
                                }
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

                                    // Vertical stack of tactile widget rows and shared-chip groups inside this section
                                    Column {
                                        id: chipCol
                                        width: parent.width
                                        spacing: 4

                                        Repeater {
                                            model: lane.slotEntries
                                            delegate: Item {
                                                id: entryWrap
                                                required property var modelData
                                                required property int index
                                                readonly property bool isGrouped: !!modelData.grouped
                                                readonly property var members: modelData.members ?? []
                                                readonly property var rowsContainer: entryLoader.item
                                                    ? (entryLoader.item.rowsContainer ?? entryLoader)
                                                    : null

                                                width: chipCol.width
                                                height: entryLoader.implicitHeight

                                                Loader {
                                                    id: entryLoader
                                                    width: parent.width
                                                    sourceComponent: entryWrap.isGrouped ? groupCardComp : singleRowComp
                                                }

                                                Component {
                                                    id: singleRowComp
                                                    WidgetRow {
                                                        width: entryLoader.width
                                                        widgetKey: entryWrap.members[0]?.key ?? ""
                                                        chipIndex: entryWrap.members[0]?.index ?? 0
                                                        slotName: lane.slotName
                                                        slotCount: lane.slotList.length
                                                        inGroup: false
                                                    }
                                                }

                                                Component {
                                                    id: groupCardComp
                                                    Item {
                                                        id: groupWrap
                                                        objectName: "widget-group-" + (entryWrap.members[0]?.key ?? "")
                                                        readonly property alias rowsContainer: groupRows
                                                        readonly property bool hasSelected: entryWrap.members.some(m => !railRoot.page.catalogOpen && railRoot.page.activeWidget === m.key)
                                                        width: entryLoader.width
                                                        implicitHeight: groupCard.height + 2
                                                        height: implicitHeight

                                                        // Hard neo-brutalist shadow under the shared-chip card
                                                        Rectangle {
                                                            x: 2; y: 2
                                                            width: parent.width - 2
                                                            height: groupCard.height
                                                            radius: 9
                                                            color: railRoot.page.kit.ink
                                                        }

                                                        Rectangle {
                                                            id: groupCard
                                                            width: parent.width - 2
                                                            height: groupBody.implicitHeight + 4
                                                            radius: 9
                                                            color: railRoot.page.kit.face
                                                            border.width: 2
                                                            border.color: railRoot.page.kit.ink

                                                            Column {
                                                                id: groupBody
                                                                x: 2; y: 2
                                                                width: parent.width - 4
                                                                spacing: 0

                                                                // Group header bar
                                                                Rectangle {
                                                                    width: parent.width
                                                                    height: 23
                                                                    radius: 7
                                                                    color: railRoot.page.kit.sky

                                                                    // Square off bottom corners cleanly against the divider
                                                                    Rectangle {
                                                                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                                                        height: 7
                                                                        color: parent.color
                                                                    }

                                                                    Row {
                                                                        anchors { left: parent.left; leftMargin: 7; verticalCenter: parent.verticalCenter }
                                                                        spacing: 5
                                                                        Text {
                                                                            anchors.verticalCenter: parent.verticalCenter
                                                                            text: "\ue71b"
                                                                            font.family: railRoot.page.kit.iconFont.family
                                                                            font.pixelSize: 10
                                                                            color: Skin.readable(railRoot.page.kit.sky, railRoot.page.kit.onFill)
                                                                        }
                                                                        Text {
                                                                            objectName: "widget-group-label-" + (entryWrap.members[0]?.key ?? "")
                                                                            anchors.verticalCenter: parent.verticalCenter
                                                                            text: "GROUP · " + entryWrap.members.length
                                                                            font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black; font.letterSpacing: 0.7
                                                                            color: Skin.readable(railRoot.page.kit.sky, railRoot.page.kit.onFill)
                                                                        }
                                                                    }

                                                                    AbstractButton {
                                                                        id: ungroupGroupBtn
                                                                        objectName: "ungroup-lane-" + (entryWrap.members[0]?.key ?? "")
                                                                        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                                                                        height: 17
                                                                        width: ungroupLbl.implicitWidth + 10
                                                                        padding: 0
                                                                        Accessible.name: "Ungroup " + entryWrap.members.map(m => Model.label(m.key)).join(" and ")
                                                                        ToolTip.visible: hovered
                                                                        ToolTip.text: "Ungroup all widgets in this shared chip"
                                                                        ToolTip.delay: 250
                                                                        onClicked: railRoot.page.ungroupAll(entryWrap.members.map(m => m.key))
                                                                        background: Rectangle {
                                                                            radius: 4
                                                                            color: ungroupGroupBtn.hovered ? railRoot.page.kit.coral : railRoot.page.kit.paper
                                                                            border.width: 1; border.color: railRoot.page.kit.ink
                                                                        }
                                                                        contentItem: Text {
                                                                            id: ungroupLbl
                                                                            text: "Ungroup"
                                                                            font.family: "Segoe UI"; font.pixelSize: 8; font.weight: Font.Black
                                                                            color: ungroupGroupBtn.hovered
                                                                                ? Skin.readable(railRoot.page.kit.coral, railRoot.page.kit.onFill)
                                                                                : railRoot.page.kit.text
                                                                            horizontalAlignment: Text.AlignHCenter
                                                                            verticalAlignment: Text.AlignVCenter
                                                                        }
                                                                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                                                                    }

                                                                    Rectangle {
                                                                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                                                        height: 1.5
                                                                        color: railRoot.page.kit.ink
                                                                    }
                                                                }

                                                                // Grouped member rows inside the shared container
                                                                Item {
                                                                    width: parent.width
                                                                    height: groupRows.implicitHeight + 8

                                                                    Column {
                                                                        id: groupRows
                                                                        x: 4; y: 4
                                                                        width: parent.width - 8
                                                                        spacing: 3

                                                                        Repeater {
                                                                            model: entryWrap.members
                                                                            delegate: WidgetRow {
                                                                                required property var modelData
                                                                                width: groupRows.width
                                                                                widgetKey: modelData.key
                                                                                chipIndex: modelData.index
                                                                                slotName: lane.slotName
                                                                                slotCount: lane.slotList.length
                                                                                inGroup: true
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
