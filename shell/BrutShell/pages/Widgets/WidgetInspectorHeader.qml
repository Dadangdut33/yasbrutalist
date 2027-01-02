pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../Model.js" as Model
import "../../../BrutKit"

Rectangle {
    required property var page
    width: parent.width
    height: headerCol.implicitHeight + 24
    radius: 11
    color: page.kit.inset
    border.width: 2
    border.color: page.kit.ink

    Column {
        id: headerCol
        x: 14; y: 12
        width: parent.width - 28
        spacing: 12

        // Dedicated Live Preview Stage reflecting real widget options & colors
        Rectangle {
            id: previewStage
            width: parent.width
            height: Math.max(66, Math.round(liveStagePreview.height * liveStagePreview.scale) + 26)
            radius: 10
            color: page.kit.face
            border.width: 2
            border.color: page.kit.ink
            clip: true

            Text {
                anchors { left: parent.left; top: parent.top; leftMargin: 10; topMargin: 6 }
                text: "LIVE PREVIEW · " + (page.vertical ? "VERTICAL BAR" : "HORIZONTAL BAR")
                font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black; font.letterSpacing: 0.9
                color: page.kit.secondary
            }

            WidgetLivePreview {
                id: liveStagePreview
                objectName: "inspector-live-preview"
                meterObjectName: "inspector-meter-preview"
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 4
                widgetName: page.activeWidget
                kit: page.kit
                bar: page.bar
                draft: page.win.draft
                vertical: page.vertical
                compact: false
                scale: width > previewStage.width - 20 ? (previewStage.width - 20) / width : 1
            }
        }

        Item {
            width: parent.width
            height: Math.max(40, inspectorMeta.implicitHeight)

            Column {
                id: inspectorMeta
                width: Math.max(120, parent.width - inspectorActions.width - 16)
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Row {
                    spacing: 8
                    Text {
                        text: Model.label(page.activeWidget)
                        font: page.kit.titleFont
                        color: page.kit.text
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Tag {
                        visible: Model.isWidgetDisabled(page.bar, page.activeWidget)
                        anchors.verticalCenter: parent.verticalCenter
                        look: page.kit; fill: page.kit.coral
                        label: "Disabled"
                    }
                }
                Text {
                    width: parent.width
                    text: Model.meta(page.activeWidget).desc
                    font: page.kit.smallFont
                    color: page.kit.secondary
                    wrapMode: Text.WordWrap
                }
            }

            Row {
                id: inspectorActions
                anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter }
                spacing: 10

                BrutSwitch {
                    objectName: "widget-enabled-" + page.activeWidget
                    look: page.kit
                    anchors.verticalCenter: parent.verticalCenter
                    checked: !Model.isWidgetDisabled(page.bar, page.activeWidget)
                    Accessible.name: "Enable " + Model.label(page.activeWidget)
                    ToolTip.visible: hovered
                    ToolTip.text: checked ? "Shown on bar (click to disable without losing settings)" : "Hidden from bar (click to re-enable)"
                    ToolTip.delay: 200
                    onClicked: {
                        Model.setWidgetDisabled(page.bar, page.activeWidget, checked)
                        page.win.refresh()
                    }
                }

                Raised {
                    visible: Model.isRepeatable(page.activeWidget)
                    objectName: "duplicate-active-widget"
                    look: page.kit
                    height: 34
                    glyph: "\ue8c8"
                    glyphSize: 12
                    label: "Add copy"
                    fill: page.kit.green
                    ToolTip.visible: hovered
                    ToolTip.text: "Add another " + Model.label(Model.widgetType(page.activeWidget)) + " right after this one"
                    ToolTip.delay: 200
                    onClicked: page.duplicateWidget(page.activeWidget, page.activeSlot, page.activeIndex)
                }

                Raised {
                    id: removeActiveBtn
                    objectName: "remove-active-widget"
                    look: page.kit
                    height: 34
                    width: 92
                    label: "Remove"
                    fill: page.kit.coral
                    onClicked: page.requestRemove(page.activeWidget, page.activeSlot, page.activeIndex)
                }
            }
        }

        // Placement, order & grouping toolbar
        Flow {
            width: parent.width
            spacing: 10

            Row {
                spacing: 6
                Text {
                    text: "Section"
                    font: page.kit.smallFont
                    color: page.kit.secondary
                    anchors.verticalCenter: parent.verticalCenter
                }
                Repeater {
                    model: Model.slots
                    delegate: Raised {
                        required property string modelData
                        required property int index
                        objectName: "move-slot-" + modelData
                        look: page.kit
                        height: 30
                        label: page.slotLabels[index]
                        fill: page.activeSlot === modelData ? page.kit.yellow : page.kit.face
                        onClicked: {
                            if (page.activeSlot === modelData || !page.activeSlot) return
                            Model.move(page.bar, page.activeSlot, page.activeIndex, modelData, page.bar[modelData].length)
                            page.win.refresh()
                        }
                    }
                }
            }

            Row {
                spacing: 6
                Text {
                    text: "Order"
                    font: page.kit.smallFont
                    color: page.kit.secondary
                    anchors.verticalCenter: parent.verticalCenter
                }
                Raised {
                    objectName: "move-earlier"
                    look: page.kit
                    height: 30; width: 34
                    label: page.vertical ? "↑" : "←"
                    Accessible.name: "Move earlier"
                    enabled: page.activeIndex > 0
                    onClicked: {
                        Model.move(page.bar, page.activeSlot, page.activeIndex, page.activeSlot, page.activeIndex - 1)
                        page.win.refresh()
                    }
                }
                Raised {
                    objectName: "move-later"
                    look: page.kit
                    height: 30; width: 34
                    label: page.vertical ? "↓" : "→"
                    Accessible.name: "Move later"
                    enabled: page.activeSlot !== "" && page.activeIndex >= 0 && page.activeIndex < page.bar[page.activeSlot].length - 1
                    onClicked: {
                        Model.move(page.bar, page.activeSlot, page.activeIndex, page.activeSlot, page.activeIndex + 1)
                        page.win.refresh()
                    }
                }
            }

            Row {
                spacing: 8
                visible: !!page.activeGroup || page.neighborToGroup(page.activeWidget, page.activeSlot, page.activeIndex) !== ""
                Raised {
                    visible: !!page.activeGroup
                    objectName: "ungroup-widget"
                    look: page.kit
                    height: 30
                    glyph: "\ue71b"
                    label: "Ungroup (" + (page.activeGroup ?? []).map(Model.label).join(" + ") + ")"
                    fill: page.kit.pink
                    onClicked: { Model.detach(page.bar, page.activeWidget); page.win.refresh() }
                }
                Raised {
                    visible: !page.activeGroup && page.neighborToGroup(page.activeWidget, page.activeSlot, page.activeIndex) !== ""
                    objectName: "quick-group-neighbor"
                    look: page.kit
                    height: 30
                    glyph: "\ue71b"
                    label: "Group with " + Model.label(page.neighborToGroup(page.activeWidget, page.activeSlot, page.activeIndex))
                    fill: page.kit.paper
                    onClicked: {
                        const other = page.neighborToGroup(page.activeWidget, page.activeSlot, page.activeIndex)
                        if (other) {
                            Model.combine(page.bar, page.activeWidget, other)
                            page.win.refresh()
                        }
                    }
                }
            }
        }
    }
}
