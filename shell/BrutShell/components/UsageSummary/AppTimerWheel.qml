pragma ComponentBehavior: Bound
import QtQuick
import "../../../BrutKit"
import "../../../BrutSkin"

FocusScope {
    id: wheel
    required property Look kit
    required property var values
    required property string suffix
    readonly property int count: values.length
    readonly property real rowHeight: height / 3
    // Keep the position continuous across midnight. Only the displayed value
    // wraps, so reversing direction never animates through the whole list.
    property real position: 0
    property int targetIndex: 0
    readonly property int currentIndex: wrap(pointer.dragging || settling.running ? Math.round(position) : targetIndex)
    width: 96; height: 126
    clip: true
    activeFocusOnTab: true
    Accessible.role: Accessible.SpinBox
    Accessible.name: suffix === "hr" ? "Hours" : "Minutes"
    Accessible.description: String(values[currentIndex] ?? 0)
    Accessible.onIncreaseAction: step(1)
    Accessible.onDecreaseAction: step(-1)
    Keys.onUpPressed: step(-1)
    Keys.onDownPressed: step(1)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
            reset(event.key === Qt.Key_Home ? 0 : count - 1)
            event.accepted = true
        }
    }

    function wrap(n) { return ((n % count) + count) % count }
    function reset(index) {
        snap.stop()
        settling.stop()
        targetIndex = index
        position = index
    }
    function step(by) { select(targetIndex + by) }
    function select(index) {
        settling.stop()
        snap.stop()
        targetIndex = index
        if (!Motion.ms(130) || Math.abs(position - index) < 0.001) {
            position = index
            return
        }
        snap.from = position
        snap.to = index
        snap.start()
    }

    NumberAnimation {
        id: snap
        target: wheel; property: "position"
        duration: Motion.ms(130); easing.type: Easing.OutCubic
    }
    Timer {
        id: settling
        interval: 100
        onTriggered: wheel.select(Math.round(wheel.position))
    }

    Rectangle {
        anchors.centerIn: parent
        width: parent.width; height: wheel.rowHeight; radius: 7
        color: wheel.kit.inset
        border.color: wheel.activeFocus ? wheel.kit.accent : wheel.kit.ink
        border.width: 2
    }
    Repeater {
        model: 5
        Text {
            required property int index
            readonly property int valueIndex: Math.floor(wheel.position) + index - 2
            readonly property real offset: valueIndex - wheel.position
            readonly property real emphasis: Math.max(0, 1 - Math.abs(offset))
            width: wheel.width; height: wheel.rowHeight
            y: (1 + offset) * wheel.rowHeight
            text: wheel.values[wheel.wrap(valueIndex)] + " " + wheel.suffix
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            font.family: "Segoe UI"; font.weight: Font.Bold; font.pixelSize: 17
            scale: 0.82 + 0.18 * emphasis
            color: wheel.kit.text
            opacity: Math.max(0, 1 - Math.abs(offset) * 0.55)
        }
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        preventStealing: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property real startY
        property real startPosition
        property bool dragging: false
        onPressed: mouse => {
            wheel.forceActiveFocus()
            snap.stop()
            settling.stop()
            startY = mouse.y
            startPosition = wheel.position
            dragging = false
        }
        onPositionChanged: mouse => {
            if (!pressed) return
            const dy = startY - mouse.y
            if (Math.abs(dy) >= 4) dragging = true
            if (dragging) wheel.position = startPosition + dy / wheel.rowHeight
        }
        onReleased: mouse => {
            const row = dragging ? 0 : Math.floor(mouse.y / wheel.rowHeight) - 1
            wheel.select(Math.round(wheel.position) + row)
            dragging = false
        }
        onCanceled: { wheel.select(Math.round(wheel.position)); dragging = false }
        onWheel: event => {
            event.accepted = true
            if (pressed) return
            const pixels = event.pixelDelta.y
            const turns = event.angleDelta.y / 120
            if (!pixels && Number.isInteger(turns)) {
                if (turns) wheel.step(-turns)
            } else {
                snap.stop()
                settling.restart()
                wheel.position -= pixels ? pixels / wheel.rowHeight : turns
                wheel.targetIndex = Math.round(wheel.position)
            }
        }
    }
}
