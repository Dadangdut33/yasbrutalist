import QtQuick
import "../../BrutSkin"

// High-contrast neo-brutalist toggle switch with unmistakable ON / OFF / disabled states in both Paper & Night.
Item {
    id: toggle

    required property Look look
    property bool checked: false
    readonly property bool hovered: area.containsMouse

    signal clicked

    implicitWidth: 48
    implicitHeight: 26
    opacity: enabled ? 1.0 : 0.42
    Accessible.role: Accessible.CheckBox
    Accessible.checked: checked
    Accessible.onPressAction: if (toggle.enabled) toggle.clicked()

    // Offset ink shadow
    Rectangle {
        x: 2
        y: 2
        width: parent.width
        height: parent.height
        radius: 9
        color: toggle.look.ink
    }

    // Track (clearly distinct from card background even when OFF in dark themes)
    Rectangle {
        anchors.fill: parent
        radius: 9
        color: toggle.checked
            ? toggle.look.green
            : (Skin.isDark ? Qt.lighter(toggle.look.face, 1.15) : "#DDD2C4")
        border.width: 2
        border.color: toggle.look.ink

        Behavior on color { ColorAnimation { duration: Motion.ms(100) } }

        // ON check indicator on the left side of the track
        Text {
            visible: toggle.checked
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            text: "\ue73e"
            font.family: toggle.look.iconFont.family
            font.pixelSize: 10
            font.weight: Font.Black
            color: toggle.look.onFill
        }

        // OFF hollow ring indicator on the right side of the track
        Rectangle {
            visible: !toggle.checked
            anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter }
            width: 8; height: 8; radius: 4
            color: "transparent"
            border.width: 1.8
            border.color: Skin.isDark ? Qt.alpha(toggle.look.text, 0.55) : Qt.alpha(toggle.look.ink, 0.55)
        }
    }

    // High-contrast thumb knob (always legible against both light & dark OFF tracks)
    Rectangle {
        x: toggle.checked ? parent.width - width - 4 : 4
        y: 4
        width: 18
        height: 18
        radius: 6
        color: toggle.checked
            ? "#FFFAF3"
            : (Skin.isDark ? "#DDD6E6" : "#FFFAF3")
        border.width: 2
        border.color: toggle.look.ink

        Behavior on x {
            NumberAnimation { duration: Motion.ms(100); easing.type: Easing.OutCubic }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: toggle.enabled
        hoverEnabled: true
        cursorShape: toggle.enabled ? Qt.PointingHandCursor : Qt.ForbiddenCursor
        onClicked: toggle.clicked()
    }
}
