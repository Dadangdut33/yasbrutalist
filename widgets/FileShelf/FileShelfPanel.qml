pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"
import "../BrutShell/Model.js" as Model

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
    property string viewMode: service.config.defaultView || "recent"
    property string query: ""
    property var collapsedGroups: ({})
    property var expandedGroups: ({})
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

    function expandAllInGroup(key) {
        const next = Object.assign({}, expandedGroups)
        next[key] = true
        expandedGroups = next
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
        const all = service.toList(service.items)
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
            .slice(0, 12)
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

    // 1. Header + Recent / Grouped switcher + Refresh & Settings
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
            spacing: 6

            Raised {
                objectName: "fileshelf-view-recent"
                look: panel.kit; height: 28
                label: "Recent"
                fill: panel.viewMode === "recent" ? panel.kit.yellow : panel.kit.face
                onClicked: panel.viewMode = "recent"
            }
            Raised {
                objectName: "fileshelf-view-grouped"
                look: panel.kit; height: 28
                label: "Grouped"
                fill: panel.viewMode === "grouped" ? panel.kit.yellow : panel.kit.face
                onClicked: panel.viewMode = "grouped"
            }
            Raised {
                objectName: "fileshelf-refresh"
                look: panel.kit; width: 28; height: 28
                glyph: "\ue72c"
                Accessible.name: "Rescan folders"
                enabled: !panel.service.scanning
                onClicked: panel.service.refresh(true)
            }
            Raised {
                objectName: "fileshelf-settings"
                look: panel.kit; width: 28; height: 28
                glyph: "\ue713"
                Accessible.name: "File shelf settings"
                onClicked: panel.manage()
            }
        }
    }

    // 2. Category pills (All, Downloads, Screenshots, ...)
    Flow {
        width: parent.width
        spacing: 6

        Raised {
            objectName: "fileshelf-cat-all"
            look: panel.kit; height: 28
            label: "All (" + (panel.service.items?.length ?? 0) + ")"
            fill: panel.activeCategory === "all" ? panel.kit.yellow : panel.kit.face
            onClicked: { panel.activeCategory = "all"; panel.activeTag = "" }
        }

        Repeater {
            model: panel.service.categories.length ? panel.service.categories : panel.config.categories
            delegate: Raised {
                required property var modelData
                objectName: "fileshelf-cat-" + modelData.id
                look: panel.kit; height: 28
                glyph: modelData.icon || "\ue8b7"; glyphSize: 12
                label: modelData.name + (modelData.count !== undefined ? (" · " + modelData.count) : "")
                fill: panel.activeCategory === modelData.id
                    ? Model.resolvedColor(Skin.current, modelData.tone, "sky")
                    : panel.kit.face
                onClicked: { panel.activeCategory = modelData.id; panel.activeTag = "" }
            }
        }
    }

    // 3. Search filter + automatic subfolder tag pills
    Column {
        width: parent.width
        spacing: 6

        BrutField {
            objectName: "fileshelf-search"
            width: parent.width
            look: panel.kit
            placeholderText: "Filter files or folder tags…"
            text: panel.query
            selectByMouse: true
            onTextEdited: panel.query = text
        }

        Flow {
            visible: panel.availableTags.length > 0 && panel.viewMode === "recent"
            width: parent.width
            spacing: 5

            Raised {
                look: panel.kit; height: 24
                label: "All tags"
                fill: panel.activeTag === "" ? panel.kit.teal : panel.kit.inset
                onClicked: panel.activeTag = ""
            }
            Repeater {
                model: panel.availableTags
                delegate: Raised {
                    required property var modelData
                    objectName: "fileshelf-tag-" + modelData.name
                    look: panel.kit; height: 24
                    glyph: "\ue8b7"; glyphSize: 11
                    label: modelData.name + " (" + modelData.count + ")"
                    fill: panel.activeTag === modelData.name ? panel.kit.teal : panel.kit.inset
                    onClicked: panel.activeTag = (panel.activeTag === modelData.name ? "" : modelData.name)
                }
            }
        }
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
                panel.service.openFile(fRow.entry.path)
                panel.closeRequested()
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

    // 4. Virtualized Recent list OR Grouped subfolder view
    Item {
        width: parent.width
        height: panel.filteredItems.length === 0 ? 100
            : panel.viewMode === "recent"
                ? Math.min(Math.max(110, panel.filteredItems.length * 60 + 4), panel.maxListHeight)
                : Math.min(Math.max(110, groupContent.implicitHeight + 4), panel.maxListHeight)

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

        // GROUPED VIEW — grouped automatically by subfolder tag with per-group lazy expansion
        Flickable {
            id: groupScroll
            visible: panel.viewMode === "grouped" && panel.filteredItems.length > 0
            anchors.fill: parent
            contentWidth: width
            contentHeight: groupContent.implicitHeight + 4
            interactive: contentHeight > height + 1
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            ScrollBar.vertical: BrutScrollBar { look: panel.kit }
            SmoothWheel { flickable: groupScroll; step: 96 }

            Column {
                id: groupContent
                width: groupScroll.width - (groupScroll.interactive ? 10 : 0)
                spacing: 6

                Repeater {
                    model: panel.viewMode === "grouped" ? panel.groupedSections : []
                    delegate: Column {
                        id: grp
                        required property var modelData
                        readonly property bool collapsed: !!panel.collapsedGroups[modelData.key]
                        readonly property bool showAll: !!panel.expandedGroups[modelData.key]
                        readonly property int limit: showAll ? modelData.items.length : 25
                        width: groupContent.width
                        spacing: 5

                        Rectangle {
                            objectName: "fileshelf-group-" + grp.modelData.tag
                            width: parent.width; height: 34; radius: 8
                            color: grpHeadArea.containsMouse ? panel.kit.highlight : panel.kit.face
                            border.width: 2; border.color: panel.kit.ink

                            MouseArea {
                                id: grpHeadArea
                                anchors.fill: parent; hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panel.toggleGroup(grp.modelData.key)
                            }

                            Row {
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                spacing: 8

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: grp.collapsed ? "▸" : "▾"
                                    font.family: "Segoe UI"; font.pixelSize: 13; font.weight: Font.Black
                                    color: panel.kit.text
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "\ue8b7"
                                    font.family: panel.kit.iconFont.family; font.pixelSize: 14
                                    color: Model.resolvedColor(Skin.current, grp.modelData.categoryTone, "sky")
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(60, parent.width - 156)
                                    elide: Text.ElideRight
                                    text: grp.modelData.isRoot ? (grp.modelData.categoryName + " (Root)") : grp.modelData.tag
                                    font: panel.kit.strongFont; color: panel.kit.text
                                }
                                Tag {
                                    visible: !grp.modelData.isRoot && panel.activeCategory === "all"
                                    anchors.verticalCenter: parent.verticalCenter
                                    look: panel.kit
                                    fill: Model.resolvedColor(Skin.current, grp.modelData.categoryTone, "sky")
                                    label: grp.modelData.categoryName
                                }
                                Tag {
                                    anchors.verticalCenter: parent.verticalCenter
                                    look: panel.kit; fill: panel.kit.yellow
                                    label: String(grp.modelData.items.length)
                                }
                            }
                        }

                        Column {
                            visible: !grp.collapsed
                            x: 10
                            width: parent.width - 10
                            spacing: 5
                            Repeater {
                                model: grp.collapsed ? [] : grp.modelData.items.slice(0, grp.limit)
                                delegate: FileRow {
                                    required property var modelData
                                    entry: modelData
                                    width: parent.width
                                }
                            }
                            Raised {
                                visible: !grp.collapsed && grp.modelData.items.length > grp.limit
                                look: panel.kit
                                height: 28
                                label: "Show all " + grp.modelData.items.length + " files (+" + (grp.modelData.items.length - grp.limit) + ")"
                                fill: panel.kit.paper
                                onClicked: panel.expandAllInGroup(grp.modelData.key)
                            }
                        }
                    }
                }
            }
        }
    }
}
