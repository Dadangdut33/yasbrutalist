.pragma library

var meterOptions = {
    display: ["icon + text", "ring", "ring + text", "graph", "graph + text", "text", "icon", "value only"],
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

// Sensor options are local to one bar widget. GPU keys follow YASB's adapter index.
function sensorOptions(widget, settings) {
    const all = widget === "Performance"
    const devices = []
    if (all || widget === "Cpu") devices.push(["cpu", "CPU"])
    if (all || widget === "Gpu") {
        for (const i of selectedGpus(settings)) devices.push(["gpu" + i, "GPU " + i])
    }
    if (all || widget === "Memory") devices.push(["memory", "RAM"])
    if (all || widget === "Disk") devices.push(["disk", "Storage"])
    const options = []
    for (const [device, label] of devices) {
        for (const power of [false, true]) {
            const key = device + (power ? "Power" : "Temp")
            const style = settings?.sensors?.[key] ?? {}
            options.push({
                key, device, label, power, unit: power ? "W" : "°C",
                title: label + (power ? " power" : " temperature"),
                enabled: style.enabled === true,
                icon: style.icon || (power ? "\ue945" : "\ue9ca"),
                color: style.color || "",
                mode: meterModes.includes(style.mode) ? style.mode : "inherit",
                scale: Number.isFinite(style.scale) && style.scale > 0 ? style.scale : (power ? 250 : 100)
            })
        }
    }
    return options
}

function validSensors(sensors) {
    if (sensors === undefined) return true
    if (!sensors || typeof sensors !== "object" || Array.isArray(sensors)) return false
    return Object.keys(sensors).every(k => {
        const s = sensors[k]
        return /^(cpu|gpu[0-3]|memory|disk)(Temp|Power)$/.test(k) && s && typeof s === "object" && !Array.isArray(s)
            && (s.mode === undefined || meterModes.includes(s.mode))
            && (s.enabled === undefined || typeof s.enabled === "boolean")
            && (s.icon === undefined || typeof s.icon === "string")
            && (s.color === undefined || typeof s.color === "string")
            && (s.scale === undefined || Number.isInteger(s.scale) && s.scale > 0 && s.scale <= 2000)
    })
}

var hardwareProviders = ["auto", "LibreHardwareMonitor", "OpenHardwareMonitor", "off"]

function hardwareProvider(state) {
    return hardwareProviders.includes(state?.hardwareProvider) ? state.hardwareProvider : "auto"
}

function validateHardwareProvider(state) {
    return state.hardwareProvider === undefined || hardwareProviders.includes(state.hardwareProvider)
        ? "" : "Choose a supported hardware monitor."
}

// The popup lists usage metrics only. The bar and its preview also show
// independent temperature and power readings beside their device.
function barMeters(widget, settings) {
    const all = widget === "Performance"
    const meters = []
    const sensors = sensorOptions(widget, settings).filter(s => s.enabled)
    function addSensors(device) {
        for (const sensor of sensors.filter(s => s.device === device))
            meters.push({kind: "sensor", id: sensor.key, sensor})
    }
    function add(kind, gpuIdx = -1, driveLetter = "") {
        const id = gpuIdx >= 0 ? kind + "-" + gpuIdx : driveLetter ? "disk-" + driveLetter : kind
        meters.push({id, kind, gpuIdx, driveLetter})
    }
    if (all ? settings.cpu !== false : widget === "Cpu") add("cpu")
    addSensors("cpu")
    if (all ? settings.memory !== false : widget === "Memory") add("memory")
    addSensors("memory")
    if (all || widget === "Gpu") {
        const gpus = selectedGpus(settings)
        for (const gpu of gpus) {
            if (!all || settings.gpu) add("gpu", gpu)
            addSensors("gpu" + gpu)
        }
        if (all && settings.vram) for (const gpu of gpus) add("vram", gpu)
    }
    if (all ? settings.disk : widget === "Disk")
        for (const drive of selectedDrives(settings)) add("disk", -1, drive)
    addSensors("disk")
    return meters
}

function meterMode(settings, entry) {
    const sensor = entry.sensor
    if (sensor?.mode && sensor.mode !== "inherit") return sensor.mode
    // A sensor belongs to its device even if the usage meter is hidden.
    const device = sensor?.device
    const kind = device?.startsWith("gpu") ? "gpu" : (device || entry.kind)
    const gpuIdx = device && kind === "gpu" ? Number(device.slice(3)) : entry.gpuIdx
    if (kind === "gpu" && gpuIdx >= 0) {
        const mode = gpuStyle(settings, gpuIdx).mode
        if (mode !== "inherit") return mode
    }
    const mode = settings[kind + "Mode"]
    return mode && mode !== "inherit" ? mode : settings.display || "icon + text"
}

function meterName(settings, entry) {
    if (entry.sensor) return entry.sensor.label
    if (entry.kind === "cpu") return "CPU"
    if (entry.kind === "memory") return "RAM"
    if (entry.kind === "disk") return entry.driveLetter + ":"
    const label = gpuStyle(settings, entry.gpuIdx).label
    const multiple = selectedGpus(settings).length > 1
    if (entry.kind === "vram") return label ? "V·" + label : multiple ? "V" + entry.gpuIdx : "VRAM"
    return label || (multiple ? "G" + entry.gpuIdx : "GPU")
}
