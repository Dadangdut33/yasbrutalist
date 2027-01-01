pragma ComponentBehavior: Bound
import QtQuick
import "../../../BrutSkin"
import "../../Model.js" as Model

// A screen in logical pixels. Clicking places the card's center under the pointer.
Rectangle {
    id: map
    required property var tile
    signal placed(int left, int top)
    readonly property var monitor: Qt.application.screens.find(s => s.name === tile?.screen) ?? Qt.application.screens[0]
    readonly property real ratio: Math.min(440 / monitor.width, 200 / monitor.height)
    readonly property int cardWidth: Math.round(276 * (tile?.size ?? 100) / 100)
    readonly property int cardHeight: Math.round((tile?.kind === "Note" ? 184 : 132) * (tile?.size ?? 100) / 100)
    readonly property int limitX: Math.max(0, monitor.width - cardWidth)
    readonly property int limitY: Math.max(0, monitor.height - cardHeight)

    width: Math.round(monitor.width * ratio)
    height: Math.round(monitor.height * ratio)
    color: Skin.current.inset
    border.width: 2
    border.color: Skin.current.ink
    radius: 5

    Rectangle {
        x: Math.min(map.tile?.x ?? 0, map.limitX) * map.ratio
        y: Math.min(map.tile?.y ?? 0, map.limitY) * map.ratio
        width: map.cardWidth * map.ratio
        height: map.cardHeight * map.ratio
        color: Model.resolvedColor(Skin.current, map.tile?.fill, "yellow")
        border.width: 2
        border.color: Skin.current.ink
        radius: 4
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.CrossCursor
        preventStealing: true
        function place(mx, my) {
            const left = Math.round(mx / map.ratio - map.cardWidth / 2)
            const top = Math.round(my / map.ratio - map.cardHeight / 2)
            map.placed(Math.max(0, Math.min(left, map.limitX)), Math.max(0, Math.min(top, map.limitY)))
        }
        onPressed: mouse => place(mouse.x, mouse.y)
        onPositionChanged: mouse => { if (pressed) place(mouse.x, mouse.y) }
    }
}
