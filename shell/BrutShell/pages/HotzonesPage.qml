pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Controls.Basic
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

// Neo-brutalist Hotzones settings page:
// - Starts completely empty by default (no auto-populated presets)
// - Interactive monitor map: click any edge/corner pad (stays unassigned until you pick a popup!)
//   OR add a FREE custom hotzone and drag & resize it directly anywhere on the monitor map
// - Focused inspector card for the selected hotzone
Column {
    id: page

    required property var win
    required property Look kit

    property int selectedIndex: 0
    property string actionTab: "popups"
    property string selectedIntegration: "motionwm"

    readonly property var hzConfig: Model.hotzoneSettings(win.draft)
    readonly property var zones: hzConfig.zones
    readonly property var currentZone: zones[selectedIndex] ?? null
    readonly property string currentZoneId: currentZone?.id ?? ""
    readonly property var selectedTarget: Model.hotzoneTarget(currentZone)
    readonly property string motionCommand: currentZone?.motionCommand || ""
    readonly property bool switcher: motionCommand.startsWith("switcher ")
    readonly property string scope: motionCommand.split(" --scope ")[1] || ""
    readonly property var screenChoices: ["**", "primary"].concat(Qt.application.screens.map(s => s.name).filter(Boolean))
    readonly property var integrationProviders: [
        {
            id: "motionwm",
            name: "MotionWM",
            icon: "\ue7f4",
            tone: "teal",
            subtitle: "Optional tiling window manager. Commands stay inactive unless MotionWM is running."
        }
    ]

    function syncActionTab() {
        actionTab = currentZone?.motionCommand ? "integrations" : "popups"
    }

    Component.onCompleted: syncActionTab()
    onCurrentZoneIdChanged: syncActionTab()

    readonly property var directSlots: [
        { edge: "top-left", label: "Top-Left" },
        { edge: "top", label: "Top" },
        { edge: "top-right", label: "Top-Right" },
        { edge: "left", label: "Left" },
        { edge: "right", label: "Right" },
        { edge: "bottom-left", label: "Bottom-Left" },
        { edge: "bottom", label: "Bottom" },
        { edge: "bottom-right", label: "Bottom-Right" },
        { edge: "free", label: "Free (custom box)" }
    ]

    spacing: 16

    function ensureHotzones() {
        if (!win.draft.hotzones) win.draft.hotzones = { enabled: false, zones: [] }
        if (!Array.isArray(win.draft.hotzones.zones)) win.draft.hotzones.zones = []
        return win.draft.hotzones
    }

    function setMasterEnabled(val) {
        const h = ensureHotzones()
        h.enabled = !!val
        selectedIndex = Math.min(selectedIndex, Math.max(0, h.zones.length - 1))
        win.refresh()
    }

    function clearAllZones() {
        win.askConfirm(
            "Clear all hotzones?",
            "Remove all configured hotzones?",
            "Clear all",
            () => {
                const h = ensureHotzones()
                h.zones = []
                page.selectedIndex = 0
                page.win.refresh()
            }
        )
    }

    // Clicking an empty edge/corner creates an UNASSIGNED zone (popup: "", enabled: false)
    // so nothing is assigned until the user explicitly chooses what to put there!
    function selectOrCreateAt(edgeName) {
        const h = ensureHotzones()
        const existingIdx = h.zones.findIndex(z => z.edge === edgeName)
        if (existingIdx >= 0) {
            selectedIndex = existingIdx
            return
        }
        h.enabled = true
        const created = Model.newHotzone(h.zones, "", edgeName, "center")
        h.zones = h.zones.concat([created])
        selectedIndex = h.zones.length - 1
        win.refresh()
    }

    function addHotzone() {
        const h = ensureHotzones()
        h.enabled = true
        h.zones = h.zones.concat([Model.newHotzone(h.zones, "")])
        selectedIndex = h.zones.length - 1
        win.refresh()
    }

    function addFreeHotzone() {
        const h = ensureHotzones()
        h.enabled = true
        h.zones = h.zones.concat([Model.newFreeHotzone(h.zones, "")])
        selectedIndex = h.zones.length - 1
        win.refresh()
    }

    function patchZone(index, patch) {
        const h = ensureHotzones()
        if (!h.zones[index]) return
        const prev = h.zones[index]
        const next = Object.assign({}, prev, patch)
        if (patch.popup) {
            delete next.motionCommand
            if (patch.popup !== prev.popup) delete next.options
        }
        if (patch.motionCommand) {
            next.popup = ""
            delete next.options
        }
        if (Model.hotzoneTarget(next) && !Model.hotzoneTarget(prev) && patch.enabled === undefined) {
            next.enabled = true
        }
        if (patch.edge !== undefined && patch.edge !== prev.edge) {
            if (Model.isFree(patch.edge)) {
                next.fx = next.fx ?? 0.35
                next.fy = next.fy ?? 0.0
                next.fw = next.fw ?? 0.30
                next.fh = next.fh ?? 0.08
            } else if (Model.isCorner(patch.edge)) {
                next.length = Math.max(16, Math.min(96, 28))
                next.thickness = 28
                next.align = "center"
            } else {
                next.length = next.popup === "dashboard" && patch.edge === "top" ? 340 : 180
                next.thickness = 6
            }
        }
        h.zones[index] = next
        win.refresh()
    }

    readonly property string currentPopup: currentZone?.popup ?? ""
    readonly property var currentPopupOpts: Model.hotzonePopupOptions(currentPopup, currentZone?.options)

    function patchZoneOption(index, key, val) {
        const h = ensureHotzones()
        if (!h.zones[index]) return
        const prev = h.zones[index]
        const nextOpts = Object.assign({}, prev.options ?? {})
        nextOpts[key] = val
        h.zones[index] = Object.assign({}, prev, { options: nextOpts })
        win.refresh()
    }

    function removeZone(index) {
        const h = ensureHotzones()
        const target = h.zones[index]
        if (!target) return
        const pName = Model.hotzoneTarget(target)?.name ?? "Unassigned"
        win.askConfirm(
            "Remove hotzone?",
            "Remove the " + pName + " hotzone at " + locationLabel(target.edge) + "?",
            "Remove hotzone",
            () => {
                h.zones.splice(index, 1)
                page.selectedIndex = Math.min(page.selectedIndex, Math.max(0, h.zones.length - 1))
                page.win.refresh()
            }
        )
    }

    function locationLabel(edgeName) {
        return ({
            "top": "Top edge", "bottom": "Bottom edge", "left": "Left edge", "right": "Right edge",
            "top-left": "Top-Left corner", "top-right": "Top-Right corner",
            "bottom-left": "Bottom-Left corner", "bottom-right": "Bottom-Right corner",
            "free": "Free zone"
        })[edgeName] ?? edgeName
    }

    // Live Free-zone drag/draw state shared with the bottom sliders so Left/Top/Width/Height update in real time
    property int liveDragIdx: -1
    property real liveDragFx: 0.35
    property real liveDragFy: 0.0
    property real liveDragFw: 0.30
    property real liveDragFh: 0.08
    readonly property real shownFx: liveDragIdx === selectedIndex ? liveDragFx : (currentZone?.fx ?? 0.35)
    readonly property real shownFy: liveDragIdx === selectedIndex ? liveDragFy : (currentZone?.fy ?? 0.0)
    readonly property real shownFw: liveDragIdx === selectedIndex ? liveDragFw : (currentZone?.fw ?? 0.30)
    readonly property real shownFh: liveDragIdx === selectedIndex ? liveDragFh : (currentZone?.fh ?? 0.08)

    function zoneForEdge(edgeName) {
        return zones.find(z => z.edge === edgeName) ?? null
    }

    component CardBox: Rectangle {
        id: box
        default property alias content: inner.data
        property string heading: ""
        property string subtitle: ""
        width: page.width
        implicitHeight: inner.implicitHeight + 34
        color: page.kit.face
        border.width: 2
        border.color: page.kit.ink
        radius: 14
        Column {
            id: inner
            x: 20; y: 16
            width: parent.width - 40
            spacing: 14
            Column {
                visible: box.heading !== ""
                width: parent.width; spacing: 2
                Text { text: box.heading; font: page.kit.titleFont; color: page.kit.text }
                Text { visible: box.subtitle !== ""; width: parent.width; wrapMode: Text.WordWrap; text: box.subtitle; font: page.kit.smallFont; color: page.kit.secondary }
            }
        }
    }

    // ==================== 1. MASTER SWITCH CARD ====================
    CardBox {
        Item {
            width: parent.width; height: 42
            Row {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 332
                spacing: 12
                BrutSwitch {
                    objectName: "hz-master-enable"
                    look: page.kit
                    anchors.verticalCenter: parent.verticalCenter
                    checked: page.hzConfig.enabled
                    Accessible.name: "Enable edge and corner hotzones"
                    onClicked: page.setMasterEnabled(!checked)
                }
                Column {
                    width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { text: "Enable mouse-hover hotzones"; font: page.kit.strongFont; color: page.kit.text }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: "Pick an edge, corner or free zone, then assign a shell popup or integration action."
                        font: page.kit.smallFont; color: page.kit.secondary
                    }
                }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                Raised {
                    objectName: "hz-clear-all"
                    visible: page.zones.length > 0
                    look: page.kit; height: 34; label: "Clear all"; fill: page.kit.coral
                    onClicked: page.clearAllZones()
                }
                Raised {
                    objectName: "hz-add-free"
                    look: page.kit; height: 34; glyph: "\ue7c2"; label: "+ Free zone"; fill: page.kit.yellow
                    onClicked: page.addFreeHotzone()
                }
                Raised {
                    objectName: "hz-add"
                    look: page.kit; height: 34; label: "+ Edge zone"; fill: page.kit.green
                    onClicked: page.addHotzone()
                }
            }
        }
    }

    // ==================== 2. INTERACTIVE MONITOR MAP (EDGES, CORNERS & FREE DRAG/RESIZE BOXES) ====================
    CardBox {
        heading: "Interactive Monitor Hotzone Map"
        subtitle: "Click any corner/edge pad to place an unassigned slot, or click + Free zone and drag/resize the box anywhere on the screen map."

        Rectangle {
            width: parent.width; height: 276; radius: 12
            color: page.kit.inset; border.width: 2; border.color: page.kit.ink

            // Simulated monitor canvas
            Rectangle {
                id: screenMap
                objectName: "hz-screen-map"
                anchors.centerIn: parent
                width: Math.min(580, parent.width - 36)
                height: 244
                radius: 12
                color: page.kit.paper
                border.width: 3; border.color: page.kit.ink
                clip: true

                // Subtle 10% guide grid for free-zone placement
                Repeater {
                    model: 9
                    delegate: Rectangle {
                        required property int index
                        x: Math.round(screenMap.width * (index + 1) / 10)
                        y: 0; width: 1; height: screenMap.height
                        color: page.kit.ink; opacity: 0.08
                    }
                }
                Repeater {
                    model: 5
                    delegate: Rectangle {
                        required property int index
                        x: 0; y: Math.round(screenMap.height * (index + 1) / 6)
                        width: screenMap.width; height: 1
                        color: page.kit.ink; opacity: 0.08
                    }
                }

                // Center status readout
                Column {
                    anchors.centerIn: parent; spacing: 4
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: page.zones.length === 0
                            ? "No hotzones yet"
                            : page.hzConfig.enabled
                                ? (page.zones.filter(z => z.enabled && Model.hotzoneTarget(z)).length + " active · " + page.zones.length + " total")
                                : "Hotzones paused"
                        font: page.kit.strongFont; color: page.kit.text
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Click an edge/corner or drag a Free zone box"
                        font: page.kit.smallFont; color: page.kit.secondary
                    }
                }

                // Direct-click fixed edge/corner pads
                component LocationPad: AbstractButton {
                    id: pad
                    required property string edgeId
                    required property string fallbackLabel
                    readonly property var zone: page.zoneForEdge(edgeId)
                    readonly property int zIdx: page.zones.findIndex(z => z.edge === edgeId)
                    readonly property bool isSel: zIdx >= 0 && zIdx === page.selectedIndex
                    readonly property var pMeta: Model.hotzoneTarget(zone)
                    readonly property bool assigned: !!pMeta
                    readonly property bool live: !!zone && zone.enabled && assigned && page.hzConfig.enabled

                    objectName: "hz-pad-" + edgeId
                    onClicked: page.selectOrCreateAt(edgeId)
                    Accessible.name: fallbackLabel + (pMeta ? (" · " + pMeta.name) : zone ? " · Unassigned" : " · Empty")
                    ToolTip.visible: hovered
                    ToolTip.text: fallbackLabel + (pMeta ? (" → " + pMeta.name) : zone ? " (choose action below)" : " (click to select slot)")
                    ToolTip.delay: 200

                    background: Rectangle {
                        radius: 7
                        color: pad.live
                            ? Model.resolvedColor(Skin.current, pad.pMeta?.tone, "accent")
                            : pad.zone && !pad.assigned
                                ? page.kit.yellow
                                : pad.hovered ? page.kit.highlight : page.kit.inset
                        border.width: pad.isSel ? 3 : 2
                        border.color: pad.isSel ? page.kit.accent : page.kit.ink
                        opacity: pad.zone && !pad.zone.enabled && pad.assigned ? 0.65 : 1
                    }
                    contentItem: Item {
                        anchors.fill: parent
                        Row {
                            anchors.centerIn: parent; spacing: 4
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: pad.pMeta ? pad.pMeta.icon : (pad.zone ? "?" : "+")
                                font.family: pad.pMeta ? page.kit.iconFont.family : "Segoe UI"
                                font.pixelSize: 12; font.weight: Font.Black
                                color: (pad.live || (pad.zone && !pad.assigned)) ? page.kit.onFill : page.kit.text
                            }
                            Text {
                                visible: pad.width >= 76
                                anchors.verticalCenter: parent.verticalCenter
                                text: pad.pMeta ? pad.pMeta.name : (pad.zone ? "Pick action" : pad.fallbackLabel)
                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                color: (pad.live || (pad.zone && !pad.assigned)) ? page.kit.onFill : page.kit.text
                                elide: Text.ElideRight
                            }
                        }
                    }
                }

                // Click-and-drag directly on open screen map canvas from point X to point Y to draw/reposition a Free zone
                MouseArea {
                    id: canvasDraw
                    objectName: "hz-canvas-draw"
                    anchors.fill: parent
                    z: 2
                    cursorShape: Qt.CrossCursor
                    preventStealing: true
                    property bool drawing: false
                    property real x0: 0
                    property real y0: 0
                    property real x1: 0
                    property real y1: 0
                    onPressed: mouse => {
                        drawing = true
                        x0 = Math.max(0, Math.min(screenMap.width, mouse.x))
                        y0 = Math.max(0, Math.min(screenMap.height, mouse.y))
                        x1 = x0
                        y1 = y0
                    }
                    onPositionChanged: mouse => {
                        if (!pressed || !drawing) return
                        x1 = Math.max(0, Math.min(screenMap.width, mouse.x))
                        y1 = Math.max(0, Math.min(screenMap.height, mouse.y))
                    }
                    onReleased: {
                        if (!drawing) return
                        drawing = false
                        const rx = Math.min(x0, x1)
                        const ry = Math.min(y0, y1)
                        const rw = Math.abs(x1 - x0)
                        const rh = Math.abs(y1 - y0)
                        if (rw < 6 && rh < 6) return
                        let nfx = Math.round(Math.max(0, Math.min(0.99, rx / Math.max(1, screenMap.width))) * 100) / 100
                        let nfy = Math.round(Math.max(0, Math.min(0.99, ry / Math.max(1, screenMap.height))) * 100) / 100
                        let nfw = Math.round(Math.max(0.01, Math.min(1 - nfx, rw / Math.max(1, screenMap.width))) * 100) / 100
                        let nfh = Math.round(Math.max(0.01, Math.min(1 - nfy, rh / Math.max(1, screenMap.height))) * 100) / 100
                        if (nfx <= 0.02) nfx = 0
                        if (nfy <= 0.02) nfy = 0
                        if (nfx + nfw >= 0.975) nfx = Math.round(Math.max(0, 1 - nfw) * 100) / 100
                        if (nfy + nfh >= 0.975) nfy = Math.round(Math.max(0, 1 - nfh) * 100) / 100
                        if (page.currentZone && Model.isFree(page.currentZone.edge)) {
                            page.patchZone(page.selectedIndex, { fx: nfx, fy: nfy, fw: nfw, fh: nfh })
                        } else {
                            const h = page.ensureHotzones()
                            const fresh = Model.newFreeHotzone(h.zones, "")
                            fresh.fx = nfx; fresh.fy = nfy; fresh.fw = nfw; fresh.fh = nfh
                            h.zones.push(fresh)
                            page.selectedIndex = h.zones.length - 1
                            page.win.refresh()
                        }
                    }
                    onCanceled: drawing = false
                }

                // Live rubber-band preview while dragging from point X to point Y on the map
                Rectangle {
                    visible: canvasDraw.drawing && (Math.abs(canvasDraw.x1 - canvasDraw.x0) >= 6 || Math.abs(canvasDraw.y1 - canvasDraw.y0) >= 6)
                    z: 25
                    x: Math.min(canvasDraw.x0, canvasDraw.x1)
                    y: Math.min(canvasDraw.y0, canvasDraw.y1)
                    width: Math.max(6, Math.abs(canvasDraw.x1 - canvasDraw.x0))
                    height: Math.max(6, Math.abs(canvasDraw.y1 - canvasDraw.y0))
                    radius: 6
                    color: Qt.alpha(page.kit.yellow, 0.35)
                    border.width: 2; border.color: page.kit.ink
                }

                // 4 Corners
                LocationPad { z: 8; edgeId: "top-left"; fallbackLabel: "TL"; x: 8; y: 8; width: 90; height: 28 }
                LocationPad { z: 8; edgeId: "top-right"; fallbackLabel: "TR"; x: parent.width - 98; y: 8; width: 90; height: 28 }
                LocationPad { z: 8; edgeId: "bottom-left"; fallbackLabel: "BL"; x: 8; y: parent.height - 36; width: 90; height: 28 }
                LocationPad { z: 8; edgeId: "bottom-right"; fallbackLabel: "BR"; x: parent.width - 98; y: parent.height - 36; width: 90; height: 28 }

                // 4 Edges
                LocationPad { z: 8; edgeId: "top"; fallbackLabel: "Top"; anchors.horizontalCenter: parent.horizontalCenter; y: 8; width: Math.max(120, parent.width - 220); height: 28 }
                LocationPad { z: 8; edgeId: "bottom"; fallbackLabel: "Bottom"; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 36; width: Math.max(120, parent.width - 220); height: 28 }
                LocationPad { z: 8; edgeId: "left"; fallbackLabel: "Left"; x: 8; anchors.verticalCenter: parent.verticalCenter; width: 90; height: Math.max(66, parent.height - 92) }
                LocationPad { z: 8; edgeId: "right"; fallbackLabel: "Right"; x: parent.width - 98; anchors.verticalCenter: parent.verticalCenter; width: 90; height: Math.max(66, parent.height - 92) }

                // Draggable & Resizable FREE Custom Hotzones directly on the monitor map.
                // Updates page-level liveDrag* so sliders track in real time, and auto-orients horizontal <-> vertical rails when dragged across edges!
                Repeater {
                    model: page.zones
                    delegate: Rectangle {
                        id: freeBox
                        required property var modelData
                        required property int index
                        readonly property bool isFree: Model.isFree(modelData.edge)
                        readonly property bool isSel: index === page.selectedIndex
                        readonly property var pMeta: Model.hotzoneTarget(modelData)
                        readonly property bool live: modelData.enabled && !!pMeta && page.hzConfig.enabled

                        property bool interacting: false
                        property real liveFx: modelData.fx ?? 0.35
                        property real liveFy: modelData.fy ?? 0.0
                        property real liveFw: modelData.fw ?? 0.30
                        property real liveFh: modelData.fh ?? 0.08
                        readonly property real curFx: interacting ? liveFx : (modelData.fx ?? 0.35)
                        readonly property real curFy: interacting ? liveFy : (modelData.fy ?? 0.0)
                        readonly property real curFw: interacting ? liveFw : (modelData.fw ?? 0.30)
                        readonly property real curFh: interacting ? liveFh : (modelData.fh ?? 0.08)

                        readonly property int visW: Math.max(14, Math.round(curFw * screenMap.width))
                        readonly property int visH: Math.max(14, Math.round(curFh * screenMap.height))

                        objectName: "hz-free-box-" + index
                        visible: isFree
                        z: isSel ? 20 : 12
                        // Clamp visual x/y with visW/visH so slim 1%-3% edge strips sit flush inside the map
                        // without clipping or forcing an artificial right/bottom margin on the real display.
                        x: Math.max(0, Math.min(screenMap.width - visW, Math.round(curFx * screenMap.width)))
                        y: Math.max(0, Math.min(screenMap.height - visH, Math.round(curFy * screenMap.height)))
                        width: visW
                        height: visH
                        radius: 6
                        color: live
                            ? Qt.alpha(Model.resolvedColor(Skin.current, pMeta?.tone, "accent"), 0.88)
                            : !pMeta
                                ? Qt.alpha(page.kit.yellow, 0.88)
                                : Qt.alpha(page.kit.inset, 0.85)
                        border.width: isSel ? 3 : 2
                        border.color: isSel ? page.kit.ink : page.kit.secondary

                        function publishLive() {
                            page.liveDragIdx = freeBox.index
                            page.liveDragFx = freeBox.liveFx
                            page.liveDragFy = freeBox.liveFy
                            page.liveDragFw = freeBox.liveFw
                            page.liveDragFh = freeBox.liveFh
                        }

                        // Drag entire Free zone box smoothly across X & Y (auto-adapts horizontal <-> vertical orientation near side rails)
                        MouseArea {
                            id: freeDrag
                            objectName: "hz-free-drag-" + freeBox.index
                            anchors.fill: parent
                            preventStealing: true
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.SizeAllCursor
                            property real startFx
                            property real startFy
                            property real origFw
                            property real origFh
                            property point startPt
                            onPressed: mouse => {
                                page.selectedIndex = freeBox.index
                                startFx = freeBox.modelData.fx ?? 0.35
                                startFy = freeBox.modelData.fy ?? 0.0
                                origFw = freeBox.modelData.fw ?? 0.30
                                origFh = freeBox.modelData.fh ?? 0.08
                                freeBox.liveFx = startFx
                                freeBox.liveFy = startFy
                                freeBox.liveFw = origFw
                                freeBox.liveFh = origFh
                                freeBox.interacting = true
                                freeBox.publishLive()
                                startPt = mapToItem(screenMap, mouse.x, mouse.y)
                            }
                            onPositionChanged: mouse => {
                                if (!pressed || !freeBox.interacting) return
                                const cur = mapToItem(screenMap, mouse.x, mouse.y)
                                const cxNorm = Math.max(0, Math.min(1, cur.x / Math.max(1, screenMap.width)))
                                const cyNorm = Math.max(0, Math.min(1, cur.y / Math.max(1, screenMap.height)))
                                let nfw = origFw
                                let nfh = origFh
                                // Auto-switch orientation when dragging a thin edge strip between horizontal (X) and vertical (Y) edges!
                                const wasHorizStrip = origFw >= origFh * 2.0 && origFh <= 0.14
                                const wasVertStrip = origFh >= origFw * 2.0 && origFw <= 0.14
                                const nearLeftOrRight = (cxNorm <= 0.09 || cxNorm >= 0.91) && cyNorm >= 0.14 && cyNorm <= 0.86
                                const nearTopOrBottom = (cyNorm <= 0.12 || cyNorm >= 0.88) && cxNorm >= 0.14 && cxNorm <= 0.86
                                if (wasHorizStrip && nearLeftOrRight) {
                                    nfw = Math.max(0.01, Math.min(0.14, origFh))
                                    nfh = Math.max(0.10, Math.min(0.70, origFw))
                                } else if (wasVertStrip && nearTopOrBottom) {
                                    nfw = Math.max(0.10, Math.min(0.70, origFh))
                                    nfh = Math.max(0.01, Math.min(0.14, origFw))
                                }
                                let nfx = startFx + (cur.x - startPt.x) / Math.max(1, screenMap.width)
                                let nfy = startFy + (cur.y - startPt.y) / Math.max(1, screenMap.height)
                                if (wasHorizStrip && nearLeftOrRight) {
                                    nfx = cxNorm >= 0.5 ? (1 - nfw) : 0
                                    nfy = cyNorm - nfh / 2
                                } else if (wasVertStrip && nearTopOrBottom) {
                                    nfx = cxNorm - nfw / 2
                                    nfy = cyNorm >= 0.5 ? (1 - nfh) : 0
                                }
                                const cleanFw = Math.round(Math.max(0.01, Math.min(1, nfw)) * 100) / 100
                                const cleanFh = Math.round(Math.max(0.01, Math.min(1, nfh)) * 100) / 100
                                const visFracX = Math.max(cleanFw, 14 / Math.max(1, screenMap.width))
                                const visFracY = Math.max(cleanFh, 14 / Math.max(1, screenMap.height))
                                let snappedFx = Math.max(0, Math.min(1 - cleanFw, nfx))
                                let snappedFy = Math.max(0, Math.min(1 - cleanFh, nfy))
                                if (snappedFx <= 0.02) snappedFx = 0
                                else if (snappedFx + visFracX >= 0.985 || snappedFx + cleanFw >= 0.98) snappedFx = Math.max(0, 1 - cleanFw)
                                if (snappedFy <= 0.02) snappedFy = 0
                                else if (snappedFy + visFracY >= 0.985 || snappedFy + cleanFh >= 0.98) snappedFy = Math.max(0, 1 - cleanFh)
                                freeBox.liveFw = cleanFw
                                freeBox.liveFh = cleanFh
                                freeBox.liveFx = Math.round(snappedFx * 100) / 100
                                freeBox.liveFy = Math.round(snappedFy * 100) / 100
                                freeBox.publishLive()
                            }
                            onReleased: {
                                if (!freeBox.interacting) return
                                const nfx = freeBox.liveFx
                                const nfy = freeBox.liveFy
                                const nfw = freeBox.liveFw
                                const nfh = freeBox.liveFh
                                freeBox.interacting = false
                                page.liveDragIdx = -1
                                page.patchZone(freeBox.index, { fx: nfx, fy: nfy, fw: nfw, fh: nfh })
                            }
                            onCanceled: { freeBox.interacting = false; page.liveDragIdx = -1 }
                        }

                        // Label + live bounds indicator inside the Free box
                        Row {
                            anchors.centerIn: parent
                            spacing: 4
                            Text {
                                visible: freeBox.width >= 20
                                anchors.verticalCenter: parent.verticalCenter
                                text: freeBox.pMeta ? freeBox.pMeta.icon : "\ue7c2"
                                font.family: page.kit.iconFont.family; font.pixelSize: 11
                                color: (freeBox.live || !freeBox.pMeta) ? page.kit.onFill : page.kit.text
                            }
                            Text {
                                visible: freeBox.width >= 48
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, Math.max(20, freeBox.width - 36))
                                elide: Text.ElideRight
                                text: freeBox.interacting
                                    ? (Math.round(freeBox.curFx * 100) + "%," + Math.round(freeBox.curFy * 100) + "% · " + Math.round(freeBox.curFw * 100) + "×" + Math.round(freeBox.curFh * 100) + "%")
                                    : (freeBox.pMeta ? freeBox.pMeta.name : "Free")
                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                color: (freeBox.live || !freeBox.pMeta) ? page.kit.onFill : page.kit.text
                            }
                        }

                        // Bottom-right resize grip directly on the Free box (down to 1% × 1%, commits on release)
                        Rectangle {
                            objectName: "hz-free-resize-" + freeBox.index
                            anchors { right: parent.right; bottom: parent.bottom; margins: -3 }
                            width: 16; height: 16; radius: 4
                            color: page.kit.yellow
                            border.width: 2; border.color: page.kit.ink
                            z: 4
                            Text {
                                anchors.centerIn: parent
                                text: "⤢"; font.pixelSize: 9; font.bold: true
                                color: page.kit.onFill
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.SizeFDiagCursor
                                preventStealing: true
                                property real startFw
                                property real startFh
                                property point startPt
                                onPressed: mouse => {
                                    page.selectedIndex = freeBox.index
                                    freeBox.liveFx = freeBox.modelData.fx ?? 0.35
                                    freeBox.liveFy = freeBox.modelData.fy ?? 0.0
                                    startFw = freeBox.modelData.fw ?? 0.30
                                    startFh = freeBox.modelData.fh ?? 0.08
                                    freeBox.liveFw = startFw
                                    freeBox.liveFh = startFh
                                    freeBox.interacting = true
                                    freeBox.publishLive()
                                    startPt = mapToItem(screenMap, mouse.x, mouse.y)
                                }
                                onPositionChanged: mouse => {
                                    if (!pressed || !freeBox.interacting) return
                                    const cur = mapToItem(screenMap, mouse.x, mouse.y)
                                    let nfw = Math.max(0.01, Math.min(1 - freeBox.liveFx, startFw + (cur.x - startPt.x) / Math.max(1, screenMap.width)))
                                    let nfh = Math.max(0.01, Math.min(1 - freeBox.liveFy, startFh + (cur.y - startPt.y) / Math.max(1, screenMap.height)))
                                    if (freeBox.liveFx + nfw >= 0.98) nfw = 1 - freeBox.liveFx
                                    if (freeBox.liveFy + nfh >= 0.98) nfh = 1 - freeBox.liveFy
                                    freeBox.liveFw = Math.round(nfw * 100) / 100
                                    freeBox.liveFh = Math.round(nfh * 100) / 100
                                    freeBox.publishLive()
                                }
                                onReleased: {
                                    if (!freeBox.interacting) return
                                    const nfw = freeBox.liveFw
                                    const nfh = freeBox.liveFh
                                    freeBox.interacting = false
                                    page.liveDragIdx = -1
                                    page.patchZone(freeBox.index, { fw: nfw, fh: nfh })
                                }
                                onCanceled: { freeBox.interacting = false; page.liveDragIdx = -1 }
                            }
                        }
                    }
                }
            }
        }

        // Configured zone selector pills (readable in both Paper & Night even when Off!)
        Flow {
            visible: page.zones.length > 0
            width: parent.width; spacing: 8
            Repeater {
                model: page.zones
                delegate: Raised {
                    required property var modelData
                    required property int index
                    readonly property var meta: Model.hotzoneTarget(modelData)
                    objectName: "hz-select-" + index
                    look: page.kit; height: 30
                    glyph: meta?.icon ?? (Model.isFree(modelData.edge) ? "\ue7c2" : "\ue710")
                    label: (meta ? meta.name : "Unassigned")
                        + " · " + page.locationLabel(modelData.edge).replace(" edge", "").replace(" corner", "")
                        + (!modelData.enabled && meta ? " (Off)" : "")
                    fill: page.selectedIndex === index ? page.kit.yellow : (modelData.enabled && meta ? page.kit.paper : page.kit.inset)
                    onClicked: page.selectedIndex = index
                }
            }
        }
    }

    // ==================== 3. SELECTED ZONE EDITOR CARD ====================
    CardBox {
        visible: !!page.currentZone
        readonly property int zIndex: page.selectedIndex
        readonly property bool isFree: page.currentZone ? Model.isFree(page.currentZone.edge) : false
        readonly property bool isCorner: page.currentZone ? Model.isCorner(page.currentZone.edge) : false
        readonly property bool assigned: !!page.selectedTarget

        // Prompt banner when user clicked a pad / added a zone and hasn't picked a popup yet
        Rectangle {
            objectName: "hz-unassigned-banner"
            visible: !!page.currentZone && !page.selectedTarget
            width: parent.width; height: 40; radius: 9
            color: page.kit.yellow
            border.width: 2; border.color: page.kit.ink
            Text {
                x: 12; width: parent.width - 24; anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: "Choose an action below for this " + page.locationLabel(page.currentZone?.edge ?? "top") + "."
                font: page.kit.strongFont; color: page.kit.onFill
            }
        }

        // Header row with Enable switch, Test & Remove
        Item {
            width: parent.width; height: 36
            Row {
                anchors.verticalCenter: parent.verticalCenter; spacing: 10
                BrutSwitch {
                    objectName: "hz-enable-" + page.selectedIndex
                    look: page.kit; anchors.verticalCenter: parent.verticalCenter
                    enabled: !!page.selectedTarget
                    checked: !!(page.currentZone?.enabled && page.selectedTarget)
                    onClicked: page.patchZone(page.selectedIndex, { enabled: !checked })
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        text: (page.selectedTarget?.name ?? "Unassigned") + "  ·  " + page.locationLabel(page.currentZone?.edge ?? "top")
                        font: page.kit.titleFont; color: page.kit.text
                    }
                    Text {
                        text: page.motionCommand ? "Runs once when you hover or click."
                            : page.currentZone?.popup ? "Move away to close the popup." : "Choose an action below."
                        font: page.kit.smallFont; color: page.kit.secondary
                    }
                }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                Raised {
                    objectName: "hz-test-selected"
                    look: page.kit; height: 30; label: "Test live"; fill: page.kit.sky
                    enabled: !!page.selectedTarget && (!page.motionCommand || Shell.motionWm.online)
                    onClicked: {
                        if (page.motionCommand) {
                            Shell.motionWm.command(page.motionCommand)
                            return
                        }
                        const cz = page.currentZone
                        if (!cz || !cz.popup) return
                        const scrs = Qt.application.screens
                        const disp = scrs.find(s => s.name === cz.screen) ?? scrs[0]
                        const edgeOut = Model.isFree(cz.edge) ? "top" : cz.edge
                        Shell.openQuickOverlay(cz.popup, disp, edgeOut, cz.align, true, undefined, cz.closeDelay ?? 280, cz.options)
                    }
                }
                Raised {
                    objectName: "hz-remove-selected"
                    look: page.kit; height: 30; label: "Remove"; fill: page.kit.coral
                    onClicked: page.removeZone(page.selectedIndex)
                }
            }
        }

        // Keep MotionWM IPC retained only while browsing Integrations or editing a MotionWM zone
        Loader {
            active: !!page.currentZone && (page.actionTab === "integrations" || !!page.motionCommand)
            sourceComponent: QtObject {
                Component.onCompleted: Shell.motionWm.retain("")
                Component.onDestruction: Shell.motionWm.release()
            }
        }

        // Action source switcher — keeps third-party integrations cleanly separated from built-in shell popups
        Column {
            width: parent.width
            spacing: 10

            Row {
                width: parent.width
                spacing: 8
                Text {
                    text: "Trigger action"
                    anchors.verticalCenter: parent.verticalCenter
                    font: page.kit.strongFont
                    color: page.kit.text
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: page.actionTab === "integrations"
                        ? "Optional external tools"
                        : "Built-in Yasbrutalist panels"
                    font: page.kit.smallFont
                    color: page.kit.secondary
                }
            }

            Rectangle {
                width: parent.width; height: 42; radius: 11
                color: page.kit.inset; border.width: 2; border.color: page.kit.ink
                Row {
                    anchors { fill: parent; margins: 4 }
                    spacing: 6
                    Repeater {
                        model: [
                            { id: "popups", icon: "\ue8a9", label: "Shell popups", hasAssigned: !!(page.currentZone?.popup) },
                            { id: "integrations", icon: "\ue7f4", label: "Integrations", hasAssigned: !!page.motionCommand }
                        ]
                        delegate: AbstractButton {
                            id: actTab
                            required property var modelData
                            readonly property bool active: page.actionTab === modelData.id
                            objectName: "hz-action-tab-" + modelData.id
                            width: Math.floor((parent.width - 6) / 2)
                            height: parent.height
                            Accessible.name: modelData.label
                            onClicked: page.actionTab = modelData.id
                            background: Rectangle {
                                radius: 7
                                color: actTab.active ? page.kit.yellow : actTab.hovered ? page.kit.highlight : "transparent"
                                border.width: actTab.active ? 2 : 0; border.color: page.kit.ink
                            }
                            contentItem: Item {
                                anchors.fill: parent
                                Row {
                                    anchors.centerIn: parent; spacing: 6
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: actTab.modelData.icon
                                        font.family: page.kit.iconFont.family; font.pixelSize: 13
                                        color: actTab.active ? page.kit.onFill : page.kit.text
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: actTab.modelData.label
                                        font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                                        color: actTab.active ? page.kit.onFill : page.kit.text
                                    }
                                    Rectangle {
                                        visible: actTab.modelData.hasAssigned
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 8; height: 8; radius: 4
                                        color: actTab.active ? page.kit.ink : page.kit.green
                                        border.width: 1; border.color: page.kit.ink
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Tab 0: Built-in shell popups
            Loader {
                width: parent.width
                active: page.actionTab === "popups"
                visible: active
                sourceComponent: ActionGrid {
                    width: parent ? parent.width : 0
                    motion: false
                }
            }

            // Tab 1: External integrations (lazy-loaded so users without external tools pay zero UI or IPC cost)
            Loader {
                width: parent.width
                active: page.actionTab === "integrations"
                visible: active
                sourceComponent: Column {
                    width: parent ? parent.width : 0
                    spacing: 10

                    // Provider selector & live status banner (extensible as more integrations arrive)
                    Rectangle {
                        width: parent.width
                        implicitHeight: provCol.implicitHeight + 20
                        radius: 10
                        color: page.kit.inset
                        border.width: 2; border.color: page.kit.ink

                        Column {
                            id: provCol
                            x: 12; y: 10
                            width: parent.width - 24
                            spacing: 8

                            Item {
                                width: parent.width
                                height: Math.max(30, provFlow.implicitHeight)
                                Flow {
                                    id: provFlow
                                    anchors { left: parent.left; right: statusTag.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                    spacing: 6
                                    Repeater {
                                        model: page.integrationProviders
                                        delegate: Raised {
                                            required property var modelData
                                            readonly property bool selected: page.selectedIntegration === modelData.id
                                            objectName: "hz-integration-" + modelData.id
                                            look: page.kit; height: 28
                                            glyph: modelData.icon
                                            label: modelData.name
                                            fill: selected ? Model.resolvedColor(Skin.current, modelData.tone, "teal") : page.kit.paper
                                            onClicked: page.selectedIntegration = modelData.id
                                        }
                                    }
                                }
                                Tag {
                                    id: statusTag
                                    objectName: "hz-integration-status"
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    look: page.kit
                                    fill: Shell.motionWm.online ? page.kit.green : page.kit.paper
                                    label: Shell.motionWm.online ? "Connected" : "Not running"
                                }
                            }

                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                textFormat: Text.PlainText
                                font: page.kit.smallFont
                                color: page.kit.secondary
                                text: Shell.motionWm.issue
                                    || (!Shell.motionWm.online
                                        ? "Optional third-party window manager. Commands stay inactive unless MotionWM is running."
                                        : page.motionCommand === "toggle-overview"
                                            ? "MotionWM connected · Overview requires animations and the hybrid renderer."
                                            : page.motionCommand
                                                ? "MotionWM connected · " + page.motionCommand
                                                : "MotionWM connected · Pick a command to run once when this hotzone triggers.")
                            }
                        }
                    }

                    ActionGrid {
                        width: parent.width
                        motion: true
                    }

                    Text {
                        objectName: "hz-navigation-requirement"
                        visible: page.switcher || page.motionCommand === "jump-window"
                        width: parent.width
                        wrapMode: Text.WordWrap
                        font: page.kit.strongFont
                        color: page.kit.text
                        text: "Jump to window and app switching require a MotionWM build newer than the 0.2.7 release."
                    }

                    Flow {
                        visible: page.switcher
                        width: parent.width
                        spacing: 8
                        Text { text: "Switch within"; height: 30; verticalAlignment: Text.AlignVCenter; font: page.kit.strongFont; color: page.kit.text }
                        Repeater {
                            model: [""].concat(Model.motionScopes)
                            Raised {
                                required property string modelData
                                required property int index
                                objectName: "hz-scope-" + (modelData || "default")
                                height: 30
                                look: page.kit
                                label: ["Default", "All windows", "Monitor", "Workspace", "Grouped"][index]
                                fill: page.scope === modelData ? page.kit.yellow : page.kit.paper
                                onClicked: page.patchZone(page.selectedIndex, {
                                    motionCommand: page.selectedTarget.id + (modelData ? " --scope " + modelData : "")
                                })
                            }
                        }
                    }
                }
            }
        }

        // Contextual per-popup settings (only shown when the assigned popup has dedicated options)
        Rectangle {
            objectName: "hz-popup-options-card"
            visible: !page.motionCommand && Model.hotzoneHasOptions(page.currentPopup)
            width: parent.width
            height: popupOptsCol.implicitHeight + 24
            radius: 10
            color: page.kit.inset
            border.width: 2; border.color: page.kit.ink

            Column {
                id: popupOptsCol
                x: 12; y: 12
                width: parent.width - 24
                spacing: 10

                Item {
                    width: parent.width; height: 22
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: (page.selectedTarget?.name ?? "Popup") + " settings"
                        font: page.kit.strongFont; color: page.kit.text
                    }
                    Tag {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: page.kit
                        fill: page.kit.paper
                        label: "Per hotzone"
                    }
                }

                // Volume scroll step
                Row {
                    visible: page.currentPopup === "volume" || page.currentPopup === "volumeBrightness" || page.currentPopup === "controlCenter"
                    width: parent.width; height: 30; spacing: 12
                    Text {
                        width: 196; anchors.verticalCenter: parent.verticalCenter
                        text: "Volume scroll step · " + (page.currentPopupOpts.volumeStep ?? 4) + "%"
                        font: page.kit.strongFont; color: page.kit.text
                    }
                    BrutSlider {
                        objectName: "hz-opt-volumeStep"
                        width: parent.width - 208; anchors.verticalCenter: parent.verticalCenter
                        look: page.kit; from: 1; to: 20; stepSize: 1
                        value: page.currentPopupOpts.volumeStep ?? 4
                        onMoved: page.patchZoneOption(page.selectedIndex, "volumeStep", Math.round(value))
                    }
                }

                // Brightness scroll step
                Row {
                    visible: page.currentPopup === "brightness" || page.currentPopup === "volumeBrightness" || page.currentPopup === "controlCenter"
                    width: parent.width; height: 30; spacing: 12
                    Text {
                        width: 196; anchors.verticalCenter: parent.verticalCenter
                        text: "Brightness scroll step · " + (page.currentPopupOpts.brightnessStep ?? 4) + "%"
                        font: page.kit.strongFont; color: page.kit.text
                    }
                    BrutSlider {
                        objectName: "hz-opt-brightnessStep"
                        width: parent.width - 208; anchors.verticalCenter: parent.verticalCenter
                        look: page.kit; from: 1; to: 20; stepSize: 1
                        value: page.currentPopupOpts.brightnessStep ?? 4
                        onMoved: page.patchZoneOption(page.selectedIndex, "brightnessStep", Math.round(value))
                    }
                }

                // Boolean toggles for Volume / Brightness / Control Center / Wallpapers
                Flow {
                    visible: page.currentPopup === "volume" || page.currentPopup === "brightness"
                        || page.currentPopup === "volumeBrightness" || page.currentPopup === "controlCenter"
                        || page.currentPopup === "wallpapers"
                    width: parent.width; spacing: 10

                    Rectangle {
                        visible: page.currentPopup === "volume" || page.currentPopup === "brightness"
                            || page.currentPopup === "volumeBrightness" || page.currentPopup === "controlCenter"
                        width: Math.floor((parent.width - 10) / 2); height: 40; radius: 8
                        color: page.kit.paper; border.width: 2; border.color: page.kit.ink
                        Text { x: 10; width: parent.width - 66; anchors.verticalCenter: parent.verticalCenter; text: "Invert scroll direction"; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight }
                        BrutSwitch {
                            objectName: "hz-opt-invertWheel"
                            look: page.kit; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            checked: !!page.currentPopupOpts.invertWheel
                            onClicked: page.patchZoneOption(page.selectedIndex, "invertWheel", !checked)
                        }
                    }

                    Rectangle {
                        visible: page.currentPopup === "volume" || page.currentPopup === "volumeBrightness"
                        width: Math.floor((parent.width - 10) / 2); height: 40; radius: 8
                        color: page.kit.paper; border.width: 2; border.color: page.kit.ink
                        Text { x: 10; width: parent.width - 66; anchors.verticalCenter: parent.verticalCenter; text: "Show output devices"; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight }
                        BrutSwitch {
                            objectName: "hz-opt-showDevices"
                            look: page.kit; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            checked: page.currentPopupOpts.showDevices !== false
                            onClicked: page.patchZoneOption(page.selectedIndex, "showDevices", !checked)
                        }
                    }

                    Rectangle {
                        visible: page.currentPopup === "controlCenter"
                        width: Math.floor((parent.width - 10) / 2); height: 40; radius: 8
                        color: page.kit.paper; border.width: 2; border.color: page.kit.ink
                        Text { x: 10; width: parent.width - 66; anchors.verticalCenter: parent.verticalCenter; text: "Show power button"; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight }
                        BrutSwitch {
                            objectName: "hz-opt-showPower"
                            look: page.kit; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            checked: page.currentPopupOpts.showPower !== false
                            onClicked: page.patchZoneOption(page.selectedIndex, "showPower", !checked)
                        }
                    }

                    Rectangle {
                        visible: page.currentPopup === "controlCenter"
                        width: Math.floor((parent.width - 10) / 2); height: 40; radius: 8
                        color: page.kit.paper; border.width: 2; border.color: page.kit.ink
                        Text { x: 10; width: parent.width - 66; anchors.verticalCenter: parent.verticalCenter; text: "Show volume slider"; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight }
                        BrutSwitch {
                            objectName: "hz-opt-showVolume"
                            look: page.kit; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            checked: page.currentPopupOpts.showVolume !== false
                            onClicked: page.patchZoneOption(page.selectedIndex, "showVolume", !checked)
                        }
                    }

                    Rectangle {
                        visible: page.currentPopup === "controlCenter"
                        width: Math.floor((parent.width - 10) / 2); height: 40; radius: 8
                        color: page.kit.paper; border.width: 2; border.color: page.kit.ink
                        Text { x: 10; width: parent.width - 66; anchors.verticalCenter: parent.verticalCenter; text: "Show brightness slider"; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight }
                        BrutSwitch {
                            objectName: "hz-opt-showBrightness"
                            look: page.kit; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            checked: page.currentPopupOpts.showBrightness !== false
                            onClicked: page.patchZoneOption(page.selectedIndex, "showBrightness", !checked)
                        }
                    }

                    Rectangle {
                        visible: page.currentPopup === "controlCenter"
                        width: Math.floor((parent.width - 10) / 2); height: 40; radius: 8
                        color: page.kit.paper; border.width: 2; border.color: page.kit.ink
                        Text { x: 10; width: parent.width - 66; anchors.verticalCenter: parent.verticalCenter; text: "Show quick tiles"; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight }
                        BrutSwitch {
                            objectName: "hz-opt-showTiles"
                            look: page.kit; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            checked: page.currentPopupOpts.showTiles !== false
                            onClicked: page.patchZoneOption(page.selectedIndex, "showTiles", !checked)
                        }
                    }

                    Rectangle {
                        visible: page.currentPopup === "controlCenter"
                        width: Math.floor((parent.width - 10) / 2); height: 40; radius: 8
                        color: page.kit.paper; border.width: 2; border.color: page.kit.ink
                        Text { x: 10; width: parent.width - 66; anchors.verticalCenter: parent.verticalCenter; text: "Show weather card"; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight }
                        BrutSwitch {
                            objectName: "hz-opt-showWeather"
                            look: page.kit; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            checked: page.currentPopupOpts.showWeather !== false
                            onClicked: page.patchZoneOption(page.selectedIndex, "showWeather", !checked)
                        }
                    }

                    Rectangle {
                        visible: page.currentPopup === "controlCenter"
                        width: Math.floor((parent.width - 10) / 2); height: 40; radius: 8
                        color: page.kit.paper; border.width: 2; border.color: page.kit.ink
                        Text { x: 10; width: parent.width - 66; anchors.verticalCenter: parent.verticalCenter; text: "Show now playing"; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight }
                        BrutSwitch {
                            objectName: "hz-opt-showMedia"
                            look: page.kit; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            checked: page.currentPopupOpts.showMedia !== false
                            onClicked: page.patchZoneOption(page.selectedIndex, "showMedia", !checked)
                        }
                    }

                    Rectangle {
                        visible: page.currentPopup === "wallpapers"
                        width: parent.width; height: 40; radius: 8
                        color: page.kit.paper; border.width: 2; border.color: page.kit.ink
                        Text { x: 10; width: parent.width - 66; anchors.verticalCenter: parent.verticalCenter; text: "Open expanded wallpaper grid (off = compact strip)"; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight }
                        BrutSwitch {
                            objectName: "hz-opt-startExpanded"
                            look: page.kit; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            checked: page.currentPopupOpts.startExpanded !== false
                            onClicked: page.patchZoneOption(page.selectedIndex, "startExpanded", !checked)
                        }
                    }
                }

                // Selectable Quick Tiles for Control Center hotzone
                Column {
                    visible: page.currentPopup === "controlCenter" && page.currentPopupOpts.showTiles !== false
                    width: parent.width; spacing: 6
                    Text { text: "Quick tiles to show:"; font: page.kit.strongFont; color: page.kit.text }
                    Flow {
                        width: parent.width; spacing: 6
                        Repeater {
                            model: Model.hotzoneControlCenterTiles
                            delegate: Raised {
                                required property string modelData
                                readonly property var activeList: Array.isArray(page.currentPopupOpts.tiles) ? page.currentPopupOpts.tiles : Model.hotzoneDefaultControlCenterTiles
                                readonly property bool chosen: activeList.includes(modelData)
                                objectName: "hz-opt-cc-tile-" + modelData
                                look: page.kit; height: 28
                                label: (chosen ? "✓ " : "+ ") + modelData
                                fill: chosen ? page.kit.green : page.kit.paper
                                onClicked: {
                                    const next = chosen
                                        ? activeList.filter(t => t !== modelData)
                                        : activeList.concat([modelData])
                                    page.patchZoneOption(page.selectedIndex, "tiles", next)
                                }
                            }
                        }
                    }
                }

                // Launcher display mode (Anchored popup vs Centered overlay)
                Column {
                    visible: page.currentPopup === "launcher"
                    width: parent.width; spacing: 8
                    Row {
                        width: parent.width; spacing: 10
                        Repeater {
                            model: [
                                { id: "popup", name: "Anchored popup", desc: "Opens beside this hotzone without dimming" },
                                { id: "overlay", name: "Centered overlay", desc: "Full-screen dimmed spotlight window" }
                            ]
                            delegate: AbstractButton {
                                id: lmCard
                                required property var modelData
                                readonly property bool active: (page.currentPopupOpts.launcherMode || "popup") === modelData.id
                                objectName: "hz-opt-launcherMode-" + modelData.id
                                width: Math.floor((parent.width - 10) / 2); height: 58; padding: 0
                                onClicked: page.patchZoneOption(page.selectedIndex, "launcherMode", modelData.id)
                                background: Rectangle {
                                    radius: 9
                                    color: lmCard.active ? page.kit.yellow : (lmCard.hovered ? page.kit.highlight : page.kit.paper)
                                    border.width: lmCard.active ? 3 : 2; border.color: page.kit.ink
                                }
                                contentItem: Item {
                                    Column {
                                        anchors.centerIn: parent; width: parent.width - 16; spacing: 2
                                        Text {
                                            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                            text: lmCard.modelData.name; font: page.kit.strongFont
                                            color: lmCard.active ? Skin.readable(page.kit.yellow, page.kit.onFill) : page.kit.text
                                        }
                                        Text {
                                            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                            text: lmCard.modelData.desc; font: page.kit.smallFont
                                            color: lmCard.active ? Qt.alpha(Skin.readable(page.kit.yellow, page.kit.onFill), 0.85) : page.kit.secondary
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Text {
                        width: parent.width; wrapMode: Text.Wrap
                        text: "Hotzones default to Anchored popup. Launching via a global keybind always opens in Centered overlay mode."
                        font: page.kit.smallFont; color: page.kit.secondary
                    }
                }

                // Notes default color
                Row {
                    visible: page.currentPopup === "notes"
                    width: parent.width; spacing: 8
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "New note color:"; font: page.kit.strongFont; color: page.kit.text }
                    Repeater {
                        model: Model.hotzoneNoteTones
                        delegate: Raised {
                            required property string modelData
                            objectName: "hz-opt-defaultTone-" + modelData
                            look: page.kit; height: 28
                            label: page.win.friendly(modelData)
                            fill: (page.currentPopupOpts.defaultTone || "yellow") === modelData
                                ? Model.resolvedColor(Skin.current, modelData, "yellow")
                                : page.kit.paper
                            onClicked: page.patchZoneOption(page.selectedIndex, "defaultTone", modelData)
                        }
                    }
                }

                // Tasks initial filter
                Row {
                    visible: page.currentPopup === "tasks"
                    width: parent.width; spacing: 8
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Initial task filter:"; font: page.kit.strongFont; color: page.kit.text }
                    Repeater {
                        model: Model.hotzoneTaskFilters
                        delegate: Raised {
                            required property string modelData
                            objectName: "hz-opt-defaultFilter-" + modelData
                            look: page.kit; height: 28
                            label: page.win.friendly(modelData)
                            fill: (page.currentPopupOpts.defaultFilter || "all") === modelData ? page.kit.sky : page.kit.paper
                            onClicked: page.patchZoneOption(page.selectedIndex, "defaultFilter", modelData)
                        }
                    }
                }
            }
        }

        // Clean placement summary strip (replaces redundant bottom location buttons — click the map above to change edge/corner)
        Rectangle {
            width: parent.width
            height: 44; radius: 9
            color: page.kit.inset; border.width: 2; border.color: page.kit.ink
            Row {
                x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Tag {
                    look: page.kit
                    fill: page.currentZone && Model.isFree(page.currentZone.edge) ? page.kit.yellow : page.kit.accent
                    label: page.locationLabel(page.currentZone?.edge ?? "top")
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: page.currentZone && Model.isFree(page.currentZone.edge)
                        ? ("Drag on the screen map above · "
                            + Math.round(page.shownFx * 100) + "%, "
                            + Math.round(page.shownFy * 100) + "% ("
                            + Math.round(page.shownFw * 100) + "% × "
                            + Math.round(page.shownFh * 100) + "%)")
                        : "Pick another edge or corner on the monitor map above, or convert to a Free box."
                    font: page.kit.smallFont; color: page.kit.secondary
                }
            }
            Raised {
                objectName: "hz-toggle-free"
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                look: page.kit; height: 28
                label: page.currentZone && Model.isFree(page.currentZone.edge) ? "Snap to Top" : "Convert to Free"
                fill: page.kit.paper
                onClicked: page.patchZone(page.selectedIndex, { edge: Model.isFree(page.currentZone.edge) ? "top" : "free" })
            }
        }

        // Free zone fine-tune sliders & snap shortcuts
        Column {
            visible: !!page.currentZone && Model.isFree(page.currentZone.edge)
            width: parent.width; spacing: 10

            Row {
                spacing: 6
                Text { text: "Quick snap:"; font: page.kit.smallFont; color: page.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                Repeater {
                    model: [
                        { label: "Top center", fx: 0.35, fy: 0.0, fw: 0.30, fh: 0.05 },
                        { label: "Bottom center", fx: 0.35, fy: 0.95, fw: 0.30, fh: 0.05 },
                        { label: "Left rail", fx: 0.0, fy: 0.30, fw: 0.04, fh: 0.40 },
                        { label: "Right rail", fx: 0.96, fy: 0.30, fw: 0.04, fh: 0.40 }
                    ]
                    delegate: Raised {
                        required property var modelData
                        look: page.kit; height: 26; label: modelData.label; fill: page.kit.paper
                        onClicked: page.patchZone(page.selectedIndex, { fx: modelData.fx, fy: modelData.fy, fw: modelData.fw, fh: modelData.fh })
                    }
                }
            }

            Grid {
                width: parent.width; columns: 2; columnSpacing: 14; rowSpacing: 8
                Row {
                    width: Math.floor((parent.width - 14) / 2); height: 30; spacing: 8
                    Text { width: 84; text: "Left · " + Math.round(page.shownFx * 100) + "%"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                    BrutSlider {
                        objectName: "hz-free-left-slider"
                        width: parent.width - 92; anchors.verticalCenter: parent.verticalCenter
                        look: page.kit; from: 0; to: 99; stepSize: 1
                        value: Math.round(page.shownFx * 100)
                        onMoved: {
                            const nfx = Math.round(value) / 100
                            const curW = page.currentZone?.fw ?? 0.30
                            page.patchZone(page.selectedIndex, { fx: nfx, fw: Math.max(0.01, Math.min(curW, Math.round((1 - nfx) * 100) / 100)) })
                        }
                    }
                }
                Row {
                    width: Math.floor((parent.width - 14) / 2); height: 30; spacing: 8
                    Text { width: 84; text: "Top · " + Math.round(page.shownFy * 100) + "%"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                    BrutSlider {
                        objectName: "hz-free-top-slider"
                        width: parent.width - 92; anchors.verticalCenter: parent.verticalCenter
                        look: page.kit; from: 0; to: 99; stepSize: 1
                        value: Math.round(page.shownFy * 100)
                        onMoved: {
                            const nfy = Math.round(value) / 100
                            const curH = page.currentZone?.fh ?? 0.08
                            page.patchZone(page.selectedIndex, { fy: nfy, fh: Math.max(0.01, Math.min(curH, Math.round((1 - nfy) * 100) / 100)) })
                        }
                    }
                }
                Row {
                    width: Math.floor((parent.width - 14) / 2); height: 30; spacing: 8
                    Text { width: 84; text: "Width · " + Math.round(page.shownFw * 100) + "%"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                    BrutSlider {
                        objectName: "hz-free-width-slider"
                        width: parent.width - 92; anchors.verticalCenter: parent.verticalCenter
                        look: page.kit; from: 1; to: 100; stepSize: 1
                        value: Math.round(page.shownFw * 100)
                        onMoved: {
                            const nfw = Math.max(0.01, Math.round(value) / 100)
                            const curX = page.currentZone?.fx ?? 0.35
                            page.patchZone(page.selectedIndex, { fw: nfw, fx: Math.max(0, Math.min(curX, Math.round((1 - nfw) * 100) / 100)) })
                        }
                    }
                }
                Row {
                    width: Math.floor((parent.width - 14) / 2); height: 30; spacing: 8
                    Text { width: 84; text: "Height · " + Math.round(page.shownFh * 100) + "%"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                    BrutSlider {
                        objectName: "hz-free-height-slider"
                        width: parent.width - 92; anchors.verticalCenter: parent.verticalCenter
                        look: page.kit; from: 1; to: 100; stepSize: 1
                        value: Math.round(page.shownFh * 100)
                        onMoved: {
                            const nfh = Math.max(0.01, Math.round(value) / 100)
                            const curY = page.currentZone?.fy ?? 0.0
                            page.patchZone(page.selectedIndex, { fh: nfh, fy: Math.max(0, Math.min(curY, Math.round((1 - nfh) * 100) / 100)) })
                        }
                    }
                }
            }
        }

        Row {
            visible: !!page.currentZone && !Model.isCorner(page.currentZone.edge) && !Model.isFree(page.currentZone.edge)
            width: parent.width; spacing: 12; height: 32
            Text { width: 150; text: "Edge alignment"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
            Row {
                anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Repeater {
                    model: Model.hotzoneAligns
                    delegate: Raised {
                        required property string modelData
                        look: page.kit; height: 30; width: 82
                        label: page.win.friendly(modelData)
                        fill: page.currentZone?.align === modelData ? page.kit.yellow : page.kit.paper
                        onClicked: page.patchZone(page.selectedIndex, { align: modelData })
                    }
                }
            }
        }

        Column {
            width: parent.width; spacing: 8
            Text { text: "Active on display"; font: page.kit.strongFont; color: page.kit.text }
            Flow {
                width: parent.width; spacing: 6
                Repeater {
                    model: page.screenChoices
                    delegate: Raised {
                        required property string modelData
                        look: page.kit; height: 28
                        label: page.win.pretty(modelData)
                        fill: page.currentZone?.screen === modelData ? page.kit.yellow : page.kit.paper
                        onClicked: page.patchZone(page.selectedIndex, { screen: modelData })
                    }
                }
            }
        }

        // Fixed edge/corner Size sliders (hidden for Free zones which use % bounds above)
        Row {
            visible: !!page.currentZone && !Model.isFree(page.currentZone.edge)
            width: parent.width; height: 32; spacing: 12
            readonly property bool cornerMode: !!page.currentZone && Model.isCorner(page.currentZone.edge)
            Text {
                width: 176; anchors.verticalCenter: parent.verticalCenter
                text: (parent.cornerMode ? "Corner width · " : "Strip length · ") + (page.currentZone?.length ?? 180) + " px"
                font: page.kit.strongFont; color: page.kit.text
            }
            BrutSlider {
                width: parent.width - 190; anchors.verticalCenter: parent.verticalCenter
                look: page.kit
                from: parent.cornerMode ? 16 : 40
                to: parent.cornerMode ? 96 : 640
                stepSize: parent.cornerMode ? 2 : 10
                value: page.currentZone?.length ?? (parent.cornerMode ? 28 : 180)
                onMoved: page.patchZone(page.selectedIndex, { length: Math.round(value) })
            }
        }

        Row {
            visible: !!page.currentZone && !Model.isFree(page.currentZone.edge)
            width: parent.width; height: 32; spacing: 12
            readonly property bool cornerMode: !!page.currentZone && Model.isCorner(page.currentZone.edge)
            Text {
                width: 176; anchors.verticalCenter: parent.verticalCenter
                text: (parent.cornerMode ? "Corner height · " : "Trigger thickness · ") + (page.currentZone?.thickness ?? (parent.cornerMode ? 28 : 6)) + " px"
                font: page.kit.strongFont; color: page.kit.text
            }
            BrutSlider {
                width: parent.width - 190; anchors.verticalCenter: parent.verticalCenter
                look: page.kit
                from: parent.cornerMode ? 16 : 4
                to: parent.cornerMode ? 96 : 24
                stepSize: 1
                value: page.currentZone?.thickness ?? (parent.cornerMode ? 28 : 6)
                onMoved: page.patchZone(page.selectedIndex, { thickness: Math.round(value) })
            }
        }

        // Timing sliders (apply to all hotzone types including Free)
        Row {
            width: parent.width; height: 32; spacing: 12
            Text {
                width: 176; anchors.verticalCenter: parent.verticalCenter
                text: "Hover delay · " + (page.currentZone?.delay ?? 120) + " ms"
                font: page.kit.strongFont; color: page.kit.text
            }
            BrutSlider {
                width: parent.width - 190; anchors.verticalCenter: parent.verticalCenter
                look: page.kit; from: 0; to: 800; stepSize: 20
                value: page.currentZone?.delay ?? 120
                onMoved: page.patchZone(page.selectedIndex, { delay: Math.round(value) })
            }
        }

        Row {
            visible: !page.motionCommand
            width: parent.width; height: 32; spacing: 12
            Text {
                width: 176; anchors.verticalCenter: parent.verticalCenter
                text: "Leave close delay · " + (page.currentZone?.closeDelay ?? 280) + " ms"
                font: page.kit.strongFont; color: page.kit.text
            }
            BrutSlider {
                width: parent.width - 190; anchors.verticalCenter: parent.verticalCenter
                look: page.kit; from: 100; to: 1000; stepSize: 20
                value: page.currentZone?.closeDelay ?? 280
                onMoved: page.patchZone(page.selectedIndex, { closeDelay: Math.round(value) })
            }
        }
    }

    component ActionGrid: Column {
        id: choices
        required property bool motion
        width: parent ? parent.width : 0
        spacing: 8
        Grid {
            width: parent.width; columns: 4; columnSpacing: 8; rowSpacing: 8
            Repeater {
                model: choices.motion ? Model.motionHotzoneActions : Model.hotzonePopups
                delegate: AbstractButton {
                    id: pTile
                    required property var modelData
                    readonly property bool active: page.selectedTarget?.id === modelData.id
                    objectName: choices.motion ? "hz-motion-" + modelData.id.replace(" --", "-").replace(" ", "-") : "hz-popup-" + modelData.id
                    Accessible.name: modelData.name
                    padding: 0
                    width: Math.floor((parent.width - 24) / 4); height: 42
                    onClicked: {
                        if (!choices.motion) page.patchZone(page.selectedIndex, { popup: modelData.id })
                        else {
                            const scope = modelData.id.startsWith("switcher ") && page.scope ? " --scope " + page.scope : ""
                            page.patchZone(page.selectedIndex, { motionCommand: modelData.id + scope })
                        }
                    }
                    background: Rectangle {
                        radius: 9
                        color: pTile.active ? Model.resolvedColor(Skin.current, pTile.modelData.tone, "accent")
                            : pTile.hovered ? page.kit.highlight : page.kit.paper
                        border.width: pTile.active ? 3 : 2; border.color: page.kit.ink
                    }
                    contentItem: Item {
                        anchors.fill: parent
                        Row {
                            anchors.centerIn: parent; spacing: 6
                            Text { anchors.verticalCenter: parent.verticalCenter; text: pTile.modelData.icon; font.family: page.kit.iconFont.family; font.pixelSize: 13; color: pTile.active ? Skin.readable(pTile.background.color, page.kit.onFill) : page.kit.text }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: pTile.modelData.name; font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black; color: pTile.active ? Skin.readable(pTile.background.color, page.kit.onFill) : page.kit.text }
                        }
                    }
                }
            }
        }
    }
}
