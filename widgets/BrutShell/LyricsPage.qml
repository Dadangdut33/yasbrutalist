pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Dialogs
import "../BrutKit"
import "Model.js" as Model

Column {
    id: page
    required property var win
    required property Look kit
    readonly property var config: Model.lyricsSettings(win.draft)
    spacing: 16
    function change(key, value) {
        win.draft.lyrics = Object.assign({}, config, {[key]: value})
        win.refresh()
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
        Heading { text: "Lyrics source" }
        Flow {
            width: parent.width; spacing: 8
            Repeater {
                model: Model.lyricsSources
                delegate: Raised {
                    required property string modelData
                    objectName: "lyrics-source-" + modelData
                    look: page.kit
                    label: ({lrclib:"LRCLIB", cached:"LRCLIB database only", local:"Local LRC files"})[modelData]
                    fill: page.config.source === modelData ? page.kit.yellow : page.kit.paper
                    onClicked: page.change("source", modelData)
                }
            }
        }
        Hint {
            text: page.config.source === "local"
                ? "Offline. Save UTF-8 files as Artist - Title.lrc or Title.lrc. Replace invalid Windows filename characters with underscores."
                : "Sends title, artist, album and duration to LRCLIB when lyrics are open. No API key required. "
                    + (page.config.source === "cached" ? "Only checks songs already in the LRCLIB database." : "LRCLIB can also look for missing songs on other services.")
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
        Heading { text: "Where to show lyrics" }
        Option { field: "dashboard"; title: "Dashboard media tab" }
        Hint { text: "Enable lyrics separately on each Media bar widget and Music desktop widget. All three use the source and timing on this page." }
    }
    Section {
        Heading { text: "Playback" }
        Option { field: "underline"; title: "Underline progress through the current line" }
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
}
