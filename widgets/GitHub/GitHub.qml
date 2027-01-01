pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Bar
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"

// Neo-brutalist GitHub bar widget:
// - Modes: streak, today, 7-day pixel sparkline, notifications, or icon
// - Custom bar text format: supports {streak}, {longest}, {today}, {week}, {year}, {unread}, {stars}, {repos}, {followers}, {user}
// - Popup: shared GitHubPanel (profile, stat slabs, 16-week heatmap, Activity / Repos / PRs & Inbox)
Item {
    id: root
    required property BarBase bar

    readonly property QtObject settings: QtObject {
        property string viewMode: "streak" // "streak", "today", "sparkline", "notifications", "icon"
        property string barFormat: ""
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

    readonly property string customText: String(settings.barFormat || "").trim()
    readonly property string barReadout: {
        if (!hasUser) return "Setup"
        if (customText !== "") return formatCustomText(customText)
        if (settings.viewMode === "today") return "+" + svc.todayCount
        if (settings.viewMode === "notifications") return svc.authenticated ? String(svc.unreadCount) : (svc.currentStreak + "d")
        return svc.currentStreak + "d" + (settings.showLabel && !root.bar.vertical && svc.todayCount > 0 ? (" · +" + svc.todayCount) : "")
    }
    readonly property string verticalReadout: {
        if (!hasUser) return "GH"
        if (customText !== "") return formatCustomText(customText)
        if (settings.viewMode === "today") return "+" + svc.todayCount
        if (settings.viewMode === "notifications" && svc.authenticated) return String(svc.unreadCount)
        return svc.currentStreak + "d"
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

        // 7-day neo-brutalist contribution pixel strip right on the bar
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
            objectName: "github-bar-text"
            visible: (root.customText !== "" && root.hasUser)
                || (root.settings.viewMode !== "icon" && (root.settings.viewMode !== "sparkline" || root.settings.showLabel || !root.hasUser))
            anchors.verticalCenter: parent.verticalCenter
            text: root.customText !== "" && root.hasUser
                ? root.barReadout
                : (root.settings.viewMode === "sparkline" && root.hasUser ? ("+" + root.svc.weekCount) : root.barReadout)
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
            objectName: "github-vert-text"
            visible: (root.customText !== "" && root.hasUser)
                || (root.settings.viewMode !== "icon" && root.settings.viewMode !== "sparkline")
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.verticalReadout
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

            GitHubPanel {
                width: parent.width
                kit: root.kit
                wide: false
                onOpenSettingsRequested: {
                    popup.close()
                    Shell.openSettingsPage(25)
                }
            }
        }
    }
}
