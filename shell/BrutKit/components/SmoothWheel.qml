import QtQuick
import "../../BrutSkin"

// Responsive mouse-wheel & trackpad scrolling for Flickables on Windows.
// Accumulates rapid wheel ticks onto a smooth glide target and chains scroll
// to the nearest scrollable ancestor Flickable at top/bottom boundaries (browser behavior).
WheelHandler {
    id: wheel

    required property Flickable flickable
    property real step: 118
    property real _goalY: 0
    property var _glideTarget: null

    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    orientation: Qt.Vertical

    readonly property NumberAnimation glide: NumberAnimation {
        target: wheel._glideTarget ?? wheel.flickable
        property: "contentY"
        duration: Motion.ms(95)
        easing.type: Easing.OutCubic
    }

    function canScroll(f, dy) {
        if (!f || !f.visible) return false
        const maxY = Math.max(0, (f.contentHeight ?? 0) - (f.height ?? 0))
        if (maxY <= 0.5) return false
        const cur = (glide.running && _glideTarget === f) ? _goalY : f.contentY
        if (dy < 0 && cur <= 0.5) return false
        if (dy > 0 && cur >= maxY - 0.5) return false
        return true
    }

    function resolveTarget(dy) {
        if (canScroll(flickable, dy)) return flickable
        // Walk up parent chain to find the nearest scrollable ancestor Flickable (browser scroll chaining)
        let node = flickable ? flickable.parent : null
        while (node) {
            if (node.contentHeight !== undefined && node.contentY !== undefined && node.interactive !== false) {
                if (canScroll(node, dy)) return node
            }
            node = node.parent
        }
        return null
    }

    onWheel: event => {
        if (!flickable) { event.accepted = false; return }

        const hasPixel = event.pixelDelta && event.pixelDelta.y !== 0
        const dy = hasPixel
            ? -event.pixelDelta.y * 1.35
            : -(event.angleDelta.y / 120.0) * step
        if (Math.abs(dy) < 0.01) { event.accepted = false; return }

        const target = resolveTarget(dy)
        if (!target) {
            if (glide.running) glide.stop()
            event.accepted = false
            return
        }

        const maxY = Math.max(0, target.contentHeight - target.height)
        const base = (glide.running && _glideTarget === target) ? _goalY : target.contentY
        const next = Math.max(0, Math.min(maxY, base + dy))
        if (Math.abs(next - base) < 0.5) {
            event.accepted = false
            return
        }

        if (_glideTarget !== target) {
            glide.stop()
            _glideTarget = target
        }
        _goalY = next
        if (hasPixel || Motion.speed === 0) {
            glide.stop()
            target.contentY = next
        } else {
            glide.stop()
            glide.to = next
            glide.start()
        }
        event.accepted = true
    }
}
