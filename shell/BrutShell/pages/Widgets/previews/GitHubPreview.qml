pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../../BrutKit"
import "../../../Model.js" as Model
import "../../../../BrutSkin"
import "../../../../../widgets/GitHub"
import "../../../../../widgets/GitHub/Heatmap.js" as Heatmap

GridLayout {
    required property var preview
    id: ghGrid
    columns: preview.vertical ? 1 : 3
    rowSpacing: 2; columnSpacing: 5
    readonly property string mode: String(preview.opt("viewMode", "sparkline"))
    readonly property bool showLbl: !!preview.opt("showLabel", false)
    readonly property string customFmt: String(preview.opt("barFormat", "")).trim()
    readonly property string sampleCustom: customFmt
        .replace(/\{streak\}/gi, "11")
        .replace(/\{longest\}/gi, "28")
        .replace(/\{today\}/gi, "8")
        .replace(/\{week\}/gi, "42")
        .replace(/\{year\}/gi, "980")
        .replace(/\{unread\}/gi, "3")
        .replace(/\{stars\}/gi, "148")
        .replace(/\{repos\}/gi, "24")
        .replace(/\{followers\}/gi, "64")
        .replace(/\{user\}/gi, "octocat")
    GitHubMark {
        Layout.alignment: Qt.AlignCenter
        size: preview.vertical ? Math.min(16, preview.iconPx) : preview.iconPx
        color: preview.chipFg
    }
    ContributionStrip {
        Layout.alignment: Qt.AlignCenter
        visible: ghGrid.mode === "sparkline"
        vertical: preview.vertical
        showMonths: !!preview.opt("showMonths", false)
        labelColor: preview.chipFg
        days: visible ? Heatmap.sample(Model.githubHeatmapDays(preview.opt("heatmapDays", 14))) : []
        colors: Heatmap.colors(Model.githubSettings(preview.draft), preview.kit, Skin.isDark)
    }
    Text {
        visible: ghGrid.customFmt !== ""
            || (ghGrid.mode !== "icon" && (ghGrid.mode !== "sparkline" || ghGrid.showLbl))
        Layout.alignment: Qt.AlignCenter
        text: ghGrid.customFmt !== "" ? ghGrid.sampleCustom
            : ghGrid.mode === "today" ? "+8"
            : ghGrid.mode === "notifications" ? "3"
            : ghGrid.mode === "sparkline" ? "+42"
            : (!preview.vertical && ghGrid.showLbl ? "11d · +8" : "11d")
        font.family: "Segoe UI"; font.pixelSize: preview.vertical ? 9 : 11; font.weight: Font.Black
        color: preview.chipFg
    }
}
