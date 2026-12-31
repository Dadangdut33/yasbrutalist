pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../BrutKit"
import "../BrutSkin"

Tumbler {
    required property Look kit
    id: wheel
    required property var values
    required property string suffix
    model: values
    visibleItemCount: 3
    wrap: true
    width: 96; height: 126
    activeFocusOnTab: true
    Accessible.name: suffix === "hr" ? "Hours" : "Minutes"
    Accessible.description: String(values[currentIndex] ?? 0)
    function step(delta) {
        if (count) currentIndex = (currentIndex + delta + count) % count
    }
    background: Rectangle {
        color: "transparent"
        Rectangle {
            anchors.centerIn: parent
            width: parent.width; height: 42; radius: 7
            color: wheel.kit.inset; border.color: wheel.visualFocus ? wheel.kit.accent : wheel.kit.ink
            border.width: 2
        }
    }
    delegate: Text {
        required property var modelData
        required property int index
        text: modelData + " " + wheel.suffix
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        font.family: "Segoe UI"; font.bold: wheel.currentIndex === index
        font.pixelSize: wheel.currentIndex === index ? 17 : 14
        color: wheel.kit.text
        opacity: Math.max(0.28, 1 - Math.abs(Tumbler.displacement) * 0.42)
        TapHandler { onTapped: wheel.currentIndex = index }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        property real remainder: 0
        onWheel: event => {
            const pixels = event.pixelDelta.y
            remainder += pixels ? pixels / 42 : event.angleDelta.y / 120
            const steps = Math.trunc(remainder)
            remainder -= steps
            if (steps) wheel.step(-steps)
            event.accepted = true
        }
    }
}
