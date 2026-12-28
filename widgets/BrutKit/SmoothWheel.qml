import QtQuick
import "../BrutSkin"

// Responsive mouse-wheel & trackpad scrolling for Flickables on Windows.
// Accumulates rapid wheel ticks onto a smooth glide target so scrolling never feels sluggish.
WheelHandler {
    id: wheel

    required property Flickable flickable
    property real step: 118
    property real _goalY: 0

    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    orientation: Qt.Vertical

    readonly property NumberAnimation glide: NumberAnimation {
        target: wheel.flickable
        property: "contentY"
        duration: Motion.ms(95)
        easing.type: Easing.OutCubic
    }

    onWheel: event => {
        if (!flickable) { event.accepted = false; return }
        const maxY = Math.max(0, flickable.contentHeight - flickable.height)
        if (maxY <= 0) { event.accepted = false; return }

        const hasPixel = event.pixelDelta && event.pixelDelta.y !== 0
        const dy = hasPixel
            ? -event.pixelDelta.y * 1.35
            : -(event.angleDelta.y / 120.0) * step

        const base = glide.running ? _goalY : flickable.contentY
        const next = Math.max(0, Math.min(maxY, base + dy))
        if (Math.abs(next - base) < 0.5 && !glide.running) {
            event.accepted = false
            return
        }

        _goalY = next
        if (hasPixel || Motion.speed === 0) {
            glide.stop()
            flickable.contentY = next
        } else {
            glide.stop()
            glide.to = next
            glide.start()
        }
        event.accepted = true
    }
}
