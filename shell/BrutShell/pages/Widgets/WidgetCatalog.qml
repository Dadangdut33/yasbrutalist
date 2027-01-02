pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../../BrutSkin"
import "../../Model.js" as Model
import "../../../BrutKit"

// Live-preview Widget Catalogue designed for the Right Workshop pane of the 2-column Bar Widgets Studio.
// Sits right alongside the sticky Live Bar Layout rail so users see widgets appear on the bar in real time.
Column {
    id: catalogRoot
    objectName: "widget-catalog-card"
    required property var page
    width: parent.width
    visible: page.catalogOpen
    spacing: 12

    // 1. Compact Search + Preview Orientation + Quick-add stay toggle
    Item {
        width: parent.width
        height: 34

        BrutField {
            objectName: "catalog-search"
            look: page.kit
            anchors { left: parent.left; right: previewControls.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            placeholderText: "Search " + page.allCatalogWidgets.length + " widgets…"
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

        Row {
            id: previewControls
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 6

            // Horizontal bar chip preview icon button
            AbstractButton {
                id: horizBtn
                objectName: "catalog-orient-horizontal"
                width: 32; height: 32; padding: 0
                activeFocusOnTab: true
                Accessible.name: "Horizontal chip preview"
                ToolTip.visible: hovered; ToolTip.text: "Horizontal chip preview"; ToolTip.delay: 250
                onClicked: page.catalogVertical = false
                background: Item {
                    Rectangle { x: 3; y: 3; width: parent.width; height: parent.height; radius: 8; color: page.kit.ink }
                    Rectangle {
                        x: horizBtn.down ? 2 : horizBtn.hovered ? -1 : 0
                        y: x
                        width: parent.width; height: parent.height; radius: 8
                        color: horizBtn.hovered ? page.kit.highlight : (!page.catalogVertical ? page.kit.yellow : page.kit.paper)
                        border.width: horizBtn.activeFocus ? 3 : 2; border.color: page.kit.ink
                    }
                }
                contentItem: Item {
                    id: horizContent
                    readonly property color fg: horizBtn.hovered || page.catalogVertical
                        ? page.kit.text : Skin.readable(page.kit.yellow, page.kit.onFill)
                    Rectangle {
                        anchors.centerIn: parent
                        width: 18; height: 10; radius: 3
                        color: "transparent"
                        border.width: 1.5; border.color: horizContent.fg
                        Row {
                            anchors.centerIn: parent; spacing: 2
                            Rectangle { width: 4; height: 4; radius: 1; color: horizContent.fg }
                            Rectangle { width: 4; height: 4; radius: 1; color: horizContent.fg }
                            Rectangle { width: 2; height: 4; radius: 1; color: horizContent.fg }
                        }
                    }
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }

            // Vertical bar chip preview icon button
            AbstractButton {
                id: vertBtn
                objectName: "catalog-orient-vertical"
                width: 32; height: 32; padding: 0
                activeFocusOnTab: true
                Accessible.name: "Vertical chip preview"
                ToolTip.visible: hovered; ToolTip.text: "Vertical chip preview"; ToolTip.delay: 250
                onClicked: page.catalogVertical = true
                background: Item {
                    Rectangle { x: 3; y: 3; width: parent.width; height: parent.height; radius: 8; color: page.kit.ink }
                    Rectangle {
                        x: vertBtn.down ? 2 : vertBtn.hovered ? -1 : 0
                        y: x
                        width: parent.width; height: parent.height; radius: 8
                        color: vertBtn.hovered ? page.kit.highlight : (page.catalogVertical ? page.kit.yellow : page.kit.paper)
                        border.width: vertBtn.activeFocus ? 3 : 2; border.color: page.kit.ink
                    }
                }
                contentItem: Item {
                    id: vertContent
                    readonly property color fg: vertBtn.hovered || !page.catalogVertical
                        ? page.kit.text : Skin.readable(page.kit.yellow, page.kit.onFill)
                    Rectangle {
                        anchors.centerIn: parent
                        width: 10; height: 18; radius: 3
                        color: "transparent"
                        border.width: 1.5; border.color: vertContent.fg
                        Column {
                            anchors.centerIn: parent; spacing: 2
                            Rectangle { width: 4; height: 4; radius: 1; color: vertContent.fg }
                            Rectangle { width: 4; height: 4; radius: 1; color: vertContent.fg }
                            Rectangle { width: 4; height: 2; radius: 1; color: vertContent.fg }
                        }
                    }
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }

            // Multi-add toggle icon button
            Raised {
                objectName: "catalog-stay-toggle"
                look: page.kit; width: 32; height: 32
                glyph: "\uecc8"
                glyphSize: 14
                fill: page.stayInCatalog ? page.kit.green : page.kit.paper
                Accessible.name: "Multi-add mode (stay in catalogue after adding)"
                ToolTip.visible: hovered
                ToolTip.text: page.stayInCatalog ? "Multi-add ON: stay in catalogue after adding" : "Multi-add OFF: jump straight to Customize after adding"
                ToolTip.delay: 250
                onClicked: page.stayInCatalog = !page.stayInCatalog
            }
        }
    }

    // 2. Target section picker ("Add to: Left / Center / Right") + Category filter strip
    Rectangle {
        width: parent.width
        height: filterCol.implicitHeight + 16
        radius: 10
        color: page.kit.inset
        border.width: 2; border.color: page.kit.ink

        Column {
            id: filterCol
            x: 10; y: 8
            width: parent.width - 20
            spacing: 8

            Item {
                width: parent.width
                height: 28

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "ADD TO:"
                        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.7
                        color: page.kit.secondary
                    }
                    Repeater {
                        model: Model.slots
                        delegate: Raised {
                            required property string modelData
                            required property int index
                            objectName: "catalog-slot-" + modelData
                            look: page.kit
                            height: 26
                            label: page.slotLabels[index]
                            fill: page.catalogSlot === modelData ? [page.kit.yellow, page.kit.pink, page.kit.accent][index] : page.kit.paper
                            onClicked: page.catalogSlot = modelData
                        }
                    }
                }

                Text {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: page.filteredCatalogWidgets.length + " shown"
                    font: page.kit.smallFont
                    color: page.kit.secondary
                }
            }

            Flow {
                width: parent.width
                spacing: 6
                Repeater {
                    model: page.catalogCategories
                    delegate: Raised {
                        required property var modelData
                        objectName: "catalog-cat-" + modelData.id
                        look: page.kit
                        height: 26
                        label: modelData.id === "active"
                            ? (modelData.label + " (" + page.placed.length + ")")
                            : modelData.label
                        fill: page.catalogCategory === modelData.id ? page.kit.accent : page.kit.paper
                        onClicked: page.catalogCategory = modelData.id
                    }
                }
            }
        }
    }

    // 3. Empty search/filter state
    Rectangle {
        visible: page.filteredCatalogWidgets.length === 0
        width: parent.width; height: 84; radius: 10
        color: page.kit.inset; border.width: 2; border.color: page.kit.ink
        Column {
            anchors.centerIn: parent; spacing: 6
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "No widgets match \"" + page.catalogQuery + "\" in this category."
                font: page.kit.strongFont; color: page.kit.secondary
            }
            Raised {
                visible: page.catalogQuery !== "" || page.catalogCategory !== "all"
                anchors.horizontalCenter: parent.horizontalCenter
                look: page.kit; height: 26; label: "Clear filters"
                onClicked: { page.catalogQuery = ""; page.catalogCategory = "all" }
            }
        }
    }

    // 4. Responsive 2/3-Column Live-Preview Widget Catalogue Grid
    Grid {
        id: catGrid
        width: Math.max(200, parent.width)
        columns: width >= 740 ? 3 : width >= 420 ? 2 : 1
        columnSpacing: 10
        rowSpacing: 10
        readonly property real cellW: Math.max(180, Math.floor((width - columnSpacing * (columns - 1)) / columns))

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
                readonly property string targetSlotLabel: page.slotLabels[Model.slots.indexOf(page.catalogSlot)] ?? "Center"

                width: catGrid.cellW
                height: page.catalogVertical ? 204 : 150
                radius: 11
                color: alreadyOnBar ? page.kit.inset : page.kit.paper
                opacity: page.dragFromCatalog && page.dragWidget === modelData ? 0.52 : 1.0
                border.width: alreadyOnBar ? 2.5 : 2
                border.color: page.kit.ink

                Column {
                    x: 10; y: 10
                    width: Math.max(120, parent.width - 20)
                    spacing: 7

                    // Live bar-chip preview stage (draggable directly onto the bar lanes on the left!)
                    Rectangle {
                        id: previewStage
                        width: parent.width
                        height: page.catalogVertical ? 104 : 50
                        radius: 8
                        color: catDragArea.containsMouse ? page.kit.highlight : page.kit.face
                        border.width: 1.5
                        border.color: page.kit.ink
                        clip: true
                        Behavior on color { ColorAnimation { duration: Motion.ms(90) } }

                        WidgetLivePreview {
                            id: chipPrev
                            objectName: "catalog-preview-" + catItem.modelData
                            anchors.centerIn: parent
                            widgetName: catItem.modelData
                            kit: page.kit
                            bar: page.bar
                            draft: page.win.draft
                            vertical: page.catalogVertical
                            compact: true
                            scale: width > previewStage.width - 10 ? (previewStage.width - 10) / width : 1
                        }

                        // Subtle drag grip cue in top-left corner
                        Text {
                            anchors { top: parent.top; left: parent.left; margins: 5 }
                            text: "⠿"
                            font.pixelSize: 12
                            color: page.kit.secondary
                            opacity: catDragArea.containsMouse ? 0.95 : 0.42
                        }

                        // Placed section tag in top-right corner
                        Rectangle {
                            visible: catItem.alreadyOnBar
                            anchors { top: parent.top; right: parent.right; margins: 5 }
                            height: 18; width: placedLbl.implicitWidth + 10; radius: 5
                            color: page.kit.green
                            border.width: 1; border.color: page.kit.ink
                            Text {
                                id: placedLbl
                                anchors.centerIn: parent
                                text: catItem.placedCount > 1
                                    ? (catItem.placedCount + " on bar")
                                    : (page.slotLabels[Model.slots.indexOf(catItem.placedIn)] ?? "On bar")
                                font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                                color: Skin.readable(parent.color, page.kit.onFill)
                            }
                        }

                        MouseArea {
                            id: catDragArea
                            objectName: "catalog-drag-" + catItem.modelData
                            anchors.fill: parent
                            hoverEnabled: true
                            preventStealing: true
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            ToolTip.visible: containsMouse && !pressed
                            ToolTip.text: catItem.alreadyOnBar && !catItem.repeatable
                                ? "Drag onto a bar section to move, or click to customize"
                                : "Drag onto a bar section on the left to add"
                            ToolTip.delay: 350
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
                                    page.startCatalogDrag(catItem.modelData, catDragArea, mouse.x, mouse.y)
                                }
                                if (dragged) page.updateDrop(catDragArea, mouse.x, mouse.y)
                            }
                            onCanceled: {
                                if (dragged) page.cancelDrag()
                                dragged = false
                            }
                            onReleased: {
                                if (dragged) page.finishDrag()
                                else if (catItem.alreadyOnBar && !catItem.repeatable) page.selectWidget(catItem.placedKey)
                                dragged = false
                            }
                        }
                    }

                    // Name + 1-line description
                    Column {
                        width: parent.width
                        spacing: 1
                        Text {
                            width: parent.width
                            text: Model.label(catItem.modelData)
                            font.family: "Segoe UI"; font.pixelSize: 13; font.weight: Font.Bold
                            color: page.kit.text
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text: catItem.info.desc
                            font.family: "Segoe UI"; font.pixelSize: 11
                            color: page.kit.secondary
                            elide: Text.ElideRight
                        }
                    }

                    // Action footer
                    Item {
                        width: parent.width
                        height: 28

                        Raised {
                            objectName: "catalog-add-" + catItem.modelData
                            look: page.kit
                            width: (catItem.alreadyOnBar && !catItem.repeatable) || (catItem.alreadyOnBar && catItem.repeatable)
                                ? parent.width - 34 : parent.width
                            height: 28
                            glyph: catItem.alreadyOnBar && !catItem.repeatable ? "\ue70f" : "\ue710"
                            glyphSize: 11
                            label: catItem.alreadyOnBar && !catItem.repeatable
                                ? "Customize"
                                : catItem.alreadyOnBar && catItem.repeatable
                                    ? ("Add to " + catItem.targetSlotLabel)
                                    : ("Add to " + catItem.targetSlotLabel)
                            fill: catItem.alreadyOnBar && !catItem.repeatable ? page.kit.yellow : page.kit.green
                            onClicked: {
                                if (catItem.alreadyOnBar && !catItem.repeatable) {
                                    page.selectWidget(catItem.placedKey)
                                    return
                                }
                                page.addFromCatalog(catItem.modelData)
                            }
                        }

                        // Quick remove for placed non-repeatable widgets
                        Raised {
                            visible: catItem.alreadyOnBar && !catItem.repeatable
                            objectName: "catalog-remove-" + catItem.modelData
                            look: page.kit
                            anchors.right: parent.right
                            width: 28; height: 28
                            label: "×"
                            fill: page.kit.coral
                            Accessible.name: "Remove " + Model.label(catItem.placedKey)
                            onClicked: page.requestRemove(catItem.placedKey, catItem.placedIn, catItem.placedIdx)
                        }

                        // Quick edit first copy for placed repeatable widgets (e.g., Divider)
                        Raised {
                            visible: catItem.alreadyOnBar && catItem.repeatable
                            look: page.kit
                            anchors.right: parent.right
                            width: 28; height: 28
                            glyph: "\ue70f"; glyphSize: 11
                            fill: page.kit.yellow
                            Accessible.name: "Customize " + Model.label(catItem.placedKey)
                            onClicked: page.selectWidget(catItem.placedKey)
                        }
                    }
                }
            }
        }
    }
}
