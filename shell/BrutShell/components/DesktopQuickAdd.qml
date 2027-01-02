pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

Column {
    id: picker
    required property Look kit
    signal selected(string kind)
    signal dismiss()
    signal browse()
    spacing: 10
    property int offset: 0
    readonly property int columns: Math.max(1, Math.min(5, Math.floor((width + 8) / 164)))
    readonly property int capacity: columns * 2
    readonly property var matches: {
        const term = query.text.trim().toLowerCase()
        return Model.desktopCatalog.filter(w => (Model.desktopLabel(w.kind) + " " + w.category).toLowerCase().includes(term))
    }
    onCapacityChanged: offset = 0
    Keys.onEscapePressed: dismiss()
    Component.onCompleted: query.forceActiveFocus()

    Row {
        width: parent.width; spacing: 10
        BrutField {
            id: query
            objectName: "desktop-quick-search"
            width: parent.width - browseButton.width - 10
            look: picker.kit
            placeholderText: "Find a widget by name or category"
            Accessible.name: placeholderText
            onTextChanged: picker.offset = 0
            onAccepted: if (picker.matches.length) picker.selected(picker.matches[picker.offset].kind)
        }
        Raised {
            id: browseButton
            objectName: "desktop-quick-browse"
            look: picker.kit; height: 34
            label: "Full gallery"; glyph: "\ue8a9"; fill: picker.kit.paper
            onClicked: picker.browse()
        }
    }
    Grid {
        width: parent.width
        columns: picker.columns
        spacing: 8
        Repeater {
            model: picker.matches.slice(picker.offset, picker.offset + picker.capacity)
            delegate: AbstractButton {
                id: choice
                required property var modelData
                objectName: "desktop-quick-" + modelData.kind
                width: Math.floor((picker.width + 8) / picker.columns) - 8
                height: 44
                hoverEnabled: true
                text: Model.desktopLabel(modelData.kind)
                Accessible.name: "Add " + text
                onClicked: picker.selected(modelData.kind)
                background: Rectangle {
                    radius: 9
                    border.width: choice.activeFocus ? 3 : 2
                    border.color: picker.kit.ink
                    color: choice.activeFocus || choice.hovered ? picker.kit.yellow : picker.kit.paper
                }
                contentItem: Item {
                    Rectangle {
                        id: badge
                        x: 7; anchors.verticalCenter: parent.verticalCenter
                        width: 30; height: 30; radius: 6
                        color: Model.resolvedColor(Skin.current, choice.modelData.tone, "accent")
                        border.width: 1; border.color: picker.kit.ink
                        IconGlyph {
                            anchors.centerIn: parent
                            glyph: choice.modelData.icon
                            font.family: picker.kit.iconFont.family; font.pixelSize: 16
                            color: Skin.chipText(badge.color)
                        }
                    }
                    Text {
                        anchors { left: badge.right; leftMargin: 8; right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                        text: choice.text
                        font: picker.kit.strongFont
                        elide: Text.ElideRight
                        color: Skin.readable(choice.background.color, picker.kit.text)
                    }
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
        }
    }
    Item {
        width: parent.width; height: 30
        visible: !picker.matches.length || picker.matches.length > picker.capacity
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: !picker.matches.length ? "No matching widgets" : (picker.offset + 1) + "–"
                + Math.min(picker.offset + picker.capacity, picker.matches.length) + " of " + picker.matches.length
            font: picker.kit.smallFont; color: picker.kit.secondary
        }
        Row {
            visible: picker.matches.length > picker.capacity
            anchors.right: parent.right; spacing: 8
            Repeater {
                model: [-1, 1]
                delegate: Raised {
                    required property int modelData
                    objectName: modelData === -1 ? "desktop-quick-back" : "desktop-quick-next"
                    look: picker.kit; height: 28; width: 40
                    glyph: modelData === -1 ? "\ue76b" : "\ue76c"
                    Accessible.name: modelData === -1 ? "Previous widgets" : "Next widgets"
                    enabled: modelData === -1 ? picker.offset > 0 : picker.offset + picker.capacity < picker.matches.length
                    fill: picker.kit.paper
                    onClicked: picker.offset += modelData * picker.capacity
                }
            }
        }
    }
}
