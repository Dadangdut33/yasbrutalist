pragma ComponentBehavior: Bound
import QtQuick
import "../../../Model.js" as Model
import "../../../../BrutSkin"

Grid {
    required property var preview
    id: wsPrevGrid
    readonly property string st: String(preview.opt("tileStyle", "brutal"))
    readonly property bool isDot: st === "dot"
    readonly property bool isPill: st === "pill"
    readonly property bool isUnderline: st === "underline"
    readonly property bool hasShadow: st === "brutal" || st === "pill"
    readonly property int sq: Math.max(15, Math.min(preview.compact ? 20 : 24, Number(preview.opt("squareSize", 20)) || 20))
    readonly property int dotSz: Math.max(7, Math.round(sq * 0.45))
    readonly property bool labels: preview.widgetName === "WindowsDesktops" ? isUnderline : !!preview.opt("showLabels", true)
    readonly property bool appIcons: (preview.widgetName === "KomorebiWorkspaces" || preview.widgetName === "GlazewmWorkspaces") && !!preview.opt("showAppIcons", false)
    readonly property color colFocused: String(preview.opt("focusedTone", "")) ? Model.resolvedColor(Skin.current, preview.opt("focusedTone", ""), "slab") : Skin.current.slab
    readonly property color colPopulated: String(preview.opt("populatedTone", "")) ? Model.resolvedColor(Skin.current, preview.opt("populatedTone", ""), "yellow") : Skin.current.yellow
    readonly property color colEmpty: String(preview.opt("emptyTone", "")) ? Model.resolvedColor(Skin.current, preview.opt("emptyTone", ""), "face") : preview.kit.inset
    readonly property color colBorder: String(preview.opt("borderTone", "")) ? Model.resolvedColor(Skin.current, preview.opt("borderTone", ""), "ink") : preview.kit.ink
    columns: preview.vertical ? 1 : 4
    spacing: 4
    Repeater {
        model: [
            { n: "1", active: true, dot: true },
            { n: "2", active: false, dot: true },
            { n: "3", active: false, dot: false }
        ]
        delegate: Item {
            id: wsPrevTile
            required property var modelData
            readonly property color fillCol: modelData.active ? wsPrevGrid.colFocused
                : modelData.dot ? wsPrevGrid.colPopulated : wsPrevGrid.colEmpty
            readonly property int w: wsPrevGrid.isDot
                ? (modelData.active && !preview.vertical ? wsPrevGrid.dotSz * 2 + 4 : wsPrevGrid.dotSz)
                : ((!preview.vertical && wsPrevGrid.appIcons && modelData.dot) ? wsPrevGrid.sq + 12 : wsPrevGrid.sq)
                    + (wsPrevGrid.isPill && modelData.active && !preview.vertical ? 6 : 0)
            readonly property int h: wsPrevGrid.isDot
                ? (modelData.active && preview.vertical ? wsPrevGrid.dotSz * 2 + 4 : wsPrevGrid.dotSz)
                : wsPrevGrid.sq + (wsPrevGrid.isPill && modelData.active && preview.vertical ? 5 : 0)
            readonly property real rad: (wsPrevGrid.isDot || wsPrevGrid.isPill) ? Math.ceil(Math.min(w, h) / 2) : 5
            width: w + (wsPrevGrid.hasShadow ? 2 : 0)
            height: h + (wsPrevGrid.hasShadow ? 2 : 0)

            Rectangle {
                visible: wsPrevGrid.hasShadow
                x: 2; y: 2; width: wsPrevTile.w; height: wsPrevTile.h; radius: wsPrevTile.rad
                color: wsPrevGrid.colBorder
            }
            Rectangle {
                x: wsPrevGrid.hasShadow && wsPrevTile.modelData.active ? 1 : 0; y: x
                width: wsPrevTile.w; height: wsPrevTile.h; radius: wsPrevTile.rad
                color: wsPrevGrid.isUnderline ? "transparent" : wsPrevTile.fillCol
                border.width: wsPrevGrid.isUnderline ? 0 : 1.5
                border.color: wsPrevGrid.colBorder
                Row {
                    visible: !wsPrevGrid.isDot
                    anchors.centerIn: parent; spacing: 3
                    Text {
                        visible: wsPrevGrid.labels
                        text: wsPrevTile.modelData.n
                        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                        color: wsPrevGrid.isUnderline ? preview.chipFg : Skin.chipText(wsPrevTile.fillCol)
                    }
                    Rectangle {
                        visible: !preview.vertical && wsPrevGrid.appIcons && wsPrevTile.modelData.dot
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6; height: 6; radius: 2
                        color: wsPrevTile.modelData.active ? wsPrevGrid.colBorder : preview.kit.accent
                    }
                }
                Rectangle {
                    visible: wsPrevGrid.isUnderline && (wsPrevTile.modelData.active || wsPrevTile.modelData.dot)
                    radius: 1.5
                    color: wsPrevTile.modelData.active ? wsPrevGrid.colFocused : wsPrevGrid.colPopulated
                    width: preview.vertical ? 3 : Math.max(8, parent.width - 4)
                    height: preview.vertical ? Math.max(8, parent.height - 4) : 3
                    anchors.horizontalCenter: preview.vertical ? undefined : parent.horizontalCenter
                    anchors.verticalCenter: preview.vertical ? parent.verticalCenter : undefined
                    anchors.bottom: preview.vertical ? undefined : parent.bottom
                    anchors.right: preview.vertical ? parent.right : undefined
                }
            }
        }
    }
    Rectangle {
        visible: preview.widgetName === "KomorebiWorkspaces" && !!preview.opt("showWorkspaceLayer", false)
        width: 16; height: 16; radius: 4
        color: preview.kit.accent; border.width: 1; border.color: preview.kit.ink
        Text { anchors.centerIn: parent; text: "T"; font.pixelSize: 9; font.weight: Font.Black; color: Skin.readable(parent.color, preview.kit.onFill) }
    }
}
