pragma ComponentBehavior: Bound
import QtQuick
import "../../../BrutSkin"
import "../../../BrutKit"
import "../../../../widgets/GitHub"
import "../../../../widgets/GitHub/Heatmap.js" as Heatmap

TileContent {
    id: board
    required property var svc
    objectName: "desktop-github"
    readonly property bool compact: spec.githubStyle === "compact"
    readonly property bool hasData: !!svc.username && svc.days.length > 0
    readonly property bool streak: spec.showStreak !== false
    readonly property var stats: [
        !compact && streak ? svc.currentStreak + "d streak" : "",
        spec.showToday !== false ? "+" + svc.todayCount + " today" : ""
    ].filter(Boolean)
    readonly property var totals: [
        spec.showTotal !== false ? svc.totalYear + (compact ? " / yr" : " contributions this year") : "",
        spec.showBest !== false ? "Best " + svc.longestStreak + "d" : ""
    ].filter(Boolean)

    component Label: Text {
        font.family: "Segoe UI"
        font.pixelSize: Math.round(11 * board.factor)
        font.bold: true
        color: board.fgColor
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }

    Item {
        id: header
        objectName: "github-tile-header"
        anchors { left: parent.left; right: parent.right; top: parent.top }
        visible: board.spec.showProfile !== false || board.stats.length > 0
        height: visible ? 26 * board.factor : 0
        Rectangle {
            id: mark
            visible: board.spec.showProfile !== false
            anchors.verticalCenter: parent.verticalCenter
            width: 22 * board.factor; height: width
            radius: 5 * board.factor
            color: board.paletteSet.green
            border.width: 2; border.color: board.paletteSet.ink
            GitHubMark {
                anchors.centerIn: parent
                size: Math.round(15 * board.factor)
                color: Skin.chipText(mark.color)
            }
        }
        Label {
            visible: mark.visible
            anchors { left: mark.right; leftMargin: 7 * board.factor; verticalCenter: parent.verticalCenter
                right: pill.left; rightMargin: 6 * board.factor }
            text: board.svc.username ? "@" + (board.svc.profile.login || board.svc.username) : "GitHub"
            font.pixelSize: Math.round(13 * board.factor)
            font.weight: Font.Black
        }
        Rectangle {
            id: pill
            visible: board.stats.length > 0
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            height: 23 * board.factor
            width: visible ? stat.implicitWidth + 16 * board.factor : 0
            radius: 6 * board.factor
            color: board.paletteSet.yellow
            border.width: 2; border.color: board.paletteSet.ink
            Label {
                id: stat
                anchors.centerIn: parent
                text: board.hasData ? board.stats.join(" · ") : board.svc.username ? "No data" : "Sample"
                color: Skin.chipText(pill.color)
            }
        }
    }

    Item {
        anchors {
            left: parent.left; right: parent.right
            top: header.bottom; topMargin: header.visible ? 10 * board.factor : 0
            bottom: footer.top; bottomMargin: footer.visible ? 10 * board.factor : 0
        }
        Label {
            id: streakLabel
            visible: board.compact && board.streak
            anchors.verticalCenter: parent.verticalCenter
            width: visible ? 70 * board.factor : 0
            text: board.hasData ? board.svc.currentStreak + "d" : "–"
            font.pixelSize: Math.round(32 * board.factor)
            fontSizeMode: Text.HorizontalFit
            font.weight: Font.Black
        }
        ContributionCalendar {
            objectName: "github-tile-calendar"
            anchors { top: parent.top; bottom: parent.bottom; right: parent.right
                left: streakLabel.right; leftMargin: streakLabel.visible ? 12 * board.factor : 0 }
            tracks: board.compact ? 1 : 7
            columns: board.compact ? 7 : 16
            days: board.hasData ? board.svc.days.slice(-tracks * columns) : Heatmap.sample(tracks * columns)
            colors: board.svc.heatmapColors
            factor: board.factor
            showMonths: board.spec.showMonths !== false
            labelColor: board.fgColor
            ink: board.paletteSet.ink
        }
    }

    Item {
        id: footer
        objectName: "github-tile-footer"
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        visible: board.totals.length > 0 || board.spec.showStars !== false
        height: visible ? 18 * board.factor : 0
        Label {
            anchors { left: parent.left; right: stars.left; rightMargin: 5 * board.factor; verticalCenter: parent.verticalCenter }
            text: board.hasData ? board.totals.join("   ·   ") : board.svc.username ? "Waiting for contributions" : "Set a username in GitHub settings"
            opacity: 0.84
        }
        Label {
            id: stars
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: board.hasData && board.spec.showStars !== false ? "★ " + (board.svc.profile.totalStars || 0) : ""
        }
    }
}
