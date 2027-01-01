pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"

// Neo-brutalist Komorebi layout indicator & control panel.
Item {
    id: control

    component Settings: QtObject {
        required property Theme theme

        property int iconSize: 18
        property bool showLabel: false
        property bool hideIfOffline: false
        property bool withWhkd: true
        property bool withMasir: false
        property bool withBar: false
        property color textColor: theme.colors.text
        property font font
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: control.theme
    }
    readonly property Look look: Look { theme: control.theme }
    readonly property bool vertical: bar.vertical

    readonly property bool running: komorebi.connected
    readonly property string wmReportKey: "komorebi-ctl:" + (bar?.name || "bar")
    onRunningChanged: Shell.reportExternalWm(wmReportKey, running)
    Component.onCompleted: {
        Shell.reportExternalWm(wmReportKey, running)
        versionProc.run()
    }
    Component.onDestruction: {
        popup.hide()
        Shell.reportExternalWm(wmReportKey, false)
    }
    readonly property bool paused: komorebi.paused
    readonly property bool shown: running || !settings.hideIfOffline
    readonly property bool popupOpen: popup.visible

    readonly property var workspacesList: komorebi.workspaces && typeof komorebi.workspaces.length === "number"
        ? Array.from(komorebi.workspaces) : []
    readonly property var activeWorkspace: workspacesList.find(w => !!w.active) ?? null
    readonly property int windowCount: activeWorkspace?.windowCount ?? 0
    readonly property string activeLayout: String(activeWorkspace?.layout || "BSP")
    readonly property bool isMonocle: !!activeWorkspace?.monocle
    readonly property bool isTiling: activeWorkspace ? (activeWorkspace.tile !== false) : true

    readonly property string stateText: !running ? qsTr("Stopped") : paused ? qsTr("Paused") : qsTr("Running")
    readonly property color stateFill: !running ? look.coral : paused ? look.yellow : look.green
    readonly property color iconTint: !running ? look.coral : paused ? look.yellow : settings.textColor

    readonly property var layoutSpecs: [
        { id: "BSP", label: "BSP", cmd: "bsp" },
        { id: "VerticalStack", label: "V-Stack", cmd: "vertical-stack" },
        { id: "RightMainVerticalStack", label: "R-Main", cmd: "right-main-vertical-stack" },
        { id: "HorizontalStack", label: "H-Stack", cmd: "horizontal-stack" },
        { id: "UltrawideVerticalStack", label: "Ultrawide", cmd: "ultrawide-vertical-stack" },
        { id: "Columns", label: "Columns", cmd: "columns" },
        { id: "Rows", label: "Rows", cmd: "rows" },
        { id: "Grid", label: "Grid", cmd: "grid" },
        { id: "Scrolling", label: "Scroll", cmd: "scrolling" }
    ]

    readonly property var layoutTiles: tilesFor(activeLayout, Math.max(3, Math.min(4, windowCount)), isMonocle, isTiling)

    property string version: ""
    property string statusNote: ""
    property bool whkdExpanded: false
    property string whkdFilter: ""
    property var whkdEntries: []

    readonly property string whkdPath: {
        const home = String(Environment.value("WHKD_CONFIG_HOME") || "").trim()
        return FileStore.resolve((home || "~/.config") + "/whkdrc")
    }
    readonly property bool whkdInstalled: FileStore.exists(whkdPath)

    readonly property var companions: {
        const list = []
        if (settings.withWhkd) list.push("--whkd")
        if (settings.withMasir) list.push("--masir")
        if (settings.withBar) list.push("--bar")
        return list
    }

    implicitWidth: shown ? barRow.implicitWidth : 0
    implicitHeight: shown ? Math.max(settings.iconSize + 4, barRow.implicitHeight) : 0
    visible: shown

    function tilesFor(layout: string, count: int, monocle: bool, tiling: bool): var {
        if (monocle) return [[0, 0, 1, 1]]
        if (!tiling) return [[0, 0, 0.62, 0.62], [0.38, 0.38, 0.62, 0.62]]
        const strip = (x, y, w, h, n, across) => Array.from({ length: Math.max(1, n) }, (_, i) =>
            across ? [x + i * w / n, y, w / n, h] : [x, y + i * h / n, w, h / n])
        switch (layout) {
        case "Columns":
        case "Scrolling":
            return strip(0, 0, 1, 1, count, true)
        case "Rows":
            return strip(0, 0, 1, 1, count, false)
        case "VerticalStack":
            return [[0, 0, 0.5, 1]].concat(strip(0.5, 0, 0.5, 1, Math.max(1, count - 1), false))
        case "RightMainVerticalStack":
            return [[0.5, 0, 0.5, 1]].concat(strip(0, 0, 0.5, 1, Math.max(1, count - 1), false))
        case "HorizontalStack":
            return [[0, 0, 1, 0.5]].concat(strip(0, 0.5, 1, 0.5, Math.max(1, count - 1), true))
        case "UltrawideVerticalStack":
            if (count <= 2) return strip(0, 0, 1, 1, 2, true)
            return [[0.25, 0, 0.5, 1], [0, 0, 0.25, 1]].concat(strip(0.75, 0, 0.25, 1, Math.max(1, count - 2), false))
        case "Grid": {
            const cols = Math.ceil(Math.sqrt(count))
            const rows = Math.ceil(count / cols)
            return Array.from({ length: count }, (_, i) =>
                [(i % cols) / cols, Math.floor(i / cols) / rows, 1 / cols, 1 / rows])
        }
        default: {
            const result = []
            let area = [0, 0, 1, 1]
            for (let i = 0; i < count; i++) {
                if (i === count - 1) result.push(area)
                else if (i % 2 === 0) {
                    result.push([area[0], area[1], area[2] / 2, area[3]])
                    area = [area[0] + area[2] / 2, area[1], area[2] / 2, area[3]]
                } else {
                    result.push([area[0], area[1], area[2], area[3] / 2])
                    area = [area[0], area[1] + area[3] / 2, area[2], area[3] / 2]
                }
            }
            return result
        }
        }
    }

    function shortLayoutLabel(): string {
        if (!running) return "Off"
        if (paused) return "Paused"
        if (isMonocle) return "Monocle"
        if (!isTiling) return "Float"
        const found = layoutSpecs.find(s => s.id === activeLayout)
        return found ? found.label : activeLayout
    }

    function runKomorebic(args: var) {
        if (cmdProc.running) return
        statusNote = ""
        cmdProc.command = ["komorebic"].concat(args)
        cmdProc.run()
    }

    function restartKomorebi() {
        if (cmdProc.running) return
        statusNote = "Reloading komorebi…"
        const flags = companions.join(" ")
        const stopCmd = flags ? ("komorebic stop " + flags) : "komorebic stop"
        const startCmd = flags ? ("komorebic start " + flags) : "komorebic start"
        cmdProc.command = ["powershell.exe", "-NoProfile", "-WindowStyle", "Hidden", "-Command",
            stopCmd + "; $i=0; while ((Get-Process komorebi -ErrorAction SilentlyContinue) -and $i++ -lt 50) { Start-Sleep -Milliseconds 200 }; " + startCmd]
        cmdProc.run()
    }

    function loadWhkd() {
        if (!whkdInstalled) { whkdEntries = []; return }
        const raw = String(FileStore.read(whkdPath) || "").replace(/\r\n/g, "\n")
        const lines = raw.split("\n")
        const rows = []
        let section = ""
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim()
            if (!line || line.startsWith(".")) continue
            if (line.startsWith("#")) {
                const heading = line.replace(/^[#\s=\-*~]+|[#\s=\-*~]+$/g, "")
                if (heading && !heading.includes(":")) section = heading
                continue
            }
            const m = line.match(/^([A-Za-z0-9_]+(?:\s*\+\s*[A-Za-z0-9_]+)*)\s*:\s*(.+)$/)
            if (!m) continue
            const keys = m[1].split("+").map(k => k.trim().replace(/^oem_/i, "").toUpperCase())
            const body = m[2]
            const cIdx = body.indexOf("#")
            const comment = cIdx >= 0 ? body.slice(cIdx + 1).trim() : ""
            const cmd = (cIdx >= 0 ? body.slice(0, cIdx) : body).trim()
            rows.push({ section: section, keys: keys, desc: comment || cmd })
        }
        whkdEntries = rows
    }

    function filteredWhkd(): var {
        const q = whkdFilter.trim().toLowerCase()
        if (!q) return whkdEntries.slice(0, 40)
        const words = q.split(/\s+/)
        return whkdEntries.filter(r => {
            const hay = (r.section + " " + r.keys.join(" ") + " " + r.desc).toLowerCase()
            return words.every(w => hay.includes(w))
        }).slice(0, 40)
    }

    function placePopup() {
        Shell.placePopup(popup, control, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) { popup.close(); return }
        if (!version) versionProc.run()
        if (whkdExpanded) loadWhkd()
        placePopup()
        popup.open()
    }

    component LayoutIcon: Item {
        id: li
        property real size: control.settings.iconSize
        property var shape: control.layoutTiles
        property int filled: control.windowCount
        property color tint: control.iconTint
        readonly property real gap: Math.max(1.5, size * 0.1)

        implicitWidth: size
        implicitHeight: size

        Repeater {
            model: 4
            delegate: Rectangle {
                id: tileRect
                required property int index
                readonly property var area: li.shape[index] ?? null

                x: (area ? area[0] : 0.5) * li.size + li.gap / 2
                y: (area ? area[1] : 0.5) * li.size + li.gap / 2
                width: area ? Math.max(1, area[2] * li.size - li.gap) : 0
                height: area ? Math.max(1, area[3] * li.size - li.gap) : 0
                radius: Math.max(1.5, li.size * 0.12)
                color: li.tint
                opacity: !area ? 0 : (index < li.filled ? 1 : 0.36)

                Behavior on x { NumberAnimation { duration: Motion.ms(260); easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: Motion.ms(260); easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: Motion.ms(260); easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: Motion.ms(260); easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: Motion.ms(160) } }
                Behavior on color { ColorAnimation { duration: Motion.ms(160) } }
            }
        }
    }

    KomorebiWorkspacesModel {
        id: komorebi
        screenName: control.bar?.screenName ?? ""
    }

    Process {
        id: versionProc
        command: ["komorebic", "--version"]
        timeout: 4000
        onFinished: {
            const first = String(output || "").split(/\r?\n/)[0].trim()
            if (first) control.version = first
        }
    }

    Process {
        id: cmdProc
        onFinished: code => {
            if (code !== 0 && String(error || "").trim())
                control.statusNote = String(error).trim().split(/\r?\n/)[0]
            else
                control.statusNote = ""
        }
        onFailed: msg => {
            control.statusNote = msg || "komorebic failed"
        }
    }

    Process {
        id: whkdEditor
        command: ["notepad.exe", control.whkdPath]
    }

    Process {
        id: whkdRestart
        command: ["powershell.exe", "-NoProfile", "-WindowStyle", "Hidden", "-Command",
            "Stop-Process -Name whkd -Force -ErrorAction SilentlyContinue; Start-Process whkd -WindowStyle Hidden"]
    }

    Row {
        id: barRow
        anchors.centerIn: parent
        spacing: 6

        LayoutIcon {
            anchors.verticalCenter: parent.verticalCenter
            size: control.settings.iconSize
        }

        Text {
            visible: control.settings.showLabel && !control.vertical
            anchors.verticalCenter: parent.verticalCenter
            text: control.shortLayoutLabel()
            textFormat: Text.PlainText
            font: control.settings.font.family ? control.settings.font : control.theme.bar.font
            color: control.settings.textColor
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) {
                if (control.running) control.runKomorebic(["toggle-monocle"])
            } else {
                control.togglePopup()
            }
        }
    }

    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Komorebi control: %1").arg(control.stateText)
    Accessible.onPressAction: control.togglePopup()

    MotionPopup {
        id: popup
        objectName: "komorebi-control-popup"

        title: qsTr("Komorebi control")
        width: 348 + (Skin.popupConnected ? 0 : control.look.shadow)
        height: card.implicitHeight + (Skin.popupConnected ? 0 : control.look.shadow)
        anchor: control
        theme: control.theme
        font: control.theme.popup.font
        backdropItem: card.backdropTarget
        onHeightChanged: if (visible) control.placePopup()
        onVisibleChanged: {
            if (!visible) reveal = 0
            else Qt.callLater(control.placePopup)
        }

        Card {
            id: card
            look: control.look
            width: 348
            attachEdge: control.bar.edge
            spacing: 12

            // Header
            RowLayout {
                width: parent.width - 3
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    radius: 9
                    color: control.look.inset
                    border.width: 2; border.color: control.look.ink

                    LayoutIcon {
                        anchors.centerIn: parent
                        size: 24
                        tint: control.running ? (control.paused ? control.look.yellow : control.look.text) : control.look.coral
                    }
                }

                Column {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: qsTr("Komorebi")
                        font: control.look.titleFont
                        color: control.look.text
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: control.version || (control.running ? qsTr("Tiling window manager") : qsTr("komorebic not detected"))
                        font: control.look.smallFont
                        color: control.look.secondary
                    }
                }

                Tag {
                    look: control.look
                    fill: control.stateFill
                    label: control.stateText
                }
            }

            // Active workspace readout
            Rectangle {
                visible: control.running && control.activeWorkspace !== null
                width: parent.width - 3
                height: 34
                radius: 8
                color: control.look.inset
                border.width: 2; border.color: control.look.ink

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10; anchors.rightMargin: 10
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: qsTr("Workspace %1 · %2 %3").arg(
                            String(control.activeWorkspace?.name || ((control.activeWorkspace?.index ?? 0) + 1))
                        ).arg(control.windowCount).arg(control.windowCount === 1 ? qsTr("window") : qsTr("windows"))
                        font: control.look.strongFont
                        color: control.look.text
                    }
                    Text {
                        text: control.shortLayoutLabel()
                        font: control.look.smallFont
                        color: control.look.secondary
                    }
                }
            }

            // Visual 3x3 Layout Picker
            Column {
                visible: control.running
                width: parent.width - 3
                spacing: 6

                Text {
                    text: qsTr("WORKSPACE LAYOUT")
                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.7
                    color: control.look.secondary
                }

                Grid {
                    width: parent.width
                    columns: 3
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: control.layoutSpecs
                        delegate: Item {
                            id: layBtn
                            required property var modelData
                            readonly property bool current: control.activeLayout === modelData.id && !control.isMonocle && control.isTiling
                            readonly property color bgCol: current ? control.look.yellow
                                : layArea.containsMouse ? control.look.highlight : control.look.paper

                            objectName: "komorebi-layout-" + modelData.cmd
                            width: Math.floor((parent.width - 16) / 3)
                            height: 46

                            Rectangle {
                                x: 2; y: 2; width: parent.width - 2; height: parent.height - 2
                                radius: 8; color: control.look.ink
                            }
                            Rectangle {
                                x: layArea.pressed || layBtn.current ? 1 : 0; y: x
                                width: parent.width - 2; height: parent.height - 2
                                radius: 8
                                color: layBtn.bgCol
                                border.width: 2; border.color: control.look.ink

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    LayoutIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        size: 18
                                        shape: control.tilesFor(layBtn.modelData.id, 3, false, true)
                                        filled: 3
                                        tint: Skin.chipText(layBtn.bgCol)
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: layBtn.modelData.label
                                        font.family: "Segoe UI"; font.pixelSize: 11
                                        font.weight: layBtn.current ? Font.Black : Font.Bold
                                        color: Skin.chipText(layBtn.bgCol)
                                    }
                                }
                            }
                            MouseArea {
                                id: layArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: control.runKomorebic(["change-layout", layBtn.modelData.cmd])
                            }
                        }
                    }
                }
            }

            // Quick tiling & flip actions
            Column {
                visible: control.running
                width: parent.width - 3
                spacing: 6

                Text {
                    text: qsTr("QUICK ACTIONS")
                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.7
                    color: control.look.secondary
                }

                Flow {
                    width: parent.width
                    spacing: 6
                    Raised {
                        objectName: "komorebi-toggle-monocle"
                        look: control.look; height: 30
                        label: qsTr("Monocle")
                        fill: control.isMonocle ? control.look.yellow : control.look.paper
                        enabled: !cmdProc.running
                        onClicked: control.runKomorebic(["toggle-monocle"])
                    }
                    Raised {
                        objectName: "komorebi-toggle-tiling"
                        look: control.look; height: 30
                        label: control.isTiling ? qsTr("Tiling On") : qsTr("Floating")
                        fill: control.isTiling ? control.look.green : control.look.coral
                        enabled: !cmdProc.running
                        onClicked: control.runKomorebic(["toggle-tiling"])
                    }
                    Raised {
                        objectName: "komorebi-flip-h"
                        look: control.look; height: 30
                        label: qsTr("Flip H")
                        fill: control.look.paper
                        enabled: !cmdProc.running
                        onClicked: control.runKomorebic(["flip-layout", "horizontal"])
                    }
                    Raised {
                        objectName: "komorebi-flip-v"
                        look: control.look; height: 30
                        label: qsTr("Flip V")
                        fill: control.look.paper
                        enabled: !cmdProc.running
                        onClicked: control.runKomorebic(["flip-layout", "vertical"])
                    }
                    Raised {
                        objectName: "komorebi-retile"
                        look: control.look; height: 30
                        label: qsTr("Retile")
                        fill: control.look.paper
                        enabled: !cmdProc.running
                        onClicked: control.runKomorebic(["retile"])
                    }
                }
            }

            // Service controls (Start / Stop / Reload / Pause)
            Grid {
                width: parent.width - 3
                columns: 2
                columnSpacing: 8
                rowSpacing: 8

                Raised {
                    objectName: "komorebi-start"
                    look: control.look
                    width: Math.floor((parent.width - 8) / 2); height: 32
                    label: qsTr("Start")
                    fill: !control.running ? control.look.green : control.look.inset
                    enabled: !control.running && !cmdProc.running
                    onClicked: control.runKomorebic(["start"].concat(control.companions))
                }
                Raised {
                    objectName: "komorebi-stop"
                    look: control.look
                    width: Math.floor((parent.width - 8) / 2); height: 32
                    label: qsTr("Stop")
                    fill: control.running ? control.look.coral : control.look.inset
                    enabled: control.running && !cmdProc.running
                    onClicked: control.runKomorebic(["stop"].concat(control.companions))
                }
                Raised {
                    objectName: "komorebi-reload"
                    look: control.look
                    width: Math.floor((parent.width - 8) / 2); height: 32
                    label: qsTr("Reload")
                    fill: control.look.paper
                    enabled: control.running && !cmdProc.running
                    onClicked: control.restartKomorebi()
                }
                Raised {
                    objectName: "komorebi-pause"
                    look: control.look
                    width: Math.floor((parent.width - 8) / 2); height: 32
                    label: control.paused ? qsTr("Resume") : qsTr("Pause")
                    fill: control.paused ? control.look.yellow : control.look.paper
                    enabled: control.running && !cmdProc.running
                    onClicked: control.runKomorebic(["toggle-pause"])
                }
            }

            // Optional whkd hotkeys accordion (shown only when whkdrc exists)
            Column {
                visible: control.whkdInstalled
                width: parent.width - 3
                spacing: 8

                Rectangle { width: parent.width; height: 2; color: control.look.ink; opacity: 0.16 }

                RowLayout {
                    width: parent.width
                    spacing: 6
                    Text {
                        Layout.fillWidth: true
                        text: qsTr("whkd hotkeys (%1)").arg(control.whkdEntries.length || "whkdrc")
                        font: control.look.strongFont
                        color: control.look.text
                    }
                    Raised {
                        look: control.look; height: 26
                        label: control.whkdExpanded ? qsTr("Hide") : qsTr("Show")
                        fill: control.whkdExpanded ? control.look.yellow : control.look.paper
                        onClicked: {
                            control.whkdExpanded = !control.whkdExpanded
                            if (control.whkdExpanded) control.loadWhkd()
                        }
                    }
                }

                BrutField {
                    visible: control.whkdExpanded
                    look: control.look
                    width: parent.width
                    placeholderText: qsTr("Filter keys or commands…")
                    text: control.whkdFilter
                    onTextEdited: control.whkdFilter = text
                }

                ListView {
                    visible: control.whkdExpanded
                    width: parent.width
                    height: Math.min(200, Math.max(48, contentHeight))
                    clip: true
                    spacing: 4
                    model: control.whkdExpanded ? control.filteredWhkd() : []
                    delegate: RowLayout {
                        required property var modelData
                        width: ListView.view.width
                        spacing: 6
                        Row {
                            spacing: 3
                            Repeater {
                                model: modelData.keys
                                delegate: Rectangle {
                                    required property string modelData
                                    width: Math.max(20, capLbl.implicitWidth + 8)
                                    height: 20; radius: 5
                                    color: control.look.inset
                                    border.width: 1.5; border.color: control.look.ink
                                    Text {
                                        id: capLbl
                                        anchors.centerIn: parent
                                        text: modelData
                                        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                        color: control.look.text
                                    }
                                }
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modelData.desc
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            font: control.look.smallFont
                            color: control.look.secondary
                        }
                    }
                }

                Row {
                    visible: control.whkdExpanded
                    width: parent.width; spacing: 8
                    Raised {
                        look: control.look
                        width: Math.floor((parent.width - 8) / 2); height: 28
                        label: qsTr("Edit whkdrc")
                        fill: control.look.paper
                        onClicked: whkdEditor.start()
                    }
                    Raised {
                        look: control.look
                        width: Math.floor((parent.width - 8) / 2); height: 28
                        label: qsTr("Restart whkd")
                        fill: control.look.paper
                        onClicked: whkdRestart.run()
                    }
                }
            }

            Text {
                visible: control.statusNote !== ""
                width: parent.width - 3
                wrapMode: Text.WordWrap
                text: control.statusNote
                textFormat: Text.PlainText
                font: control.look.smallFont
                color: control.look.coral
            }
        }
    }
}
