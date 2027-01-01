pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../components"
import "../../BrutKit"
import "../../BrutSkin"
import ".."

// Automatic floating prompt shown on the elevated app's monitor when a blocked
// or intercepted shell shortcut is pressed while the helper is not active.
Window {
    id: win

    required property var theme
    property var display: Qt.application.screens[0]
    property string shortcut: ""
    property string actionName: ""
    property int adminPid: 0
    property string adminApp: ""
    property int owner: Shell.clipboardOwner
    property bool requested: false
    property bool _closing: false

    readonly property Look kit: Look {
        theme: win.theme
        strongFont.family: "Segoe UI"
        strongFont.pixelSize: 14
        strongFont.weight: 600
        titleFont.family: "Segoe UI"
        titleFont.pixelSize: 18
        smallFont.family: "Segoe UI"
        smallFont.pixelSize: 12
    }
    readonly property int shadowPad: 10
    readonly property int dispX: display?.virtualX ?? 0
    readonly property int dispY: display?.virtualY ?? 0
    readonly property int dispW: display?.width ?? 1280
    readonly property int dispH: display?.height ?? 720

    title: "Yasbrutalist Admin Shortcut Prompt"
    objectName: "shortcut-admin-window"
    screen: display ?? Qt.application.screens[0]
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
    color: "transparent"
    width: Math.min(520, Math.max(360, dispW - 40)) + shadowPad
    height: card.implicitHeight + shadowPad
    x: Math.max(dispX, Math.min(dispX + Math.round((dispW - width) / 2), dispX + dispW - width))
    y: Math.max(dispY, Math.min(dispY + Math.round((dispH - height) / 2), dispY + dispH - height))
    visible: false

    function present() {
        owner = Shell.clipboardOwner
        requested = false
        showNormal()
        raise()
        requestActivate()
        card.focusDismiss()
    }

    function dismiss() {
        if (_closing) return
        _closing = true
        if (adminPid > 0 && !Shell.clipboardAdmin) Shell.dismissAdminPid(adminPid)
        hide()
        if (Shell.adminWindow === win) Shell.adminWindow = null
        Qt.callLater(() => {
            try { win.destroy() } catch (_) {}
        })
    }

    function ignoreForSession() {
        Shell.ignoreAdminPrompts = true
        dismiss()
    }

    onClosing: close => {
        close.accepted = false
        dismiss()
    }

    Component.onDestruction: {
        if (Shell.adminWindow === win) Shell.adminWindow = null
    }

    Shortcut {
        sequence: "Escape"
        onActivated: win.dismiss()
    }

    ShortcutAdminCard {
        id: card
        width: win.width - win.shadowPad
        look: win.kit
        owner: win.owner
        requested: win.requested
        shortcut: win.shortcut
        actionName: win.actionName
        adminApp: win.adminApp
        allowIgnore: true
        onStarted: win.requested = true
        onCloseRequested: win.dismiss()
        onIgnoreRequested: win.ignoreForSession()
    }
}
