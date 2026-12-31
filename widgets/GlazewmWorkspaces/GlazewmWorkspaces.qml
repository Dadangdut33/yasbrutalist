pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Themes
import "../BrutSkin"

// Neo-brutalist GlazeWM v3 workspaces switcher backed by YASB's native GlazewmWorkspaceList.
// Connects to any GlazeWM v3-compatible WebSocket IPC server (default ws://localhost:6123).
Item {
    id: glazewmWorkspaces

    component Settings: QtObject {
        required property Theme theme

        property string serverUri: "ws://localhost:6123"
        property bool monitorExclusive: true
        property bool hideIfOffline: true
        property bool showLabels: true
        property bool showAppIcons: false
        property int maxIcons: 3
        property bool hideDuplicates: true
        property bool hideFloating: false
        property bool enableScrollSwitching: true
        property bool reverseScrollDirection: false
        property int squareSize: 22
        property int spacing: 6
        property string offlineLabel: "GlazeWM"
        property color inkColor: theme.bar.border
        property color focusedColor: Skin.current.slab
        property color activeColor: Skin.current.sky
        property color populatedColor: Skin.current.yellow
        property color emptyColor: theme.colors.card
        property color textColor: theme.colors.text
        property font font
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: glazewmWorkspaces.theme
    }

    readonly property QtObject model: workspaceList
    readonly property bool vertical: bar.vertical
    readonly property bool shown: workspaceList.connected || (!settings.hideIfOffline && settings.offlineLabel !== "")
    readonly property var workspacesList: workspaceList.workspaces && typeof workspaceList.workspaces.length === "number"
        ? Array.from(workspaceList.workspaces) : []
    property real scrolled: 0

    implicitWidth: !shown ? 0 : workspaceList.connected ? buttons.implicitWidth : offlineBox.implicitWidth
    implicitHeight: !shown ? 0 : workspaceList.connected ? buttons.implicitHeight : offlineBox.implicitHeight
    visible: shown

    function labelFor(workspace: var): string {
        return String(workspace?.displayName || workspace?.name || "")
    }

    GlazewmWorkspaceList {
        id: workspaceList
        serverUri: glazewmWorkspaces.settings.serverUri || "ws://localhost:6123"
        screenName: glazewmWorkspaces.bar?.screenName ?? ""
        monitorExclusive: glazewmWorkspaces.settings.monitorExclusive
        appIcons: ({
            enabledPopulated: glazewmWorkspaces.settings.showAppIcons,
            enabledActive: glazewmWorkspaces.settings.showAppIcons,
            enabledFocused: glazewmWorkspaces.settings.showAppIcons,
            maxIcons: glazewmWorkspaces.settings.maxIcons,
            hideDuplicates: glazewmWorkspaces.settings.hideDuplicates,
            hideFloating: glazewmWorkspaces.settings.hideFloating
        })
    }

    WheelHandler {
        enabled: glazewmWorkspaces.settings.enableScrollSwitching && workspaceList.connected
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            glazewmWorkspaces.scrolled += event.angleDelta.y || event.angleDelta.x
            if (Math.abs(glazewmWorkspaces.scrolled) < 120) return
            const delta = glazewmWorkspaces.settings.reverseScrollDirection
                ? -glazewmWorkspaces.scrolled : glazewmWorkspaces.scrolled
            glazewmWorkspaces.scrolled = 0
            workspaceList.switchWorkspace(delta > 0 ? -1 : 1)
            event.accepted = true
        }
    }

    Item {
        id: offlineBox
        objectName: "glazewm-offline"
        visible: !workspaceList.connected && glazewmWorkspaces.shown
        anchors.centerIn: parent
        implicitWidth: offlineRow.implicitWidth
        implicitHeight: offlineRow.implicitHeight

        Row {
            id: offlineRow
            spacing: 6
            Rectangle {
                width: 8; height: 8; radius: 4
                anchors.verticalCenter: parent.verticalCenter
                color: Skin.current.coral
                border.width: 1.5; border.color: glazewmWorkspaces.settings.inkColor
            }
            Text {
                visible: !glazewmWorkspaces.vertical
                anchors.verticalCenter: parent.verticalCenter
                text: glazewmWorkspaces.settings.offlineLabel
                textFormat: Text.PlainText
                font: glazewmWorkspaces.settings.font.family ? glazewmWorkspaces.settings.font : glazewmWorkspaces.theme.bar.font
                color: glazewmWorkspaces.settings.textColor
            }
        }
    }

    GridLayout {
        id: buttons
        anchors.centerIn: parent
        visible: workspaceList.connected
        flow: glazewmWorkspaces.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        columnSpacing: glazewmWorkspaces.settings.spacing
        rowSpacing: glazewmWorkspaces.settings.spacing

        Repeater {
            model: glazewmWorkspaces.workspacesList

            delegate: Item {
                id: tile
                required property var modelData
                readonly property bool focused: !!modelData.focused
                readonly property bool displayed: !!modelData.displayed
                readonly property bool populated: (modelData.windowCount ?? 0) > 0
                    || String(modelData.status ?? "").includes("populated")
                readonly property var icons: modelData.icons && typeof modelData.icons.length === "number"
                    ? Array.from(modelData.icons) : []
                readonly property string caption: glazewmWorkspaces.labelFor(modelData)
                readonly property bool showText: glazewmWorkspaces.settings.showLabels && caption !== ""
                readonly property int baseSize: glazewmWorkspaces.settings.squareSize
                readonly property color fillCol: focused ? glazewmWorkspaces.settings.focusedColor
                    : displayed ? glazewmWorkspaces.settings.activeColor
                    : area.containsMouse ? Skin.current.highlight
                    : populated ? glazewmWorkspaces.settings.populatedColor
                    : glazewmWorkspaces.settings.emptyColor
                readonly property int boxW: Math.max(baseSize,
                    contentGrid.implicitWidth + (showText || icons.length > 0 ? 10 : 0))
                readonly property int boxH: Math.max(baseSize,
                    glazewmWorkspaces.vertical ? contentGrid.implicitHeight + 6 : baseSize)

                objectName: "glazewm-ws-" + modelData.name
                Layout.alignment: Qt.AlignCenter
                implicitWidth: boxW + 2
                implicitHeight: boxH + 2
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("GlazeWM workspace %1").arg(caption)
                Accessible.onPressAction: workspaceList.activateWorkspace(String(modelData.name ?? ""))

                Item {
                    width: tile.boxW
                    height: tile.boxH

                    Rectangle {
                        x: 2; y: 2
                        width: parent.width; height: parent.height
                        radius: 6
                        color: glazewmWorkspaces.settings.inkColor
                    }

                    Rectangle {
                        x: area.pressed || tile.focused ? 1 : 0
                        y: x
                        width: parent.width; height: parent.height
                        radius: 6
                        color: tile.fillCol
                        border.width: 2
                        border.color: glazewmWorkspaces.settings.inkColor

                        GridLayout {
                            id: contentGrid
                            anchors.centerIn: parent
                            flow: glazewmWorkspaces.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                            columnSpacing: 4
                            rowSpacing: 3

                            Text {
                                Layout.alignment: Qt.AlignCenter
                                visible: tile.showText
                                text: tile.caption
                                textFormat: Text.PlainText
                                font.family: glazewmWorkspaces.theme.bar.font.family
                                font.pixelSize: Math.max(10, Math.round(tile.baseSize * 0.52))
                                font.weight: tile.focused || tile.displayed ? Font.Black : Font.Bold
                                color: Skin.chipText(tile.fillCol)
                                opacity: tile.focused || tile.displayed || tile.populated ? 1 : 0.72
                            }

                            Repeater {
                                model: glazewmWorkspaces.settings.showAppIcons ? tile.icons : []
                                delegate: Image {
                                    required property var modelData
                                    objectName: "glazewm-app-icon"
                                    Layout.alignment: Qt.AlignCenter
                                    Layout.preferredWidth: Math.max(12, tile.baseSize - 6)
                                    Layout.preferredHeight: Layout.preferredWidth
                                    sourceSize: Qt.size(width, height)
                                    source: modelData.source ?? ""
                                }
                            }
                        }
                    }
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: workspaceList.activateWorkspace(String(tile.modelData.name ?? ""))
                }
            }
        }
    }
}
