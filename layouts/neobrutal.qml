pragma ComponentBehavior: Bound

import QtQuick
import QtQml.Models
import Yasb
import Yasb.Bar
import "../shell/BrutSkin"
import "../shell/BrutShell"
import "../shell/BrutShell/Model.js" as Model
import "../shell/BrutMenu"

// Neo-brutalism: no bar strip. Each slot is a paper island with a thick outline and a hard shadow, and each
// widget in it sits on a raised chip.
Bar {
    id: bar

    // Use the shell's per-display scan so screen capture overlays stay transparent
    // to fullscreen detection. Keep the appbar registered during games.
    readonly property bool covered: Shell.screenCovered(Qt.application.screens.find(s => s.name === bar.screenName) ?? bar.Window.window?.screen)
    visible: !covered
    readonly property var barWindow: bar.Window.window
    function syncVisibility() {
        Shell.syncBarVisibility(barWindow, covered)
    }
    onCoveredChanged: Qt.callLater(syncVisibility)
    onBarWindowChanged: Qt.callLater(syncVisibility)
    Connections {
        target: bar.barWindow
        function onVisibleChanged() {
            if (bar.covered && bar.barWindow?.visible) Qt.callLater(bar.syncVisibility)
        }
    }

    readonly property var spec: Shell.bars.find(b => b.id === bar.name)
    readonly property string mode: spec?.style ?? "island"
    readonly property var frame: spec?.frame
    readonly property int inset: frame && spec && mode !== "frame" ? Math.max(0, Math.min(8 + (spec.gap ?? 0), (vertical ? width : height) - spec.thickness)) : 0
    readonly property int cross: (vertical ? width : height) - inset
    readonly property bool compact: cross < 40
    readonly property int frameWidth: mode === "frame" ? cross : 8
    readonly property int startClearance: Model.extraTrim(Shell.bars, spec, vertical ? "top" : "left", screenName, Qt.application.screens[0]?.name)
    readonly property int endClearance: Model.extraTrim(Shell.bars, spec, vertical ? "bottom" : "right", screenName, Qt.application.screens[0]?.name)
    readonly property color paper: Model.resolvedColor(Skin.live, spec?.color, "paper")

    // Re-apply scoped widget settings & colors immediately whenever config.yaml updates,
    // even when YASB does not recreate the bar (e.g., edits stored in the header comment).
    onSpecChanged: Qt.callLater(applyOptions)

    // WidgetSlot creates each widget with its own Settings object, including
    // stock YASB widgets. Apply overrides once after the synchronous loaders run.
    Component.onCompleted: {
        Shell.barInstances = Shell.barInstances.concat([bar])
        if (!Shell.desktopTheme) Shell.desktopTheme = bar.theme
        if (!Shell.hostBar) Shell.hostBar = bar
        if (!Shell.source) Shell.refreshSource()
        if (typeof Shell.checkFirstRun === "function") Shell.checkFirstRun()
        if (typeof Shell.raiseHotzones === "function") Shell.raiseHotzones()
        Qt.callLater(applyOptions)
    }
    Component.onDestruction: {
        if (Shell) Shell.barInstances = Shell.barInstances.filter(item => item && item !== bar)
        if (Shell.hostBar === bar) Shell.hostBar = null
    }
    property bool _optionsAppliedOnce: false
    property var _paintedKeys: ({})

    function visibleKeysForSlot(slotName) {
        return (spec?.[slotName] ?? []).filter(w => !Model.isWidgetDisabled(spec, w))
    }

    readonly property bool colorful: Shell.state?.colorfulWidgets === true
    function chipFillFor(name, paletteOverride, darkOverride) {
        const pal = paletteOverride ?? Skin.live
        const group = Model.groupOf(spec, name)
        const leader = mode === "frame" ? name : (group?.[0] ?? name)
        const leaderType = Model.widgetType(leader)
        const fill = spec?.paint?.[leader]?.background
        if (fill) return Model.resolvedColor(pal, fill, "face")
        const tone = colorful && Model.colorfulTone(leaderType)
        if (tone && pal[tone]) return pal[tone]
        const specKey = chipToneKeys[leaderType]
        if (!specKey) return paletteOverride ? (pal.face ?? chipColor) : chipColor
        if (Array.isArray(specKey)) {
            if (!paletteOverride) return Skin.live.adaptive(specKey[0], specKey[1])
            const key = darkOverride ? specKey[1] : specKey[0]
            return pal[key] ?? pal.face
        }
        return pal[specKey] ?? (paletteOverride ? pal.face : chipColor)
    }

    function autoForegroundFor(name) {
        const t = Skin.blend
        if (t < 1 && Skin._fromPalette && Skin._toPalette) {
            const c0 = Skin.chipText(chipFillFor(name, Skin._fromPalette, Skin._fromDark))
            const c1 = Skin.chipText(chipFillFor(name, Skin._toPalette, Skin._toDark))
            return Skin.lerpColor(c0, c1, t)
        }
        return Skin.chipText(chipFillFor(name))
    }

    function applyOptions() {
        let appliedAny = false
        for (const slot of slots) {
            const keys = visibleKeysForSlot(slot.name)
            let keyIdx = 0
            for (const loader of slot.content.children) {
                if (!loader.item || !loader.modelData) continue
                appliedAny = true
                // Collapse hidden widgets cleanly (including zero-size BrutHotkeys) so Row/Column never leaves a ghost spacing gap.
                if (loader.item.shown !== undefined) {
                    loader.visible = Qt.binding(() => loader.status === Loader.Ready && !!loader.item?.shown)
                }
                if (loader.modelData.name === "BrutHotkeys") continue
                const base = Model.widgetId(loader.modelData.name)
                const name = (keyIdx < keys.length && Model.widgetType(keys[keyIdx]) === base) ? keys[keyIdx++] : base
                // Skip whole-widget scaling feedback on Divider and Taskbar (Taskbar animates each individual dock icon).
                if (base !== "Divider" && base !== "Taskbar") {
                    const existingFx = Array.from(loader.children ?? []).find(ch => ch.objectName === "widget-feedback")
                    if (!existingFx) feedback.createObject(loader, {parent: loader, instanceKey: name})
                    else existingFx.instanceKey = name
                }
                if (!loader.item.settings) continue
                const overrides = spec?.settings?.[name] ?? {}
                if (_optionsAppliedOnce) {
                    const defs = Model.options[base] ?? {}
                    for (const key of Object.keys(defs)) {
                        if (loader.item.settings[key] !== undefined && overrides[key] === undefined) {
                            const defVal = Array.isArray(defs[key]) ? defs[key][0] : defs[key]
                            if (defVal !== undefined) loader.item.settings[key] = defVal
                        }
                    }
                }
                for (const key of Object.keys(overrides)) {
                    if (loader.item.settings[key] !== undefined)
                        loader.item.settings[key] = overrides[key]
                }
                const color = spec?.paint?.[name]?.foreground
                const colorKeys = base === "BrutClock" ? ["barTextColor"]
                    : (base === "WindowsDesktops" || base === "KomorebiWorkspaces") ? ["activeColor", "inkColor"]
                    : (base === "GlazewmWorkspaces" || base === "MotionWmWorkspaces") ? ["focusedColor", "inkColor"]
                    : base === "Taskbar" ? ["textColor", "indicatorColor", "countTextColor"] : ["textColor"]
                if (color) {
                    _paintedKeys[name] = true
                    for (const key of colorKeys) {
                        if (loader.item.settings[key] !== undefined)
                            loader.item.settings[key] = Qt.binding(() => Model.resolvedColor(Skin.live, color, "text"))
                    }
                } else if (base === "Divider") {
                    if (_paintedKeys[name]) {
                        delete _paintedKeys[name]
                        loader.item.settings.textColor = Qt.binding(() => loader.item.autoColor)
                    }
                } else if (base !== "WindowsDesktops" && base !== "KomorebiWorkspaces" && base !== "GlazewmWorkspaces" && base !== "MotionWmWorkspaces" && base !== "Taskbar" && base !== "Systray") {
                    delete _paintedKeys[name]
                    for (const key of colorKeys) {
                        if (loader.item.settings[key] !== undefined)
                            loader.item.settings[key] = Qt.binding(() => bar.autoForegroundFor(name))
                    }
                } else if (_paintedKeys[name]) {
                    delete _paintedKeys[name]
                    for (const key of colorKeys) {
                        if (loader.item.settings[key] !== undefined)
                            loader.item.settings[key] = Qt.binding(() => bar.theme.colors.text)
                    }
                }
            }
        }
        if (appliedAny) _optionsAppliedOnce = true
    }

    // Passive handlers preserve the native widget's clicks, dragging and wheel actions.
    Component {
        id: feedback
        Item {
            id: fx
            objectName: "widget-feedback"
            property string instanceKey: ""
            anchors.fill: parent
            visible: parent.width > 0 && parent.height > 0
            z: 20
            HoverHandler { id: hover; blocking: false }
            PointHandler {
                id: press
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            }
            // Right-clicking directly over a bar widget opens its dedicated Widget Settings context menu by default.
            // Skip Systray & Taskbar so native Windows tray/app icon right-click menus keep working.
            TapHandler {
                readonly property string wName: fx.instanceKey || (fx.parent?.modelData?.name ? Model.widgetId(fx.parent.modelData.name) : "")
                enabled: !!(Model.barMenuSettings(Shell.state).widgetContextMenu
                    && wName !== "" && Model.widgetType(wName) !== "Systray" && Model.widgetType(wName) !== "Taskbar")
                acceptedButtons: Qt.RightButton
                grabPermissions: PointerHandler.CanTakeOverFromAnything
                onTapped: eventPoint => {
                    const gp = fx.mapToGlobal(eventPoint.position.x, eventPoint.position.y)
                    Shell.openWidgetContextMenu(bar, wName, gp, false)
                }
            }
            Binding {
                target: fx.parent
                property: "scale"
                value: fx.zoom
            }
            // Fit oversize icons on small bars without shrinking the pointer target.
            Binding {
                target: fx.parent?.item ?? null
                property: "scale"
                value: {
                    const item = fx.parent?.item
                    if (!bar.compact || !item) return 1
                    const needed = bar.vertical ? item.implicitWidth : item.implicitHeight
                    const room = bar.chipCrossSize - 2 * bar.chipOutline
                    return Math.max(0.5, Math.min(1, room / Math.max(1, needed)))
                }
            }
            readonly property bool opened: !!(fx.parent?.item?.popupOpen)
            property real zoom: press.active ? 0.94 : opened ? 0.98 : hover.hovered ? 1.035 : 1
            Behavior on zoom { enabled: Motion.speed > 0; NumberAnimation { duration: Motion.ms(95); easing.type: Easing.OutCubic } }
            Rectangle {
                anchors.centerIn: parent
                width: bar.vertical ? Math.max(0, bar.chipCrossSize - 4) : parent.width + 14
                height: bar.vertical ? parent.height + 14 : Math.max(0, bar.chipCrossSize - 4)
                radius: Math.max(0, bar.chipRadius - 2)
                color: fx.opened ? bar.theme.colors.accent : bar.ink
                opacity: press.active ? 0.27 : fx.opened ? 0.22 : hover.hovered ? 0.11 : 0
                Behavior on opacity { enabled: Motion.speed > 0; NumberAnimation { duration: Motion.ms(80) } }
            }
            // Crisp active frame ring + sleek edge bar on the widget chip when its popup is open
            Item {
                objectName: "widget-active-indicator"
                visible: fx.opened
                anchors.centerIn: parent
                width: bar.vertical ? Math.max(0, bar.chipCrossSize - 2) : parent.width + 16
                height: bar.vertical ? parent.height + 16 : Math.max(0, bar.chipCrossSize - 2)
                z: 2

                Rectangle {
                    anchors.fill: parent
                    radius: Math.max(0, bar.chipRadius - 1)
                    color: "transparent"
                    border.width: 2.5
                    border.color: bar.theme.colors.accent
                }

                Rectangle {
                    radius: 2
                    color: bar.theme.colors.accent
                    width: bar.vertical ? 3 : Math.max(14, Math.min(parent.width - 10, 32))
                    height: bar.vertical ? Math.max(14, Math.min(parent.height - 10, 32)) : 3
                    anchors.horizontalCenter: bar.vertical ? undefined : parent.horizontalCenter
                    anchors.verticalCenter: bar.vertical ? parent.verticalCenter : undefined
                    x: bar.vertical ? (bar.edge === "left" ? parent.width - width : 0) : 0
                    y: bar.vertical ? 0 : (bar.edge === "top" ? parent.height - height : 0)
                }
            }
        }
    }

    readonly property color ink: spec?.borderColor
        ? Model.resolvedColor(Skin.live, spec.borderColor, "ink")
        : theme.colors.border
    // Under the islands and popups: a colored slab with its own outline, which shows on a dark wallpaper
    // where a black shadow is lost. Chips cast a plain ink shadow onto the paper.
    property color shadowColor: Skin.live.slab
    property color chipColor: theme.colors.control
    // Static token-name map so individual chips only subscribe to their own color
    // token and never trigger full-bar layout rebuilds during theme transitions.
    // Array entries [lightKey, darkKey] crossfade directly via Skin.live.adaptive().
    readonly property var chipToneKeys: ({
        PowerMenu: "yellow",
        BrutTheme: "slab",
        Systray: "tray",
        Media: "pink",
        Lyrics: ["pink", "face"],
        Cpu: "green",
        Memory: "purple",
        BrutClock: "accent",
        Notifications: "coral",
        Clipboard: ["sky", "face"],
        ClipboardPlus: ["sky", "face"],
        Dashboard: "accent",
        Launcher: "yellow",
        Notes: ["yellow", "face"],
        Tasks: ["teal", "face"],
        Weather: ["sky", "face"],
        WallpaperChooser: ["teal", "face"],
        Pomodoro: "coral",
        NetworkTraffic: ["sky", "face"],
        Privacy: "coral",
        PowerPlan: ["yellow", "face"],
        Bluetooth: ["accent", "face"],
        Display: ["sky", "face"],
        Accessibility: ["purple", "face"],
        AirplaneMode: ["yellow", "face"],
        RecycleBin: ["orange", "face"],
        VolumeBrightness: ["yellow", "face"],
        ScreenTime: ["teal", "face"],
        FileShelf: ["sky", "face"],
        KeyboardInput: ["teal", "face"],
        ActiveKeys: ["yellow", "face"],
        KomorebiControl: ["purple", "face"],
        GlazeWmControl: ["teal", "face"],
        MotionWmControl: ["teal", "face"],
        MotionWmKeybinds: ["yellow", "face"]
    })
    // Neighbors from this list share one chip, with a dot between them
    property list<string> capsule: ["Volume", "Network"]

    property int islandOutline: compact ? 1 : 2
    property int islandShadow: mode === "separated" || mode === "frame" ? 0 : compact ? 1 : 5
    property int islandRadius: spec?.radius ?? 12
    property int islandPadding: compact ? Math.max(2, Math.floor((cross - 14) / 5)) : 6
    property int chipOutline: compact ? 1 : 2
    property int chipShadow: compact ? 1 : 3
    property int chipRadius: Math.min(8, islandRadius)
    // From a widget to the sides of its chip, and between two chips
    property int chipPadding: compact ? 6 : 9
    property int chipGap: spec?.widgetGap ?? (compact ? 5 : 8)

    // Per-bar padding along and across the bar, adapting automatically to edge orientation.
    readonly property int rawCrossOuter: spec?.padOuter ?? islandPadding
    readonly property int rawCrossInner: spec?.padInner ?? islandPadding
    readonly property int rawCrossStart: edge === "top" || edge === "left" ? rawCrossOuter : rawCrossInner
    readonly property int rawCrossEnd: edge === "top" || edge === "left" ? rawCrossInner : rawCrossOuter
    readonly property int maxCrossPadRoom: Math.max(0, cross - islandShadow - 12)
    readonly property int crossPadSum: rawCrossStart + rawCrossEnd
    readonly property int effCrossStart: crossPadSum > maxCrossPadRoom && crossPadSum > 0
        ? Math.floor(rawCrossStart * maxCrossPadRoom / crossPadSum) : rawCrossStart
    readonly property int effCrossEnd: crossPadSum > maxCrossPadRoom && crossPadSum > 0
        ? Math.floor(rawCrossEnd * maxCrossPadRoom / crossPadSum) : rawCrossEnd
    readonly property int chipCrossPos: effCrossStart
    readonly property int chipCrossSize: Math.max(12, cross - islandShadow - effCrossStart - effCrossEnd)
    readonly property int endStartPad: mode === "island"
        ? (spec?.padStart ?? 0) + islandPadding
        : (spec?.padStart ?? islandPadding)
    readonly property int endFinishPad: mode === "island"
        ? (spec?.padEnd ?? 0) + islandPadding
        : (spec?.padEnd ?? islandPadding)

    contextMenu: Component {
        BrutBarMenu {}
    }
    color: "transparent"
    radius: 0
    readonly property bool blurActive: Skin.blurEnabled || Skin.backdropMode !== "none"
    readonly property real surfaceAlpha: Skin.barOpacity
    backdropShapes: {
        if (bar.covered || !blurActive) return []
        const list = []
        if (bar.frame) {
            list.push({
                x: bar.edge === "right" ? bar.width - bar.frameWidth : 0,
                y: bar.edge === "bottom" ? bar.height - bar.frameWidth : 0,
                width: bar.vertical ? bar.frameWidth : bar.width,
                height: !bar.vertical ? bar.frameWidth : bar.height,
                radius: 0
            })
        }
        const ox = bar.edge === "left" ? bar.inset : 0
        const oy = bar.edge === "top" ? bar.inset : 0
        if (bar.mode === "separated") {
            for (const c of bar.shapes.chips) {
                list.push({
                    x: ox + (bar.vertical ? bar.chipCrossPos : c.from),
                    y: oy + (bar.vertical ? c.from : bar.chipCrossPos),
                    width: bar.vertical ? bar.chipCrossSize : Math.max(0, c.to - c.from),
                    height: bar.vertical ? Math.max(0, c.to - c.from) : bar.chipCrossSize,
                    radius: bar.chipRadius
                })
            }
        } else {
            const thick = Math.max(0, bar.cross - bar.islandShadow)
            for (const isl of bar.shapes.islands) {
                list.push({
                    x: ox + (bar.vertical ? 0 : isl.from),
                    y: oy + (bar.vertical ? isl.from : 0),
                    width: bar.vertical ? thick : Math.max(0, isl.to - isl.from),
                    height: bar.vertical ? Math.max(0, isl.to - isl.from) : thick,
                    radius: bar.islandRadius
                })
            }
        }
        return list
    }
    padding: islandPadding + chipPadding + inset
    spacing: 2 * chipPadding + chipShadow + chipGap
    // Room for the island's shadow and per-edge padding, keeping widgets centred on their chips
    topPadding: vertical ? endStartPad + chipPadding + inset + startClearance
        : (edge === "top" ? inset : 0) + effCrossStart
    leftPadding: vertical ? (edge === "left" ? inset : 0) + effCrossStart
        : endStartPad + chipPadding + inset + startClearance
    bottomPadding: vertical ? endFinishPad + chipPadding + inset + islandShadow + endClearance
        : (edge === "bottom" ? inset : 0) + islandShadow + effCrossEnd
    rightPadding: vertical ? (edge === "right" ? inset : 0) + islandShadow + effCrossEnd
        : endFinishPad + chipPadding + inset + islandShadow + endClearance

    readonly property var shapes: measure()

    function measure(): var {
        const islands = []
        const chips = []
        const dots = []
        // The slots register in no set order
        const ordered = [...slots].sort((a, b) => vertical ? a.y - b.y : a.x - b.x)
        for (const slot of ordered) {
            const start = vertical ? topPadding + slot.y + slot.contentStart
                                   : leftPadding + slot.x + slot.contentStart
            const runs = []
            const keys = visibleKeysForSlot(slot.name)
            let keyIdx = 0
            for (const widget of slot.content.children) {
                // The slot's Repeater is a child too, and has no modelData
                if (widget.modelData === undefined)
                    continue
                const base = Model.widgetId(widget.modelData.name)
                if (base === "BrutHotkeys")
                    continue
                const name = (keyIdx < keys.length && Model.widgetType(keys[keyIdx]) === base) ? keys[keyIdx++] : base
                if (!widget.visible)
                    continue
                const size = vertical ? widget.height : widget.width
                if (size <= 0)
                    continue
                if (base === "Divider")
                    continue
                const from = start + (vertical ? widget.y : widget.x)
                const background = spec?.paint?.[name]?.background
                const group = Model.groupOf(spec, name)
                const shared = group?.[0] ?? (!colorful && !background && mode !== "separated" && mode !== "frame" && capsule.includes(base) ? "system" : "")
                const last = runs[runs.length - 1]
                if (shared && last?.shared === shared) {
                    const joint = (last.to + from) / 2
                    // Keep the separator dot only on automatic system capsules, never on user-grouped widgets.
                    if (!group) dots.push(joint)
                    if (mode === "frame") last.segments.push({start: joint - last.from + chipPadding, key: name})
                    last.to = from + size
                } else {
                    runs.push({ from: from, to: from + size, shared: shared,
                        segments: [], key: name })
                }
            }
            if (runs.length === 0)
                continue
            islands.push({
                from: runs[0].from - chipPadding - islandPadding,
                to: runs[runs.length - 1].to + chipPadding + islandPadding
            })
            for (const run of runs)
                chips.push({ from: run.from - chipPadding, to: run.to + chipPadding, key: run.key, segments: run.segments })
        }
        if (mode === "connected")
            return { islands: [{ from: inset + startClearance, to: (vertical ? height : width) - islandShadow - inset - endClearance }], chips, dots }
        return { islands: mode === "separated" || mode === "frame" ? [] : islands, chips, dots }
    }

    // An outlined shape over a solid copy of itself, moved down and right
    component Slab: Item {
        id: slab_

        property color fill
        property color ink
        property color slab: ink
        property real radius
        property int outline
        property int depth
        property var segments: []

        Rectangle {
            x: slab_.depth
            y: slab_.depth
            width: slab_.width
            height: slab_.height
            radius: slab_.radius
            color: slab_.slab
            border.width: slab_.outline
            border.color: slab_.ink
        }

        Rectangle {
            anchors.fill: parent
            radius: slab_.radius
            color: slab_.fill
            Repeater {
                model: slab_.segments
                delegate: Rectangle {
                    required property var modelData
                    x: bar.vertical ? slab_.outline : modelData.start
                    y: bar.vertical ? modelData.start : slab_.outline
                    width: slab_.width - x - slab_.outline
                    height: slab_.height - y - slab_.outline
                    color: bar.chipFillFor(modelData.key)
                    topRightRadius: bar.vertical ? 0 : Math.max(0, slab_.radius - slab_.outline)
                    bottomLeftRadius: bar.vertical ? Math.max(0, slab_.radius - slab_.outline) : 0
                    bottomRightRadius: Math.max(0, slab_.radius - slab_.outline)
                }
            }
            border.width: slab_.outline
            border.color: slab_.ink
        }
    }

    // One native surface per edge. Frame paint never competes for z-order
    // with another window on the same edge, even under a centered dock.
    Rectangle {
        parent: bar.background
        visible: !!bar.frame
        objectName: "frame-edge"
        width: bar.vertical ? bar.frameWidth : bar.width
        height: !bar.vertical ? bar.frameWidth : bar.height
        x: bar.edge === "right" ? bar.width - width : 0
        y: bar.edge === "bottom" ? bar.height - height : 0
        color: Qt.alpha(Model.resolvedColor(Skin.live, bar.frame?.color, "frame"), bar.surfaceAlpha)
        // Optional inner workspace border line when a custom bar outline color is configured on a frame bar.
        Rectangle {
            visible: !!bar.spec?.borderColor && bar.mode === "frame"
            color: bar.ink
            width: bar.vertical ? 2 : bar.width
            height: bar.vertical ? bar.height : 2
            x: bar.edge === "left" ? bar.frameWidth - 2 : 0
            y: bar.edge === "top" ? bar.frameWidth - 2 : 0
        }
        // Only the lower-priority edge draws a seam in independent mode.
        Repeater {
            model: bar.frame && !bar.frame.joined ? Model.sideEdges(bar.edge) : []
            delegate: Rectangle {
                required property int index
                required property string modelData
                visible: (bar.spec?.trim?.[modelData] ?? 0) > 0
                color: bar.ink
                width: bar.vertical ? bar.frameWidth : 2
                height: bar.vertical ? 2 : bar.frameWidth
                x: !bar.vertical && index === 1 ? bar.width - width : 0
                y: bar.vertical && index === 1 ? bar.height - height : 0
            }
        }
    }

    // Continue the adjacent edge inside a full-length island host. Its
    // widgets paint last so the frame can never cover a button.
    Repeater {
        parent: bar.background
        model: bar.frame && bar.mode !== "frame" && bar.mode !== "border" ? [bar.frame.start, bar.frame.end] : []
        delegate: Item {
            id: join
            required property var modelData
            required property int index
            readonly property bool atRight: bar.vertical ? bar.edge === "right" : index === 1
            readonly property bool atBottom: bar.vertical ? index === 1 : bar.edge === "bottom"
            readonly property int dx: bar.vertical ? bar.frameWidth : modelData.width
            readonly property int dy: bar.vertical ? modelData.width : bar.frameWidth
            width: bar.width
            height: bar.height
            clip: true
            Rectangle {
                visible: join.modelData.width > 0
                width: bar.vertical ? bar.width - bar.frameWidth : Math.max(0, join.dx)
                height: bar.vertical ? Math.max(0, join.dy) : bar.height - bar.frameWidth
                x: bar.vertical ? (join.atRight ? 0 : bar.frameWidth) : (join.atRight ? bar.width - width : 0)
                y: bar.vertical ? (join.atBottom ? bar.height - height : 0) : (join.atBottom ? 0 : bar.frameWidth)
                color: Qt.alpha(Model.resolvedColor(Skin.live, join.modelData.capColor, "frame"), bar.surfaceAlpha)
            }
            FrameArc {
                width: join.modelData.radius
                atRight: join.atRight
                atBottom: join.atBottom
                x: atRight ? bar.width - join.dx - width : join.dx
                y: atBottom ? bar.height - join.dy - height : join.dy
                paintColor: Qt.alpha(Model.resolvedColor(Skin.live, join.modelData.color, "frame"), bar.surfaceAlpha)
            }
        }
    }

    // Only horizontal edges own the two inner corners on their side.
    Instantiator {
        model: bar.frame && !bar.vertical && bar.Window.window ? [bar.frame.start, bar.frame.end] : []
        delegate: FrameCorner { host: bar }
    }

    Item {
        parent: bar.background
        anchors.fill: parent
        z: 1
        anchors.topMargin: bar.edge === "top" ? bar.inset : 0
        anchors.leftMargin: bar.edge === "left" ? bar.inset : 0

        Repeater {
            model: bar.shapes.islands

            delegate: Slab {
                required property var modelData
                readonly property real thickness: bar.cross - bar.islandShadow

                x: bar.vertical ? 0 : modelData.from
                y: bar.vertical ? modelData.from : 0
                width: bar.vertical ? thickness : modelData.to - modelData.from
                height: bar.vertical ? modelData.to - modelData.from : thickness
                fill: Qt.alpha(bar.paper, bar.surfaceAlpha)
                ink: bar.ink
                slab: bar.shadowColor
                radius: bar.islandRadius
                outline: bar.islandOutline
                depth: bar.islandShadow
            }
        }

        Repeater {
            model: bar.shapes.chips

            delegate: Slab {
                required property var modelData
                readonly property real thickness: bar.chipCrossSize

                x: bar.vertical ? bar.chipCrossPos : modelData.from
                y: bar.vertical ? modelData.from : bar.chipCrossPos
                width: bar.vertical ? thickness : modelData.to - modelData.from
                height: bar.vertical ? modelData.to - modelData.from : thickness
                segments: modelData.segments
                fill: bar.chipFillFor(modelData.key)
                slab: bar.mode === "separated" && bar.spec?.color ? bar.paper : bar.ink
                ink: bar.ink
                radius: bar.chipRadius
                outline: bar.chipOutline
                depth: bar.chipShadow
            }
        }

        Repeater {
            model: bar.shapes.dots

            delegate: Rectangle {
                required property real modelData
                readonly property real middle: bar.chipCrossPos + bar.chipCrossSize / 2

                x: Math.round((bar.vertical ? middle : modelData) - width / 2)
                y: Math.round((bar.vertical ? modelData : middle) - height / 2)
                width: 4
                height: 4
                radius: 2
                color: bar.theme.colors.textTertiary
            }
        }
    }
}
