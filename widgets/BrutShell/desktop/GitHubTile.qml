pragma ComponentBehavior: Bound
import QtQuick
import "../../BrutSkin"

TileContent {
    id: githubRoot
    required property var svc
    objectName: "desktop-github"
    readonly property bool compactLook: githubRoot.spec.githubStyle === "compact"
    readonly property bool hasData: !!svc.username && svc.days.length > 0
    readonly property var sampleLevels: [
        0,1,2,0,3,2,1, 1,2,3,1,0,2,1, 0,0,1,2,3,4,2, 1,2,2,3,1,0,1,
        2,3,1,0,2,3,4, 1,1,2,2,3,1,0, 0,2,3,4,2,1,1, 1,0,1,2,2,3,2,
        2,3,4,2,1,0,1, 0,1,2,3,2,1,2, 1,2,3,4,3,2,1, 2,1,0,2,3,2,1,
        1,2,2,3,4,2,1, 0,1,2,3,2,3,4, 2,1,2,3,3,2,1, 1,2,3,4,2,3,4
    ]
    function cellFill(lv) {
        if (lv <= 0) return githubRoot.paletteSet.inset
        if (lv === 1) return Qt.alpha(githubRoot.paletteSet.green, Skin.isDark ? 0.42 : 0.36)
        if (lv === 2) return Qt.alpha(githubRoot.paletteSet.green, Skin.isDark ? 0.72 : 0.68)
        if (lv === 3) return githubRoot.paletteSet.green
        return githubRoot.paletteSet.yellow
    }

    // Header row: GitHub mark + @handle + Streak pill
    Item {
        id: ghHead
        width: parent.width
        height: Math.max(22, Math.round(26 * githubRoot.factor))
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(6 * githubRoot.factor)
            Rectangle {
                width: Math.max(18, Math.round(22 * githubRoot.factor))
                height: width; radius: Math.round(5 * githubRoot.factor)
                color: githubRoot.paletteSet.green
                border.width: Math.max(1, Math.round(1.5 * githubRoot.factor)); border.color: githubRoot.paletteSet.ink
                Text {
                    anchors.centerIn: parent
                    text: "\ue943"
                    font.family: "Segoe Fluent Icons"
                    font.pixelSize: Math.max(10, Math.round(12 * githubRoot.factor))
                    color: Skin.chipText(githubRoot.paletteSet.green)
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: githubRoot.svc.username ? ("@" + (githubRoot.svc.profile.login || githubRoot.svc.username)) : "GitHub"
                font.family: "Segoe UI"
                font.pixelSize: Math.max(11, Math.round(13 * githubRoot.factor))
                font.weight: Font.Black
                color: githubRoot.fgColor
            }
        }
        Rectangle {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            height: Math.max(18, Math.round(22 * githubRoot.factor))
            width: streakTxt.implicitWidth + Math.round(14 * githubRoot.factor)
            radius: Math.round(6 * githubRoot.factor)
            color: githubRoot.paletteSet.yellow
            border.width: Math.max(1, Math.round(1.5 * githubRoot.factor)); border.color: githubRoot.paletteSet.ink
            Text {
                id: streakTxt
                anchors.centerIn: parent
                text: githubRoot.svc.username
                    ? (githubRoot.svc.currentStreak + "d streak · +" + githubRoot.svc.todayCount)
                    : "Set username"
                font.family: "Segoe UI"
                font.pixelSize: Math.max(9, Math.round(10 * githubRoot.factor))
                font.weight: Font.Black
                color: Skin.chipText(githubRoot.paletteSet.yellow)
            }
        }
    }

    // Full 16-week contribution heatmap grid
    Grid {
        id: ghGrid
        visible: !githubRoot.compactLook
        anchors { top: ghHead.bottom; topMargin: Math.round(8 * githubRoot.factor); left: parent.left; right: parent.right }
        rows: 7
        flow: Grid.TopToBottom
        readonly property int gap: Math.max(2, Math.round(3 * githubRoot.factor))
        columnSpacing: gap
        rowSpacing: gap
        readonly property int cell: Math.max(7, Math.floor((width - 15 * gap) / 16))
        Repeater {
            model: githubRoot.compactLook ? [] : githubRoot.hasData ? githubRoot.svc.days : githubRoot.sampleLevels
            delegate: Rectangle {
                required property var modelData
                readonly property int lv: typeof modelData === "object" ? (Number(modelData.level) || 0) : Number(modelData)
                width: ghGrid.cell; height: ghGrid.cell
                radius: Math.max(2, Math.round(2.5 * githubRoot.factor))
                color: githubRoot.cellFill(lv)
                border.width: 1; border.color: githubRoot.paletteSet.ink
            }
        }
    }

    // Compact look: oversized streak + 7-day pixel strip
    Row {
        visible: githubRoot.compactLook
        anchors { top: ghHead.bottom; topMargin: Math.round(10 * githubRoot.factor); left: parent.left; right: parent.right }
        spacing: Math.round(12 * githubRoot.factor)
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: githubRoot.svc.username ? (githubRoot.svc.currentStreak + "d") : "14d"
            font.family: "Segoe UI"
            font.pixelSize: Math.max(22, Math.round(34 * githubRoot.factor))
            font.weight: Font.Black
            color: githubRoot.fgColor
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(5 * githubRoot.factor)
            Row {
                spacing: Math.max(2, Math.round(3 * githubRoot.factor))
                Repeater {
                    model: githubRoot.hasData ? githubRoot.svc.recent7 : [1, 2, 0, 3, 2, 4, 3]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property int lv: typeof modelData === "object" ? (Number(modelData.level) || 0) : Number(modelData)
                        width: Math.max(10, Math.round(14 * githubRoot.factor))
                        height: width; radius: Math.round(3 * githubRoot.factor)
                        color: githubRoot.cellFill(lv)
                        border.width: 1; border.color: githubRoot.paletteSet.ink
                    }
                }
            }
            Text {
                text: githubRoot.svc.username
                    ? (githubRoot.svc.weekCount + " this week · " + githubRoot.svc.totalYear + " / yr")
                    : "Configure in Settings → GitHub"
                font.family: "Segoe UI"
                font.pixelSize: Math.max(9, Math.round(11 * githubRoot.factor))
                font.weight: Font.Bold
                color: githubRoot.fgColor; opacity: 0.78
            }
        }
    }

    // Footer totals (heatmap look)
    Item {
        visible: !githubRoot.compactLook
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Math.max(16, Math.round(18 * githubRoot.factor))
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: githubRoot.svc.username
                ? (githubRoot.svc.totalYear + " contributions this year  ·  Best " + githubRoot.svc.longestStreak + "d")
                : "Sample preview · Configure username in Settings → GitHub"
            font.family: "Segoe UI"
            font.pixelSize: Math.max(9, Math.round(10 * githubRoot.factor))
            font.weight: Font.Bold
            color: githubRoot.fgColor; opacity: 0.75
            elide: Text.ElideRight; width: parent.width - Math.round(52 * githubRoot.factor)
        }
        Text {
            visible: githubRoot.svc.username !== ""
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: "★ " + (githubRoot.svc.profile.totalStars || 0)
            font.family: "Segoe UI"
            font.pixelSize: Math.max(9, Math.round(10 * githubRoot.factor))
            font.weight: Font.Black
            color: githubRoot.fgColor
        }
    }
}
