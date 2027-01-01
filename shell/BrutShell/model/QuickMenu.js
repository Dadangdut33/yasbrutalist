.pragma library
.import "Hotzones.js" as Hotzones
.import "Hotkeys.js" as Hotkeys
.import "Gallery.js" as Gallery

var quickMenuDefaults = {
    dashboard: ["wallpapers", "notes", "tasks"],
    launcher: ["dashboard", "clipboardPlus", "wallpapers", "settings"]
}
function launcherSettings(state) {
    const current = state?.launcher ?? {}
    const old = state?.dock?.settings?.Taskbar ?? {}
    const backend = current.backend ?? old.everythingBackend
    return {
        files: current.files ?? old.everythingSearch ?? true,
        backend: ["disk", "everything"].includes(backend) ? backend : "auto",
        remember: !!current.remember,
        recent: current.recent !== false
    }
}
function quickCatalog(state, panel) {
    const names = {wallpapers: "Walls", controlCenter: "Controls", volumeBrightness: "Levels"}
    const items = Hotzones.hotzonePopups.filter(a => a.id !== panel).map(a =>
        Object.assign({}, a, {name: names[a.id] ?? a.name}))
    items.push({id:"settings", name:"Settings", tone:"face", icon:"\ue713"})
    items.push({id:"taskmgr", name:"Task Mgr", tone:"orange", icon:"\ue9d9"})
    items.push({id:"terminal", name:"Terminal", tone:"green", icon:"\ue756"})
    items.push({id:"snip", name:"Snip", tone:"pink", icon:"\uef1f"})
    items.push({id:"lock", name:"Lock PC", tone:"coral", icon:"\ue72e"})
    for (const c of Hotkeys.hotkeySettings(state).custom)
        if (c.command.trim()) items.push({id: "custom:" + c.id, name: c.name, icon:"\ue8a7", tone:"yellow"})
    if (panel === "dashboard") {
        for (const item of items) item.defaultIcon = item.icon
        for (const extra of Array.isArray(state?.dashboardShortcuts) ? state.dashboardShortcuts : []) {
            if (typeof extra?.id !== "string") continue
            if (extra.id.startsWith("launch:"))
                items.push({id:extra.id, name:extra.name, command:extra.command, tone:"sky", icon:"\ue8a7"})
            const item = items.find(a => a.id === extra.id)
            if (item) {
                if (extra.icon) item.icon = extra.icon
                if (extra.image) item.image = Gallery.photoUrl(extra.image)
            }
        }
    }
    return items
}
function quickMenu(state, panel) {
    const ids = state?.quickMenus?.[panel]
    const catalog = quickCatalog(state, panel)
    return (Array.isArray(ids) ? ids : quickMenuDefaults[panel])
        .filter((id,i,list) => list.indexOf(id) === i)
        .map(id => catalog.find(a => a.id === id)).filter(Boolean)
        .slice(0, panel === "dashboard" ? 8 : 5)
}
