pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb.Bar
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"

// Standalone bar button for the Yasbrutalist App & Everything Launcher.
Item {
    id: root

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Look look: Look { theme: root.theme }

    readonly property QtObject settings: QtObject {
        property bool showLabel: false
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.onFill
    }

    readonly property bool popupOpen: !!(Shell.launcherOverlay?.visible)

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Open App & Everything Launcher"
    Accessible.onPressAction: Shell.openLauncher(bar.screenName)
    Keys.onReturnPressed: Shell.openLauncher(bar.screenName)
    Keys.onSpacePressed: Shell.openLauncher(bar.screenName)

    GridLayout {
        id: content
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : 2
        rowSpacing: 2
        columnSpacing: 5
        Text {
            Layout.alignment: Qt.AlignCenter
            text: "\ue721"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }
        Text {
            Layout.alignment: Qt.AlignCenter
            visible: root.settings.showLabel && !root.bar.vertical
            text: "Search"
            font: root.theme.bar.font
            color: root.settings.textColor
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Shell.openLauncher(root.bar.screenName)
    }
}
