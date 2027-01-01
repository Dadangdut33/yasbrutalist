pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../../BrutSkin"
import "../../Model.js" as Model
import "../../../BrutKit"

WidgetCard {
    readonly property alias lanes: laneRepeater
    Row {
        width: parent.width
        spacing: 12
        Column {
            width: parent.width - 140
            spacing: 2
            Text {
                text: "Bar layout  ·  " + Model.title(page.bar)
                font: page.kit.titleFont
                color: page.kit.text
            }
            Text {
                width: parent.width
                text: "Click any widget chip below to customize it, or drag chips to reorder across sections."
                font: page.kit.smallFont
                color: page.kit.secondary
                wrapMode: Text.WordWrap
            }
        }
        Row {
            spacing: 10
            anchors.verticalCenter: parent.verticalCenter
            Raised {
                objectName: "group-builder"
                look: page.kit
                height: 36
                width: 124
                glyph: "\ue71b"
                label: page.win.grouping ? "Close group" : "Group..."
                fill: page.win.grouping ? page.kit.yellow : page.kit.paper
                onClicked: {
                    page.win.grouping = !page.win.grouping
                }
            }
        }
    }

    // Group builder inline tray
    Rectangle {
        visible: page.win.grouping
        width: parent.width
        height: groupCol.implicitHeight + 24
        radius: 10
        color: page.kit.inset
        border.width: 2
        border.color: page.kit.ink
        Column {
            id: groupCol
            x: 14; y: 12; width: parent.width - 28; spacing: 10
            Text {
                text: "Combine widgets into one shared chip"
                font: page.kit.strongFont
                color: page.kit.text
            }
            Text {
                width: parent.width
                text: "The second widget moves beside the first. Both keep independent settings and clicks. Missing widgets are added automatically."
                font: page.kit.smallFont
                color: page.kit.secondary
                wrapMode: Text.WordWrap
            }
            Row {
                spacing: 10
                ComboBox {
                    id: primaryPick
                    width: 196; height: 36
                    model: Object.keys(Model.options)
                    currentIndex: model.indexOf(page.win.primaryWidget)
                    onActivated: idx => page.win.primaryWidget = model[idx]
                    background: Rectangle { color: primaryPick.hovered ? page.kit.highlight : page.kit.face; radius: 7; border.width: 2; border.color: page.kit.ink }
                    contentItem: Text { text: Model.label(page.win.primaryWidget); color: page.kit.text; font: page.kit.strongFont; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; leftPadding: 10; rightPadding: 24; elide: Text.ElideRight }
                    indicator: Text { x: primaryPick.width - 22; anchors.verticalCenter: parent.verticalCenter; text: "▾"; color: page.kit.text }
                    delegate: ItemDelegate {
                        required property var modelData
                        width: primaryPick.width - 8; height: 32
                        contentItem: Text { text: Model.label(parent.modelData); color: page.kit.text; font: page.kit.strongFont; verticalAlignment: Text.AlignVCenter; leftPadding: 10 }
                        background: Rectangle { radius: 5; color: parent.hovered || parent.highlighted ? page.kit.highlight : page.kit.face }
                    }
                    popup: Popup {
                        y: primaryPick.height + 4; width: primaryPick.width
                        height: Math.min(228, primaryList.contentHeight + 10); padding: 4
                        contentItem: ListView {
                            id: primaryList; clip: true; implicitHeight: contentHeight
                            model: primaryPick.popup.visible ? primaryPick.delegateModel : null
                            currentIndex: primaryPick.highlightedIndex; boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: BrutScrollBar { look: page.kit }
                            SmoothWheel { flickable: primaryList; step: 84 }
                        }
                        background: Rectangle { radius: 8; color: page.kit.face; border.width: 2; border.color: page.kit.ink }
                    }
                }
                Text { text: "+"; font: page.kit.titleFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                ComboBox {
                    id: secondaryPick
                    width: 196; height: 36
                    model: Object.keys(Model.options)
                    currentIndex: model.indexOf(page.win.secondaryWidget)
                    onActivated: idx => page.win.secondaryWidget = model[idx]
                    background: Rectangle { color: secondaryPick.hovered ? page.kit.highlight : page.kit.face; radius: 7; border.width: 2; border.color: page.kit.ink }
                    contentItem: Text { text: Model.label(page.win.secondaryWidget); color: page.kit.text; font: page.kit.strongFont; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; leftPadding: 10; rightPadding: 24; elide: Text.ElideRight }
                    indicator: Text { x: secondaryPick.width - 22; anchors.verticalCenter: parent.verticalCenter; text: "▾"; color: page.kit.text }
                    delegate: ItemDelegate {
                        required property var modelData
                        width: secondaryPick.width - 8; height: 32
                        contentItem: Text { text: Model.label(parent.modelData); color: page.kit.text; font: page.kit.strongFont; verticalAlignment: Text.AlignVCenter; leftPadding: 10 }
                        background: Rectangle { radius: 5; color: parent.hovered || parent.highlighted ? page.kit.highlight : page.kit.face }
                    }
                    popup: Popup {
                        y: secondaryPick.height + 4; width: secondaryPick.width
                        height: Math.min(228, secondaryList.contentHeight + 10); padding: 4
                        contentItem: ListView {
                            id: secondaryList; clip: true; implicitHeight: contentHeight
                            model: secondaryPick.popup.visible ? secondaryPick.delegateModel : null
                            currentIndex: secondaryPick.highlightedIndex; boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: BrutScrollBar { look: page.kit }
                            SmoothWheel { flickable: secondaryList; step: 84 }
                        }
                        background: Rectangle { radius: 8; color: page.kit.face; border.width: 2; border.color: page.kit.ink }
                    }
                }
                Raised {
                    objectName: "combine"
                    look: page.kit
                    height: 36
                    fill: page.kit.accent
                    label: "Combine"
                    enabled: page.win.primaryWidget !== page.win.secondaryWidget
                    onClicked: {
                        if (!Model.placed(page.bar).includes(page.win.primaryWidget)) page.bar.center.push(page.win.primaryWidget)
                        Model.combine(page.bar, page.win.primaryWidget, page.win.secondaryWidget)
                        page.win.openWidget = page.win.primaryWidget
                        page.win.refresh()
                        page.win.grouping = false
                    }
                }
            }
        }
    }

    // Visual 3-section slot lanes
    Column {
        width: parent.width
        spacing: 10

        Repeater {
            id: laneRepeater
            model: Model.slots
            delegate: Rectangle {
                id: lane
                required property string modelData
                required property int index
                readonly property string slotName: modelData
                readonly property alias chipContainer: chipFlow
                readonly property bool dropTarget: page.dragWidget !== "" && page.dropSlot === slotName

                width: parent.width
                height: Math.max(58, chipFlow.implicitHeight + 22)
                radius: 11
                color: dropTarget ? page.kit.highlight : page.kit.inset
                border.width: dropTarget ? 3 : 2
                border.color: page.kit.ink
                Behavior on color { ColorAnimation { duration: Motion.ms(100) } }

                // Section header pill on the left
                Item {
                    id: laneBadge
                    x: 10; y: 11
                    width: 108; height: 36

                    Rectangle {
                        readonly property color pillBg: [page.kit.yellow, page.kit.pink, page.kit.accent][lane.index]
                        readonly property color pillFg: page.contrastFor(pillBg)
                        anchors.fill: parent
                        radius: 8
                        color: pillBg
                        border.width: 2
                        border.color: page.kit.ink
                        Row {
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                text: page.slotLabels[lane.index].toUpperCase()
                                font.family: "Segoe UI"
                                font.pixelSize: 11
                                font.weight: Font.Black
                                color: parent.parent.pillFg
                            }
                            Text {
                                text: "· " + page.bar[lane.slotName].length
                                font.family: "Segoe UI"
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                color: parent.parent.pillFg
                            }
                        }
                    }
                }

                // Chips flow
                Flow {
                    id: chipFlow
                    x: 128; y: 11
                    width: lane.width - 178
                    spacing: 8

                    Text {
                        visible: page.bar[lane.slotName].length === 0
                        height: 36
                        verticalAlignment: Text.AlignVCenter
                        text: "Empty section — drag a chip here or click +"
                        font: page.kit.smallFont
                        color: page.kit.secondary
                    }

                    Repeater {
                        model: page.bar[lane.slotName]
                        delegate: Item {
                            id: chipWrap
                            required property string modelData
                            required property int index
                            readonly property string widgetKey: modelData
                            readonly property int chipIndex: index
                            readonly property bool selected: page.activeWidget === modelData
                            readonly property var grp: Model.groupOf(page.bar, modelData)
                            readonly property bool groupedNext: !!grp && index + 1 < page.bar[lane.slotName].length
                                && grp.includes(page.bar[lane.slotName][index + 1])
                            readonly property bool isDisabled: Model.isWidgetDisabled(page.bar, modelData)
                            readonly property bool isDragging: page.dragWidget === modelData
                            readonly property bool isDropSlot: page.dragWidget !== "" && page.dragWidget !== modelData
                                && page.dropSlot === lane.slotName && page.dropIndex === index

                            width: chipRow.implicitWidth + 24 + (groupedNext ? 14 : 0)
                            height: 36
                            opacity: isDragging ? 0.35 : isDisabled ? 0.48 : 1
                            scale: chipArea.pressed ? 0.96 : chipArea.containsMouse ? 1.02 : 1
                            Behavior on scale { NumberAnimation { duration: Motion.ms(85); easing.type: Easing.OutCubic } }

                            // Drop indicator bar
                            Rectangle {
                                visible: chipWrap.isDropSlot
                                x: -5; y: 2
                                width: 4; height: parent.height - 4
                                radius: 2
                                color: page.kit.slab
                            }

                            // Group connector bridge to next chip
                            Rectangle {
                                visible: chipWrap.groupedNext
                                x: chipBody.width - 2
                                y: (parent.height - 10) / 2
                                width: 18
                                height: 10
                                color: page.kit.yellow
                                border.width: 2
                                border.color: page.kit.ink
                            }

                            // Hard shadow
                            Rectangle {
                                x: chipWrap.selected ? 3 : 2
                                y: chipWrap.selected ? 3 : 2
                                width: chipBody.width
                                height: chipBody.height
                                radius: 8
                                color: page.kit.ink
                            }

                            // Chip face using the widget's real resolved colors
                            Rectangle {
                                id: chipBody
                                width: chipRow.implicitWidth + 24
                                height: 36
                                radius: 8
                                color: page.resolvedChipBg(chipWrap.modelData)
                                border.width: chipWrap.selected ? 3 : 2
                                border.color: page.kit.ink

                                Row {
                                    id: chipRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: "⠿"
                                        font.pixelSize: 13
                                        color: page.resolvedChipFg(chipWrap.modelData)
                                        opacity: 0.65
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    IconGlyph {
                                        glyph: Model.meta(chipWrap.modelData).icon
                                        font.family: page.kit.iconFont.family
                                        font.pixelSize: 14
                                        color: page.resolvedChipFg(chipWrap.modelData)
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        text: Model.label(chipWrap.modelData)
                                        font: page.kit.strongFont
                                        color: page.resolvedChipFg(chipWrap.modelData)
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }

                            // Active selection corner badge
                            Rectangle {
                                visible: chipWrap.selected
                                x: chipBody.width - 10
                                y: -4
                                width: 14; height: 14; radius: 7
                                color: page.kit.yellow
                                border.width: 2; border.color: page.kit.ink
                            }

                            MouseArea {
                                id: chipArea
                                objectName: "widget-" + chipWrap.modelData
                                anchors.fill: chipBody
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
                                        page.startDrag(chipWrap.modelData, lane.slotName, chipWrap.index)
                                    }
                                    if (dragged) page.updateDrop(chipArea, mouse.x, mouse.y)
                                }
                                onCanceled: page.cancelDrag()
                                onReleased: {
                                    if (dragged) page.finishDrag()
                                    else page.selectWidget(chipWrap.modelData)
                                    dragged = false
                                }
                            }
                        }
                    }
                }

                // Quick + button on the right of each lane
                Raised {
                    objectName: "add-slot-" + lane.slotName
                    look: page.kit
                    x: lane.width - 42
                    y: 11
                    width: 32
                    height: 36
                    label: "+"
                    fill: page.kit.green
                    Accessible.name: "Add widget to " + page.slotLabels[lane.index]
                    onClicked: {
                        page.catalogSlot = lane.slotName
                        page.catalogOpen = true
                        page.win.grouping = false
                    }
                }
            }
        }
    }
}
