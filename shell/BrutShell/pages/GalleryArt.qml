pragma ComponentBehavior: Bound
import QtQuick
import "../../BrutSkin"
import "../Model.js" as Model

// Shared by the desktop, the thumbnail and the drawing window. Layer order is array order.
Item {
    id: art
    required property var frames
    required property var photos
    required property var spec
    property var slotPhotos: []
    property bool perSlotReveal: false
    property int offset: 0
    property real reveal: 1
    property int direction: 1
    readonly property var colors: Skin.current
    clip: true
    Repeater {
        model: art.frames.length
        delegate: Rectangle {
            id: slot
            required property int index
            readonly property var frame: art.frames[index]
            readonly property int count: art.photos.length
            readonly property string customSlot: art.perSlotReveal && index < art.slotPhotos.length ? String(art.slotPhotos[index] || "") : ""
            readonly property string path: customSlot ? Model.photoUrl(customSlot)
                : (count && frame ? Model.photoUrl(art.photos[(frame.photo + art.offset) % count]) : "")
            objectName: "canvas-photo-" + index
            x: Math.round((frame?.x ?? 0) * art.width / 1000)
            y: Math.round((frame?.y ?? 0) * art.height / 1000)
            width: Math.round((frame?.w ?? 0) * art.width / 1000)
            height: Math.round((frame?.h ?? 0) * art.height / 1000)
            color: path ? art.colors.inset : art.colors[["sky","pink","yellow","green"][index % 4]]
            clip: true
            Image {
                id: photo
                objectName: "canvas-image-" + slot.index
                anchors.centerIn: parent
                rotation: slot.frame?.rotation ?? 0
                readonly property var dimensions: Model.rotatedPhoto(slot.width, slot.height,
                    implicitHeight && implicitWidth ? implicitWidth / implicitHeight : 1, rotation, art.spec.fit === "contain")
                width: dimensions.width; height: dimensions.height
                source: slot.path; asynchronous: true; autoTransform: true
                sourceSize.width: Math.max(64, Math.round(Math.max(slot.width, slot.height) * 1.5))
                retainWhileLoading: true
                fillMode: art.spec.fit === "contain" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                property real slotReveal: 1
                NumberAnimation {
                    id: slotRevealAnim
                    target: photo; property: "slotReveal"
                    from: 0; to: 1; duration: Motion.ms(280); easing.type: Easing.OutCubic
                }
                onSourceChanged: {
                    if (art.perSlotReveal && (art.spec.transition || "fade") !== "none" && Motion.speed > 0) {
                        slotRevealAnim.stop()
                        slotReveal = 0
                        slotRevealAnim.start()
                    } else {
                        slotReveal = 1
                    }
                }
                readonly property real effReveal: art.perSlotReveal ? slotReveal : art.reveal
                opacity: effReveal
                scale: art.spec.transition === "zoom" ? 1.08 - 0.08 * effReveal : 1
                transform: Translate { x: art.spec.transition === "slide" ? (1 - photo.effReveal) * 28 * art.direction : 0 }
            }
            Text {
                anchors.centerIn: parent; visible: !slot.path || photo.status === Image.Error
                text: slot.path ? "?" : String((slot.frame?.photo ?? 0) + 1)
                color: slot.path ? art.colors.text : art.colors.onFill
                font.family: "Segoe UI"; font.bold: true; font.pixelSize: Math.max(10, Math.min(36, parent.height / 4))
            }
            Rectangle {
                anchors.fill: parent; color: "transparent"
                visible: !art.spec.frameless; border.color: art.colors.ink; border.width: 2
            }
        }
    }
}
