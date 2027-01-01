pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "../../shell/BrutShell/Model.js" as Model

// Shared AI Usage panel used in both the AiUsage bar popup (compact) and the Dashboard AI Usage tab (wide).
// Zero-truncation two-line stat pills + click any provider card to expand full token, quota & session details.
Item {
    id: panel

    required property Look kit
    property bool wide: false
    property bool showCodex: true
    property bool showClaude: true
    property bool showAntigravity: true
    property bool showResetTime: true
    property string expandedProvider: "" // "", "codex", "claude", "antigravity"
    signal openSettingsRequested()

    readonly property var svc: Shell.aiUsage
    readonly property var cfg: Model.aiUsageSettings(Shell.state)
    readonly property bool useCodex: showCodex && cfg.codex !== false
    readonly property bool useClaude: showClaude && cfg.claude !== false
    readonly property bool useAntigravity: showAntigravity && cfg.antigravity !== false
    readonly property int activeCards: (useCodex ? 1 : 0) + (useClaude ? 1 : 0) + (useAntigravity ? 1 : 0)

    implicitHeight: mainCol.implicitHeight

    function toggleProvider(id) {
        expandedProvider = (expandedProvider === id) ? "" : id
    }

    function fmtNum(n) {
        const v = Math.round(Math.max(0, Number(n) || 0))
        return v.toString().replace(/\B(?=(\d{3})+(?!\d))/g, ",")
    }

    function statusLabel(p) {
        if (!p || !p.installed) return "Not found"
        if (p.status === "active") return "Active"
        return "Ready"
    }

    function statusTone(p) {
        if (!p || !p.installed) return kit.inset
        if (p.status === "active") return kit.green
        return kit.sky
    }

    component QuotaBar: Column {
        id: qb
        property string title: ""
        property real pct: 0
        property string resetText: ""
        property bool wasReset: false
        width: parent.width
        spacing: 4

        Item {
            width: parent.width; height: 18
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: qb.title
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
                color: panel.kit.secondary
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 6
                Text {
                    visible: panel.showResetTime && qb.resetText !== ""
                    text: qb.wasReset ? "Refreshed" : ("Resets " + qb.resetText)
                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.DemiBold
                    color: panel.kit.secondary
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: Math.round(Math.max(0, Math.min(100, qb.pct))) + "%"
                    font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                    color: panel.kit.text
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        Rectangle {
            width: parent.width; height: 10; radius: 5
            color: panel.kit.inset
            border.width: 1.5; border.color: panel.kit.ink
            clip: true
            Rectangle {
                height: parent.height
                width: Math.max(qb.pct > 0 ? 6 : 0, Math.round(parent.width * Math.max(0, Math.min(100, qb.pct)) / 100))
                radius: 4
                color: panel.svc.quotaTone(qb.pct, panel.kit)
            }
        }
    }

    // Crisp 3-tier pill: uppercase label, bold primary value, and optional secondary line so numbers never truncate!
    component StatPill: Rectangle {
        id: sp
        property string label: ""
        property string value: ""
        property string sub: ""
        property color fill: panel.kit.inset
        height: sub !== "" ? 58 : 44
        radius: 8
        color: fill
        border.width: 1.5; border.color: panel.kit.ink
        Column {
            anchors { fill: parent; leftMargin: 8; rightMargin: 8; topMargin: 5; bottomMargin: 4 }
            spacing: 1
            Text {
                width: parent.width; elide: Text.ElideRight
                text: sp.label
                font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                color: panel.kit.secondary
            }
            Text {
                width: parent.width; elide: Text.ElideRight
                text: sp.value
                font.family: "Segoe UI"; font.pixelSize: 14; font.weight: Font.Black
                color: panel.kit.text
            }
            Text {
                visible: sp.sub !== ""
                width: parent.width; elide: Text.ElideRight
                text: sp.sub
                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.DemiBold
                color: panel.kit.secondary
            }
        }
    }

    component ProviderCard: Rectangle {
        id: card
        property string providerId: ""
        property string name: ""
        property string glyph: "\ue99a"
        property color accentFill: panel.kit.purple
        property string badge: ""
        property color badgeFill: panel.kit.green
        property string meta: ""
        readonly property bool selected: panel.expandedProvider === providerId
        default property alias body: inner.data
        implicitHeight: inner.implicitHeight + 24
        radius: 11
        color: card.selected ? panel.kit.paper : panel.kit.face
        border.width: card.selected ? 2.5 : 2
        border.color: card.selected ? panel.kit.accent : panel.kit.ink

        Column {
            id: inner
            x: 12; y: 12
            width: parent.width - 24
            spacing: 10

            // Clickable header toggles deep breakdown
            Item {
                width: parent.width
                height: hdrRow.implicitHeight

                RowLayout {
                    id: hdrRow
                    width: parent.width
                    spacing: 8

                    Rectangle {
                        width: 28; height: 28; radius: 7
                        color: card.accentFill
                        border.width: 2; border.color: panel.kit.ink
                        Text {
                            anchors.centerIn: parent
                            text: card.glyph
                            font.family: panel.kit.iconFont.family; font.pixelSize: 13
                            color: Skin.chipText(card.accentFill)
                        }
                    }

                    Column {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: card.name
                            font.family: "Segoe UI"; font.pixelSize: 13; font.weight: Font.Black
                            color: panel.kit.text
                        }
                        Text {
                            visible: card.meta !== ""
                            width: parent.width; elide: Text.ElideRight
                            text: card.meta
                            font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.DemiBold
                            color: panel.kit.secondary
                        }
                    }

                    Tag {
                        look: panel.kit
                        fill: card.selected ? panel.kit.yellow : card.badgeFill
                        label: card.selected ? "Details ▴" : card.badge
                    }
                }

                MouseArea {
                    objectName: "aiusage-expand-" + card.providerId
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: panel.toggleProvider(card.providerId)
                }
            }
        }
    }

    // Reusable detailed breakdown block (rendered full-width below cards in Dashboard, or inline in Bar popup)
    component ProviderDetails: Column {
        id: det
        required property string providerId
        width: parent.width
        spacing: 10

        // ---- CODEX DETAILS ----
        Column {
            visible: det.providerId === "codex"
            width: parent.width; spacing: 10

            Row {
                id: codexDetRow
                width: parent.width; spacing: 8
                readonly property int cols: panel.wide ? 4 : 2
                StatPill {
                    width: Math.floor((codexDetRow.width - 8 * (codexDetRow.cols - 1)) / codexDetRow.cols)
                    label: "INPUT (7D)"
                    value: panel.svc.formatTokens(panel.svc.codex.input7d)
                    sub: "Today: " + panel.svc.formatTokens(panel.svc.codex.inputToday)
                }
                StatPill {
                    width: Math.floor((codexDetRow.width - 8 * (codexDetRow.cols - 1)) / codexDetRow.cols)
                    label: "OUTPUT (7D)"
                    value: panel.svc.formatTokens(panel.svc.codex.output7d)
                    sub: "Today: " + panel.svc.formatTokens(panel.svc.codex.outputToday)
                }
                StatPill {
                    visible: panel.wide
                    width: Math.floor((codexDetRow.width - 8 * (codexDetRow.cols - 1)) / codexDetRow.cols)
                    label: "CACHED (7D)"
                    value: panel.svc.formatTokens(panel.svc.codex.cached7d)
                    sub: "Today: " + panel.svc.formatTokens(panel.svc.codex.cachedToday)
                }
                StatPill {
                    visible: panel.wide
                    width: codexDetRow.width - 3 * Math.floor((codexDetRow.width - 24) / 4) - 24
                    label: "CONTEXT WINDOW"
                    value: panel.svc.codex.contextWindow > 0 ? panel.svc.formatTokens(panel.svc.codex.contextWindow) : "—"
                    sub: panel.svc.codex.sessionsTotal + " total sessions"
                }
            }

            Row {
                visible: !panel.wide
                width: parent.width; spacing: 8
                StatPill {
                    width: Math.floor((parent.width - 8) / 2)
                    label: "CACHED (7D)"
                    value: panel.svc.formatTokens(panel.svc.codex.cached7d)
                    sub: "Today: " + panel.svc.formatTokens(panel.svc.codex.cachedToday)
                }
                StatPill {
                    width: parent.width - Math.floor((parent.width - 8) / 2) - 8
                    label: "CONTEXT"
                    value: panel.svc.codex.contextWindow > 0 ? panel.svc.formatTokens(panel.svc.codex.contextWindow) : "—"
                    sub: panel.svc.codex.sessionsTotal + " total"
                }
            }

            Text {
                visible: panel.svc.codex.primaryResetsAt > 0 || panel.svc.codex.secondaryResetsAt > 0
                width: parent.width; wrapMode: Text.WordWrap
                text: {
                    const parts = []
                    if (panel.svc.codex.primaryResetsAt > 0)
                        parts.push("5h window resets " + panel.svc.formatResetAt(panel.svc.codex.primaryResetsAt))
                    if (panel.svc.codex.secondaryResetsAt > 0)
                        parts.push("7d window resets " + panel.svc.formatResetAt(panel.svc.codex.secondaryResetsAt))
                    return parts.join("   ·   ")
                }
                font: panel.kit.smallFont; color: panel.kit.secondary
            }

            Column {
                id: codexRecentCol
                visible: (panel.svc.codex.recentSessions ?? []).length > 0
                width: parent.width; spacing: 5
                Text { text: "RECENT SESSIONS"; font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; color: panel.kit.secondary }
                Repeater {
                    model: (panel.svc.codex.recentSessions ?? []).slice(0, panel.wide ? 4 : 3)
                    delegate: Rectangle {
                        required property var modelData
                        width: codexRecentCol.width; height: 30; radius: 7
                        color: panel.kit.inset; border.width: 1; border.color: panel.kit.ink
                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            spacing: 8
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.name || "Session"; font.family: "Cascadia Mono"; font.pixelSize: 11; color: panel.kit.text }
                            Text { text: panel.svc.formatTokens(modelData.tokens) + " tok"; font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: panel.kit.text }
                            Text { text: panel.svc.relativeAgo(modelData.timeMs); font.family: "Segoe UI"; font.pixelSize: 10; color: panel.kit.secondary }
                        }
                    }
                }
            }
        }

        // ---- CLAUDE CODE DETAILS ----
        Column {
            visible: det.providerId === "claude"
            width: parent.width; spacing: 10

            Row {
                id: claudeDetRow
                width: parent.width; spacing: 8
                readonly property int cols: panel.wide ? 4 : 2
                StatPill {
                    width: Math.floor((claudeDetRow.width - 8 * (claudeDetRow.cols - 1)) / claudeDetRow.cols)
                    label: "INPUT (7D)"
                    value: panel.svc.formatTokens(panel.svc.claude.input7d)
                    sub: "Today: " + panel.svc.formatTokens(panel.svc.claude.inputToday)
                }
                StatPill {
                    width: Math.floor((claudeDetRow.width - 8 * (claudeDetRow.cols - 1)) / claudeDetRow.cols)
                    label: "OUTPUT (7D)"
                    value: panel.svc.formatTokens(panel.svc.claude.output7d)
                    sub: "Today: " + panel.svc.formatTokens(panel.svc.claude.outputToday)
                }
                StatPill {
                    visible: panel.wide
                    width: Math.floor((claudeDetRow.width - 8 * (claudeDetRow.cols - 1)) / claudeDetRow.cols)
                    label: "CACHED (7D)"
                    value: panel.svc.formatTokens(panel.svc.claude.cached7d)
                    sub: "Today: " + panel.svc.formatTokens(panel.svc.claude.cachedToday)
                }
                StatPill {
                    visible: panel.wide
                    width: claudeDetRow.width - 3 * Math.floor((claudeDetRow.width - 24) / 4) - 24
                    label: "MODEL"
                    value: panel.svc.claude.model || "Auto"
                    sub: panel.svc.claude.sessionsTotal + " total sessions"
                }
            }

            Column {
                id: claudeRecentCol
                visible: (panel.svc.claude.recentSessions ?? []).length > 0
                width: parent.width; spacing: 5
                Text { text: "RECENT SESSIONS"; font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; color: panel.kit.secondary }
                Repeater {
                    model: (panel.svc.claude.recentSessions ?? []).slice(0, panel.wide ? 4 : 3)
                    delegate: Rectangle {
                        required property var modelData
                        width: claudeRecentCol.width; height: 30; radius: 7
                        color: panel.kit.inset; border.width: 1; border.color: panel.kit.ink
                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            spacing: 8
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.name || "Session"; font.family: "Cascadia Mono"; font.pixelSize: 11; color: panel.kit.text }
                            Text { text: panel.svc.formatTokens(modelData.tokens) + " tok"; font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: panel.kit.text }
                            Text { text: panel.svc.relativeAgo(modelData.timeMs); font.family: "Segoe UI"; font.pixelSize: 10; color: panel.kit.secondary }
                        }
                    }
                }
            }
        }

        // ---- ANTIGRAVITY DETAILS ----
        Column {
            visible: det.providerId === "antigravity"
            width: parent.width; spacing: 10

            Row {
                id: agyDetRow
                width: parent.width; spacing: 8
                readonly property int cols: panel.wide ? 4 : 2
                readonly property real avgTools: (panel.svc.antigravity.turns7d || 0) > 0
                    ? Math.round((panel.svc.antigravity.toolCalls7d || 0) * 10 / panel.svc.antigravity.turns7d) / 10 : 0
                StatPill {
                    width: Math.floor((agyDetRow.width - 8 * (agyDetRow.cols - 1)) / agyDetRow.cols)
                    label: "TURNS (7D)"
                    value: panel.fmtNum(panel.svc.antigravity.turns7d)
                    sub: panel.fmtNum(panel.svc.antigravity.turnsToday) + " today"
                }
                StatPill {
                    width: Math.floor((agyDetRow.width - 8 * (agyDetRow.cols - 1)) / agyDetRow.cols)
                    label: "TOOL CALLS (7D)"
                    value: panel.fmtNum(panel.svc.antigravity.toolCalls7d)
                    sub: panel.fmtNum(panel.svc.antigravity.toolCallsToday) + " today"
                }
                StatPill {
                    visible: panel.wide
                    width: Math.floor((agyDetRow.width - 8 * (agyDetRow.cols - 1)) / agyDetRow.cols)
                    label: "TOOLS / TURN"
                    value: agyDetRow.avgTools.toFixed(1) + "×"
                    sub: "7-day average"
                }
                StatPill {
                    visible: panel.wide
                    width: agyDetRow.width - 3 * Math.floor((agyDetRow.width - 24) / 4) - 24
                    label: "CHATS"
                    value: String(panel.svc.antigravity.conversations7d || 0) + " (7d)"
                    sub: String(panel.svc.antigravity.conversationsTotal || 0) + " total"
                }
            }

            Column {
                id: agyRecentCol
                visible: (panel.svc.antigravity.recentChats ?? []).length > 0
                width: parent.width; spacing: 5
                Text { text: "RECENT CONVERSATIONS"; font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; color: panel.kit.secondary }
                Repeater {
                    model: (panel.svc.antigravity.recentChats ?? []).slice(0, panel.wide ? 4 : 3)
                    delegate: Rectangle {
                        required property var modelData
                        width: agyRecentCol.width; height: 30; radius: 7
                        color: panel.kit.inset; border.width: 1; border.color: panel.kit.ink
                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            spacing: 8
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "#" + (modelData.id || "chat"); font.family: "Cascadia Mono"; font.pixelSize: 11; color: panel.kit.text }
                            Text { text: (modelData.turns || 0) + " turns · " + (modelData.toolCalls || 0) + " tools"; font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: panel.kit.text }
                            Text { text: panel.svc.relativeAgo(modelData.timeMs); font.family: "Segoe UI"; font.pixelSize: 10; color: panel.kit.secondary }
                        }
                    }
                }
            }
        }

        // Source folder shortcut
        RowLayout {
            id: srcRow
            width: parent.width
            readonly property string srcPath: det.providerId === "codex" ? (panel.svc.codex.sourcePath || "")
                : det.providerId === "claude" ? (panel.svc.claude.sourcePath || "")
                : (panel.svc.antigravity.sourcePath || "")
            visible: srcPath !== ""
            Text {
                Layout.fillWidth: true; elide: Text.ElideMiddle
                text: "Local data: " + srcRow.srcPath
                font.family: "Cascadia Mono"; font.pixelSize: 10; color: panel.kit.secondary
            }
            Raised {
                look: panel.kit; height: 26
                label: "Open folder"; fill: panel.kit.face
                onClicked: Shell.openLocalPath(srcRow.srcPath)
            }
        }
    }

    Column {
        id: mainCol
        width: parent.width
        spacing: 10

        // Header bar
        RowLayout {
            width: parent.width
            spacing: 8

            Column {
                Layout.fillWidth: true
                spacing: 1
                Row {
                    spacing: 8
                    Text {
                        text: "AI Usage"
                        font: panel.kit.titleFont; color: panel.kit.text
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Tag {
                        look: panel.kit
                        fill: panel.kit.inset
                        label: "Local only"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                Text {
                    text: panel.svc.scanning ? "Scanning local sessions…"
                        : panel.svc.error ? panel.svc.error
                        : panel.svc.checkedAt > 0
                            ? ("Updated " + panel.svc.relativeAgo(panel.svc.checkedAt) + " · Click any provider card for details")
                            : "Codex · Claude · Antigravity"
                    font: panel.kit.smallFont
                    color: panel.svc.error ? panel.kit.coral : panel.kit.secondary
                    elide: Text.ElideRight
                    width: parent.width
                }
            }

            Raised {
                objectName: "aiusage-refresh-btn"
                look: panel.kit
                height: 30; width: 32
                glyph: "\ue72c"
                fill: panel.kit.paper
                enabled: !panel.svc.scanning
                Accessible.name: "Refresh AI usage"
                onClicked: panel.svc.refresh(true)
            }

            Raised {
                objectName: "aiusage-settings-btn"
                look: panel.kit
                height: 30; width: 32
                glyph: "\ue713"
                fill: panel.kit.paper
                Accessible.name: "AI Usage settings"
                onClicked: panel.openSettingsRequested()
            }
        }

        // Combined hero summary strip (visible in wide Dashboard mode)
        Row {
            visible: panel.wide
            width: parent.width
            spacing: 8

            StatPill {
                width: Math.floor((parent.width - 24) / 4)
                label: "TOKENS (7D)"
                value: panel.svc.formatTokens(panel.svc.totals.tokens7d)
                fill: panel.kit.inset
            }
            StatPill {
                width: Math.floor((parent.width - 24) / 4)
                label: "TOKENS TODAY"
                value: panel.svc.formatTokens(panel.svc.totals.tokensToday)
                fill: panel.kit.inset
            }
            StatPill {
                width: Math.floor((parent.width - 24) / 4)
                label: "AGY TURNS TODAY"
                value: panel.fmtNum(panel.svc.antigravity.turnsToday)
                fill: panel.kit.inset
            }
            StatPill {
                width: parent.width - 3 * Math.floor((parent.width - 24) / 4) - 24
                label: "SESSIONS (7D)"
                value: panel.fmtNum(panel.svc.totals.sessions7d)
                fill: panel.kit.inset
            }
        }

        // Disabled / empty hint
        Rectangle {
            visible: !panel.svc.enabled || panel.activeCards === 0
            width: parent.width; height: 64; radius: 10
            color: panel.kit.inset; border.width: 2; border.color: panel.kit.ink
            Text {
                anchors.centerIn: parent
                text: !panel.svc.enabled
                    ? "AI Usage tracking is turned off in Settings."
                    : "Enable Codex, Claude, or Antigravity in Settings."
                font: panel.kit.strongFont; color: panel.kit.secondary
            }
        }

        // Provider cards grid (3 columns in wide Dashboard, 1 column in Bar popup)
        Grid {
            id: cardsGrid
            visible: panel.svc.enabled && panel.activeCards > 0
            width: parent.width
            columns: panel.wide ? Math.min(3, Math.max(1, panel.activeCards)) : 1
            columnSpacing: 10
            rowSpacing: 10
            readonly property int cardW: columns > 1 ? Math.floor((width - (columns - 1) * columnSpacing) / columns) : width

            // ---------- 1. CODEX ----------
            ProviderCard {
                objectName: "aiusage-card-codex"
                providerId: "codex"
                visible: panel.useCodex
                width: cardsGrid.cardW
                name: "Codex"
                glyph: "\ue943"
                accentFill: panel.kit.green
                badge: panel.svc.codex.planType
                    ? (panel.svc.codex.planType.charAt(0).toUpperCase() + panel.svc.codex.planType.slice(1))
                    : panel.statusLabel(panel.svc.codex)
                badgeFill: panel.svc.codex.installed ? panel.kit.yellow : panel.kit.inset
                meta: panel.svc.codex.installed
                    ? (panel.svc.codex.lastActiveMs > 0 ? ("Last active " + panel.svc.relativeAgo(panel.svc.codex.lastActiveMs)) : "No sessions yet")
                    : "~/.codex not found"

                QuotaBar {
                    visible: panel.svc.codexPrimaryPct >= 0
                    title: Math.round((panel.svc.codex.primaryWindowMin || 300) / 60) + "h window"
                    pct: panel.svc.codexPrimaryPct
                    wasReset: panel.svc.codexPrimaryReset
                    resetText: panel.svc.formatReset(panel.svc.codex.primaryResetsAt)
                }

                QuotaBar {
                    visible: panel.svc.codexSecondaryPct >= 0
                    title: Math.round((panel.svc.codex.secondaryWindowMin || 10080) / 1440) + "d window"
                    pct: panel.svc.codexSecondaryPct
                    wasReset: panel.svc.codexSecondaryReset
                    resetText: panel.svc.formatReset(panel.svc.codex.secondaryResetsAt)
                }

                Row {
                    visible: panel.svc.codex.installed
                    width: parent.width; spacing: 6
                    StatPill {
                        width: Math.floor((parent.width - 6) / 2)
                        label: "7D TOKENS"
                        value: panel.svc.formatTokens(panel.svc.codex.tokens7d)
                        sub: "Today: " + panel.svc.formatTokens(panel.svc.codex.tokensToday)
                    }
                    StatPill {
                        width: parent.width - Math.floor((parent.width - 6) / 2) - 6
                        label: "SESSIONS (7D)"
                        value: panel.fmtNum(panel.svc.codex.sessions7d)
                        sub: panel.fmtNum(panel.svc.codex.sessionsToday) + " today"
                    }
                }

                // Inline breakdown in compact bar popup
                ProviderDetails {
                    visible: !panel.wide && panel.expandedProvider === "codex" && panel.svc.codex.installed
                    providerId: "codex"
                }
            }

            // ---------- 2. CLAUDE CODE ----------
            ProviderCard {
                objectName: "aiusage-card-claude"
                providerId: "claude"
                visible: panel.useClaude
                width: cardsGrid.cardW
                name: "Claude Code"
                glyph: "\ue99a"
                accentFill: panel.kit.orange
                badge: panel.statusLabel(panel.svc.claude)
                badgeFill: panel.statusTone(panel.svc.claude)
                meta: !panel.svc.claude.installed ? "~/.claude not found"
                    : panel.svc.claude.model ? panel.svc.claude.model
                    : panel.svc.claude.lastActiveMs > 0 ? ("Last active " + panel.svc.relativeAgo(panel.svc.claude.lastActiveMs))
                    : "Installed · Ready"

                Row {
                    visible: panel.svc.claude.installed
                    width: parent.width; spacing: 6
                    StatPill {
                        width: Math.floor((parent.width - 6) / 2)
                        label: "TODAY"
                        value: panel.svc.formatTokens(panel.svc.claude.tokensToday)
                        sub: "tokens"
                    }
                    StatPill {
                        width: parent.width - Math.floor((parent.width - 6) / 2) - 6
                        label: "7D TOKENS"
                        value: panel.svc.formatTokens(panel.svc.claude.tokens7d)
                        sub: "last 7 days"
                    }
                }

                Row {
                    visible: panel.svc.claude.installed
                    width: parent.width; spacing: 6
                    StatPill {
                        width: Math.floor((parent.width - 6) / 2)
                        label: "MESSAGES"
                        value: panel.fmtNum(panel.svc.claude.messagesToday)
                        sub: panel.fmtNum(panel.svc.claude.messages7d) + " in 7d"
                    }
                    StatPill {
                        width: parent.width - Math.floor((parent.width - 6) / 2) - 6
                        label: "SESSIONS"
                        value: panel.fmtNum(panel.svc.claude.sessions7d)
                        sub: panel.fmtNum(panel.svc.claude.sessionsTotal) + " total"
                    }
                }

                ProviderDetails {
                    visible: !panel.wide && panel.expandedProvider === "claude" && panel.svc.claude.installed
                    providerId: "claude"
                }
            }

            // ---------- 3. ANTIGRAVITY ----------
            ProviderCard {
                objectName: "aiusage-card-antigravity"
                providerId: "antigravity"
                visible: panel.useAntigravity
                width: cardsGrid.cardW
                name: "Antigravity"
                glyph: "\ue945"
                accentFill: panel.kit.purple
                badge: panel.statusLabel(panel.svc.antigravity)
                badgeFill: panel.statusTone(panel.svc.antigravity)
                meta: !panel.svc.antigravity.installed ? "~/.gemini/antigravity not found"
                    : panel.svc.antigravity.lastActiveMs > 0
                        ? ("Last active " + panel.svc.relativeAgo(panel.svc.antigravity.lastActiveMs))
                        : "Installed · Ready"

                Row {
                    visible: panel.svc.antigravity.installed
                    width: parent.width; spacing: 6
                    StatPill {
                        width: Math.floor((parent.width - 6) / 2)
                        label: "TURNS TODAY"
                        value: panel.fmtNum(panel.svc.antigravity.turnsToday)
                        sub: panel.fmtNum(panel.svc.antigravity.turns7d) + " in 7d"
                    }
                    StatPill {
                        width: parent.width - Math.floor((parent.width - 6) / 2) - 6
                        label: "TOOL CALLS"
                        value: panel.fmtNum(panel.svc.antigravity.toolCallsToday)
                        sub: panel.fmtNum(panel.svc.antigravity.toolCalls7d) + " in 7d"
                    }
                }

                Row {
                    visible: panel.svc.antigravity.installed
                    width: parent.width; spacing: 6
                    StatPill {
                        width: Math.floor((parent.width - 6) / 2)
                        label: "CHATS TODAY"
                        value: panel.fmtNum(panel.svc.antigravity.conversationsToday)
                        sub: panel.fmtNum(panel.svc.antigravity.conversations7d) + " in 7d"
                    }
                    StatPill {
                        width: parent.width - Math.floor((parent.width - 6) / 2) - 6
                        label: "TOTAL CHATS"
                        value: panel.fmtNum(panel.svc.antigravity.conversationsTotal)
                        sub: "All time"
                    }
                }

                ProviderDetails {
                    visible: !panel.wide && panel.expandedProvider === "antigravity" && panel.svc.antigravity.installed
                    providerId: "antigravity"
                }
            }
        }

        // Full-width expandable detail drawer in Dashboard wide mode
        Rectangle {
            objectName: "aiusage-detail-panel"
            visible: panel.wide && panel.svc.enabled && panel.expandedProvider !== ""
            width: parent.width
            height: detailDrawerCol.implicitHeight + 24
            radius: 12
            color: panel.kit.face
            border.width: 2; border.color: panel.kit.ink

            Column {
                id: detailDrawerCol
                x: 14; y: 12
                width: parent.width - 28
                spacing: 10

                RowLayout {
                    width: parent.width
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: (panel.expandedProvider === "codex" ? "Codex"
                            : panel.expandedProvider === "claude" ? "Claude Code"
                            : "Antigravity") + " · Detailed breakdown"
                        font: panel.kit.strongFont; color: panel.kit.text
                    }
                    Raised {
                        objectName: "aiusage-detail-close"
                        look: panel.kit; height: 26; label: "Collapse ▴"; fill: panel.kit.paper
                        onClicked: panel.expandedProvider = ""
                    }
                }

                ProviderDetails {
                    providerId: panel.expandedProvider || "codex"
                }
            }
        }
    }
}
