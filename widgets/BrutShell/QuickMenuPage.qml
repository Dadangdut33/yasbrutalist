pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import "../BrutKit"
import "Model.js" as Model

Column {
    id: page
    required property var win
    required property Look kit
    required property string panel
    readonly property bool launcher: panel === "launcher"
    readonly property int limit: launcher ? 5 : 3
    readonly property var selected: Model.quickMenu(win.draft, panel)
    readonly property var ids: selected.map(a => a.id)
    readonly property var config: Model.launcherSettings(win.draft)
    property string status: "checking"
    spacing: 18

    function change(key, value) {
        win.draft.launcher = Object.assign({}, config, {[key]:value})
        win.refresh()
    }
    function save(list) {
        win.draft.quickMenus = Object.assign({}, win.draft.quickMenus, {[panel]:list})
        win.refresh()
    }
    function move(index, by) {
        const list = ids.slice()
        list.splice(index + by, 0, list.splice(index, 1)[0])
        save(list)
    }
    function check() {
        if (!launcher || probe.running) return
        status = "checking"
        probe.run()
    }
    Process {
        id: probe
        command: ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", decodeURIComponent(Qt.resolvedUrl("everything_status.ps1").toString().replace("file:///", ""))]
        format: "json"
        timeout: 8000
        onFinished: page.status = data?.state ?? "unknown"
        onFailed: page.status = "unknown"
    }
    Component.onCompleted: check()

    component Heading: Text { color: page.kit.text; font: page.kit.titleFont }
    component Hint: Text {
        width: parent.width; wrapMode: Text.Wrap
        color: page.kit.secondary; font: page.kit.smallFont
    }
    component Card: Rectangle {
        default property alias items: stack.data
        width: page.width; height: stack.implicitHeight + 36
        radius: 12; border.color: page.kit.ink; border.width: 2; color: page.kit.face
        Column { id: stack; x: 18; y: 18; width: parent.width - 36; spacing: 12 }
    }
    component Option: Row {
        id: option
        required property string field
        required property string title
        spacing: 10
        BrutSwitch {
            objectName: "launcher-option-" + option.field
            look: page.kit; checked: !!page.config[option.field]
            Accessible.name: option.title; activeFocusOnTab: true
            onClicked: page.change(option.field, !checked)
        }
        Text { anchors.verticalCenter: parent.verticalCenter; text: option.title; font: page.kit.strongFont; color: page.kit.text }
    }

    Card {
        visible: !page.launcher
        Heading { text: "Dashboard tabs" }
        Hint { text: "Choose which tabs appear at the top. Keep at least one. New tabs go to the end." }
        Flow {
            width: parent.width; spacing: 9
            Repeater {
                model: Model.dashboardChoices
                delegate: Raised {
                    id: tab
                    required property var modelData
                    readonly property var ids: Model.dashboardTabs(page.win.draft).map(t => t.id)
                    readonly property bool chosen: ids.includes(modelData.id)
                    objectName: "show-dash-" + modelData.id
                    look: page.kit; height: 34; label: (chosen ? "✓ " : "+ ") + modelData.label
                    fill: chosen ? page.kit.teal : page.kit.inset
                    enabled: !chosen || ids.length > 1
                    onClicked: page.win.setValue(page.win.draft,"dashboardTabs",chosen ?
                        ids.filter(id => id !== modelData.id) : ids.concat(modelData.id))
                }
            }
        }
        Raised {
            label: "Restore all tabs"; look: page.kit; fill: page.kit.yellow; height: 30
            onClicked: { delete page.win.draft.dashboardTabs; page.win.refresh() }
        }
    }
    Card {
        visible: page.launcher
        Heading { text: "App search" }
        Hint { text: "Start in Apps. Use / for files, w for windows, @ for settings, > for commands or = for calculations." }
        Option { field: "recent"; title: "Show recently launched apps" }
        Option { field: "remember"; title: "Remember the last search tab until YASB restarts" }
    }
    Card {
        visible: page.launcher
        Row {
            spacing: 12
            Heading { text: "File search"; anchors.verticalCenter: parent.verticalCenter }
            Tag {
                anchors.verticalCenter: parent.verticalCenter
                look: page.kit
                fill: page.status === "connected" ? page.kit.green : page.kit.yellow
                label: "Everything · " + ({connected:"Connected", checking:"Checking…", offline:"Offline",
                    unknown:"Check failed", unresponsive:"Not responding"})[page.status]
            }
            Raised {
                look: page.kit; label: "Check again"; height: 32
                enabled: !probe.running; onClicked: page.check()
            }
        }
        Option { field: "files"; title: "Show the Files tab and enable / searches" }
        Flow {
            width: parent.width; spacing: 9
            visible: page.config.files
            Repeater {
                model: ["auto", "everything", "disk"]
                delegate: Raised {
                    required property string modelData
                    objectName: "launcher-backend-" + modelData
                    label: ({auto:"Automatic", everything:"Everything only", disk:"Disk only"})[modelData]
                    look: page.kit; height: 32
                    fill: page.config.backend === modelData ? page.kit.yellow : page.kit.paper
                    onClicked: page.change("backend", modelData)
                }
            }
        }
        Hint {
            visible: page.config.files
            text: page.config.backend === "auto" ? "Use Everything when available and fall back to disk search."
                : page.config.backend === "disk" ? "Search the disk directly, even when Everything is connected."
                : "Start Everything before searching files. This mode has no disk fallback."
        }
    }
    Card {
        visible: !page.launcher
        Heading { text: "Media" }
        Row {
            spacing: 12
            BrutSwitch {
                objectName: "dashboard-lyrics"
                look: page.kit
                checked: Model.lyricsSettings(page.win.draft).dashboard
                Accessible.name: "Show dashboard lyrics"
                activeFocusOnTab: true
                Keys.onSpacePressed: clicked()
                onClicked: {
                    page.win.draft.lyrics = Object.assign({}, page.win.draft.lyrics, {dashboard: !checked})
                    page.win.refresh()
                }
            }
            Text { text: "Show lyrics in the Media tab"; font: page.kit.strongFont; color: page.kit.text; anchors.verticalCenter: parent.verticalCenter }
            Raised { look: page.kit; label: "Lyrics settings"; onClicked: page.win.page = 17 }
        }
        Hint { text: "Online sources send track details to LRCLIB while the Media tab is open." }
    }
    Card {
        Heading { text: page.launcher ? "Launcher quick menu" : "Dashboard shortcuts" }
        Hint { text: "Choose up to " + page.limit + " buttons " + (page.launcher ? "below the results." : "under the calendar.") + " Remove all to hide the row." }
        Repeater {
            model: page.selected
            delegate: Row {
                id: row
                required property var modelData
                required property int index
                spacing: 8; width: parent.width
                Tag { look: page.kit; label: String(row.index + 1); fill: page.kit[row.modelData.tone]; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: row.modelData.name; elide: Text.ElideRight; width: row.width - 280
                    anchors.verticalCenter: parent.verticalCenter; color: page.kit.text; font: page.kit.strongFont
                }
                Raised { look: page.kit; label: "Up"; height: 30; enabled: row.index > 0; onClicked: page.move(row.index,-1) }
                Raised { look: page.kit; label: "Down"; height: 30; enabled: row.index + 1 < page.ids.length; onClicked: page.move(row.index,1) }
                Raised {
                    objectName: "remove-" + page.panel + "-" + row.modelData.id
                    look: page.kit; label: "Remove"; height: 30; fill: page.kit.coral
                    onClicked: page.save(page.ids.filter(id => id !== row.modelData.id))
                }
            }
        }
        Hint { text: page.ids.length >= page.limit ? "All positions filled. Remove a button to add another." : "Available actions and custom apps from Hotkeys" }
        Flow {
            visible: page.ids.length < page.limit
            width: parent.width; spacing: 9
            Repeater {
                model: Model.quickCatalog(page.win.draft, page.panel).filter(a => !page.ids.includes(a.id))
                delegate: Raised {
                    required property var modelData
                    objectName: "add-" + page.panel + "-" + modelData.id
                    label: "+ " + modelData.name; look: page.kit; height: 32; fill: page.kit.paper
                    onClicked: page.save(page.ids.concat(modelData.id))
                }
            }
        }
        Raised {
            look: page.kit; height: 32; label: "Restore default buttons"; fill: page.kit.accent
            onClicked: page.save(Model.quickMenuDefaults[page.panel].slice())
        }
    }
}
