pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Themes
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "../../shell/BrutShell/Model.js" as Model

// Neo-brutalist Komorebi workspaces switcher backed by YASB's native KomorebiWorkspacesModel.
Item {
    id: komorebiWorkspaces

    component Settings: QtObject {
        required property Theme theme

        property bool hideIfOffline: true
        property bool hideEmptyWorkspaces: false
        property bool showLabels: true
        property bool showAppIcons: false
        property int maxIcons: 3
        property bool hideDuplicates: true
        property bool hideFloating: true
        property bool showWorkspaceLayer: false
        property bool enableScrollSwitching: true
        property bool reverseScrollDirection: false
        property bool zeroBasedIndex: false
        property int squareSize: 22
        property string tileStyle: "brutal" // "brutal", "pill", "flat", "dot", "underline"
        property string focusedTone: ""
        property string populatedTone: ""
        property string emptyTone: ""
        property string borderTone: ""
        property int spacing: 6
        property string offlineLabel: "Komorebi"
        property string pausedLabel: "Paused"
        property string floatOverrideLabel: "FLOAT"
        property color inkColor: theme.bar.border
        property color activeColor: Skin.current.slab
        property color populatedColor: Skin.current.yellow
        property color emptyColor: theme.colors.card
        property color textColor: theme.colors.text
        property font font
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: komorebiWorkspaces.theme
    }

    readonly property QtObject model: workspaceModel
    readonly property bool vertical: bar.vertical
    readonly property bool online: workspaceModel.connected && !workspaceModel.paused
    readonly property string wmReportKey: "komorebi-ws:" + (bar?.name || "bar")
    onOnlineChanged: Shell.reportExternalWm(wmReportKey, workspaceModel.connected)
    Component.onCompleted: Shell.reportExternalWm(wmReportKey, workspaceModel.connected)
    Component.onDestruction: Shell.reportExternalWm(wmReportKey, false)
    readonly property string offlineText: workspaceModel.paused ? settings.pausedLabel : settings.offlineLabel
    readonly property bool shown: online || (!settings.hideIfOffline && offlineText !== "")
    readonly property string effectiveStyle: settings.tileStyle || "brutal"
    readonly property color effActiveColor: settings.focusedTone ? Model.resolvedColor(Skin.current, settings.focusedTone, "slab") : settings.activeColor
    readonly property color effPopulatedColor: settings.populatedTone ? Model.resolvedColor(Skin.current, settings.populatedTone, "yellow") : settings.populatedColor
    readonly property color effEmptyColor: settings.emptyTone ? Model.resolvedColor(Skin.current, settings.emptyTone, "face") : settings.emptyColor
    readonly property color effInkColor: settings.borderTone ? Model.resolvedColor(Skin.current, settings.borderTone, "ink") : settings.inkColor

    property int switchingTo: -1
    readonly property var workspacesList: workspaceModel.workspaces && typeof workspaceModel.workspaces.length === "number"
        ? Array.from(workspaceModel.workspaces) : []
    readonly property var activeWorkspace: workspacesList.find(
        w => switchingTo >= 0 ? w.index === switchingTo : !!w.active) ?? null
    readonly property int activeIndex: activeWorkspace?.index ?? -1
    property real scrolled: 0

    implicitWidth: !shown ? 0 : online ? buttons.implicitWidth : offlineBox.implicitWidth
    implicitHeight: !shown ? 0 : online ? buttons.implicitHeight : offlineBox.implicitHeight
    visible: shown

    function labelFor(workspace: var): string {
        const offset = settings.zeroBasedIndex ? 0 : 1
        const idx = String((workspace?.index ?? 0) + offset)
        const nm = String(workspace?.name ?? "").trim()
        return nm !== "" ? nm : idx
    }

    function switchTo(index: int) {
        if (index < 0 || index === activeIndex) return
        switchingTo = index
        switchTimeout.restart()
        workspaceModel.activateWorkspace(index)
    }

    Connections {
        target: workspaceModel
        function onDataChanged() {
            const list = komorebiWorkspaces.workspacesList
            const cur = list.find(w => w.index === komorebiWorkspaces.switchingTo)
            if (!komorebiWorkspaces.online || cur?.active)
                komorebiWorkspaces.switchingTo = -1
        }
    }

    Timer {
        id: switchTimeout
        interval: 1500
        onTriggered: komorebiWorkspaces.switchingTo = -1
    }

    KomorebiWorkspacesModel {
        id: workspaceModel
        screenName: komorebiWorkspaces.bar?.screenName ?? ""
        appIcons: ({
            enabledPopulated: komorebiWorkspaces.settings.showAppIcons,
            enabledActive: komorebiWorkspaces.settings.showAppIcons,
            maxIcons: komorebiWorkspaces.settings.maxIcons,
            hideDuplicates: komorebiWorkspaces.settings.hideDuplicates,
            hideFloating: komorebiWorkspaces.settings.hideFloating
        })
    }

    WheelHandler {
        enabled: komorebiWorkspaces.settings.enableScrollSwitching && komorebiWorkspaces.online
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            komorebiWorkspaces.scrolled += event.angleDelta.y || event.angleDelta.x
            if (Math.abs(komorebiWorkspaces.scrolled) < 120) return
            const delta = komorebiWorkspaces.settings.reverseScrollDirection
                ? -komorebiWorkspaces.scrolled : komorebiWorkspaces.scrolled
            komorebiWorkspaces.scrolled = 0
            const list = komorebiWorkspaces.workspacesList.filter(w =>
                !komorebiWorkspaces.settings.hideEmptyWorkspaces || w.index === komorebiWorkspaces.activeIndex || w.populated)
            if (list.length < 2) return
            const curPos = Math.max(0, list.findIndex(w => w.index === komorebiWorkspaces.activeIndex))
            const nextPos = (curPos + (delta > 0 ? list.length - 1 : 1)) % list.length
            komorebiWorkspaces.switchTo(list[nextPos].index)
            event.accepted = true
        }
    }

    Item {
        id: offlineBox
        objectName: "komorebi-offline"
        visible: !komorebiWorkspaces.online && komorebiWorkspaces.shown
        anchors.centerIn: parent
        implicitWidth: offlineRow.implicitWidth
        implicitHeight: offlineRow.implicitHeight

        Row {
            id: offlineRow
            spacing: 6
            Rectangle {
                width: 8; height: 8; radius: 4
                anchors.verticalCenter: parent.verticalCenter
                color: workspaceModel.paused ? Skin.current.yellow : Skin.current.coral
                border.width: 1.5; border.color: komorebiWorkspaces.settings.inkColor
            }
            Text {
                visible: !komorebiWorkspaces.vertical
                anchors.verticalCenter: parent.verticalCenter
                text: komorebiWorkspaces.offlineText
                textFormat: Text.PlainText
                font: komorebiWorkspaces.settings.font.family ? komorebiWorkspaces.settings.font : komorebiWorkspaces.theme.bar.font
                color: komorebiWorkspaces.settings.textColor
            }
        }
    }

    GridLayout {
        id: buttons
        anchors.centerIn: parent
        visible: komorebiWorkspaces.online
        flow: komorebiWorkspaces.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        columnSpacing: komorebiWorkspaces.settings.spacing
        rowSpacing: komorebiWorkspaces.settings.spacing

        Repeater {
            model: komorebiWorkspaces.workspacesList

            delegate: Item {
                id: tile
                required property var modelData
                readonly property bool active: modelData.index === komorebiWorkspaces.activeIndex
                readonly property bool populated: !!modelData.populated || (modelData.windowCount ?? 0) > 0
                readonly property var icons: modelData.icons && typeof modelData.icons.length === "number"
                    ? Array.from(modelData.icons) : []
                readonly property string caption: komorebiWorkspaces.labelFor(modelData)
                readonly property bool showText: komorebiWorkspaces.settings.showLabels && caption !== ""
                readonly property string st: komorebiWorkspaces.effectiveStyle
                readonly property bool isDot: st === "dot"
                readonly property bool isPill: st === "pill"
                readonly property bool isUnderline: st === "underline"
                readonly property bool hasShadow: st === "brutal" || st === "pill"
                readonly property int baseSize: komorebiWorkspaces.settings.squareSize
                readonly property int dotSz: Math.max(8, Math.round(baseSize * 0.45))
                readonly property color fillCol: active ? komorebiWorkspaces.effActiveColor
                    : area.containsMouse ? Skin.current.highlight
                    : populated ? komorebiWorkspaces.effPopulatedColor
                    : komorebiWorkspaces.effEmptyColor
                readonly property int boxW: isDot
                    ? (active && !komorebiWorkspaces.vertical ? dotSz * 2 + 4 : dotSz)
                    : Math.max(baseSize + (isPill && active && !komorebiWorkspaces.vertical ? 8 : 0),
                        contentGrid.implicitWidth + (showText || icons.length > 0 ? (isPill ? 14 : 10) : 0))
                readonly property int boxH: isDot
                    ? (active && komorebiWorkspaces.vertical ? dotSz * 2 + 4 : dotSz)
                    : Math.max(baseSize + (isPill && active && komorebiWorkspaces.vertical ? 6 : 0),
                        komorebiWorkspaces.vertical ? contentGrid.implicitHeight + 6 : baseSize)
                readonly property real boxRadius: isDot || isPill ? Math.ceil(Math.min(boxW, boxH) / 2) : 6

                objectName: "komorebi-ws-" + modelData.index
                visible: !komorebiWorkspaces.settings.hideEmptyWorkspaces || active || populated
                Layout.alignment: Qt.AlignCenter
                implicitWidth: visible ? boxW + (hasShadow ? 2 : 0) : 0
                implicitHeight: visible ? boxH + (hasShadow ? 2 : 0) : 0
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Komorebi workspace %1").arg(caption)
                Accessible.onPressAction: komorebiWorkspaces.switchTo(modelData.index)

                Item {
                    width: tile.boxW
                    height: tile.boxH

                    Rectangle {
                        visible: tile.hasShadow
                        x: 2; y: 2
                        width: parent.width; height: parent.height
                        radius: tile.boxRadius
                        color: komorebiWorkspaces.effInkColor
                    }

                    Rectangle {
                        x: tile.hasShadow && (area.pressed || tile.active) ? 1 : 0
                        y: x
                        width: parent.width; height: parent.height
                        radius: tile.boxRadius
                        color: tile.isUnderline ? (area.containsMouse ? Skin.current.highlight : "transparent") : tile.fillCol
                        border.width: tile.isUnderline ? 0 : (tile.isDot ? 1.5 : 2)
                        border.color: komorebiWorkspaces.effInkColor

                        GridLayout {
                            id: contentGrid
                            visible: !tile.isDot
                            anchors.centerIn: parent
                            flow: komorebiWorkspaces.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                            columnSpacing: 4
                            rowSpacing: 3

                            Text {
                                Layout.alignment: Qt.AlignCenter
                                visible: tile.showText
                                text: tile.caption
                                textFormat: Text.PlainText
                                font.family: komorebiWorkspaces.theme.bar.font.family
                                font.pixelSize: Math.max(10, Math.round(tile.baseSize * 0.52))
                                font.weight: tile.active ? Font.Black : Font.Bold
                                color: tile.isUnderline ? komorebiWorkspaces.settings.textColor : Skin.chipText(tile.fillCol)
                                opacity: tile.active || tile.populated ? 1 : 0.72
                            }

                            Repeater {
                                model: komorebiWorkspaces.settings.showAppIcons ? tile.icons : []
                                delegate: Image {
                                    required property var modelData
                                    objectName: "komorebi-app-icon"
                                    Layout.alignment: Qt.AlignCenter
                                    Layout.preferredWidth: Math.max(12, tile.baseSize - 6)
                                    Layout.preferredHeight: Layout.preferredWidth
                                    sourceSize: Qt.size(width, height)
                                    source: modelData.source ?? ""
                                }
                            }
                        }

                        Rectangle {
                            visible: tile.isUnderline && (tile.active || tile.populated)
                            radius: 1.5
                            color: tile.active ? komorebiWorkspaces.effActiveColor : komorebiWorkspaces.effPopulatedColor
                            width: komorebiWorkspaces.vertical ? 3 : Math.max(8, parent.width - 4)
                            height: komorebiWorkspaces.vertical ? Math.max(8, parent.height - 4) : 3
                            anchors.horizontalCenter: komorebiWorkspaces.vertical ? undefined : parent.horizontalCenter
                            anchors.verticalCenter: komorebiWorkspaces.vertical ? parent.verticalCenter : undefined
                            anchors.bottom: komorebiWorkspaces.vertical ? undefined : parent.bottom
                            anchors.right: komorebiWorkspaces.vertical ? parent.right : undefined
                        }
                    }
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: komorebiWorkspaces.switchTo(tile.modelData.index)
                }
            }
        }

        // Float override micro-badge
        Rectangle {
            objectName: "komorebi-float-override"
            visible: !komorebiWorkspaces.vertical && workspaceModel.floatOverride && komorebiWorkspaces.activeWorkspace !== null
            Layout.alignment: Qt.AlignCenter
            implicitWidth: floatLbl.implicitWidth + 10
            implicitHeight: komorebiWorkspaces.settings.squareSize
            radius: 6
            color: Skin.current.coral
            border.width: 2; border.color: komorebiWorkspaces.settings.inkColor
            Text {
                id: floatLbl
                anchors.centerIn: parent
                text: komorebiWorkspaces.settings.floatOverrideLabel
                textFormat: Text.PlainText
                font.family: komorebiWorkspaces.theme.bar.font.family
                font.pixelSize: 10; font.weight: Font.Black
                color: Skin.chipText(Skin.current.coral)
            }
        }

        // Optional workspace layer micro-badge (Tiling / Floating)
        Rectangle {
            objectName: "komorebi-layer"
            readonly property string layerName: String(komorebiWorkspaces.activeWorkspace?.layer ?? "")
            visible: !komorebiWorkspaces.vertical && komorebiWorkspaces.settings.showWorkspaceLayer && layerName !== ""
            Layout.alignment: Qt.AlignCenter
            implicitWidth: layerLbl.implicitWidth + 10
            implicitHeight: komorebiWorkspaces.settings.squareSize
            radius: 6
            color: layerName === "Floating" ? Skin.current.yellow : Skin.current.teal
            border.width: 2; border.color: komorebiWorkspaces.settings.inkColor
            Text {
                id: layerLbl
                anchors.centerIn: parent
                text: parent.layerName === "Floating" ? "FLOAT" : "TILE"
                textFormat: Text.PlainText
                font.family: komorebiWorkspaces.theme.bar.font.family
                font.pixelSize: 10; font.weight: Font.Black
                color: Skin.chipText(parent.color)
            }
        }
    }
}
