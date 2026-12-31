pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import Yasb
import "../BrutKit"
import "../BrutSkin"
import "Model.js" as Model

// Neo-brutalist visual Wallpaper Chooser overlay. Opened by the WallpaperChooser bar widget,
// global hotkey, hotzone, or bar right-click menu.
Window {
    id: picker

    required property var theme
    property var display: Qt.application.screens[0]
    property string targetScreen: "all" // "all" or exact screen name
    property string query: ""
    property int selectedIndex: 0
    property bool expanded: true
    readonly property int pageSize: Math.max(2, Math.floor((width - 45) / 154))
    readonly property bool strip: !expanded
    onHeightChanged: if (visible) place()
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
        const out = []
        for (let i = 0; i < rawImages.length; ++i) {
            const img = rawImages[i]
            const name = String(img.name || img.path || "")
            if (!q || name.toLowerCase().includes(q)) out.push(img)
        }
        return out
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
    readonly property var insets: Model.safeInsets(Shell.state, display?.name ?? "", Qt.application.screens[0]?.name ?? "")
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
    width: Math.min(900, (display?.width ?? 1280) - insets.left - insets.right - 32) + shadowSize
    height: Math.min(strip ? 310 : 576, (display?.height ?? 720) - insets.top - insets.bottom - 30) + shadowSize
    visible: false

    WallpaperLibrary {
        id: lib
        folders: picker.activeProfile.folder ? [picker.activeProfile.folder] : []
        transition: ""
        transitionDuration: picker.activeProfile.duration ?? 800
    }

    function place() {
        const scr = display
        if (!scr) return
        const pad = connected ? 0 : 12
        const left = scr.virtualX + insets.left + pad
        const right = Math.max(left, scr.virtualX + scr.width - width - insets.right - pad)
        const top = scr.virtualY + insets.top + pad
        const bottom = Math.max(top, scr.virtualY + scr.height - height - insets.bottom - pad)
        const side = connected || originEdge ? anchorEdge : ""
        x = side === "left" ? left : side === "right" ? right : Math.round((left + right) / 2)
        y = side === "top" ? top : side === "bottom" ? bottom : Math.round((top + bottom) / 2)
    }

    function openPicker(screenName, edge) {
        originEdge = String(edge ?? "").split("-")[0]
        const scrs = Qt.application.screens
        let idx = screenName ? scrs.findIndex(s => s.name === screenName) : -1
        if (idx < 0) idx = 0
        display = scrs[idx] ?? scrs[0]
        targetScreen = display?.name || ("display-" + idx)
        expanded = true
        place()
        query = ""
        selectedIndex = 0
        opening = true
        lib.refresh()
        show()
        raise()
        requestActivate()
        Qt.callLater(refreshBackdrop)
        revealAnim.restart()
        openGuard.restart()
        keyScope.forceActiveFocus()
    }

    readonly property string backdrop: Skin.backdropMode === "none" && Skin.blurEnabled ? "blur" : Skin.backdropMode
    function refreshBackdrop() {
        if (visible) Shell.applyWindowBackdrop(title, backdrop)
    }
    onBackdropChanged: refreshBackdrop()
    Connections {
        target: Shell
        function onBackdropDaemonReadyChanged() { if (Shell.backdropDaemonReady) picker.refreshBackdrop() }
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
        interval: 50
        onTriggered: {
            const r = request
            const idx = Shell.wallpapers.screens.findIndex((s, i) => (s.name || ("display-" + i)) === r.target)
            if (r.target !== "all" && idx < 0) return
            Shell.wallpapers.applyToScreens(lib, r.path, r.target === "all" ? [] : [idx], r.duration, r.transition)
        }
    }

    function moveSelection(delta) {
        if (!filteredImages.length) return
        selectedIndex = Math.max(0, Math.min(filteredImages.length - 1, selectedIndex + delta))
        grid.positionViewAtIndex(selectedIndex, GridView.Contain)
    }

    onActiveChanged: {
        if (!active && visible && !opening) {
            Qt.callLater(() => {
                if (picker.visible && !picker.active && !picker.opening) picker.closePicker()
            })
        }
    }

    Timer { id: openGuard; interval: 200; onTriggered: picker.opening = false }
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
        Keys.onUpPressed: picker.moveSelection(-Math.max(1, Math.floor(grid.width / grid.cellWidth)))
        Keys.onDownPressed: picker.moveSelection(Math.max(1, Math.floor(grid.width / grid.cellWidth)))
        Keys.onReturnPressed: picker.applySelected(picker.pickedItem)
        Keys.onPressed: event => {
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
            width: picker.width - picker.shadowSize
            height: picker.height - picker.shadowSize
            topLeftRadius: picker.connected && (picker.anchorEdge === "top" || picker.anchorEdge === "left") ? 0 : 16
            topRightRadius: picker.connected && (picker.anchorEdge === "top" || picker.anchorEdge === "right") ? 0 : 16
            bottomLeftRadius: picker.connected && (picker.anchorEdge === "bottom" || picker.anchorEdge === "left") ? 0 : 16
            bottomRightRadius: picker.connected && (picker.anchorEdge === "bottom" || picker.anchorEdge === "right") ? 0 : 16
            color: Qt.alpha(picker.kit.paper, Skin.popupOpacity)
            border.width: 3; border.color: picker.kit.ink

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
                            objectName: "wp-layout"
                            visible: picker.filteredImages.length > 0
                            look: picker.kit; height: 30; glyph: "\ue80a"
                            label: picker.expanded ? "Strip" : "Grid"
                            onClicked: {
                                picker.expanded = !picker.expanded
                                Qt.callLater(() => grid.positionViewAtIndex(picker.selectedIndex, GridView.Contain))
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
                        onTextEdited: { picker.query = text; picker.selectedIndex = 0 }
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
                                onClicked: { picker.targetScreen = modelData.id; picker.selectedIndex = 0 }
                            }
                        }
                    }
                }

                // Thumbnail GridView
                Rectangle {
                    width: parent.width
                    height: parent.height - pickerFilters.height - 104
                    radius: 12
                    color: "transparent"

                    GridView {
                        id: grid
                        objectName: "wp-picker-grid"
                        anchors.centerIn: parent
                        width: Math.min(parent.width, Math.max(1,count) * 202)
                        height: parent.height
                        flow: picker.strip ? GridView.FlowTopToBottom : GridView.FlowLeftToRight
                        currentIndex: picker.selectedIndex
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        cellWidth: Math.floor(width / Math.max(1, Math.min(picker.pageSize, count)))
                        cellHeight: picker.strip ? height : Math.floor(height / 3)
                        model: picker.filteredImages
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
                            readonly property bool selected: picker.selectedIndex === index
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

                                Image {
                                    x: 4; y: 4
                                    width: parent.width - 8
                                    height: parent.height - 8; clip: true
                                    asynchronous: true
                                    cache: true
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize: Qt.size(320, 180)
                                    source: cell.modelData.path ? "file:///" + String(cell.modelData.path).replace(/\\/g, "/") : ""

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
                                        if (picker.selectedIndex === cell.index) picker.applySelected(cell.modelData)
                                        else picker.selectedIndex = cell.index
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
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 7
                        Raised { look: picker.kit; width: 32; glyph: "\ue76b"; Accessible.name: "Previous wallpaper"; enabled: picker.selectedIndex>0; onClicked: picker.moveSelection(-1) }
                        Raised { look: picker.kit; width: 32; glyph: "\ue76c"; Accessible.name: "Next wallpaper"; enabled: picker.selectedIndex+1<picker.filteredImages.length; onClicked: picker.moveSelection(1) }
                    }
                    Rectangle {
                        x: 90; height: 32; width: parent.width-322; radius: 8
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
