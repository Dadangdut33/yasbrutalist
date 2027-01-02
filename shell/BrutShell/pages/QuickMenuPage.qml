pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import "../components"
import "../../BrutKit"
import "../Model.js" as Model

Column {
    id: page
    required property var win
    required property Look kit
    required property string panel
    readonly property bool launcher: panel === "launcher"
    readonly property int limit: launcher ? 5 : 8
    readonly property var selected: Model.quickMenu(win.draft, panel)
    readonly property var ids: selected.map(a => a.id)
    readonly property var config: Model.launcherSettings(win.draft)
    property string status: "checking"
    readonly property bool evOk: status === "connected" || status === "connected_15a"
    property var evDiag: ({})
    property string testQuery: "readme"
    property string testResultText: ""
    property var testSamples: []
    spacing: 18

    function change(key, value) {
        win.draft.launcher = Object.assign({}, config, {[key]:value})
        win.refresh()
    }
    function save(list, shortcuts) {
        if (!launcher && (shortcuts || win.draft.dashboardShortcuts)) {
            const edits = shortcuts ?? win.draft.dashboardShortcuts
            win.draft.dashboardShortcuts = edits.filter(e => list.includes(e.id))
        }
        win.draft.quickMenus = Object.assign({}, win.draft.quickMenus, {[panel]:list})
        win.refresh()
    }
    DashboardShortcutEditor {
        id: shortcutEditor
        kit: page.kit
        onSaved: entry => {
            const edits = (page.win.draft.dashboardShortcuts ?? []).filter(e => e.id !== entry.id)
            const creating = !page.ids.includes(entry.id)
            if (creating && page.ids.length >= page.limit) return
            if (entry.command || entry.image || entry.icon) edits.push(entry)
            page.save(creating ? page.ids.concat(entry.id) : page.ids, edits)
        }
    }
    function move(index, by) {
        const list = ids.slice()
        list.splice(index + by, 0, list.splice(index, 1)[0])
        save(list)
    }
    function moveDashTab(index, by) {
        const cur = Model.dashboardTabs(win.draft).map(t => t.id)
        if (index + by < 0 || index + by >= cur.length) return
        cur.splice(index + by, 0, cur.splice(index, 1)[0])
        win.setValue(win.draft, "dashboardTabs", cur)
    }
    readonly property string evScript: decodeURIComponent(Qt.resolvedUrl("../scripts/everything_status.ps1").toString().replace("file:///", ""))
    function check(withQuery) {
        if (!launcher || probe.running) return
        status = "checking"
        const args = ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", evScript]
        if (withQuery) args.push("-Query", String(withQuery))
        probe.command = args
        probe.run()
    }
    Process {
        id: probe
        format: "json"
        timeout: 8000
        onFinished: {
            const d = data ?? ({})
            page.evDiag = d
            page.status = d.state ?? "unknown"
            if (d.testQuery) {
                page.testResultText = d.testOk
                    ? ("Found " + (d.testHits ?? 0) + " matches in " + (d.testMs ?? 0) + " ms")
                    : "Query did not receive a reply from Everything."
                page.testSamples = Array.isArray(d.testSample) ? d.testSample.slice(0, 3) : []
            }
        }
        onFailed: page.status = "unknown"
    }
    Component.onCompleted: check("")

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
        Row {
            width: parent.width; spacing: 12
            BrutSwitch {
                objectName: "dashboard-compact-tabs"; look: page.kit
                checked: page.win.draft.dashboardCompactTabs !== false
                activeFocusOnTab: true; Keys.onSpacePressed: clicked()
                Accessible.name: "Compact popup tabs"
                onClicked: page.win.setValue(page.win.draft, "dashboardCompactTabs", !checked)
            }
            Heading { text: "Compact popup tabs"; anchors.verticalCenter: parent.verticalCenter }
        }
        Hint { text: "Show icons and expand the selected tab’s label. Narrow popups use this layout automatically." }
        Hint { text: "Choose and reorder the tabs shown at the top of the Dashboard. You can also drag tabs directly inside the Dashboard popup." }
        Column {
            width: parent.width; spacing: 6
            Repeater {
                model: Model.dashboardTabs(page.win.draft)
                delegate: Row {
                    id: tRow
                    required property var modelData
                    required property int index
                    readonly property var activeIds: Model.dashboardTabs(page.win.draft).map(t => t.id)
                    width: parent.width; spacing: 8
                    Tag { look: page.kit; label: String(tRow.index + 1); fill: page.kit.teal; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: tRow.modelData.label; elide: Text.ElideRight; width: Math.max(80, tRow.width - 280)
                        anchors.verticalCenter: parent.verticalCenter; color: page.kit.text; font: page.kit.strongFont
                    }
                    Raised {
                        objectName: "move-dash-tab-up-" + tRow.modelData.id
                        look: page.kit; label: "Up"; height: 28; enabled: tRow.index > 0
                        onClicked: page.moveDashTab(tRow.index, -1)
                    }
                    Raised {
                        objectName: "move-dash-tab-down-" + tRow.modelData.id
                        look: page.kit; label: "Down"; height: 28; enabled: tRow.index + 1 < tRow.activeIds.length
                        onClicked: page.moveDashTab(tRow.index, 1)
                    }
                    Raised {
                        objectName: "show-dash-" + tRow.modelData.id
                        look: page.kit; label: "Hide"; height: 28; fill: page.kit.coral
                        enabled: tRow.activeIds.length > 1
                        onClicked: page.win.setValue(page.win.draft, "dashboardTabs", tRow.activeIds.filter(id => id !== tRow.modelData.id))
                    }
                }
            }
        }
        Flow {
            width: parent.width; spacing: 9
            visible: Model.dashboardChoices.some(c => !Model.dashboardTabs(page.win.draft).some(t => t.id === c.id))
            Repeater {
                model: Model.dashboardChoices.filter(c => !Model.dashboardTabs(page.win.draft).some(t => t.id === c.id))
                delegate: Raised {
                    id: addTabBtn
                    required property var modelData
                    readonly property var ids: Model.dashboardTabs(page.win.draft).map(t => t.id)
                    objectName: "show-dash-" + modelData.id
                    look: page.kit; height: 32; label: "+ " + modelData.label
                    fill: page.kit.inset
                    onClicked: page.win.setValue(page.win.draft, "dashboardTabs", ids.concat(modelData.id))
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
        Hint { text: "Bar widgets and hotzones default to Anchored popup (configurable in Bar Widgets and Hotzones). Global keybinds always open as Centered overlay." }
    }
    Card {
        visible: page.launcher

        // Header + live status badge + Recheck
        Item {
            width: parent.width; height: 32
            Row {
                anchors.verticalCenter: parent.verticalCenter; spacing: 10
                Heading { text: "File search & Everything"; anchors.verticalCenter: parent.verticalCenter }
                Tag {
                    objectName: "launcher-ev-status-tag"
                    anchors.verticalCenter: parent.verticalCenter
                    look: page.kit
                    fill: page.evOk ? page.kit.green
                        : page.status === "checking" ? page.kit.yellow
                        : page.status === "offline" || page.status === "unresponsive" ? page.kit.coral : page.kit.inset
                    label: ({
                        connected: "Everything · Connected",
                        connected_15a: "Everything 1.5a · Connected (IPC Bridge)",
                        checking: "Checking Everything…",
                        offline: "Everything · Offline",
                        unresponsive: "Everything · Unresponsive",
                        unknown: "Check failed"
                    })[page.status] ?? "Unknown"
                }
            }
            Raised {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                look: page.kit; label: probe.running ? "Checking…" : "Recheck"; height: 30
                enabled: !probe.running; onClicked: page.check("")
            }
        }

        Option { field: "files"; title: "Enable Files tab and / file searches in Launcher" }

        // 4-tile Live Everything Diagnostics Grid
        Grid {
            visible: page.config.files
            width: parent.width
            columns: 2; spacing: 8
            Repeater {
                model: [
                    {
                        title: "Instance & version",
                        value: page.evDiag.version ? ("v" + page.evDiag.version + " · " + (page.evDiag.instance || "")) : (page.evDiag.instance || (page.status === "checking" ? "Probing…" : "Not detected")),
                        tone: page.evOk ? page.kit.green : page.kit.inset
                    },
                    {
                        title: "Index database",
                        value: page.status === "checking" ? "Checking…" : !page.evOk ? "Unavailable" : (page.evDiag.dbLoaded ? "Loaded & ready" : "Indexing / loading…"),
                        tone: page.evDiag.dbLoaded ? page.kit.teal : page.kit.yellow
                    },
                    {
                        title: "Launcher bridge",
                        value: page.config.backend === "disk" ? "Disk only (bypassed)"
                            : page.status === "checking" ? "Probing IPC…"
                            : page.status === "connected_15a" ? "Direct 1.5a IPC active"
                            : page.status === "connected" ? "Direct 1.4/1.5 IPC active"
                            : page.config.backend === "auto" ? "Falling back to Disk" : "Waiting for Everything",
                        tone: page.evOk && page.config.backend !== "disk" ? page.kit.sky : page.kit.inset
                    },
                    {
                        title: "Background service",
                        value: page.evDiag.serviceState || (page.status === "checking" ? "Checking…" : "Unknown"),
                        tone: page.evDiag.serviceState === "Running" ? page.kit.green : page.kit.inset
                    }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: (parent.width - 8) / 2
                    height: 54; radius: 9
                    color: page.kit.inset; border.width: 1.5; border.color: page.kit.ink
                    Column {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10; topMargin: 7; bottomMargin: 7 }
                        spacing: 2
                        Row {
                            spacing: 6
                            Rectangle {
                                width: 8; height: 8; radius: 4; anchors.verticalCenter: parent.verticalCenter
                                color: modelData.tone; border.width: 1; border.color: page.kit.ink
                            }
                            Text { text: modelData.title; font: page.kit.smallFont; color: page.kit.secondary }
                        }
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: modelData.value
                            font: page.kit.strongFont; color: page.kit.text
                        }
                    }
                }
            }
        }

        // Plain-English diagnostic summary + exe path
        Rectangle {
            visible: page.config.files && (!!page.evDiag.summary || !!page.evDiag.exePath)
            width: parent.width
            height: diagSummaryCol.implicitHeight + 16
            radius: 9
            color: page.evOk ? Qt.alpha(page.kit.teal, 0.14) : Qt.alpha(page.kit.coral, 0.14)
            border.width: 1.5; border.color: page.kit.ink
            Column {
                id: diagSummaryCol
                x: 10; y: 8; width: parent.width - 20; spacing: 3
                Hint {
                    width: parent.width; color: page.kit.text
                    text: page.evDiag.summary || ""
                }
                Hint {
                    visible: !!page.evDiag.exePath
                    width: parent.width; elide: Text.ElideMiddle
                    text: "Executable: " + (page.evDiag.exePath || "")
                }
            }
        }

        // Live end-to-end Everything query tester
        Column {
            visible: page.config.files
            width: parent.width; spacing: 6
            Text { text: "Live connection test"; font: page.kit.strongFont; color: page.kit.text }
            Row {
                width: parent.width; spacing: 8
                BrutField {
                    objectName: "launcher-ev-test-input"
                    look: page.kit; width: Math.max(120, parent.width - 122); height: 32
                    placeholderText: "Type a test filename (e.g. readme)…"
                    text: page.testQuery
                    onTextEdited: page.testQuery = text
                }
                Raised {
                    objectName: "launcher-ev-test-btn"
                    look: page.kit; width: 114; height: 32
                    label: probe.running ? "Testing…" : "Test search"
                    fill: page.kit.sky
                    enabled: !probe.running && page.testQuery.trim() !== ""
                    onClicked: page.check(page.testQuery.trim())
                }
            }
            Text {
                visible: page.testResultText !== ""
                width: parent.width; wrapMode: Text.Wrap
                font: page.kit.smallFont
                color: page.evDiag.testOk ? page.kit.text : page.kit.coral
                text: (page.evDiag.testOk ? "✓ " : "✕ ") + page.testResultText
            }
            Column {
                visible: page.testSamples.length > 0
                width: parent.width; spacing: 2
                Repeater {
                    model: page.testSamples
                    delegate: Text {
                        required property string modelData
                        width: parent.width; elide: Text.ElideMiddle
                        font.family: "Cascadia Mono"; font.pixelSize: 11
                        color: page.kit.secondary
                        text: "• " + modelData
                    }
                }
            }
        }

        // Backend Mode selector
        Column {
            visible: page.config.files
            width: parent.width; spacing: 6
            Text { text: "Search backend"; font: page.kit.strongFont; color: page.kit.text }
            Flow {
                width: parent.width; spacing: 9
                Repeater {
                    model: ["auto", "everything", "disk"]
                    delegate: Raised {
                        required property string modelData
                        objectName: "launcher-backend-" + modelData
                        label: ({auto:"Automatic (Recommended)", everything:"Everything only", disk:"Disk only"})[modelData]
                        look: page.kit; height: 32
                        fill: page.config.backend === modelData ? page.kit.yellow : page.kit.paper
                        onClicked: page.change("backend", modelData)
                    }
                }
            }
            Hint {
                text: page.config.backend === "auto" ? "Uses Everything (1.4 & 1.5a) when running and falls back to direct disk search if offline."
                    : page.config.backend === "disk" ? "Searches folders directly on disk without connecting to Everything."
                    : "Requires Everything (1.4 or 1.5a) to be running. Shows a diagnostic notice instead of falling back to disk."
            }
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
        Item {
            width: parent.width; height: 34
            Heading {
                anchors.verticalCenter: parent.verticalCenter
                text: page.launcher ? "Launcher quick menu" : "Dashboard shortcuts"
            }
            Raised {
                objectName: "new-dashboard-launch"
                anchors.right: parent.right; visible: !page.launcher
                look: page.kit; height: 32; fill: page.kit.green
                label: "+ Custom launch"; enabled: page.ids.length < page.limit
                onClicked: shortcutEditor.edit(null)
            }
        }
        Hint { text: page.launcher
            ? ("Choose up to " + page.limit + " buttons below the results. Remove all to hide the row.")
            : ("Choose up to " + page.limit + " shortcuts under the calendar. With 4 or more shortcuts, they automatically collapse into compact icon buttons.") }
        Repeater {
            model: page.selected
            delegate: Row {
                id: row
                required property var modelData
                required property int index
                spacing: 8; width: parent.width
                Tag { look: page.kit; label: String(row.index + 1); fill: page.kit[row.modelData.tone]; anchors.verticalCenter: parent.verticalCenter }
                Raised {
                    objectName: "edit-dashboard-" + row.modelData.id
                    visible: !page.launcher
                    look: page.kit; width: 88; height: 30
                    image: row.modelData.image ?? ""
                    glyph: image ? "" : row.modelData.icon
                    label: row.modelData.command ? "Edit" : "Icon"
                    fill: page.kit[row.modelData.tone]
                    Accessible.name: "Edit " + row.modelData.name
                    onClicked: shortcutEditor.edit(row.modelData)
                }
                Text {
                    text: row.modelData.name; textFormat: Text.PlainText
                    elide: Text.ElideRight; width: row.width - (page.launcher ? 280 : 376)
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
            onClicked: {
                const restore = () => page.save(Model.quickMenuDefaults[page.panel].slice(), [])
                if (!page.launcher && page.win.draft.dashboardShortcuts?.length)
                    page.win.askConfirm("Restore dashboard shortcuts?", "Remove your custom launches and icon changes from this dashboard?", "Restore", restore)
                else restore()
            }
        }
    }
}
