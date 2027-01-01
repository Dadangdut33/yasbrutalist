pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../components"
import "../../../BrutKit"
import "../../../BrutSkin"
import "../.."

Popup {
    id: dialog
    required property Look look
    property int owner: 0
    property bool requested: false
    property bool _holdsLock: false

    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(520, parent ? parent.width - 40 : 520)
    height: card.implicitHeight
    padding: 0
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape
    Overlay.modal: Rectangle { color: "#88000000" }
    background: null

    onAboutToShow: {
        owner = Shell.clipboardOwner
        requested = false
        if (!_holdsLock) {
            _holdsLock = true
            Shell.adminPromptOpen = true
        }
    }
    onOpened: card.focusDismiss()
    onClosed: {
        if (_holdsLock) {
            _holdsLock = false
            Shell.adminPromptOpen = false
        }
    }
    Component.onDestruction: {
        if (_holdsLock) {
            _holdsLock = false
            Shell.adminPromptOpen = false
        }
    }
    enter: Transition {
        NumberAnimation { property: "scale"; from: 0.95; to: 1; duration: Motion.ms(130); easing.type: Easing.OutCubic }
    }

    contentItem: ShortcutAdminCard {
        id: card
        look: dialog.look
        owner: dialog.owner
        requested: dialog.requested
        allowIgnore: false
        onStarted: dialog.requested = true
        onCloseRequested: dialog.close()
    }
}
