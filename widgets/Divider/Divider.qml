pragma ComponentBehavior: Bound

import QtQuick
import Yasb.Bar
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "../../shell/BrutShell/Model.js" as Model

// Bar-background-aware visual divider/spacer between bar widgets (renders without a raised button chip).
// Automatically computes luminance of the actual bar or frame surface behind it so it remains crisp
// on both light Paper bars and dark Night / Matugen bars, while honoring explicit foreground overrides.
Item {
    id: divider

    required property BarBase bar

    readonly property QtObject settings: QtObject {
        property string dividerStyle: "line" // "line", "dots", "dash", "pill", "spacer"
        property bool autoHide: true
        property int length: 16
        property int thickness: 2
        property int opacity: 70
        property color textColor: divider.autoColor
    }

    readonly property var barSpec: Shell.bars.find(b => b.id === bar.name) ?? null
    readonly property color barSurfaceColor: {
        const mode = barSpec?.style ?? "island"
        if (mode === "frame" || mode === "border")
            return Model.resolvedColor(Skin.current, barSpec?.frame?.color ?? barSpec?.frameColor, "frame")
        return Model.resolvedColor(Skin.current, barSpec?.color, "paper")
    }
    readonly property real surfaceLuma: 0.2126 * barSurfaceColor.r + 0.7152 * barSurfaceColor.g + 0.0722 * barSurfaceColor.b
    readonly property color autoColor: surfaceLuma > 0.45 ? Skin.current.ink : Skin.current.text

    readonly property Item hostLoader: divider.parent
    readonly property Item slotContainer: hostLoader ? hostLoader.parent : null
    readonly property bool hasVisibleNeighbors: {
        if (!slotContainer) return true
        const kids = slotContainer.children
        if (!kids || !kids.length) return true
        let myIdx = -1
        const items = []
        for (let i = 0; i < kids.length; ++i) {
            const ch = kids[i]
            if (!ch || ch.modelData === undefined) continue
            if (ch === hostLoader) myIdx = items.length
            items.push(ch)
        }
        if (myIdx < 0) return true
        const isRealVisible = ch => {
            if (!ch || !ch.visible) return false
            const wName = Model.widgetId(ch.modelData?.name ?? "")
            if (wName === "BrutHotkeys" || wName === "Divider") return false
            if (ch.item && ch.item.shown !== undefined && !ch.item.shown) return false
            const sz = divider.vertical ? ch.height : ch.width
            const imp = ch.item ? (divider.vertical ? ch.item.implicitHeight : ch.item.implicitWidth) : sz
            return sz > 0 || imp > 0
        }
        let hasAfter = false
        for (let i = myIdx + 1; i < items.length; ++i) {
            if (isRealVisible(items[i])) { hasAfter = true; break }
        }
        if (!hasAfter) return false
        for (let i = myIdx - 1; i >= 0; --i) {
            const ch = items[i]
            const wName = Model.widgetId(ch.modelData?.name ?? "")
            if (wName === "Divider") {
                if (ch.visible) return false
                continue
            }
            if (isRealVisible(ch)) return true
        }
        return false
    }
    readonly property bool shown: !settings.autoHide || hasVisibleNeighbors

    readonly property bool vertical: bar.vertical
    readonly property int cleanLen: Math.max(8, Math.min(36, settings.length))
    readonly property int cleanThick: Math.max(1, Math.min(6, settings.thickness))
    readonly property real paintAlpha: Math.max(0.15, Math.min(1, settings.opacity / 100.0))

    visible: shown
    implicitWidth: !shown ? 0
        : settings.dividerStyle === "spacer"
            ? (vertical ? 4 : cleanLen)
            : (vertical ? cleanLen : Math.max(6, cleanThick + 4))
    implicitHeight: !shown ? 0
        : settings.dividerStyle === "spacer"
            ? (vertical ? cleanLen : 4)
            : (vertical ? Math.max(6, cleanThick + 4) : cleanLen)

    // Solid line or rounded pill
    Rectangle {
        visible: divider.settings.dividerStyle === "line" || divider.settings.dividerStyle === "pill"
        anchors.centerIn: parent
        width: divider.vertical ? divider.cleanLen : divider.cleanThick
        height: divider.vertical ? divider.cleanThick : divider.cleanLen
        radius: divider.settings.dividerStyle === "pill" ? Math.ceil(divider.cleanThick / 2) : 0
        color: divider.settings.textColor
        opacity: divider.paintAlpha
    }

    // Three dots along the cross axis
    Item {
        visible: divider.settings.dividerStyle === "dots"
        anchors.centerIn: parent
        width: divider.vertical ? divider.cleanLen : divider.cleanThick + 2
        height: divider.vertical ? divider.cleanThick + 2 : divider.cleanLen
        opacity: divider.paintAlpha
        Repeater {
            model: 3
            delegate: Rectangle {
                required property int index
                readonly property int dotSize: Math.max(3, divider.cleanThick + 1)
                readonly property int span: Math.max(0, divider.cleanLen - dotSize)
                width: dotSize
                height: dotSize
                radius: dotSize / 2
                color: divider.settings.textColor
                x: divider.vertical ? Math.round(span * index / 2) : Math.round((parent.width - width) / 2)
                y: divider.vertical ? Math.round((parent.height - height) / 2) : Math.round(span * index / 2)
            }
        }
    }

    // Two crisp neo-brutalist dashes
    Item {
        visible: divider.settings.dividerStyle === "dash"
        anchors.centerIn: parent
        width: divider.vertical ? divider.cleanLen : divider.cleanThick
        height: divider.vertical ? divider.cleanThick : divider.cleanLen
        opacity: divider.paintAlpha
        Repeater {
            model: 2
            delegate: Rectangle {
                required property int index
                readonly property int segLen: Math.max(3, Math.floor((divider.cleanLen - 4) / 2))
                width: divider.vertical ? segLen : divider.cleanThick
                height: divider.vertical ? divider.cleanThick : segLen
                radius: 1
                color: divider.settings.textColor
                x: divider.vertical ? (index === 0 ? 0 : divider.cleanLen - segLen) : 0
                y: divider.vertical ? 0 : (index === 0 ? 0 : divider.cleanLen - segLen)
            }
        }
    }
}
