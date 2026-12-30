pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import "../BrutKit"
import "../BrutSkin"
import "."

Popup {
    id: dialog
    required property Look look
    property int owner: 0
    property bool requested: false
    readonly property string phase: !owner || owner !== Shell.clipboardOwner ? "offline"
        : Shell.clipboardAdmin ? "active"
        : !requested ? "review"
        : Shell.clipboardHelperState === "idle" ? "stopped" : Shell.clipboardHelperState
    readonly property bool active: phase === "active"
    readonly property bool review: phase === "review"
    readonly property bool waiting: ["requesting", "starting", "verifying"].includes(phase)
    readonly property bool approved: active || ["starting", "verifying", "startFailed", "unconfirmed"].includes(phase)
    readonly property bool retry: !active && !waiting && !review && phase !== "offline"
    readonly property color accent: active ? look.green : waiting ? look.sky
        : review || phase === "cancelled" ? look.yellow : look.coral
    readonly property string heading: {
        switch (phase) {
        case "review": return "Use Win+V in administrator apps?"
        case "requesting": return "Waiting for Windows"
        case "starting": case "verifying": return "Checking the shortcut"
        case "active": return "Win+V is ready"
        case "cancelled": return "Request cancelled"
        case "offline": return "Shortcut settings changed"
        case "stopped": return "The helper stopped"
        default: return "Couldn’t confirm Win+V"
        }
    }
    readonly property string detail: {
        switch (phase) {
        case "review": return "Windows will ask to run a PowerShell helper as administrator. It handles only Win+V in elevated apps and games. YASB keeps its usual permissions."
        case "requesting": return "Look for Windows PowerShell in the User Account Control prompt. Choose Yes to continue or No to keep the helper off."
        case "starting": case "verifying": return "Windows approved the request. Waiting for the shortcut service to confirm that it’s listening."
        case "active": return "Press Win+V in a game or app running as administrator to open Clipboard+. You can stop the helper here in Hotkeys."
        case "offline": return "Return to Hotkeys and check that Win+V is assigned to Clipboard+ and blocked for Windows."
        case "stopped": return "Win+V is no longer active in administrator apps. Start the helper again to reconnect."
        default: return Shell.clipboardHelperError
        }
    }

    parent: Overlay.overlay
    anchors.centerIn: parent
    width: Math.min(474, parent ? parent.width - 40 : 474)
    height: content.implicitHeight + 46
    padding: 23
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape
    Overlay.modal: Rectangle { color: "#88000000" }
    onAboutToShow: {
        owner = Shell.clipboardOwner
        requested = false
    }
    onOpened: dismiss.forceActiveFocus()
    enter: Transition {
        NumberAnimation { property: "scale"; from: 0.95; to: 1; duration: Motion.ms(130); easing.type: Easing.OutCubic }
    }
    background: Rectangle {
        color: dialog.look.paper
        radius: 16
        border.width: 3
        border.color: dialog.look.ink
        Rectangle {
            anchors.fill: parent
            transform: Translate { x: 7; y: 7 }
            z: -1
            radius: parent.radius
            color: dialog.look.ink
        }
    }

    component Keycap: Rectangle {
        required property string label
        width: caption.implicitWidth + 18
        height: 30
        radius: 6
        color: dialog.look.paper
        border.width: 2
        border.color: dialog.look.ink
        Text {
            id: caption
            anchors.centerIn: parent
            font: dialog.look.strongFont
            color: dialog.look.text
            text: parent.label
        }
    }

    contentItem: Column {
        id: content
        spacing: 15
        Rectangle {
            width: parent.width
            height: 58
            radius: 10
            color: dialog.accent
            border.width: 2
            border.color: dialog.look.ink
            Row {
                x: 15
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Text {
                    font.family: dialog.look.iconFont.family
                    font.pixelSize: 23
                    text: dialog.active ? "\ue73e" : "\uea18"
                    color: dialog.look.onFill
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: "Clipboard+"
                    color: dialog.look.onFill
                    font: dialog.look.titleFont
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            Row {
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                spacing: 6
                Keycap { label: "Win" }
                Text {
                    text: "+"
                    font: dialog.look.titleFont
                    color: dialog.look.onFill
                    anchors.verticalCenter: parent.verticalCenter
                }
                Keycap { label: "V" }
            }
        }
        Column {
            width: parent.width
            spacing: 7
            Text {
                objectName: "admin-heading"
                width: parent.width
                text: dialog.heading
                font.family: dialog.look.titleFont.family
                font.pixelSize: 23
                font.weight: Font.Bold
                color: dialog.look.text
                wrapMode: Text.WordWrap
                Accessible.role: Accessible.Heading
            }
            Text {
                width: parent.width
                text: dialog.detail
                font.family: dialog.look.strongFont.family
                font.pixelSize: 14
                color: dialog.look.text
                wrapMode: Text.WordWrap
            }
        }
        Rectangle {
            width: parent.width
            radius: 9
            color: dialog.look.inset
            height: info.implicitHeight + 24
            Column {
                id: info
                x: 14; y: 12
                width: parent.width - 28
                spacing: 7
                Repeater {
                    model: dialog.review ? [
                        ["Access", "No clipboard contents or custom commands"],
                        ["Duration", "Until you stop it, restart YASB or change shortcuts"]
                    ] : [
                        ["Windows approval", dialog.approved ? "Approved" : dialog.waiting ? "Waiting…" :
                            dialog.phase === "cancelled" ? "Cancelled" : "Unavailable"],
                        ["Win+V helper", dialog.active ? "Active" : dialog.phase === "requesting" ? "Pending" :
                            dialog.waiting ? "Checking…" : dialog.phase === "unconfirmed" ? "Unconfirmed" : "Off"]
                    ]
                    delegate: Row {
                        required property var modelData
                        width: info.width
                        spacing: 8
                        Text {
                            width: dialog.review ? 70 : 160
                            font: dialog.look.strongFont
                            text: parent.modelData[0]
                            color: dialog.look.text
                        }
                        Text {
                            width: parent.width - (dialog.review ? 78 : 168)
                            horizontalAlignment: dialog.review ? Text.AlignLeft : Text.AlignRight
                            font: dialog.look.strongFont
                            text: parent.modelData[1]
                            color: dialog.look.text
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }
        }
        Row {
            anchors.right: parent.right
            spacing: 10
            Raised {
                id: dismiss
                objectName: "admin-dismiss"
                look: dialog.look
                label: dialog.review ? "Cancel" : dialog.waiting ? "Hide" : dialog.active ? "Done" : "Close"
                height: 36; width: 96
                fill: dialog.active ? dialog.look.green : dialog.look.face
                onClicked: dialog.close()
            }
            Raised {
                objectName: "admin-continue"
                look: dialog.look
                visible: dialog.review || dialog.retry
                enabled: visible && !Shell.clipboardHelperBusy
                height: 36; width: implicitWidth + 16
                label: dialog.review ? "Continue to Windows" : "Try again"
                fill: dialog.look.yellow
                onClicked: {
                    if (!enabled || dialog.owner !== Shell.clipboardOwner) return
                    dismiss.forceActiveFocus()
                    dialog.requested = true
                    Shell.setClipboardHelper(true)
                }
            }
        }
    }
}
