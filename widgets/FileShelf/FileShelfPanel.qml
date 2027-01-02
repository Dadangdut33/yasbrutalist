pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "../../shell/BrutShell/Model.js" as Model
import "../../shell/BrutShell/ProcessData.js" as ProcessData

// Reusable recent & subfolder-grouped files browser shared by the FileShelf bar widget
// and the Dashboard Files tab.
Column {
    id: panel

    required property Look kit
    property bool compact: false
    property real maxListHeight: 360
    signal manage()
    signal closeRequested()

    readonly property var service: Shell.fileShelf
    readonly property var config: service.config
    property string activeCategory: "all"
    property string activeTag: ""
    property string viewScope: "dashboard"
    readonly property string viewMode: service.viewFor(viewScope, activeCategory)
    onActiveCategoryChanged: activeTag = ""
    property string query: ""
    property var collapsedGroups: ({})
    property string copiedPath: ""

    spacing: 10

    Component.onCompleted: {
        if ((service.items?.length ?? 0) === 0 && !service.scanning)
            service.refresh(false)
    }

    TextEdit { id: clipBox; visible: false }
    Timer { id: copiedReset; interval: 1600; onTriggered: panel.copiedPath = "" }

    function toggleGroup(key) {
        const next = Object.assign({}, collapsedGroups)
        if (next[key]) delete next[key]
        else next[key] = true
        collapsedGroups = next
    }

    function kindMeta(kind) {
        return ({
            image:   { icon: "\ue91b", tone: "pink",   label: "Image" },
            video:   { icon: "\ue714", tone: "coral",  label: "Video" },
            audio:   { icon: "\ue8d6", tone: "purple", label: "Audio" },
            archive: { icon: "\uf012", tone: "orange", label: "Archive" },
            doc:     { icon: "\ue8a5", tone: "sky",    label: "Doc" },
            code:    { icon: "\ue943", tone: "teal",   label: "Code" }
        })[kind] ?? { icon: "\ue7c3", tone: "yellow", label: "File" }
    }

    readonly property var categoryItems: {
        const all = ProcessData.toList(service.items)
        if (activeCategory === "all") return all
        return all.filter(it => it.categoryId === activeCategory)
    }

    readonly property var availableTags: {
        const counts = new Map()
        for (const it of categoryItems) {
            const t = it.tag || ""
            if (!t) continue
            counts.set(t, (counts.get(t) || 0) + 1)
        }
        return Array.from(counts.entries())
            .sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]))
            .map(([name, count]) => ({ name, count }))
    }

    readonly property var filteredItems: {
        const q = query.trim().toLowerCase()
        return categoryItems.filter(it => {
            if (activeTag && (it.tag || "") !== activeTag) return false
            if (!q) return true
            const hay = ((it.name || "") + " " + (it.tag || "") + " " + (it.categoryName || "") + " " + (it.ext || "")).toLowerCase()
            return hay.includes(q)
        })
    }

    readonly property var groupedSections: viewMode === "grouped" ? service.grouped(filteredItems) : []

    // 1. Header + Recent / Gallery / Grouped switcher + Refresh & Settings
    Item {
        width: parent.width
        height: 32

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Text {
                text: "File shelf"
                font: panel.kit.titleFont
                color: panel.kit.text
                anchors.verticalCenter: parent.verticalCenter
            }
            Tag {
                anchors.verticalCenter: parent.verticalCenter
                look: panel.kit
                fill: panel.kit.sky
                label: panel.service.scanning ? "Scanning…" : String(panel.filteredItems.length)
            }
        }

        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 5

            Raised {
                objectName: "fileshelf-view-recent"
                look: panel.kit; height: 28
                glyph: "\ue8fd"; glyphSize: 12
                label: panel.compact ? "" : "List"
                Accessible.name: "Recent list view"
                ToolTip.visible: hovered; ToolTip.text: "Recent list view"
                fill: panel.viewMode === "recent" ? panel.kit.yellow : panel.kit.face
                onClicked: panel.service.rememberView(panel.viewScope, panel.activeCategory, "recent")
            }
            Raised {
                objectName: "fileshelf-view-gallery"
                look: panel.kit; height: 28
                glyph: "\uf0e2"; glyphSize: 12
                label: panel.compact ? "" : "Gallery"
                Accessible.name: "Gallery grid view"
                ToolTip.visible: hovered; ToolTip.text: "Gallery grid view"
                fill: panel.viewMode === "gallery" ? panel.kit.yellow : panel.kit.face
                onClicked: panel.service.rememberView(panel.viewScope, panel.activeCategory, "gallery")
            }
            Raised {
                objectName: "fileshelf-view-grouped"
                look: panel.kit; height: 28
                glyph: "\ue8b7"; glyphSize: 12
                label: panel.compact ? "" : "Grouped"
                Accessible.name: "Grouped by subfolder"
                ToolTip.visible: hovered; ToolTip.text: "Grouped by subfolder"
                fill: panel.viewMode === "grouped" ? panel.kit.yellow : panel.kit.face
                onClicked: panel.service.rememberView(panel.viewScope, panel.activeCategory, "grouped")
            }
            Raised {
                objectName: "fileshelf-refresh"
                look: panel.kit; width: 28; height: 28
                glyph: "\ue72c"
                Accessible.name: "Rescan folders"
                ToolTip.visible: hovered; ToolTip.text: "Rescan folders"
                enabled: !panel.service.scanning
                onClicked: panel.service.refresh(true)
            }
            Raised {
                objectName: "fileshelf-settings"
                look: panel.kit; width: 28; height: 28
                glyph: "\ue713"
                Accessible.name: "File shelf settings"
                ToolTip.visible: hovered; ToolTip.text: "File shelf settings"
                onClicked: panel.manage()
            }
        }
    }

    // 2. Category pills (All, Downloads, Screenshots, ...)
    // Two fixed-height selectors leave room for files even with many detected folders.
    Row {
        width: parent.width; spacing: 8
        BrutCombo {
            id: folders
            objectName: "fileshelf-folders"
            look: panel.kit; Accessible.name: "Source folder"
            width: tags.visible ? Math.floor((parent.width-8)*0.45) : parent.width
            maxPopupHeight: Math.min(216, panel.maxListHeight)
            model: [{id:"all", name:"All folders", count:panel.service.items.length}].concat(
                panel.service.categories.length ? panel.service.categories : panel.config.categories)
            labelFormatter: c => c.name + (c.count !== undefined ? " · " + c.count : "")
            currentIndex: Math.max(0, model.findIndex(c => c.id === panel.activeCategory))
            onActivated: idx => { panel.activeCategory = model[idx].id; panel.activeTag = "" }
        }
        BrutCombo {
            id: tags
            objectName: "fileshelf-tags"
            visible: panel.availableTags.length > 0
            look: panel.kit; Accessible.name: "Subfolder tags"
            width: parent.width - folders.width - 8
            itemHeight: 46; maxPopupHeight: Math.min(238, panel.maxListHeight)
            model: [{name:"",count:panel.categoryItems.length}].concat(panel.availableTags)
            currentIndex: Math.max(0,model.findIndex(t => t.name === panel.activeTag))
            labelFormatter: t => t.name ? t.name.split("/").pop() + " · " + t.count : "All tags · " + panel.availableTags.length
            ToolTip.visible: hovered && !!panel.activeTag
            ToolTip.text: panel.activeTag
            onActivated: idx => panel.activeTag = model[idx].name
            delegate: ItemDelegate {
                id: tagRow
                required property int index
                required property var modelData
                readonly property string path: modelData.name
                objectName: "fileshelf-tag-" + path
                width: tags.width - 8; height: tags.itemHeight
                Accessible.name: (path || "All tags") + ", " + modelData.count + " files"
                highlighted: tags.highlightedIndex === index
                ToolTip.visible: hovered && path.length > 16
                ToolTip.text: path
                background: Rectangle {
                    radius: 7
                    color: tagRow.highlighted ? panel.kit.highlight : panel.kit.face
                    border.width: tagRow.index === tags.currentIndex ? 2 : 0
                    border.color: panel.kit.teal
                }
                contentItem: Item {
                    Column {
                        width: parent.width - tagCount.width - 10
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            width: parent.width; elide: Text.ElideMiddle; textFormat: Text.PlainText
                            font: panel.kit.strongFont; color: panel.kit.text
                            text: tagRow.path.split("/").pop() || "All tags"
                        }
                        Text {
                            width: parent.width; elide: Text.ElideLeft; textFormat: Text.PlainText
                            font: panel.kit.smallFont; color: panel.kit.secondary
                            text: !tagRow.path ? "Include root files" : tagRow.path.split("/").slice(0,-1).join("/") || "Top level"
                        }
                    }
                    Tag {
                        id: tagCount; look: panel.kit; fill: panel.kit.teal; label: String(tagRow.modelData.count)
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }
    onAvailableTagsChanged: if (activeTag && !availableTags.some(t => t.name === activeTag)) activeTag = ""
    BrutField {
        objectName: "fileshelf-search"
        width: parent.width; look: panel.kit
        placeholderText: "Search files and folder paths…"
        text: panel.query; selectByMouse: true
        onTextEdited: panel.query = text
    }

    // Reusable file item row component
    component FileRow: Rectangle {
        id: fRow
        required property var entry
        readonly property var meta: panel.kindMeta(entry.kind)
        readonly property bool isImage: entry.kind === "image"
        width: parent ? parent.width : 300
        height: 54
        radius: 9
        color: rowHover.containsMouse ? panel.kit.highlight : panel.kit.inset
        border.width: 2
        border.color: panel.kit.ink

        MouseArea {
            id: rowHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                panel.closeRequested()
                panel.service.openFile(fRow.entry.path)
            }
        }

        // Thumbnail or file-type badge
        Rectangle {
            id: thumbBox
            x: 7; anchors.verticalCenter: parent.verticalCenter
            width: 40; height: 40; radius: 7
            color: Model.resolvedColor(Skin.current, fRow.meta.tone, "sky")
            border.width: 1.5; border.color: panel.kit.ink
            clip: true

            Image {
                id: thumbImg
                anchors.fill: parent
                visible: fRow.isImage && status === Image.Ready
                source: fRow.isImage ? Model.photoUrl(fRow.entry.path) : ""
                sourceSize: Qt.size(96, 96)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            Text {
                anchors.centerIn: parent
                visible: !thumbImg.visible
                text: fRow.meta.icon
                font.family: panel.kit.iconFont.family; font.pixelSize: 17
                color: Skin.readable(parent.color, panel.kit.onFill)
            }
        }

        // Name + subfolder tag + size + time
        Column {
            x: 56; anchors.verticalCenter: parent.verticalCenter
            width: Math.max(80, parent.width - 126)
            spacing: 3

            Text {
                width: parent.width
                text: fRow.entry.name || ""
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                font: panel.kit.strongFont
                color: panel.kit.text
            }

            Row {
                width: parent.width
                spacing: 6

                Rectangle {
                    visible: !!(fRow.entry.tag)
                    height: 17; width: Math.min(130, tagTxt.implicitWidth + 12); radius: 4
                    color: panel.kit.yellow
                    border.width: 1; border.color: panel.kit.ink
                    Text {
                        id: tagTxt
                        anchors { verticalCenter: parent.verticalCenter; left: parent.left; right: parent.right; leftMargin: 6; rightMargin: 6 }
                        text: fRow.entry.tag || ""
                        textFormat: Text.PlainText; elide: Text.ElideRight
                        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                        color: Skin.readable(parent.color, panel.kit.onFill)
                    }
                }

                Rectangle {
                    visible: panel.activeCategory === "all" && panel.config.categories.length > 1
                    height: 17; width: Math.min(96, catBadgeTxt.implicitWidth + 10); radius: 4
                    color: Model.resolvedColor(Skin.current, fRow.entry.categoryTone, "sky")
                    border.width: 1; border.color: panel.kit.ink
                    Text {
                        id: catBadgeTxt
                        anchors { verticalCenter: parent.verticalCenter; left: parent.left; right: parent.right; leftMargin: 5; rightMargin: 5 }
                        text: fRow.entry.categoryName || ""
                        textFormat: Text.PlainText; elide: Text.ElideRight
                        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Bold
                        color: Skin.readable(parent.color, panel.kit.onFill)
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: panel.service.formatSize(fRow.entry.size) + " · " + panel.service.relativeTime(fRow.entry.mtime)
                    font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.DemiBold
                    color: panel.kit.secondary
                }
            }
        }

        // Row actions: Reveal in Explorer + Copy path
        Row {
            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
            spacing: 4

            Raised {
                look: panel.kit; width: 26; height: 26
                glyph: "\ue8da"; glyphSize: 12
                Accessible.name: "Show in Explorer"
                ToolTip.visible: hovered; ToolTip.text: "Show in Explorer"
                onClicked: panel.service.revealInExplorer(fRow.entry.path)
            }
            Raised {
                look: panel.kit; width: 26; height: 26
                glyph: panel.copiedPath === fRow.entry.path ? "\ue73e" : "\ue8c8"; glyphSize: 12
                fill: panel.copiedPath === fRow.entry.path ? panel.kit.green : panel.kit.face
                Accessible.name: "Copy file path"
                ToolTip.visible: hovered; ToolTip.text: panel.copiedPath === fRow.entry.path ? "Copied!" : "Copy path"
                onClicked: {
                    clipBox.text = fRow.entry.path
                    clipBox.selectAll()
                    clipBox.copy()
                    panel.copiedPath = fRow.entry.path
                    copiedReset.restart()
                }
            }
        }
    }

    // Reusable gallery tile card component
    component GalleryCard: Rectangle {
        id: gCard
        required property var entry
        readonly property var meta: panel.kindMeta(entry.kind)
        readonly property bool isImage: entry.kind === "image"
        readonly property string extTag: String(entry.ext || "").replace(/^\./, "").toUpperCase().slice(0, 6)
        radius: 10
        color: gHover.containsMouse ? panel.kit.highlight : panel.kit.inset
        border.width: 2
        border.color: panel.kit.ink

        MouseArea {
            id: gHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                panel.closeRequested()
                panel.service.openFile(gCard.entry.path)
            }
        }

        Column {
            anchors { fill: parent; margins: 6 }
            spacing: 6

            // Visual thumbnail or color-coded poster stage
            Rectangle {
                width: parent.width
                height: Math.max(66, parent.height - 40)
                radius: 7
                color: Model.resolvedColor(Skin.current, gCard.meta.tone, "sky")
                border.width: 1.5
                border.color: panel.kit.ink
                clip: true

                Image {
                    id: gImg
                    anchors.fill: parent
                    visible: gCard.isImage && status === Image.Ready
                    source: gCard.isImage ? Model.photoUrl(gCard.entry.path) : ""
                    sourceSize: Qt.size(220, 220)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                Column {
                    anchors.centerIn: parent
                    visible: !gImg.visible
                    spacing: 4
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: gCard.meta.icon
                        font.family: panel.kit.iconFont.family
                        font.pixelSize: 24
                        color: Skin.readable(parent.parent.color, panel.kit.onFill)
                    }
                    Rectangle {
                        visible: gCard.extTag !== ""
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: 17; width: extLbl.implicitWidth + 10; radius: 4
                        color: panel.kit.paper
                        border.width: 1; border.color: panel.kit.ink
                        Text {
                            id: extLbl
                            anchors.centerIn: parent
                            text: gCard.extTag
                            font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                            color: panel.kit.text
                        }
                    }
                }

                // Subfolder tag pill (top-left)
                Rectangle {
                    visible: !!(gCard.entry.tag)
                    anchors { top: parent.top; left: parent.left; margins: 5 }
                    height: 17
                    width: Math.min(parent.width - 54, gTagTxt.implicitWidth + 10)
                    radius: 4
                    color: panel.kit.yellow
                    border.width: 1; border.color: panel.kit.ink
                    Text {
                        id: gTagTxt
                        anchors { fill: parent; leftMargin: 5; rightMargin: 5 }
                        verticalAlignment: Text.AlignVCenter
                        text: String(gCard.entry.tag || "").split("/").pop()
                        textFormat: Text.PlainText; elide: Text.ElideRight
                        font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                        color: Skin.readable(parent.color, panel.kit.onFill)
                    }
                }

                // Quick actions on hover (top-right)
                Row {
                    visible: gHover.containsMouse || panel.copiedPath === gCard.entry.path
                    anchors { top: parent.top; right: parent.right; margins: 4 }
                    spacing: 4
                    Raised {
                        look: panel.kit; width: 22; height: 22
                        glyph: "\ue8da"; glyphSize: 10
                        Accessible.name: "Show in Explorer"
                        ToolTip.visible: hovered; ToolTip.text: "Show in Explorer"
                        onClicked: panel.service.revealInExplorer(gCard.entry.path)
                    }
                    Raised {
                        look: panel.kit; width: 22; height: 22
                        glyph: panel.copiedPath === gCard.entry.path ? "\ue73e" : "\ue8c8"; glyphSize: 10
                        fill: panel.copiedPath === gCard.entry.path ? panel.kit.green : panel.kit.face
                        Accessible.name: "Copy file path"
                        ToolTip.visible: hovered; ToolTip.text: panel.copiedPath === gCard.entry.path ? "Copied!" : "Copy path"
                        onClicked: {
                            clipBox.text = gCard.entry.path
                            clipBox.selectAll()
                            clipBox.copy()
                            panel.copiedPath = gCard.entry.path
                            copiedReset.restart()
                        }
                    }
                }
            }

            // Filename & size/time footer
            Column {
                width: parent.width
                spacing: 1
                Text {
                    width: parent.width
                    text: gCard.entry.name || ""
                    textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                    font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
                    color: panel.kit.text
                }
                Text {
                    width: parent.width
                    text: panel.service.formatSize(gCard.entry.size) + " · " + panel.service.relativeTime(gCard.entry.mtime)
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.DemiBold
                    color: panel.kit.secondary
                }
            }
        }
    }

    // Flatten the group headers alongside files so even unlimited scans only paint visible rows.
    readonly property var groupedRows: {
        const rows = []
        for (const section of groupedSections) {
            rows.push({section})
            if (!collapsedGroups[section.key])
                for (const entry of section.items) rows.push({entry})
        }
        return rows
    }
    readonly property int groupHeight: groupedSections.length * 40 + (groupedRows.length - groupedSections.length) * 60
    readonly property int galleryCols: Math.max(2, Math.floor((width - 8) / (compact ? 132 : 148)))
    readonly property int galleryCellHeight: compact ? 136 : 148
    readonly property int galleryRows: Math.ceil(filteredItems.length / galleryCols)
    Item {
        width: parent.width
        height: panel.filteredItems.length === 0 ? 100
            : panel.viewMode === "recent"
                ? Math.min(Math.max(110, panel.filteredItems.length * 60 + 4), panel.maxListHeight)
                : panel.viewMode === "gallery"
                    ? Math.min(Math.max(144, panel.galleryRows * panel.galleryCellHeight + 4), panel.maxListHeight)
                    : Math.min(Math.max(110, panel.groupHeight + 4), panel.maxListHeight)

        // Empty / Error / Scanning state
        Rectangle {
            visible: panel.filteredItems.length === 0
            width: parent.width; height: 96; radius: 10
            color: panel.kit.inset; border.width: 2; border.color: panel.kit.ink
            Column {
                anchors.centerIn: parent; spacing: 4
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: panel.service.scanning ? "Scanning folders…"
                        : panel.service.error ? panel.service.error
                        : panel.query.trim() ? "No files match \"" + panel.query.trim() + "\""
                        : "No recent files found in this folder"
                    font: panel.kit.strongFont; color: panel.kit.text
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Add Downloads, Screenshots or custom folders in File shelf settings."
                    font: panel.kit.smallFont; color: panel.kit.secondary
                }
            }
        }

        // RECENT VIEW — virtualized ListView handles 1,000+ items smoothly with zero truncation
        ListView {
            id: recentList
            visible: panel.viewMode === "recent" && panel.filteredItems.length > 0
            anchors.fill: parent
            spacing: 6
            clip: true
            cacheBuffer: 320
            boundsBehavior: Flickable.StopAtBounds
            model: visible ? panel.filteredItems : []
            ScrollBar.vertical: BrutScrollBar { look: panel.kit }
            SmoothWheel { flickable: recentList; step: 112 }

            delegate: FileRow {
                required property var modelData
                entry: modelData
                width: recentList.width - (recentList.contentHeight > recentList.height + 1 ? 10 : 0)
            }
        }

        // GALLERY VIEW — virtualized GridView with live image thumbnails and color-coded file cards
        GridView {
            id: galleryGrid
            objectName: "fileshelf-gallery-grid"
            visible: panel.viewMode === "gallery" && panel.filteredItems.length > 0
            anchors.fill: parent
            clip: true
            cacheBuffer: 320
            boundsBehavior: Flickable.StopAtBounds
            // GridView computes contentHeight from cellWidth. Reserve scrollbar space from the known row count.
            readonly property real usableWidth: width - (panel.galleryRows * panel.galleryCellHeight > height + 1 ? 10 : 0)
            cellWidth: Math.max(1, Math.floor(usableWidth / panel.galleryCols))
            cellHeight: panel.galleryCellHeight
            model: visible ? panel.filteredItems : []
            ScrollBar.vertical: BrutScrollBar { look: panel.kit }
            SmoothWheel { flickable: galleryGrid; step: 132 }

            delegate: Item {
                id: gWrap
                required property var modelData
                width: galleryGrid.cellWidth
                height: galleryGrid.cellHeight
                GalleryCard {
                    x: 2; y: 2
                    width: parent.width - 8
                    height: parent.height - 8
                    entry: gWrap.modelData
                }
            }
        }

        ListView {
            id: groupScroll
            visible: panel.viewMode === "grouped" && panel.filteredItems.length > 0
            anchors.fill: parent; clip: true
            spacing: 6; cacheBuffer: 240
            model: visible ? panel.groupedRows : []
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: BrutScrollBar { look: panel.kit }
            SmoothWheel { flickable: groupScroll; step: 96 }
            delegate: Loader {
                id: grp
                required property var modelData
                readonly property var section: modelData.section
                width: groupScroll.width - 14
                height: section ? 34 : 54
                sourceComponent: section ? header : file
                Component {
                    id: file
                    FileRow { entry: grp.modelData.entry }
                }
                Component {
                    id: header
                    AbstractButton {
                        id: button
                        readonly property string title: grp.section.isRoot ? grp.section.categoryName + " (Root)" : grp.section.tag
                        objectName: "fileshelf-group-" + grp.section.tag
                        Accessible.name: title
                        padding: 8
                        onClicked: panel.toggleGroup(grp.section.key)
                        background: Rectangle {
                            color: button.hovered || button.visualFocus ? panel.kit.highlight : panel.kit.face
                            border.width: 2; border.color: panel.kit.ink; radius: 8
                        }
                        contentItem: Item {
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - badges.width - 8
                                font: panel.kit.strongFont; color: panel.kit.text
                                textFormat: Text.PlainText; elide: Text.ElideMiddle
                                text: (panel.collapsedGroups[grp.section.key] ? "▸  " : "▾  ") + button.title
                            }
                            Row {
                                id: badges; spacing: 6
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                Tag {
                                    visible: !grp.section.isRoot && panel.activeCategory === "all" && implicitWidth < grp.width/3
                                    look: panel.kit; fill: Model.resolvedColor(Skin.current, grp.section.categoryTone, "sky")
                                    label: grp.section.categoryName
                                }
                                Tag { look: panel.kit; fill: panel.kit.yellow; label: String(grp.section.items.length) }
                            }
                        }
                    }
                }
            }
        }
    }

    // Footer: accumulated index cache size + one-click Clear cache
    Item {
        objectName: "fileshelf-cache-bar"
        width: parent.width
        height: 28

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Cache · " + panel.service.cacheSizeLabel
                font: panel.kit.smallFont
                color: panel.kit.secondary
            }
            Text {
                visible: panel.service.items.length > 0
                anchors.verticalCenter: parent.verticalCenter
                text: "· " + panel.service.items.length + " indexed"
                font: panel.kit.smallFont
                color: panel.kit.secondary
            }
        }

        Raised {
            objectName: "fileshelf-panel-clear-cache"
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            look: panel.kit; height: 24
            glyph: "\ue74d"; glyphSize: 11
            label: "Clear cache"
            fill: panel.kit.face
            enabled: panel.service.cacheSizeBytes > 0 || panel.service.items.length > 0
            Accessible.name: "Clear File shelf cache"
            onClicked: panel.service.clearCache()
        }
    }
}
