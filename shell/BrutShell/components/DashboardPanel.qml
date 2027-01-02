pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Templates as T
import QtQuick.Layouts
import Yasb
import "UsageSummary"
import ".."
import "../../BrutKit"
import "../../BrutSkin"
import "../../../widgets/Notes"
import "../../../widgets/Tasks"
import "../../../widgets/Weather"
import "../../../widgets/Media"
import "../../../widgets/Agenda"
import "../../../widgets/Clipboard"
import "../../../widgets/FileShelf"
import "../../../widgets/AiUsage"
import "../../../widgets/GitHub"
import "../Model.js" as Model
import "../../../widgets/Weather/WeatherIcons.js" as WeatherIcons

// Tab IDs stay stable when the menu is customized. Page 4 is the calendar detail view.
Item {
    id: dash
    required property var theme
    required property var display
    property bool desktop: false
    property string startTab: ""
    function selectStart() {
        currentTab = (tabItems.find(t => t.id === startTab) ?? tabItems[0]).tab
    }
    onStartTabChanged: if (desktop && startTab) selectStart()
    property real reveal: 1
    property string effectiveEdge: "top"
    property string effectiveAlign: "center"
    property rect triggerRect: Qt.rect(0,0,0,0)
    property bool connected: false
    required property int cardWidth
    required property int availableHeight
    required property int shadowSize
    readonly property int cardHeight: desktop ? availableHeight : Math.min(Math.max(360, bodyCol.implicitHeight + 34), availableHeight)
    function dragArea(x,y) {
        return y < 14 || (y < 57 && (x >= cardWidth - 48 || (x > 24 + tabRow.width && x < cardWidth - headerActions.width - 18)))
    }
    readonly property alias surface: dashSurface
    readonly property bool choosing: feedPanel.choosing
    readonly property bool hovered: bodyHover.hovered
    signal pinForInput()
    signal closeDashboard()
    implicitWidth: cardWidth + shadowSize
    implicitHeight: cardHeight + shadowSize

    property int currentTab: 0
    property bool feeds: false
    property int months: 1
    property var pickedDay: null
    readonly property var agendaItems: {
        const rev = AgendaStore.revision
        return pickedDay ? AgendaStore.itemsFor(pickedDay) : upcoming
    }
    readonly property var upcoming: {
        const rev = AgendaStore.revision
        const from = AgendaStore.lastCheck
        const end = new Date(from)
        end.setMonth(end.getMonth() + (currentTab === 4 ? months : 1))
        const midnight = new Date(from)
        midnight.setHours(0,0,0,0)
        return AgendaStore.occurrences(midnight.getTime(), end.getTime())
            .filter(e => e.end > from || e.start >= from).sort((a,b) => a.start - b.start)
    }
    function calendar(sync) {
        pinForInput()
        pickedDay = null
        months = 1
        feeds = sync
        currentTab = 4
    }
    property date now: new Date()
    property bool perfCustomizeOpen: false
    property var netDownHist: []
    property var netUpHist: []

    readonly property var perfCfg: Model.dashboardPerfSettings(Shell.editor ? Shell.editor.draft : Shell.state)
    readonly property var allDrives: perfLoader.item?.disk?.drives ?? []
    readonly property var shownDrives: {
        const list = allDrives ?? []
        if (!perfCfg.drives || perfCfg.drives.length === 0) return list
        return list.filter(d => perfCfg.drives.includes(String(d.letter || "").toUpperCase()))
    }
    readonly property var corePerfCards: {
        const out = []
        if (perfCfg.cpu) out.push({
            title: "CPU", value: cpuPct + "%",
            sub: Math.round((perfLoader.item?.cpu?.data?.freq?.current ?? 0) / 100) / 10 + " GHz · " + (perfLoader.item?.cpu?.data?.cores?.total ?? 0) + " threads",
            pct: cpuPct, tone: kit.green
        })
        if (perfCfg.memory) out.push({
            title: "Memory", value: memPct + "%",
            sub: fmtGb(perfLoader.item?.mem?.data?.virtual?.used) + " / " + fmtGb(perfLoader.item?.mem?.data?.virtual?.total),
            pct: memPct, tone: kit.purple
        })
        if (perfCfg.gpu) out.push({
            title: "GPU", value: gpuPct + "%",
            sub: (perfLoader.item?.gpu?.data?.name || "Primary GPU") + ((perfLoader.item?.gpu?.data?.temp ?? 0) > 0 ? (" · " + Math.round(perfLoader.item.gpu.data.temp) + "°C") : ""),
            pct: gpuPct, tone: kit.orange
        })
        return out
    }

    function updatePerfCfg(patch) {
        const next = Object.assign({}, perfCfg, patch)
        Shell.saveDashboardPerf(next)
    }

    function toggleDashDrive(letter) {
        const ltr = String(letter || "").toUpperCase()
        if (!ltr) return
        const allLetters = (allDrives ?? []).map(d => String(d.letter || "").toUpperCase()).filter(Boolean)
        let cur = (perfCfg.drives && perfCfg.drives.length > 0) ? perfCfg.drives.slice() : allLetters.slice()
        const idx = cur.indexOf(ltr)
        if (idx >= 0) {
            if (cur.length <= 1) return
            cur.splice(idx, 1)
        } else {
            cur.push(ltr)
        }
        // If every detected drive is enabled again, store [] (all drives)
        if (allLetters.length > 0 && allLetters.every(a => cur.includes(a))) cur = []
        updatePerfCfg({ drives: cur })
    }

    readonly property Look kit: Look {
        theme: dash.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
        smallFont.pixelSize: 12
    }
    readonly property var tabItems: Model.dashboardTabs(Shell.state)
    property bool compactTabs: Shell.state?.dashboardCompactTabs !== false
    FontMetrics { id: tabMetrics; font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black }
    // Account for each icon, label, padding and gap before the right-hand actions.
    readonly property int tabGap: tabItems.length >= 8 && !compactTabs ? 2 : 4
    readonly property real expandedWidth: 6 + tabItems.reduce((w,t) => w + 38 + tabGap + tabMetrics.advanceWidth(t.label), 0)
    readonly property real tabSpace: cardWidth - headerActions.width - 36
    readonly property int paddingCut: Math.max(0, Math.ceil((expandedWidth - tabSpace) / tabItems.length))
    readonly property bool narrowTabs: compactTabs || paddingCut > 12 || (reorderingTabs && tabItems.length > 4)
    property bool reorderingTabs: false
    function moveDashboardTab(index, delta) {
        const ids = tabItems.map(t => t.id)
        const target = index + delta
        if (target < 0 || target >= ids.length) return
        ids.splice(target, 0, ids.splice(index, 1)[0])
        Shell.saveDashboardTabs(ids)
    }
    function hasTab(num) { return tabItems.some(item => item.tab === num) }
    function ensureTab() {
        if (!hasTab(currentTab) && !(currentTab === 4 && hasTab(0))) currentTab = tabItems[0].tab
    }
    onTabItemsChanged: ensureTab()
    Component.onCompleted: { if (desktop) selectStart(); else ensureTab() }

    function fmtTime(sec) {
        const s = Math.max(0, Math.floor(sec || 0))
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }

    function fmtRate(bps) {
        let v = Math.max(0, bps || 0)
        const units = ["B/s", "KB/s", "MB/s", "GB/s"]
        let u = 0
        while (v >= 1024 && u < units.length - 1) { v /= 1024; ++u }
        return (u > 0 && v < 10 ? v.toFixed(1) : Math.round(v)) + " " + units[u]
    }

    function fmtGb(bytes) {
        return ((bytes || 0) / 1073741824).toFixed(1) + " GB"
    }

    Timer {
        interval: 1000
        repeat: true
        running: dash.visible
        onTriggered: {
            dash.now = new Date()
            if (perfLoader.item) {
                const nd = perfLoader.item.net?.data
                dash.netDownHist = dash.netDownHist.concat([nd?.downloadRate ?? 0]).slice(-36)
                dash.netUpHist = dash.netUpHist.concat([nd?.uploadRate ?? 0]).slice(-36)
            }
        }
    }

    // Desktop panels only need performance monitors on Overview and Performance.
    readonly property var lyricsConfig: Model.lyricsSettings(Shell.state)
    AudioOutput { id: audio; objectName: "dashboard-audio" }
    component VolumeWheel: WheelHandler {
        property real accumulated: 0
        onWheel: event => {
            const delta = event.angleDelta.y || event.angleDelta.x
            if (!delta) return
            event.accepted = true
            accumulated += delta
            const steps = Math.trunc(accumulated / 120)
            accumulated -= steps * 120
            if (steps) audio.setVolume(Math.max(0, Math.min(100, audio.volume + steps * 2)))
        }
    }
    component PlaybackSlider: T.Slider {
        id: seek
        property bool compact: false
        required property color foreground
        readonly property bool timed: dash.hasMedia && playerService.duration > 0
        enabled: timed && playerService.canSeek
        Accessible.name: "Playback position"
        activeFocusOnTab: enabled
        hoverEnabled: true
        from: 0
        to: timed ? playerService.duration : 1
        value: timed ? playerService.position : 0
        stepSize: 1
        implicitHeight: compact ? 14 : 18
        onPressedChanged: if (pressed) dash.pinForInput()
        onMoved: if (enabled) playerService.seek(value)

        HoverHandler { enabled: seek.enabled; cursorShape: Qt.PointingHandCursor }
        background: Rectangle {
            y: (seek.height - height) / 2
            height: seek.compact ? 4 : 8
            radius: height / 2
            color: seek.compact ? Qt.alpha(seek.foreground, 0.15) : dash.kit.paper
            border.width: seek.compact ? 0 : 2
            border.color: dash.kit.ink
            Rectangle {
                x: parent.border.width
                y: x
                height: parent.height - 2 * y
                width: Math.max(0, parent.width - 2 * x) * seek.position
                radius: height / 2
                color: seek.compact ? seek.foreground : dash.kit.yellow
            }
        }
        handle: Item {
            x: seek.position * seek.width
            y: seek.height / 2
            Rectangle {
                visible: seek.enabled && (seek.hovered || seek.pressed || seek.visualFocus)
                anchors.centerIn: parent
                width: 12; height: 12; radius: 6
                color: dash.kit.yellow
                border.width: 2; border.color: dash.kit.ink
            }
        }
    }
    NowPlaying {
        id: playerService
        objectName: "dashboard-player"
        readonly property PreferredPlayer selection: PreferredPlayer { sourcePlayer: playerService }
        positionInterval: !dash.visible ? 0 : dash.currentTab === 1 && dash.lyricsConfig.dashboard ? 200 : 1000
        onTitleChanged: dash.refreshMediaArt(false)
        onArtistChanged: dash.refreshMediaArt(false)
        onAppIdChanged: dash.refreshMediaArt(false)
    }
    readonly property bool hasMedia: playerService.available && playerService.selection.allowPlayback && !!(playerService.title || playerService.artist || playerService.playing)
    property bool mediaArtRefreshing: false
    property string lastMediaArtKey: ""
    property int mediaProbeRem: 0
    property int mediaProbeSteps: 0
    function refreshMediaArt(force) {
        const key = (playerService.title || "") + "|" + (playerService.artist || "") + "|" + (playerService.appId || "") + "|" + (playerService.thumbnail || "")
        if (!force && key === lastMediaArtKey) return
        lastMediaArtKey = key
        mediaArtRefreshing = true
        dashArtTimer.restart()
    }
    function probePlayingSession() {
        if (playerService.selection.preferred || typeof playerService.switchSession !== "function") return
        const count = playerService.sessionCount ?? 0
        if (count <= 1 || (playerService.playing && (playerService.title || playerService.artist))) return
        mediaProbeRem = Math.min(count - 1, 6)
        mediaProbeSteps = 0
        dashSessionProbe.restart()
    }
    Timer { id: dashArtTimer; interval: 20; repeat: false; onTriggered: dash.mediaArtRefreshing = false }
    Timer {
        id: dashSessionProbe
        interval: 70
        repeat: false
        onTriggered: {
            if (playerService.selection.preferred || typeof playerService.switchSession !== "function") return
            if (playerService.playing && (playerService.title || playerService.artist)) {
                dash.mediaProbeRem = 0; dash.mediaProbeSteps = 0; return
            }
            if (dash.mediaProbeRem > 0) {
                dash.mediaProbeRem -= 1; dash.mediaProbeSteps += 1
                playerService.switchSession(1); dashSessionProbe.restart()
            } else if (dash.mediaProbeSteps > 0) {
                const back = -dash.mediaProbeSteps; dash.mediaProbeSteps = 0
                if (playerService.title || playerService.artist) playerService.switchSession(back)
            }
        }
    }
    WeatherForecast { id: weather; locationId: "weather"; units: "metric"; hideDecimal: true }
    Loader {
        id: perfLoader
        active: dash.visible && (!dash.desktop || dash.currentTab === 0 || dash.currentTab === 2)
        sourceComponent: QtObject {
            property CpuMonitor cpu: CpuMonitor { updateInterval: 2000 }
            property MemoryMonitor mem: MemoryMonitor { updateInterval: 2000 }
            property GpuMonitor gpu: GpuMonitor { gpuIndex: 0; updateInterval: 2000 }
            property DiskMonitor disk: DiskMonitor {}
            property NetworkTrafficMonitor net: NetworkTrafficMonitor { updateInterval: 1500 }
        }
    }
    readonly property real cpuPct: Math.round(perfLoader.item?.cpu?.data?.percent?.total ?? 0)
    readonly property real memPct: Math.round(perfLoader.item?.mem?.data?.virtual?.percent ?? 0)
    readonly property real gpuPct: Math.round(perfLoader.item?.gpu?.data?.utilization ?? 0)
    readonly property real diskPct: Math.round(perfLoader.item?.disk?.drives?.[0]?.percent ?? 0)

    component StatCard: Rectangle {
        id: sc
        property string heading: ""
        property string accentText: ""
        property string subText: ""
        property color tone: dash.kit.face
        radius: 11
        color: sc.tone
        border.width: 2; border.color: dash.kit.ink
    }

    Item {
        id: frame
        width: dash.cardWidth + dash.shadowSize
        height: dash.cardHeight + dash.shadowSize
        opacity: dash.reveal
        scale: Motion.zoom(dash.reveal)
        transform: Translate {
            x: dash.effectiveEdge === "left" ? -Motion.slide(dash.reveal) : dash.effectiveEdge === "right" ? Motion.slide(dash.reveal) : 0
            y: dash.effectiveEdge === "top" ? -Motion.slide(dash.reveal) : dash.effectiveEdge === "bottom" ? Motion.slide(dash.reveal) : 0
        }


        HoverHandler { id: bodyHover }

        // Offset neo-brutalist slab shadow (floating mode)
        Rectangle {
            visible: dash.shadowSize > 0
            x: dash.kit.shadow; y: dash.kit.shadow
            width: dash.cardWidth; height: dash.cardHeight
            radius: 16
            color: dash.kit.slab
            border.width: 2; border.color: dash.kit.ink
        }

        // Main dashboard container
        Rectangle {
            id: dashSurface
            width: dash.cardWidth; height: dash.cardHeight
            radius: 16
            topLeftRadius: dash.connected && (dash.effectiveEdge === "top" || dash.effectiveEdge === "left") ? 0 : 16
            topRightRadius: dash.connected && (dash.effectiveEdge === "top" || dash.effectiveEdge === "right") ? 0 : 16
            bottomLeftRadius: dash.connected && (dash.effectiveEdge === "bottom" || dash.effectiveEdge === "left") ? 0 : 16
            bottomRightRadius: dash.connected && (dash.effectiveEdge === "bottom" || dash.effectiveEdge === "right") ? 0 : 16
            color: dash.desktop ? dash.kit.paper : Qt.alpha(dash.kit.paper, Skin.popupOpacity)
            border.width: 2; border.color: dash.kit.ink

            // Crisp accent dock strip along the attached bar/frame edge (matches Card.qml)
            Rectangle {
                objectName: "dashboard-connect-strip"
                visible: dash.connected && ["top", "bottom", "left", "right"].includes(dash.effectiveEdge)
                color: dash.kit.accent
                x: dash.effectiveEdge === "right" ? parent.width - 5 : 2
                y: dash.effectiveEdge === "bottom" ? parent.height - 5 : 2
                width: (dash.effectiveEdge === "left" || dash.effectiveEdge === "right") ? 3 : Math.max(0, parent.width - 4)
                height: (dash.effectiveEdge === "top" || dash.effectiveEdge === "bottom") ? 3 : Math.max(0, parent.height - 4)
            }

            Column {
                id: bodyCol
                x: 16; y: 14
                width: parent.width - 32
                spacing: 14

                // ==================== TOP HEADER + TAB BAR ====================
                Item {
                    width: parent.width; height: 42

                    // Segmented Tab Strip (drag any tab left/right or toggle Arrange mode to reorder)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: tabRow.implicitWidth + 8
                        height: 40; radius: 10
                        color: dash.kit.inset
                        border.width: 2; border.color: dash.reorderingTabs ? dash.kit.yellow : dash.kit.ink
                        Row {
                            id: tabRow
                            anchors.centerIn: parent
                            spacing: 4
                            Repeater {
                                model: dash.tabItems
                                delegate: Item {
                                    id: tWrap
                                    required property var modelData
                                    required property int index
                                    readonly property bool active: (dash.currentTab === 4 ? 0 : dash.currentTab) === modelData.tab
                                    readonly property bool showArrows: dash.reorderingTabs && active && dash.tabItems.length > 1
                                    width: tBtn.width
                                    height: 32

                                    AbstractButton {
                                        id: tBtn
                                        objectName: "dash-tab-" + tWrap.modelData.id
                                        height: 32
                                        width: tInner.implicitWidth + 20 - (dash.narrowTabs ? 0 : dash.paddingCut)
                                        Accessible.name: tWrap.modelData.label
                                        Accessible.checkable: true; Accessible.checked: tWrap.active
                                        activeFocusOnTab: true
                                        Keys.onReturnPressed: clicked()
                                        readonly property bool expanded: !dash.narrowTabs || tWrap.active || visualFocus
                                        property real progress: expanded ? 1 : 0
                                        Behavior on progress {
                                            enabled: dash.visible && !tabDrag.active
                                            NumberAnimation { duration: Motion.ms(180); easing.type: Easing.OutCubic }
                                        }
                                        ToolTip.visible: (dash.narrowTabs || dash.reorderingTabs) && hovered
                                        ToolTip.text: dash.reorderingTabs ? (tWrap.modelData.label + " (Drag or click arrows to reorder)") : tWrap.modelData.label
                                        background: Rectangle {
                                            radius: 7
                                            color: tWrap.active ? dash.kit.yellow : (tBtn.hovered || tBtn.visualFocus) ? dash.kit.highlight : "transparent"
                                            Behavior on color { ColorAnimation { duration: Motion.ms(140) } }
                                            border.width: tWrap.active ? 2 : (dash.reorderingTabs ? 1 : 0)
                                            border.color: dash.kit.ink
                                        }
                                        contentItem: Item {
                                            anchors.fill: parent
                                            Row {
                                                id: tInner
                                                anchors.centerIn: parent; spacing: 0
                                                Text {
                                                    visible: tWrap.showArrows && tWrap.index > 0
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    rightPadding: 6; text: "‹"
                                                    font.family: "Segoe UI"; font.pixelSize: 14; font.weight: Font.Black
                                                    color: Skin.readable(dash.kit.yellow)
                                                    MouseArea {
                                                        objectName: "dash-tab-left-" + tWrap.modelData.id
                                                        anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                                                        onClicked: dash.moveDashboardTab(tWrap.index, -1)
                                                    }
                                                }
                                                IconGlyph {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    glyph: tWrap.modelData.icon
                                                    font.family: dash.kit.iconFont.family; font.pixelSize: 13
                                                    color: tWrap.active ? Skin.readable(dash.kit.yellow) : dash.kit.text
                                                }
                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    objectName: "dash-label-" + tWrap.modelData.id
                                                    width: implicitWidth * tBtn.progress
                                                    leftPadding: 4; clip: true
                                                    opacity: tBtn.progress
                                                    text: tWrap.modelData.label
                                                    font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                                                    color: tWrap.active ? Skin.readable(dash.kit.yellow) : dash.kit.text
                                                }
                                                Text {
                                                    visible: tWrap.showArrows && tWrap.index + 1 < dash.tabItems.length
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    leftPadding: 6; text: "›"
                                                    font.family: "Segoe UI"; font.pixelSize: 14; font.weight: Font.Black
                                                    color: Skin.readable(dash.kit.yellow)
                                                    MouseArea {
                                                        objectName: "dash-tab-right-" + tWrap.modelData.id
                                                        anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                                                        onClicked: dash.moveDashboardTab(tWrap.index, 1)
                                                    }
                                                }
                                            }
                                        }
                                        onClicked: { dash.pinForInput(); dash.currentTab = tWrap.modelData.tab }

                                        // Direct drag-to-reorder on the tab strip
                                        DragHandler {
                                            id: tabDrag
                                            target: null
                                            yAxis.enabled: false
                                            property real startX: 0
                                            onActiveChanged: {
                                                if (active) {
                                                    dash.pinForInput()
                                                    dash.currentTab = tWrap.modelData.tab
                                                    startX = centroid.scenePosition.x
                                                }
                                            }
                                            onTranslationChanged: {
                                                if (!active) return
                                                const dx = centroid.scenePosition.x - startX
                                                if (dx > 30 && tWrap.index + 1 < dash.tabItems.length) {
                                                    startX = centroid.scenePosition.x
                                                    dash.moveDashboardTab(tWrap.index, 1)
                                                } else if (dx < -30 && tWrap.index > 0) {
                                                    startX = centroid.scenePosition.x
                                                    dash.moveDashboardTab(tWrap.index, -1)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Right action buttons
                    Row {
                        id: headerActions
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        Raised {
                            objectName: "dash-arrange-tabs"
                            visible: dash.tabItems.length > 1
                            look: dash.kit; width: 32; height: 32
                            glyph: dash.reorderingTabs ? "\ue73e" : "\ue8ab"
                            fill: dash.reorderingTabs ? dash.kit.yellow : dash.kit.face
                            Accessible.name: dash.reorderingTabs ? "Done rearranging tabs" : "Rearrange dashboard tabs"
                            ToolTip.visible: hovered; ToolTip.text: dash.reorderingTabs ? "Done rearranging tabs" : "Rearrange tabs"
                            onClicked: { dash.pinForInput(); dash.reorderingTabs = !dash.reorderingTabs }
                        }
                        Raised {
                            objectName: "dash-settings"
                            look: dash.kit; width: 32; height: 32
                            glyph: "\ue713"
                            Accessible.name: "Dashboard settings"
                            onClicked: { dash.closeDashboard(); Shell.openSettingsPage(16) }
                        }
                        Rectangle {
                            objectName: "dashboard-grip"
                            visible: dash.desktop
                            width: 32; height: 32; radius: 7
                            color: dash.kit.face; border.width: 2; border.color: dash.kit.ink
                            Text { anchors.centerIn: parent; font: dash.kit.iconFont; color: dash.kit.text; text: "\ue7c2" }
                        }
                        Raised {
                            objectName: "dash-close"
                            visible: !dash.desktop
                            look: dash.kit; width: 32; height: 32
                            glyph: "\ue8bb"
                            fill: dash.kit.coral
                            Accessible.name: "Close dashboard"
                            onClicked: dash.closeDashboard()
                        }
                    }
                }

                Rectangle {
                    id: calendarPanel
                    visible: dash.currentTab === 4
                    width: parent.width; height: Math.min(360, dash.availableHeight - 96)
                    radius: 12; color: dash.kit.face; border.width: 2; border.color: dash.kit.ink
                    Row {
                        anchors { left: parent.left; top: parent.top; margins: 14 }
                        spacing: 8
                        Raised {
                            look: dash.kit; glyph: "\ue72b"; width: 32; Accessible.name: "Back to dashboard"
                            onClicked: dash.currentTab = 0
                        }
                        Raised {
                            look: dash.kit; label: "Agenda"; glyph: "\ue8fd"
                            fill: !dash.feeds ? dash.kit.yellow : dash.kit.inset
                            onClicked: dash.calendar(false)
                        }
                        Raised {
                            look: dash.kit; label: "Calendars"; glyph: "\ue895"
                            fill: dash.feeds ? dash.kit.yellow : dash.kit.inset
                            onClicked: dash.feeds = true
                        }
                    }
                    Raised {
                        anchors { right: parent.right; top: parent.top; margins: 14 }
                        look: dash.kit; label: "Manage"; glyph: "\ue713"; fill: dash.kit.sky
                        objectName: "dashboard-calendar-settings"
                        Accessible.name: "Manage events and calendars in settings"
                        onClicked: { dash.closeDashboard(); Shell.openSettingsPage(18) }
                    }
                    Rectangle { x: 14; y: 58; width: parent.width - 28; height: 1; color: dash.kit.ink }
                    Flickable {
                        visible: dash.feeds
                        x: 16; y: 70; width: parent.width - 24; height: parent.height - 82
                        contentHeight: feedPanel.implicitHeight + 6; clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: BrutScrollBar { look: dash.kit }
                        CalendarFeeds { id: feedPanel; width: parent.width - 12; kit: dash.kit }
                    }
                    Item {
                        visible: !dash.feeds
                        x: 14; y: 70; width: parent.width - 26; height: parent.height - 82
                        Text {
                            width: parent.width - 130; height: 30; verticalAlignment: Text.AlignVCenter
                            text: dash.pickedDay ? Qt.formatDate(dash.pickedDay, "dddd, d MMMM") : "Upcoming events"
                            font: dash.kit.strongFont; color: dash.kit.text
                        }
                        Raised {
                            visible: !!dash.pickedDay; anchors { right: parent.right; rightMargin: 5 }
                            label: "All upcoming"; look: dash.kit; onClicked: dash.calendar(false)
                        }
                        ListView {
                            objectName: "dash-upcoming"
                            y: 38; width: parent.width; height: parent.height - 38
                            model: visible ? dash.agendaItems : []
                            clip: true; spacing: 8
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: BrutScrollBar { look: dash.kit }
                            delegate: Rectangle {
                                id: eventRow
                                required property var modelData
                                width: ListView.view.width - 14; height: 64
                                radius: 9; color: dash.kit.inset; border.width: 1; border.color: dash.kit.ink
                                Rectangle {
                                    x: 9; y: 8; width: 66; height: 48; radius: 7
                                    color: eventRow.modelData.editable ? dash.kit.green : dash.kit.sky
                                    border.width: 2; border.color: dash.kit.ink
                                    Text {
                                        anchors.centerIn: parent; color: Skin.readable(parent.color); font: dash.kit.strongFont
                                        text: Qt.formatDate(new Date(eventRow.modelData.start),"d MMM")
                                    }
                                }
                                Column {
                                    x: 88; width: parent.width - 102; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                                    Text {
                                        width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                                        text: eventRow.modelData.title; font: dash.kit.strongFont; color: dash.kit.text
                                    }
                                    Text {
                                        width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                                        text: (eventRow.modelData.allDay ? "All day" : Qt.formatTime(new Date(eventRow.modelData.start), "HH:mm"))
                                            + "   ·   " + (AgendaStore.calendars.find(c => c.id === eventRow.modelData.source)?.name || "Local calendar")
                                            + (eventRow.modelData.location ? "   ·   " + eventRow.modelData.location : "")
                                        font: dash.kit.smallFont; color: dash.kit.secondary
                                    }
                                }
                            }
                            footer: Column {
                                width: ListView.view.width - 14; spacing: 10
                                topPadding: dash.agendaItems.length ? 6 : 24
                                Text {
                                    visible: !dash.agendaItems.length; anchors.horizontalCenter: parent.horizontalCenter
                                    text: dash.pickedDay ? "Nothing scheduled for this day" : dash.months === 1 ? "No events in the next month" : "No events in the next " + dash.months + " months"
                                    font: dash.kit.strongFont; color: dash.kit.secondary
                                }
                                Raised {
                                    visible: !dash.pickedDay && dash.months < 120
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    look: dash.kit; label: "Show 3 more months"; height: 30
                                    onClicked: dash.months += 3
                                }
                            }
                        }
                    }
                }

                Flickable {
                    id: pages
                    visible: dash.currentTab !== 4
                    width: parent.width
                    height: Math.min(pageColumn.implicitHeight, dash.availableHeight - 90)
                    contentHeight: pageColumn.implicitHeight
                    interactive: contentHeight > height
                    clip: interactive
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: BrutScrollBar { look: dash.kit; visible: pages.interactive }
                    SmoothWheel { flickable: pages; step: 96; enabled: pages.interactive }
                    Connections {
                        target: dash
                        function onCurrentTabChanged() { pages.contentY = 0 }
                    }
                    Column {
                        id: pageColumn
                        width: pages.width
                        // ==================== TAB 0: OVERVIEW ====================
                        Row {
                            visible: dash.currentTab === 0
                            objectName: "dash-page-overview"
                            width: parent.width
                            spacing: 12

                            // Left Column: Clock + Calendar + Quick Launchers
                            Column {
                                width: Math.floor((parent.width - 12) * 0.44)
                                spacing: 10

                                // Split time and a tear-off date block.
                                Rectangle {
                                    width: parent.width; height: 92; radius: 12
                                    color: dash.kit.inset
                                    border.width: 2; border.color: dash.kit.ink
                                    Row {
                                        anchors.centerIn: parent; spacing: 6
                                        Repeater {
                                            model: ["HH", "mm"]
                                            delegate: Rectangle {
                                                required property string modelData
                                                width: Math.floor((calCol.width - 104)/2); height: 60; radius: 10
                                                Text {
                                                    visible: parent.modelData === "HH"
                                                    anchors.left: parent.right; anchors.leftMargin: 0
                                                    anchors.verticalCenter: parent.verticalCenter; width: 6
                                                    text: ":"; font.bold: true; color: dash.kit.text
                                                    horizontalAlignment: Text.AlignHCenter
                                                }
                                                color: modelData === "HH" ? dash.kit.sky : dash.kit.paper
                                                border.width: 2; border.color: dash.kit.ink
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: Qt.formatTime(dash.now, parent.modelData)
                                                    font.family: "Cascadia Mono"; font.pixelSize: Math.min(32, parent.width * 0.52); font.bold: true
                                                    color: Skin.readable(parent.color, parent.modelData === "HH" ? dash.kit.onFill : dash.kit.text)
                                                }
                                            }
                                        }
                                        Rectangle {
                                            width: 92; height: 60; radius: 9; color: dash.kit.paper; border.width: 2; border.color: dash.kit.ink
                                            Rectangle {
                                                width: parent.width; height: 24; topLeftRadius: 9; topRightRadius: 9
                                                color: dash.kit.yellow; border.width: 2; border.color: dash.kit.ink
                                                Text { anchors.centerIn: parent; text: Qt.formatDate(dash.now,"dddd").toUpperCase(); font: dash.kit.smallFont; color: Skin.readable(parent.color) }
                                            }
                                            Text { y: 30; anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDate(dash.now,"MMM d"); font: dash.kit.strongFont; color: dash.kit.text }
                                        }
                                    }
                                }

                                // Compact Month Calendar card
                                Rectangle {
                                    width: parent.width; height: calCol.implicitHeight + 20; radius: 12
                                    color: dash.kit.face
                                    border.width: 2; border.color: dash.kit.ink
                                    AgendaMonth {
                                        id: calCol
                                        x: 12; y: 10; width: parent.width - 24
                                        compact: true; kit: dash.kit; day: new Date(AgendaStore.today + "T12:00:00")
                                        onSyncRequested: dash.calendar(true)
                                        onAgendaRequested: dash.calendar(false)
                                        onPicked: value => { dash.calendar(false); dash.pickedDay = value }
                                    }
                                }

                                Rectangle {
                                    visible: dash.desktop || (dash.display?.height ?? 0) >= 620
                                    width: parent.width; height: 53; radius: 10
                                    TapHandler { onTapped: dash.calendar(false) }
                                    color: dash.kit.face; border.width: 2; border.color: dash.kit.ink
                                    Column {
                                        x: 13; anchors.verticalCenter: parent.verticalCenter; width: parent.width-26; spacing: 4
                                        Text {
                                            color: dash.kit.secondary; font: dash.kit.smallFont
                                            text: dash.upcoming.length ? "Up next   ·   " + Qt.formatDateTime(new Date(dash.upcoming[0].start), dash.upcoming[0].allDay ? "ddd d MMM" : "ddd d MMM HH:mm") : "Up next"
                                        }
                                        Text {
                                            width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                                            color: dash.kit.text; font: dash.kit.strongFont
                                            text: dash.upcoming[0]?.title || "No events in the next month"
                                        }
                                    }
                                }

                                // Quick launch buttons (auto-collapses to compact icon buttons when 4+ shortcuts or narrow)
                                Flow {
                                    id: dashboardButtons
                                    objectName: "dashboard-shortcuts"
                                    readonly property var actions: Model.quickMenu(Shell.state, "dashboard")
                                    readonly property bool iconOnly: actions.length > 3 || ((width + 6) / Math.max(1, actions.length) - 6) < 88
                                    readonly property int perRow: iconOnly ? Math.min(actions.length, Math.max(4, Math.floor((width + 6) / 42))) : Math.max(1, actions.length)
                                    readonly property real btnW: (width + 6) / Math.max(1, perRow) - 6
                                    visible: actions.length > 0
                                    width: parent.width; spacing: 6
                                    Repeater {
                                        model: dashboardButtons.actions
                                        delegate: Raised {
                                            required property var modelData
                                            objectName: "dashboard-" + modelData.id
                                            look: dash.kit
                                            width: Math.floor(dashboardButtons.btnW)
                                            height: 32
                                            image: modelData.image ?? ""
                                            glyph: image ? "" : modelData.icon
                                            glyphSize: dashboardButtons.iconOnly ? 14 : 13
                                            label: dashboardButtons.iconOnly ? "" : modelData.name
                                            Accessible.name: modelData.name
                                            ToolTip.visible: hovered; ToolTip.text: modelData.name
                                            fill: dash.kit[modelData.tone]
                                            onClicked: {
                                                dash.closeDashboard()
                                                Shell.runQuickAction(modelData.id, dash.display, dash.effectiveEdge, dash.effectiveAlign, dash.triggerRect)
                                            }
                                        }
                                    }
                                }
                            }

                            // Right Column: Weather summary + System Meters + Now Playing
                            Column {
                                width: Math.floor((parent.width - 12) * 0.56)
                                spacing: 10

                                // Weather summary card
                                Rectangle {
                                    id: weatherSummary
                                    readonly property color foreground: Skin.readable(color)
                                    width: parent.width; height: 84; radius: 12
                                    color: dash.kit.sky
                                    border.width: 2; border.color: dash.kit.ink
                                    MouseArea { enabled: dash.hasTab(3); anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { dash.pinForInput(); dash.currentTab = 3 } }
                                    Row {
                                        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                                        spacing: 12
                                        Image {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 48; height: 48; sourceSize: Qt.size(96, 96)
                                            source: WeatherIcons.picture(weather.condition)
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            id: summaryTemp
                                            text: weather.ready ? (weather.values.temp ?? "--") : "--"
                                            font.family: "Segoe UI"; font.pixelSize: 32; font.weight: Font.Black
                                            color: weatherSummary.foreground
                                        }
                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: Math.max(40, weatherSummary.width - summaryTemp.width - 100); spacing: 2
                                            Text {
                                                width: parent.width; elide: Text.ElideRight
                                                text: weather.hasLocation ? (weather.location.name || "Weather") : "Set location"
                                                font: dash.kit.strongFont; color: weatherSummary.foreground
                                            }
                                            Text {
                                                width: parent.width; elide: Text.ElideRight
                                                text: weather.ready ? (weather.values.condition_text ?? "") : "Click for forecast"
                                                font: dash.kit.smallFont; color: weatherSummary.foreground
                                            }
                                            Text {
                                                width: parent.width; elide: Text.ElideRight; visible: weather.ready
                                                text: (weather.values.feelslike ? "Feels " + weather.values.feelslike + "  ·  " : "")
                                                    + "H " + (weather.values.max_temp ?? "—") + "  L " + (weather.values.min_temp ?? "—")
                                                font: dash.kit.smallFont; color: weatherSummary.foreground
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    width: parent.width; height: 119; radius: 12
                                    color: dash.kit.face; border.width: 2; border.color: dash.kit.ink
                                    Column {
                                        width: parent.width - 32; anchors.centerIn: parent; spacing: 6
                                        Repeater {
                                            model: ["CPU","RAM","GPU","DISK"]
                                            delegate: Row {
                                                id: meter
                                                required property int index
                                                required property string modelData
                                                readonly property real pct: Math.max(0,Math.min(100,[dash.cpuPct,dash.memPct,dash.gpuPct,dash.diskPct][index]))
                                                width: parent.width; spacing: 8; height: 19
                                                Text { width: 39; font: dash.kit.strongFont; color: dash.kit.text; text: meter.modelData }
                                                Row {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    spacing: 3
                                                    Repeater {
                                                        model: 17
                                                        delegate: Rectangle {
                                                            required property int index
                                                            width: (meter.width - 147)/17; height: 13; radius: 3
                                                            color: index < Math.round(17*meter.pct/100) ? [dash.kit.green,dash.kit.purple,dash.kit.orange,dash.kit.teal][meter.index] : dash.kit.inset
                                                            border.width: 1; border.color: dash.kit.ink
                                                            Behavior on color { ColorAnimation { duration: Motion.ms(170) } }
                                                        }
                                                    }
                                                }
                                                Text { width: 44; horizontalAlignment: Text.AlignRight; font: dash.kit.strongFont; color: dash.kit.text; text: meter.pct + "%" }
                                            }
                                        }
                                    }
                                    MouseArea { enabled: dash.hasTab(2); anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { dash.pinForInput(); dash.currentTab = 2 } }
                                }

                                // Now Playing mini-card
                                Rectangle {
                                    id: dashMiniMedia
                                    readonly property color cardBg: dash.hasMedia ? (Skin.isDark ? dash.kit.face : dash.kit.pink) : dash.kit.inset
                                    readonly property color cardFg: Skin.readable(cardBg, dash.hasMedia && !Skin.isDark ? dash.kit.onFill : dash.kit.text)
                                    readonly property color cardSub: Skin.readable(cardBg, dash.hasMedia && !Skin.isDark ? dash.kit.onFill : dash.kit.secondary)
                                    width: parent.width; height: 84; radius: 12
                                    color: cardBg
                                    PlaybackSlider {
                                        objectName: "dash-overview-seek"
                                        x: 10; y: parent.height - height
                                        width: parent.width - 20
                                        compact: true
                                        foreground: dashMiniMedia.cardFg
                                    }
                                    border.width: 2; border.color: dash.kit.ink
                                    WheelHandler {
                                        onWheel: event => {
                                            const delta = event.angleDelta.y || event.angleDelta.x
                                            if (delta !== 0 && typeof playerService.switchSession === "function")
                                                playerService.selection.choose(delta > 0 ? -1 : 1)
                                        }
                                    }
                                    Row {
                                        anchors { fill: parent; margins: 12 }
                                        spacing: 10
                                        Rectangle {
                                            width: 58; height: 58; radius: 8
                                            color: dash.kit.paper; border.width: 2; border.color: dash.kit.ink; clip: true
                                            Image {
                                                anchors.fill: parent
                                                cache: false
                                                // Keep YASB media art on the GUI thread to avoid a Qt image lock / Python GIL deadlock.
                                                asynchronous: false
                                                source: dash.hasMedia && !dash.mediaArtRefreshing ? playerService.thumbnail : ""
                                                fillMode: Image.PreserveAspectCrop
                                                Text {
                                                    visible: parent.status !== Image.Ready; anchors.centerIn: parent
                                                    text: "\ue8d6"; font.family: dash.kit.iconFont.family; font.pixelSize: 22; color: dash.kit.text
                                                }
                                            }
                                        }
                                        Column {
                                            width: parent.width - 196; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                                            Text {
                                                width: parent.width; elide: Text.ElideRight
                                                text: dash.hasMedia ? (playerService.title || playerService.appName)
                                                    : playerService.selection.blocked ? ("Waiting for " + (playerService.selection.mediaApp || "selected app"))
                                                    : "Nothing playing"
                                                textFormat: Text.PlainText
                                                font: dash.kit.strongFont; color: dashMiniMedia.cardFg
                                            }
                                            Text {
                                                width: parent.width; elide: Text.ElideRight
                                                text: dash.hasMedia ? (playerService.artist || playerService.appName)
                                                    : playerService.selection.blocked ? "Enforce rule active" : "~"
                                                textFormat: Text.PlainText
                                                font: dash.kit.smallFont; color: dashMiniMedia.cardSub
                                            }
                                        }
                                        Row {
                                            visible: dash.hasMedia
                                            anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                            Raised { look: dash.kit; width: 34; height: 34; glyph: "\uf8ac"; enabled: playerService.canPrevious; onClicked: playerService.previous() }
                                            Raised { look: dash.kit; width: 38; height: 34; glyph: playerService.playing ? "\uf8ae" : "\uf5b0"; fill: dash.kit.yellow; enabled: playerService.canPlayPause; onClicked: playerService.playPause() }
                                            Raised { look: dash.kit; width: 34; height: 34; glyph: "\uf8ad"; enabled: playerService.canNext; onClicked: playerService.next() }
                                        }
                                    }
                                }
                                Rectangle {
                                    objectName: "dash-overview-volume"
                                    VolumeWheel {}
                                    visible: dash.desktop || (dash.display?.height ?? 0) >= 620
                                    width: parent.width; height: 50; radius: 10; color: dash.kit.face
                                    border.width: 2; border.color: dash.kit.ink
                                    Row {
                                        x: 10; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 20; spacing: 10
                                        Raised {
                                            look: dash.kit; glyph: audio.muted ? "\ue74f" : "\ue767"; fill: dash.kit.sky; width: 34
                                            Accessible.name: "Toggle mute"; onClicked: audio.toggleMute()
                                        }
                                        BrutSlider {
                                            look: dash.kit; from: 0; to: 100; stepSize: 1; value: audio.volume
                                            width: parent.width - 106; anchors.verticalCenter: parent.verticalCenter
                                            Accessible.name: "Volume"; onMoved: audio.setVolume(Math.round(value))
                                        }
                                        Text { anchors.verticalCenter: parent.verticalCenter; text: audio.volume+"%"; font: dash.kit.strongFont; color: dash.kit.text }
                                    }
                                }
                            }
                        }

                        // ==================== TAB 1: MEDIA ====================
                        Column {
                            visible: dash.currentTab === 1
                            objectName: "dash-page-media"
                            width: parent.width
                            spacing: 12

                            Rectangle {
                                id: dashBigMedia
                                readonly property color cardBg: dash.hasMedia ? (Skin.isDark ? dash.kit.face : dash.kit.pink) : dash.kit.inset
                                readonly property color cardFg: Skin.readable(cardBg, dash.hasMedia && !Skin.isDark ? dash.kit.onFill : dash.kit.text)
                                readonly property color cardSub: Skin.readable(cardBg, dash.hasMedia && !Skin.isDark ? dash.kit.onFill : dash.kit.secondary)
                                width: parent.width; height: 156; radius: 12
                                color: cardBg
                                border.width: 2; border.color: dash.kit.ink
                                WheelHandler {
                                    onWheel: event => {
                                        const delta = event.angleDelta.y || event.angleDelta.x
                                        if (delta !== 0 && typeof playerService.switchSession === "function")
                                            playerService.selection.choose(delta > 0 ? -1 : 1)
                                    }
                                }
                                Row {
                                    anchors { fill: parent; margins: 16 }
                                    spacing: 16
                                    Rectangle {
                                        width: 120; height: 120; radius: 10
                                        color: dash.kit.paper; border.width: 2; border.color: dash.kit.ink; clip: true
                                        Image {
                                            anchors.fill: parent
                                            cache: false
                                            // Keep YASB media art on the GUI thread to avoid a Qt image lock / Python GIL deadlock.
                                            asynchronous: false
                                            source: dash.hasMedia && !dash.mediaArtRefreshing ? playerService.thumbnail : ""
                                            fillMode: Image.PreserveAspectCrop
                                            Text {
                                                visible: parent.status !== Image.Ready; anchors.centerIn: parent
                                                text: "\ue8d6"; font.family: dash.kit.iconFont.family; font.pixelSize: 34; color: dash.kit.text
                                            }
                                        }
                                    }
                                    Column {
                                        width: parent.width - 140; anchors.verticalCenter: parent.verticalCenter; spacing: 7
                                        Text {
                                            width: parent.width; elide: Text.ElideRight
                                            text: dash.hasMedia ? (playerService.title || playerService.appName)
                                                : playerService.selection.blocked ? ("Waiting for " + (playerService.selection.mediaApp || "selected app"))
                                                : "No active media session"
                                            textFormat: Text.PlainText
                                            font.family: "Segoe UI"; font.pixelSize: 18; font.weight: Font.Black
                                            color: dashBigMedia.cardFg
                                        }
                                        Text {
                                            width: parent.width; elide: Text.ElideRight
                                            text: dash.hasMedia ? ((playerService.artist || "Unknown artist") + (playerService.appName ? ("  ·  " + playerService.appName) : ""))
                                                : playerService.selection.blocked ? "Playback source rule is set to Enforce"
                                                : "Play music or video to see artwork and controls"
                                            textFormat: Text.PlainText
                                            font: dash.kit.strongFont
                                            color: dashBigMedia.cardSub
                                        }
                                        // Progress bar
                                        Column {
                                            visible: dash.hasMedia && playerService.duration > 0
                                            width: parent.width; spacing: 3
                                            PlaybackSlider {
                                                id: mediaSeek
                                                objectName: "dash-media-seek"
                                                width: parent.width
                                                foreground: dashBigMedia.cardFg
                                            }
                                            Item {
                                                width: parent.width; height: 14
                                                Text { text: dash.fmtTime(mediaSeek.value); font: dash.kit.smallFont; color: dashBigMedia.cardSub }
                                                Text { anchors.right: parent.right; text: dash.fmtTime(playerService.duration); font: dash.kit.smallFont; color: dashBigMedia.cardSub }
                                            }
                                        }
                                        Row {
                                            visible: dash.hasMedia; spacing: 8
                                            Raised { look: dash.kit; width: 40; height: 34; glyph: "\uf8ac"; enabled: playerService.canPrevious; onClicked: playerService.previous() }
                                            Raised { look: dash.kit; height: 34; glyph: playerService.playing ? "\uf8ae" : "\uf5b0"; label: playerService.playing ? "Pause" : "Play"; fill: dash.kit.yellow; enabled: playerService.canPlayPause; onClicked: playerService.playPause() }
                                            Raised { look: dash.kit; width: 40; height: 34; glyph: "\uf8ad"; enabled: playerService.canNext; onClicked: playerService.next() }
                                            Raised {
                                                visible: (playerService.sessionCount ?? 0) > 1
                                                look: dash.kit; height: 34; glyph: "\ue8ab"; label: "Source"
                                                onClicked: playerService.selection.choose(1)
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width; height: 58; radius: 12
                                color: dash.kit.face; border.width: 2; border.color: dash.kit.ink
                                Row {
                                    x: 14; y: 12; width: parent.width - 28; spacing: 12
                                    Item {
                                        objectName: "dash-media-volume"
                                        width: parent.width - output.width - 12; height: 34
                                        VolumeWheel {}
                                        Raised {
                                            look: dash.kit; width: 38; height: 34
                                            glyph: audio.muted ? "\ue74f" : "\ue767"
                                            Accessible.name: "Toggle mute"; onClicked: audio.toggleMute()
                                        }
                                        BrutSlider {
                                            x: 50; width: parent.width - 108; anchors.verticalCenter: parent.verticalCenter
                                            look: dash.kit; from: 0; to: 100; stepSize: 1; value: audio.volume
                                            Accessible.name: "Volume"; onMoved: audio.setVolume(Math.round(value))
                                        }
                                        Text {
                                            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                            text: audio.volume + "%"; font: dash.kit.strongFont; color: dash.kit.text
                                        }
                                    }
                                    ComboBox {
                                        id: output
                                        objectName: "dashboard-output"
                                        width: Math.min(298, parent.width * 0.42); height: 34
                                        Accessible.name: "Output device"
                                        model: Array.from(audio.devices ?? [])
                                        textRole: "name"
                                        enabled: count > 0
                                        currentIndex: model.findIndex(d => d.current)
                                        onActivated: index => { if (model[index]) audio.setDevice(model[index].id) }
                                        onPressedChanged: if (pressed) dash.pinForInput()
                                        leftPadding: 12; rightPadding: 30
                                        background: Rectangle {
                                            color: output.hovered || output.visualFocus ? dash.kit.highlight : dash.kit.paper
                                            radius: 9; border.width: 2; border.color: dash.kit.ink
                                        }
                                        contentItem: Text {
                                            text: output.currentText || audio.deviceName || "Select output"
                                            font: dash.kit.strongFont; color: dash.kit.text; elide: Text.ElideRight
                                            verticalAlignment: Text.AlignVCenter; textFormat: Text.PlainText
                                        }
                                        indicator: Text {
                                            x: output.width - 23; anchors.verticalCenter: parent.verticalCenter
                                            text: output.popup.visible ? "\ue70e" : "\ue70d"
                                            font.family: dash.kit.iconFont.family; color: dash.kit.text
                                        }
                                        delegate: ItemDelegate {
                                            required property int index
                                            required property var modelData
                                            width: output.width - 12; height: 36
                                            highlighted: output.highlightedIndex === index
                                            contentItem: Text {
                                                text: modelData.name; elide: Text.ElideRight; textFormat: Text.PlainText
                                                color: modelData.current ? Skin.readable(dash.kit.green) : dash.kit.text; font: dash.kit.strongFont
                                            }
                                            background: Rectangle {
                                                radius: 6
                                                color: parent.modelData.current ? dash.kit.green : parent.highlighted ? dash.kit.highlight : dash.kit.paper
                                            }
                                        }
                                        popup: Popup {
                                            y: -height - 4; width: output.width; padding: 6
                                            height: Math.min(5, output.count) * 36 + 12
                                            contentItem: ListView {
                                                clip: true; model: output.delegateModel
                                                currentIndex: output.highlightedIndex
                                                ScrollBar.vertical: BrutScrollBar { look: dash.kit }
                                            }
                                            background: Rectangle {
                                                radius: 10; border.width: 2; border.color: dash.kit.ink; color: dash.kit.paper
                                            }
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                visible: dash.lyricsConfig.dashboard && (dashLyrics.shown || dashLyrics.searchOpen)
                                width: parent.width
                                height: dashLyrics.preferredHeight + (dashLyrics.preferredHeight > 0 ? 14 : 0)
                                radius: 12; color: dash.kit.face; border.width: 2; border.color: dash.kit.ink
                                LyricsPanel {
                                    id: dashLyrics
                                    objectName: "dashboard-lyrics-panel"
                                    anchors { fill: parent; margins: 7 }
                                    maxHeight: Math.min(164, Math.max(96, dash.availableHeight - 338))
                                    mediaPlayer: playerService; ink: dash.kit.text
                                    fetch: dash.visible && dash.currentTab === 1 && dash.lyricsConfig.dashboard && (dash.hasMedia || !!dashLyrics.preferredApp)
                                    onInputFocused: dash.pinForInput()
                                }
                            }
                            Item {
                                visible: dash.lyricsConfig.dashboard && !dashLyrics.shown && !dashLyrics.searchOpen
                                width: parent.width; height: 28
                                Raised {
                                    anchors.right: parent.right
                                    look: dash.kit; height: 28; glyph: "\ue721"; label: "Search lyrics"
                                    onClicked: { dash.pinForInput(); dashLyrics.openSearch() }
                                }
                            }
                        }

                        // ==================== TAB 2: PERFORMANCE ====================
                        Column {
                            visible: dash.currentTab === 2
                            objectName: "dash-page-perf"
                            width: parent.width
                            spacing: 12

                            // Customize toggle header
                            Item {
                                width: parent.width; height: 28
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "System performance & storage"
                                    font: dash.kit.strongFont; color: dash.kit.secondary
                                }
                                Raised {
                                    objectName: "dash-perf-customize"
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    look: dash.kit; height: 28
                                    glyph: dash.perfCustomizeOpen ? "\ue73e" : "\ue70f"
                                    label: dash.perfCustomizeOpen ? "Done" : "Customize"
                                    fill: dash.perfCustomizeOpen ? dash.kit.yellow : dash.kit.face
                                    onClicked: { dash.pinForInput(); dash.perfCustomizeOpen = !dash.perfCustomizeOpen }
                                }
                            }

                            // Collapsible inline metric & drive visibility chooser
                            Rectangle {
                                objectName: "dash-perf-picker"
                                visible: dash.perfCustomizeOpen
                                width: parent.width
                                height: perfPickCol.implicitHeight + 18
                                radius: 11
                                color: dash.kit.inset
                                border.width: 2; border.color: dash.kit.ink

                                Column {
                                    id: perfPickCol
                                    x: 12; y: 9; width: parent.width - 24; spacing: 8

                                    Row {
                                        width: parent.width; spacing: 6
                                        Text { text: "Metrics:"; font: dash.kit.smallFont; color: dash.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                                        Repeater {
                                            model: [
                                                { k: "cpu", label: "CPU" },
                                                { k: "memory", label: "Memory" },
                                                { k: "gpu", label: "GPU" },
                                                { k: "storage", label: "Storage" },
                                                { k: "network", label: "Network" }
                                            ]
                                            delegate: Raised {
                                                required property var modelData
                                                objectName: "dash-perf-toggle-" + modelData.k
                                                look: dash.kit; height: 26
                                                label: (dash.perfCfg[modelData.k] ? "✓ " : "") + modelData.label
                                                fill: dash.perfCfg[modelData.k] ? dash.kit.yellow : dash.kit.face
                                                onClicked: {
                                                    const p = {}
                                                    p[modelData.k] = !dash.perfCfg[modelData.k]
                                                    dash.updatePerfCfg(p)
                                                }
                                            }
                                        }
                                    }

                                    Flow {
                                        visible: dash.perfCfg.storage && dash.allDrives.length > 0
                                        width: parent.width; spacing: 6
                                        Text { text: "Drives:"; font: dash.kit.smallFont; color: dash.kit.secondary; height: 26; verticalAlignment: Text.AlignVCenter }
                                        Repeater {
                                            model: dash.allDrives
                                            delegate: Raised {
                                                required property var modelData
                                                readonly property string ltr: String(modelData.letter || "").toUpperCase()
                                                readonly property bool on: dash.perfCfg.drives.length === 0 || dash.perfCfg.drives.includes(ltr)
                                                objectName: "dash-drive-toggle-" + ltr
                                                look: dash.kit; height: 26
                                                label: (on ? "✓ " : "") + ltr + ":"
                                                fill: on ? dash.kit.teal : dash.kit.face
                                                onClicked: dash.toggleDashDrive(ltr)
                                            }
                                        }
                                    }
                                }
                            }

                            // Core CPU / Memory / GPU cards
                            Grid {
                                visible: dash.corePerfCards.length > 0
                                width: parent.width
                                columns: dash.corePerfCards.length === 1 ? 1 : (dash.corePerfCards.length === 3 ? 3 : 2)
                                columnSpacing: 10; rowSpacing: 10
                                Repeater {
                                    model: dash.corePerfCards
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property int cols: dash.corePerfCards.length === 1 ? 1 : (dash.corePerfCards.length === 3 ? 3 : 2)
                                        width: Math.floor((parent.width - 10 * (cols - 1)) / cols); height: 88; radius: 12
                                        color: dash.kit.face; border.width: 2; border.color: dash.kit.ink
                                        Column {
                                            anchors { fill: parent; margins: 11 }
                                            spacing: 5
                                            Item {
                                                width: parent.width; height: 22
                                                Text { text: modelData.title; font: dash.kit.strongFont; color: dash.kit.text; anchors.verticalCenter: parent.verticalCenter }
                                                Text { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: modelData.value; font.family: "Segoe UI"; font.pixelSize: 17; font.weight: Font.Black; color: dash.kit.text }
                                            }
                                            Rectangle {
                                                width: parent.width; height: 11; radius: 5
                                                color: dash.kit.inset; border.width: 2; border.color: dash.kit.ink
                                                Rectangle {
                                                    x: 2; y: 2; height: parent.height - 4; radius: 3
                                                    width: Math.max(4, Math.round((parent.width - 4) * Math.min(100, modelData.pct) / 100))
                                                    color: modelData.tone
                                                }
                                            }
                                            Text { width: parent.width; elide: Text.ElideRight; text: modelData.sub; font: dash.kit.smallFont; color: dash.kit.secondary }
                                        }
                                    }
                                }
                            }

                            // Multi-drive Storage section (shows ALL selected Windows drives, not just C:!)
                            Rectangle {
                                objectName: "dash-storage-card"
                                visible: dash.perfCfg.storage && dash.shownDrives.length > 0
                                width: parent.width
                                height: driveGrid.implicitHeight + 36
                                radius: 12
                                color: dash.kit.face
                                border.width: 2; border.color: dash.kit.ink

                                Column {
                                    x: 12; y: 10; width: parent.width - 24; spacing: 8
                                    Text {
                                        text: "STORAGE  ·  " + dash.shownDrives.length + (dash.shownDrives.length === 1 ? " DRIVE" : " DRIVES")
                                        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.6
                                        color: dash.kit.secondary
                                    }
                                    Grid {
                                        id: driveGrid
                                        width: parent.width
                                        columns: dash.shownDrives.length === 1 ? 1 : 2
                                        columnSpacing: 10; rowSpacing: 8
                                        Repeater {
                                            model: dash.shownDrives
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property int cols: dash.shownDrives.length === 1 ? 1 : 2
                                                readonly property real pct: Math.round(modelData.percent ?? 0)
                                                readonly property string sizeInfo: (modelData.total ?? 0) > 0
                                                    ? (dash.fmtGb(modelData.used) + " / " + dash.fmtGb(modelData.total))
                                                    : (modelData.label || "Local volume")
                                                width: Math.floor((parent.width - 10 * (cols - 1)) / cols)
                                                height: 54; radius: 9
                                                color: dash.kit.inset; border.width: 1.5; border.color: dash.kit.ink

                                                Column {
                                                    anchors { fill: parent; margins: 8 }
                                                    spacing: 5
                                                    Item {
                                                        width: parent.width; height: 18
                                                        Text {
                                                            text: (modelData.letter ?? "C") + ":  " + parent.parent.parent.sizeInfo
                                                            width: parent.width - 42; elide: Text.ElideRight
                                                            font: dash.kit.smallFont; color: dash.kit.text
                                                            anchors.verticalCenter: parent.verticalCenter
                                                        }
                                                        Text {
                                                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                                            text: parent.parent.parent.pct + "%"
                                                            font.family: "Cascadia Mono"; font.pixelSize: 12; font.weight: Font.Black
                                                            color: dash.kit.text
                                                        }
                                                    }
                                                    Rectangle {
                                                        width: parent.width; height: 9; radius: 4
                                                        color: dash.kit.paper; border.width: 1.5; border.color: dash.kit.ink
                                                        Rectangle {
                                                            x: 1; y: 1; height: parent.height - 2; radius: 2.5
                                                            width: Math.max(4, Math.round((parent.width - 2) * Math.min(100, parent.parent.parent.pct) / 100))
                                                            color: parent.parent.parent.pct >= 88 ? dash.kit.coral : dash.kit.teal
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Network Traffic summary strip
                            Rectangle {
                                visible: dash.perfCfg.network
                                width: parent.width; height: 64; radius: 12
                                color: dash.kit.inset; border.width: 2; border.color: dash.kit.ink
                                Row {
                                    anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                                    spacing: 22
                                    Column {
                                        Text { text: "DOWNLOAD"; font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; color: dash.kit.secondary }
                                        Text { text: "↓  " + dash.fmtRate(perfLoader.item?.net?.data?.downloadRate); font: dash.kit.strongFont; color: dash.kit.text }
                                    }
                                    Column {
                                        Text { text: "UPLOAD"; font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; color: dash.kit.secondary }
                                        Text { text: "↑  " + dash.fmtRate(perfLoader.item?.net?.data?.uploadRate); font: dash.kit.strongFont; color: dash.kit.text }
                                    }
                                    Column {
                                        Text { text: "ADAPTER"; font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; color: dash.kit.secondary }
                                        Text { width: 170; elide: Text.ElideRight; text: perfLoader.item?.net?.data?.profileName || perfLoader.item?.net?.data?.adapterName || "Network"; font: dash.kit.strongFont; color: dash.kit.text }
                                    }
                                }
                                Raised {
                                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                                    look: dash.kit; height: 32; label: "Task Manager"; fill: dash.kit.yellow
                                    onClicked: Qt.openUrlExternally("taskmgr")
                                }
                            }
                        }

                        Flickable {
                            id: usageFlick
                            visible: dash.currentTab === 5 || dash.currentTab === 6
                            objectName: "dash-page-usage"
                            width: parent.width
                            height: Math.min(usageLoader.height, Math.max(210, dash.availableHeight - 96))
                            contentHeight: usageLoader.height
                            clip: true; boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: BrutScrollBar { look: dash.kit }
                            Loader {
                                id: usageLoader
                                active: dash.visible && (dash.currentTab === 5 || dash.currentTab === 6)
                                width: usageFlick.width - (usageFlick.contentHeight > usageFlick.height + 1 ? 16 : 0)
                                sourceComponent: UsageSummary {
                                    kit: dash.kit; network: dash.currentTab === 6
                                    onManage: { dash.closeDashboard(); Shell.openSettingsPage(network ? 19 : 20) }
                                }
                            }
                        }
                        Item {
                            visible: dash.currentTab === 7
                            objectName: "dash-page-files"
                            width: parent.width
                            height: filesLoader.height
                            Loader {
                                id: filesLoader
                                active: dash.visible && dash.currentTab === 7
                                width: parent.width
                                onActiveChanged: if (active) Shell.fileShelf.refresh(false)
                                sourceComponent: FileShelfPanel {
                                    kit: dash.kit
                                    compact: false
                                    maxListHeight: Math.max(90, Math.min(360, dash.availableHeight - 282))
                                    onManage: { dash.closeDashboard(); Shell.openSettingsPage(21) }
                                    onCloseRequested: dash.closeDashboard()
                                }
                            }
                        }
                        Flickable {
                            id: aiUsageFlick
                            visible: dash.currentTab === 8
                            objectName: "dash-page-aiusage"
                            width: parent.width
                            height: Math.min(aiUsageLoader.height, Math.max(210, dash.availableHeight - 96))
                            contentHeight: aiUsageLoader.height
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: BrutScrollBar { look: dash.kit }
                            Loader {
                                id: aiUsageLoader
                                active: dash.visible && dash.currentTab === 8
                                width: aiUsageFlick.width - (aiUsageFlick.contentHeight > aiUsageFlick.height + 1 ? 16 : 0)
                                onActiveChanged: if (active) Shell.aiUsage.refresh(false)
                                sourceComponent: AiUsagePanel {
                                    kit: dash.kit
                                    wide: true
                                    onOpenSettingsRequested: { dash.closeDashboard(); Shell.openSettingsPage(24) }
                                }
                            }
                        }
                        Flickable {
                            id: githubFlick
                            visible: dash.currentTab === 9
                            objectName: "dash-page-github"
                            width: parent.width
                            height: Math.min(githubLoader.height, Math.max(210, dash.availableHeight - 96))
                            contentHeight: githubLoader.height
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: BrutScrollBar { look: dash.kit }
                            Loader {
                                id: githubLoader
                                active: dash.visible && dash.currentTab === 9
                                width: githubFlick.width - (githubFlick.contentHeight > githubFlick.height + 1 ? 16 : 0)
                                onActiveChanged: if (active && Shell.github.username) Shell.github.refresh(false)
                                sourceComponent: GitHubPanel {
                                    kit: dash.kit
                                    wide: true
                                    onOpenSettingsRequested: { dash.closeDashboard(); Shell.openSettingsPage(25) }
                                }
                            }
                        }
                        Flickable {
                            visible: dash.currentTab === 3
                            objectName: "dash-page-weather"
                            width: parent.width
                            height: Math.min(forecastLoader.height, Math.max(210, dash.availableHeight - 96))
                            contentHeight: forecastLoader.height
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: BrutScrollBar { look: dash.kit }
                            Loader {
                                id: forecastLoader
                                active: dash.visible && dash.currentTab === 3
                                width: parent.width - 10
                                sourceComponent: ForecastPanel {
                                    look: dash.kit
                                    forecast: weather
                                    picture: WeatherIcons.picture
                                    onPickingChanged: if (picking) dash.pinForInput()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
