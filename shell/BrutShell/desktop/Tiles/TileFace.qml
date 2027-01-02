pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import "../../components"
import "../.."
import "../../../BrutSkin"
import "../../../../widgets/Visualizer"
import "../../../../widgets/Media"
import "../../Model.js" as Model

Item {
    id: tile
    required property var spec
    readonly property var paletteSet: Skin.current
    readonly property real factor: spec.size / 100
    property bool dashboardPreview: false
    readonly property bool isDashboard: spec.kind === "Dashboard"
    readonly property alias dashboard: dashboardLoader.item
    readonly property bool isWeather: spec.kind === "Weather"
    readonly property bool isPomodoro: spec.kind === "Pomodoro"
    readonly property bool isUsage: spec.kind === "NetworkHistory" || spec.kind === "ScreenTime"
    readonly property bool isGitHub: spec.kind === "GitHub"
    readonly property bool isGallery: spec.kind === "Gallery"
    readonly property bool isCollage: spec.kind === "Collage"
    Loader {
        id: desktopMediaLoader
        active: tile.isVisualizer && !!tile.spec.hideNoMedia
        sourceComponent: NowPlaying {
            objectName: "desktop-visualizer-media"
            positionInterval: 0
        }
    }
    readonly property bool hasPlayingMedia: !!(desktopMediaLoader.item?.available && desktopMediaLoader.item?.playing
        && (desktopMediaLoader.item?.title || desktopMediaLoader.item?.artist || desktopMediaLoader.item?.playing))
    readonly property bool silent: isVisualizer && ((!!spec.hideIdle && !spectrumLoader.item?.playing)
        || (!!spec.hideNoMedia && !hasPlayingMedia))
    readonly property bool isVisualizer: spec.kind === "Visualizer"
    readonly property bool isFrameless: (isGallery || isCollage || isVisualizer) && !!spec.frameless
    readonly property color fgColor: {
        const chosen = Qt.color(Model.resolvedColor(paletteSet, spec.foreground, isGallery || spec.kind === "Music" || isGitHub || isUsage ? "text" : "onFill"))
        if (!isWeather) return chosen
        return Skin.readable(Model.resolvedColor(paletteSet, spec.fill, "sky"), chosen)
    }

    // DesktopTile and DesktopEditor use these while the gallery or collage is loaded.
    readonly property PhotoTile photos: contentLoader.item instanceof PhotoTile ? contentLoader.item : null
    readonly property var mediaImages: photos?.mediaImages ?? []
    readonly property string mediaFolder: photos?.mediaFolder ?? ""
    readonly property var folderLib: photos?.folderLib ?? null
    readonly property bool scanningFolder: photos?.scanningFolder ?? false
    readonly property int folderCount: photos?.folderCount ?? 0
    readonly property bool perImageMode: photos?.perImageMode ?? false
    function advancePhoto(delta) { photos?.advancePhoto(delta) }
    function advanceSlot(index) { photos?.advanceSlot(index) }
    function collageImageAt(index) { return photos?.collageImageAt(index) ?? "" }

    function triggerMusicControl(index) {
        const m = musicLoader.item
        if (!m) return
        if (index === 0 && typeof m.previous === "function") m.previous()
        else if (index === 2 && typeof m.next === "function") m.next()
        else if (typeof m.playPause === "function") m.playPause()
    }

    Loader {
        id: dashboardLoader
        active: tile.isDashboard
        enabled: !tile.dashboardPreview
        scale: tile.factor
        transformOrigin: Item.TopLeft
        sourceComponent: DashboardPanel {
            objectName: "desktop-dashboard"
            desktop: true
            theme: Shell.activeTheme
            display: tile.Window.window?.screen ?? Qt.application.screens[0]
            cardWidth: Model.tileBaseWidth("Dashboard") - shadowSize
            availableHeight: Model.tileBaseHeight("Dashboard") - shadowSize
            shadowSize: 6
            compactTabs: tile.spec.compactTabs !== false
            startTab: tile.spec.startTab ?? "overview"
        }
    }
    Rectangle {
        visible: !tile.isDashboard && !tile.isFrameless
        x: 6
        y: 6
        width: tile.width - 6
        height: tile.height - 6
        radius: 12
        color: tile.paletteSet.ink
    }
    Rectangle {
        visible: !tile.isDashboard
        width: tile.isFrameless ? tile.width : (tile.width - 6)
        height: tile.isFrameless ? tile.height : (tile.height - 6)
        radius: 12
        color: tile.isFrameless ? "transparent" : Model.resolvedColor(tile.paletteSet, tile.spec.fill, tile.isWeather ? "sky" : tile.isPomodoro ? "coral" : tile.isGallery || tile.isGitHub || tile.isUsage ? "paper" : tile.isCollage ? "yellow" : "accent")
        border.color: tile.paletteSet.ink
        border.width: tile.isFrameless ? 0 : 3

        Loader {
            id: spectrumLoader
            active: tile.isVisualizer
            anchors.fill: parent
            anchors.margins: tile.isFrameless ? 0 : 12 * tile.factor
            sourceComponent: Spectrum {
                objectName: "desktop-spectrum"
                options: tile.spec
                ink: tile.fgColor
            }
        }

        Loader {
            id: musicLoader
            active: tile.spec.kind === "Music"
            width: 392; height: tile.spec.showLyrics ? 294 : 152
            scale: tile.factor; transformOrigin: Item.TopLeft
            sourceComponent: MusicTile {
                ink: tile.fgColor
                showLyrics: !!tile.spec.showLyrics
            }
        }

        Loader {
            id: contentLoader
            anchors.fill: parent
            anchors.margins: tile.isUsage ? Math.round(18 * tile.factor) : tile.isGitHub ? Math.max(10, Math.round(13 * tile.factor))
                : tile.isWeather || tile.isPomodoro ? Math.max(10, Math.round(14 * tile.factor)) : 0
            sourceComponent: {
                switch (tile.spec.kind) {
                case "Dashboard":
                case "Music":
                case "Visualizer": return null
                case "Gallery":
                case "Collage": return photoContent
                case "NetworkHistory":
                case "ScreenTime": return usageContent
                case "GitHub": return githubContent
                case "Weather": return weatherContent
                case "Pomodoro": return pomodoroContent
                default: return textContent
                }
            }
        }
    }

    Component {
        id: photoContent
        PhotoTile { spec: tile.spec; fgColor: tile.fgColor }
    }
    Component {
        id: usageContent
        UsageTile { spec: tile.spec; fgColor: tile.fgColor }
    }
    Component {
        id: githubContent
        GitHubTile { spec: tile.spec; fgColor: tile.fgColor; svc: Shell.github }
    }
    Component {
        id: weatherContent
        WeatherTile { spec: tile.spec; fgColor: tile.fgColor }
    }
    Component {
        id: pomodoroContent
        PomodoroTile { spec: tile.spec; fgColor: tile.fgColor }
    }
    Component {
        id: textContent
        TextTile { spec: tile.spec; fgColor: tile.fgColor }
    }
}
