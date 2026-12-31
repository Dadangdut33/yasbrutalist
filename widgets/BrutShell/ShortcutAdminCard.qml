pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import "../BrutKit"
import "../BrutSkin"
import "."

// Shared Neo-Brutalist confirmation card for the optional elevated shortcut helper.
// Used by both the in-Settings Popup and the automatic floating Window prompt.
Item {
    id: card

    required property Look look
    property int owner: 0
    property bool requested: false
    property string shortcut: ""
    property string actionName: ""
    property string adminApp: ""
    property bool allowIgnore: false

    readonly property bool autoClosing: visible && (active || phase === "cancelled")
    property int secondsLeft: 5
    onAutoClosingChanged: secondsLeft = 5
    Timer {
        interval: 1000; repeat: true; running: card.autoClosing
        onTriggered: if (--card.secondsLeft <= 0) card.closeRequested()
    }

    signal closeRequested
    signal ignoreRequested
    signal started

    readonly property int shadowOffset: 7
    readonly property int shortcutCount: Shell.adminKeyCount
    function formatKeyPart(part) {
        const clean = String(part ?? "").trim();
        const lower = clean.toLowerCase();
        const map = {
            win: "Win",
            meta: "Win",
            super: "Win",
            ctrl: "Ctrl",
            control: "Ctrl",
            alt: "Alt",
            shift: "Shift",
            space: "Space",
            tab: "Tab",
            enter: "Enter",
            return: "Enter",
            esc: "Esc",
            escape: "Esc",
            backspace: "Backspace",
            del: "Delete",
            delete: "Delete",
            insert: "Insert",
            home: "Home",
            end: "End",
            pageup: "PageUp",
            pagedown: "PageDown",
            up: "Up",
            down: "Down",
            left: "Left",
            right: "Right"
        };
        if (map[lower])
            return map[lower];
        if (/^f\d{1,2}$/.test(lower))
            return lower.toUpperCase();
        return clean.length === 1 ? clean.toUpperCase() : clean;
    }
    readonly property string rawShortcut: shortcut || (shortcutCount === 1 ? Shell.formatAdminShortcutCode(Shell.adminKeys) : "")
    readonly property var keycaps: rawShortcut ? rawShortcut.split("+").map(formatKeyPart).filter(Boolean) : []
    readonly property string displayShortcut: keycaps.join("+")
    readonly property string headerTitle: active
        ? "Admin helper active"
        : (review || waiting)
            ? (adminApp && !shortcut ? "UAC for admin window" : "UAC for admin shortcuts")
            : "Admin shortcut helper"
    readonly property string phase: !owner || owner !== Shell.clipboardOwner || !Shell.adminKeys ? "offline" : Shell.clipboardAdmin ? "active" : !requested ? "review" : Shell.clipboardHelperState === "idle" ? "stopped" : Shell.clipboardHelperState
    readonly property bool active: phase === "active"
    readonly property bool review: phase === "review"
    readonly property bool waiting: ["requesting", "starting", "verifying"].includes(phase)
    readonly property bool approved: active || ["starting", "verifying", "startFailed", "unconfirmed"].includes(phase)
    readonly property bool retry: !active && !waiting && !review && phase !== "offline"
    readonly property color accent: active ? look.green : waiting ? look.sky : review || phase === "cancelled" ? look.yellow : look.coral
    readonly property string heading: {
        switch (phase) {
        case "review":
            if (adminApp && !shortcut)
                return adminApp + " is running as administrator";
            return displayShortcut ? "Use " + displayShortcut + " in administrator apps?" : "Use shell shortcuts in administrator apps?";
        case "requesting":
            return "Waiting for Windows";
        case "starting":
        case "verifying":
            return shortcutCount === 1 ? "Checking the shortcut" : "Checking shortcuts";
        case "active":
            return displayShortcut ? displayShortcut + " is ready" : "Shortcuts are ready";
        case "cancelled":
            return "Request cancelled";
        case "offline":
            return "Shortcut settings changed";
        case "stopped":
            return "The helper stopped";
        default:
            return displayShortcut ? "Couldn’t confirm " + displayShortcut : "Couldn’t confirm shortcuts";
        }
    }
    readonly property string detail: {
        switch (phase) {
        case "review":
            if (adminApp && !shortcut) {
                return "Enable the optional shortcut helper for yasbrutalist so " + (displayShortcut || (shortcutCount > 1 ? "your " + shortcutCount + " intercepted shortcuts" : "your intercepted shortcut")) + (shortcutCount > 1 && !displayShortcut ? " work" : " works") + " inside this window. Windows will ask for permission first. YASB keeps its usual permissions.";
            }
            return (shortcutCount > 1 ? "Windows will ask to run a PowerShell helper as administrator. It handles your " + shortcutCount + " blocked or intercepted shortcuts in elevated apps and games. " : "Windows will ask to run a PowerShell helper as administrator. It handles only " + (displayShortcut || "your intercepted shortcut") + " in elevated apps and games. ") + "YASB keeps its usual permissions.";
        case "requesting":
            return "Look for Windows PowerShell in the User Account Control prompt. Choose Yes to continue or No to keep the helper off.";
        case "starting":
        case "verifying":
            return "Windows approved the request. Waiting for the shortcut service to confirm that it’s listening.";
        case "active":
            return (shortcutCount > 1 ? "Your blocked and intercepted shortcuts now work in games and apps running as administrator. " : (displayShortcut ? "Press " + displayShortcut + " in a game or app running as administrator. " : "Your shortcut is now active in administrator apps. ")) + "You can stop the helper in Hotkeys.";
        case "offline":
            return "Return to Hotkeys and check that your shortcut is assigned, enabled and applied.";
        case "stopped":
            return "Administrator-app shortcut support is off. Start the helper again to reconnect.";
        default:
            return Shell.clipboardHelperError;
        }
    }

    implicitWidth: 520
    implicitHeight: content.implicitHeight + 46

    function focusDismiss() {
        dismiss.forceActiveFocus();
    }

    component Keycap: Rectangle {
        required property string label
        width: caption.implicitWidth + 16
        height: 28
        radius: 6
        color: card.look.paper
        border.width: 2
        border.color: card.look.ink
        Text {
            id: caption
            anchors.centerIn: parent
            font: card.look.strongFont
            color: card.look.text
            text: parent.label
        }
    }

    // Hard offset shadow (kept behind the bordered card)
    Rectangle {
        x: card.shadowOffset
        y: card.shadowOffset
        width: parent.width
        height: parent.height
        radius: 16
        color: card.look.ink
    }

    Rectangle {
        anchors.fill: parent
        color: card.look.paper
        radius: 16
        border.width: 3
        border.color: card.look.ink

        Column {
            id: content
            x: 23
            y: 23
            width: parent.width - 46
            spacing: 15

            Rectangle {
                width: parent.width
                height: 58
                radius: 10
                color: card.accent
                border.width: 2
                border.color: card.look.ink
                Row {
                    x: 15
                    width: Math.max(80, parent.width - keycapRow.width - 38)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Text {
                        font.family: card.look.iconFont.family
                        font.pixelSize: 22
                        text: card.active ? "\ue73e" : "\uea18"
                        color: card.look.onFill
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        width: Math.max(40, parent.width - 32)
                        text: card.headerTitle
                        color: card.look.onFill
                        font: card.look.titleFont
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                Row {
                    id: keycapRow
                    anchors {
                        right: parent.right
                        rightMargin: 14
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 5
                    Repeater {
                        model: card.keycaps.length > 0 ? card.keycaps : [card.shortcutCount + " keys"]
                        delegate: Row {
                            required property string modelData
                            required property int index
                            spacing: 5
                            Text {
                                visible: parent.index > 0 && card.keycaps.length > 0
                                text: "+"
                                font: card.look.strongFont
                                color: card.look.onFill
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Keycap {
                                label: parent.modelData
                            }
                        }
                    }
                }
            }

            Column {
                width: parent.width
                spacing: 7
                Text {
                    objectName: "admin-heading"
                    width: parent.width
                    text: card.heading
                    font.family: card.look.titleFont.family
                    font.pixelSize: 22
                    font.weight: Font.Bold
                    color: card.look.text
                    wrapMode: Text.WordWrap
                    Accessible.role: Accessible.Heading
                }
                Text {
                    width: parent.width
                    text: card.detail
                    font.family: card.look.strongFont.family
                    font.pixelSize: 14
                    color: card.look.text
                    wrapMode: Text.WordWrap
                }
            }

            Rectangle {
                width: parent.width
                radius: 9
                color: card.look.inset
                border.width: 1.5
                border.color: card.look.ink
                height: info.implicitHeight + 24
                Column {
                    id: info
                    x: 14
                    y: 12
                    width: parent.width - 28
                    spacing: 7
                    Repeater {
                        model: card.review ? [["Access", "Shortcut keys only — no clipboard data or commands"], ["Duration", "Until you stop it, restart YASB or change shortcuts"]] : [["Windows approval", card.approved ? "Approved" : card.waiting ? "Waiting…" : card.phase === "cancelled" ? "Cancelled" : "Unavailable"], ["Shortcut helper", card.active ? "Active" : card.phase === "requesting" ? "Pending" : card.waiting ? "Checking…" : card.phase === "unconfirmed" ? "Unconfirmed" : "Off"]]
                        delegate: Row {
                            required property var modelData
                            width: info.width
                            spacing: 8
                            Text {
                                width: card.review ? 72 : 160
                                font: card.look.strongFont
                                text: parent.modelData[0]
                                color: card.look.text
                            }
                            Text {
                                width: parent.width - (card.review ? 80 : 168)
                                horizontalAlignment: card.review ? Text.AlignLeft : Text.AlignRight
                                font: card.look.strongFont
                                text: parent.modelData[1]
                                color: card.look.text
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }
            }

            Item {
                width: parent.width
                height: 38

                Raised {
                    id: ignoreBtn
                    objectName: "admin-ignore"
                    visible: card.allowIgnore && card.review
                    anchors {
                        left: parent.left
                        verticalCenter: parent.verticalCenter
                    }
                    look: card.look
                    height: 36
                    width: Math.max(132, implicitWidth + 14)
                    label: "Ignore for session"
                    fill: card.look.face
                    Accessible.name: "Ignore administrator shortcut prompts for this session"
                    ToolTip.visible: hovered
                    ToolTip.text: "Pause automatic prompts until YASB restarts or you resume them in Hotkeys."
                    onClicked: card.ignoreRequested()
                }

                Column {
                    visible: card.autoClosing
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Text {
                        objectName: "admin-countdown"
                        text: "Closing in " + card.secondsLeft + " s"
                        color: card.look.text; font: card.look.strongFont
                    }
                    Rectangle {
                        width: 142; height: 5; radius: 2; color: card.look.inset
                        Rectangle {
                            height: parent.height; radius: 2; width: parent.width * card.secondsLeft / 5
                            color: card.active ? card.look.green : card.look.yellow
                            Behavior on width { NumberAnimation { duration: Motion.ms(180) } }
                        }
                    }
                }
                Row {
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: 8
                    Raised {
                        id: dismiss
                        objectName: "admin-dismiss"
                        look: card.look
                        label: card.review ? (card.allowIgnore ? "Not now" : "Cancel") : card.waiting ? "Hide" : card.active ? "Done" : "Close"
                        height: 36
                        width: 88
                        fill: card.active ? card.look.green : card.look.face
                        onClicked: card.closeRequested()
                    }
                    Raised {
                        objectName: "admin-continue"
                        look: card.look
                        visible: card.review || card.retry
                        enabled: visible && !Shell.clipboardHelperBusy
                        height: 36
                        width: Math.max(110, implicitWidth + 16)
                        label: card.review ? "Continue to Windows" : "Try again"
                        fill: card.look.yellow
                        onClicked: {
                            if (!enabled || card.owner !== Shell.clipboardOwner || !Shell.adminKeys)
                                return;
                            dismiss.forceActiveFocus();
                            card.started();
                            Shell.setClipboardHelper(true);
                        }
                    }
                }
            }
        }
    }
}
