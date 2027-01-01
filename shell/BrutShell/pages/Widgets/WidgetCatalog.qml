pragma ComponentBehavior: Bound
import QtQuick
import "../../../BrutSkin"
import "../../Model.js" as Model
import "../../../BrutKit"

WidgetCard {
    objectName: "widget-catalog-card"
    visible: page.catalogOpen

    Row {
        width: parent.width
        spacing: 12
        Column {
            width: parent.width - 396
            spacing: 2
            Text { text: "Widget catalogue"; font: page.kit.titleFont; color: page.kit.text }
            Text {
                width: parent.width; wrapMode: Text.WordWrap
                text: "Every card renders a live preview using your bar's real theme and widget options. Pick a section and click + Add."
                font: page.kit.smallFont; color: page.kit.secondary
            }
        }
        Row {
            spacing: 6
            anchors.verticalCenter: parent.verticalCenter
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Add to"
                font: page.kit.smallFont; color: page.kit.secondary
            }
            Repeater {
                model: Model.slots
                delegate: Raised {
                    required property string modelData
                    required property int index
                    look: page.kit
                    height: 32
                    label: page.slotLabels[index]
                    fill: page.catalogSlot === modelData ? page.kit.yellow : page.kit.paper
                    onClicked: page.catalogSlot = modelData
                }
            }
        }
        BrutField {
            objectName: "catalog-search"
            look: page.kit
            width: 170
            anchors.verticalCenter: parent.verticalCenter
            placeholderText: "Search widgets…"
            text: page.catalogQuery
            onTextEdited: {
                page.catalogQuery = text
                const q = text.trim().toLowerCase()
                if (q) {
                    const hit = page.placed.find(n => (Model.label(n) + " " + n + " " + Model.meta(n).desc).toLowerCase().includes(q))
                    if (hit) page.win.openWidget = hit
                }
            }
        }
    }

    // Category filter pills + Horizontal/Vertical preview toggle
    Item {
        width: parent.width
        height: Math.max(catFlow.implicitHeight, orientRow.implicitHeight)

        Flow {
            id: catFlow
            width: Math.max(160, parent.width - orientRow.width - 12)
            spacing: 8
            Repeater {
                model: page.catalogCategories
                delegate: Raised {
                    required property var modelData
                    objectName: "catalog-cat-" + modelData.id
                    look: page.kit
                    height: 30
                    label: modelData.id === "active"
                        ? (modelData.label + " (" + page.placed.length + ")")
                        : modelData.label
                    fill: page.catalogCategory === modelData.id ? page.kit.accent : page.kit.paper
                    onClicked: page.catalogCategory = modelData.id
                }
            }
        }

        Row {
            id: orientRow
            anchors.right: parent.right
            spacing: 6
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Preview"
                font: page.kit.smallFont; color: page.kit.secondary
            }
            Raised {
                objectName: "catalog-orient-horizontal"
                look: page.kit; height: 30
                label: "Horiz"
                fill: !page.catalogVertical ? page.kit.yellow : page.kit.paper
                onClicked: page.catalogVertical = false
            }
            Raised {
                objectName: "catalog-orient-vertical"
                look: page.kit; height: 30
                label: "Vert"
                fill: page.catalogVertical ? page.kit.yellow : page.kit.paper
                onClicked: page.catalogVertical = true
            }
        }
    }

    // Empty search/filter state
    Rectangle {
        visible: page.filteredCatalogWidgets.length === 0
        width: parent.width; height: 78; radius: 10
        color: page.kit.inset; border.width: 2; border.color: page.kit.ink
        Text {
            anchors.centerIn: parent
            text: "No widgets match \"" + page.catalogQuery + "\" in this category."
            font: page.kit.strongFont; color: page.kit.secondary
        }
    }

    // 2-Column Live Widget Catalogue Grid
    Grid {
        width: parent.width
        columns: 2
        columnSpacing: 12
        rowSpacing: 12

        Repeater {
            model: page.filteredCatalogWidgets
            delegate: Rectangle {
                id: catItem
                required property string modelData
                readonly property bool repeatable: Model.isRepeatable(modelData)
                readonly property int placedCount: Model.countWidget(page.bar, modelData)
                readonly property string placedKey: Model.firstWidgetKey(page.bar, modelData)
                readonly property string placedIn: Model.slots.find(s => page.bar[s].includes(placedKey)) ?? ""
                readonly property int placedIdx: placedIn ? page.bar[placedIn].indexOf(placedKey) : -1
                readonly property bool alreadyOnBar: placedCount > 0
                readonly property var info: Model.meta(modelData)

                width: Math.floor((parent.width - 12) / 2)
                height: page.catalogVertical ? 214 : 158
                radius: 12
                color: alreadyOnBar ? page.kit.inset : page.kit.paper
                border.width: alreadyOnBar ? 2.5 : 2
                border.color: page.kit.ink

                Column {
                    anchors { fill: parent; margins: 12 }
                    spacing: 9

                    // Live bar-chip preview stage
                    Rectangle {
                        width: parent.width
                        height: page.catalogVertical ? 110 : 54
                        radius: 9
                        color: page.kit.face
                        border.width: 1.5
                        border.color: page.kit.ink
                        clip: true

                        WidgetLivePreview {
                            objectName: "catalog-preview-" + catItem.modelData
                            anchors.centerIn: parent
                            widgetName: catItem.modelData
                            kit: page.kit
                            bar: page.bar
                            draft: page.win.draft
                            vertical: page.catalogVertical
                            compact: true
                        }

                        // Subtle section badge in top-right corner when placed
                        Rectangle {
                            visible: catItem.alreadyOnBar
                            anchors { top: parent.top; right: parent.right; margins: 6 }
                            height: 19; width: placedLbl.implicitWidth + 12; radius: 5
                            color: page.kit.green
                            border.width: 1; border.color: page.kit.ink
                            Text {
                                id: placedLbl
                                anchors.centerIn: parent
                                text: catItem.placedCount > 1
                                    ? (catItem.placedCount + " on bar")
                                    : ("In " + (page.slotLabels[Model.slots.indexOf(catItem.placedIn)] ?? ""))
                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                color: Skin.readable(parent.color, page.kit.onFill)
                            }
                        }
                    }

                    // Name + 1-line description
                    Column {
                        width: parent.width
                        spacing: 2
                        Text {
                            width: parent.width
                            text: Model.label(catItem.modelData)
                            font: page.kit.strongFont
                            color: page.kit.text
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text: catItem.info.desc
                            font: page.kit.smallFont
                            color: page.kit.secondary
                            elide: Text.ElideRight
                        }
                    }

                    // Action footer
                    Item {
                        width: parent.width
                        height: 30

                        Raised {
                            objectName: "catalog-add-" + catItem.modelData
                            look: page.kit
                            width: catItem.alreadyOnBar && !catItem.repeatable ? parent.width - 38 : parent.width
                            height: 30
                            glyph: catItem.alreadyOnBar && !catItem.repeatable ? "\ue713" : "\ue710"
                            glyphSize: 11
                            label: catItem.alreadyOnBar && !catItem.repeatable
                                ? "Customize options"
                                : catItem.alreadyOnBar && catItem.repeatable
                                    ? ("Add another to " + (page.slotLabels[Model.slots.indexOf(page.catalogSlot)] ?? "Center"))
                                    : ("Add to " + (page.slotLabels[Model.slots.indexOf(page.catalogSlot)] ?? "Center"))
                            fill: catItem.alreadyOnBar && !catItem.repeatable ? page.kit.yellow : page.kit.green
                            onClicked: {
                                if (catItem.alreadyOnBar && !catItem.repeatable) {
                                    page.selectWidget(catItem.placedKey)
                                    page.catalogOpen = false
                                    return
                                }
                                const nextKey = catItem.repeatable
                                    ? Model.nextWidgetKey(page.bar, catItem.modelData)
                                    : catItem.modelData
                                page.bar[page.catalogSlot].push(nextKey)
                                page.win.openWidget = nextKey
                                page.win.refresh()
                                page.catalogOpen = false
                            }
                        }

                        Raised {
                            visible: catItem.alreadyOnBar && !catItem.repeatable
                            objectName: "catalog-remove-" + catItem.modelData
                            look: page.kit
                            anchors.right: parent.right
                            width: 32; height: 30
                            label: "×"
                            fill: page.kit.coral
                            Accessible.name: "Remove " + Model.label(catItem.placedKey)
                            onClicked: page.requestRemove(catItem.placedKey, catItem.placedIn, catItem.placedIdx)
                        }
                    }
                }
            }
        }
    }
}
