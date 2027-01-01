.pragma library

var meterOptions = {
    display: ["icon + text", "ring", "ring + text", "graph", "graph + text", "text", "icon"],
    updateInterval: [2000, 1000, 5000, 10000]
}
var drives = "CDEFGHIJKLMNOPQRSTUVWXYZAB".split("")
var meterModes = ["inherit"].concat(meterOptions.display)
var performanceIcons = {
    cpu: [
        { glyph: "\ueea1", name: "Chip" },
        { glyph: "\ue950", name: "Processor" },
        { glyph: "\ue9d9", name: "Pulse" },
        { glyph: "\ue7f8", name: "Gauge" },
        { glyph: "\ue945", name: "Speed" },
        { glyph: "\uec4a", name: "Bolt" }
    ],
    memory: [
        { glyph: "\ueea0", name: "RAM" },
        { glyph: "\ue964", name: "Grid" },
        { glyph: "\ue74c", name: "Stack" },
        { glyph: "\ue958", name: "Blocks" },
        { glyph: "\ue8b7", name: "Vault" },
        { glyph: "\ue7f8", name: "Gauge" }
    ],
    gpu: [
        { glyph: "\uf211", name: "GPU Card" },
        { glyph: "\ue7f4", name: "Display" },
        { glyph: "\ue7fc", name: "Gaming" },
        { glyph: "\uec4a", name: "Turbo" },
        { glyph: "\ue945", name: "Perf" },
        { glyph: "\ue81e", name: "3D" },
        { glyph: "\ueea1", name: "Chip" }
    ],
    vram: [
        { glyph: "\ue7f4", name: "Display" },
        { glyph: "\ueea0", name: "Memory" },
        { glyph: "\uf211", name: "GPU Card" },
        { glyph: "\ue964", name: "Grid" },
        { glyph: "\ue74c", name: "Layers" },
        { glyph: "\ue81e", name: "3D" }
    ],
    disk: [
        { glyph: "\ueda2", name: "Drive" },
        { glyph: "\ue74e", name: "Disk" },
        { glyph: "\uec50", name: "Storage" },
        { glyph: "\ue8b7", name: "Folder" },
        { glyph: "\ue8f1", name: "Library" },
        { glyph: "\ue958", name: "Blocks" }
    ]
}

function selectedGpus(perf) {
    if (Array.isArray(perf?.gpus) && perf.gpus.length) {
        const clean = perf.gpus.filter((n, i, a) => Number.isInteger(n) && n >= 0 && n <= 3 && a.indexOf(n) === i)
        if (clean.length) return clean
    }
    const idx = Number.isInteger(perf?.gpuIndex) ? perf.gpuIndex : 0
    return [Math.max(0, Math.min(3, idx))]
}

function gpuStyle(perf, idx) {
    const k = String(idx)
    const raw = (perf?.gpuStyles && typeof perf.gpuStyles === "object" && perf.gpuStyles[k]) || {}
    const fallbackColor = idx === 0 ? (perf?.gpuColor ?? "") : (idx === 1 ? (perf?.gpu1Color ?? "") : "")
    return {
        label: typeof raw.label === "string" ? raw.label.trim().slice(0, 12) : "",
        icon: typeof raw.icon === "string" ? raw.icon.slice(0, 4) : "",
        color: typeof raw.color === "string" ? raw.color : fallbackColor,
        mode: meterModes.includes(raw.mode) ? raw.mode : "inherit",
        vramColor: typeof raw.vramColor === "string" ? raw.vramColor : ""
    }
}

function selectedDrives(perf) {
    if (Array.isArray(perf?.drives) && perf.drives.length) {
        const clean = perf.drives
            .map(d => String(d || "").trim().toUpperCase().replace(/:$/, ""))
            .filter((d, i, a) => /^[A-Z]$/.test(d) && a.indexOf(d) === i)
        if (clean.length) return clean
    }
    const single = String(perf?.drive || "C").trim().toUpperCase().replace(/:$/, "")
    return [/^[A-Z]$/.test(single) ? single : "C"]
}

function dashboardPerfSettings(state) {
    const d = state?.dashboardPerf ?? {}
    const drivesList = Array.isArray(d.drives)
        ? d.drives.map(x => String(x || "").trim().toUpperCase().replace(/:$/, "")).filter((x, i, a) => /^[A-Z]$/.test(x) && a.indexOf(x) === i)
        : []
    return {
        cpu: d.cpu !== false,
        memory: d.memory !== false,
        gpu: d.gpu !== false,
        storage: d.storage !== false,
        network: d.network !== false,
        drives: drivesList
    }
}
