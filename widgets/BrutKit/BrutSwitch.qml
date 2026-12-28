import QtQuick
import "../BrutSkin"

Item {
    id: toggle

    required property Look look
    property bool checked: false
    readonly property bool hovered: area.containsMouse

    signal clicked

    implicitWidth: 46
    implicitHeight: 24
    Accessible.role: Accessible.CheckBox
    Accessible.checked: checked
    Accessible.onPressAction: toggle.clicked()

    Rectangle {
        x: 2
        y: 2
        width: parent.width
        height: parent.height
        radius: 8
        color: toggle.look.ink
    }

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: toggle.checked ? toggle.look.green : toggle.look.inset
        border.width: 2
        border.color: toggle.look.ink
    }

    Rectangle {
        x: toggle.checked ? parent.width - width - 4 : 4
        y: 4
        width: 16
        height: 16
        radius: 5
        color: toggle.look.paper
        border.width: 2
        border.color: toggle.look.ink

        Behavior on x {
            NumberAnimation { duration: Motion.ms(100) }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: toggle.clicked()
    }
}
