pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import "../BrutKit"
import "../BrutSkin"
import "Model.js" as Model

Column {
    id: page
    required property var win
    required property Look kit

    readonly property var cfg: Model.githubSettings(win.draft)
    readonly property var svc: Shell.github
    property string tokenStatus: ""

    spacing: 16

    Component.onCompleted: svc.probeAuth()

    function updateCfg(patch) {
        win.setValue(win.draft, "github", Object.assign({}, cfg, patch))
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

    // 1. Account & Sync
    CardBox {
        objectName: "github-settings-card"
        heading: "GitHub profile & sync"
        subtitle: "Powers both the GitHub bar widget and GitHub desktop contribution board. Works out-of-the-box with any public username."

        Column {
            width: parent.width; spacing: 6
            Text { text: "GitHub username"; font: page.kit.strongFont; color: page.kit.text }
            Row {
                width: parent.width; spacing: 10
                BrutField {
                    id: userField
                    objectName: "github-username-field"
                    look: page.kit
                    width: Math.min(280, parent.width - 150)
                    placeholderText: "e.g. Dadangdut33"
                    text: page.cfg.username
                    onTextEdited: page.updateCfg({ username: text.trim().replace(/^@+/, "") })
                }
                Raised {
                    objectName: "github-test-btn"
                    look: page.kit; height: 36
                    label: page.svc.loading ? "Fetching…" : "Test & fetch"
                    fill: page.kit.green
                    enabled: !page.svc.loading && userField.text.trim() !== ""
                    onClicked: page.svc.refresh(true, userField.text.trim())
                }
            }
        }

        Column {
            width: parent.width; spacing: 6
            Text { text: "Auto-refresh interval"; font: page.kit.strongFont; color: page.kit.text }
            Row {
                spacing: 8
                Repeater {
                    model: [10, 15, 30, 60]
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

        // Live fetched summary banner
        Rectangle {
            visible: page.svc.fetchedAt > 0 || page.svc.error !== ""
            width: parent.width
            height: statusRow.implicitHeight + 20
            radius: 10
            color: page.svc.error ? page.kit.coral : page.kit.inset
            border.width: 2; border.color: page.kit.ink

            Column {
                id: statusRow
                x: 12; y: 10; width: parent.width - 24; spacing: 4
                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: page.svc.error
                        ? page.svc.error
                        : ("@" + (page.svc.profile.login || page.cfg.username)
                            + "  ·  " + page.svc.currentStreak + "d streak  ·  +" + page.svc.todayCount + " today  ·  "
                            + page.svc.totalYear + " this year  ·  ★ " + page.svc.profile.totalStars)
                    font: page.kit.strongFont
                    color: page.svc.error ? page.kit.onFill : page.kit.text
                }
                Text {
                    visible: !page.svc.error
                    text: "Mode: " + (page.svc.authSource === "token" ? "Local PAT" : page.svc.authSource === "gh" ? "gh CLI" : "Public (zero-auth)")
                        + "  ·  Updated " + page.svc.relativeAgo(page.svc.fetchedAt)
                    font: page.kit.smallFont; color: page.kit.secondary
                }
            }
        }
    }

    // 2. Optional Auth (gh CLI & local PAT)
    CardBox {
        heading: "Optional authentication (PRs, Notifications & Private graph)"
        subtitle: "Unlocks unread notifications, open PRs, and private contributions. Tokens stay strictly in local AppData and are never written to config.yaml."

        Row {
            width: parent.width; spacing: 12
            Column {
                width: parent.width - 66; spacing: 2
                Row {
                    spacing: 8
                    Text { text: "Use GitHub CLI (gh) authentication"; font: page.kit.strongFont; color: page.kit.text }
                    Tag {
                        look: page.kit
                        fill: page.svc.ghAuthenticated ? page.kit.green : page.kit.inset
                        label: page.svc.ghAuthenticated ? "Signed in" : page.svc.ghInstalled ? "Installed (signed out)" : "Not installed"
                    }
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "Automatically reads your token from `gh auth token` when signed in."
                    font: page.kit.smallFont; color: page.kit.secondary
                }
            }
            BrutSwitch {
                objectName: "github-use-gh"
                look: page.kit
                anchors.verticalCenter: parent.verticalCenter
                checked: page.cfg.useGhCli
                onClicked: page.updateCfg({ useGhCli: !checked })
            }
        }

        Column {
            width: parent.width; spacing: 6
            Row {
                spacing: 8
                Text { text: "Local Personal Access Token (optional)"; font: page.kit.strongFont; color: page.kit.text }
                Tag {
                    look: page.kit
                    fill: page.svc.hasTokenFile ? page.kit.green : page.kit.inset
                    label: page.svc.hasTokenFile ? "Token saved locally" : "None"
                }
            }
            Row {
                width: parent.width; spacing: 8
                BrutField {
                    id: patField
                    look: page.kit
                    width: Math.min(280, parent.width - 180)
                    echoMode: TextInput.Password
                    placeholderText: page.svc.hasTokenFile ? "•••••••• (enter new token to replace)" : "ghp_... or github_pat_..."
                }
                Raised {
                    look: page.kit; height: 36
                    label: "Save token"
                    fill: page.kit.yellow
                    enabled: patField.text.trim().length > 0
                    onClicked: {
                        if (page.svc.saveToken(patField.text)) {
                            patField.text = ""
                            page.tokenStatus = "Saved token locally to AppData (not in config.yaml)."
                        }
                    }
                }
                Raised {
                    visible: page.svc.hasTokenFile
                    look: page.kit; height: 36
                    label: "Clear"
                    fill: page.kit.coral
                    onClicked: {
                        page.svc.clearToken()
                        page.tokenStatus = "Removed local token."
                    }
                }
            }
            Text {
                visible: page.tokenStatus !== ""
                text: page.tokenStatus
                font: page.kit.smallFont; color: page.kit.secondary
            }
        }
    }
}
