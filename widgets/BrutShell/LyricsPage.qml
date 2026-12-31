pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Dialogs
import "../BrutKit"
import "../Media"
import "Model.js" as Model

Column {
    id: page
    required property var win
    required property Look kit
    readonly property var config: Model.lyricsSettings(win.draft)
    property bool pathCopied: false
    spacing: 16
    TextEdit { id: copyHelper; visible: false }
    Timer { id: copiedReset; interval: 1800; onTriggered: page.pathCopied = false }
    function copyCachePath() {
        copyHelper.text = LyricsStore.displayCachePath
        copyHelper.selectAll()
        copyHelper.copy()
        page.pathCopied = true
        copiedReset.restart()
    }
    function change(key, value) {
        win.draft.lyrics = Object.assign({}, config, {[key]: value})
        win.refresh()
    }
    function moveProvider(idx, delta) {
        const next = config.providers.slice()
        const target = idx + delta
        if (target < 0 || target >= next.length) return
        const tmp = next[idx]
        next[idx] = next[target]
        next[target] = tmp
        change("providers", next)
    }
    function toggleProvider(id) {
        const disabled = config.disabledProviders.slice()
        const i = disabled.indexOf(id)
        if (i >= 0) {
            disabled.splice(i, 1)
        } else {
            const enabledCount = config.providers.filter(p => !disabled.includes(p)).length
            if (enabledCount <= 1) return
            disabled.push(id)
        }
        change("disabledProviders", disabled)
    }
    component Section: Rectangle {
        default property alias content: stack.data
        width: page.width
        height: stack.implicitHeight + 36
        radius: 12; border.color: page.kit.ink; border.width: 2; color: page.kit.face
        Column { id: stack; x: 18; y: 18; width: parent.width - 36; spacing: 14 }
    }
    component Heading: Text { font: page.kit.titleFont; color: page.kit.text }
    component Hint: Text {
        width: parent.width; wrapMode: Text.Wrap; font: page.kit.smallFont
        color: page.kit.secondary; textFormat: Text.PlainText
    }
    component Option: Row {
        id: option
        required property string field
        required property string title
        spacing: 12
        BrutSwitch {
            objectName: "lyrics-" + option.field
            look: page.kit; checked: page.config[option.field]
            Accessible.name: option.title
            activeFocusOnTab: true
            Keys.onSpacePressed: clicked()
            onClicked: page.change(option.field, !checked)
        }
        Text { text: option.title; anchors.verticalCenter: parent.verticalCenter; font: page.kit.strongFont; color: page.kit.text }
    }
    FolderDialog {
        id: directory
        title: "Choose lyrics folder"
        onAccepted: page.change("folder", decodeURIComponent(selectedFolder.toString().replace("file:///", "")).replace(/\//g, "\\"))
    }
    Section {
        Heading { text: "Playback source" }
        Hint { text: "Enter a Windows media app name, process or app ID. Leave blank for automatic selection." }
        Row {
            width: parent.width; spacing: 12
            Repeater {
                model: ["mediaApp", "lyricsApp"]
                delegate: Column {
                    required property string modelData
                    width: (parent.width - 12) / 2; spacing: 6
                    Heading { text: modelData === "mediaApp" ? "Media player" : "Lyrics" }
                    BrutField {
                        objectName: "source-" + parent.modelData
                        width: parent.width; look: page.kit
                        placeholderText: parent.modelData === "mediaApp" ? "Auto" : "Follow media player"
                        text: page.config[parent.modelData]
                        onEditingFinished: page.change(parent.modelData, text.trim())
                    }
                }
            }
        }
    }
    Section {
        Heading { text: "Lyrics source" }
        Flow {
            width: parent.width; spacing: 8
            Repeater {
                model: Model.lyricsSources
                delegate: Raised {
                    required property string modelData
                    objectName: "lyrics-source-" + modelData
                    look: page.kit
                    label: ({lrclib:"Online priority list", cached:"LRCLIB database only", local:"Local LRC files"})[modelData]
                    fill: page.config.source === modelData ? page.kit.yellow : page.kit.paper
                    onClicked: page.change("source", modelData)
                }
            }
        }
        Hint {
            text: page.config.source === "local"
                ? "Offline. Save UTF-8 files as Artist - Title.lrc or Title.lrc. Replace invalid Windows filename characters with underscores."
                : page.config.source === "cached"
                    ? "Checks only songs already in the LRCLIB database. No API key required."
                    : "Sends track details to enabled providers in priority order when lyrics are open. No API keys required. Failed lookups are cached until the song changes."
        }
        Row {
            visible: page.config.source === "local"
            width: parent.width; spacing: 8
            BrutField {
                width: parent.width - browse.width - 8; look: page.kit
                text: page.config.folder; placeholderText: "Lyrics folder"
                Accessible.name: "Lyrics folder"
                onEditingFinished: page.change("folder", text)
            }
            Raised { id: browse; look: page.kit; label: "Browse"; onClicked: directory.open() }
        }
    }
    Section {
        visible: page.config.source === "lrclib"
        Heading { text: "Provider priority & fallback" }
        Option { field: "romanization"; title: "NetEase · Show romanization below the current line" }
        Hint { text: "Available when NetEase supplies timed readings. Refresh older matches from the provider menu." }
        Option { field: "fallback"; title: "Enable automatic fallback across providers" }
        Column {
            width: parent.width; spacing: 8
            Repeater {
                model: page.config.providers
                delegate: Rectangle {
                    id: provRow
                    required property string modelData
                    required property int index
                    readonly property var meta: Model.lyricsProviders.find(p => p.id === modelData) ?? { id: modelData, name: modelData, desc: "" }
                    readonly property bool active: !page.config.disabledProviders.includes(modelData)
                    readonly property bool primary: index === 0 || (!page.config.fallback && page.config.providers.findIndex(id => !page.config.disabledProviders.includes(id)) === index)
                    width: parent.width; height: 58; radius: 10
                    color: active ? page.kit.paper : page.kit.inset
                    opacity: active ? 1 : 0.65
                    border.width: 2; border.color: page.kit.ink
                    Row {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                        spacing: 10
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 30; height: 28; radius: 7
                            color: provRow.primary && provRow.active ? page.kit.yellow : page.kit.face
                            border.width: 2; border.color: page.kit.ink
                            Text {
                                anchors.centerIn: parent
                                text: "#" + (provRow.index + 1)
                                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                                color: provRow.primary && provRow.active ? page.kit.onFill : page.kit.text
                            }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 178
                            spacing: 1
                            Text { text: provRow.meta.name; font: page.kit.strongFont; color: page.kit.text; elide: Text.ElideRight; width: parent.width }
                            Text { text: provRow.meta.desc; font: page.kit.smallFont; color: page.kit.secondary; elide: Text.ElideRight; width: parent.width }
                        }
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            Raised {
                                objectName: "lyrics-prov-up-" + provRow.modelData
                                look: page.kit; width: 28; height: 28; label: "↑"
                                enabled: provRow.index > 0
                                Accessible.name: "Move " + provRow.meta.name + " up"
                                onClicked: page.moveProvider(provRow.index, -1)
                            }
                            Raised {
                                objectName: "lyrics-prov-down-" + provRow.modelData
                                look: page.kit; width: 28; height: 28; label: "↓"
                                enabled: provRow.index < page.config.providers.length - 1
                                Accessible.name: "Move " + provRow.meta.name + " down"
                                onClicked: page.moveProvider(provRow.index, 1)
                            }
                            BrutSwitch {
                                objectName: "lyrics-prov-toggle-" + provRow.modelData
                                anchors.verticalCenter: parent.verticalCenter
                                look: page.kit; checked: provRow.active
                                Accessible.name: "Enable " + provRow.meta.name
                                activeFocusOnTab: true
                                Keys.onSpacePressed: clicked()
                                onClicked: page.toggleProvider(provRow.modelData)
                            }
                        }
                    }
                }
            }
        }
        Hint {
            text: page.config.fallback
                ? "Tries enabled providers top-to-bottom. Turn off fallback to query only the #1 enabled provider."
                : "Fallback is off: only the highest-ranked enabled provider is queried automatically."
        }
    }
    Section {
        Heading { text: "Where to show lyrics" }
        Option { field: "dashboard"; title: "Dashboard media tab" }
        Hint { text: "Enable lyrics separately on each Media bar widget and Music desktop widget. All three share the same session cache, manual overrides, and timing." }
    }
    Section {
        Heading { text: "Display & empty state" }
        Option { field: "collapsible"; title: "Allow collapsing lyrics to one line" }
        Option { field: "manualOnly"; title: "Search lyrics only when prompted" }
        Hint {
            text: page.config.manualOnly
                ? "Shows a Fetch lyrics button in popups instead of querying providers automatically when a song changes."
                : "Automatically queries enabled providers when lyrics are open. Turn on to fetch only when you click Fetch lyrics."
        }
        Column {
            width: parent.width; spacing: 8
            Text { text: "When no lyrics are found"; font: page.kit.strongFont; color: page.kit.text }
            Flow {
                width: parent.width; spacing: 8
                Repeater {
                    model: [
                        { id: "compact", label: "Compact bar" },
                        { id: "hide", label: "Hide completely" },
                        { id: "full", label: "Full status box" }
                    ]
                    delegate: Raised {
                        required property var modelData
                        objectName: "lyrics-empty-" + modelData.id
                        look: page.kit
                        label: modelData.label
                        fill: page.config.emptyMode === modelData.id ? page.kit.yellow : page.kit.paper
                        onClicked: page.change("emptyMode", modelData.id)
                    }
                }
            }
            Hint {
                text: page.config.emptyMode === "hide"
                    ? "Hides the lyrics area when nothing matches. Use the search icon next to media controls to search manually."
                    : page.config.emptyMode === "compact"
                        ? "Collapses missing lyrics into a slim single-line row with a manual search button."
                        : "Keeps the full-height status area visible while searching or when no lyrics match."
            }
        }
    }
    Section {
        Heading { text: "Playback" }
        Option { field: "underline"; title: "Underline progress through the current line" }
        Row {
            visible: page.config.underline
            width: parent.width; spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Underline style"
                font: page.kit.strongFont; color: page.kit.text
            }
            Repeater {
                model: [
                    { id: "word", label: "Per word" },
                    { id: "line", label: "Whole line" }
                ]
                delegate: Raised {
                    required property var modelData
                    objectName: "lyrics-underline-" + modelData.id
                    look: page.kit; height: 30
                    label: modelData.label
                    fill: page.config.underlineMode === modelData.id ? page.kit.yellow : page.kit.paper
                    onClicked: page.change("underlineMode", modelData.id)
                }
            }
        }
        Option { field: "allowPlain"; title: "Show plain text when timing is unavailable" }
        Row {
            width: parent.width; spacing: 12
            Text {
                anchors.verticalCenter: parent.verticalCenter; width: 144
                text: "Offset  " + (page.config.offset > 0 ? "+" : "") + page.config.offset + " ms"
                font: page.kit.strongFont; color: page.kit.text
            }
            BrutSlider {
                look: page.kit; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 168 - reset.width
                from: -5000; to: 5000; stepSize: 100; value: page.config.offset
                Accessible.name: "Lyrics timing in milliseconds"
                onMoved: page.change("offset", Math.round(value))
            }
            Raised { id: reset; look: page.kit; label: "Reset"; onClicked: page.change("offset", 0) }
        }
        Hint { text: "Positive values show the next line earlier. Progress uses the time between lines." }
    }
    Section {
        Heading { text: "Cache" }
        Rectangle {
            width: parent.width; height: 48; radius: 10
            color: page.kit.inset; border.width: 2; border.color: page.kit.ink
            Row {
                x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Tag {
                    look: page.kit; fill: page.kit.sky
                    label: LyricsStore.cacheCount + " cached"
                }
                Tag {
                    look: page.kit; fill: page.kit.yellow
                    label: LyricsStore.manualCount + " selected"
                }
                Tag {
                    look: page.kit; fill: page.kit.face
                    label: LyricsStore.cacheSizeLabel
                }
            }
            Raised {
                objectName: "lyrics-clear-cache"
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                look: page.kit; height: 30
                glyph: "\ue74d"; label: "Clear cache"
                fill: page.kit.coral
                enabled: LyricsStore.sessionCount > 0 || LyricsStore.cacheSizeBytes > 0
                Accessible.name: "Clear lyrics cache"
                onClicked: page.win.askConfirm(
                    "Clear lyrics cache?",
                    "Delete cached lyrics, timing adjustments and saved track selections from disk and memory?",
                    "Clear cache",
                    () => LyricsStore.clearCache()
                )
            }
        }
        Row {
            width: parent.width; spacing: 8
            BrutField {
                objectName: "lyrics-cache-path"
                width: parent.width - copyBtn.width - 8
                look: page.kit
                readOnly: true
                selectByMouse: true
                text: LyricsStore.displayCachePath
                Accessible.name: "Lyrics cache file location"
            }
            Raised {
                id: copyBtn
                objectName: "lyrics-cache-copy"
                look: page.kit
                label: page.pathCopied ? "Copied!" : "Copy path"
                onClicked: page.copyCachePath()
            }
        }
        Raised {
            label: "Open cache folder"; look: page.kit
            onClicked: Qt.openUrlExternally("file:///" + LyricsStore.displayCachePath.replace(/\\/g, "/").replace(/[^/]+$/, ""))
        }
        Hint { text: "Lyrics, song offsets and manual selections persist here. Clearing the cache removes all three." }
    }
}
