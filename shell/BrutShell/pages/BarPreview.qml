pragma ComponentBehavior: Bound
import QtQuick
import "../../BrutSkin"
import "../Model.js" as Model

Rectangle {
    id: preview
    required property var spec
    required property var state
    property bool showCaption: true
    readonly property var paper: Skin.current
    readonly property var surfaces: Model.surfaces(state).filter(b => b.screen === spec.screen || b.screen === "**")
    readonly property var leader: Model.frameLeader(state, spec)
    readonly property real unit: Math.min(0.30, (height - 28) / 280)

    function depth(edge) {
        const b = surfaces.find(s => s.edge === edge)
        return (b?.style === "frame" ? b.thickness : 8) * unit
    }

    color: paper.inset
    border.width: 3
    border.color: paper.ink
    radius: 7
    Item {
        id: monitor
        anchors.fill: parent
        anchors.margins: 4
        clip: true
        Rectangle {
            visible: !!preview.leader
            anchors.fill: parent
            color: Model.resolvedColor(preview.paper, preview.leader?.frameColor, "frame")
            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: preview.depth("left")
                anchors.rightMargin: preview.depth("right")
                anchors.topMargin: preview.depth("top")
                anchors.bottomMargin: preview.depth("bottom")
                color: preview.paper.inset
                radius: (preview.leader?.frameRadius ?? 0) * preview.unit
            }
        }
        Repeater {
            model: preview.surfaces.filter(s => s.style !== "border")
            delegate: Item {
                id: strip
                required property var modelData
                readonly property var b: modelData
                readonly property bool vertical: ["left","right"].includes(b.edge)
                readonly property bool frame: b.style === "frame"
                readonly property bool selected: b.id === preview.spec.id
                readonly property real gap: frame ? 0 : (b.gap ?? 0) * preview.unit
                readonly property real offset: gap + (!frame && b.frame ? 8 * preview.unit : 0)
                readonly property real cross: b.thickness * preview.unit
                readonly property real start: gap + preview.unit * (b.trim[vertical ? "top" : "left"] ?? 0)
                readonly property real end: gap + preview.unit * (b.trim[vertical ? "bottom" : "right"] ?? 0)
                readonly property real span: Math.max(0, (vertical ? monitor.height : monitor.width) - start - end)
                readonly property color edgeInk: b.borderColor ? Model.resolvedColor(preview.paper, b.borderColor, "ink") : preview.paper.ink
                width: span
                height: cross
                rotation: vertical ? 90 : 0
                x: vertical ? (b.edge === "left" ? offset : monitor.width - offset - cross) + (cross - span) / 2 : start
                y: vertical ? start + (span - cross) / 2 : (b.edge === "top" ? offset : monitor.height - offset - cross)
                Rectangle {
                    anchors.fill: parent
                    visible: strip.frame || strip.b.style === "connected"
                    color: strip.frame ? Model.resolvedColor(preview.paper, strip.b.frame.color, "frame")
                        : Model.resolvedColor(preview.paper, strip.b.color, "paper")
                    border.color: strip.edgeInk
                    border.width: strip.frame && strip.b.frame.joined && !strip.b.borderColor ? 0 : 1
                    radius: strip.frame ? 0 : 3
                }
                Repeater {
                    model: Model.slots
                    delegate: Rectangle {
                        id: group
                        required property string modelData
                        required property int index
                        readonly property int count: Math.min(3, strip.b[modelData].length)
                        readonly property real endStart: (strip.b.padStart ?? 0) * preview.unit
                        readonly property real endFinish: (strip.b.padEnd ?? 0) * preview.unit
                        readonly property real innerSpan: Math.max(8, strip.width - endStart - endFinish)
                        readonly property real topInset: Math.min(strip.height * 0.3, (strip.b.padOuter ?? 6) * preview.unit * 0.6)
                        readonly property real botInset: Math.min(strip.height * 0.3, (strip.b.padInner ?? 6) * preview.unit * 0.6)
                        width: innerSpan * 0.28
                        height: strip.height
                        x: endStart + index * (innerSpan - width) / 2
                        visible: count > 0
                        color: strip.b.style === "island" ? Model.resolvedColor(preview.paper, strip.b.color, "paper") : "transparent"
                        border.color: strip.edgeInk
                        border.width: strip.b.style === "island" ? 1 : 0
                        radius: Math.min(4, (strip.b.radius ?? 12) / 3)
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: Math.max(1, group.topInset)
                            spacing: Math.max(1, Math.min(6, Math.round((strip.b.widgetGap ?? 8) * preview.unit)))
                            Repeater {
                                model: group.count
                                delegate: Rectangle {
                                    required property int index
                                    width: Math.max(2, (group.width - 6 - Math.max(1, Math.min(6, Math.round((strip.b.widgetGap ?? 8) * preview.unit))) * (group.count - 1)) / group.count)
                                    height: Math.max(3, group.height - group.topInset - group.botInset - 2)
                                    radius: 2
                                    readonly property string widget: strip.b[group.modelData][index] ?? ""
                                    color: {
                                        if (!strip.selected) return preview.paper.secondary
                                        const tone = strip.b.paint?.[widget]?.background
                                            || (preview.state.colorfulWidgets && Model.colorfulTone(widget))
                                        return Model.resolvedColor(preview.paper, tone || "", "face")
                                    }
                                    border.color: strip.edgeInk
                                    border.width: 1
                                }
                            }
                        }
                    }
                }
            }
        }
        Rectangle {
            visible: preview.showCaption
            anchors.centerIn: parent
            width: caption.implicitWidth + 24; height: 34; radius: 6
            color: preview.paper.face; border.width: 2; border.color: preview.paper.ink
            Text {
                id: caption
                anchors.centerIn: parent
                font.pixelSize: 12; font.weight: Font.Bold
                color: preview.paper.text
                text: preview.spec.thickness + " px   /   " + preview.spec.edge
            }
        }
    }
}
