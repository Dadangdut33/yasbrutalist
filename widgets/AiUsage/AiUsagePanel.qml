pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"
import "../BrutShell/Model.js" as Model

// Shared AI Usage panel used in both the AiUsage bar popup (compact) and the Dashboard AI Usage tab (wide).
Item {
    id: panel

    required property Look kit
    property bool wide: false
    property bool showCodex: true
    property bool showClaude: true
    property bool showAntigravity: true
    property bool showResetTime: true
    signal openSettingsRequested()

    readonly property var svc: Shell.aiUsage
    readonly property var cfg: Model.aiUsageSettings(Shell.state)
    readonly property bool useCodex: showCodex && cfg.codex !== false
    readonly property bool useClaude: showClaude && cfg.claude !== false
    readonly property bool useAntigravity: showAntigravity && cfg.antigravity !== false
    readonly property int activeCards: (useCodex ? 1 : 0) + (useClaude ? 1 : 0) + (useAntigravity ? 1 : 0)

    implicitHeight: mainCol.implicitHeight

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
                    text: qb.wasReset ? "Window refreshed" : ("Resets " + qb.resetText)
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

    component StatPill: Rectangle {
        id: sp
        property string label: ""
        property string value: ""
        property color fill: panel.kit.inset
        height: 44; radius: 8
        color: fill
        border.width: 1.5; border.color: panel.kit.ink
        Column {
            anchors { fill: parent; leftMargin: 8; rightMargin: 8; topMargin: 5; bottomMargin: 4 }
            spacing: 1
            Text {
                width: parent.width; elide: Text.ElideRight
                text: sp.label
                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Bold
                color: panel.kit.secondary
            }
            Text {
                width: parent.width; elide: Text.ElideRight
                text: sp.value
                font.family: "Segoe UI"; font.pixelSize: 13; font.weight: Font.Black
                color: panel.kit.text
            }
        }
    }

    component ProviderCard: Rectangle {
        id: card
        property string name: ""
        property string glyph: "\ue99a"
        property color accentFill: panel.kit.purple
        property string badge: ""
        property color badgeFill: panel.kit.green
        property string meta: ""
        default property alias body: inner.data
        implicitHeight: inner.implicitHeight + 24
        radius: 11
        color: panel.kit.face
        border.width: 2; border.color: panel.kit.ink

        Column {
            id: inner
            x: 12; y: 12
            width: parent.width - 24
            spacing: 10

            RowLayout {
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
                    fill: card.badgeFill
                    label: card.badge
                }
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
                            ? ("Updated " + panel.svc.relativeAgo(panel.svc.checkedAt) + " · " + panel.svc.totals.sessions7d + " sessions (7d)")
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
                value: String(panel.svc.antigravity.turnsToday || 0)
                fill: panel.kit.inset
            }
            StatPill {
                width: parent.width - 3 * Math.floor((parent.width - 24) / 4) - 24
                label: "SESSIONS (7D)"
                value: String(panel.svc.totals.sessions7d || 0)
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
            visible: panel.svc.enabled && panel.activeCards > 0
            width: parent.width
            columns: panel.wide ? Math.min(3, Math.max(1, panel.activeCards)) : 1
            columnSpacing: 10
            rowSpacing: 10
            readonly property int cardW: columns > 1 ? Math.floor((width - (columns - 1) * columnSpacing) / columns) : width

            // ---------- 1. CODEX ----------
            ProviderCard {
                objectName: "aiusage-card-codex"
                visible: panel.useCodex
                width: parent.cardW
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
                    }
                    StatPill {
                        width: parent.width - Math.floor((parent.width - 6) / 2) - 6
                        label: "SESSIONS"
                        value: panel.svc.codex.sessionsToday + " today · " + panel.svc.codex.sessions7d + " (7d)"
                    }
                }
            }

            // ---------- 2. CLAUDE CODE ----------
            ProviderCard {
                objectName: "aiusage-card-claude"
                visible: panel.useClaude
                width: parent.cardW
                name: "Claude Code"
                glyph: "\ue99a"
                accentFill: panel.kit.orange
                badge: panel.statusLabel(panel.svc.claude)
                badgeFill: panel.statusTone(panel.svc.claude)
                meta: !panel.svc.claude.installed ? "~/.claude not found"
                    : panel.svc.claude.model ? panel.svc.claude.model
                    : panel.svc.claude.lastActiveMs > 0 ? ("Last active " + panel.svc.relativeAgo(panel.svc.claude.lastActiveMs))
                    : "Installed · Ready for sessions"

                Row {
                    visible: panel.svc.claude.installed
                    width: parent.width; spacing: 6
                    StatPill {
                        width: Math.floor((parent.width - 6) / 2)
                        label: "TODAY"
                        value: panel.svc.formatTokens(panel.svc.claude.tokensToday)
                    }
                    StatPill {
                        width: parent.width - Math.floor((parent.width - 6) / 2) - 6
                        label: "7D TOKENS"
                        value: panel.svc.formatTokens(panel.svc.claude.tokens7d)
                    }
                }

                Row {
                    visible: panel.svc.claude.installed
                    width: parent.width; spacing: 6
                    StatPill {
                        width: Math.floor((parent.width - 6) / 2)
                        label: "MESSAGES"
                        value: panel.svc.claude.messagesToday + " today · " + panel.svc.claude.messages7d + " (7d)"
                    }
                    StatPill {
                        width: parent.width - Math.floor((parent.width - 6) / 2) - 6
                        label: "SESSIONS"
                        value: panel.svc.claude.sessions7d + " (7d) · " + panel.svc.claude.sessionsTotal + " total"
                    }
                }
            }

            // ---------- 3. ANTIGRAVITY ----------
            ProviderCard {
                objectName: "aiusage-card-antigravity"
                visible: panel.useAntigravity
                width: parent.cardW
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
                        label: "TURNS"
                        value: panel.svc.antigravity.turnsToday + " today · " + panel.svc.antigravity.turns7d + " (7d)"
                    }
                    StatPill {
                        width: parent.width - Math.floor((parent.width - 6) / 2) - 6
                        label: "TOOL CALLS"
                        value: panel.svc.antigravity.toolCallsToday + " today · " + panel.svc.antigravity.toolCalls7d + " (7d)"
                    }
                }

                Row {
                    visible: panel.svc.antigravity.installed
                    width: parent.width; spacing: 6
                    StatPill {
                        width: Math.floor((parent.width - 6) / 2)
                        label: "CHATS (7D)"
                        value: panel.svc.antigravity.conversationsToday + " today · " + panel.svc.antigravity.conversations7d + " (7d)"
                    }
                    StatPill {
                        width: parent.width - Math.floor((parent.width - 6) / 2) - 6
                        label: "TOTAL CHATS"
                        value: String(panel.svc.antigravity.conversationsTotal || 0)
                    }
                }
            }
        }
    }
}
