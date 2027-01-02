pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Controls.Basic
import Yasb
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

// Neo-brutalist visual Wallpaper Chooser overlay. Opened by the WallpaperChooser bar widget,
// global hotkey, hotzone, or bar right-click menu.
Window {
    id: picker
    ThemeReveal {}

    required property var theme
    property var display: Qt.application.screens[0]
    property string targetScreen: "all" // "all" or exact screen name
    property string query: ""
    property int selectedIndex: 0
    property bool expanded: true
    property bool fitImage: false
    property bool wasActivated: false
    property bool pendingCurrentSelect: false
    readonly property bool strip: !expanded
    onWidthChanged: if (visible) place()
    onHeightChanged: if (visible) place()
    onConnectedChanged: { refreshBackdrop(); if (visible) place() }
    onAnchorEdgeChanged: if (visible) place()
    property bool opening: false
    property real reveal: 0

    readonly property Look kit: Look {
        theme: picker.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }
    readonly property var activeProfile: targetScreen === "all"
        ? Model.wallpaperSettings(Shell.state).shared
        : Model.monitorWallpaper(Shell.state, targetScreen)
    readonly property var rawImages: lib.images ?? []
    readonly property var filteredImages: {
        const q = query.trim().toLowerCase()
        if (!q) return rawImages
        const out = []
        for (let i = 0; i < rawImages.length; ++i) {
            const img = rawImages[i]
            const name = String(img.name || img.path || "")
            if (name.toLowerCase().includes(q)) out.push(img)
        }
        return out
    }
    readonly property int pageSize: 48
    readonly property int pageCount: Math.ceil(filteredImages.length / pageSize)
    readonly property int pageIndex: Math.max(0, Math.min(pageCount - 1, Math.floor(selectedIndex / pageSize)))
    readonly property int pageStart: pageIndex * pageSize
    readonly property int localIndex: selectedIndex - pageStart
    readonly property var pageImages: visible ? Array.prototype.slice.call(filteredImages, pageStart, pageStart + pageSize) : []
    onFilteredImagesChanged: selectedIndex = Math.max(0, Math.min(selectedIndex, filteredImages.length - 1))

    function turnPage(delta) {
        const page = Math.max(0, Math.min(pageCount - 1, pageIndex + delta))
        if (page !== pageIndex) moveSelection(page * pageSize - selectedIndex)
    }

    readonly property var pickedItem: filteredImages[Math.max(0, Math.min(selectedIndex, filteredImages.length - 1))] ?? null
    readonly property var screenTargets: {
        const list = [{ id: "all", label: "All displays" }]
        const scrs = Qt.application.screens
        for (let i = 0; i < scrs.length; ++i) {
            const name = scrs[i].name
            list.push({ id: name || ("display-" + i), label: name ? ((i + 1) + " · " + name) : ("Display " + (i + 1)) })
        }
        return list
    }

    readonly property bool connected: Skin.popupConnected
    readonly property int shadowSize: connected || Skin.popupOpacity < 1 ? 0 : kit.shadow
    readonly property var insets: Model.safeInsets(Shell.editor ? Shell.editor.draft : Shell.state, display?.name ?? "", Qt.application.screens[0]?.name ?? "")
    property string originEdge: ""
    readonly property string anchorEdge: {
        if (originEdge) return originEdge
        if (insets.top > 0) return "top"
        if (insets.bottom > 0) return "bottom"
        if (insets.left > 0) return "left"
        if (insets.right > 0) return "right"
        return "top"
    }

    title: "Wallpaper chooser"
    objectName: "wallpaper-picker-overlay"
    screen: display ?? Qt.application.screens[0]
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
    color: "transparent"
    width: Math.min(940, Math.max(460, (display?.width ?? 1280) - insets.left - insets.right - (connected ? 0 : 24))) + shadowSize
    height: Math.min(strip ? 304 : 600, Math.max(240, (display?.height ?? 720) - insets.top - insets.bottom - (connected ? 0 : 24))) + shadowSize
    visible: false

    function normPath(p) {
        return String(p || "").replace(/\\/g, "/").replace(/^file:\/\/\//i, "").toLowerCase()
    }

    function selectActiveWallpaper() {
        if (!filteredImages.length) return false
        const scrs = Qt.application.screens
        const lookupName = targetScreen === "all" ? (display?.name || scrs[0]?.name || "") : targetScreen
        let targetPath = ""
        if (Model.wallpaperSettings(Shell.state).engine === "shell" && Shell.wallpaperLayer) {
            targetPath = Shell.wallpaperLayer.currentPathFor(lookupName) || ""
        }
        let libIdx = -1
        if (!targetPath && lookupName && typeof lib.currentIndex === "function") {
            libIdx = lib.currentIndex(lookupName)
            if (libIdx >= 0 && libIdx < rawImages.length) targetPath = rawImages[libIdx]?.path || ""
        }
        if (!targetPath) {
            const scrIdx = Math.max(0, scrs.findIndex(s => s.name === lookupName))
            targetPath = Shell.wallpapers?.lastSharedByMonitor?.[String(scrIdx)] || Shell.wallpapers?.lastSharedPath || ""
        }
        if (!targetPath) return false
        const norm = normPath(targetPath)
        const matchIdx = Array.prototype.findIndex.call(filteredImages, img => normPath(img.path) === norm)
        if (matchIdx < 0) return false
        selectedIndex = matchIdx
        pendingCurrentSelect = false
        Qt.callLater(() => { if (picker.visible) grid.positionViewAtIndex(picker.localIndex, GridView.Center) })
        return true
    }

    WallpaperLibrary {
        id: lib
        objectName: "wallpaper-picker-library"
        folders: picker.activeProfile.folder ? [picker.activeProfile.folder] : []
        transition: ""
        transitionDuration: picker.activeProfile.duration ?? 800
        onImagesChanged: if (picker.visible && picker.pendingCurrentSelect && !scanning) picker.selectActiveWallpaper()
        onCurrentChanged: if (picker.visible && picker.pendingCurrentSelect && !scanning) picker.selectActiveWallpaper()
        onScanningChanged: if (!scanning && picker.visible && picker.pendingCurrentSelect) picker.selectActiveWallpaper()
    }

    function place() {
        const scr = display
        if (!scr) return
        if (picker.screen !== scr) picker.screen = scr
        const pad = connected ? 0 : 12
        const overlap = connected ? 2 : 0
        const side = connected || originEdge ? anchorEdge : ""
        const left = scr.virtualX + insets.left + pad - (side === "left" ? overlap : 0)
        const right = Math.max(left, scr.virtualX + scr.width - width - insets.right - pad + (side === "right" ? overlap : 0))
        const top = scr.virtualY + insets.top + pad - (side === "top" ? overlap : 0)
        const bottom = Math.max(top, scr.virtualY + scr.height - height - insets.bottom - pad + (side === "bottom" ? overlap : 0))
        x = Math.round(side === "left" ? left : side === "right" ? right : (left + right) / 2)
        y = Math.round(side === "top" ? top : side === "bottom" ? bottom : (top + bottom) / 2)
    }

    function openPicker(screenName, edge, opts) {
        originEdge = String(edge ?? "").split("-")[0]
        const scrs = Qt.application.screens
        let idx = screenName ? scrs.findIndex(s => s.name === screenName) : -1
        if (idx < 0) idx = 0
        display = scrs[idx] ?? scrs[0]
        targetScreen = display?.name || ("display-" + idx)
        expanded = opts && typeof opts.startExpanded === "boolean" ? opts.startExpanded : true
        place()
        query = ""
        selectedIndex = 0
        wasActivated = false
        pendingCurrentSelect = true
        opening = true
        lib.refresh()
        selectActiveWallpaper()
        show()
        raise()
        requestActivate()
        Qt.callLater(refreshBackdrop)
        revealAnim.restart()
        openGuard.restart()
        keyScope.forceActiveFocus()
    }

    readonly property string backdrop: Skin.backdropMode === "none" && Skin.blurEnabled ? "blur" : Skin.backdropMode
    readonly property QtObject backdropBar: Shell.hostBar?.barWindow ?? null
    readonly property bool useNativeBackdrop: backdrop !== "none" && Skin.blurEnabled && !!backdropBar
    readonly property Backdrop nativeBackdrop: Backdrop {
        bar: picker.useNativeBackdrop ? picker.backdropBar : null
        item: picker.useNativeBackdrop ? pickerCard : null
    }
    function refreshBackdrop() {
        if (!visible) return
        if (useNativeBackdrop) {
            Shell.applyWindowBackdrop(title, "none")
            return
        }
        Shell.applyWindowBackdrop(title, backdrop, -1, connected,
            [pickerCard.topLeftRadius, pickerCard.topRightRadius, pickerCard.bottomRightRadius, pickerCard.bottomLeftRadius],
            [pickerCard.width, pickerCard.height])
    }
    onBackdropChanged: refreshBackdrop()
    onUseNativeBackdropChanged: refreshBackdrop()
    Connections {
        target: Shell
        function onShellDaemonReadyChanged() { if (Shell.shellDaemonReady) picker.refreshBackdrop() }
    }
    Connections {
        target: Skin
        function onIsDarkChanged() { if (picker.visible) picker.refreshBackdrop() }
    }
    Connections {
        target: Qt.application
        function onStateChanged() {
            if (picker.visible && !picker.opening && Qt.application.state !== Qt.ApplicationActive)
                picker.closePicker()
        }
    }

    function closePicker() {
        hide()
        reveal = 0
    }

    function applySelected(item) {
        const chosen = item ?? pickedItem
        if (!chosen || !chosen.path) return
        const tr = Model.pickTransition(activeProfile)
        const dur = activeProfile.duration ?? 800
        const target = targetScreen
        closePicker()
        // Give the picker a frame to disappear before YASB captures the desktop.
        pendingSelection.request = { target: target, path: chosen.path, duration: dur, transition: tr }
        pendingSelection.restart()
    }

    Timer {
        id: pendingSelection
        property var request
        interval: 80
        onTriggered: {
            const r = request
            const idx = Shell.wallpapers.screens.findIndex((s, i) => (s.name || ("display-" + i)) === r.target)
            if (r.target !== "all" && idx < 0) return
            Shell.wallpapers.applyToScreens(lib, r.path, r.target === "all" ? [] : [idx], r.duration, r.transition)
        }
    }

    function moveSelection(delta) {
        if (!filteredImages.length) return
        pendingCurrentSelect = false
        selectedIndex = Math.max(0, Math.min(filteredImages.length - 1, selectedIndex + delta))
        Qt.callLater(() => { if (picker.visible) grid.positionViewAtIndex(picker.localIndex, GridView.Contain) })
    }

    onActiveChanged: {
        if (active) {
            wasActivated = true
            return
        }
        if (visible && !opening) {
            Qt.callLater(() => {
                if (picker.visible && !picker.active && !picker.opening) picker.closePicker()
            })
        }
    }

    Timer {
        id: openGuard
        interval: 260
        onTriggered: {
            picker.opening = false
            if (picker.visible && !picker.active && picker.wasActivated)
                picker.closePicker()
        }
    }
    Timer {
        id: activateRetry
        interval: 80
        running: picker.visible && picker.opening && !picker.active
        onTriggered: if (picker.visible && !picker.active) picker.requestActivate()
    }
    NumberAnimation {
        id: revealAnim
        target: picker; property: "reveal"
        from: 0; to: 1; duration: Motion.popupMs(195); easing.type: Easing.OutCubic
    }

    Item {
        id: keyScope
        anchors.fill: parent
        focus: true
        opacity: picker.reveal
        scale: Motion.zoom(picker.reveal)
        transform: Translate {
            x: picker.anchorEdge === "left" ? -Motion.slide(picker.reveal) : picker.anchorEdge === "right" ? Motion.slide(picker.reveal) : 0
            y: picker.anchorEdge === "top" ? -Motion.slide(picker.reveal) : picker.anchorEdge === "bottom" ? Motion.slide(picker.reveal) : 0
        }
        Keys.onEscapePressed: picker.closePicker()
        Keys.onLeftPressed: picker.moveSelection(-1)
        Keys.onRightPressed: picker.moveSelection(1)
        Keys.onUpPressed: picker.moveSelection(-grid.cols)
        Keys.onDownPressed: picker.moveSelection(grid.cols)
        Keys.onReturnPressed: picker.applySelected(picker.pickedItem)
        Keys.onPressed: event => {
            if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) {
                picker.turnPage(event.key === Qt.Key_PageUp ? -1 : 1)
                event.accepted = true
            }
            if (event.key === Qt.Key_Slash) { searchField.forceActiveFocus(); event.accepted = true }
        }

        // Offset shadow (floating mode only)
        Rectangle {
            visible: picker.shadowSize > 0
            x: picker.kit.shadow; y: picker.kit.shadow
            width: picker.width - picker.shadowSize
            height: picker.height - picker.shadowSize
            radius: 16
            color: picker.kit.slab
            border.width: 2; border.color: picker.kit.ink
        }

        // Main card (attaches flush to bar/frame edge when Skin.popupConnected)
        Rectangle {
            id: pickerCard
            width: picker.width - picker.shadowSize
            height: picker.height - picker.shadowSize
            radius: 16
            readonly property bool flushLeft: picker.connected && picker.insets.left > 0 && picker.x <= (picker.display?.virtualX ?? 0) + picker.insets.left + 2
            readonly property bool flushRight: picker.connected && picker.insets.right > 0 && picker.x + picker.width >= (picker.display?.virtualX ?? 0) + (picker.display?.width ?? 1280) - picker.insets.right - 2
            readonly property bool flushTop: picker.connected && picker.insets.top > 0 && picker.y <= (picker.display?.virtualY ?? 0) + picker.insets.top + 2
            readonly property bool flushBottom: picker.connected && picker.insets.bottom > 0 && picker.y + picker.height >= (picker.display?.virtualY ?? 0) + (picker.display?.height ?? 720) - picker.insets.bottom - 2
            readonly property bool sqTop: picker.connected && (picker.anchorEdge === "top" || flushTop)
            readonly property bool sqBottom: picker.connected && (picker.anchorEdge === "bottom" || flushBottom)
            readonly property bool sqLeft: picker.connected && (picker.anchorEdge === "left" || flushLeft)
            readonly property bool sqRight: picker.connected && (picker.anchorEdge === "right" || flushRight)
            topLeftRadius: (sqTop || sqLeft) ? 0 : 16
            topRightRadius: (sqTop || sqRight) ? 0 : 16
            bottomLeftRadius: (sqBottom || sqLeft) ? 0 : 16
            bottomRightRadius: (sqBottom || sqRight) ? 0 : 16
            color: Qt.alpha(picker.kit.paper, Skin.popupOpacity)
            border.width: picker.connected ? 2 : 3; border.color: picker.kit.ink

            // Crisp accent dock strip along the attached bar/frame edge (matches Card.qml)
            Rectangle {
                objectName: "picker-connect-strip"
                visible: picker.connected && ["top", "bottom", "left", "right"].includes(picker.anchorEdge)
                color: picker.kit.accent
                x: picker.anchorEdge === "right" ? parent.width - 5 : 2
                y: picker.anchorEdge === "bottom" ? parent.height - 5 : 2
                width: (picker.anchorEdge === "left" || picker.anchorEdge === "right") ? 3 : Math.max(0, parent.width - 4)
                height: (picker.anchorEdge === "top" || picker.anchorEdge === "bottom") ? 3 : Math.max(0, parent.height - 4)
            }

            Column {
                anchors { fill: parent; margins: 18 }
                spacing: 12

                // Title bar
                Item {
                    width: parent.width; height: 34
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10
                        Rectangle {
                            width: 30; height: 30; radius: 8
                            color: picker.kit.teal; border.width: 2; border.color: picker.kit.ink
                            Text {
                                anchors.centerIn: parent
                                text: "\ue91b"; font.family: picker.kit.iconFont.family; font.pixelSize: 16
                                color: picker.kit.onFill
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Wallpapers"
                            font: picker.kit.titleFont; color: picker.kit.text
                        }
                        Tag {
                            anchors.verticalCenter: parent.verticalCenter
                            look: picker.kit; fill: picker.kit.yellow
                            label: picker.filteredImages.length + " images"
                        }
                    }
                    Row {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 8
                        Raised {
                            objectName: "wp-aspect"
                            visible: picker.filteredImages.length > 0
                            look: picker.kit; height: 30; glyph: "\ue799"
                            label: picker.fitImage ? "Fit" : "16:9"
                            Accessible.name: picker.fitImage ? "Show original aspect ratio" : "Crop previews to 16:9"
                            onClicked: picker.fitImage = !picker.fitImage
                        }
                        Raised {
                            objectName: "wp-layout"
                            visible: picker.filteredImages.length > 0
                            look: picker.kit; height: 30; glyph: "\ue80a"
                            label: picker.expanded ? "Strip" : "Grid"
                            onClicked: {
                                picker.expanded = !picker.expanded
                                Qt.callLater(() => grid.positionViewAtIndex(picker.localIndex, GridView.Contain))
                            }
                        }
                        Raised {
                            objectName: "wp-picker-random"
                            look: picker.kit; height: 30
                            glyph: "\ue8b1"; label: "Random"
                            fill: picker.kit.accent
                            onClicked: {
                                if (picker.targetScreen === "all") Shell.wallpapers.nextShared()
                                else Shell.wallpapers.nextForMonitor(picker.targetScreen)
                                picker.closePicker()
                            }
                        }
                        Raised {
                            look: picker.kit; width: 32; height: 30; glyph: "\ue72c"
                            Accessible.name: "Refresh wallpapers"
                            onClicked: lib.refresh()
                        }
                        Raised {
                            objectName: "wp-picker-close"
                            look: picker.kit; width: 32; height: 30; glyph: "\ue711"
                            Accessible.name: "Close wallpaper chooser"
                            onClicked: picker.closePicker()
                        }
                    }
                }

                // Search + Target monitor row
                Row {
                    id: pickerFilters
                    width: parent.width; spacing: 10
                    BrutField {
                        id: searchField
                        objectName: "wp-picker-search"
                        look: picker.kit
                        width: 250
                        placeholderText: "Filter wallpapers (/)…"
                        Accessible.name: "Filter wallpapers"
                        text: picker.query
                        onTextEdited: { picker.pendingCurrentSelect = false; picker.query = text; picker.selectedIndex = 0 }
                        Keys.onEscapePressed: picker.closePicker()
                        Keys.onReturnPressed: picker.applySelected(picker.pickedItem)
                    }
                    Flow {
                        width: parent.width - 260
                        spacing: 6
                        Repeater {
                            model: picker.screenTargets
                            delegate: Raised {
                                required property var modelData
                                objectName: "wp-picker-target-" + modelData.id
                                look: picker.kit; height: 32
                                label: modelData.label
                                fill: picker.targetScreen === modelData.id ? picker.kit.yellow : picker.kit.face
                                onClicked: {
                                    picker.targetScreen = modelData.id
                                    picker.pendingCurrentSelect = picker.query.trim() === ""
                                    picker.selectedIndex = 0
                                    if (picker.pendingCurrentSelect) picker.selectActiveWallpaper()
                                }
                            }
                        }
                    }
                }

                // Thumbnail GridView (16:9 widescreen default)
                Rectangle {
                    id: gridArea
                    width: parent.width
                    height: parent.height - pickerFilters.height - 104
                    radius: 12
                    color: "transparent"

                    GridView {
                        id: grid
                        objectName: "wp-picker-grid"
                        readonly property int cols: Math.max(2, Math.floor((gridArea.width - 12) / 220))
                        readonly property int visibleCols: Math.max(1, Math.min(cols, Math.max(1, count)))
                        readonly property int cardW: picker.strip
                            ? Math.round((Math.max(96, height - 20) * 16) / 9) + 20
                            : Math.min(276, Math.floor((gridArea.width - 12) / visibleCols))
                        readonly property int cardH: picker.strip
                            ? Math.max(116, height - 8)
                            : Math.round((cardW - 20) * 9 / 16) + 20
                        anchors.centerIn: parent
                        width: picker.strip
                            ? Math.min(gridArea.width, Math.max(1, count) * cardW)
                            : Math.min(gridArea.width, visibleCols * cardW)
                        height: parent.height
                        flow: picker.strip ? GridView.FlowTopToBottom : GridView.FlowLeftToRight
                        currentIndex: picker.localIndex
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        cellWidth: cardW
                        cellHeight: cardH
                        model: picker.pageImages
                        reuseItems: true
                        cacheBuffer: picker.strip ? cardW : cardH
                        keyNavigationEnabled: false
                        ScrollBar.vertical: BrutScrollBar { look: picker.kit; visible: !picker.strip }
                        ScrollBar.horizontal: BrutScrollBar { look: picker.kit; visible: picker.strip }
                        SmoothWheel { flickable: grid; step: grid.cellHeight; enabled: !picker.strip }
                        WheelHandler {
                            enabled: picker.strip
                            onWheel: event => picker.moveSelection(event.angleDelta.y < 0 ? 1 : -1)
                        }

                        delegate: Item {
                            id: cell
                            required property var modelData
                            required property int index
                            readonly property bool selected: picker.localIndex === index
                            width: grid.cellWidth
                            height: grid.cellHeight

                            scale: selected || hover.hovered ? 1 : 0.94
                            Behavior on scale { NumberAnimation { duration: Motion.ms(170); easing.type: Easing.OutCubic } }
                            HoverHandler { id: hover }
                            Rectangle {
                                visible: cell.selected
                                x: 10; y: 10; width: parent.width-12; height: parent.height-12
                                color: picker.kit.ink; radius: 12
                            }
                            Rectangle {
                                anchors { fill: parent; margins: 6 }
                                radius: 10
                                color: cell.selected ? picker.kit.yellow : picker.kit.face
                                border.width: cell.selected ? 3 : 2
                                border.color: picker.kit.ink
                                clip: true

                                Rectangle {
                                    anchors { fill: parent; margins: 4 }
                                    radius: 6
                                    color: picker.kit.inset
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        asynchronous: true
                                        cache: false
                                        fillMode: picker.fitImage ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                        sourceSize: Qt.size(Math.min(480, grid.cardW * 1.5), Math.min(270, grid.cardH * 1.5))
                                        source: cell.modelData.path ? "file:///" + String(cell.modelData.path).replace(/\\/g, "/").replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F") : ""

                                        Rectangle {
                                            anchors.fill: parent
                                            visible: parent.status !== Image.Ready
                                            color: picker.kit.inset
                                            Text {
                                                anchors.centerIn: parent
                                                text: "\ue91b"; font.family: picker.kit.iconFont.family; font.pixelSize: 22
                                                color: picker.kit.secondary
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    visible: cell.selected
                                    x: 8; y: 8; width: 24; height: 24; radius: 7
                                    color: picker.kit.yellow; border.width: 2; border.color: picker.kit.ink
                                    Text { anchors.centerIn: parent; text: "✓"; font.bold: true; color: picker.kit.onFill }
                                }
                                MouseArea {
                                    objectName: "wp-card-" + cell.index
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        picker.pendingCurrentSelect = false
                                        if (picker.localIndex === cell.index) picker.applySelected(cell.modelData)
                                        else picker.selectedIndex = picker.pageStart + cell.index
                                    }
                                    onDoubleClicked: picker.applySelected(cell.modelData)
                                }
                            }
                        }
                    }

                    Column {
                        visible: picker.filteredImages.length === 0
                        anchors.centerIn: parent
                        spacing: 10
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: picker.rawImages.length === 0
                                ? ("No wallpapers found in " + (picker.activeProfile.folder || "Pictures"))
                                : "No wallpapers match your filter."
                            font: picker.kit.strongFont; color: picker.kit.secondary
                        }
                        Raised {
                            anchors.horizontalCenter: parent.horizontalCenter
                            look: picker.kit; label: "Open Wallpaper settings"; fill: picker.kit.accent
                            onClicked: {
                                picker.closePicker()
                                Shell.openSettingsPage(7)
                            }
                        }
                    }
                }

                // Bottom action bar
                Item {
                    width: parent.width; height: 34
                    Row {
                        visible: !pager.visible || parent.width > 550
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 7
                        Raised { look: picker.kit; width: 32; glyph: "\ue76b"; Accessible.name: "Previous wallpaper"; enabled: picker.selectedIndex>0; onClicked: picker.moveSelection(-1) }
                        Raised { look: picker.kit; width: 32; glyph: "\ue76c"; Accessible.name: "Next wallpaper"; enabled: picker.selectedIndex+1<picker.filteredImages.length; onClicked: picker.moveSelection(1) }
                    }
                    Row {
                        id: pager
                        visible: picker.pageCount > 1
                        x: parent.width > 550 ? 82 : 0
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Raised {
                            objectName: "wp-page-back"
                            look: picker.kit; width: 32; glyph: "\ue892"
                            Accessible.name: "Previous page"
                            enabled: picker.pageIndex > 0
                            onClicked: picker.turnPage(-1)
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            font: picker.kit.strongFont; color: picker.kit.text
                            text: (picker.pageIndex + 1) + " / " + picker.pageCount
                        }
                        Raised {
                            objectName: "wp-page-next"
                            look: picker.kit; width: 32; glyph: "\ue893"
                            Accessible.name: "Next page"
                            enabled: picker.pageIndex + 1 < picker.pageCount
                            onClicked: picker.turnPage(1)
                        }
                    }
                    Rectangle {
                        x: pager.visible ? pager.x + pager.width + 10 : 90
                        height: 32; width: Math.max(0, parent.width - x - 232); radius: 8
                        visible: width > 50
                        color: picker.kit.face; border.color: picker.kit.ink; border.width: 2
                        Text {
                            anchors.centerIn: parent; width: parent.width-20
                            horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle
                            textFormat: Text.PlainText
                            text: picker.pickedItem ? (picker.selectedIndex+1) + "  /  " + picker.filteredImages.length + "     " + (picker.pickedItem.name || picker.pickedItem.path) : "Select a wallpaper"
                            font: picker.kit.strongFont; color: picker.kit.text
                        }
                    }
                    Row {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 8
                        Raised {
                            look: picker.kit; height: 32; label: "Settings"
                            onClicked: { picker.closePicker(); Shell.openSettingsPage(7) }
                        }
                        Raised {
                            objectName: "wp-picker-apply"
                            look: picker.kit; height: 32; label: "Apply wallpaper"
                            fill: picker.kit.green
                            enabled: !!picker.pickedItem
                            onClicked: picker.applySelected(picker.pickedItem)
                        }
                    }
                }
            }
        }
    }
}
