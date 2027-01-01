pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import Yasb
import Yasb.Bar
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "../../shell/BrutShell/Model.js" as Model

// Neo-brutalist centralized AI Usage bar widget (Codex, Claude Code, Antigravity).
Item {
    id: root
    required property BarBase bar

    readonly property QtObject settings: QtObject {
        property string viewMode: "bars" // "bars", "summary", "compact", "icon"
        property bool showCodex: true
        property bool showClaude: true
        property bool showAntigravity: true
        property bool showResetTime: true
        property int iconSize: 15
        property color textColor: root.kit.text
    }

    readonly property Look kit: Look {
        theme: root.bar.theme
        titleFont.family: "Segoe UI"; titleFont.weight: Font.Bold
        strongFont.family: "Segoe UI"; strongFont.pixelSize: 14
        smallFont.family: "Segoe UI"; smallFont.pixelSize: 12
    }
    readonly property var svc: Shell.aiUsage
    readonly property var cfg: Model.aiUsageSettings(Shell.state)
    readonly property bool useCodex: settings.showCodex && cfg.codex !== false
    readonly property bool useClaude: settings.showClaude && cfg.claude !== false
    readonly property bool useAntigravity: settings.showAntigravity && cfg.antigravity !== false
    readonly property string heading: "AI Usage"
    readonly property alias popupOpen: popup.visible
    readonly property int peakCodexPct: {
        const p = svc.codexPrimaryPct
        const s = svc.codexSecondaryPct
        if (p < 0 && s < 0) return -1
        return Math.round(Math.max(p, s))
    }
    readonly property string compactLabel: {
        if (useCodex && peakCodexPct >= 0) return peakCodexPct + "%"
        if (useAntigravity && svc.antigravity.turnsToday > 0) return svc.antigravity.turnsToday + "t"
        if (useClaude && svc.claude.tokensToday > 0) return svc.formatTokens(svc.claude.tokensToday)
        return "AI"
    }

    implicitWidth: root.bar.vertical ? Math.max(24, vertCol.implicitWidth + 4) : (horizRow.implicitWidth + 8)
    implicitHeight: root.bar.vertical ? (vertCol.implicitHeight + 6) : Math.max(24, horizRow.implicitHeight + 4)

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "AI Usage " + compactLabel
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()
    Component.onDestruction: popup.hide()

    function togglePopup() {
        if (popup.visible) { popup.close(); return }
        svc.refresh(false)
        Shell.placePopup(popup, root, bar, "center")
        popup.open()
    }

    // Horizontal bar chip
    Row {
        id: horizRow
        visible: !root.bar.vertical
        anchors.centerIn: parent
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "\ue99a"
            font.family: root.kit.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }

        // "bars" mode: compact Codex quota bar + Antigravity/Claude counters
        Row {
            visible: root.settings.viewMode === "bars"
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Row {
                visible: root.useCodex && root.svc.codex.installed
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "CDX"
                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                    color: root.settings.textColor
                }
                Rectangle {
                    visible: root.peakCodexPct >= 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30; height: 8; radius: 4
                    color: root.kit.inset
                    border.width: 1; border.color: root.kit.ink
                    clip: true
                    Rectangle {
                        height: parent.height
                        width: Math.max(root.peakCodexPct > 0 ? 4 : 0, Math.round(parent.width * Math.min(100, root.peakCodexPct) / 100))
                        color: root.svc.quotaTone(root.peakCodexPct, root.kit)
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.peakCodexPct >= 0 ? (root.peakCodexPct + "%") : root.svc.formatTokens(root.svc.codex.tokens7d)
                    font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                    color: root.settings.textColor
                }
            }

            Row {
                visible: root.useAntigravity && root.svc.antigravity.installed
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "AGY"
                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                    color: root.settings.textColor; opacity: 0.78
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String(root.svc.antigravity.turnsToday || root.svc.antigravity.turns7d || 0)
                    font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                    color: root.settings.textColor
                }
            }

            Row {
                visible: root.useClaude && root.svc.claude.installed && (root.svc.claude.tokens7d > 0 || (!root.useCodex && !root.useAntigravity))
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "CLD"
                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                    color: root.settings.textColor; opacity: 0.78
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.svc.formatTokens(root.svc.claude.tokensToday || root.svc.claude.tokens7d)
                    font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                    color: root.settings.textColor
                }
            }
        }

        Text {
            visible: root.settings.viewMode === "summary"
            anchors.verticalCenter: parent.verticalCenter
            text: ((root.useCodex && root.peakCodexPct >= 0 ? ("CDX " + root.peakCodexPct + "%") : "")
                + ((root.useCodex && root.peakCodexPct >= 0 && root.useAntigravity && root.svc.antigravity.turnsToday > 0) ? " · " : "")
                + (root.useAntigravity && root.svc.antigravity.turnsToday > 0 ? ("AGY " + root.svc.antigravity.turnsToday) : ""))
                || "AI"
            font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
            color: root.settings.textColor
        }

        Text {
            visible: root.settings.viewMode === "compact"
            anchors.verticalCenter: parent.verticalCenter
            text: root.compactLabel
            font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
            color: root.settings.textColor
        }
    }

    // Vertical bar chip
    Column {
        id: vertCol
        visible: root.bar.vertical
        anchors.centerIn: parent
        spacing: 2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "\ue99a"
            font.family: root.kit.iconFont.family
            font.pixelSize: Math.min(root.settings.iconSize, 16)
            color: root.settings.textColor
        }

        Text {
            visible: root.settings.viewMode !== "icon"
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.compactLabel
            font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
            color: root.settings.textColor
        }

        Rectangle {
            visible: root.settings.viewMode === "bars" && root.peakCodexPct >= 0
            anchors.horizontalCenter: parent.horizontalCenter
            width: 20; height: 4; radius: 2
            color: root.kit.inset
            border.width: 1; border.color: root.kit.ink
            clip: true
            Rectangle {
                height: parent.height
                width: Math.max(2, Math.round(parent.width * Math.min(100, root.peakCodexPct) / 100))
                color: root.svc.quotaTone(root.peakCodexPct, root.kit)
            }
        }
    }

    MouseArea {
        objectName: "aiusage-hit"
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) root.svc.refresh(true)
            else root.togglePopup()
        }
    }

    MotionPopup {
        id: popup
        objectName: "aiusage-popup"
        title: root.heading
        anchor: root
        theme: root.bar.theme
        backdropItem: card.backdropTarget
        width: 368 + (Skin.popupConnected ? 0 : root.kit.shadow)
        height: card.implicitHeight + (Skin.popupConnected ? 0 : root.kit.shadow)
        onHeightChanged: if (visible) Shell.placePopup(popup, root, root.bar, "center")

        Card {
            id: card
            width: popup.width - (Skin.popupConnected ? 0 : root.kit.shadow)
            look: root.kit
            attachEdge: root.bar.edge

            AiUsagePanel {
                width: parent.width
                kit: root.kit
                wide: false
                showCodex: root.settings.showCodex
                showClaude: root.settings.showClaude
                showAntigravity: root.settings.showAntigravity
                showResetTime: root.settings.showResetTime
                onOpenSettingsRequested: {
                    popup.close()
                    Shell.openSettingsPage(24)
                }
            }
        }
    }
}
