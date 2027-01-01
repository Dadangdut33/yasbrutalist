pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"
import "../BrutShell/Model.js" as Model

// Neo-brutalist GitHub bar widget:
// - Modes: streak, today, 7-day pixel sparkline, notifications, or icon
// - Popup: profile banner, streak/today/year stat slabs, 16-week interactive contribution heatmap,
//          Activity / Repos / PRs & Inbox tabs, and quick inline setup if unconfigured.
Item {
    id: root
    required property BarBase bar

    readonly property QtObject settings: QtObject {
        property string viewMode: "streak" // "streak", "today", "sparkline", "notifications", "icon"
        property bool showLabel: true
        property int iconSize: 15
        property color textColor: root.kit.text
    }

    readonly property Look kit: Look {
        theme: root.bar.theme
        titleFont.family: "Segoe UI"; titleFont.weight: Font.Bold
        strongFont.family: "Segoe UI"; strongFont.pixelSize: 14
        smallFont.family: "Segoe UI"; smallFont.pixelSize: 12
    }
    readonly property var svc: Shell.github
    readonly property string heading: "GitHub"
    readonly property alias popupOpen: popup.visible
    readonly property bool hasUser: !!svc.username

    property int activeTab: 0 // 0=Activity, 1=Repos, 2=PRs & Inbox
    property string hoveredDayText: ""

    readonly property string barReadout: {
        if (!hasUser) return "Setup"
        if (settings.viewMode === "today") return "+" + svc.todayCount
        if (settings.viewMode === "notifications") return svc.authenticated ? String(svc.unreadCount) : (svc.currentStreak + "d")
        return svc.currentStreak + "d" + (settings.showLabel && !root.bar.vertical && svc.todayCount > 0 ? (" · +" + svc.todayCount) : "")
    }

    implicitWidth: root.bar.vertical ? Math.max(24, vertCol.implicitWidth + 4) : (horizRow.implicitWidth + 8)
    implicitHeight: root.bar.vertical ? (vertCol.implicitHeight + 6) : Math.max(24, horizRow.implicitHeight + 4)

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "GitHub " + barReadout
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()
    Component.onDestruction: popup.hide()

    function togglePopup() {
        if (popup.visible) { popup.close(); return }
        if (svc.username) svc.refresh(false)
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
            text: "\ue943"
            font.family: root.kit.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }

        // 7-day neo-brutalist contribution pixel strip right on the bar!
        Row {
            visible: root.settings.viewMode === "sparkline" && root.hasUser
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Repeater {
                model: root.svc.recent7.length ? root.svc.recent7 : [0, 0, 0, 0, 0, 0, 0]
                delegate: Rectangle {
                    required property var modelData
                    readonly property int lv: typeof modelData === "object" ? (Number(modelData.level) || 0) : 0
                    width: 8; height: 8; radius: 2
                    color: root.svc.levelColor(lv, root.kit)
                    border.width: 1; border.color: root.kit.ink
                }
            }
        }

        Text {
            visible: root.settings.viewMode !== "icon" && (root.settings.viewMode !== "sparkline" || root.settings.showLabel || !root.hasUser)
            anchors.verticalCenter: parent.verticalCenter
            text: root.settings.viewMode === "sparkline" && root.hasUser
                ? ("+" + root.svc.weekCount)
                : root.barReadout
            font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
            color: root.settings.textColor
        }

        // Unread notification dot when authenticated and unread > 0
        Rectangle {
            visible: root.svc.unreadCount > 0 && root.settings.viewMode !== "notifications"
            anchors.verticalCenter: parent.verticalCenter
            width: 7; height: 7; radius: 3.5
            color: root.kit.coral
            border.width: 1; border.color: root.kit.ink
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
            text: "\ue943"
            font.family: root.kit.iconFont.family
            font.pixelSize: Math.min(root.settings.iconSize, 16)
            color: root.settings.textColor
        }

        // Mini 4-square pixel strip on vertical bar when in sparkline mode
        Row {
            visible: root.settings.viewMode === "sparkline" && root.hasUser
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 1
            Repeater {
                model: root.svc.recent7.length ? root.svc.recent7.slice(-4) : [0, 0, 0, 0]
                delegate: Rectangle {
                    required property var modelData
                    readonly property int lv: typeof modelData === "object" ? (Number(modelData.level) || 0) : 0
                    width: 5; height: 5; radius: 1
                    color: root.svc.levelColor(lv, root.kit)
                    border.width: 1; border.color: root.kit.ink
                }
            }
        }

        Text {
            visible: root.settings.viewMode !== "icon" && root.settings.viewMode !== "sparkline"
            anchors.horizontalCenter: parent.horizontalCenter
            text: !root.hasUser ? "GH"
                : root.settings.viewMode === "today" ? ("+" + root.svc.todayCount)
                : root.settings.viewMode === "notifications" && root.svc.authenticated ? String(root.svc.unreadCount)
                : (root.svc.currentStreak + "d")
            font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
            color: root.settings.textColor
        }
    }

    MouseArea {
        objectName: "github-hit"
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
        objectName: "github-popup"
        title: root.heading
        anchor: root
        theme: root.bar.theme
        backdropItem: ghCard.backdropTarget
        width: 404 + (Skin.popupConnected ? 0 : root.kit.shadow)
        height: ghCard.implicitHeight + (Skin.popupConnected ? 0 : root.kit.shadow)
        onHeightChanged: if (visible) Shell.placePopup(popup, root, root.bar, "center")

        Card {
            id: ghCard
            width: popup.width - (Skin.popupConnected ? 0 : root.kit.shadow)
            look: root.kit
            attachEdge: root.bar.edge

            Column {
                width: parent.width
                spacing: 10

                // Header / Profile banner
                RowLayout {
                    width: parent.width
                    spacing: 8

                    Rectangle {
                        width: 34; height: 34; radius: 9
                        color: root.kit.green
                        border.width: 2; border.color: root.kit.ink
                        Text {
                            anchors.centerIn: parent
                            text: "\ue943"
                            font.family: root.kit.iconFont.family; font.pixelSize: 16
                            color: Skin.chipText(root.kit.green)
                        }
                    }

                    Column {
                        Layout.fillWidth: true
                        spacing: 1
                        Row {
                            spacing: 6
                            Text {
                                text: root.hasUser ? ("@" + (root.svc.profile.login || root.svc.username)) : "GitHub"
                                font: root.kit.titleFont; color: root.kit.text
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Tag {
                                visible: root.hasUser
                                look: root.kit
                                fill: root.svc.authenticated ? root.kit.yellow : root.kit.inset
                                label: root.svc.authSource === "token" ? "PAT" : root.svc.authSource === "gh" ? "gh CLI" : "Public"
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: root.svc.loading ? "Syncing with GitHub…"
                                : root.svc.error ? root.svc.error
                                : root.hasUser
                                    ? (root.svc.profile.publicRepos + " repos · ★ " + root.svc.profile.totalStars + " · " + root.svc.profile.followers + " followers")
                                    : "Contribution board, streaks & activity"
                            font: root.kit.smallFont
                            color: root.svc.error ? root.kit.coral : root.kit.secondary
                        }
                    }

                    Raised {
                        visible: root.hasUser
                        look: root.kit; height: 30; width: 32
                        glyph: "\ue8a7"
                        fill: root.kit.paper
                        Accessible.name: "Open GitHub profile"
                        onClicked: Qt.openUrlExternally(root.svc.profile.url || ("https://github.com/" + root.svc.username))
                    }
                    Raised {
                        objectName: "github-refresh-btn"
                        visible: root.hasUser
                        look: root.kit; height: 30; width: 32
                        glyph: "\ue72c"
                        fill: root.kit.paper
                        enabled: !root.svc.loading
                        Accessible.name: "Refresh GitHub"
                        onClicked: root.svc.refresh(true)
                    }
                    Raised {
                        objectName: "github-settings-btn"
                        look: root.kit; height: 30; width: 32
                        glyph: "\ue713"
                        fill: root.kit.paper
                        Accessible.name: "GitHub settings"
                        onClicked: {
                            popup.close()
                            Shell.openSettingsPage(25)
                        }
                    }
                }

                // Unconfigured prompt
                Rectangle {
                    visible: !root.hasUser
                    width: parent.width
                    height: emptyCol.implicitHeight + 24
                    radius: 10
                    color: root.kit.inset
                    border.width: 2; border.color: root.kit.ink

                    Column {
                        id: emptyCol
                        x: 12; y: 12; width: parent.width - 24; spacing: 8
                        Text {
                            text: "Connect your GitHub profile"
                            font: root.kit.strongFont; color: root.kit.text
                        }
                        Text {
                            width: parent.width; wrapMode: Text.WordWrap
                            text: "Works immediately with just a public username. Add an optional local token or sign in with gh CLI for PRs & unread notifications."
                            font: root.kit.smallFont; color: root.kit.secondary
                        }
                        Raised {
                            look: root.kit; height: 32
                            label: "Configure in Settings → GitHub"
                            fill: root.kit.yellow
                            onClicked: {
                                popup.close()
                                Shell.openSettingsPage(25)
                            }
                        }
                    }
                }

                // 3 Bold Stat Slabs
                Row {
                    visible: root.hasUser
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: [
                            { label: "STREAK", value: root.svc.currentStreak + "d", sub: "Best " + root.svc.longestStreak + "d", fill: root.kit.yellow },
                            { label: "TODAY", value: "+" + root.svc.todayCount, sub: root.svc.weekCount + " this wk", fill: root.kit.green },
                            { label: "YEAR", value: String(root.svc.totalYear), sub: "contributions", fill: root.kit.sky }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            width: Math.floor((parent.width - 16) / 3)
                            height: 60; radius: 10
                            color: modelData.fill
                            border.width: 2; border.color: root.kit.ink
                            readonly property color onTone: Skin.chipText(modelData.fill)
                            Column {
                                anchors { fill: parent; margins: 8 }
                                spacing: 0
                                Text {
                                    text: parent.parent.modelData.label
                                    font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                                    color: parent.parent.onTone; opacity: 0.78
                                }
                                Text {
                                    text: parent.parent.modelData.value
                                    font.family: "Segoe UI"; font.pixelSize: 18; font.weight: Font.Black
                                    color: parent.parent.onTone
                                }
                                Text {
                                    text: parent.parent.modelData.sub
                                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.DemiBold
                                    color: parent.parent.onTone; opacity: 0.82
                                    elide: Text.ElideRight; width: parent.width
                                }
                            }
                        }
                    }
                }

                // 16-Week Neo-Brutalist Contribution Heatmap
                Rectangle {
                    visible: root.hasUser
                    width: parent.width
                    height: heatCol.implicitHeight + 20
                    radius: 10
                    color: root.kit.face
                    border.width: 2; border.color: root.kit.ink

                    Column {
                        id: heatCol
                        x: 10; y: 10; width: parent.width - 20
                        spacing: 8

                        Item {
                            width: parent.width; height: 18
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.hoveredDayText || "LAST 16 WEEKS"
                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                color: root.hoveredDayText ? root.kit.text : root.kit.secondary
                            }
                            Row {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                spacing: 3
                                Text { text: "Less"; font.family: "Segoe UI"; font.pixelSize: 9; color: root.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                                Repeater {
                                    model: [0, 1, 2, 3, 4]
                                    delegate: Rectangle {
                                        required property int modelData
                                        width: 9; height: 9; radius: 2
                                        color: root.svc.levelColor(modelData, root.kit)
                                        border.width: 1; border.color: root.kit.ink
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                Text { text: "More"; font.family: "Segoe UI"; font.pixelSize: 9; color: root.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                            }
                        }

                        // 16 columns x 7 rows (flow TopToBottom so columns are calendar weeks!)
                        Grid {
                            id: ghHeatGrid
                            width: parent.width
                            rows: 7
                            flow: Grid.TopToBottom
                            columnSpacing: 4
                            rowSpacing: 4
                            readonly property int cellSize: Math.max(12, Math.floor((width - 15 * 4) / 16))
                            Repeater {
                                model: root.svc.days.length ? root.svc.days : 112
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
                                    color: root.svc.levelColor(lv, root.kit)
                                    border.width: cellHover.hovered ? 2 : 1
                                    border.color: root.kit.ink
                                    HoverHandler {
                                        id: cellHover
                                        onHoveredChanged: {
                                            if (hovered && cell.dt)
                                                root.hoveredDayText = cell.cnt + (cell.cnt === 1 ? " contribution" : " contributions") + " on " + cell.dt
                                            else if (!hovered && root.hoveredDayText.endsWith(cell.dt))
                                                root.hoveredDayText = ""
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Tab bar: Activity | Repos | PRs & Inbox
                Row {
                    visible: root.hasUser
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: [
                            { label: "Activity" },
                            { label: "Repos" },
                            { label: root.svc.unreadCount > 0 ? ("Inbox (" + root.svc.unreadCount + ")") : "PRs & Inbox" }
                        ]
                        delegate: Raised {
                            required property var modelData
                            required property int index
                            look: root.kit
                            height: 28
                            width: Math.floor((parent.width - 12) / 3)
                            label: modelData.label
                            fill: root.activeTab === index ? root.kit.yellow : root.kit.paper
                            onClicked: root.activeTab = index
                        }
                    }
                }

                // Feed list
                Flickable {
                    visible: root.hasUser
                    width: parent.width
                    height: 158
                    contentHeight: feedCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: BrutScrollBar { look: root.kit }

                    Column {
                        id: feedCol
                        width: parent.width - 6
                        spacing: 6

                        // Tab 0: Recent Activity
                        Repeater {
                            model: root.activeTab === 0 ? root.svc.activity : []
                            delegate: AbstractButton {
                                id: actBtn
                                required property var modelData
                                width: feedCol.width
                                height: 42
                                onClicked: if (modelData.url) Qt.openUrlExternally(modelData.url)
                                background: Rectangle {
                                    radius: 8
                                    color: actBtn.hovered ? root.kit.highlight : root.kit.inset
                                    border.width: 1.5; border.color: root.kit.ink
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
                                            color: root.kit.text
                                        }
                                        Text {
                                            text: root.svc.relativeAgo(actBtn.modelData.createdAt)
                                            font.family: "Segoe UI"; font.pixelSize: 10; color: root.kit.secondary
                                        }
                                    }
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: actBtn.modelData.summary || ""
                                        font.family: "Segoe UI"; font.pixelSize: 11; color: root.kit.secondary
                                    }
                                }
                            }
                        }

                        // Tab 1: Top / Recent Repos
                        Repeater {
                            model: root.activeTab === 1 ? root.svc.repos : []
                            delegate: AbstractButton {
                                id: repoBtn
                                required property var modelData
                                width: feedCol.width
                                height: 40
                                onClicked: if (modelData.url) Qt.openUrlExternally(modelData.url)
                                background: Rectangle {
                                    radius: 8
                                    color: repoBtn.hovered ? root.kit.highlight : root.kit.inset
                                    border.width: 1.5; border.color: root.kit.ink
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
                                            color: root.kit.text
                                        }
                                        Text {
                                            text: (repoBtn.modelData.language || "Repository") + " · " + root.svc.relativeAgo(repoBtn.modelData.updatedAt)
                                            font.family: "Segoe UI"; font.pixelSize: 10; color: root.kit.secondary
                                        }
                                    }
                                    Tag {
                                        look: root.kit; fill: root.kit.yellow
                                        label: "★ " + (repoBtn.modelData.stars || 0)
                                    }
                                }
                            }
                        }

                        // Tab 2: PRs & Inbox
                        Text {
                            visible: root.activeTab === 2 && !root.svc.authenticated
                            width: feedCol.width; wrapMode: Text.WordWrap
                            text: "Sign in with gh CLI or add a local GitHub token in Settings → GitHub to view open PRs and unread notifications."
                            font: root.kit.smallFont; color: root.kit.secondary
                        }
                        Repeater {
                            model: root.activeTab === 2 && root.svc.authenticated
                                ? root.svc.notifications.concat(root.svc.pullRequests)
                                : []
                            delegate: AbstractButton {
                                id: prBtn
                                required property var modelData
                                width: feedCol.width
                                height: 42
                                onClicked: if (modelData.url) Qt.openUrlExternally(modelData.url)
                                background: Rectangle {
                                    radius: 8
                                    color: prBtn.hovered ? root.kit.highlight : root.kit.inset
                                    border.width: 1.5; border.color: root.kit.ink
                                }
                                contentItem: Column {
                                    anchors { fill: parent; leftMargin: 10; rightMargin: 10; topMargin: 5; bottomMargin: 5 }
                                    spacing: 1
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: prBtn.modelData.title || ""
                                        font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                                        color: root.kit.text
                                    }
                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: (prBtn.modelData.repo || "") + (prBtn.modelData.reason ? (" · " + prBtn.modelData.reason) : prBtn.modelData.number ? (" · #" + prBtn.modelData.number) : "")
                                        font.family: "Segoe UI"; font.pixelSize: 10; color: root.kit.secondary
                                    }
                                }
                            }
                        }

                        Text {
                            visible: (root.activeTab === 0 && root.svc.activity.length === 0)
                                || (root.activeTab === 1 && root.svc.repos.length === 0)
                                || (root.activeTab === 2 && root.svc.authenticated && root.svc.notifications.length === 0 && root.svc.pullRequests.length === 0)
                            width: feedCol.width
                            text: root.svc.loading ? "Loading…" : "Nothing to show right now."
                            font: root.kit.smallFont; color: root.kit.secondary
                        }
                    }
                }
            }
        }
    }
}
