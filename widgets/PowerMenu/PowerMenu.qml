pragma ComponentBehavior: Bound

// A copy of YASB's PowerMenu widget with a neo-brutalist menu. Delete this folder to get YASB's own back.

import QtQuick
import Yasb
import Yasb.Bar
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutShell"
import "../../shell/BrutSkin"

Item {
    id: powerMenu

    component PopupIcons: QtObject {
        property string user
        property string lock
        property string signout
        property string sleep
        property string hibernate
        property string restart
        property string shutdown
        property string forceRestart
        property string forceShutdown
    }

    component Settings: QtObject {
        required property Theme theme

        // The glyph on the bar, drawn in iconFont and the text colour
        property string icon: "\ue7e8"
        property int iconSize: theme.bar.iconFont.pixelSize
        // The buttons, in order, each with its action's icon from popupIcons. Actions: lock, signout, sleep, hibernate,
        // restart, shutdown, force_restart, force_shutdown
        property var buttons: [
            { action: "lock", label: qsTr("Lock") },
            { action: "signout", label: qsTr("Sign out") },
            { action: "sleep", label: qsTr("Sleep") },
            { action: "restart", label: qsTr("Restart") },
            { action: "shutdown", label: qsTr("Shut down") }
        ]
        // Your picture, name, email and account type above the buttons
        property bool showUser: true
        property int avatarSize: 96
        property bool showUptime: true
        // How dark the screen gets behind the menu, 0 to 1; it is also blurred when the bar has a backdrop
        property real dim: 0.55
        // Fade in and out, in milliseconds
        property int animationDuration: Motion.ms(200)
        // The icon on the bar takes the theme's text colour unless the widget file sets it
        property color textColor: theme.colors.textOnAccent
        // Text and icons on the full-screen menu, which is always over a darkened screen
        property color menuColor: "#ffffff"
        // Glyphs take the theme's icon font, each part unless the widget file sets it
        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes
        // The popup: the theme's, unless set here
        // The user's name, email and account type, each button's glyph and text, and the uptime, in the theme's
        // popup font family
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
        property int buttonIconSize: 24
        property font buttonFont
        buttonFont.family: theme.popup.font.family
        buttonFont.pixelSize: 13
        buttonFont.weight: 600
        property font uptimeFont
        uptimeFont.family: theme.popup.font.family
        uptimeFont.pixelSize: 12
        readonly property PopupIcons popupIcons: PopupIcons {
            // In place of your picture while there is none
            user: "\ue77b"
            lock: "\ue72e"
            signout: "\uf3b1"
            sleep: "\ue708"
            restart: "\ue777"
            shutdown: "\ue7e8"
        }
        property font popupIconFont
        popupIconFont.family: theme.popup.iconFont.family
        popupIconFont.weight: theme.popup.iconFont.weight
        popupIconFont.variableAxes: theme.popup.iconFont.variableAxes
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: powerMenu.theme
    }

    readonly property bool dark: theme.dark

    readonly property Look look: Look {
        theme: powerMenu.theme
    }

    // Held so callers can inspect popupOpen and avoid duplicate dialogs
    property Window opened: null
    readonly property bool popupOpen: !!opened

    implicitWidth: settings.iconSize
    implicitHeight: settings.iconSize
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Power menu")
    Accessible.onPressAction: open()

    Component.onDestruction: {
        if (opened) {
            try { opened.close() } catch (_) {}
            opened = null
        }
    }

    function open() {
        if (opened)
            return
        const icons = {
            user: settings.popupIcons.user,
            lock: settings.popupIcons.lock,
            signout: settings.popupIcons.signout,
            sleep: settings.popupIcons.sleep,
            hibernate: settings.popupIcons.hibernate,
            restart: settings.popupIcons.restart,
            shutdown: settings.popupIcons.shutdown,
            forceRestart: settings.popupIcons.forceRestart,
            forceShutdown: settings.popupIcons.forceShutdown
        }
        const win = Shell.openPowerMenu(powerMenu, {
            buttons: settings.buttons,
            showUser: settings.showUser,
            avatarSize: settings.avatarSize,
            showUptime: settings.showUptime,
            dim: settings.dim,
            animationDuration: settings.animationDuration,
            userNameFont: settings.userNameFont,
            emailFont: settings.emailFont,
            accountTypeFont: settings.accountTypeFont,
            buttonFont: settings.buttonFont,
            uptimeFont: settings.uptimeFont,
            popupIcons: icons
        })
        if (win) {
            opened = win
            win.closed.connect(() => {
                if (powerMenu.opened === win) powerMenu.opened = null
            })
        }
    }

    // force_restart reads popupIcons.forceRestart
    function buttonIcon(action: string): string {
        return settings.popupIcons[action.replace(/_(\w)/g, (match, letter) => letter.toUpperCase())] ?? ""
    }

    function uptimeText(seconds: int): string {
        const days = Math.floor(seconds / 86400)
        const hours = Math.floor(seconds % 86400 / 3600)
        const minutes = Math.floor(seconds % 3600 / 60)
        if (days > 0)
            return qsTr("Up %1 d %2 h").arg(days).arg(hours)
        if (hours > 0)
            return qsTr("Up %1 h %2 min").arg(hours).arg(minutes)
        return qsTr("Up %1 min").arg(minutes)
    }

    Text {
        anchors.centerIn: parent
        text: powerMenu.settings.icon
        color: powerMenu.settings.textColor
        font.family: powerMenu.settings.iconFont.family
        font.weight: powerMenu.settings.iconFont.weight
        font.variableAxes: powerMenu.settings.iconFont.variableAxes
        font.pixelSize: powerMenu.settings.iconSize
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: powerMenu.open()
    }
}
