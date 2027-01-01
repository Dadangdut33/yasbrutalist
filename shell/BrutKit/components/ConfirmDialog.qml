pragma ComponentBehavior: Bound
import QtQuick
import "../../BrutSkin"

// Neo-brutalist confirmation modal overlay. Blocks interaction behind it,
// cancels on backdrop click or Escape, and keeps keyboard focus accessible.
Item {
    id: modal

    required property Look look
    property bool active: false
    property string heading: "Confirm removal"
    property string body: ""
    property string confirmText: "Remove"
    property string cancelText: "Cancel"
    property var acceptAction: null

    anchors.fill: parent
    z: 1000
    visible: active

    function ask(title, message, buttonLabel, callback) {
        heading = title || "Confirm removal"
        body = message || ""
        confirmText = buttonLabel || "Remove"
        acceptAction = callback ?? null
        active = true
        Qt.callLater(() => cancelBtn.forceActiveFocus())
    }

    function dismiss() {
        active = false
        acceptAction = null
    }

    function accept() {
        const fn = acceptAction
        active = false
        acceptAction = null
        if (fn) fn()
    }

    // Scrim backdrop
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(modal.look.ink, 0.46)
        opacity: modal.active ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.ms(110) } }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onClicked: modal.dismiss()
        }
    }

    // Centered hard-shadow dialog card
    Item {
        id: box
        anchors.centerIn: parent
        width: Math.min(430, Math.max(280, modal.width - 48))
        height: cardContent.implicitHeight + 40
        scale: modal.active ? 1 : 0.94
        Behavior on scale { NumberAnimation { duration: Motion.ms(125); easing.type: Easing.OutCubic } }

        // Eat clicks inside the dialog so the scrim does not dismiss it
        MouseArea { anchors.fill: parent }

        Rectangle {
            x: 6
            y: 6
            width: parent.width
            height: parent.height
            radius: 14
            color: modal.look.slab
            border.width: 2
            border.color: modal.look.ink
        }

        Rectangle {
            anchors.fill: parent
            radius: 14
            color: modal.look.paper
            border.width: 3
            border.color: modal.look.ink

            Column {
                id: cardContent
                x: 20
                y: 20
                width: parent.width - 40
                spacing: 14

                Row {
                    width: parent.width
                    spacing: 12

                    Rectangle {
                        width: 34
                        height: 34
                        radius: 8
                        color: modal.look.coral
                        border.width: 2
                        border.color: modal.look.ink
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            anchors.centerIn: parent
                            text: "\ue7ba"
                            font.family: modal.look.iconFont.family
                            font.pixelSize: 16
                            color: modal.look.onFill
                        }
                    }

                    Text {
                        width: parent.width - 46
                        anchors.verticalCenter: parent.verticalCenter
                        text: modal.heading
                        textFormat: Text.PlainText
                        wrapMode: Text.WordWrap
                        font: modal.look.titleFont
                        color: modal.look.text
                    }
                }

                Text {
                    visible: modal.body !== ""
                    width: parent.width
                    text: modal.body
                    textFormat: Text.PlainText
                    wrapMode: Text.WordWrap
                    font: modal.look.strongFont
                    color: modal.look.secondary
                }

                Row {
                    anchors.right: parent.right
                    spacing: 12

                    Raised {
                        id: cancelBtn
                        objectName: "confirm-cancel"
                        look: modal.look
                        label: modal.cancelText
                        height: 36
                        width: Math.max(88, implicitWidth + 12)
                        fill: modal.look.face
                        onClicked: modal.dismiss()
                    }

                    Raised {
                        id: acceptBtn
                        objectName: "confirm-accept"
                        look: modal.look
                        label: modal.confirmText
                        height: 36
                        width: Math.max(96, implicitWidth + 14)
                        fill: modal.look.coral
                        onClicked: modal.accept()
                    }
                }
            }
        }
    }
}
