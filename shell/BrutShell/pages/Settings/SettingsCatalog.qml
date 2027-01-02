import QtQuick
import "../../Model.js" as Model

// SettingsWindow owns the page components. Search results, keyboard navigation
// and the sidebar all use their stable indices, even when the sidebar is filtered.
QtObject {
    required property var pages
    required property string query

    function pageKeywords(page) {
        return page.title + " " + page.desc + " " + page.terms
    }

    readonly property var navGroups: [
        { id: "layout", title: "BARS & LAYOUT", items: [0, 1, 14, 3, 2] },
        { id: "panels", title: "PANELS & HUBS", items: [16, 6, 23, 15] },
        { id: "features", title: "FEATURES", items: [18, 21, 19, 20] },
        { id: "integrations", title: "EXTERNAL INTEGRATIONS", items: [27, 24, 25, 17] },
        { id: "input", title: "INPUT & SHORTCUTS", items: [9, 8, 10] },
        { id: "alerts", title: "ALERTS & LOOKS", items: [11, 22, 4, 7] },
        { id: "system", title: "SYSTEM", items: [5, 26, 12, 13] }
    ]
    readonly property string queryNorm: query.toLowerCase().replace(/\s/g, "")
    readonly property var filteredGroups: {
        const out = []
        for (const g of navGroups) {
            const hits = g.items.filter(i => {
                if (!queryNorm) return true
                return (pageKeywords(pages[i]) + " " + g.title)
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

    readonly property var searchCatalog: {
        const list = [
            { title: "Matugen · Wallpaper Colors", desc: "Auto-extract palette, Smart mode, schemes & color swatches", page: 4, subTab: 1, icon: "\ue91b", tag: "Appearance", tone: "purple", keywords: "matugen wallpaper colors smart scheme tonal spot vibrant palette hex cache limit size wait sync transitions" },
            { title: "Backdrop, Blur, Acrylic & Mica", desc: "Windows 11 blur, opacity sliders & floating/connected popup style", page: 4, subTab: 2, icon: "\ue74c", tag: "Appearance", tone: "sky", keywords: "backdrop blur acrylic mica opacity popup connected floating corners" },
            { title: "Motion & Theme Transitions", desc: "Theme effects, popup animations and shell speed", page: 4, subTab: 3, icon: "\ue945", tag: "Appearance", tone: "yellow", keywords: "motion theme transitions random effects duration circle sweep diamond popup animation speed slide fade zoom instant" },
            { title: "App Theme Sync · Windows Terminal, Discord & VS Code", desc: "Export & auto-sync active palette to Terminal, Vencord, VS Code, Cursor, Spicetify & more", page: 4, subTab: 4, icon: "\ue895", tag: "Appearance", tone: "green", keywords: "app sync export theme windows terminal discord vencord equicord vesktop betterdiscord vscode cursor spicetify wezterm alacritty obsidian css json" },
            { title: "Colorful Bar Widgets", desc: "Toggle multi-accent colors from the active theme preset", page: 4, subTab: 0, icon: "\ue790", tag: "Appearance", tone: "pink", keywords: "colorful widgets theme preset palette dark light" },
            { title: "Desktop Snap Grid", desc: "Grid size, auto-show during drag and snap-all controls", page: 2, subTab: 2, icon: "\uf0e2", tag: "Desktop widgets", tone: "green", keywords: "grid snap drag hud overlay align pixels" },
            { title: "Windhawk Taskbar Styler", desc: "Windows 11 floating dock presets, Tray/Search/Widgets toggles & JSON", page: 3, subTab: 4, icon: "\ue8a1", tag: "Dock", tone: "accent", keywords: "windhawk styler docklike taskbar tray widgets search json" },
            { title: "Dashboard Tabs & Quick Buttons", desc: "Choose which tabs appear in Dashboard (Wellbeing, Network, Files…)", page: 16, subTab: -1, icon: "\ue8a9", tag: "Dashboard", tone: "yellow", keywords: "dashboard tabs overview media performance weather wellbeing network files shortcuts" },
            { title: "Quick Control · Sliders, App Mixer & Toggles", desc: "Customize backdrop, click-outside close, sections & quick action tiles", page: 23, subTab: -1, icon: "\ue9e9", tag: "Control center", tone: "purple", keywords: "quick control deck app volume mixer per app audio mic brightness media hotkey keybind backdrop" },
            { title: "AI Usage · Codex, Claude & Antigravity", desc: "Local quota bars, tokens, sessions & Dashboard AI Usage tab", page: 24, subTab: -1, icon: "\ue99a", tag: "AI Usage", tone: "purple", keywords: "ai usage codex claude antigravity quota rate limits tokens turns" },
            { title: "GitHub · Contributions, Streak & Inbox", desc: "Configure username, gh CLI or local PAT for bar & desktop GitHub widgets", page: 25, subTab: -1, icon: "github", tag: "GitHub", tone: "green", keywords: "github contributions heatmap colors palette streak commits repos pull requests notifications token" },
            { title: "Custom Shortcuts & Block Windows Keys", desc: "Launch apps via global hotkeys or block Win+V, Win+W and more", page: 9, subTab: -1, icon: "\ue765", tag: "Hotkeys", tone: "sky", keywords: "hotkey shortcut keybind custom app block windows admin helper" },
            { title: "Network Usage History & Retention", desc: "Hourly/daily/monthly charts, unlimited retention & disk usage", page: 19, subTab: -1, icon: "\ueda3", tag: "Network", tone: "teal", keywords: "network traffic speed history retention unlimited days size limit" },
            { title: "Screen Time & Digital Wellbeing", desc: "Daily limit, idle timeout, unlimited history & 30-day chart", page: 20, subTab: -1, icon: "\ue916", tag: "Screen time", tone: "orange", keywords: "screen time digital wellbeing active idle limit unlimited history" },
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
                title: Model.desktopLabel(dk) + " desktop widget",
                desc: "Customize position, scale, click-through & appearance on desktop",
                page: 2, subTab: 0, icon: "\ue8a9", tag: "Desktop widget", tone: "green",
                keywords: dk + " desktop widget click through frameless slider random collage gallery weather clock"
            })
        }
        for (let i = 0; i < pages.length; ++i) {
            list.push({
                title: pages[i].title,
                desc: pages[i].desc,
                page: i, subTab: -1, icon: pages[i].icon, tag: "Settings page", tone: "yellow",
                keywords: pageKeywords(pages[i]) + " " + (navGroups.find(group => group.items.includes(i))?.title ?? "")
            })
        }
        // Normalize once when the catalog changes. Only the query changes on each keystroke.
        return list.map(item => {
            const title = item.title.toLowerCase()
            const text = (item.title + " " + item.desc + " " + item.tag + " " + item.keywords).toLowerCase()
            return { item, title, text, compact: text.replace(/\s+/g, "") }
        })
    }
    readonly property var results: {
        const raw = query.trim().toLowerCase()
        if (!raw) return []
        const compact = raw.replace(/\s+/g, "")
        const tokens = raw.split(/\s+/).filter(Boolean)
        const scored = []
        for (const entry of searchCatalog) {
            if (!tokens.every(tok => entry.text.includes(tok)) && !entry.compact.includes(compact)) continue
            const t = entry.title
            const item = entry.item
            const rank = t === raw ? 0 : t.startsWith(raw) ? 1 : t.includes(raw) ? 2 : item.widget ? 3 : 4
            scored.push({ rank, item })
        }
        scored.sort((a, b) => a.rank - b.rank || a.item.title.localeCompare(b.item.title))
        return scored.slice(0, 24).map(s => s.item)
    }
}
