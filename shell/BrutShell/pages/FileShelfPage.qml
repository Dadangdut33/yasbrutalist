pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

Column {
    id: page
    objectName: "fileshelf-page"
    required property var win
    required property Look kit

    readonly property var config: Model.fileShelfSettings(win.draft)
    readonly property var service: Shell.fileShelf
    property int browsingIndex: -1
    property bool cachePathCopied: false
    spacing: 16

    TextEdit { id: copyHelper; visible: false }
    Timer { id: copiedReset; interval: 1800; onTriggered: page.cachePathCopied = false }
    function copyCachePath() {
        copyHelper.text = service.displayCachePath
        copyHelper.selectAll()
        copyHelper.copy()
        page.cachePathCopied = true
        copiedReset.restart()
    }

    Component.onCompleted: {
        if ((service.items?.length ?? 0) === 0 && !service.scanning)
            service.refresh(false)
    }

    function updateConfig(patch) {
        const next = Object.assign({}, config, patch)
        win.setValue(win.draft, "fileShelf", next)
    }

    function addCategory(preset) {
        const list = Model.copy(config.categories)
        if (list.length >= 12) return
        let id = preset ? preset.id : ("folder-" + (list.length + 1))
        let n = 1
        while (list.some(c => c.id === id)) { id = (preset ? preset.id : "folder") + "-" + (++n) }
        list.push({
            id: id,
            name: preset ? preset.name : "Custom folder",
            path: preset ? preset.path : "",
            icon: preset ? preset.icon : "\ue8b7",
            tone: preset ? preset.tone : "teal"
        })
        updateConfig({ categories: list })
    }

    function editCategory(index, patch) {
        const list = Model.copy(config.categories)
        if (!list[index]) return
        list[index] = Object.assign({}, list[index], patch)
        updateConfig({ categories: list })
    }

    function moveCategory(index, delta) {
        const list = Model.copy(config.categories)
        const target = index + delta
        if (target < 0 || target >= list.length) return
        const item = list.splice(index, 1)[0]
        list.splice(target, 0, item)
        updateConfig({ categories: list })
    }

    function removeCategory(index) {
        const list = Model.copy(config.categories)
        if (list.length <= 1) return
        list.splice(index, 1)
        updateConfig({ categories: list })
    }

    FolderDialog {
        id: folderPicker
        title: "Choose folder for File shelf"
        onAccepted: {
            const picked = Model.photoPath(selectedFolder.toString()).replace(/\//g, "\\")
            if (page.browsingIndex >= 0 && picked) {
                const cur = page.config.categories[page.browsingIndex]
                const patch = { path: picked }
                if (cur && cur.name === "Custom folder") {
                    const leaf = picked.replace(/[\\\/]+$/, "").split(/[\\\/]/).pop()
                    if (leaf) patch.name = leaf.slice(0, 28)
                }
                page.editCategory(page.browsingIndex, patch)
            }
            page.browsingIndex = -1
        }
        onRejected: page.browsingIndex = -1
    }

    component Box: Rectangle {
        default property alias items: body.data
        width: page.width; height: body.implicitHeight + 32
        radius: 14; color: page.kit.face; border.width: 2; border.color: page.kit.ink
        Column { id: body; x: 18; y: 16; width: parent.width - 36; spacing: 12 }
    }
    component Title: Text { font: page.kit.strongFont; color: page.kit.text }
    component Hint: Text { font: page.kit.smallFont; color: page.kit.secondary; wrapMode: Text.WordWrap }

    // 1. Quick-add presets
    Box {
        Item {
            width: parent.width; height: 28
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Text { text: "Quick-add folder categories"; font: page.kit.titleFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
                Tag {
                    visible: (page.service.items?.length ?? 0) > 0
                    anchors.verticalCenter: parent.verticalCenter
                    look: page.kit
                    fill: page.service.fromCache ? page.kit.green : page.kit.yellow
                    label: (page.service.fromCache ? "Cached · " : "") + page.service.items.length + " files"
                        + (page.service.scanMs > 0 ? (" (" + page.service.scanMs + "ms)") : "")
                }
            }
            Raised {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                objectName: "fileshelf-rescan"
                look: page.kit; height: 30; glyph: "\ue72c"
                label: page.service.scanning ? "Scanning…" : "Rescan now"
                fill: page.kit.sky; enabled: !page.service.scanning
                onClicked: page.service.refresh(true)
            }
        }
        Hint {
            width: parent.width
            text: "Subfolders inside each watched folder are tagged automatically, so you can browse both Recent and Grouped views from the bar or Dashboard."
        }
        Flow {
            width: parent.width; spacing: 8
            Repeater {
                model: Model.fileShelfPresets
                delegate: Raised {
                    required property var modelData
                    readonly property bool exists: page.config.categories.some(c => c.id === modelData.id)
                    objectName: "fileshelf-preset-" + modelData.id
                    look: page.kit; height: 32
                    glyph: modelData.icon; glyphSize: 13
                    label: (exists ? "✓ " : "+ ") + modelData.name
                    fill: exists ? page.kit.inset : Model.resolvedColor(Skin.current, modelData.tone, "sky")
                    enabled: !exists && page.config.categories.length < 12
                    onClicked: page.addCategory(modelData)
                }
            }
            Raised {
                objectName: "fileshelf-add-custom"
                look: page.kit; height: 32; glyph: "\ue710"
                label: "Custom folder"
                fill: page.kit.green
                enabled: page.config.categories.length < 12
                onClicked: page.addCategory(null)
            }
        }
    }

    // 2. Configured folder categories
    Box {
        Text { text: "Watched folders (" + page.config.categories.length + ")"; font: page.kit.titleFont; color: page.kit.text }

        Repeater {
            model: page.config.categories.length
            delegate: Rectangle {
                id: catCard
                required property int index
                readonly property var modelData: page.config.categories[index] ?? {}
                readonly property var liveSummary: page.service.categories.find(c => c.id === modelData.id)
                width: parent.width
                height: catCol.implicitHeight + 24
                radius: 11
                color: page.kit.inset
                border.width: 2; border.color: page.kit.ink

                Column {
                    id: catCol
                    x: 14; y: 12; width: parent.width - 28; spacing: 10

                    Row {
                        width: parent.width; spacing: 8

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 32; height: 32; radius: 8
                            color: Model.resolvedColor(Skin.current, catCard.modelData.tone, "sky")
                            border.width: 2; border.color: page.kit.ink
                            Text {
                                anchors.centerIn: parent
                                text: catCard.modelData.icon || "\ue8b7"
                                font.family: page.kit.iconFont.family; font.pixelSize: 15
                                color: Skin.readable(parent.color, page.kit.onFill)
                            }
                        }

                        BrutField {
                            objectName: "fileshelf-name-" + catCard.index
                            look: page.kit
                            width: Math.max(120, parent.width - 310)
                            text: catCard.modelData.name
                            placeholderText: "Category name"
                            onTextEdited: page.editCategory(catCard.index, { name: text })
                        }

                        Tag {
                            visible: !!catCard.liveSummary
                            anchors.verticalCenter: parent.verticalCenter
                            look: page.kit
                            fill: catCard.liveSummary?.exists ? page.kit.green : page.kit.coral
                            label: catCard.liveSummary?.exists
                                ? (catCard.liveSummary.count + " files · " + (catCard.liveSummary.tags?.length ?? 0) + " tags")
                                : "Missing"
                        }

                        Raised {
                            look: page.kit; width: 30; height: 30; label: "↑"
                            enabled: catCard.index > 0
                            onClicked: page.moveCategory(catCard.index, -1)
                        }
                        Raised {
                            look: page.kit; width: 30; height: 30; label: "↓"
                            enabled: catCard.index < page.config.categories.length - 1
                            onClicked: page.moveCategory(catCard.index, 1)
                        }
                        Raised {
                            objectName: "fileshelf-remove-" + catCard.index
                            look: page.kit; width: 30; height: 30; label: "×"
                            fill: page.kit.coral
                            enabled: page.config.categories.length > 1
                            onClicked: page.removeCategory(catCard.index)
                        }
                    }

                    Row {
                        width: parent.width; spacing: 8
                        BrutField {
                            objectName: "fileshelf-path-" + catCard.index
                            look: page.kit
                            width: parent.width - 96
                            text: catCard.modelData.path
                            placeholderText: catCard.modelData.id === "downloads"
                                ? "Default: %USERPROFILE%\\Downloads"
                                : "Paste folder path or click Browse…"
                            onTextEdited: page.editCategory(catCard.index, { path: text })
                        }
                        Raised {
                            look: page.kit; width: 88; height: 34
                            label: "Browse"; fill: page.kit.sky
                            onClicked: {
                                page.browsingIndex = catCard.index
                                folderPicker.open()
                            }
                        }
                    }

                    Row {
                        spacing: 6
                        Text { text: "Tag color"; font: page.kit.smallFont; color: page.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                        Repeater {
                            model: ["sky", "pink", "teal", "yellow", "green", "purple", "coral", "orange"]
                            delegate: Rectangle {
                                required property string modelData
                                width: 22; height: 22; radius: 6
                                color: Model.resolvedColor(Skin.current, modelData, "sky")
                                border.width: catCard.modelData.tone === modelData ? 3 : 1.5
                                border.color: page.kit.ink
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: page.editCategory(catCard.index, { tone: modelData })
                                }
                            }
                        }
                    }
                    Row {
                        spacing: 10
                        BrutSwitch {
                            objectName: "custom-scan-" + catCard.modelData.id
                            look: page.kit; checked: !!catCard.modelData.options
                            Accessible.name: "Custom settings for " + catCard.modelData.name
                            activeFocusOnTab: true; Keys.onSpacePressed: clicked()
                            onClicked: page.editCategory(catCard.index, {options: checked ? undefined : Model.shelfOptions(page.config)})
                        }
                        Title {
                            anchors.verticalCenter: parent.verticalCenter
                            text: catCard.modelData.options ? "Custom scanning and display" : "Use custom settings for this folder"
                        }
                    }
                    ShelfOptions {
                        visible: !!catCard.modelData.options
                        width: parent.width
                        prefix: catCard.modelData.id + "-"
                        config: catCard.modelData.options ?? page.config
                        onChange: patch => page.editCategory(catCard.index, {options:Object.assign({},config,patch)})
                    }
                }
            }
        }
    }

    // 3. Scanning & default view preferences
    Box {
        Text { text: "Defaults for folders without custom settings"; font: page.kit.titleFont; color: page.kit.text }

        ShelfOptions {
            width: parent.width; config: page.config
            onChange: patch => page.updateConfig(patch)
        }
    }

    // 4. Index cache storage & clear
    Box {
        Text { text: "Index cache"; font: page.kit.titleFont; color: page.kit.text }
        Hint {
            width: parent.width
            text: "File shelf caches scanned folder entries locally so opening Recent files is instant. Folder modification times automatically refresh stale entries."
        }
        Rectangle {
            width: parent.width; height: 48; radius: 10
            color: page.kit.inset; border.width: 2; border.color: page.kit.ink
            Row {
                x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Tag {
                    look: page.kit; fill: page.kit.sky
                    label: page.service.items.length + " cached"
                }
                Tag {
                    objectName: "fileshelf-cache-size"
                    look: page.kit; fill: page.kit.face
                    label: page.service.cacheSizeLabel
                }
            }
            Raised {
                objectName: "fileshelf-clear-cache"
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                look: page.kit; height: 30
                glyph: "\ue74d"; label: "Clear cache"
                fill: page.kit.coral
                enabled: page.service.cacheSizeBytes > 0 || page.service.items.length > 0
                Accessible.name: "Clear File shelf cache"
                onClicked: page.win.askConfirm(
                    "Clear File shelf cache?",
                    "Remove the cached file index from disk and memory? Your actual files are never touched.",
                    "Clear cache",
                    () => page.service.clearCache()
                )
            }
        }
        Row {
            width: parent.width; spacing: 8
            BrutField {
                objectName: "fileshelf-cache-path"
                width: parent.width - copyCacheBtn.width - 8
                look: page.kit
                readOnly: true
                selectByMouse: true
                text: page.service.displayCachePath
                Accessible.name: "File shelf cache file location"
            }
            Raised {
                id: copyCacheBtn
                objectName: "fileshelf-cache-copy"
                look: page.kit
                label: page.cachePathCopied ? "Copied!" : "Copy path"
                onClicked: page.copyCachePath()
            }
        }
        Raised {
            label: "Open cache folder"; look: page.kit
            onClicked: Shell.openLocalPath(page.service.displayCachePath.replace(/[\\/][^\\/]+$/, ""))
        }
    }

    component ShelfOptions: Column {
        id: options
        required property var config
        property string prefix: ""
        signal change(var patch)
        spacing: 12
        Row {
            width: parent.width; spacing: 10
            Title { width: 150; text: "Default view"; anchors.verticalCenter: parent.verticalCenter }
            Raised {
                objectName: options.prefix + "fileshelf-default-recent"
                look: page.kit; height: 32; label: "Recent"
                fill: options.config.defaultView === "recent" ? page.kit.yellow : page.kit.face
                onClicked: options.change({ defaultView: "recent" })
            }
            Raised {
                objectName: options.prefix + "fileshelf-default-gallery"
                look: page.kit; height: 32; label: "Gallery"
                fill: options.config.defaultView === "gallery" ? page.kit.yellow : page.kit.face
                onClicked: options.change({ defaultView: "gallery" })
            }
            Raised {
                objectName: options.prefix + "fileshelf-default-grouped"
                look: page.kit; height: 32; label: "Grouped by subfolder"
                fill: options.config.defaultView === "grouped" ? page.kit.yellow : page.kit.face
                onClicked: options.change({ defaultView: "grouped" })
            }
        }

        Repeater {
            model: [
                {key:"maxPerCategory", title:"Files per folder", step:10, max:1000, initial:60},
                {key:"maxPerSubfolder", title:"Files per subfolder", step:1, max:1000, initial:20},
                {key:"maxDepth", title:"Subfolder depth", step:1, max:15, initial:3}
            ]
            Row {
                id: limit
                required property var modelData
                readonly property int amount: options.config[modelData.key]
                property int previous: modelData.initial
                function change(n) { options.change({[modelData.key]: n}) }
                width: options.width; spacing: 10
                Title { width: 150; text: limit.modelData.title; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    width: parent.width - 370; look: page.kit
                    from: limit.modelData.step; to: limit.modelData.max; stepSize: from
                    value: limit.amount || limit.previous
                    enabled: !!limit.amount; opacity: enabled ? 1 : 0.4
                    Accessible.name: limit.modelData.title
                    anchors.verticalCenter: parent.verticalCenter
                    onMoved: limit.change(Math.round(value))
                }
                BrutField {
                    width: 74; look: page.kit; enabled: !!limit.amount
                    Accessible.name: limit.modelData.title
                    text: limit.amount ? String(limit.amount) : "∞"
                    validator: IntValidator { bottom: limit.modelData.step; top: limit.modelData.max }
                    onEditingFinished: {
                        if (acceptableInput && limit.amount) limit.change(Number(text))
                        text = Qt.binding(() => limit.amount ? String(limit.amount) : "∞")
                    }
                }
                Raised {
                    objectName: options.prefix + "unlimited-" + limit.modelData.key
                    width: 110; height: 32; look: page.kit
                    label: limit.amount ? "No limit" : "✓ No limit"
                    Accessible.name: limit.modelData.title + ", no limit"
                    Accessible.checkable: true; Accessible.checked: !limit.amount
                    fill: limit.amount ? page.kit.inset : page.kit.green
                    onClicked: {
                        if (limit.amount) limit.previous = limit.amount
                        limit.change(limit.amount ? 0 : limit.previous)
                    }
                }
            }
        }
        Text {
            width: parent.width; wrapMode: Text.Wrap; font: page.kit.smallFont; color: page.kit.secondary
            text: "Each subfolder contributes its newest files to the folder total. Unlimited scans of large folders can use more memory and take longer."
        }

        Row {
            width: parent.width; spacing: 10
            BrutSwitch {
                look: page.kit; checked: options.config.showHidden
                anchors.verticalCenter: parent.verticalCenter
                onClicked: options.change({ showHidden: !checked })
            }
            Title { text: "Include hidden files & folders"; anchors.verticalCenter: parent.verticalCenter }
        }
    }
}
