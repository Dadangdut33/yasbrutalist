pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../BrutSkin"

// Neo-brutalist dropdown selector shared across Settings, Widgets, and Visualizer controls.
ComboBox {
    id: combo

    required property Look look
    property var labelFormatter: v => String(v ?? "")
    property string fallbackText: ""
    property int itemHeight: 32
    property int maxPopupHeight: 248

    implicitHeight: 34
    leftPadding: 12
    rightPadding: 28

    function displayLabel(val) {
        if (val === undefined || val === null) return fallbackText
        return labelFormatter(val)
    }

    background: Rectangle {
        radius: 8
        color: combo.hovered || combo.visualFocus || combo.popup.visible ? combo.look.highlight : combo.look.face
        Behavior on color { ColorAnimation { duration: Motion.ms(90) } }
        border.width: combo.visualFocus || combo.popup.visible ? 3 : 2
        border.color: combo.look.ink
    }

    contentItem: Text {
        text: combo.currentIndex >= 0 ? combo.displayLabel(combo.model[combo.currentIndex]) : combo.fallbackText
        color: combo.enabled ? combo.look.text : combo.look.tertiary
        font: combo.look.strongFont
        horizontalAlignment: Text.AlignLeft
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    indicator: Text {
        x: combo.width - 22
        anchors.verticalCenter: parent.verticalCenter
        text: combo.popup.visible ? "\ue70e" : "\ue70d"
        font.family: combo.look.iconFont.family
        font.pixelSize: 11
        color: combo.look.text
    }

    delegate: ItemDelegate {
        id: row
        required property int index
        required property var modelData
        width: combo.width - 8
        height: combo.itemHeight
        padding: 0
        highlighted: combo.highlightedIndex === index
        contentItem: Text {
            text: combo.displayLabel(row.modelData)
            color: combo.currentIndex === row.index ? combo.look.onFill : combo.look.text
            font: combo.look.strongFont
            verticalAlignment: Text.AlignVCenter
            leftPadding: 10
            rightPadding: 10
            textFormat: Text.PlainText
            elide: Text.ElideRight
        }
        background: Rectangle {
            radius: 6
            color: combo.currentIndex === row.index ? combo.look.yellow
                : row.hovered || row.highlighted ? combo.look.highlight
                : combo.look.face
            border.width: combo.currentIndex === row.index ? 1 : 0
            border.color: combo.look.ink
        }
    }

    popup: Popup {
        y: combo.height + 4
        width: combo.width
        height: Math.min(combo.maxPopupHeight, Math.max(combo.itemHeight + 8, dropList.contentHeight + 8))
        padding: 4
        contentItem: ListView {
            id: dropList
            clip: true
            implicitHeight: contentHeight
            model: combo.popup.visible ? combo.delegateModel : null
            currentIndex: combo.highlightedIndex
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: BrutScrollBar { look: combo.look }
            SmoothWheel { flickable: dropList; step: combo.itemHeight * 3 }
        }
        background: Rectangle {
            radius: 9
            color: combo.look.paper
            border.width: 2
            border.color: combo.look.ink
        }
    }
}
