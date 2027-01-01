pragma ComponentBehavior: Bound
import QtQuick
import "../../../BrutKit"

Rectangle {
    required property var page
    id: box
    default property alias content: innerCol.data
    width: page.width
    implicitHeight: innerCol.implicitHeight + 32
    color: page.kit.face
    border.width: 2
    border.color: page.kit.ink
    radius: 14
    Column {
        id: innerCol
        x: 18; y: 16
        width: parent.width - 36
        spacing: 14
    }
}
