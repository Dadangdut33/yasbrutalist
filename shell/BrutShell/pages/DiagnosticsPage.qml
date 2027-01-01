pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Controls.Basic
import Yasb
import Yasb.Common
import "../../BrutKit"
import "../../BrutSkin"
import "../../../widgets/Media"
import "../Model.js" as Model
import "../NetworkLog.js" as Log

// System Diagnostics & Storage Inspector page in Shell Settings.
// Checks installed vs missing tools, Windows backdrop/font support, live log health,
// hotkey registration status, and exact storage locations with 1-click Open / Copy actions.
Column {
    id: diag
    objectName: "diagnostics-page"

    required property var win
    required property Look kit

    property bool loading: false
    property string errorText: ""
    property var report: null
    property string copiedKey: ""

    readonly property string scriptPath: decodeURIComponent(Qt.resolvedUrl("../scripts/diagnostics.ps1").toString().replace("file:///", ""))
    readonly property string dataRootHint: Shell.onboardingFile
    readonly property var deps: report?.dependencies ?? []
    readonly property var storageRows: (report?.storage ?? []).concat([{
        id: "lyrics-cache", label: "Lyrics cache and song timing", kind: "file",
        path: LyricsStore.displayCachePath, exists: FileStore.exists(LyricsStore.cachePath),
        info: LyricsStore.cacheSizeLabel
    }, {
        id: "network-history", label: "Network usage history", kind: "file",
        path: Shell.networkLog.location, exists: Shell.networkLog.diskBytes > 0,
        info: Log.size(Shell.networkLog.diskBytes)
    }])
    readonly property var hotkeyProbes: report?.hotkeyProbes ?? []
    readonly property var logHealth: report?.logHealth ?? null
    readonly property int okCount: deps.filter(d => d.status === "ok").length
    readonly property int warnCount: deps.filter(d => d.status === "warn").length
    readonly property int missingCount: deps.filter(d => d.status === "missing").length

    spacing: 18

    TextEdit { id: clip; visible: false }
    Timer { id: copyReset; interval: 1800; onTriggered: diag.copiedKey = "" }

    function copyText(key, value) {
        if (!value) return
        clip.text = value
        clip.selectAll()
        clip.copy()
        copiedKey = key
        copyReset.restart()
    }

    function openInExplorer(targetPath) {
        if (!targetPath || opener.running) return
        opener.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", scriptPath, "-Action", "open", "-OpenPath", targetPath
        ]
        if (typeof opener.run === "function") opener.run()
        else if (typeof opener.start === "function") opener.start()
    }

    function runCheck() {
        if (runner.running) return
        loading = true
        errorText = ""
        runner.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", scriptPath, "-Action", "inspect", "-DataRoot", dataRootHint
        ]
        if (typeof runner.run === "function") runner.run()
        else if (typeof runner.start === "function") runner.start()
    }

    function buildSummaryText() {
        const lines = [
            "Yasbrutalist Diagnostics (" + (report?.checkedAt ?? "") + ")",
            "OS: " + (report?.os ?? "Windows"),
            "YASB: " + (report?.yasb?.running ? ("Running PID " + report.yasb.pid + " (" + report.yasb.memoryMb + " MB)") : "Not running"),
            "Monitors: " + Qt.application.screens.map(s => s.name + " " + s.width + "x" + s.height + "@" + s.virtualX + "," + s.virtualY).join(" | "),
            "",
            "Dependencies:"
        ]
        for (const d of deps) lines.push("  [" + d.status.toUpperCase() + "] " + d.name + " — " + d.detail)
        lines.push("", "Storage:")
        for (const s of storageRows) lines.push("  " + s.label + ": " + s.path + " (" + (s.exists ? s.info : "missing") + ")")
        if (logHealth?.exists) {
            lines.push("", "Log Health: errors=" + logHealth.errorCount + " crashes=" + logHealth.crashCount
                + " bindingLoops=" + logHealth.bindingLoops + " timerWarnings=" + logHealth.timerWarnCount)
            if (logHealth.lastError) lines.push("  Last error: " + logHealth.lastError)
        }
        return lines.join("\n")
    }

    Process {
        id: runner
        format: "json"
        timeout: 15000
        onFinished: exitCode => {
            diag.loading = false
            if (data && typeof data === "object" && data.ok) {
                diag.report = data
                diag.errorText = ""
            } else {
                diag.errorText = "Could not collect diagnostics (exit " + exitCode + ")."
            }
        }
    }

    Process {
        id: opener
        format: "json"
        timeout: 8000
    }

    onVisibleChanged: if (visible && !report && !loading) runCheck()
    Component.onCompleted: if (visible) runCheck()

    component CardBox: Rectangle {
        id: box
        default property alias content: inner.data
        property string heading: ""
        property string badge: ""
        property color badgeFill: diag.kit.yellow
        width: diag.width
        implicitHeight: inner.implicitHeight + 36
        color: diag.kit.face
        border.width: 2
        border.color: diag.kit.ink
        radius: 14
        Column {
            id: inner
            x: 20; y: 16
            width: parent.width - 40
            spacing: 12
            Item {
                visible: box.heading !== ""
                width: parent.width; height: 28
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: box.heading
                    font: diag.kit.titleFont
                    color: diag.kit.text
                }
                Tag {
                    visible: box.badge !== ""
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    look: diag.kit
                    fill: box.badgeFill
                    label: box.badge
                }
            }
        }
    }

    // 1. OVERVIEW & ACTIONS BAR
    CardBox {
        heading: "System health overview"
        badge: diag.loading ? "Checking…" : (diag.report ? ("Checked " + diag.report.checkedAt) : "Ready")
        badgeFill: diag.loading ? diag.kit.yellow : diag.kit.green

        Flow {
            width: parent.width; spacing: 8
            Tag { look: diag.kit; fill: diag.kit.green; label: diag.okCount + " Ready" }
            Tag { visible: diag.warnCount > 0; look: diag.kit; fill: diag.kit.yellow; label: diag.warnCount + " Attention" }
            Tag { visible: diag.missingCount > 0; look: diag.kit; fill: diag.kit.coral; label: diag.missingCount + " Optional / Missing" }
            Tag {
                look: diag.kit
                fill: diag.kit.sky
                label: Qt.application.screens.length + " Display" + (Qt.application.screens.length === 1 ? "" : "s")
            }
            Tag {
                visible: !!diag.report?.yasb
                look: diag.kit
                fill: diag.report?.yasb?.running ? diag.kit.green : diag.kit.coral
                label: diag.report?.yasb?.running
                    ? ("YASB PID " + diag.report.yasb.pid + " · " + diag.report.yasb.memoryMb + " MB")
                    : "YASB not running"
            }
        }

        LoadingBanner {
            objectName: "diag-loading-banner"
            visible: diag.loading
            look: diag.kit
            tone: diag.kit.sky
            title: "Running system diagnostics…"
            detail: "Checking installed tools (yasbc, Matugen, uvx, Git, fonts), YASB process health, logs, and storage paths."
        }

        Text {
            visible: diag.errorText !== ""
            width: parent.width; wrapMode: Text.WordWrap
            text: diag.errorText
            font: diag.kit.smallFont; color: diag.kit.danger
        }

        Flow {
            width: parent.width; spacing: 10
            Raised {
                objectName: "diag-rerun"
                look: diag.kit; height: 34
                label: diag.loading ? "Scanning…" : "Re-run diagnostics"
                fill: diag.kit.green
                enabled: !diag.loading
                onClicked: diag.runCheck()
            }
            Raised {
                objectName: "diag-copy-report"
                look: diag.kit; height: 34
                label: diag.copiedKey === "report" ? "Copied report!" : "Copy full report"
                fill: diag.kit.accent
                enabled: !!diag.report
                onClicked: diag.copyText("report", diag.buildSummaryText())
            }
            Raised {
                objectName: "diag-open-hotzones"
                look: diag.kit; height: 34
                label: "Hotzones"
                fill: diag.kit.paper
                onClicked: diag.win.page = 8
            }
            Raised {
                objectName: "diag-open-hotkeys"
                look: diag.kit; height: 34
                label: "Hotkeys"
                fill: diag.kit.paper
                onClicked: diag.win.page = 9
            }
        }
    }

    // 2. INSTALLED VS MISSING DEPENDENCIES
    CardBox {
        heading: "What you have & optional tools"
        badge: diag.deps.length + " checks"
        badgeFill: diag.kit.accent

        Text {
            width: parent.width; wrapMode: Text.WordWrap
            text: "Required items power Yasbrutalist core features. Optional tools unlock wallpaper color generation (Matugen) and one-command CLI updates (uvx / pipx)."
            font: diag.kit.smallFont; color: diag.kit.secondary
        }

        // Animated skeleton placeholders during initial scan
        Column {
            visible: diag.loading && diag.deps.length === 0
            width: parent.width; spacing: 8
            Repeater {
                model: 3
                delegate: Rectangle {
                    width: parent.width; height: 52; radius: 10
                    color: diag.kit.inset; border.width: 2; border.color: diag.kit.ink
                    opacity: 0.65
                    Row {
                        x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                        Rectangle { width: 64; height: 14; radius: 4; color: diag.kit.face; border.width: 1; border.color: diag.kit.ink }
                        Rectangle { width: 180; height: 12; radius: 4; color: diag.kit.paper; opacity: 0.7 }
                    }
                }
            }
        }

        Repeater {
            model: diag.deps
            delegate: Rectangle {
                id: depRow
                required property var modelData
                readonly property string st: modelData.status ?? "missing"
                readonly property bool showInstall: st !== "ok" && !!(modelData.installCmd)
                objectName: "diag-dep-" + modelData.id
                width: parent.width
                height: depInner.implicitHeight + 22
                radius: 10
                color: diag.kit.inset
                border.width: 2; border.color: diag.kit.ink

                Column {
                    id: depInner
                    x: 14; y: 11
                    width: parent.width - 28
                    spacing: 6

                    Item {
                        width: parent.width; height: 24
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 10; height: 10; radius: 5
                                color: depRow.st === "ok" ? diag.kit.green : depRow.st === "warn" ? diag.kit.yellow : diag.kit.coral
                                border.width: 1.5; border.color: diag.kit.ink
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: depRow.modelData.name
                                font: diag.kit.strongFont; color: diag.kit.text
                            }
                            Tag {
                                anchors.verticalCenter: parent.verticalCenter
                                look: diag.kit
                                fill: depRow.modelData.category === "Required" ? diag.kit.yellow : diag.kit.paper
                                label: depRow.modelData.category ?? "Optional"
                            }
                        }
                        Tag {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            look: diag.kit
                            fill: depRow.st === "ok" ? diag.kit.green : depRow.st === "warn" ? diag.kit.yellow : diag.kit.coral
                            label: depRow.st === "ok" ? "Installed" : depRow.st === "warn" ? "Check" : "Missing"
                        }
                    }

                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: depRow.modelData.detail ?? ""
                        font: diag.kit.smallFont; color: diag.kit.secondary
                    }

                    Text {
                        visible: !!(depRow.modelData.path)
                        width: parent.width; elide: Text.ElideMiddle
                        text: depRow.modelData.path ?? ""
                        font.family: "Cascadia Mono"; font.pixelSize: 11
                        color: diag.kit.tertiary
                    }

                    Row {
                        visible: depRow.showInstall
                        width: parent.width; spacing: 8
                        Rectangle {
                            width: parent.width - 104; height: 30; radius: 7
                            color: diag.kit.paper; border.width: 2; border.color: diag.kit.ink
                            Text {
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                                text: depRow.modelData.installCmd ?? ""
                                font.family: "Cascadia Mono"; font.pixelSize: 11; font.bold: true
                                color: diag.kit.text
                            }
                        }
                        Raised {
                            look: diag.kit; width: 96; height: 30
                            label: diag.copiedKey === ("dep-" + depRow.modelData.id) ? "Copied!" : "Copy cmd"
                            fill: diag.kit.yellow
                            onClicked: diag.copyText("dep-" + depRow.modelData.id, depRow.modelData.installCmd)
                        }
                    }
                }
            }
        }
    }

    // 3. WHERE SETTINGS & DATA ARE STORED
    CardBox {
        heading: "Where settings & data are stored"
        badge: "Storage"
        badgeFill: diag.kit.teal

        Repeater {
            model: diag.storageRows
            delegate: Rectangle {
                id: stRow
                required property var modelData
                objectName: "diag-storage-" + modelData.id
                width: parent.width
                height: stCol.implicitHeight + 22
                radius: 10
                color: diag.kit.inset
                border.width: 2; border.color: diag.kit.ink

                Column {
                    id: stCol
                    x: 14; y: 11
                    width: parent.width - 28
                    spacing: 6

                    Item {
                        width: parent.width; height: 26
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(80, parent.width - stTag.width - 12); elide: Text.ElideRight
                            text: stRow.modelData.label
                            font: diag.kit.strongFont; color: diag.kit.text
                        }
                        Rectangle {
                            id: stTag
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            width: Math.min(stTagText.implicitWidth + 16, Math.round(parent.width * 0.44))
                            height: 22; radius: 6
                            color: stRow.modelData.exists ? diag.kit.green : diag.kit.paper
                            border.width: 1.5; border.color: diag.kit.ink
                            Text {
                                id: stTagText
                                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                verticalAlignment: Text.AlignVCenter
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: stRow.modelData.info || (stRow.modelData.exists ? "Exists" : "Not created")
                                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
                                color: stRow.modelData.exists ? diag.kit.onFill : diag.kit.text
                            }
                        }
                    }

                    Text {
                        visible: !!(stRow.modelData.subtitle)
                        width: parent.width; elide: Text.ElideRight
                        text: stRow.modelData.subtitle ?? ""
                        font: diag.kit.smallFont; color: diag.kit.secondary
                    }

                    Row {
                        width: parent.width; spacing: 8
                        Rectangle {
                            width: parent.width - 168; height: 30; radius: 7
                            color: diag.kit.paper; border.width: 2; border.color: diag.kit.ink
                            Text {
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideMiddle
                                text: stRow.modelData.path ?? ""
                                font.family: "Cascadia Mono"; font.pixelSize: 11
                                color: diag.kit.text
                            }
                        }
                        Raised {
                            look: diag.kit; width: 76; height: 30
                            label: diag.copiedKey === ("st-" + stRow.modelData.id) ? "Copied!" : "Copy"
                            fill: diag.kit.paper
                            onClicked: diag.copyText("st-" + stRow.modelData.id, stRow.modelData.path)
                        }
                        Raised {
                            look: diag.kit; width: 76; height: 30
                            label: "Open"
                            fill: diag.kit.accent
                            onClicked: diag.openInExplorer(stRow.modelData.path)
                        }
                    }
                }
            }
        }
    }

    // 4. DISPLAYS, LOG HEALTH & HOTKEY PROBE
    CardBox {
        heading: "Displays, runtime log & shortcuts"
        badge: diag.logHealth?.crashCount > 0 ? (diag.logHealth.crashCount + " crash(es)") : "Healthy"
        badgeFill: diag.logHealth?.crashCount > 0 ? diag.kit.coral : diag.kit.green

        Item {
            width: parent.width
            implicitHeight: recoveryInfo.implicitHeight + 10
            Column {
                id: recoveryInfo
                width: parent.width - 80
                spacing: 4
                Text { text: "Recover after a display change"; font: diag.kit.strongFont; color: diag.kit.text }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "If a display reload times out and YASB exits, retry startup once. A helper waits for YASB to exit. Changes apply on the next start."
                    font: diag.kit.smallFont; color: diag.kit.secondary
                }
            }
            BrutSwitch {
                objectName: "screen-recovery"
                look: diag.kit
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                activeFocusOnTab: true
                Accessible.name: "Recover after a display change"
                checked: Model.screenRecovery(diag.win.draft)
                Keys.onSpacePressed: clicked()
                onClicked: diag.win.setValue(diag.win.draft, "screenRecovery", !checked)
            }
        }

        // Connected monitors
        Column {
            width: parent.width; spacing: 6
            Text { text: "Connected displays"; font: diag.kit.strongFont; color: diag.kit.text }
            Repeater {
                model: Qt.application.screens
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: parent.width; height: 34; radius: 8
                    color: diag.kit.inset; border.width: 2; border.color: diag.kit.ink
                    Text {
                        x: 12; anchors.verticalCenter: parent.verticalCenter
                        text: (index + 1) + " · " + (modelData.name || "Display")
                            + (index === 0 ? " (Primary)" : "")
                            + "   —   " + modelData.width + " × " + modelData.height
                            + " at (" + modelData.virtualX + ", " + modelData.virtualY + ")"
                            + " · DPI " + Math.round((modelData.devicePixelRatio || 1) * 100) + "%"
                        font: diag.kit.smallFont; color: diag.kit.text
                    }
                }
            }
        }

        // Runtime log health
        Rectangle {
            visible: !!diag.logHealth
            width: parent.width
            height: logCol.implicitHeight + 22
            radius: 10; color: diag.kit.inset
            border.width: 2; border.color: diag.kit.ink
            Column {
                id: logCol
                x: 14; y: 11; width: parent.width - 28; spacing: 6
                Text { text: "YASB runtime log (last 1,500 lines)"; font: diag.kit.strongFont; color: diag.kit.text }
                Flow {
                    width: parent.width; spacing: 8
                    Tag { look: diag.kit; fill: (diag.logHealth?.errorCount ?? 0) > 0 ? diag.kit.coral : diag.kit.green; label: "Errors: " + (diag.logHealth?.errorCount ?? 0) }
                    Tag { look: diag.kit; fill: (diag.logHealth?.crashCount ?? 0) > 0 ? diag.kit.coral : diag.kit.green; label: "Crashes: " + (diag.logHealth?.crashCount ?? 0) }
                    Tag { look: diag.kit; fill: (diag.logHealth?.bindingLoops ?? 0) > 0 ? diag.kit.yellow : diag.kit.green; label: "Binding loops: " + (diag.logHealth?.bindingLoops ?? 0) }
                    Tag { look: diag.kit; fill: (diag.logHealth?.timerWarnCount ?? 0) > 50 ? diag.kit.yellow : diag.kit.paper; label: "Timer warnings: " + (diag.logHealth?.timerWarnCount ?? 0) }
                }
                Text {
                    visible: !!(diag.logHealth?.lastError)
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "Latest error: " + (diag.logHealth?.lastError ?? "")
                    font.family: "Cascadia Mono"; font.pixelSize: 11
                    color: diag.kit.danger
                }
            }
        }

        // Live hotkey probes
        Column {
            visible: diag.hotkeyProbes.length > 0
            width: parent.width; spacing: 6
            Text { text: "Enabled hotkey registration probe"; font: diag.kit.strongFont; color: diag.kit.text }
            Repeater {
                model: diag.hotkeyProbes
                delegate: Rectangle {
                    required property var modelData
                    width: parent.width; height: 38; radius: 8
                    color: diag.kit.inset; border.width: 2; border.color: diag.kit.ink
                    Row {
                        x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                        Tag {
                            look: diag.kit
                            fill: modelData.status === "ok" ? diag.kit.green : modelData.status === "warn" ? diag.kit.yellow : diag.kit.coral
                            label: modelData.keys
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.action + " — " + modelData.note
                            font: diag.kit.smallFont; color: diag.kit.text
                        }
                    }
                }
            }
        }
    }
}
