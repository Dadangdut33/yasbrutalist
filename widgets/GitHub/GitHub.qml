pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Bar
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "../../shell/BrutShell/Model.js" as Model
import QtQuick.Layouts

// Neo-brutalist GitHub bar widget:
// - Modes: streak, today, contribution heatmap, notifications, or icon
// - Custom bar text format: supports {streak}, {longest}, {today}, {week}, {year}, {unread}, {stars}, {repos}, {followers}, {user}
// - Popup: shared GitHubPanel (profile, stat slabs, 16-week heatmap, Activity / Repos / PRs & Inbox)
Item {
    id: root
    required property BarBase bar

    readonly property QtObject settings: QtObject {
        property string viewMode: "sparkline" // "streak", "today", "sparkline", "notifications", "icon"
        property string barFormat: ""
        property bool showLabel: false
        property int heatmapDays: 14
        property bool showMonths: false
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

    function formatCustomText(tpl) {
        return String(tpl || "")
            .replace(/\{streak\}/gi, String(svc.currentStreak || 0))
            .replace(/\{longest\}/gi, String(svc.longestStreak || 0))
            .replace(/\{today\}/gi, String(svc.todayCount || 0))
            .replace(/\{week\}/gi, String(svc.weekCount || 0))
            .replace(/\{year\}/gi, String(svc.totalYear || 0))
            .replace(/\{unread\}/gi, String(svc.unreadCount || 0))
            .replace(/\{stars\}/gi, String(svc.profile?.totalStars || 0))
            .replace(/\{repos\}/gi, String(svc.profile?.publicRepos || 0))
            .replace(/\{followers\}/gi, String(svc.profile?.followers || 0))
            .replace(/\{user\}/gi, String(svc.profile?.login || svc.username || ""))
    }

    readonly property bool heatmap: settings.viewMode === "sparkline"
    readonly property var recentDays: {
        if (!heatmap || !hasUser) return []
        const days = svc.days.length ? svc.days : svc.recent7
        return days.slice(-Model.githubHeatmapDays(settings.heatmapDays))
    }
    readonly property int recentCount: recentDays.reduce((sum, day) => sum + (Number(day.count) || 0), 0)
    readonly property string customText: String(settings.barFormat || "").trim()
    readonly property string barReadout: {
        if (!hasUser) return "Setup"
        if (customText !== "") return formatCustomText(customText)
        if (heatmap) return "+" + recentCount
        if (settings.viewMode === "today") return "+" + svc.todayCount
        if (settings.viewMode === "notifications") return svc.authenticated ? String(svc.unreadCount) : (svc.currentStreak + "d")
        return svc.currentStreak + "d" + (settings.showLabel && !root.bar.vertical && svc.todayCount > 0 ? (" · +" + svc.todayCount) : "")
    }
    readonly property string verticalReadout: {
        if (!hasUser) return "GH"
        if (customText !== "") return formatCustomText(customText)
        if (heatmap) return "+" + recentCount
        if (settings.viewMode === "today") return "+" + svc.todayCount
        if (settings.viewMode === "notifications" && svc.authenticated) return String(svc.unreadCount)
        return svc.currentStreak + "d"
    }

    implicitWidth: Math.max(24, chip.implicitWidth + (bar.vertical ? 4 : 8))
    implicitHeight: Math.max(24, chip.implicitHeight + (bar.vertical ? 6 : 4))

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: heatmap && recentDays.length
        ? qsTr("GitHub, %1 contributions in the last %2 days").arg(recentCount).arg(recentDays.length)
        : "GitHub " + barReadout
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

    GridLayout {
        id: chip
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : 4
        rowSpacing: 4
        columnSpacing: 6

        GitHubMark {
            objectName: "github-mark"
            Layout.alignment: Qt.AlignCenter
            size: root.bar.vertical ? Math.min(root.settings.iconSize, 16) : root.settings.iconSize
            color: root.settings.textColor
        }
        ContributionStrip {
            showMonths: root.settings.showMonths
            labelColor: root.settings.textColor
            Layout.alignment: Qt.AlignCenter
            visible: root.recentDays.length > 0
            vertical: root.bar.vertical
            days: root.recentDays
            colors: root.svc.heatmapColors
        }
        Text {
            objectName: root.bar.vertical ? "github-vert-text" : "github-bar-text"
            Layout.alignment: Qt.AlignCenter
            visible: (root.hasUser && root.customText !== "")
                || (root.settings.viewMode !== "icon" && (!root.heatmap || root.settings.showLabel))
            text: root.bar.vertical ? root.verticalReadout : root.barReadout
            textFormat: Text.PlainText
            font.family: "Segoe UI"; font.pixelSize: root.bar.vertical ? 9 : 12; font.weight: Font.Black
            color: root.settings.textColor
        }
        Rectangle {
            visible: !root.bar.vertical && root.svc.unreadCount > 0 && root.settings.viewMode !== "notifications"
            Layout.alignment: Qt.AlignCenter
            width: 7; height: 7; radius: 3.5
            color: root.kit.coral
            border.width: 1; border.color: root.kit.ink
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

            GitHubPanel {
                width: parent.width
                kit: root.kit
                wide: false
                showMonths: root.settings.showMonths
                onOpenSettingsRequested: {
                    popup.close()
                    Shell.openSettingsPage(25)
                }
            }
        }
    }
}
