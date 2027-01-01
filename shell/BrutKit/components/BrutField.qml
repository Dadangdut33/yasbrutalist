import QtQuick
import "../../BrutSkin"
import QtQuick.Controls.Basic

TextField {
    id: field

    required property Look look

    implicitHeight: 34
    leftPadding: 14
    rightPadding: 14
    topPadding: 6
    bottomPadding: 6
    verticalAlignment: TextInput.AlignVCenter
    color: look.text
    placeholderTextColor: look.tertiary
    selectionColor: look.accent
    selectedTextColor: look.text
    font: look.strongFont

    background: Rectangle {
        radius: 8
        color: field.activeFocus ? field.look.highlight : field.look.face
        Behavior on color { ColorAnimation { duration: Motion.ms(100) } }
        border.width: field.activeFocus ? 3 : 2
        border.color: field.look.ink
    }
}
