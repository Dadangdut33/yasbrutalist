pragma ComponentBehavior: Bound
import QtQuick
import "../widgets/BrutSkin"
import "../widgets/BrutShell/Model.js" as Model

// The concave part lies outside both native edge windows. Only the small
// painted quadrant extends over the work area, and input passes through it.
Window {
    id: corner
    required property var host
    required property var modelData
    required property int index
    readonly property var owner: host?.Window?.window ?? null
    readonly property var targetScreen: owner?.screen ?? Qt.application.screens[0]
    readonly property bool bottom: (host?.edge ?? "top") === "bottom"
    readonly property bool right: index === 1
    readonly property int cornerSize: Math.max(1, modelData?.radius ?? 0)
    readonly property color fill: Qt.alpha(Model.resolvedColor(Skin.current, modelData?.color, "frame"), Skin.barOpacity)
    readonly property int targetY: (owner?.y ?? 0) + (bottom ? (host?.height ?? 0) - (host?.frameWidth ?? 0) - cornerSize : (host?.frameWidth ?? 0))
    readonly property int targetX: (owner?.x ?? 0) + (right ? (host?.width ?? 0) - (modelData?.width ?? 0) - cornerSize : (modelData?.width ?? 0))
    readonly property bool inBounds: !!targetScreen
        && targetY >= targetScreen.virtualY
        && targetY + cornerSize <= targetScreen.virtualY + targetScreen.height
    readonly property bool shouldShow: (modelData?.radius ?? 0) > 0 && !!owner?.visible && !!host?.visible && inBounds

    transientParent: owner
    screen: targetScreen
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
        | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    title: "Frame corner"
    width: cornerSize
    height: cornerSize
    x: targetX
    y: targetY
    visible: shouldShow
    Component.onDestruction: visible = false

    // A mixed frame and island host already paints part of this arc below
    // its widgets. Clip that part out of the always-on-top window.
    Item {
        readonly property int cropX: Math.min(corner.width, corner.modelData?.covered ?? 0)
        readonly property int cropY: Math.min(corner.height, Math.max(0, (corner.host?.height ?? 0) - (corner.host?.frameWidth ?? 0)))
        x: corner.right ? 0 : cropX
        y: corner.bottom ? 0 : cropY
        width: Math.max(0, corner.width - cropX)
        height: Math.max(0, corner.height - cropY)
        clip: true
        FrameArc {
            x: -parent.x
            y: -parent.y
            width: corner.width
            atBottom: corner.bottom
            atRight: corner.right
            paintColor: corner.fill
        }
    }
}
