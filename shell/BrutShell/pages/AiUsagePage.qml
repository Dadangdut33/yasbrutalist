pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Controls.Basic
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

Column {
    id: page
    required property var win
    required property Look kit

    readonly property var cfg: Model.aiUsageSettings(win.draft)
    readonly property var svc: Shell.aiUsage

    spacing: 16

    function updateCfg(patch) {
        win.setValue(win.draft, "aiUsage", Object.assign({}, cfg, patch))
    }

    component CardBox: Rectangle {
        id: box
        default property alias content: inner.data
        property string heading: ""
        property string subtitle: ""
        width: page.width
        implicitHeight: inner.implicitHeight + 34
        color: page.kit.face
        border.color: page.kit.ink
        border.width: 2
        radius: 14
        Column {
            id: inner
            x: 20; y: 16
            width: parent.width - 40
            spacing: 12
            Column {
                visible: box.heading !== ""
                width: parent.width; spacing: 2
                Text { text: box.heading; font: page.kit.titleFont; color: page.kit.text }
                Text { visible: box.subtitle !== ""; width: parent.width; wrapMode: Text.WordWrap; text: box.subtitle; font: page.kit.smallFont; color: page.kit.secondary }
            }
        }
    }

    // Privacy & status hero card
    CardBox {
        objectName: "aiusage-settings-card"
        heading: "Centralized AI Usage"
        subtitle: "Tracks Codex, Claude Code, and Antigravity strictly from local session logs on this PC. Nothing is uploaded or shared."

        Row {
            width: parent.width; spacing: 12
            Column {
                width: parent.width - 66; spacing: 2
                Text { text: "Enable AI usage monitoring"; font: page.kit.strongFont; color: page.kit.text }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "Powers both the AI Usage bar widget and the AI Usage tab in Dashboard."
                    font: page.kit.smallFont; color: page.kit.secondary
                }
            }
            BrutSwitch {
                objectName: "aiusage-enabled-switch"
                look: page.kit
                anchors.verticalCenter: parent.verticalCenter
                checked: page.cfg.enabled
                onClicked: page.updateCfg({ enabled: !checked })
            }
        }

        Column {
            width: parent.width; spacing: 6
            Text { text: "Background refresh interval"; font: page.kit.strongFont; color: page.kit.text }
            Row {
                spacing: 8
                Repeater {
                    model: [1, 2, 5, 10, 15, 30]
                    delegate: Raised {
                        required property int modelData
                        look: page.kit; height: 30
                        label: modelData + " min"
                        fill: page.cfg.refreshMinutes === modelData ? page.kit.yellow : page.kit.paper
                        onClicked: page.updateCfg({ refreshMinutes: modelData })
                    }
                }
            }
        }

        Row {
            spacing: 10
            Raised {
                objectName: "aiusage-settings-refresh"
                look: page.kit; height: 34
                label: page.svc.scanning ? "Scanning…" : "Scan local logs now"
                fill: page.kit.green
                enabled: !page.svc.scanning
                onClicked: page.svc.refresh(true)
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: page.svc.checkedAt > 0
                    ? ("Last scan: " + page.svc.relativeAgo(page.svc.checkedAt) + " (" + page.svc.scanMs + " ms)")
                    : "Not scanned yet"
                font: page.kit.smallFont; color: page.kit.secondary
            }
        }
    }

    // Providers card
    CardBox {
        heading: "Providers & local data paths"
        subtitle: "Choose which AI tools appear in the AI Usage bar widget and Dashboard tab."

        Repeater {
            model: [
                {
                    key: "codex",
                    name: "Codex",
                    glyph: "\ue943",
                    tone: page.kit.green,
                    data: page.svc.codex,
                    detail: page.svc.codex.installed
                        ? ((page.svc.codexPrimaryPct >= 0 ? ("5h: " + Math.round(page.svc.codexPrimaryPct) + "% · 7d: " + Math.round(page.svc.codexSecondaryPct) + "% · ") : "")
                            + page.svc.formatTokens(page.svc.codex.tokens7d) + " tokens (7d) · " + page.svc.codex.sessionsTotal + " sessions")
                        : "Not detected (~/.codex)"
                },
                {
                    key: "claude",
                    name: "Claude Code",
                    glyph: "\ue99a",
                    tone: page.kit.orange,
                    data: page.svc.claude,
                    detail: page.svc.claude.installed
                        ? (page.svc.formatTokens(page.svc.claude.tokens7d) + " tokens (7d) · " + page.svc.claude.sessionsTotal + " sessions")
                        : "Not detected (~/.claude)"
                },
                {
                    key: "antigravity",
                    name: "Antigravity",
                    glyph: "\ue945",
                    tone: page.kit.purple,
                    data: page.svc.antigravity,
                    detail: page.svc.antigravity.installed
                        ? (page.svc.antigravity.turnsToday + " turns today · " + page.svc.antigravity.turns7d + " (7d) · " + page.svc.antigravity.conversationsTotal + " chats")
                        : "Not detected (~/.gemini/antigravity)"
                }
            ]
            delegate: Rectangle {
                id: provRow
                required property var modelData
                width: parent.width
                height: provCol.implicitHeight + 22
                radius: 10
                color: page.kit.inset
                border.width: 2; border.color: page.kit.ink

                Row {
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 80
                    spacing: 12

                    Rectangle {
                        width: 34; height: 34; radius: 8
                        anchors.verticalCenter: parent.verticalCenter
                        color: provRow.modelData.tone
                        border.width: 2; border.color: page.kit.ink
                        Text {
                            anchors.centerIn: parent
                            text: provRow.modelData.glyph
                            font.family: page.kit.iconFont.family; font.pixelSize: 15
                            color: Skin.chipText(provRow.modelData.tone)
                        }
                    }

                    Column {
                        id: provCol
                        width: parent.width - 48
                        spacing: 2
                        Row {
                            spacing: 8
                            Text { text: provRow.modelData.name; font: page.kit.strongFont; color: page.kit.text }
                            Tag {
                                look: page.kit
                                fill: provRow.modelData.data?.installed ? page.kit.green : page.kit.paper
                                label: provRow.modelData.data?.installed ? "Detected" : "Not found"
                            }
                        }
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: provRow.modelData.detail
                            font: page.kit.smallFont; color: page.kit.secondary
                        }
                        Text {
                            visible: !!provRow.modelData.data?.sourcePath
                            width: parent.width; elide: Text.ElideMiddle
                            text: provRow.modelData.data?.sourcePath ?? ""
                            font.family: "Cascadia Mono"; font.pixelSize: 11; color: page.kit.secondary
                        }
                    }
                }

                BrutSwitch {
                    objectName: "aiusage-toggle-" + provRow.modelData.key
                    look: page.kit
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    checked: page.cfg[provRow.modelData.key] !== false
                    onClicked: {
                        const patch = {}
                        patch[provRow.modelData.key] = !checked
                        page.updateCfg(patch)
                    }
                }
            }
        }
    }
}
