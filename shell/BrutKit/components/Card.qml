import QtQuick
import "../../BrutSkin"

// An outlined card on its colored slab. Its children stack in a column.
Item {
    id: card

    required property Look look
    default property alias content: body.data
    property alias spacing: body.spacing
    property int inset: 16
    property color fill: look.paper
    property string attachEdge: ""
    property bool flushLeft: false
    property bool flushRight: false
    property bool flushTop: false
    property bool flushBottom: false
    readonly property bool connected: Skin.popupConnected && attachEdge !== ""
    readonly property bool sqTop: connected && (attachEdge === "top" || flushTop)
    readonly property bool sqBottom: connected && (attachEdge === "bottom" || flushBottom)
    readonly property bool sqLeft: connected && (attachEdge === "left" || flushLeft)
    readonly property bool sqRight: connected && (attachEdge === "right" || flushRight)
    readonly property alias backdropTarget: surfaceRect
    readonly property real radius: look.radius
    readonly property real topLeftRadius: surfaceRect.topLeftRadius
    readonly property real topRightRadius: surfaceRect.topRightRadius
    readonly property real bottomLeftRadius: surfaceRect.bottomLeftRadius
    readonly property real bottomRightRadius: surfaceRect.bottomRightRadius

    implicitHeight: body.implicitHeight + 2 * inset

    Rectangle {
        visible: !card.connected && Skin.popupOpacity >= 1
        x: card.look.shadow
        y: card.look.shadow
        width: card.width
        height: card.height
        radius: card.look.radius
        color: card.look.slab
        border.width: 2
        border.color: card.look.ink
    }

    Rectangle {
        id: surfaceRect
        anchors.fill: parent
        radius: card.look.radius
        topLeftRadius: (card.sqTop || card.sqLeft) ? 0 : card.look.radius
        topRightRadius: (card.sqTop || card.sqRight) ? 0 : card.look.radius
        bottomLeftRadius: (card.sqBottom || card.sqLeft) ? 0 : card.look.radius
        bottomRightRadius: (card.sqBottom || card.sqRight) ? 0 : card.look.radius
        color: Qt.alpha(card.fill, Skin.popupOpacity)
        border.width: 2
        border.color: card.look.ink
    }

    // Crisp accent dock strip along the attached bar/frame edge in connected mode
    Rectangle {
        objectName: "card-connect-strip"
        visible: card.connected && ["top", "bottom", "left", "right"].includes(card.attachEdge)
        color: card.look.accent
        x: card.attachEdge === "right" ? card.width - 5 : 2
        y: card.attachEdge === "bottom" ? card.height - 5 : 2
        width: (card.attachEdge === "left" || card.attachEdge === "right") ? 3 : Math.max(0, card.width - 4)
        height: (card.attachEdge === "top" || card.attachEdge === "bottom") ? 3 : Math.max(0, card.height - 4)
    }

    Column {
        id: body

        x: card.inset
        y: card.inset
        width: card.width - 2 * card.inset
    }
}
