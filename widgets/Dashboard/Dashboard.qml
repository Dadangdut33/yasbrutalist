pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb.Bar
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutShell"

// Optional bar widget that opens the Yasbelestia-style Top Dashboard on hover or click.
Item {
    id: root

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Look look: Look { theme: root.theme }

    readonly property QtObject settings: QtObject {
        property bool showLabel: false
        property bool hoverOpen: true
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.onFill
    }

    readonly property bool popupOpen: !!(Shell.dashboardDrawer?.visible)
    readonly property string hoverKey: "bar-dashboard@" + (bar?.screenName ?? "")

    function targetDisplay() {
        return Qt.application.screens.find(s => s.name === root.bar.screenName) ?? Qt.application.screens[0]
    }

    function globalRect() {
        const pt = root.mapToGlobal(0, 0)
        return Qt.rect(pt.x, pt.y, root.width, root.height)
    }

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Top Dashboard"
    Accessible.onPressAction: Shell.openDashboard(targetDisplay(), bar.edge, "center", true, globalRect())
    Keys.onReturnPressed: Shell.openDashboard(targetDisplay(), bar.edge, "center", true, globalRect())
    Keys.onSpacePressed: Shell.openDashboard(targetDisplay(), bar.edge, "center", true, globalRect())

    Component.onDestruction: Shell.setHotzoneHover(hoverKey, false)

    Timer {
        id: hoverDelay
        interval: 140
        onTriggered: {
            if (hover.hovered)
                Shell.openDashboard(root.targetDisplay(), root.bar.edge, "center", false, root.globalRect())
        }
    }

    GridLayout {
        id: content
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : 2
        rowSpacing: 2
        columnSpacing: 5
        Text {
            Layout.alignment: Qt.AlignCenter
            text: "\ue8a9"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }
        Text {
            Layout.alignment: Qt.AlignCenter
            visible: root.settings.showLabel && !root.bar.vertical
            text: "Dash"
            font: root.theme.bar.font
            color: root.settings.textColor
        }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
        onHoveredChanged: {
            Shell.setHotzoneHover(root.hoverKey, hovered)
            if (hovered && root.settings.hoverOpen) hoverDelay.restart()
            else hoverDelay.stop()
        }
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: {
            hoverDelay.stop()
            Shell.openDashboard(root.targetDisplay(), root.bar.edge, "center", true, root.globalRect())
        }
    }
}
