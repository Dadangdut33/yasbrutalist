pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import Yasb
import "../../components"
import "../Tiles"
import "../.."
import "../../../BrutSkin"
import "../../../BrutKit"
import "../../Model.js" as Model

Window {
    id: edit
    ThemeReveal {}
    required property var theme
    required property int widgetIndex
    required property var display
    required property string baseline
    required property var draft
    readonly property Look kit: Look { theme: edit.theme; strongFont.family: "Segoe UI"; titleFont.family: "Segoe UI" }
    readonly property bool adding: widgetIndex < 0
    property string problem: ""
    property bool pinned: false
    property bool opening: true
    property bool pickingFiles: false
    property bool canvasOpen: false
    readonly property Loader canvasLoader: Loader {
        active: edit.canvasOpen
        sourceComponent: GalleryCanvas { editor: edit; photos: preview.mediaImages }
    }
    title: adding ? "Add desktop widget" : "Edit " + Model.desktopLabel(draft.kind)
    flags: Qt.Tool | Qt.WindowTitleHint | Qt.WindowCloseButtonHint | Qt.WindowStaysOnTopHint
    transientParent: null
    screen: display
    width: 432
    height: Math.min(body.height + 92, Math.min(620, Math.max(360, display.height - 96)))
    color: kit.paper
    Component.onCompleted: {
        const right = draft.x + Model.tileBaseWidth(draft.kind, draft) * draft.size / 100 + 14
        const left = right + width < display.width ? right : draft.x - width - 14
        x = display.virtualX + Math.max(12, Math.min(left, display.width - width - 12))
        y = display.virtualY + Math.max(48, Math.min(draft.y, display.height - height - 24))
        openGuard.restart()
    }
    Timer {
        id: openGuard
        interval: 160
        onTriggered: edit.opening = false
    }
    // Close automatically when clicking outside unless pinned or browsing files.
    onActiveChanged: {
        if (active) {
            opening = false
            return
        }
        if (!opening && !pinned && !pickingFiles && !canvasOpen && visible && !confirmModal.active) {
            Qt.callLater(() => {
                if (edit.visible && !edit.active && !edit.opening && !edit.pinned && !edit.pickingFiles && !edit.canvasOpen && !confirmModal.active)
                    edit.close()
            })
        }
    }
    onClosing: {
        if (Shell.desktopEditor === edit) Shell.desktopEditor = null
        destroy()
    }
    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (confirmModal.active) confirmModal.dismiss()
            else edit.close()
        }
    }

    WeatherForecast {
        id: editorWeather
        locationId: "weather"
        units: edit.draft.units === "imperial" ? "imperial" : "metric"
        hideDecimal: true
    }

    function cleanPath(urlObj) {
        return Model.photoPath(urlObj).replace(/\//g, "\\")
    }

    function editBand(index, count, weight) {
        const bands = Model.customBands(draft)
        const weights = bands.map((_, i) => draft.customWeights?.[i] ?? 1)
        if (count === 0) {
            bands.splice(index, 1)
            weights.splice(index, 1)
        } else {
            bands[index] = count
            weights[index] = weight
        }
        const changes = {customBands: bands, customWeights: weights}
        if (draft.photoLimit >= bands.reduce((sum, n) => sum + n, 0)) changes.photoLimit = 0
        problem = ""
        draft = Object.assign({}, draft, changes)
    }

    function addPhotos(urls) {
        const cur = draft.images?.length ? Array.from(draft.images) : (draft.imagePath ? [draft.imagePath] : [])
        for (const u of urls) {
            const p = cleanPath(u)
            if (p && !cur.includes(p)) cur.push(p)
        }
        const next = Object.assign({}, draft, { images: cur, imagePath: cur[0] ?? "" })
        problem = ""
        draft = next
    }

    function removePhoto(idx) {
        const cur = Array.from(draft.images ?? [])
        cur.splice(idx, 1)
        problem = ""
        draft = Object.assign({}, draft, { images: cur, imagePath: cur[0] ?? "" })
    }

    function movePhoto(idx, delta) {
        const cur = Array.from(draft.images ?? [])
        const dst = idx + delta
        if (dst < 0 || dst >= cur.length) return
        const item = cur.splice(idx, 1)[0]
        cur.splice(dst, 0, item)
        problem = ""
        draft = Object.assign({}, draft, { images: cur, imagePath: cur[0] ?? "" })
    }

    FileDialog {
        id: photoPicker
        title: "Choose photo(s) for " + edit.draft.kind
        fileMode: FileDialog.OpenFiles
        nameFilters: ["Image files (*.png *.jpg *.jpeg *.webp *.bmp *.gif)", "All files (*)"]
        onAccepted: {
            edit.pickingFiles = false
            edit.addPhotos(selectedFiles)
            edit.raise()
            edit.requestActivate()
        }
        onRejected: {
            edit.pickingFiles = false
            edit.raise()
            edit.requestActivate()
        }
    }

    FolderDialog {
        id: mediaFolderPicker
        title: "Choose image folder for " + edit.draft.kind
        onAccepted: {
            edit.pickingFiles = false
            edit.update("folder", edit.cleanPath(selectedFolder))
            edit.raise()
            edit.requestActivate()
        }
        onRejected: {
            edit.pickingFiles = false
            edit.raise()
            edit.requestActivate()
        }
    }

    function update(key, value) {
        problem = ""
        const patch = { [key]: value }
        if (key === "interval" && value && (draft.minInterval ?? 2) >= value)
            patch.minInterval = Math.max(1,value-1)
        draft = Object.assign({}, draft, patch)
    }
    function commit(remove) {
        if (remove) {
            confirmModal.ask(
                "Remove desktop widget?",
                "Remove this " + Model.desktopLabel(draft.kind) + " widget from your desktop?",
                "Remove",
                () => performCommit(true)
            )
            return
        }
        performCommit(false)
    }
    function performCommit(remove) {
        const target = Qt.application.screens.find(s => s.name === draft.screen) ?? Qt.application.screens[0]
        const next = Model.copy(draft)
        if (!next.clickThrough) delete next.clickThrough
        const old = Model.parse(baseline)?.desktop[widgetIndex]
        if (adding || !old || next.size !== old.size || Model.tileBaseWidth(next.kind, next) !== Model.tileBaseWidth(old.kind, old)
                || Model.tileBaseHeight(next.kind, next) !== Model.tileBaseHeight(old.kind, old))
            Model.editTile(next, next.x, next.y, next.size, target.width, target.height,
                Shell.gridEnabled ? { enabled: true, size: Shell.gridSize } : null)
        problem = Shell.saveWidget(widgetIndex, remove ? null : next, baseline)
        if (!problem) close()
    }
    component Tool: Raised { look: edit.kit }
    component Caption: Text { font: edit.kit.strongFont; color: edit.kit.text }
    component PaintRow: Row {
        id: paint
        required property string key
        required property string label
        required property string fallback
        spacing: 8
        readonly property string value: edit.draft[key] ?? fallback
        Caption { width: 82; text: paint.label; anchors.verticalCenter: parent.verticalCenter }
        Repeater {
            model: ["accent", "pink", "yellow", "green", "purple", paint.fallback]
            delegate: AbstractButton {
                id: swatch
                required property string modelData
                width: 20; height: 30
                Accessible.name: paint.label + " " + modelData
                onClicked: edit.update(paint.key, modelData)
                background: Rectangle {
                    radius: 5
                    color: Model.resolvedColor(Skin.current, swatch.modelData, paint.fallback)
                    border.color: edit.kit.ink
                    border.width: swatch.activeFocus || swatch.hovered || paint.value === swatch.modelData ? 3 : 1
                }
            }
        }
        BrutField {
            width: 90; look: edit.kit
            Accessible.name: paint.label + " hex"
            leftPadding: 8; rightPadding: 6
            text: String(Model.resolvedColor(Skin.current, paint.value, paint.fallback))
            validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
            onTextEdited: if (acceptableInput) edit.update(paint.key, text)
            onEditingFinished: text = Qt.binding(() => String(Model.resolvedColor(Skin.current, paint.value, paint.fallback)))
        }
        ColorPickButton {
            look: edit.kit
            swatchSize: 30
            anchors.verticalCenter: parent.verticalCenter
            dialogTitle: paint.label + " color"
            currentColor: Model.resolvedColor(Skin.current, paint.value, paint.fallback)
            onDialogOpened: edit.pickingFiles = true
            onDialogClosed: { edit.pickingFiles = false; edit.raise(); edit.requestActivate() }
            onPicked: hex => edit.update(paint.key, hex)
        }
    }
    Flickable {
        id: editorScroll
        objectName: "desktop-editor-scroll"
        anchors { top: parent.top; left: parent.left; right: parent.right; bottom: footerBar.top }
        contentWidth: width
        contentHeight: body.height + 28
        interactive: contentHeight > height + 1
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        ScrollBar.vertical: BrutScrollBar { look: edit.kit }
        SmoothWheel { flickable: editorScroll; step: 92 }
        Column {
            id: body
            x: 20; y: 16; width: 382; spacing: 14
            Row {
                width: parent.width; spacing: 8
                Text {
                    width: parent.width - keepLabel.implicitWidth - keepOpen.width - 16
                    anchors.verticalCenter: parent.verticalCenter
                    objectName: "desktop-editor-heading"
                    text: edit.title
                    font: edit.kit.titleFont
                    color: edit.kit.text
                    elide: Text.ElideRight
                }
                Caption {
                    id: keepLabel
                    text: "Keep editor open"
                    anchors.verticalCenter: parent.verticalCenter
                }
                BrutSwitch {
                    id: keepOpen
                    objectName: "desktop-pin"
                    look: edit.kit
                    anchors.verticalCenter: parent.verticalCenter
                    checked: edit.pinned
                    activeFocusOnTab: true
                    Keys.onSpacePressed: clicked()
                    Accessible.name: "Keep editor open when clicking outside"
                    ToolTip.text: "Keep this editor open while you click another window or move a widget."
                    ToolTip.visible: hovered || activeFocus
                    ToolTip.delay: 500
                    onClicked: edit.pinned = !checked
                }
            }
            BrutCombo {
                objectName: "editor-kind-picker"
                visible: edit.adding
                width: parent.width
                look: edit.kit
                Accessible.name: "Desktop widget type"
                model: Model.desktopKinds
                labelFormatter: kind => Model.desktopLabel(kind)
                currentIndex: model.indexOf(edit.draft.kind)
                onActivated: i => {
                    if (edit.draft.kind === model[i]) return
                    const prev = edit.draft
                    edit.draft = Object.assign(Model.newTile(model[i]), {
                        screen: prev.screen, x: prev.x, y: prev.y, size: prev.size, clickThrough: prev.clickThrough
                    })
                    editorScroll.contentY = 0
                }
            }
            TileFace {
                id: preview
                dashboardPreview: true
                objectName: "desktop-edit-preview"
                TapHandler {
                    enabled: (preview.isGallery || preview.isCollage) && preview.mediaImages.length > 1
                    cursorShape: Qt.PointingHandCursor
                    onTapped: eventPoint => preview.advancePhoto(eventPoint.position.x < preview.width * 0.35 ? -1 : 1)
                }
                anchors.horizontalCenter: parent.horizontalCenter
                readonly property real baseWidth: Model.tileBaseWidth(edit.draft.kind, edit.draft)
                readonly property real previewScale: Math.min(0.82, body.width / baseWidth, 290 / Model.tileBaseHeight(edit.draft.kind, edit.draft))
                spec: Object.assign({}, edit.draft, {size: previewScale * 100})
                width: Math.round(baseWidth * previewScale)
                height: Math.round(Model.tileBaseHeight(edit.draft.kind, edit.draft) * previewScale)
            }
            Column {
                visible: edit.draft.kind === "Dashboard"
                width: parent.width; spacing: 10
                Row {
                    width: parent.width; spacing: 12
                    Caption { text: "Starting tab"; anchors.verticalCenter: parent.verticalCenter }
                    BrutCombo {
                        id: startTab
                        objectName: "desktop-dashboard-start"
                        look: edit.kit; width: 186
                        Accessible.name: "Starting tab"
                        model: Model.dashboardTabs(Shell.editor?.draft ?? Shell.state)
                        labelFormatter: t => t.label
                        currentIndex: Math.max(0, model.findIndex(t => t.id === edit.draft.startTab))
                        onActivated: idx => edit.update("startTab", model[idx].id)
                    }
                }
                Row {
                    spacing: 10
                    BrutSwitch {
                        objectName: "desktop-dashboard-compact"
                        look: edit.kit; checked: edit.draft.compactTabs !== false
                        activeFocusOnTab: true; Keys.onSpacePressed: clicked()
                        Accessible.name: "Compact tabs"
                        onClicked: edit.update("compactTabs", !checked)
                    }
                    Caption { text: "Compact tabs"; anchors.verticalCenter: parent.verticalCenter }
                }
                Text {
                    width: parent.width; wrapMode: Text.Wrap; font: edit.kit.smallFont; color: edit.kit.secondary
                    text: "Drag the grip at the top to move the dashboard. Right-click to edit. Tabs and shortcuts follow Dashboard settings."
                }
            }
            Column {
                visible: ["NetworkHistory", "ScreenTime"].includes(edit.draft.kind)
                width: parent.width; spacing: 10
                Caption { text: "History range" }
                Row {
                    spacing: 8
                    Repeater {
                        model: [7, 14, 30]
                        delegate: Tool {
                            required property int modelData
                            objectName: "desktop-history-" + modelData
                            height: 32; label: modelData + " days"
                            fill: (edit.draft.historyDays ?? 7) === modelData ? edit.kit.yellow : edit.kit.face
                            onClicked: edit.update("historyDays", modelData)
                        }
                    }
                }
                Text {
                    width: parent.width; wrapMode: Text.Wrap; font: edit.kit.smallFont; color: edit.kit.secondary
                    text: "Uses local history. Adding this widget leaves your recording settings unchanged."
                }
            }
            Column {
                visible: edit.draft.kind === "GitHub"
                width: parent.width; spacing: 10
                Caption { text: "Board layout" }
                Row {
                    spacing: 8
                    Repeater {
                        model: [{ id: "heatmap", label: "16-Week Heatmap" }, { id: "compact", label: "Compact Streak" }]
                        delegate: Tool {
                            required property var modelData
                            objectName: "desktop-github-style-" + modelData.id
                            height: 32; label: modelData.label
                            fill: (edit.draft.githubStyle || "heatmap") === modelData.id ? edit.kit.yellow : edit.kit.face
                            onClicked: edit.update("githubStyle", modelData.id)
                        }
                    }
                }
                Grid {
                    columns: 2; columnSpacing: 12; rowSpacing: 8
                    Repeater {
                        model: [
                            ["showProfile", "Username"], ["showToday", "Today"],
                            ["showStreak", "Streak"], ["showMonths", "Month labels"],
                            ["showTotal", "Year total"], ["showBest", "Best streak"],
                            ["showStars", "Stars"]
                        ]
                        delegate: Row {
                            id: field
                            required property var modelData
                            width: 180; spacing: 8
                            BrutSwitch {
                                objectName: "desktop-github-" + field.modelData[0]
                                look: edit.kit; checked: edit.draft[field.modelData[0]] !== false
                                activeFocusOnTab: true; Keys.onSpacePressed: clicked()
                                Accessible.name: field.modelData[1]
                                onClicked: edit.update(field.modelData[0], !checked)
                            }
                            Caption { text: field.modelData[1]; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                }
                Row {
                    spacing: 10
                    Tool {
                        height: 32; label: "Open GitHub Settings"; fill: edit.kit.green
                        onClicked: { edit.close(); Shell.openSettingsPage(25) }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Shell.github.username ? ("@" + Shell.github.username) : "No username set"
                        font: edit.kit.smallFont; color: edit.kit.secondary
                    }
                }
            }
            ScrollView {
                visible: edit.draft.kind === "Note"
                width: parent.width; height: 94
                clip: true
                TextArea {
                    Accessible.name: "Note text"
                    text: edit.draft.kind === "Note" ? edit.draft.text ?? "" : ""
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.Wrap
                    color: edit.kit.text
                    font: edit.kit.strongFont
                    background: Rectangle { color: edit.kit.face; radius: 8; border.width: 2; border.color: edit.kit.ink }
                    onTextChanged: if (activeFocus && edit.draft.kind === "Note" && edit.draft.text !== text) edit.update("text", text)
                }
            }

            Row {
                visible: edit.draft.kind === "Music"
                spacing: 12; width: parent.width
                Caption { width: parent.width - 70; wrapMode: Text.WordWrap; text: "Fetch lyrics from LRCLIB using song, artist and album details" }
                BrutSwitch {
                    look: edit.kit; checked: !!edit.draft.showLyrics
                    Accessible.name: "Fetch lyrics"
                    onClicked: edit.update("showLyrics", !checked)
                }
            }
            SpectrumControls {
                visible: edit.draft.kind === "Visualizer"
                width: parent.width; kit: edit.kit; desktop: true
                options: edit.draft
                onEdited: (field, value) => edit.update(field, value)
            }

            // Gallery & Collage Book photo manager
            Column {
                visible: edit.draft.kind === "Gallery" || edit.draft.kind === "Collage"
                width: parent.width; spacing: 10

                Row {
                    visible: edit.draft.kind === "Gallery"; width: parent.width; spacing: 8
                    Caption { text: "Layout"; width: 64; anchors.verticalCenter: parent.verticalCenter }
                    Tool {
                        objectName: "gallery-single"; label: "Single"; height: 32
                        fill: edit.draft.galleryLayout !== "canvas" ? edit.kit.yellow : edit.kit.face
                        onClicked: edit.update("galleryLayout", "single")
                    }
                    Tool {
                        objectName: "gallery-canvas"; height: 32
                        label: edit.draft.galleryLayout === "canvas" ? "Edit canvas" : "Draw canvas"
                        fill: edit.draft.galleryLayout === "canvas" ? edit.kit.yellow : edit.kit.face
                        onClicked: edit.canvasOpen = true
                    }
                }

                Row {
                    width: parent.width; spacing: 8
                    Column {
                        width: parent.width - 60; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Caption {
                            id: framelessLabel
                            text: edit.draft.kind === "Collage" ? "Transparent background" : "Frameless (photo only)"
                        }
                        Text {
                            width: parent.width; wrapMode: Text.WordWrap
                            text: edit.draft.kind === "Collage"
                                ? "Show your wallpaper between photos. Keep the individual photo frames."
                                : "Hide the outer background, border and shadow."
                            font: edit.kit.smallFont; color: edit.kit.secondary
                        }
                    }
                    BrutSwitch {
                        objectName: edit.draft.kind === "Collage" ? "collage-frameless" : "gallery-frameless"
                        look: edit.kit; anchors.verticalCenter: parent.verticalCenter
                        checked: !!edit.draft.frameless
                        Accessible.name: framelessLabel.text
                        activeFocusOnTab: true
                        Keys.onSpacePressed: clicked()
                        onClicked: edit.update("frameless", !checked)
                    }
                }

                // Collage Book layouts
                Column {
                    visible: edit.draft.kind === "Collage"
                    width: parent.width; spacing: 6
                    id: arrangement
                    readonly property int capacity: Model.collageCapacity(edit.draft)
                    readonly property int limit: Model.collageLimit(edit.draft)
                    readonly property var bands: Model.customBands(edit.draft)
                    readonly property string unit: edit.draft.customColumns ? "Column" : "Row"
                    Caption { text: "Collage layout" }
                    Grid {
                        width: parent.width; columns: 3; columnSpacing: 8; rowSpacing: 8
                        Repeater {
                            model: Model.collagePresets.filter(p => p.id !== "custom")
                            delegate: Tool {
                                required property var modelData
                                objectName: "collage-preset-" + modelData.id
                                width: Math.floor((parent.width - 16) / 3)
                                height: 34
                                label: modelData.name
                                fill: (edit.draft.preset || "grid-2x2") === modelData.id ? edit.kit.yellow : edit.kit.face
                                onClicked: edit.update("preset", modelData.id)
                            }
                        }
                    }
                    Tool {
                        objectName: "collage-preset-custom"
                        width: parent.width; height: 32
                        label: "Custom rows & columns"
                        fill: edit.draft.preset === "custom" ? edit.kit.yellow : edit.kit.face
                        onClicked: edit.update("preset", "custom")
                    }
                    Rectangle {
                        visible: edit.draft.preset === "custom"
                        width: parent.width; height: bandEditor.implicitHeight + 20
                        color: edit.kit.inset; radius: 10
                        border.color: edit.kit.ink; border.width: 2
                        Column {
                            id: bandEditor
                            x: 10; y: 10; width: parent.width - 20; spacing: 8
                            Row {
                                width: parent.width; spacing: 6
                                Repeater {
                                    model: ["Rows", "Columns"]
                                    delegate: Tool {
                                        required property string modelData
                                        required property int index
                                        objectName: "collage-direction-" + index
                                        width: Math.floor((parent.width - 12) / 3); height: 30
                                        label: modelData
                                        fill: !!edit.draft.customColumns === (index === 1) ? edit.kit.sky : edit.kit.face
                                        onClicked: edit.update("customColumns", index === 1)
                                    }
                                }
                                Tool {
                                    objectName: "collage-add-band"
                                    label: "+ " + arrangement.unit; height: 30
                                    width: Math.floor((parent.width - 12) / 3); fill: edit.kit.green
                                    enabled: arrangement.bands.length < 6
                                    onClicked: edit.editBand(arrangement.bands.length, 2, 1)
                                }
                            }
                            Row {
                                width: parent.width
                                Text { width: 84; text: "Position"; font: edit.kit.smallFont; color: edit.kit.secondary }
                                Text { width: 96; text: "Photos"; font: edit.kit.smallFont; color: edit.kit.secondary }
                                Text { text: edit.draft.customColumns ? "Relative width" : "Relative height"; font: edit.kit.smallFont; color: edit.kit.secondary }
                            }
                            Repeater {
                                model: arrangement.bands.length
                                delegate: Row {
                                    id: band
                                    required property int index
                                    readonly property int count: arrangement.bands[index] ?? 1
                                    readonly property int weight: edit.draft.customWeights?.[index] ?? 1
                                    readonly property string title: arrangement.unit + " " + (index + 1)
                                    width: bandEditor.width; spacing: 5
                                    Caption { width: 66; text: band.title; anchors.verticalCenter: parent.verticalCenter }
                                    Tool {
                                        label: "−"; width: 28; height: 28; enabled: band.count > 1
                                        Accessible.name: "Remove a photo from " + band.title
                                        onClicked: edit.editBand(band.index, band.count - 1, band.weight)
                                    }
                                    Caption { width: 20; text: band.count; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter }
                                    Tool {
                                        objectName: "collage-more-" + band.index
                                        label: "+"; width: 28; height: 28; enabled: band.count < 6
                                        Accessible.name: "Add a photo to " + band.title
                                        onClicked: edit.editBand(band.index, band.count + 1, band.weight)
                                    }
                                    BrutSlider {
                                        look: edit.kit; from: 1; to: 6; stepSize: 1
                                        anchors.verticalCenter: parent.verticalCenter; width: band.width - 230
                                        value: band.weight; enabled: arrangement.bands.length > 1
                                        Accessible.name: band.title + " relative size"
                                        onMoved: edit.editBand(band.index, band.count, Math.round(value))
                                    }
                                    Caption { width: 30; text: band.weight + "×"; anchors.verticalCenter: parent.verticalCenter }
                                    Tool {
                                        label: "×"; width: 28; height: 28; fill: edit.kit.coral
                                        enabled: arrangement.bands.length > 1
                                        Accessible.name: "Delete " + band.title
                                        onClicked: edit.editBand(band.index, 0, 0)
                                    }
                                }
                            }
                        }
                    }
                    Row {
                        width: parent.width; spacing: 10
                        Caption {
                            width: 142; anchors.verticalCenter: parent.verticalCenter
                            text: "Photo limit · " + arrangement.limit + " / " + arrangement.capacity
                        }
                        BrutSlider {
                            objectName: "collage-photo-limit"
                            width: parent.width - 152; anchors.verticalCenter: parent.verticalCenter
                            look: edit.kit; from: 1; to: Math.max(2, arrangement.capacity); stepSize: 1
                            enabled: arrangement.capacity > 1
                            Accessible.name: "Maximum photos shown at once"
                            value: arrangement.limit
                            onMoved: edit.update("photoLimit", Math.round(value) === arrangement.capacity ? 0 : Math.round(value))
                        }
                    }
                    Row {
                        width: parent.width; spacing: 12
                        // Keep a small diagram in sight when the full photo preview scrolls offscreen.
                        Item {
                            id: diagram
                            visible: edit.draft.preset === "custom"
                            width: 100; height: 66
                            readonly property var tones: [edit.kit.sky, edit.kit.green, edit.kit.pink, edit.kit.yellow]
                            Repeater {
                                model: diagram.visible ? Model.collageRects(edit.draft, 300, 198, edit.draft.gap ?? 6, 0) : []
                                delegate: Rectangle {
                                    required property var modelData
                                    required property int index
                                    x: modelData.x / 3; y: modelData.y / 3
                                    width: modelData.w / 3; height: modelData.h / 3
                                    color: diagram.tones[index % diagram.tones.length]
                                    radius: 2; border.color: edit.kit.ink
                                }
                            }
                        }
                        Text {
                            width: parent.width - (diagram.visible ? diagram.width + 12 : 0)
                            anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.WordWrap
                            text: "Show up to " + arrangement.limit + (arrangement.limit === 1 ? " photo" : " photos")
                                + " at once. Auto change rotates through the entire collection."
                            color: edit.kit.secondary; font: edit.kit.smallFont
                        }
                    }
                    Row {
                        visible: (edit.draft.preset || "grid-2x2") !== "scrapbook"
                        width: parent.width; spacing: 10
                        Caption { width: 104; text: "Gap · " + (edit.draft.gap ?? 6) + " px"; anchors.verticalCenter: parent.verticalCenter }
                        BrutSlider {
                            width: parent.width - 114; anchors.verticalCenter: parent.verticalCenter
                            look: edit.kit; from: 0; to: 16; stepSize: 1
                            value: edit.draft.gap ?? 6
                            onMoved: edit.update("gap", Math.round(value))
                        }
                    }

                    // Rich Scrapbook customization options (card count, size, tilt angle, frame thickness & tape)
                    Rectangle {
                        objectName: "scrapbook-options"
                        visible: (edit.draft.preset || "grid-2x2") === "scrapbook"
                        width: parent.width
                        height: scrapCol.implicitHeight + 20
                        radius: 10
                        color: edit.kit.inset; border.width: 2; border.color: edit.kit.ink
                        Column {
                            id: scrapCol
                            x: 12; y: 10; width: parent.width - 24; spacing: 8
                            Caption { text: "Scrapbook style" }
                            Row {
                                width: parent.width; spacing: 6
                                Text { width: 92; text: "Polaroids"; font: edit.kit.smallFont; color: edit.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                                Repeater {
                                    model: [3, 4, 5, 6]
                                    delegate: Tool {
                                        required property int modelData
                                        objectName: "scrapbook-count-" + modelData
                                        label: String(modelData); width: 42; height: 26
                                        fill: (edit.draft.scrapbookCount ?? 4) === modelData ? edit.kit.yellow : edit.kit.face
                                        onClicked: edit.update("scrapbookCount", modelData)
                                    }
                                }
                            }
                            Row {
                                width: parent.width; spacing: 8
                                Text { width: 108; text: "Card size · " + (edit.draft.scrapbookScale ?? 52) + "%"; font: edit.kit.smallFont; color: edit.kit.text; anchors.verticalCenter: parent.verticalCenter }
                                BrutSlider {
                                    objectName: "scrapbook-scale"
                                    width: parent.width - 116; anchors.verticalCenter: parent.verticalCenter
                                    look: edit.kit; from: 38; to: 72; stepSize: 2
                                    value: edit.draft.scrapbookScale ?? 52
                                    onMoved: edit.update("scrapbookScale", Math.round(value))
                                }
                            }
                            Row {
                                width: parent.width; spacing: 8
                                Text { width: 108; text: "Tilt angle · " + (edit.draft.scrapbookTilt ?? 4) + "°"; font: edit.kit.smallFont; color: edit.kit.text; anchors.verticalCenter: parent.verticalCenter }
                                BrutSlider {
                                    objectName: "scrapbook-tilt"
                                    width: parent.width - 116; anchors.verticalCenter: parent.verticalCenter
                                    look: edit.kit; from: 0; to: 12; stepSize: 1
                                    value: edit.draft.scrapbookTilt ?? 4
                                    onMoved: edit.update("scrapbookTilt", Math.round(value))
                                }
                            }
                            Row {
                                width: parent.width; spacing: 8
                                Text { width: 108; text: "Frame · " + (edit.draft.scrapbookFrame ?? 6) + " px"; font: edit.kit.smallFont; color: edit.kit.text; anchors.verticalCenter: parent.verticalCenter }
                                BrutSlider {
                                    objectName: "scrapbook-frame"
                                    width: parent.width - 116; anchors.verticalCenter: parent.verticalCenter
                                    look: edit.kit; from: 2; to: 14; stepSize: 1
                                    value: edit.draft.scrapbookFrame ?? 6
                                    onMoved: edit.update("scrapbookFrame", Math.round(value))
                                }
                            }
                            Row {
                                width: parent.width; spacing: 10
                                Text { width: parent.width - 60; text: "Show masking tape strips"; font: edit.kit.smallFont; color: edit.kit.text; anchors.verticalCenter: parent.verticalCenter }
                                BrutSwitch {
                                    objectName: "scrapbook-tape"
                                    look: edit.kit; anchors.verticalCenter: parent.verticalCenter
                                    checked: edit.draft.scrapbookTape !== false
                                    onClicked: edit.update("scrapbookTape", !checked)
                                }
                            }
                        }
                    }
                }

                Row {
                    visible: edit.draft.kind === "Gallery"
                    width: parent.width; spacing: 8
                    Caption { width: parent.width - 60; text: "Show photo counter"; anchors.verticalCenter: parent.verticalCenter }
                    BrutSwitch {
                        objectName: "gallery-show-counter"
                        look: edit.kit; checked: edit.draft.showCounter !== false
                        activeFocusOnTab: true; Accessible.name: "Show photo counter"
                        Keys.onSpacePressed: clicked()
                        onClicked: edit.update("showCounter", !checked)
                    }
                }
                // Gallery fit
                Row {
                    visible: edit.draft.kind === "Gallery"
                    width: parent.width; spacing: 8
                    Caption { width: 84; text: "Image fit"; anchors.verticalCenter: parent.verticalCenter }
                    Tool {
                        label: "Cover (Fill)"; height: 30
                        fill: (edit.draft.fit || "cover") === "cover" ? edit.kit.yellow : edit.kit.face
                        onClicked: edit.update("fit", "cover")
                    }
                    Tool {
                        label: "Contain (Fit)"; height: 30
                        fill: edit.draft.fit === "contain" ? edit.kit.yellow : edit.kit.face
                        onClicked: edit.update("fit", "contain")
                    }
                }
                // Folder path scanner + auto-change + random shuffle + transition (shared by BOTH Gallery & Collage!)
                Column {
                    width: parent.width; spacing: 8
                    Caption { text: "Image folder (optional)" }
                    Row {
                        width: parent.width; spacing: 8
                        BrutField {
                            objectName: "desktop-media-folder"
                            look: edit.kit
                            width: parent.width - 96
                            placeholderText: "Paste folder path or browse…"
                            text: edit.draft.folder ?? ""
                            onTextEdited: edit.update("folder", text)
                        }
                        Tool {
                            objectName: "desktop-media-browse-folder"
                            width: 88; height: 34; label: "Browse"; fill: edit.kit.sky
                            onClicked: {
                                edit.pickingFiles = true
                                mediaFolderPicker.open()
                            }
                        }
                    }
                    Row {
                        width: parent.width; spacing: 8
                        visible: !!preview.mediaFolder
                        Text {
                            objectName: "desktop-folder-status"
                            width: parent.width - 96; wrapMode: Text.WordWrap; anchors.verticalCenter: parent.verticalCenter
                            text: preview.scanningFolder ? "Looking for photos…" : !preview.folderCount
                                ? "No photos found. Check the folder path and access."
                                : preview.folderCount + " in folder  ·  " + preview.mediaImages.length + " total"
                            color: edit.kit.secondary; font: edit.kit.smallFont
                        }
                        Tool {
                            width: 88; height: 30; label: "Rescan"
                            enabled: !preview.scanningFolder
                            onClicked: preview.folderLib.refresh()
                        }
                    }
                    // Revamped Slideshow Timing Card (clearly separates Fixed vs Per-Image Random scheduling)
                    Rectangle {
                        id: timingCard
                        width: parent.width
                        height: timingCol.implicitHeight + 20
                        radius: 10
                        color: edit.kit.inset
                        border.width: 2; border.color: edit.kit.ink
                        readonly property int maxSec: edit.draft.interval ?? 0
                        readonly property bool isMulti: edit.draft.kind === "Collage" || (edit.draft.kind === "Gallery" && edit.draft.galleryLayout === "canvas")
                        readonly property bool randomOn: !!edit.draft.randomInterval && maxSec > 2
                        readonly property var minSteps: Model.photoMinSteps(Math.max(5, maxSec))
                        readonly property int currentMinIdx: {
                            const cur = edit.draft.minInterval ?? 2
                            let best = 0, dist = Math.abs(minSteps[0] - cur)
                            for (let i = 1; i < minSteps.length; ++i) {
                                const d = Math.abs(minSteps[i] - cur)
                                if (d < dist) { dist = d; best = i }
                            }
                            return best
                        }

                        Column {
                            id: timingCol
                            x: 10; y: 10
                            width: parent.width - 20
                            spacing: 8

                            Row {
                                width: parent.width; spacing: 8
                                Caption {
                                    width: 90
                                    text: timingCard.randomOn ? "Max wait" : "Auto change"
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                BrutSlider {
                                    id: intervalSlider
                                    objectName: "desktop-media-interval"
                                    look: edit.kit
                                    width: Math.max(96, parent.width - 170)
                                    anchors.verticalCenter: parent.verticalCenter
                                    from: 0; to: Model.photoIntervalSteps.length - 1; stepSize: 1
                                    value: Model.photoIntervalIndex(timingCard.maxSec)
                                    Accessible.name: "Auto change interval"
                                    onMoved: edit.update("interval", Model.photoIntervalSteps[Math.round(value)] ?? 0)
                                }
                                Tag {
                                    anchors.verticalCenter: parent.verticalCenter
                                    look: edit.kit
                                    fill: timingCard.maxSec > 0 ? edit.kit.yellow : edit.kit.face
                                    label: Model.formatPhotoInterval(timingCard.maxSec)
                                }
                            }

                            Row {
                                visible: timingCard.maxSec > 2
                                width: parent.width; spacing: 8
                                Caption { width: 90; text: "Schedule"; anchors.verticalCenter: parent.verticalCenter }
                                Tool {
                                    objectName: "desktop-media-fixed-interval"
                                    height: 28; label: "Fixed"
                                    fill: !edit.draft.randomInterval ? edit.kit.yellow : edit.kit.face
                                    onClicked: edit.update("randomInterval", false)
                                }
                                Tool {
                                    objectName: "desktop-media-random-interval"
                                    height: 28; label: timingCard.isMulti ? "Random per image" : "Random wait"
                                    fill: !!edit.draft.randomInterval ? edit.kit.yellow : edit.kit.face
                                    onClicked: edit.update("randomInterval", !edit.draft.randomInterval)
                                }
                            }

                            Row {
                                id: minDelayRow
                                visible: timingCard.randomOn
                                width: parent.width; spacing: 8
                                Caption { width: 90; text: "Min wait"; anchors.verticalCenter: parent.verticalCenter }
                                BrutSlider {
                                    width: Math.max(96, parent.width - 170)
                                    objectName: "desktop-media-min-interval"; look: edit.kit
                                    anchors.verticalCenter: parent.verticalCenter
                                    from: 0; to: Math.max(1, timingCard.minSteps.length - 1)
                                    stepSize: 1; value: timingCard.currentMinIdx
                                    Accessible.name: "Minimum wait per image"
                                    onMoved: {
                                        const chosen = timingCard.minSteps[Math.round(value)] ?? 1
                                        edit.update("minInterval", chosen)
                                    }
                                }
                                Tag {
                                    anchors.verticalCenter: parent.verticalCenter
                                    look: edit.kit; fill: edit.kit.teal
                                    label: Model.formatPhotoInterval(edit.draft.minInterval ?? 2)
                                }
                            }

                            Text {
                                visible: timingCard.maxSec > 0
                                width: parent.width; wrapMode: Text.WordWrap
                                font: edit.kit.smallFont; color: edit.kit.secondary
                                text: timingCard.randomOn
                                    ? (timingCard.isMulti
                                        ? ("Each photo frame changes independently every " + Model.formatPhotoInterval(edit.draft.minInterval ?? 2) + " – " + Model.formatPhotoInterval(timingCard.maxSec) + ".")
                                        : ("Each photo waits a random " + Model.formatPhotoInterval(edit.draft.minInterval ?? 2) + " – " + Model.formatPhotoInterval(timingCard.maxSec) + " before changing."))
                                    : (timingCard.isMulti
                                        ? ("All frames advance together every " + Model.formatPhotoInterval(timingCard.maxSec) + ".")
                                        : ("Photo advances every " + Model.formatPhotoInterval(timingCard.maxSec) + "."))
                            }
                        }
                    }
                    Text {
                        visible: edit.draft.interval > 0 && !preview.scanningFolder && preview.mediaImages.length < 2
                        text: "Auto change needs at least two different photos."
                        color: edit.kit.secondary; font: edit.kit.smallFont
                    }
                    Row {
                        width: parent.width; spacing: 8
                        Caption { width: parent.width - 60; text: "Random order"; anchors.verticalCenter: parent.verticalCenter }
                        BrutSwitch {
                            objectName: "desktop-media-random"
                            look: edit.kit; anchors.verticalCenter: parent.verticalCenter
                            checked: !!edit.draft.random
                            activeFocusOnTab: true; Accessible.name: "Random order"
                            Keys.onSpacePressed: clicked()
                            onClicked: edit.update("random", !checked)
                        }
                    }
                    Row {
                        width: parent.width; spacing: 6
                        Caption { width: 84; text: "Transition"; anchors.verticalCenter: parent.verticalCenter }
                        Repeater {
                            model: Model.mediaTransitions
                            delegate: Tool {
                                required property var modelData
                                objectName: "desktop-media-tr-" + modelData.id
                                label: modelData.name; height: 28
                                fill: (edit.draft.transition || "fade") === modelData.id ? edit.kit.yellow : edit.kit.face
                                onClicked: edit.update("transition", modelData.id)
                            }
                        }
                    }
                }

                // Add / Manage Photos
                Row {
                    width: parent.width; spacing: 8
                    Tool {
                        objectName: "editor-add-photos"
                        glyph: "\ue91b"; label: "+ Add photo(s)"; height: 34; fill: edit.kit.green
                        onClicked: {
                            edit.pickingFiles = true
                            photoPicker.open()
                        }
                    }
                    Tool {
                        visible: (edit.draft.images ?? []).length > 0
                        label: "Clear photos"; height: 34; fill: edit.kit.coral
                        onClicked: {
                            edit.draft = Object.assign({}, edit.draft, { images: [], imagePath: "" })
                        }
                    }
                }

                // Thumbnail list with reorder & delete
                Flow {
                    visible: (edit.draft.images ?? []).length > 0
                    width: parent.width; spacing: 8
                    Repeater {
                        model: edit.draft.images ?? []
                        delegate: Rectangle {
                            id: thumbCard
                            required property string modelData
                            required property int index
                            width: 88; height: 76; radius: 8
                            color: edit.kit.inset; border.width: 2; border.color: edit.kit.ink
                            clip: true
                            Image {
                                anchors { top: parent.top; left: parent.left; right: parent.right; bottom: thumbControls.top; margins: 3 }
                                source: Model.photoUrl(thumbCard.modelData)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                            Row {
                                id: thumbControls
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 2 }
                                height: 20; spacing: 2
                                AbstractButton {
                                    width: 26; height: 18; padding: 0; enabled: thumbCard.index > 0
                                    onClicked: edit.movePhoto(thumbCard.index, -1)
                                    background: Rectangle { radius: 4; color: parent.hovered ? edit.kit.yellow : edit.kit.paper; border.width: 1; border.color: edit.kit.ink }
                                    contentItem: Text { text: "←"; font.pixelSize: 10; font.bold: true; color: edit.kit.text; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                }
                                AbstractButton {
                                    width: 26; height: 18; padding: 0; enabled: thumbCard.index < (edit.draft.images ?? []).length - 1
                                    onClicked: edit.movePhoto(thumbCard.index, 1)
                                    background: Rectangle { radius: 4; color: parent.hovered ? edit.kit.yellow : edit.kit.paper; border.width: 1; border.color: edit.kit.ink }
                                    contentItem: Text { text: "→"; font.pixelSize: 10; font.bold: true; color: edit.kit.text; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                }
                                AbstractButton {
                                    width: 26; height: 18; padding: 0
                                    onClicked: edit.removePhoto(thumbCard.index)
                                    background: Rectangle { radius: 4; color: edit.kit.coral; border.width: 1; border.color: edit.kit.ink }
                                    contentItem: Text { text: "×"; font.pixelSize: 11; font.bold: true; color: edit.kit.onFill; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                }
                            }
                        }
                    }
                }

                Caption { text: edit.draft.kind === "Collage" ? "Book title / caption" : "Photo caption (optional)" }
                BrutField {
                    objectName: "desktop-media-caption"
                    look: edit.kit; width: parent.width
                    maximumLength: 64
                    placeholderText: edit.draft.kind === "Collage" ? "e.g. Summer Trip, Favorites" : "Optional label below photo"
                    text: edit.draft.caption ?? ""
                    onTextEdited: edit.update("caption", text)
                }
            }
            Column {
                visible: edit.draft.kind === "Weather"
                width: parent.width; spacing: 8
                Caption { text: "Widget look" }
                Grid {
                    width: parent.width; columns: 2; columnSpacing: 8; rowSpacing: 8
                    Repeater {
                        model: Model.desktopWeatherStyles
                        delegate: Tool {
                            required property var modelData
                            objectName: "weather-style-" + modelData.id
                            width: Math.floor((parent.width - 8) / 2); height: 34
                            label: modelData.name
                            fill: (edit.draft.weatherStyle || "classic") === modelData.id ? edit.kit.yellow : edit.kit.face
                            onClicked: edit.update("weatherStyle", modelData.id)
                        }
                    }
                }
                Caption { text: "Temperature units" }
                Row {
                    spacing: 10
                    Repeater {
                        model: [{ id: "metric", label: "Metric (°C)" }, { id: "imperial", label: "Imperial (°F)" }]
                        delegate: Tool {
                            required property var modelData
                            width: 177
                            label: modelData.label
                            fill: (edit.draft.units ?? "metric") === modelData.id ? edit.kit.accent : edit.kit.face
                            onClicked: edit.update("units", modelData.id)
                        }
                    }
                }
                Caption {
                    text: "City" + (editorWeather.hasLocation && editorWeather.location.name ? " · " + editorWeather.location.name : "")
                }
                BrutField {
                    id: weatherCityField
                    objectName: "desktop-weather-city"
                    look: edit.kit; width: parent.width
                    placeholderText: "Search city (shared across Weather widgets)…"
                    Accessible.name: "Weather city"
                    onTextChanged: editorWeather.search(text)
                }
                Text {
                    visible: text !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: editorWeather.searching ? "Searching…" : editorWeather.searchError
                    font: edit.kit.smallFont
                    color: edit.kit.secondary
                }
                Repeater {
                    model: editorWeather.searchResults.slice(0, 3)
                    delegate: Tool {
                        required property var modelData
                        width: parent.width - 3
                        label: modelData.country ? modelData.name + ", " + modelData.country : modelData.name
                        onClicked: {
                            editorWeather.setLocation(modelData)
                            weatherCityField.text = ""
                        }
                    }
                }
            }
            Row {
                visible: edit.draft.kind === "Clock" || edit.draft.kind === "Date"
                spacing: 12
                Repeater {
                    model: edit.draft.kind === "Date" ? Model.dateFormats : Model.options.BrutClock.format
                    delegate: Tool {
                        required property string modelData
                        label: modelData; width: 113
                        fill: Model.desktopFormat(edit.draft) === modelData ? edit.kit.accent : edit.kit.face
                        onClicked: edit.update(edit.draft.kind === "Date" ? "dateFormat" : "format", modelData)
                    }
                }
            }
            Column {
                visible: edit.draft.kind === "Clock" || edit.draft.kind === "Date"
                width: parent.width; spacing: 6
                Caption { text: edit.draft.kind === "Clock" ? "Time format" : "Date format" }
                BrutField {
                    objectName: "desktop-format"
                    look: edit.kit; width: parent.width
                    Accessible.name: "Custom format"
                    maximumLength: 96
                    text: edit.draft.kind === "Date" ? edit.draft.dateFormat ?? Model.dateFormats[0] : edit.draft.format ?? "HH:mm"
                    onTextEdited: edit.update(edit.draft.kind === "Date" ? "dateFormat" : "format", text)
                }
                Caption { text: "Use HH:mm:ss, h:mm AP or ddd, d MMM yyyy"; color: edit.kit.secondary }
            }
            Column {
                visible: ["Clock", "Date", "Weather", "Pomodoro", "Note"].includes(edit.draft.kind)
                width: parent.width; spacing: 6
                Caption {
                    text: edit.draft.kind === "Clock" || edit.draft.kind === "Date" ? "Top date format"
                        : edit.draft.kind === "Weather" ? "Custom header (optional)"
                        : edit.draft.kind === "Pomodoro" ? "Custom title (optional)"
                        : "Card title (optional)"
                }
                BrutField {
                    objectName: "desktop-caption"
                    look: edit.kit; width: parent.width
                    Accessible.name: edit.draft.kind === "Clock" || edit.draft.kind === "Date" ? "Top date format"
                        : edit.draft.kind === "Pomodoro" ? "Custom title" : "Card header"
                    maximumLength: 96
                    placeholderText: edit.draft.kind === "Clock" || edit.draft.kind === "Date" ? "e.g. ddd, d MMM (leave empty to hide)"
                        : edit.draft.kind === "Weather" ? "Leave empty to show city name"
                        : edit.draft.kind === "Pomodoro" ? "Leave empty to show Focus / Break mode"
                        : "Leave empty to hide card title"
                    text: Model.desktopCaption(edit.draft)
                    onTextEdited: edit.update("captionFormat", text)
                }
                Caption {
                    visible: edit.draft.kind === "Clock" || edit.draft.kind === "Date" || edit.draft.kind === "Pomodoro"
                    color: edit.kit.secondary
                    text: edit.draft.kind === "Pomodoro"
                        ? "Replaces the FOCUS / BREAK label on top of the timer card."
                        : "Qt date pattern shown above the main readout (e.g. ddd, d MMM or dddd)."
                }
            }
            PaintRow { visible: edit.draft.kind !== "Dashboard" && !edit.draft.frameless; label: "Background"; key: "fill"; fallback: "paper" }
            PaintRow { visible: edit.draft.kind !== "Dashboard"; label: edit.draft.kind === "Visualizer" ? "Signal" : "Text"; key: "foreground"; fallback: edit.draft.kind === "Music" ? "text" : "onFill" }
            Row {
                spacing: 12
                Caption { text: "Size"; width: 74; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    look: edit.kit; width: 220; from: 75; to: 150; stepSize: 1
                    value: edit.draft.size; Accessible.name: "Size"
                    onMoved: edit.update("size", Math.round(value))
                }
                Caption { text: edit.draft.size + "%"; anchors.verticalCenter: parent.verticalCenter }
            }
            Rectangle {
                width: parent.width
                height: lockCol.implicitHeight + 20
                radius: 10
                color: edit.kit.inset
                border.width: 2
                border.color: edit.kit.ink
                Column {
                    id: lockCol
                    x: 12; y: 10; width: parent.width - 24; spacing: 8
                    Row {
                        width: parent.width; spacing: 10
                        Column {
                            width: parent.width - 56; spacing: 2
                            Caption { text: "Click-through" }
                            Text {
                                width: parent.width
                                text: "Passes clicks to the desktop. Unlock later in Shell Settings → Desktop widgets."
                                font: edit.kit.smallFont
                                color: edit.kit.secondary
                                wrapMode: Text.WordWrap
                            }
                        }
                        BrutSwitch {
                            objectName: "desktop-click-through"
                            look: edit.kit
                            anchors.verticalCenter: parent.verticalCenter
                            activeFocusOnTab: true
                            Accessible.name: "Click-through"
                            checked: !!edit.draft.clickThrough
                            Keys.onSpacePressed: clicked()
                            onClicked: edit.update("clickThrough", !checked)
                        }
                    }
                    Row {
                        visible: !!edit.draft.clickThrough && ["Music", "Pomodoro", "Gallery", "Collage", "Note"].includes(edit.draft.kind)
                        width: parent.width; spacing: 10
                        Column {
                            width: parent.width - 56; spacing: 2
                            Caption {
                                id: controlsLabel
                                text: edit.draft.kind === "Note" ? "Allow note editing" : "Allow button clicks"
                            }
                            Text {
                                width: parent.width
                                text: edit.draft.kind === "Note"
                                    ? "Click the text area to type. The note stays locked and clicks on its edges pass through."
                                    : edit.draft.kind === "Music"
                                    ? "Keep playback buttons clickable while the rest of the card passes clicks through."
                                    : edit.draft.kind === "Pomodoro"
                                        ? "Keep Start/Pause and Reset buttons clickable while the rest passes clicks through."
                                        : edit.draft.random
                                            ? "Keep a compact shuffle button clickable while the rest passes clicks through."
                                            : "Keep compact prev/next photo buttons clickable while the rest passes clicks through."
                                font: edit.kit.smallFont
                                color: edit.kit.secondary
                                wrapMode: Text.WordWrap
                            }
                        }
                        BrutSwitch {
                            objectName: "desktop-click-through-controls"
                            look: edit.kit
                            anchors.verticalCenter: parent.verticalCenter
                            activeFocusOnTab: true
                            Accessible.name: controlsLabel.text + " while click-through is on"
                            checked: !!edit.draft.interactiveControls
                            Keys.onSpacePressed: clicked()
                            onClicked: edit.update("interactiveControls", !checked)
                        }
                    }
                    Column {
                        visible: ["Gallery", "Collage"].includes(edit.draft.kind)
                            && (!edit.draft.clickThrough || !!edit.draft.interactiveControls)
                        width: parent.width; spacing: 6
                        Caption { text: "Photo buttons" }
                        Row {
                            spacing: 7
                            Repeater {
                                model: [{id:"always", label:"Always"}, {id:"hover", label:"On hover"}, {id:"hidden", label:"Hidden"}]
                                delegate: Tool {
                                    required property var modelData
                                    objectName: "photo-buttons-" + modelData.id
                                    height: 31; label: modelData.label
                                    fill: (edit.draft.photoButtons ?? "always") === modelData.id ? edit.kit.yellow : edit.kit.face
                                    onClicked: edit.update("photoButtons", modelData.id)
                                }
                            }
                        }
                        Text {
                            width: parent.width; wrapMode: Text.WordWrap
                            font: edit.kit.smallFont; color: edit.kit.secondary
                            text: preview.mediaImages.length < 2
                                ? (edit.draft.random ? "Add at least two photos to use the shuffle button." : "Add at least two photos to use the arrows.")
                                : edit.draft.photoButtons === "hover"
                                ? (edit.draft.random ? "Hover anywhere on the photo to reveal the shuffle button." : "Hover anywhere on the photo to reveal the arrows.")
                                : edit.draft.photoButtons === "hidden"
                                    ? (edit.draft.random ? "The bottom-right shuffle button stays clickable even when hidden." : "The bottom-right arrows stay clickable even when hidden.")
                                    : (edit.draft.random ? "The shuffle button stays visible in the bottom-right corner." : "The arrows stay visible in the bottom-right corner.")
                        }
                    }
                    Row {
                        width: parent.width; spacing: 10
                        Caption {
                            width: parent.width - 56
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Desktop snap grid (" + Shell.gridSize + " px)"
                        }
                        BrutSwitch {
                            objectName: "desktop-grid-quick"
                            look: edit.kit
                            anchors.verticalCenter: parent.verticalCenter
                            activeFocusOnTab: true
                            Accessible.name: "Desktop snap grid"
                            checked: Shell.gridEnabled
                            Keys.onSpacePressed: clicked()
                            onClicked: {
                                edit.problem = Shell.saveGrid(!Shell.gridEnabled, Shell.gridSize)
                                if (!edit.problem) edit.baseline = Shell.source
                            }
                        }
                    }
                }
            }
            Flow {
                width: parent.width; spacing: 9
                Repeater {
                    model: ["primary", "**"].concat(Qt.application.screens.map(s => s.name).filter(Boolean))
                    delegate: Tool {
                        required property string modelData
                        width: Math.min(172, implicitWidth)
                        label: modelData === "**" ? "All displays" : modelData === "primary" ? "Primary" : modelData
                        fill: edit.draft.screen === modelData ? edit.kit.accent : edit.kit.face
                        onClicked: edit.update("screen", modelData)
                    }
                }
            }
            Caption {
                visible: !!edit.problem; width: parent.width; wrapMode: Text.Wrap
                color: edit.theme.colors.critical; text: edit.problem
            }
        }
    }
    Rectangle {
        id: footerBar
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 58
        color: edit.kit.inset
        Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 2; color: edit.kit.ink }
        Row {
            anchors.centerIn: parent
            spacing: 12
            Tool {
                objectName: "remove-widget"
                visible: !edit.adding
                label: "Remove"
                width: 118; height: 34; fill: edit.kit.coral
                onClicked: edit.commit(true)
            }
            Tool { label: "Cancel"; width: 96; height: 34; onClicked: edit.close() }
            Tool {
                objectName: "save-widget"
                label: edit.adding ? "Add" : "Save"; width: 118; height: 34; fill: edit.kit.green
                onClicked: edit.commit(false)
            }
        }
    }
    ConfirmDialog {
        id: confirmModal
        objectName: "desktop-confirm"
        look: edit.kit
    }
}
