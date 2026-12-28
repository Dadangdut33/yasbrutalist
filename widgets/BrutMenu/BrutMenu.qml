pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import "../BrutSkin"
import QtQuick.Templates as T
import "../BrutKit"

// A right-click menu as an outlined card on its colored slab. The slab is inside the menu's own size, so the
// menu's window never cuts it off.
T.Menu {
    id: menu

    required property Look look
    readonly property int slab: 5
    property int maxHeight: 460

    implicitWidth: 248
    // Stated, as a window sized to the menu reads its width before it opens
    width: implicitWidth
    implicitHeight: Math.min(maxHeight, contentItem.implicitHeight + topPadding + bottomPadding)
    leftPadding: 8
    topPadding: 8
    rightPadding: 8 + slab
    bottomPadding: 8 + slab
    overlap: 6

    delegate: BrutMenuItem {
        look: menu.look
    }

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.ms(90) }
    }

    contentItem: ListView {
        id: menuList
        implicitHeight: contentHeight
        model: menu.contentModel
        currentIndex: menu.currentIndex
        spacing: 2
        clip: true
        interactive: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: BrutScrollBar { look: menu.look }
        SmoothWheel { flickable: menuList; step: 84 }
    }

    background: Item {
        Rectangle {
            x: menu.slab
            y: menu.slab
            width: parent.width - menu.slab
            height: parent.height - menu.slab
            radius: menu.look.radius
            color: menu.look.slab
            border.width: 2
            border.color: menu.look.ink
        }

        Rectangle {
            width: parent.width - menu.slab
            height: parent.height - menu.slab
            radius: menu.look.radius
            color: menu.look.paper
            border.width: 2
            border.color: menu.look.ink
        }
    }
}
