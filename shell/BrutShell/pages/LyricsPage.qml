pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."
import QtQuick.Dialogs
import Yasb
import "../../BrutKit"
import "../../BrutSkin"
import "../../../widgets/Media"
import "../Model.js" as Model

Column {
    id: page
    required property var win
    required property Look kit
    readonly property var config: Model.lyricsSettings(win.draft)
    property bool pathCopied: false
    spacing: 16
    PlaybackApps { id: apps }
    readonly property var detectedApps: apps.detectedApps
    readonly property var appOptions: Model.playbackOptions(detectedApps)
    function updateSources(patch) {
        const next = Model.playbackSources(Object.assign({}, page.config, patch))
        win.setValue(win.draft, "lyrics", Object.assign({}, win.draft.lyrics, next))
    }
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
        objectName: "lyrics-source-section"
        Item {
            width: parent.width; height: 32
            Heading { anchors.verticalCenter: parent.verticalCenter; text: "Playback source" }
            Raised {
                objectName: "lyrics-scan-apps"
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                look: page.kit; height: 30
                glyph: "\ue72c"
                label: apps.scanningApps ? "Scanning…" : "Detect active apps"
                enabled: !apps.scanningApps
                onClicked: apps.scanActiveApps()
            }
        }
        Hint { text: "Pick a Windows media app from active sessions or common players, or choose Custom app… to enter a process name or AppUserModelId." }

        Row {
            visible: !!Shell.sessionSources
            width: parent.width; spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter; width: parent.width - restore.width - 8
                font: page.kit.smallFont; color: page.kit.text; wrapMode: Text.Wrap
                text: "A session override is active. Applying new playback settings clears it."
            }
            Raised {
                id: restore
                look: page.kit; label: "Use saved"
                onClicked: Shell.sessionSources = null
            }
        }

        // Quick-pick active sessions strip when live Windows media/audio apps are detected
        Rectangle {
            visible: page.detectedApps.length > 0
            width: parent.width
            height: activeAppsCol.implicitHeight + 16
            radius: 10; color: page.kit.inset
            border.width: 2; border.color: page.kit.ink
            Column {
                id: activeAppsCol
                x: 12; y: 8; width: parent.width - 24; spacing: 6
                Text {
                    text: "Detected on Windows (" + page.detectedApps.length + ")"
                    font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                    color: page.kit.secondary
                }
                Flow {
                    width: parent.width; spacing: 6
                    Repeater {
                        model: page.detectedApps
                        delegate: Raised {
                            required property var modelData
                            objectName: "lyrics-detected-app-" + modelData.key
                            look: page.kit; height: 26
                            label: (modelData.playing ? "▶ " : "") + modelData.label
                            fill: page.config.mediaApp.toLowerCase() === modelData.value.toLowerCase()
                                ? page.kit.yellow
                                : modelData.playing ? page.kit.green : page.kit.paper
                            Accessible.name: "Use " + modelData.label + " as Media player source"
                            onClicked: {
                                page.updateSources({mediaApp: modelData.value})
                                sourceCards.itemAt(0).resetInput()
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            width: parent.width; spacing: 12
            Repeater {
                id: sourceCards
                model: ["media", "lyrics"]
                delegate: Rectangle {
                    id: card
                    function resetInput() { selector.resetInput() }
                    required property string modelData
                    Layout.fillWidth: true; Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    implicitHeight: selector.implicitHeight + 28
                    radius: 10; color: page.kit.paper
                    border.width: 2; border.color: page.kit.ink
                    PlaybackSourcePicker {
                        id: selector
                        x: 14; y: 14; width: parent.width - 28
                        kit: page.kit; kind: card.modelData
                        config: page.config; options: page.appOptions
                        onEdited: patch => page.updateSources(patch)
                    }
                }
            }
        }
    }
    Section {
        Heading { text: "Provider priority & fallback" }
        Option { field: "romanization"; title: "NetEase · Show romanization below the current line" }
        Hint { text: "Enabled by default when NetEase supplies timed readings. Refresh older matches from the provider menu." }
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
                ? "Tries enabled providers top-to-bottom (including Local LRC files). Turn off fallback to query only the #1 enabled provider."
                : "Fallback is off: only the highest-ranked enabled provider is queried automatically."
        }
    }
    Section {
        objectName: "lyrics-local-section"
        Heading { text: "Local LRC files" }
        Hint { text: "Offline folder checked whenever Local LRC files is enabled in Provider priority above. Save UTF-8 files as Artist - Title.lrc or Title.lrc (replace invalid Windows filename characters with underscores)." }
        Row {
            width: parent.width; spacing: 8
            BrutField {
                objectName: "lyrics-local-folder"
                width: parent.width - browse.width - 8; look: page.kit
                text: page.config.folder; placeholderText: "Lyrics folder"
                Accessible.name: "Lyrics folder"
                onEditingFinished: page.change("folder", text)
            }
            Raised { id: browse; look: page.kit; label: "Browse"; onClicked: directory.open() }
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
        Row {
            id: cacheLimitRow
            width: parent.width; spacing: 10
            readonly property bool unlimited: page.config.searchCacheLimit === 0
            Text {
                width: 132; text: "Cache limit"
                font: page.kit.strongFont; color: page.kit.text
                anchors.verticalCenter: parent.verticalCenter
            }
            BrutSlider {
                objectName: "lyrics-cache-limit"
                width: Math.max(80, parent.width - 376)
                anchors.verticalCenter: parent.verticalCenter
                look: page.kit; from: 10; to: 1000; stepSize: 5
                enabled: !cacheLimitRow.unlimited
                value: cacheLimitRow.unlimited ? 30 : page.config.searchCacheLimit
                Accessible.name: "Maximum cached lyrics and searches"
                onMoved: page.change("searchCacheLimit", Math.round(value))
            }
            BrutField {
                width: 68; look: page.kit; enabled: !cacheLimitRow.unlimited
                text: cacheLimitRow.unlimited ? "∞" : String(page.config.searchCacheLimit)
                Accessible.name: "Cache limit count"
                validator: IntValidator { bottom: 10; top: 1000 }
                onEditingFinished: {
                    if (!cacheLimitRow.unlimited && acceptableInput) page.change("searchCacheLimit", Number(text))
                    else text = Qt.binding(() => cacheLimitRow.unlimited ? "∞" : String(page.config.searchCacheLimit))
                }
            }
            Text { width: 42; text: "items"; font: page.kit.smallFont; color: page.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
            Raised {
                objectName: "lyrics-cache-unlimited"
                look: page.kit; height: 30; width: 88
                label: cacheLimitRow.unlimited ? "Unlimited" : "No limit"
                fill: cacheLimitRow.unlimited ? page.kit.yellow : page.kit.face
                onClicked: page.change("searchCacheLimit", cacheLimitRow.unlimited ? 30 : 0)
            }
        }
        Hint {
            text: page.config.searchCacheLimit === 0
                ? "Unlimited: all fetched lyrics and recent searches stay cached until you clear them."
                : ("Keeps up to " + page.config.searchCacheLimit + " entries. When full, the oldest entry is automatically replaced.")
        }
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
            onClicked: Shell.openLocalPath(LyricsStore.displayCachePath.replace(/[\\/][^\\/]+$/, ""))
        }
        Hint { text: "Lyrics, song offsets and manual selections persist here. Clearing the cache removes all three." }
    }
}
