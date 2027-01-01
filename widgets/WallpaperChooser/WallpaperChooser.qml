pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb.Bar
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutShell"

// Bar widget that opens the visual Wallpaper Chooser overlay on this display.
Item {
    id: root

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Look look: Look {
        theme: root.theme
        strongFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    readonly property QtObject settings: QtObject {
        property bool showLabel: false
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.onFill
    }

    readonly property bool popupOpen: !!(Shell.wallpaperPicker?.visible)

    function openChooser() {
        Shell.openWallpaperPicker(bar.screenName, bar.edge)
    }

    implicitWidth: face.implicitWidth
    implicitHeight: face.implicitHeight

    GridLayout {
        id: face
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : 2
        rowSpacing: 2
        columnSpacing: 6

        Text {
            Layout.alignment: Qt.AlignCenter
            text: "\ue91b"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }

        Text {
            visible: root.settings.showLabel && !root.bar.vertical
            Layout.alignment: Qt.AlignCenter
            text: "Walls"
            font: root.theme.bar.font
            color: root.settings.textColor
        }
    }

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Wallpaper chooser"
    Accessible.onPressAction: openChooser()
    Keys.onSpacePressed: openChooser()
    Keys.onReturnPressed: openChooser()

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) Shell.wallpapers.nextAny()
            else root.openChooser()
        }
    }
}
