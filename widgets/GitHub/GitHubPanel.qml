pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"

// Shared GitHub panel used by both the GitHub bar popup (wide: false) and the Dashboard GitHub tab (wide: true).
Item {
    id: panel

    required property Look kit
    property bool wide: false
    signal openSettingsRequested()

    readonly property var svc: Shell.github
    readonly property bool hasUser: !!svc.username

    property int activeTab: 0 // 0=Activity, 1=Repos, 2=PRs & Inbox
    property string hoveredDayText: ""

    implicitHeight: mainCol.implicitHeight

    Column {
        id: mainCol
        width: parent.width
        spacing: 10

        // Header / Profile banner
        RowLayout {
            width: parent.width
            spacing: 8

            Rectangle {
                width: 34; height: 34; radius: 9
                color: panel.kit.green
                border.width: 2; border.color: panel.kit.ink
                Text {
                    anchors.centerIn: parent
                    text: "\ue943"
                    font.family: panel.kit.iconFont.family; font.pixelSize: 16
                    color: Skin.chipText(panel.kit.green)
                }
            }

            Column {
                Layout.fillWidth: true
                spacing: 1
                Row {
                    spacing: 6
                    Text {
                        text: panel.hasUser ? ("@" + (panel.svc.profile.login || panel.svc.username)) : "GitHub"
                        font: panel.kit.titleFont; color: panel.kit.text
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Tag {
                        visible: panel.hasUser
                        look: panel.kit
                        fill: panel.svc.authenticated ? panel.kit.yellow : panel.kit.inset
                        label: panel.svc.authSource === "token" ? "PAT" : panel.svc.authSource === "gh" ? "gh CLI" : "Public"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: panel.svc.loading ? "Syncing with GitHub…"
                        : panel.svc.error ? panel.svc.error
                        : panel.hasUser
                            ? (panel.svc.profile.publicRepos + " repos · ★ " + panel.svc.profile.totalStars + " · " + panel.svc.profile.followers + " followers")
                            : "Contribution board, streaks & activity"
                    font: panel.kit.smallFont
                    color: panel.svc.error ? panel.kit.coral : panel.kit.secondary
                }
            }

            Raised {
                visible: panel.hasUser
                look: panel.kit; height: 30; width: 32
                glyph: "\ue8a7"
                fill: panel.kit.paper
                Accessible.name: "Open GitHub profile"
                onClicked: Qt.openUrlExternally(panel.svc.profile.url || ("https://github.com/" + panel.svc.username))
            }
            Raised {
                objectName: "github-refresh-btn"
                visible: panel.hasUser
                look: panel.kit; height: 30; width: 32
                glyph: "\ue72c"
                fill: panel.kit.paper
                enabled: !panel.svc.loading
                Accessible.name: "Refresh GitHub"
                onClicked: panel.svc.refresh(true)
            }
            Raised {
                objectName: "github-settings-btn"
                look: panel.kit; height: 30; width: 32
                glyph: "\ue713"
                fill: panel.kit.paper
                Accessible.name: "GitHub settings"
                onClicked: panel.openSettingsRequested()
            }
        }

        // Unconfigured prompt
        Rectangle {
            visible: !panel.hasUser
            width: parent.width
            height: emptyCol.implicitHeight + 24
            radius: 10
            color: panel.kit.inset
            border.width: 2; border.color: panel.kit.ink

            Column {
                id: emptyCol
                x: 12; y: 12; width: parent.width - 24; spacing: 8
                Text {
                    text: "Connect your GitHub profile"
                    font: panel.kit.strongFont; color: panel.kit.text
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: "Works immediately with just a public username. Add an optional local token or sign in with gh CLI for PRs & unread notifications."
                    font: panel.kit.smallFont; color: panel.kit.secondary
                }
                Raised {
                    look: panel.kit; height: 32
                    label: "Configure in Settings → GitHub"
                    fill: panel.kit.yellow
                    onClicked: panel.openSettingsRequested()
                }
            }
        }

        // Bold Stat Slabs (3 in popup, 4 in wide Dashboard)
        Row {
            id: statRow
            visible: panel.hasUser
            width: parent.width
            spacing: 8
            readonly property var cards: panel.wide
                ? [
                    { label: "STREAK", value: panel.svc.currentStreak + "d", sub: "Best " + panel.svc.longestStreak + "d", fill: panel.kit.yellow },
                    { label: "TODAY", value: "+" + panel.svc.todayCount, sub: "contributions", fill: panel.kit.green },
                    { label: "THIS WEEK", value: "+" + panel.svc.weekCount, sub: "last 7 days", fill: panel.kit.teal },
                    { label: "YEAR", value: String(panel.svc.totalYear), sub: "total", fill: panel.kit.sky }
                ]
                : [
                    { label: "STREAK", value: panel.svc.currentStreak + "d", sub: "Best " + panel.svc.longestStreak + "d", fill: panel.kit.yellow },
                    { label: "TODAY", value: "+" + panel.svc.todayCount, sub: panel.svc.weekCount + " this wk", fill: panel.kit.green },
                    { label: "YEAR", value: String(panel.svc.totalYear), sub: "contributions", fill: panel.kit.sky }
                ]
            Repeater {
                model: statRow.cards
                delegate: Rectangle {
                    id: slabCard
                    required property var modelData
                    readonly property int count: statRow.cards.length
                    width: Math.floor((statRow.width - 8 * (count - 1)) / count)
                    height: 60; radius: 10
                    color: modelData.fill
                    border.width: 2; border.color: panel.kit.ink
                    readonly property color onTone: Skin.chipText(modelData.fill)
                    Column {
                        anchors { fill: parent; margins: 8 }
                        spacing: 0
                        Text {
                            text: slabCard.modelData.label
                            font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                            color: slabCard.onTone; opacity: 0.78
                        }
                        Text {
                            text: slabCard.modelData.value
                            font.family: "Segoe UI"; font.pixelSize: 18; font.weight: Font.Black
                            color: slabCard.onTone
                        }
                        Text {
                            text: slabCard.modelData.sub
                            font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.DemiBold
                            color: slabCard.onTone; opacity: 0.82
                            elide: Text.ElideRight; width: parent.width
                        }
                    }
                }
            }
        }

        // Content container: 2 columns in wide Dashboard, stacked column in Bar popup
        Grid {
            visible: panel.hasUser
            width: parent.width
            columns: panel.wide ? 2 : 1
            columnSpacing: 12
            rowSpacing: 10

            // Left / Top: 16-Week Neo-Brutalist Contribution Heatmap
            Rectangle {
                width: panel.wide ? Math.floor((parent.width - 12) * 0.56) : parent.width
                height: heatCol.implicitHeight + 20
                radius: 10
                color: panel.kit.face
                border.width: 2; border.color: panel.kit.ink

                Column {
                    id: heatCol
                    x: 10; y: 10; width: parent.width - 20
                    spacing: 8

                    Item {
                        width: parent.width; height: 18
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: panel.hoveredDayText || "LAST 16 WEEKS"
                            font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                            color: panel.hoveredDayText ? panel.kit.text : panel.kit.secondary
                        }
                        Row {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 3
                            Text { text: "Less"; font.family: "Segoe UI"; font.pixelSize: 9; color: panel.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                            Repeater {
                                model: [0, 1, 2, 3, 4]
                                delegate: Rectangle {
                                    required property int modelData
                                    width: 9; height: 9; radius: 2
                                    color: panel.svc.levelColor(modelData, panel.kit)
                                    border.width: 1; border.color: panel.kit.ink
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            Text { text: "More"; font.family: "Segoe UI"; font.pixelSize: 9; color: panel.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }

                    // 16 columns x 7 rows (flow TopToBottom so columns are calendar weeks)
                    Grid {
                        id: ghHeatGrid
                        width: parent.width
                        rows: 7
                        flow: Grid.TopToBottom
                        columnSpacing: 4
                        rowSpacing: 4
                        readonly property int cellSize: Math.max(12, Math.floor((width - 15 * 4) / 16))
                        Repeater {
                            model: panel.svc.days.length ? panel.svc.days : 112
                            delegate: Rectangle {
                                id: cell
                                required property var modelData
                                readonly property bool hasObj: typeof modelData === "object" && modelData !== null
                                readonly property int lv: hasObj ? (Number(modelData.level) || 0) : 0
                                readonly property int cnt: hasObj ? (Number(modelData.count) || 0) : 0
                                readonly property string dt: hasObj ? String(modelData.date || "") : ""
                                width: ghHeatGrid.cellSize
                                height: ghHeatGrid.cellSize
                                radius: 3
                                color: panel.svc.levelColor(lv, panel.kit)
                                border.width: cellHover.hovered ? 2 : 1
                                border.color: panel.kit.ink
                                HoverHandler {
                                    id: cellHover
                                    onHoveredChanged: {
                                        if (hovered && cell.dt)
                                            panel.hoveredDayText = cell.cnt + (cell.cnt === 1 ? " contribution" : " contributions") + " on " + cell.dt
                                        else if (!hovered && panel.hoveredDayText.endsWith(cell.dt))
                                            panel.hoveredDayText = ""
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Right / Bottom: Activity | Repos | PRs & Inbox feed
            Column {
                width: panel.wide ? (parent.width - Math.floor((parent.width - 12) * 0.56) - 12) : parent.width
                spacing: 8

                Row {
                    id: tabBar
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: [
                            { label: "Activity" },
                            { label: "Repos" },
                            { label: panel.svc.unreadCount > 0 ? ("Inbox (" + panel.svc.unreadCount + ")") : "PRs & Inbox" }
                        ]
                        delegate: Raised {
                            required property var modelData
                            required property int index
                            look: panel.kit
                            height: 28
                            width: Math.floor((tabBar.width - 12) / 3)
                            label: modelData.label
                            fill: panel.activeTab === index ? panel.kit.yellow : panel.kit.paper
                            onClicked: panel.activeTab = index
                        }
                    }
                }

                Flickable {
                    width: parent.width
                    height: panel.wide ? 196 : 158
                    contentHeight: feedCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: BrutScrollBar { look: panel.kit }

                    Column {
                        id: feedCol
                        width: parent.width - 6
                        spacing: 6

                        // Tab 0: Recent Activity
                        Repeater {
                            model: panel.activeTab === 0 ? panel.svc.activity : []
                            delegate: AbstractButton {
                                id: actBtn
                                required property var modelData
                                width: feedCol.width
                                height: 42
                                onClicked: if (modelData.url) Qt.openUrlExternally(modelData.url)
                                background: Rectangle {
                                    radius: 8
                                    color: actBtn.hovered ? panel.kit.highlight : panel.kit.inset
                                    border.width: 1.5; border.color: panel.kit.ink
                                }
                                contentItem: Column {
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 10; topMargin: 5; bottomMargin: 5 }
                                    spacing: 1
                                    RowLayout {
                                        width: parent.width
                                        Text {
                                            Layout.fillWidth: true; elide: Text.ElideRight
                                            text: actBtn.modelData.repo || ""
                                            font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                                            color: panel.kit.text
                                        }
                                        Text {
                                            text: panel.svc.relativeAgo(actBtn.modelData.createdAt)
                                            font.family: "Segoe UI"; font.pixelSize: 10; color: panel.kit.secondary
                                        }
                                    }
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: actBtn.modelData.summary || ""
                                        font.family: "Segoe UI"; font.pixelSize: 11; color: panel.kit.secondary
                                    }
                                }
                            }
                        }

                        // Tab 1: Top / Recent Repos
                        Repeater {
                            model: panel.activeTab === 1 ? panel.svc.repos : []
                            delegate: AbstractButton {
                                id: repoBtn
                                required property var modelData
                                width: feedCol.width
                                height: 40
                                onClicked: if (modelData.url) Qt.openUrlExternally(modelData.url)
                                background: Rectangle {
                                    radius: 8
                                    color: repoBtn.hovered ? panel.kit.highlight : panel.kit.inset
                                    border.width: 1.5; border.color: panel.kit.ink
                                }
                                contentItem: RowLayout {
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                    spacing: 8
                                    Column {
                                        Layout.fillWidth: true; spacing: 1
                                        Text {
                                            width: parent.width; elide: Text.ElideRight
                                            text: repoBtn.modelData.name || ""
                                            font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                                            color: panel.kit.text
                                        }
                                        Text {
                                            text: (repoBtn.modelData.language || "Repository") + " · " + panel.svc.relativeAgo(repoBtn.modelData.updatedAt)
                                            font.family: "Segoe UI"; font.pixelSize: 10; color: panel.kit.secondary
                                        }
                                    }
                                    Tag {
                                        look: panel.kit; fill: panel.kit.yellow
                                        label: "★ " + (repoBtn.modelData.stars || 0)
                                    }
                                }
                            }
                        }

                        // Tab 2: PRs & Inbox
                        Text {
                            visible: panel.activeTab === 2 && !panel.svc.authenticated
                            width: feedCol.width; wrapMode: Text.WordWrap
                            text: "Sign in with gh CLI or add a local GitHub token in Settings → GitHub to view open PRs and unread notifications."
                            font: panel.kit.smallFont; color: panel.kit.secondary
                        }
                        Repeater {
                            model: panel.activeTab === 2 && panel.svc.authenticated
                                ? panel.svc.notifications.concat(panel.svc.pullRequests)
                                : []
                            delegate: AbstractButton {
                                id: prBtn
                                required property var modelData
                                width: feedCol.width
                                height: 42
                                onClicked: if (modelData.url) Qt.openUrlExternally(modelData.url)
                                background: Rectangle {
                                    radius: 8
                                    color: prBtn.hovered ? panel.kit.highlight : panel.kit.inset
                                    border.width: 1.5; border.color: panel.kit.ink
                                }
                                contentItem: Column {
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 10; topMargin: 5; bottomMargin: 5 }
                                    spacing: 1
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: prBtn.modelData.title || ""
                                        font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                                        color: panel.kit.text
                                    }
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: (prBtn.modelData.repo || "") + (prBtn.modelData.reason ? (" · " + prBtn.modelData.reason) : prBtn.modelData.number ? (" · #" + prBtn.modelData.number) : "")
                                        font.family: "Segoe UI"; font.pixelSize: 10; color: panel.kit.secondary
                                    }
                                }
                            }
                        }

                        Text {
                            visible: (panel.activeTab === 0 && panel.svc.activity.length === 0)
                                || (panel.activeTab === 1 && panel.svc.repos.length === 0)
                                || (panel.activeTab === 2 && panel.svc.authenticated && panel.svc.notifications.length === 0 && panel.svc.pullRequests.length === 0)
                            width: feedCol.width
                            text: panel.svc.loading ? "Loading…" : "Nothing to show right now."
                            font: panel.kit.smallFont; color: panel.kit.secondary
                        }
                    }
                }
            }
        }
    }
}
