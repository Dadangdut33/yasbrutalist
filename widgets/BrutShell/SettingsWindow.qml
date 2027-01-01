pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import Yasb.Themes
import "../BrutKit"
import "../BrutSkin"
import "."
import "Model.js" as Model

Window {
    id: win
    required property Theme theme
    required property string initialBar
    readonly property Look kit: Look {
        theme: win.theme
        strongFont.family: "Segoe UI"
        strongFont.pixelSize: 14
        strongFont.weight: 600
        titleFont.family: "Segoe UI"
        titleFont.pixelSize: 18
        smallFont.family: "Segoe UI"
        smallFont.pixelSize: 12
    }
    // Keep the draft independent of runtime updates from other bars.
    required property string baseline
    readonly property var saved: Model.parse(baseline)
    property var draft: Model.copy(saved ?? Model.defaults())
    property int selected: Math.max(0, draft.bars.findIndex(b => b.id === initialBar))
    property int page: initialBar === "dock" ? 3 : 0
    property string openWidget: ""
    readonly property var bar: draft.bars[selected] ?? draft.bars[0]
    readonly property var leader: Model.frameLeader(draft, bar) ?? bar
    readonly property var frameSettings: leader.joinFrame === false ? bar : leader
    function selectBar(index) {
        selected = index
        openWidget = ""
        scroll.contentY = 0
    }
    function focusBarWidget(barId, widgetName) {
        searchDismissed = true
        const idx = draft.bars.findIndex(b => b.id === barId)
        if (idx >= 0) selected = idx
        openWidget = widgetName || ""
        page = 1
        Qt.callLater(() => {
            if (scroll && body.item) {
                const maxY = Math.max(0, scroll.contentHeight - scroll.height)
                scroll.contentY = Math.min(maxY, Math.max(0, Math.round(maxY * 0.42)))
            }
        })
    }
    function focusBar(barId) {
        searchDismissed = true
        const idx = draft.bars.findIndex(b => b.id === barId)
        if (idx >= 0) selected = idx
        openWidget = ""
        page = 0
        scroll.contentY = 0
    }
    function moveSelected(delta) {
        const index = Model.moveBar(draft, selected, delta)
        refresh()
        selectBar(index)
    }
    function barLabel(b, i) {
        return (i + 1) + "   " + Model.title(b) + "  ·  " + friendly(b.edge)
    }
    readonly property var monitors: ["**", "primary"].concat(Qt.application.screens.map(s => s.name).filter(Boolean))
    readonly property bool vertical: ["left", "right"].includes(bar.edge)
    readonly property var pages: ["Bars", "Bar widgets", "Desktop widgets", "Dock", "Appearance", "Updates", "Control center", "Wallpapers", "Hotzones", "Hotkeys", "Clipboard", "OSD", "Diagnostics", "About", "Bar menu", "Launcher", "Dashboard", "Lyrics", "Calendar", "Network", "Screen time", "File shelf", "Notifications", "Quick control", "AI Usage", "GitHub"]
    readonly property var details: ["Position, style & frame", "Modules, order & colors", "Monitors, clocks & galleries",
        "Taskbar, launcher & Windhawk", "Themes, backdrop & motion", "Version, CLI & releases", "Quick settings & tiles", "Folders, effects & timers", "Edge, corner & free zones", "Global shortcuts", "Limits, blur & Clip+", "Volume, brightness & lock keys", "Health, tools & paths", "Version, credits & support", "Right-click actions & custom items", "Apps, files & quick menu", "Tabs & quick buttons", "Source, timing & display", "Events, reminders & sync", "Usage, speed & retention", "Digital wellbeing & limits", "Folders, categories & tags", "Alerts, stack, sounds & suppression", "Sliders, app mixer & quick toggles", "Codex, Claude & Antigravity", "Heatmap, streak, repos & inbox"]
    readonly property var icons: ["\ue7f4","\ueca5","\ue8a9","\ue8a1","\ue790","\ue895","\ue9e9","\ue91b","\ue740","\ue765","\ue77f","\ue767","\ue9d9","\ue946","\ue700","\ue721","\ue8a9","\ue8d6","\ue787","\ueda3","\ue916","\ue8b7","\uea8f","\ue9e9","\ue99a","\ue943"]
    readonly property var accents: [kit.yellow,kit.pink,kit.green,kit.accent,kit.purple,kit.coral,kit.accent,kit.teal,kit.orange,kit.sky,kit.teal,kit.coral,kit.sky,kit.pink,kit.orange,kit.teal,kit.yellow,kit.sky,kit.green,kit.teal,kit.orange,kit.sky,kit.yellow,kit.purple,kit.purple,kit.green]
    readonly property var pageTerms: [
        "display screen radius frame join priority order hide gap islands thickness rename padding margin spacing border outline line auto color",
        Object.values(Model.labels).join(" ") + " widget group combine " + " " + Object.values(Model.options).map(o => Object.keys(o).join(" ")).join(" "),
        "edit position clock date weather audio visualizer note gallery collage book photos grid snap scale auto show click through lock monitor display",
        "dock taskbar auto hide windows taskbar hide restore preview thumbnail process stats cpu ram gpu launcher size border outline windhawk styler mod json",
        "theme paper night bauhaus cyber sunset mono gruvbox nord rose pine tokyo night custom palette builder matugen wallpaper colors monitor scheme animation motion speed backdrop blur mica acrylic opacity popup connected app sync export windows terminal discord vencord equicord vesktop betterdiscord vscode cursor spicetify wezterm alacritty obsidian",
        "github pipx uvx cli backup zip manual",
        "sound bluetooth wifi brightness weather palette chooser",
        "wallpaper auto change folder monitor interval transition random circle diamond split zoom hyperspeed sweep drops dive transform",
        "hotzone mouse hover edge corner dashboard volume brightness control center notes tasks clipboard plus launcher",
        "hotkey shortcut keybind global keyboard clipboard plus dashboard launcher wallpaper chooser record",
        "clipboard history max items retention days size blur backdrop acrylic mica opacity cover bars click outside close emoji chooser",
        "osd on screen display volume brightness media dnd sound timeout position monitor preview test lock keys caps num scroll insert hide windows",
        "diagnostics health doctor dependencies install missing matugen uvx pipx python git fonts storage paths config log crash hotkeys monitors",
        "about support me donate funding kofi ko-fi paypal sponsor author credits attribution github version",
        "bar menu right click context menu custom entry command url shortcut header divider order",
        "launcher apps files everything backend quick menu search recent",
        "dashboard walls notes tasks quick actions clock media lyrics",
        "lyrics sync music lrclib local lrc timing offset underline playback",
        "agenda events ics webcal local calendars subscriptions reminders recurring",
        "network traffic download upload speed history usage retention storage wifi ethernet",
        "digital wellbeing screen time activity idle tracking goal history",
        "file shelf recent media downloads screenshots folders subfolder tags grouped",
        "notification notifications toast alerts popup stack dnd sound timeout position monitor preview test fullscreen games backdrop opacity hide windows",
        "quick control deck app volume mixer per app audio mic brightness media toggles backdrop scrim click outside",
        "ai usage codex claude antigravity tokens quota rate limit sessions turns local logs",
        "github contributions heatmap streak commits repos pull requests notifications gh cli pat token"
    ]
    property bool grouping: false
    property int pendingSubTab: -1
    property string pendingCatalogQuery: ""
    property bool searchDismissed: false
    readonly property bool showingSearch: search.text.trim() !== "" && !searchDismissed
    readonly property var searchCatalog: {
        const list = [
            { title: "Matugen · Wallpaper Colors", desc: "Auto-extract palette, Smart mode, schemes & color swatches", page: 4, subTab: 1, icon: "\ue91b", tag: "Appearance", tone: "purple", keywords: "matugen wallpaper colors smart scheme tonal spot vibrant palette hex" },
            { title: "Backdrop, Blur, Acrylic & Mica", desc: "Windows 11 blur, opacity sliders & floating/connected popup style", page: 4, subTab: 2, icon: "\ue74c", tag: "Appearance", tone: "sky", keywords: "backdrop blur acrylic mica opacity popup connected floating corners" },
            { title: "Motion & Popup Animations", desc: "Popup slide/fade/zoom effect and shell animation speed", page: 4, subTab: 3, icon: "\ue945", tag: "Appearance", tone: "yellow", keywords: "motion animation speed slide fade zoom instant" },
            { title: "App Theme Sync · Windows Terminal, Discord & VS Code", desc: "Export & auto-sync active palette to Terminal, Vencord, VS Code, Cursor, Spicetify & more", page: 4, subTab: 4, icon: "\ue895", tag: "Appearance", tone: "green", keywords: "app sync export theme windows terminal discord vencord equicord vesktop betterdiscord vscode cursor spicetify wezterm alacritty obsidian css json" },
            { title: "Colorful Bar Widgets", desc: "Toggle multi-accent colors from the active theme preset", page: 4, subTab: 0, icon: "\ue790", tag: "Appearance", tone: "pink", keywords: "colorful widgets theme preset palette dark light" },
            { title: "Desktop Snap Grid", desc: "Grid size, auto-show during drag and snap-all controls", page: 2, subTab: 2, icon: "\uf0e2", tag: "Desktop widgets", tone: "green", keywords: "grid snap drag hud overlay align pixels" },
            { title: "Windhawk Taskbar Styler", desc: "Windows 11 floating dock presets, Tray/Search/Widgets toggles & JSON", page: 3, subTab: 4, icon: "\ue8a1", tag: "Dock", tone: "accent", keywords: "windhawk styler docklike taskbar tray widgets search json" },
            { title: "Dashboard Tabs & Quick Buttons", desc: "Choose which tabs appear in Dashboard (Wellbeing, Network, Files…)", page: 16, subTab: -1, icon: "\ue8a9", tag: "Dashboard", tone: "yellow", keywords: "dashboard tabs overview media performance weather wellbeing network files shortcuts" },
            { title: "Quick Control · Sliders, App Mixer & Toggles", desc: "Customize backdrop, click-outside close, sections & quick action tiles", page: 23, subTab: -1, icon: "\ue9e9", tag: "Quick control", tone: "purple", keywords: "quick control deck app volume mixer per app audio mic brightness media hotkey keybind backdrop" },
            { title: "AI Usage · Codex, Claude & Antigravity", desc: "Local quota bars, tokens, sessions & Dashboard AI Usage tab", page: 24, subTab: -1, icon: "\ue99a", tag: "AI Usage", tone: "purple", keywords: "ai usage codex claude antigravity quota rate limits tokens turns" },
            { title: "GitHub · Contributions, Streak & Inbox", desc: "Configure username, gh CLI or local PAT for bar & desktop GitHub widgets", page: 25, subTab: -1, icon: "\ue943", tag: "GitHub", tone: "green", keywords: "github contributions heatmap streak commits repos pull requests notifications token" },
            { title: "Custom Shortcuts & Block Windows Keys", desc: "Launch apps via global hotkeys or block Win+V, Win+W and more", page: 9, subTab: -1, icon: "\ue765", tag: "Hotkeys", tone: "sky", keywords: "hotkey shortcut keybind custom app block windows admin helper" },
            { title: "Network Usage History & Retention", desc: "Hourly/daily/monthly charts, unlimited retention & disk usage", page: 19, subTab: -1, icon: "\ueda3", tag: "Network", tone: "teal", keywords: "network traffic speed history retention unlimited days size limit" },
            { title: "Screen Time & Digital Wellbeing", desc: "Daily goal, idle timeout, unlimited history & 30-day chart", page: 20, subTab: -1, icon: "\ue916", tag: "Screen time", tone: "orange", keywords: "screen time digital wellbeing active idle goal unlimited history" },
            { title: "File Shelf · Downloads & Screenshots", desc: "Watched folders, automatic subfolder tags, Recent & Grouped views", page: 21, subTab: -1, icon: "\ue8b7", tag: "File shelf", tone: "sky", keywords: "file shelf recent media downloads screenshots folders tags grouped" },
            { title: "Komorebi & GlazeWM v3 Workspaces", desc: "Tiling WM workspaces, layout & split controls, binding modes and IPC URI", page: 1, subTab: -1, catalogQuery: "workspace", icon: "\ue7f4", tag: "Bar widgets", tone: "purple", keywords: "komorebi glazewm v3 leopardwm tiling workspace control whkd websocket ipc binding mode" }
        ]
        for (const w of Object.keys(Model.options)) {
            if (w === "Taskbar") continue
            const meta = Model.meta(w)
            const opts = Object.keys(Model.options[w] ?? {}).map(k => Model.optionLabel(k)).join(" ")
            list.push({
                title: Model.label(w),
                desc: meta.desc || "Bar widget configuration",
                page: 1, subTab: -1, widget: w,
                icon: meta.icon, tag: "Bar widget", tone: meta.tone || "accent",
                keywords: w + " " + Model.label(w) + " " + (meta.desc || "") + " " + opts
            })
        }
        for (const dk of Model.desktopKinds) {
            list.push({
                title: dk + " desktop widget",
                desc: "Customize position, scale, click-through & appearance on desktop",
                page: 2, subTab: 0, icon: "\ue8a9", tag: "Desktop widget", tone: "green",
                keywords: dk + " desktop widget click through frameless slider random collage gallery weather clock"
            })
        }
        for (let i = 0; i < win.pages.length; ++i) {
            list.push({
                title: win.pages[i],
                desc: win.details[i],
                page: i, subTab: -1, icon: win.icons[i], tag: "Settings page", tone: "yellow",
                keywords: win.pages[i] + " " + win.details[i] + " " + (win.pageTerms[i] || "")
            })
        }
        return list
    }
    readonly property var searchResults: {
        const raw = search.text.trim().toLowerCase()
        if (!raw) return []
        const compact = raw.replace(/\s+/g, "")
        const tokens = raw.split(/\s+/).filter(Boolean)
        const scored = []
        for (const item of (searchCatalog || [])) {
            const t = (item.title || "").toLowerCase()
            const hay = (item.title + " " + item.desc + " " + item.tag + " " + item.keywords).toLowerCase()
            const hayCompact = hay.replace(/\s+/g, "")
            if (!tokens.every(tok => hay.includes(tok)) && !hayCompact.includes(compact)) continue
            const rank = t === raw ? 0 : t.startsWith(raw) ? 1 : t.includes(raw) ? 2 : item.widget ? 3 : 4
            scored.push({ rank, item })
        }
        scored.sort((a, b) => a.rank - b.rank || a.item.title.localeCompare(b.item.title))
        return scored.slice(0, 24).map(s => s.item)
    }
    function openSearchResult(entry) {
        if (!entry) return
        searchDismissed = true
        pendingSubTab = entry.subTab !== undefined ? entry.subTab : -1
        if (entry.widget) {
            const onBar = Model.placed(win.bar).includes(entry.widget)
            if (onBar) {
                win.openWidget = entry.widget
                pendingCatalogQuery = ""
            } else {
                pendingCatalogQuery = Model.label(entry.widget)
            }
        } else if (entry.catalogQuery) {
            pendingCatalogQuery = entry.catalogQuery
        }
        win.page = entry.page
        scroll.contentY = 0
    }
    property string primaryWidget: "Media"
    property string secondaryWidget: "Visualizer"
    property bool forceClose: false
    readonly property bool hasChanges: !!saved && Model.normalize(Model.render(draft)) !== Model.normalize(Model.render(saved))
    function launchDesktop(index, kind) {
        const name = draft.desktop[index]?.screen
        const screen = Qt.application.screens.find(s => s.name === name) ?? Qt.application.screens[0]
        Shell.editWidget(index, screen, kind)
    }
    property string message: ""
    property string savedNotice: ""
    readonly property string fileError: !baseline ? "Cannot read config.yaml. Check the file and folder permissions."
        : !saved ? "Settings cannot read this layout. Check the header and bars in config.yaml or restore config.yaml.bak." : ""

    Timer {
        id: savedNoticeTimer
        interval: 4000
        onTriggered: win.savedNotice = ""
    }

    function askConfirm(title, body, confirmLabel, callback) {
        confirmModal.ask(title, body, confirmLabel, callback)
    }

    function toggleMaximized() {
        if (visibility === Window.Maximized) showNormal()
        else showMaximized()
    }

    function requestClose() {
        if (confirmModal.active) {
            confirmModal.dismiss()
            return
        }
        if (hasChanges) {
            askConfirm(
                "Discard unsaved changes?",
                "You have unsaved changes in Shell Settings. Discard them and close?",
                "Discard & close",
                () => {
                    win.forceClose = true
                    win.close()
                }
            )
            return
        }
        forceClose = true
        close()
    }

    function requestDiscard() {
        if (!hasChanges) return
        askConfirm(
            "Discard changes?",
            "Revert all unsaved edits in Shell Settings back to your saved configuration?",
            "Discard changes",
            () => {
                win.draft = Model.copy(win.saved ?? Model.defaults())
                win.selected = Math.min(win.selected, Math.max(0, win.draft.bars.length - 1))
                win.message = ""
            }
        )
    }

    function requestApply() {
        if (!saved || !hasChanges) return
        askConfirm(
            "Apply shell changes?",
            "Save your updated layout to config.yaml (with an automatic backup) and reload YASB?",
            "Apply changes",
            () => {
                win.message = Shell.save(win.draft, win.baseline)
                if (!win.message) {
                    win.baseline = Shell.source
                    win.draft = Model.copy(win.saved ?? win.draft)
                    win.savedNotice = "Saved! Your changes are applied and config.yaml.bak was updated."
                    savedNoticeTimer.restart()
                }
            }
        )
    }

    title: "Yasbrutalist   /   Shell Settings"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    width: Math.max(minimumWidth, Math.min(1140, Screen.width - 48))
    height: Math.min(840, Screen.height - 80)
    minimumWidth: 960
    minimumHeight: 590
    transientParent: null
    Component.onCompleted: Qt.callLater(() => Shell.applyWindowBackdrop(win.title))
    onClosing: closeEvent => {
        if (!forceClose && hasChanges) {
            closeEvent.accepted = false
            requestClose()
            return
        }
        destroy()
    }
    onPageChanged: scroll.contentY = 0
    function showCalendarDay(day) {
        if (page === 18 && body.item && !body.item.editingEvent) body.item.day = day
    }
    function revealCalendarEditor(top, height) {
        if (page === 18 && top + height > scroll.contentY + scroll.height)
            scroll.contentY = Math.min(top, Math.max(0, top + height - scroll.height + 12))
    }
    Shortcut {
        sequence: "Escape"
        enabled: confirmModal.active
        onActivated: confirmModal.dismiss()
    }

    function refresh() {
        draft = Model.copy(draft)
        message = ""
        savedNotice = ""
    }
    function reloadFile() {
        Shell.refreshSource()
        if (!Shell.state) {
            message = "Cannot load config.yaml. Check the file or restore config.yaml.bak."
            return
        }
        const current = bar.id
        baseline = Shell.source
        draft = Model.copy(saved)
        selected = Math.max(0, draft.bars.findIndex(b => b.id === current))
        openWidget = ""
        message = ""
    }
    function setValue(obj, key, value) {
        obj[key] = value
        refresh()
    }
    function pretty(value) {
        if (value === "**") return "All displays"
        if (value === "primary") return "Primary"
        if (typeof value === "boolean") return value ? "On" : "Off"
        return String(value)
    }

    function friendly(key) {
        return key.replace(/([a-z])([A-Z])/g,"$1 $2").replace(/^./, c => c.toUpperCase())
    }
    component Group: Rectangle {
        id: groupBox
        default property alias childrenHere: inner.data
        property string heading: ""
        width: parent.width
        implicitHeight: inner.implicitHeight + 36
        color: win.kit.face
        border.color: win.kit.ink
        border.width: 2
        radius: 14
        Column {
            id: inner
            x: 20; y: 16
            width: parent.width - 40
            spacing: 14
            Heading { visible: text !== ""; text: groupBox.heading }
        }
    }
    component ButtonChip: Raised {
        look: win.kit
    }
    component Heading: Text {
        color: win.kit.text
        font: win.kit.titleFont
    }
    component Hint: Text {
        color: win.kit.secondary
        font: win.kit.strongFont
        wrapMode: Text.WordWrap
    }
    component Choice: ComboBox {
        id: choice
        required property var value
        signal picked(var entry)
        property bool widgetNames: false
        width: 156
        height: 36
        leftPadding: 14
        rightPadding: 32
        currentIndex: model.indexOf(value)
        font: win.kit.strongFont
        onActivated: index => picked(model[index])
        background: Rectangle {
            Behavior on color { ColorAnimation { duration: Motion.ms(100) } }
            color: choice.hovered ? win.kit.highlight : win.kit.face
            radius: 7
            border.width: choice.activeFocus ? 3 : 2
            border.color: win.kit.ink
        }
        contentItem: Text {
            horizontalAlignment: Text.AlignHCenter
            text: choice.widgetNames ? Model.label(choice.value) : win.pretty(choice.value)
            color: win.kit.text
            font: choice.font
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
        indicator: Text {
            x: choice.width - 24
            anchors.verticalCenter: parent.verticalCenter
            text: "▾"
            color: win.kit.text
        }
        delegate: ItemDelegate {
            required property var modelData
            width: choice.width - 8
            height: 32
            leftPadding: 12; rightPadding: 12
            contentItem: Text {
                text: choice.widgetNames ? Model.label(parent.modelData) : win.pretty(parent.modelData)
                color: win.kit.text
                font: choice.font
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                radius: 5
                color: parent.hovered || parent.highlighted ? win.kit.highlight : win.kit.face
            }
        }
        popup: Popup {
            y: choice.height + 4
            width: choice.width
            height: Math.min(228, listView.contentHeight + 10)
            padding: 4
            contentItem: ListView {
                id: listView
                clip: true
                implicitHeight: contentHeight
                model: choice.popup.visible ? choice.delegateModel : null
                currentIndex: choice.highlightedIndex
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: BrutScrollBar { look: win.kit }
                SmoothWheel { flickable: listView; step: 84 }
            }
            background: Rectangle {
                radius: 8
                color: win.kit.face
                border.width: 2
                border.color: win.kit.ink
            }
        }
    }
    component Option: Row {
        id: opt
        required property var target
        required property string keyName
        required property string caption
        required property var values
        spacing: 12
        width: parent.width
        readonly property bool isSwitch: typeof values[0] === "boolean"
        height: 36
        Hint { width: opt.width - (opt.isSwitch ? 62 : 260); text: opt.caption; anchors.verticalCenter: parent.verticalCenter }
        BrutSwitch {
            visible: opt.isSwitch
            objectName: "toggle-" + opt.keyName
            look: win.kit
            activeFocusOnTab: true
            Accessible.name: opt.caption
            anchors.verticalCenter: parent.verticalCenter
            checked: opt.isSwitch && (opt.target?.[opt.keyName] ?? opt.values[0])
            Keys.onSpacePressed: clicked()
            onClicked: win.setValue(opt.target, opt.keyName, !checked)
        }
        Choice {
            visible: !opt.isSwitch
            width: 248
            model: opt.values
            value: opt.target?.[opt.keyName] ?? opt.values[0]
            onPicked: entry => win.setValue(opt.target, opt.keyName, entry)
        }
    }
    component Measurement: Row {
        id: measure
        required property var target
        required property string keyName
        required property string caption
        property int min: 0
        property int max: 32
        property int fallback: 0
        readonly property int current: target[keyName] ?? fallback
        height: 34
        width: parent.width
        spacing: 12
        Hint { width: 224; text: measure.caption; anchors.verticalCenter: parent.verticalCenter }
        BrutSlider {
            width: measure.width - 312
            objectName: "slider-" + measure.keyName
            anchors.verticalCenter: parent.verticalCenter
            look: win.kit
            activeFocusOnTab: true
            Accessible.name: measure.caption
            from: measure.min
            to: measure.max
            stepSize: 1
            value: measure.current
            onMoved: win.setValue(measure.target, measure.keyName, Math.round(value))
        }
        BrutField {
            id: number
            objectName: "input-" + measure.keyName
            width: 64
            horizontalAlignment: TextInput.AlignHCenter
            leftPadding: 6; rightPadding: 6
            look: win.kit
            Accessible.name: measure.caption
            text: String(measure.current)
            validator: IntValidator { bottom: measure.min; top: measure.max }
            onTextEdited: if (acceptableInput) measure.target[measure.keyName] = Number(text)
            onEditingFinished: {
                if (acceptableInput) win.setValue(measure.target, measure.keyName, Number(text))
                text = Qt.binding(() => String(measure.current))
            }
            onActiveFocusChanged: if (!activeFocus && !acceptableInput)
                text = Qt.binding(() => String(measure.current))
        }
    }
    component Paint: Column {
        id: paint
        required property var target
        required property string keyName
        required property string caption
        property string fallback: "paper"
        property bool allowDefault: false
        readonly property string rawValue: target[keyName] ?? ""
        readonly property string chosen: rawValue || (allowDefault ? "" : fallback)
        spacing: 8
        width: parent.width

        function applyColor(val) {
            if (!val && allowDefault) {
                delete target[keyName]
                win.refresh()
                return
            }
            win.setValue(target, keyName, val)
        }

        Row {
            width: parent.width
            spacing: 10
            Hint { width: parent.width - 260; text: paint.caption; anchors.verticalCenter: parent.verticalCenter }
            Choice {
                objectName: "choice-" + paint.keyName
                width: 112
                model: (paint.allowDefault ? ["Auto"] : []).concat(Model.colors, paint.fallback === "onFill" ? ["onFill"] : [])
                value: paint.chosen === "" ? "Auto" : (paint.chosen.startsWith("#") ? "Custom" : paint.chosen)
                onPicked: entry => paint.applyColor(entry === "Auto" || entry === "Default" ? "" : entry)
            }
            BrutField {
                objectName: "hex-" + paint.keyName
                width: 96
                look: win.kit
                placeholderText: paint.allowDefault ? "Auto" : "#RRGGBB"
                Accessible.name: paint.caption + " hex"
                text: paint.chosen ? String(Model.resolvedColor(Skin.current, paint.chosen, paint.fallback)) : ""
                validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                onTextEdited: if (acceptableInput) paint.applyColor(text)
                onActiveFocusChanged: if (!activeFocus && !acceptableInput)
                    text = Qt.binding(() => paint.chosen ? String(Model.resolvedColor(Skin.current, paint.chosen, paint.fallback)) : "")
            }
            ColorPickButton {
                look: win.kit
                swatchSize: 34
                dialogTitle: paint.caption
                currentColor: Model.resolvedColor(Skin.current, paint.chosen, paint.fallback)
                onPicked: hex => paint.applyColor(hex)
            }
        }
        Flow {
            width: parent.width
            spacing: 6
            ButtonChip {
                objectName: "swatch-" + paint.keyName + "-auto"
                visible: paint.allowDefault
                height: 26; width: 64
                label: "Auto"
                fill: paint.chosen === "" ? win.kit.yellow : win.kit.paper
                onClicked: paint.applyColor("")
            }
            Repeater {
                model: Model.colors
                delegate: AbstractButton {
                    id: sw
                    required property string modelData
                    objectName: "swatch-" + paint.keyName + "-" + modelData
                    width: 26; height: 26
                    Accessible.name: paint.caption + " " + modelData
                    ToolTip.visible: hovered
                    ToolTip.text: modelData
                    ToolTip.delay: 250
                    onClicked: paint.applyColor(modelData)
                    background: Rectangle {
                        radius: 6
                        color: Model.resolvedColor(Skin.current, sw.modelData, paint.fallback)
                        border.color: win.kit.ink
                        border.width: paint.chosen === sw.modelData ? 3 : sw.hovered ? 2 : 1
                    }
                }
            }
        }
    }
    component WidgetColors: Column {
        id: colors
        required property var owner
        required property string widget
        readonly property var custom: owner.paint?.[widget] ?? {}
        spacing: 10
        width: parent.width
        function update(key, value) {
            if (!owner.paint) owner.paint = {}
            owner.paint[widget] = Object.assign({}, custom, { [key]: value })
            win.refresh()
        }
        Repeater {
            model: ["foreground", "background"]
            delegate: Row {
                id: tone
                required property string modelData
                readonly property string chosen: colors.custom[modelData] ?? ""
                spacing: 10
                Hint { text: win.friendly(tone.modelData); width: 96; anchors.verticalCenter: parent.verticalCenter }
                Choice {
                    objectName: "paint-" + colors.widget + "-" + tone.modelData
                    width: 116
                    model: ["Default"].concat(Model.colors)
                    value: tone.chosen.startsWith("#") ? "Custom" : tone.chosen || "Default"
                    onPicked: entry => colors.update(tone.modelData, entry === "Default" ? "" : entry)
                }
                BrutField {
                    width: 98
                    look: win.kit
                    placeholderText: "#RRGGBB"
                    Accessible.name: tone.modelData + " hex"
                    text: tone.chosen ? String(Model.resolvedColor(Skin.current, tone.chosen, "face")) : ""
                    validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                    onTextEdited: if (acceptableInput) colors.update(tone.modelData, text)
                    onEditingFinished: if (!acceptableInput) text = Qt.binding(() => tone.chosen
                        ? String(Model.resolvedColor(Skin.current, tone.chosen, "face")) : "")
                }
                ColorPickButton {
                    look: win.kit
                    swatchSize: 30
                    anchors.verticalCenter: parent.verticalCenter
                    dialogTitle: win.friendly(tone.modelData) + " color"
                    currentColor: Model.resolvedColor(Skin.current, tone.chosen, tone.modelData === "foreground" ? "text" : "face")
                    onPicked: hex => colors.update(tone.modelData, hex)
                }
            }
        }
    }
    component Preferences: Column {
        id: prefs
        required property string widget
        required property var owner
        width: parent.width
        spacing: 12
        readonly property var keys: Object.keys(Model.options[prefs.widget] ?? {})
        readonly property var boolKeys: keys.filter(k => typeof Model.options[prefs.widget][k][0] === "boolean")
        readonly property var otherKeys: keys.filter(k => typeof Model.options[prefs.widget][k][0] !== "boolean")
        function change(key, value) {
            const settings = prefs.owner.settings
            if (!settings[prefs.widget]) settings[prefs.widget] = {}
            win.setValue(settings[prefs.widget], key, value)
        }
        Repeater {
            model: prefs.boolKeys
            delegate: Row {
                id: boolOpt
                required property string modelData
                width: parent.width; height: 34; spacing: 12
                Hint { width: parent.width - 62; text: Model.optionLabel(boolOpt.modelData); anchors.verticalCenter: parent.verticalCenter }
                BrutSwitch {
                    objectName: "setting-" + prefs.widget + "-" + boolOpt.modelData
                    look: win.kit
                    anchors.verticalCenter: parent.verticalCenter
                    activeFocusOnTab: true
                    Accessible.name: Model.optionLabel(boolOpt.modelData)
                    checked: prefs.owner.settings[prefs.widget]?.[boolOpt.modelData] ?? Model.options[prefs.widget][boolOpt.modelData][0]
                    Keys.onSpacePressed: clicked()
                    onClicked: prefs.change(boolOpt.modelData, !checked)
                }
            }
        }
        Flow {
            visible: prefs.otherKeys.length > 0
            width: parent.width
            spacing: 14
            Repeater {
                model: prefs.otherKeys
                delegate: Column {
                    id: setting
                    required property string modelData
                    readonly property var vals: Model.options[prefs.widget][setting.modelData]
                    readonly property var ordered: Model.sortedOptionValues(setting.modelData, vals)
                    readonly property var cur: prefs.owner.settings[prefs.widget]?.[setting.modelData] ?? vals[0]
                    spacing: 6
                    Hint { text: Model.optionLabel(setting.modelData); font: win.kit.smallFont }
                    Row {
                        visible: setting.ordered.length <= 4
                        spacing: 8
                        Repeater {
                            model: setting.ordered
                            delegate: ButtonChip {
                                required property var modelData
                                height: 32
                                label: Model.formatOptionValue(setting.modelData, modelData)
                                fill: setting.cur === modelData ? win.kit.yellow : win.kit.paper
                                onClicked: prefs.change(setting.modelData, modelData)
                            }
                        }
                    }
                    BrutCombo {
                        visible: setting.ordered.length > 4
                        objectName: "setting-" + prefs.widget + "-" + setting.modelData
                        look: win.kit
                        width: 190
                        model: setting.ordered
                        currentIndex: Math.max(0, model.indexOf(setting.cur))
                        labelFormatter: v => Model.formatOptionValue(setting.modelData, v)
                        onActivated: idx => prefs.change(setting.modelData, model[idx])
                    }
                }
            }
        }
    }

    // Frameless neo-brutalist outer shell with custom window decoration & resize handles
    Rectangle {
        id: windowFrame
        anchors.fill: parent
        readonly property bool isMax: win.visibility === Window.Maximized
        radius: isMax ? 0 : 14
        color: Qt.alpha(win.kit.paper, Skin.settingsOpacity)
        border.width: isMax ? 0 : 3
        border.color: win.kit.ink
        clip: true

        // Custom neo-brutalist titlebar
        Rectangle {
            id: titleBar
            objectName: "custom-titlebar"
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: 46
            color: Qt.alpha(win.kit.inset, Math.min(1, Skin.settingsOpacity + 0.06))

            // Drag & double-click maximize region
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                onPressed: win.startSystemMove()
                onDoubleClicked: win.toggleMaximized()
            }

            Row {
                x: 16; anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Rectangle {
                    width: 26; height: 26; radius: 7
                    color: win.kit.slab; border.width: 2; border.color: win.kit.ink
                    Text { anchors.centerIn: parent; text: "Y"; font.pixelSize: 16; font.weight: Font.Black; color: win.kit.onFill }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "YASBRUTALIST"
                    font.family: "Segoe UI"; font.pixelSize: 13; font.weight: Font.Black; font.letterSpacing: 1
                    color: win.kit.text
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "/"
                    font: win.kit.strongFont; color: win.kit.secondary
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.pages[win.page]
                    font: win.kit.strongFont; color: win.kit.secondary
                }
                Rectangle {
                    objectName: "unsaved-pill"
                    visible: win.hasChanges
                    anchors.verticalCenter: parent.verticalCenter
                    width: unsavedText.implicitWidth + 14; height: 22; radius: 6
                    color: win.kit.yellow; border.width: 2; border.color: win.kit.ink
                    Text {
                        id: unsavedText
                        anchors.centerIn: parent
                        text: "Unsaved changes"
                        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                        color: win.kit.onFill
                    }
                }
            }

            Row {
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                spacing: 8

                ButtonChip {
                    objectName: "win-minimize"
                    width: 32; height: 28
                    glyph: "\ue921"
                    Accessible.name: "Minimize"
                    onClicked: win.showMinimized()
                }
                ButtonChip {
                    objectName: "win-maximize"
                    width: 32; height: 28
                    glyph: win.visibility === Window.Maximized ? "\ue923" : "\ue922"
                    Accessible.name: win.visibility === Window.Maximized ? "Restore" : "Maximize"
                    onClicked: win.toggleMaximized()
                }
                ButtonChip {
                    objectName: "win-close"
                    width: 32; height: 28
                    glyph: "\ue8bb"
                    fill: win.kit.coral
                    Accessible.name: "Close Shell Settings"
                    onClicked: win.requestClose()
                }
            }

            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 2
                color: win.kit.ink
            }
        }

    Rectangle {
        id: rail
        width: 256
        anchors { top: titleBar.bottom; bottom: footer.top; left: parent.left }
        color: Qt.alpha(win.kit.inset, Math.min(1, Skin.settingsOpacity + 0.04))
        Rectangle { anchors.right: parent.right; width: 2; height: parent.height; color: win.kit.ink }
        BrutField {
            id: search
            objectName: "settings-search"
            x: 18; y: 16; width: 218
            look: win.kit
            placeholderText: "Search settings"
            selectByMouse: true
            onTextEdited: win.searchDismissed = false
            onAccepted: {
                if (win.searchResults.length) win.openSearchResult(win.searchResults[0])
                else if (nav.matches.length) { win.searchDismissed = true; win.page = nav.matches[0] }
            }
        }
        Shortcut { sequence: "Ctrl+F"; onActivated: search.forceActiveFocus() }
        Flickable {
            id: nav
            x: 14; y: 66; width: parent.width - 20; height: parent.height - y - 10
            contentHeight: links.height + 12
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            ScrollBar.vertical: BrutScrollBar { look: win.kit }
            SmoothWheel { flickable: nav; step: 92 }
            readonly property var terms: win.pageTerms
            readonly property var navGroups: [
                { id: "layout", title: "BARS & LAYOUT", items: [0, 1, 14, 3, 2] },
                { id: "panels", title: "PANELS & HUBS", items: [16, 23, 6, 15, 24, 25, 18, 19, 20, 21, 17] },
                { id: "input", title: "INPUT & SHORTCUTS", items: [9, 8, 10] },
                { id: "alerts", title: "ALERTS & LOOKS", items: [11, 22, 4, 7] },
                { id: "system", title: "SYSTEM", items: [5, 12, 13] }
            ]
            readonly property string queryNorm: search.text.toLowerCase().replace(/\s/g, "")
            readonly property var filteredGroups: {
                const out = []
                for (const g of navGroups) {
                    const hits = g.items.filter(i => {
                        if (!queryNorm) return true
                        return (win.pages[i] + " " + win.details[i] + " " + (terms[i] || "") + " " + g.title)
                            .toLowerCase().replace(/\s/g, "").includes(queryNorm)
                    })
                    if (hits.length) out.push({ id: g.id, title: g.title, items: hits })
                }
                return out
            }
            readonly property var matches: {
                const flat = []
                for (const g of filteredGroups) {
                    for (const id of g.items) flat.push(id)
                }
                return flat
            }
            Column {
                id: links
                width: 224
                spacing: 12
                Hint { text: "No matching settings"; visible: !nav.matches.length }
                Repeater {
                    model: nav.filteredGroups
                    delegate: Column {
                        id: groupCol
                        required property var modelData
                        required property int index
                        objectName: "nav-group-" + modelData.id
                        width: 224
                        spacing: 6

                        // Crisp neo-brutalist category header with subtle horizontal rule
                        Item {
                            width: parent.width
                            height: 20
                            Text {
                                id: grpTitle
                                x: 4
                                anchors.verticalCenter: parent.verticalCenter
                                text: groupCol.modelData.title
                                font.family: "Segoe UI"
                                font.pixelSize: 10
                                font.weight: Font.Black
                                font.letterSpacing: 0.9
                                color: win.kit.secondary
                            }
                            Rectangle {
                                anchors { left: grpTitle.right; leftMargin: 8; right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                                height: 1.5
                                color: win.kit.ink
                                opacity: 0.22
                            }
                        }

                        Repeater {
                            model: groupCol.modelData.items
                            delegate: AbstractButton {
                                id: link
                                required property int modelData
                                objectName: "nav-page-" + modelData
                                readonly property bool current: win.page === modelData
                                width: 224; height: 54
                                scale: down ? 0.965 : 1
                                Behavior on scale { NumberAnimation { duration: Motion.ms(90) } }
                                Accessible.name: win.pages[modelData]
                                onClicked: { win.searchDismissed = true; win.page = modelData }
                                background: Rectangle {
                                    color: link.current ? win.kit.ink : "transparent"
                                    x: 3; y: 3; radius: 10
                                }
                                contentItem: Rectangle {
                                    radius: 10
                                    Behavior on color { ColorAnimation { duration: Motion.ms(130) } }
                                    color: link.current ? win.accents[link.modelData] : link.hovered ? win.kit.highlight : win.kit.face
                                    border.color: win.kit.ink
                                    border.width: link.current || link.activeFocus ? 2 : 0
                                    Rectangle {
                                        x: 9; anchors.verticalCenter: parent.verticalCenter
                                        width: 32; height: 32; radius: 8
                                        color: link.current ? win.kit.face : win.accents[link.modelData]
                                        border.width: 1; border.color: win.kit.ink
                                        Text {
                                            anchors.centerIn: parent
                                            font.family: win.kit.iconFont.family
                                            font.pixelSize: 16; text: win.icons[link.modelData]
                                            color: link.current ? win.kit.text : Skin.readable(parent.color, win.kit.onFill)
                                        }
                                    }
                                    Column {
                                        x: 50; width: parent.width - 58; anchors.verticalCenter: parent.verticalCenter
                                        spacing: 1
                                        Text { width: parent.width; elide: Text.ElideRight; text: win.pages[link.modelData]; font: win.kit.strongFont; color: link.current ? Skin.readable(win.accents[link.modelData], win.kit.onFill) : win.kit.text }
                                        Text { width: parent.width; elide: Text.ElideRight; text: win.details[link.modelData]; font: win.kit.smallFont; color: link.current ? Skin.readable(win.accents[link.modelData], win.kit.onFill) : win.kit.secondary }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    Item {
        id: heading
        anchors { left: rail.right; right: parent.right; top: titleBar.bottom; margins: 22 }
        height: 42
        Text {
            text: win.showingSearch ? "Search results" : win.pages[win.page]
            color: win.kit.text
            font.pixelSize: 30; font.weight: Font.Black
        }
        Row {
            visible: win.showingSearch
            anchors.right: parent.right
            spacing: 10
            Tag {
                anchors.verticalCenter: parent.verticalCenter
                look: win.kit; fill: win.searchResults.length ? win.kit.yellow : win.kit.coral
                label: win.searchResults.length + (win.searchResults.length === 1 ? " match" : " matches")
            }
            ButtonChip {
                objectName: "settings-search-clear"
                label: "Clear search"; height: 34; fill: win.kit.face
                onClicked: { search.text = ""; win.searchDismissed = false }
            }
        }
        Row {
            visible: !win.showingSearch && win.page < 2
            anchors.right: parent.right
            spacing: 12
            Choice {
                width: 208
                Accessible.name: "Selected bar"
                model: win.draft.bars.map((b,i) => win.barLabel(b,i))
                value: win.barLabel(win.bar, win.selected)
                onActivated: index => win.selectBar(index)
            }
            ButtonChip {
                objectName: "add-bar"
                label: "+ Add bar"; height: 36; fill: win.kit.green
                onClicked: {
                    Model.addBar(win.draft)
                    win.refresh()
                    win.selected = win.draft.bars.length - 1
                    win.page = 0
                    scroll.contentY = 0
                }
            }
            ButtonChip {
                objectName: "remove-bar"
                enabled: win.draft.bars.length > 1
                label: "Remove"; height: 36; fill: win.kit.coral
                onClicked: {
                    const index = win.selected
                    const removed = win.draft.bars[index]
                    win.askConfirm(
                        "Remove bar?",
                        "Remove \"" + Model.title(removed) + "\" (" + win.friendly(removed.edge) + ") and its widget configuration?",
                        "Remove bar",
                        () => {
                            win.selected = 0
                            const first = Model.frameLeader(win.draft, removed)
                            win.draft.bars.splice(index, 1)
                            Model.transferFrame(first, Model.frameLeader(win.draft, removed))
                            win.refresh()
                        }
                    )
                }
            }
        }
    }
    Flickable {
        id: scroll
        objectName: "settings-scroll"
        anchors { top: heading.bottom; left: rail.right; right: parent.right; bottom: footer.top; margins: 20 }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 3000
        maximumFlickVelocity: 4500
        pixelAligned: true
        contentWidth: width
        contentHeight: (win.showingSearch ? searchPane.implicitHeight : body.height) + 16
        ScrollBar.vertical: BrutScrollBar { id: mainScrollBar; look: win.kit }
        SmoothWheel { flickable: scroll; step: 124 }

        Column {
            id: searchPane
            objectName: "settings-search-results"
            visible: win.showingSearch
            x: 6
            width: scroll.width - 24
            spacing: 10

            Rectangle {
                visible: win.searchResults.length === 0
                width: parent.width; height: 96; radius: 14
                color: win.kit.face; border.width: 2; border.color: win.kit.ink
                Column {
                    anchors.centerIn: parent; spacing: 4
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "No matching settings for \"" + search.text.trim() + "\""
                        font: win.kit.titleFont; color: win.kit.text
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Try searching a widget name (Lock keys, Weather, File shelf), feature (Matugen, Grid, Blur) or page."
                        font: win.kit.smallFont; color: win.kit.secondary
                    }
                }
            }

            Repeater {
                model: win.searchResults
                delegate: AbstractButton {
                    id: resBtn
                    required property var modelData
                    required property int index
                    objectName: "search-result-" + index
                    width: searchPane.width
                    height: 68
                    padding: 0
                    onClicked: win.openSearchResult(modelData)
                    background: Rectangle {
                        radius: 12
                        color: resBtn.hovered ? win.kit.highlight : win.kit.face
                        border.width: resBtn.hovered || resBtn.activeFocus ? 3 : 2
                        border.color: win.kit.ink
                    }
                    contentItem: Item {
                        anchors.fill: parent
                        Rectangle {
                            id: resIconBox
                            x: 12; anchors.verticalCenter: parent.verticalCenter
                            width: 40; height: 40; radius: 10
                            color: Model.resolvedColor(Skin.current, resBtn.modelData.tone, "accent")
                            border.width: 2; border.color: win.kit.ink
                            Text {
                                anchors.centerIn: parent
                                text: resBtn.modelData.icon || "\ue713"
                                font.family: win.kit.iconFont.family; font.pixelSize: 18
                                color: Skin.readable(parent.color, win.kit.onFill)
                            }
                        }
                        Column {
                            x: 64; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 156
                            spacing: 2
                            Row {
                                spacing: 8
                                Text {
                                    text: resBtn.modelData.title
                                    font: win.kit.strongFont; color: win.kit.text
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Tag {
                                    anchors.verticalCenter: parent.verticalCenter
                                    look: win.kit; fill: win.kit.inset
                                    label: resBtn.modelData.tag
                                }
                                Tag {
                                    visible: !!resBtn.modelData.widget
                                    anchors.verticalCenter: parent.verticalCenter
                                    look: win.kit
                                    fill: resBtn.modelData.widget && Model.placed(win.bar).includes(resBtn.modelData.widget) ? win.kit.green : win.kit.sky
                                    label: resBtn.modelData.widget && Model.placed(win.bar).includes(resBtn.modelData.widget) ? "On bar" : "In catalog"
                                }
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: resBtn.modelData.desc
                                font: win.kit.smallFont; color: win.kit.secondary
                            }
                        }
                        Tag {
                            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                            look: win.kit; fill: resBtn.hovered ? win.kit.yellow : win.kit.inset
                            label: "Open →"
                        }
                    }
                }
            }
        }

        Loader {
            id: body
            visible: !win.showingSearch
            x: 6
            width: scroll.width - 24
            onLoaded: pageIn.restart()
            NumberAnimation {
                id: pageIn
                target: body; property: "opacity"
                from: 0.35; to: 1; duration: Motion.ms(140)
                easing.type: Easing.OutCubic
            }
            sourceComponent: [bars, widgets, desktop, dock, palettePage, updatesPage, quickPage, wallpapersPage, hotzonesPage, hotkeysPage, clipboardPage, osdPage, diagnosticsPage, aboutPage, barMenuPage, launcherPage, dashboardPage, lyricsPage, calendarPage, networkPage, screenTimePage, fileShelfPage, notificationsPage, quickControlPage, aiUsagePage, githubPage][win.page]
        }
    }

    Component { id: launcherPage; QuickMenuPage { win: win; kit: win.kit; panel: "launcher" } }
    Component { id: fileShelfPage; FileShelfPage { win: win; kit: win.kit } }
    Component { id: quickControlPage; QuickControlPage { win: win; kit: win.kit } }
    Component { id: aiUsagePage; AiUsagePage { win: win; kit: win.kit } }
    Component { id: githubPage; GitHubPage { win: win; kit: win.kit } }
    Component { id: screenTimePage; ScreenTimePage { win: win; kit: win.kit } }
    Component { id: networkPage; NetworkPage { win: win; kit: win.kit } }
    Component { id: calendarPage; CalendarPage { win: win; kit: win.kit } }
    Component { id: lyricsPage; LyricsPage { win: win; kit: win.kit } }
    Component { id: dashboardPage; QuickMenuPage { win: win; kit: win.kit; panel: "dashboard" } }

    Component {
        id: bars
        BarsPage {
            win: win
            kit: win.kit
        }
    }

    Component {
        id: quickPage
        Column {
            spacing: 16
            Group {
                heading: "Quick settings"
                Hint { width: parent.width; text: "Drag the grip or use the arrows to reorder. Click a size to cycle through compact, standard and wide tiles." }
                Flow {
                    id: tileGrid
                    width: parent.width
                    spacing: 12
                    property int target: -1
                    function hit(x, y) {
                        for (let i = 0; i < arrangement.count; i++) {
                            const t = arrangement.itemAt(i)
                            if (x >= t.x && x <= t.x + t.width && y >= t.y && y <= t.y + t.height) return i
                        }
                        return -1
                    }
                    Repeater {
                        id: arrangement
                        model: Model.tileOrder(win.draft)
                        delegate: Rectangle {
                            id: entry
                            required property int index
                            required property string modelData
                            readonly property int span: Model.tileSpan(win.draft, modelData)
                            width: Math.floor((tileGrid.width + 12) * span / 4) - 12
                            height: 96; radius: 10
                            color: tileGrid.target === index ? win.kit.highlight : win.kit.inset
                            border.width: 2; border.color: win.kit.ink
                            Behavior on color { ColorAnimation { duration: Motion.ms(100) } }
                            function moveTo(target) {
                                if (target < 0 || index === target) return
                                const order = Model.tileOrder(win.draft).slice()
                                order.splice(index, 1)
                                order.splice(target, 0, modelData)
                                win.setValue(win.draft, "quickTiles", order)
                            }
                            Row {
                                x: 10; y: 10; spacing: 8
                                Text {
                                    text: "⠿"; color: win.kit.text; font.pixelSize: 18
                                    width: 16; anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    width: entry.width - 44; text: entry.modelData
                                    elide: Text.ElideRight; font: win.kit.strongFont; color: win.kit.text
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            MouseArea {
                                x: 0; y: 0; width: parent.width; height: 42
                                objectName: "grip-" + entry.modelData
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                preventStealing: true
                                onPositionChanged: mouse => {
                                    if (!pressed) return
                                    const point = mapToItem(tileGrid, mouse.x, mouse.y)
                                    tileGrid.target = tileGrid.hit(point.x, point.y)
                                }
                                onCanceled: tileGrid.target = -1
                                onReleased: {
                                    const target = tileGrid.target
                                    tileGrid.target = -1
                                    entry.moveTo(target)
                                }
                            }
                            Row {
                                x: 9; y: 49; spacing: entry.span === 1 && entry.width < 158 ? 4 : 6
                                ButtonChip {
                                    objectName: "size-" + entry.modelData
                                    width: entry.span === 1 ? 28 : 102
                                    label: entry.span === 1 ? "S" : Model.tileSize(win.draft, entry.modelData)
                                    Accessible.name: entry.modelData + " size " + Model.tileSize(win.draft, entry.modelData)
                                    fill: win.kit.accent
                                    onClicked: {
                                        const sizes = Model.tileSizes
                                        const i = sizes.indexOf(Model.tileSize(win.draft, entry.modelData))
                                        const next = Object.assign({}, win.draft.tileSizes ?? {}, { [entry.modelData]: sizes[(i+1)%3] })
                                        win.setValue(win.draft, "tileSizes", next)
                                    }
                                }
                                Repeater {
                                    model: [-1, 1, 0]
                                    delegate: ButtonChip {
                                        required property int modelData
                                        width: entry.span === 1 && entry.width < 158 ? 25 : 30
                                        label: modelData < 0 ? "←" : modelData > 0 ? "→" : "×"
                                        Accessible.name: modelData < 0 ? "Move earlier" : modelData > 0 ? "Move later" : "Remove"
                                        enabled: entry.index + modelData >= 0 && entry.index + modelData < Model.tileOrder(win.draft).length
                                        onClicked: {
                                            if (modelData) entry.moveTo(entry.index + modelData)
                                            else win.askConfirm(
                                                "Remove quick tile?",
                                                "Remove \"" + entry.modelData + "\" from the Control Center grid?",
                                                "Remove tile",
                                                () => win.setValue(win.draft, "quickTiles", Model.tileOrder(win.draft).filter(t => t !== entry.modelData))
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                Flow {
                    width: parent.width; spacing: 12
                    Repeater {
                        model: Model.quickTiles.filter(t => !Model.tileOrder(win.draft).includes(t))
                        delegate: ButtonChip {
                            required property string modelData
                            label: "+ " + modelData
                            objectName: "quick-add-" + modelData
                            fill: win.kit.green
                            onClicked: win.setValue(win.draft, "quickTiles", Model.tileOrder(win.draft).concat(modelData))
                        }
                    }
                }
            }
            Group {
                heading: "Open the panel"
                Hint { width: parent.width; text: "Right-click a bar gap and choose Control Center, or add Control center to any bar for one-click access." }
                ButtonChip { label: "Arrange bar widgets"; fill: win.kit.accent; onClicked: win.page = 1 }
            }
        }
    }

    Component {
        id: widgets
        WidgetsPage {
            win: win
            kit: win.kit
        }
    }

    Component {
        id: desktop
        DesktopPage {
            win: win
            kit: win.kit
        }
    }

    Component {
        id: dock
        DockPage {
            win: win
            kit: win.kit
        }
    }

    Component {
        id: wallpapersPage
        WallpapersPage {
            win: win
            kit: win.kit
        }
    }

    Component {
        id: hotzonesPage
        HotzonesPage {
            win: win
            kit: win.kit
        }
    }

    Component {
        id: hotkeysPage
        HotkeysPage {
            win: win
            kit: win.kit
        }
    }

    Component {
        id: clipboardPage
        ClipboardPage {
            win: win
            kit: win.kit
        }
    }

    Component {
        id: osdPage
        OsdNotificationsPage {
            win: win
            kit: win.kit
            section: "osd"
        }
    }

    Component {
        id: notificationsPage
        OsdNotificationsPage {
            win: win
            kit: win.kit
            section: "notifications"
        }
    }

    Component {
        id: diagnosticsPage
        DiagnosticsPage {
            win: win
            kit: win.kit
        }
    }

    Component {
        id: aboutPage
        AboutPage {
            win: win
            kit: win.kit
        }
    }

    Component {
        id: barMenuPage
        BarMenuPage {
            win: win
            kit: win.kit
        }
    }

    Component { id: updatesPage; Updates { width: parent.width; look: win.kit; settingsWindow: win } }
    Component {
        id: palettePage
        AppearancePage {
            win: win
            kit: win.kit
        }
    }

    Rectangle {
        id: footer
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 70
        color: Qt.alpha(win.kit.inset, Math.min(1, Skin.settingsOpacity + 0.06))
        Rectangle { width: parent.width; height: 2; color: win.kit.ink }
        Hint {
            x: 22
            width: parent.width - actions.width - 60
            anchors.verticalCenter: parent.verticalCenter
            text: win.message || win.fileError || win.savedNotice
                || (win.hasChanges ? "You have unsaved changes. Apply writes a backup and keeps this window open."
                    : (win.page === 18 ? "Events and calendar changes save independently." : win.page === 2 ? "Desktop widgets save independently. No pending shell changes." : "All changes saved."))
            color: win.message || win.fileError ? win.theme.colors.critical
                : win.savedNotice ? win.theme.colors.success : win.kit.secondary
        }
        Row {
            id: actions
            anchors { right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter }
            spacing: 14
            ButtonChip {
                visible: !!win.fileError || !!win.message
                label: "Discard & reload"
                onClicked: win.reloadFile()
            }
            ButtonChip {
                objectName: "cancel-changes"
                label: "Cancel"
                height: 38
                enabled: win.hasChanges
                opacity: enabled ? 1 : 0.45
                onClicked: win.requestDiscard()
            }
            ButtonChip {
                label: "Apply changes"
                objectName: "apply"
                height: 38
                fill: win.kit.green
                enabled: !!win.saved && win.hasChanges
                opacity: enabled ? 1 : 0.45
                onClicked: {
                    forceActiveFocus()
                    win.requestApply()
                }
            }
        }
    }

    // Native 8-edge resize handles for the frameless window
    Item {
        anchors.fill: parent
        visible: !windowFrame.isMax
        z: 40
        MouseArea { anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8 } height: 4; cursorShape: Qt.SizeVerCursor; onPressed: win.startSystemResize(Qt.TopEdge) }
        MouseArea { anchors { bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8 } height: 6; cursorShape: Qt.SizeVerCursor; onPressed: win.startSystemResize(Qt.BottomEdge) }
        MouseArea { anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 8; bottomMargin: 8 } width: 6; cursorShape: Qt.SizeHorCursor; onPressed: win.startSystemResize(Qt.LeftEdge) }
        MouseArea { anchors { right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: 8; bottomMargin: 8 } width: 6; cursorShape: Qt.SizeHorCursor; onPressed: win.startSystemResize(Qt.RightEdge) }
        MouseArea { anchors { top: parent.top; left: parent.left } width: 10; height: 10; cursorShape: Qt.SizeFDiagCursor; onPressed: win.startSystemResize(Qt.TopEdge | Qt.LeftEdge) }
        MouseArea { anchors { top: parent.top; right: parent.right } width: 10; height: 10; cursorShape: Qt.SizeBDiagCursor; onPressed: win.startSystemResize(Qt.TopEdge | Qt.RightEdge) }
        MouseArea { anchors { bottom: parent.bottom; left: parent.left } width: 10; height: 10; cursorShape: Qt.SizeBDiagCursor; onPressed: win.startSystemResize(Qt.BottomEdge | Qt.LeftEdge) }
        MouseArea { anchors { bottom: parent.bottom; right: parent.right } width: 10; height: 10; cursorShape: Qt.SizeFDiagCursor; onPressed: win.startSystemResize(Qt.BottomEdge | Qt.RightEdge) }
    }

    ConfirmDialog {
        id: confirmModal
        objectName: "settings-confirm"
        look: win.kit
    }
    } // end windowFrame
}
