pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import Yasb
import Yasb.Themes
import "../../BrutKit"
import "../../BrutSkin"

// Full-screen neo-brutalist power dialog shared by the PowerMenu bar widget
// and Control Center's power button.
Window {
    id: window
    objectName: "power-menu-overlay"

    required property Theme theme
    required property rect area
    property QtObject backdropBar: null
    property var buttons: [
        { action: "lock", label: qsTr("Lock") },
        { action: "signout", label: qsTr("Sign out") },
        { action: "sleep", label: qsTr("Sleep") },
        { action: "restart", label: qsTr("Restart") },
        { action: "shutdown", label: qsTr("Shut down") }
    ]
    property bool showUser: true
    property int avatarSize: 96
    property bool showUptime: true
    property real dim: 0.55
    property int animationDuration: Motion.ms(200)
    property var popupIcons: ({
        user: "\ue77b",
        lock: "\ue72e",
        signout: "\uf3b1",
        sleep: "\ue708",
        hibernate: "\ue823",
        restart: "\ue777",
        shutdown: "\ue7e8",
        forceRestart: "\ue777",
        forceShutdown: "\ue7e8"
    })
    property font userNameFont
    userNameFont.family: theme.popup.font.family
    userNameFont.pixelSize: 32
    userNameFont.weight: 600
    property font emailFont
    emailFont.family: theme.popup.font.family
    emailFont.pixelSize: 13
    emailFont.weight: 600
    property font accountTypeFont
    accountTypeFont.family: theme.popup.font.family
    accountTypeFont.pixelSize: 11
    accountTypeFont.weight: 600
    property font buttonFont
    buttonFont.family: theme.popup.font.family
    buttonFont.pixelSize: 13
    buttonFont.weight: 600
    property font uptimeFont
    uptimeFont.family: theme.popup.font.family
    uptimeFont.pixelSize: 12

    signal closed()

    readonly property Look look: Look { theme: window.theme }
    property real reveal: 0
    // Action to run once the overlay has faded out, "" to only close.
    property string pending: ""
    property bool opening: true
    property bool _closedEmitted: false

    // force_restart reads popupIcons.forceRestart
    function buttonIcon(action) {
        const key = String(action || "").replace(/_(\w)/g, (_, letter) => letter.toUpperCase())
        return popupIcons?.[key] ?? ""
    }

    function uptimeText(seconds) {
        const s = Math.max(0, Math.floor(seconds || 0))
        const days = Math.floor(s / 86400)
        const hours = Math.floor(s % 86400 / 3600)
        const minutes = Math.floor(s % 3600 / 60)
        if (days > 0) return qsTr("Up %1 d %2 h").arg(days).arg(hours)
        if (hours > 0) return qsTr("Up %1 h %2 min").arg(hours).arg(minutes)
        return qsTr("Up %1 min").arg(minutes)
    }

    function dismiss(action) {
        if (fadeOut.running) return
        pending = String(action || "")
        fadeIn.stop()
        if (animationDuration <= 0) {
            reveal = 0
            const runAction = pending
            close()
            if (runAction) power.run(runAction)
            return
        }
        fadeOut.start()
    }

    title: "Power menu"
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    color: "transparent"
    x: area.x
    y: area.y
    width: area.width
    height: area.height

    Component.onCompleted: {
        power.refresh()
        visible = true
        raise()
        requestActivate()
        openGuard.restart()
        if (animationDuration <= 0) reveal = 1
        else fadeIn.start()
    }

    Timer {
        id: openGuard
        interval: 160
        repeat: false
        onTriggered: window.opening = false
    }

    onActiveChanged: {
        if (!active && !opening)
            dismiss("")
    }

    onVisibleChanged: {
        if (visible) return
        if (!_closedEmitted) {
            _closedEmitted = true
            closed()
        }
        destroy()
    }

    PowerSession { id: power }
    User { id: user }

    NumberAnimation {
        id: fadeIn
        target: window
        property: "reveal"
        to: 1
        duration: window.animationDuration
        easing.type: Easing.OutCubic
    }

    SequentialAnimation {
        id: fadeOut
        NumberAnimation {
            target: window
            property: "reveal"
            to: 0
            duration: window.animationDuration
            easing.type: Easing.InCubic
        }
        ScriptAction {
            script: {
                const action = window.pending
                window.close()
                if (action) power.run(action)
            }
        }
    }

    Loader {
        active: !!window.backdropBar
        sourceComponent: Backdrop {
            bar: window.backdropBar
            item: shade
        }
    }

    Rectangle {
        id: shade
        anchors.fill: parent
        color: Qt.alpha("#000000", window.dim)
        opacity: window.reveal
    }

    MouseArea {
        objectName: "power-menu-scrim"
        anchors.fill: parent
        onClicked: window.dismiss("")
    }

    FocusScope {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: window.dismiss("")

        Column {
            anchors.centerIn: parent
            spacing: 26
            opacity: window.reveal
            scale: 0.92 + 0.08 * window.reveal

            Card {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: window.showUser
                look: window.look
                width: actions.implicitWidth + 2 * inset + 6
                inset: 24

                Row {
                    spacing: 22

                    Item {
                        id: avatar
                        width: window.avatarSize
                        height: window.avatarSize

                        Rectangle {
                            x: 5; y: 5
                            width: parent.width; height: parent.height
                            radius: 16
                            color: window.look.ink
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 16
                            color: window.look.accent

                            Text {
                                anchors.centerIn: parent
                                visible: picture.status !== Image.Ready
                                text: window.popupIcons?.user ?? "\ue77b"
                                color: Skin.readable(parent.color, window.look.onFill)
                                font.family: window.look.iconFont.family
                                font.pixelSize: Math.round(window.avatarSize * 0.4)
                            }
                        }

                        Item {
                            anchors.fill: parent
                            visible: picture.status === Image.Ready
                            layer.enabled: visible
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: mask
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1
                            }

                            Image {
                                id: picture
                                anchors.fill: parent
                                source: user.picture
                                sourceSize: Qt.size(window.avatarSize * 2, window.avatarSize * 2)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }

                            Rectangle {
                                id: mask
                                anchors.fill: parent
                                radius: 16
                                visible: false
                                layer.enabled: true
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 16
                            color: "transparent"
                            border.width: 3
                            border.color: window.look.ink
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Text {
                            text: user.name
                            textFormat: Text.PlainText
                            color: window.look.text
                            font: window.userNameFont
                        }

                        Text {
                            visible: text !== ""
                            text: user.email
                            textFormat: Text.PlainText
                            color: window.look.secondary
                            font: window.emailFont
                        }

                        Row {
                            spacing: 10

                            Tag {
                                visible: user.accountType !== ""
                                look: window.look
                                fill: window.look.yellow
                                label: user.accountType
                            }

                            Tag {
                                visible: window.showUptime
                                look: window.look
                                fill: window.look.green
                                label: window.uptimeText(power.uptime)
                            }
                        }
                    }
                }
            }

            Card {
                anchors.horizontalCenter: parent.horizontalCenter
                look: window.look
                width: actions.implicitWidth + 2 * inset + 6
                inset: 24

                Row {
                    id: actions
                    spacing: 20
                    bottomPadding: 6

                    Repeater {
                        model: window.buttons

                        T.AbstractButton {
                            id: button
                            required property var modelData
                            required property int index
                            readonly property bool lit: hovered || visualFocus

                            objectName: `power-${modelData.action}`
                            width: 118
                            height: 118
                            hoverEnabled: true
                            focus: index === 0
                            text: modelData.label ?? modelData.action
                            Accessible.name: text
                            onClicked: window.dismiss(modelData.action)
                            Keys.onReturnPressed: clicked()
                            Keys.onEnterPressed: clicked()
                            Keys.onRightPressed: nextItemInFocusChain(true)?.forceActiveFocus(Qt.TabFocusReason)
                            Keys.onLeftPressed: nextItemInFocusChain(false)?.forceActiveFocus(Qt.BacktabFocusReason)

                            contentItem: Item {
                                Rectangle {
                                    x: 6; y: 6
                                    width: button.width; height: button.height
                                    radius: 16
                                    color: window.look.ink
                                }

                                Rectangle {
                                    id: tileBg
                                    x: button.pressed ? 5 : button.lit ? -3 : 0
                                    y: x
                                    width: button.width; height: button.height
                                    radius: 16
                                    color: [window.look.yellow, window.look.accent, window.look.purple,
                                        window.look.coral, window.look.pink][button.index % 5]
                                    border.width: button.visualFocus ? 4 : 3
                                    border.color: window.look.ink

                                    Behavior on x {
                                        NumberAnimation { duration: Motion.ms(90) }
                                    }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 12

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: window.buttonIcon(button.modelData.action)
                                            color: Skin.readable(tileBg.color, window.look.onFill)
                                            font.family: window.look.iconFont.family
                                            font.pixelSize: 34
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: button.text
                                            color: Skin.readable(tileBg.color, window.look.onFill)
                                            font: window.look.strongFont
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
