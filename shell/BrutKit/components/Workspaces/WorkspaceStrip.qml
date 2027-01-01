pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../BrutSkin"
import "../../../BrutShell/Model.js" as Model

Item {
    id: strip
    required property WorkspaceSettings settings
    required property string manager
    required property bool vertical
    required property bool isConnected
    required property var workspacesList
    // Only native GlazeWM workspaces can include application icons.
    property bool iconLayout: false
    property bool showAppIcons: false
    signal activated(string name)
    signal stepped(int direction)

    readonly property string prefix: manager.toLowerCase()
    property real scrolled: 0
    readonly property bool shown: isConnected || (!settings.hideIfOffline && settings.offlineLabel !== "")
    readonly property string effectiveStyle: settings.tileStyle || "brutal"
    readonly property color effFocusedColor: settings.focusedTone ? Model.resolvedColor(Skin.current, settings.focusedTone, "slab") : settings.focusedColor
    readonly property color effActiveColor: settings.activeTone ? Model.resolvedColor(Skin.current, settings.activeTone, "sky") : settings.activeColor
    readonly property color effPopulatedColor: settings.populatedTone ? Model.resolvedColor(Skin.current, settings.populatedTone, "yellow") : settings.populatedColor
    readonly property color effEmptyColor: settings.emptyTone ? Model.resolvedColor(Skin.current, settings.emptyTone, "face") : settings.emptyColor
    readonly property color effInkColor: settings.borderTone ? Model.resolvedColor(Skin.current, settings.borderTone, "ink") : settings.inkColor

    implicitWidth: !shown ? 0 : isConnected ? buttons.implicitWidth : offlineBox.implicitWidth
    implicitHeight: !shown ? 0 : isConnected ? buttons.implicitHeight : offlineBox.implicitHeight
    visible: shown

    WheelHandler {
        enabled: strip.settings.enableScrollSwitching && strip.isConnected
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            strip.scrolled += event.angleDelta.y || event.angleDelta.x
            if (Math.abs(strip.scrolled) < 120) return
            const delta = strip.settings.reverseScrollDirection
                ? -strip.scrolled : strip.scrolled
            strip.scrolled = 0
            strip.stepped(delta > 0 ? -1 : 1)
            event.accepted = true
        }
    }

    Item {
        id: offlineBox
        objectName: strip.prefix + "-offline"
        visible: !strip.isConnected && strip.shown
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
                border.width: 1.5; border.color: strip.settings.inkColor
            }
            Text {
                visible: !strip.vertical
                anchors.verticalCenter: parent.verticalCenter
                text: strip.settings.offlineLabel
                textFormat: Text.PlainText
                font: strip.settings.font.family ? strip.settings.font : strip.settings.theme.bar.font
                color: strip.settings.textColor
            }
        }
    }

    GridLayout {
        id: buttons
        anchors.centerIn: parent
        visible: strip.isConnected
        flow: strip.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        columnSpacing: strip.settings.spacing
        rowSpacing: strip.settings.spacing

        Repeater {
            model: strip.workspacesList

            delegate: Item {
                id: tile
                required property var modelData
                readonly property bool focused: !!modelData.focused
                readonly property bool displayed: !!modelData.displayed
                readonly property bool populated: (modelData.windowCount ?? 0) > 0
                    || String(modelData.status ?? "").includes("populated")
                readonly property var icons: strip.showAppIcons && modelData.icons && typeof modelData.icons.length === "number"
                    ? Array.from(modelData.icons) : []
                readonly property string caption: String(modelData.displayName || modelData.name || "")
                readonly property bool showText: strip.settings.showLabels && caption !== ""
                readonly property string st: strip.effectiveStyle
                readonly property bool isDot: st === "dot"
                readonly property bool isPill: st === "pill"
                readonly property bool isUnderline: st === "underline"
                readonly property bool hasShadow: st === "brutal" || st === "pill"
                readonly property int baseSize: strip.settings.squareSize
                readonly property int dotSz: Math.max(8, Math.round(baseSize * 0.45))
                readonly property color fillCol: focused ? strip.effFocusedColor
                    : displayed ? strip.effActiveColor
                    : area.containsMouse ? Skin.current.highlight
                    : populated ? strip.effPopulatedColor
                    : strip.effEmptyColor
                readonly property int boxW: isDot
                    ? (focused && !strip.vertical ? dotSz * 2 + 4 : dotSz)
                    : Math.max(baseSize + (isPill && focused && !strip.vertical ? 8 : 0),
                        (strip.iconLayout ? contentGrid.implicitWidth : contentText.implicitWidth) + (showText || icons.length > 0 ? (isPill ? 14 : 10) : 0))
                readonly property int boxH: isDot
                    ? (focused && strip.vertical ? dotSz * 2 + 4 : dotSz)
                    : Math.max(baseSize + (isPill && focused && strip.vertical ? 6 : 0),
                        strip.iconLayout && strip.vertical ? contentGrid.implicitHeight + 6 : baseSize)
                readonly property real boxRadius: isDot || isPill ? Math.ceil(Math.min(boxW, boxH) / 2) : 6

                objectName: strip.prefix + "-ws-" + modelData.name
                Layout.alignment: Qt.AlignCenter
                implicitWidth: boxW + (hasShadow ? 2 : 0)
                implicitHeight: boxH + (hasShadow ? 2 : 0)
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("%1 workspace %2").arg(strip.manager).arg(caption)
                activeFocusOnTab: true
                Accessible.onPressAction: strip.activated(modelData.name)
                Keys.onReturnPressed: strip.activated(modelData.name)
                Keys.onSpacePressed: strip.activated(modelData.name)

                Item {
                    width: tile.boxW
                    height: tile.boxH

                    Rectangle {
                        visible: tile.hasShadow
                        x: 2; y: 2
                        width: parent.width; height: parent.height
                        radius: tile.boxRadius
                        color: strip.effInkColor
                    }

                    Rectangle {
                        x: tile.hasShadow && (area.pressed || tile.focused) ? 1 : 0
                        y: x
                        width: parent.width; height: parent.height
                        radius: tile.boxRadius
                        color: tile.isUnderline ? (area.containsMouse ? Skin.current.highlight : "transparent") : tile.fillCol
                        border.width: tile.activeFocus ? 3 : tile.isUnderline ? 0 : (tile.isDot ? 1.5 : 2)
                        border.color: strip.effInkColor

                        GridLayout {
                            id: contentGrid
                            visible: !tile.isDot
                            anchors.centerIn: parent
                            flow: strip.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                            columnSpacing: 4
                            rowSpacing: 3

                            Text {
                                Layout.alignment: Qt.AlignCenter
                                visible: tile.showText
                                id: contentText
                                text: tile.caption
                                textFormat: Text.PlainText
                                font.family: strip.settings.theme.bar.font.family
                                font.pixelSize: Math.max(10, Math.round(tile.baseSize * 0.52))
                                font.weight: tile.focused || tile.displayed ? Font.Black : Font.Bold
                                color: tile.isUnderline ? strip.settings.textColor : Skin.chipText(tile.fillCol)
                                opacity: tile.focused || tile.displayed || tile.populated ? 1 : 0.72
                            }

                            Repeater {
                                model: tile.icons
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

                        Rectangle {
                            visible: tile.isUnderline && (tile.focused || tile.displayed || tile.populated)
                            radius: 1.5
                            color: tile.focused ? strip.effFocusedColor
                                : tile.displayed ? strip.effActiveColor
                                : strip.effPopulatedColor
                            width: strip.vertical ? 3 : Math.max(8, parent.width - 4)
                            height: strip.vertical ? Math.max(8, parent.height - 4) : 3
                            anchors.horizontalCenter: strip.vertical ? undefined : parent.horizontalCenter
                            anchors.verticalCenter: strip.vertical ? parent.verticalCenter : undefined
                            anchors.bottom: strip.vertical ? undefined : parent.bottom
                            anchors.right: strip.vertical ? parent.right : undefined
                        }
                    }
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: strip.activated(tile.modelData.name)
                }
            }
        }
    }
}
