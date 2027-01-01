pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb.Bar
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutShell"
import "../Clipboard"

// Dedicated bar widget that launches the full-screen neo-brutalist Clipboard+ Workspace.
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
        property bool showCount: true
        property bool showLabel: false
        property bool autoCapture: true
        property int maxItems: 50
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.onFill
    }

    Component.onCompleted: {
        ClipboardStore.maxItems = settings.maxItems
        ClipboardStore.autoCapture = settings.autoCapture
        ClipboardStore.claimPoller(root)
    }
    Component.onDestruction: ClipboardStore.releasePoller(root)

    Connections {
        target: root.settings
        function onMaxItemsChanged() { ClipboardStore.maxItems = root.settings.maxItems }
        function onAutoCaptureChanged() { ClipboardStore.autoCapture = root.settings.autoCapture }
    }

    readonly property bool popupOpen: !!(Shell.clipboardPlus?.visible)

    function openWorkspace() {
        Shell.openClipboardPlus(bar.screenName)
    }

    implicitWidth: barContent.implicitWidth
    implicitHeight: barContent.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Clipboard+ workspace (" + ClipboardStore.count + " items)"
    Accessible.onPressAction: openWorkspace()
    Keys.onReturnPressed: openWorkspace()
    Keys.onSpacePressed: openWorkspace()

    GridLayout {
        id: barContent
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : 3
        rowSpacing: 2
        columnSpacing: 5

        Text {
            Layout.alignment: Qt.AlignCenter
            text: "\uf0e3"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }

        Text {
            visible: root.settings.showLabel && !root.bar.vertical
            Layout.alignment: Qt.AlignCenter
            text: "Clip+"
            font: root.theme.bar.font
            color: root.settings.textColor
        }

        Text {
            Layout.alignment: Qt.AlignCenter
            visible: root.settings.showCount && ClipboardStore.count > 0
            text: ClipboardStore.formatBadgeCount(ClipboardStore.count)
            font: root.theme.bar.font
            color: root.settings.textColor
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) ClipboardStore.paused = !ClipboardStore.paused
            else root.openWorkspace()
        }
    }
}
