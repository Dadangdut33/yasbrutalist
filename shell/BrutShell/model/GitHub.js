.pragma library

// Keep "sparkline" as the stored key for existing GitHub bar widgets.
var githubPresets = ["auto", "github", "custom"]
var githubGreens = ["#ebedf0", "#9be9a8", "#40c463", "#30a14e", "#216e39"]
var githubNightGreens = ["#161b22", "#0e4429", "#006d32", "#26a641", "#39d353"]
function githubHeatmapDays(value) {
    return Number.isFinite(value) ? Math.max(1, Math.min(112, Math.round(value))) : 14
}
function githubSettings(state) {
    const cfg = state?.github ?? {}
    const rawMin = Number(cfg.refreshMinutes)
    return {
        username: typeof cfg.username === "string" ? cfg.username.trim().replace(/^@+/, "") : "",
        refreshMinutes: Number.isFinite(rawMin) ? Math.max(5, Math.min(180, Math.round(rawMin))) : 15,
        useGhCli: cfg.useGhCli !== false,
        showMonths: cfg.showMonths !== false,
        heatmapPalette: githubPresets.includes(cfg.heatmapPalette) ? cfg.heatmapPalette : "auto",
        heatmapColors: githubGreens.map((fallback, i) => {
            const c = cfg.heatmapColors?.[i]
            return typeof c === "string" && /^#[0-9a-f]{6}$/i.test(c) ? c : fallback
        })
    }
}

// Parse GitHub FUNDING.yml into clickable sponsorship links for the About page.
function parseFundingYaml(raw) {
    if (!raw || typeof raw !== "string") return []
    const stripComment = line => {
        let inSingle = false, inDouble = false
        for (let i = 0; i < line.length; ++i) {
            const ch = line[i]
            if (ch === "'" && !inDouble) inSingle = !inSingle
            else if (ch === '"' && !inSingle) inDouble = !inDouble
            else if (ch === "#" && !inSingle && !inDouble) {
                if (i === 0 || /\s/.test(line[i - 1])) return line.slice(0, i)
            }
        }
        return line
    }
    const cleanVal = s => {
        let v = String(s || "").trim()
        if ((v.startsWith("'") && v.endsWith("'")) || (v.startsWith('"') && v.endsWith('"')))
            v = v.slice(1, -1).trim()
        return v
    }
    const parsed = {}
    let activeKey = ""
    for (const rawLine of raw.replace(/\r\n/g, "\n").split("\n")) {
        const line = stripComment(rawLine)
        if (!line.trim()) continue
        const listMatch = line.match(/^\s*-\s+(.+)$/)
        if (listMatch && activeKey) {
            const v = cleanVal(listMatch[1])
            if (v) parsed[activeKey].push(v)
            continue
        }
        const kvMatch = line.match(/^\s*([a-zA-Z0-9_]+)\s*:\s*(.*)$/)
        if (!kvMatch) { activeKey = ""; continue }
        const key = kvMatch[1].toLowerCase()
        const rest = kvMatch[2].trim()
        if (!parsed[key]) parsed[key] = []
        activeKey = key
        if (!rest) continue
        if (rest.startsWith("[") && rest.endsWith("]")) {
            const inner = rest.slice(1, -1)
            for (const part of inner.split(",")) {
                const v = cleanVal(part)
                if (v) parsed[key].push(v)
            }
            activeKey = ""
        } else {
            const v = cleanVal(rest)
            if (v) parsed[key].push(v)
        }
    }

    const platformMeta = {
        ko_fi:            { label: "Ko-fi",           icon: "\ueb51", tone: "coral",  build: u => "https://ko-fi.com/" + u },
        github:           { label: "GitHub Sponsors", icon: "\ueb51", tone: "pink",   build: u => "https://github.com/sponsors/" + u },
        patreon:          { label: "Patreon",         icon: "\ueb51", tone: "orange", build: u => "https://www.patreon.com/" + u },
        open_collective:  { label: "Open Collective", icon: "\ue716", tone: "sky",    build: u => "https://opencollective.com/" + u },
        liberapay:        { label: "Liberapay",       icon: "\ueb51", tone: "yellow", build: u => "https://liberapay.com/" + u },
        tidelift:         { label: "Tidelift",        icon: "\ue8f1", tone: "purple", build: u => "https://tidelift.com/subscription/pkg/" + u },
        community_bridge: { label: "LFX Mentorship",  icon: "\ue716", tone: "teal",   build: u => "https://funding.communitybridge.org/projects/" + u },
        issuehunt:        { label: "IssueHunt",       icon: "\ue716", tone: "green",  build: u => "https://issuehunt.io/r/" + u },
        otechie:          { label: "Otechie",         icon: "\ue716", tone: "sky",    build: u => "https://otechie.com/" + u }
    }
    const order = ["ko_fi", "github", "patreon", "open_collective", "liberapay", "tidelift", "community_bridge", "issuehunt", "otechie", "custom"]
    const links = []
    for (const key of order) {
        const vals = parsed[key]
        if (!vals || !vals.length) continue
        for (const rawVal of vals) {
            if (key === "custom") {
                const url = /^https?:\/\//i.test(rawVal) ? rawVal : ("https://" + rawVal.replace(/^\/+/, ""))
                const host = url.replace(/^https?:\/\//i, "").split("/")[0].toLowerCase()
                let label = host.replace(/^www\./, "")
                let icon = "\ue8c7"
                let tone = "sky"
                if (host.includes("paypal")) { label = "PayPal"; icon = "\ue8c7"; tone = "sky" }
                else if (host.includes("buymeacoffee")) { label = "Buy Me a Coffee"; icon = "\ueb51"; tone = "yellow" }
                else if (host.includes("saweria")) { label = "Saweria"; icon = "\ueb51"; tone = "orange" }
                else if (host.includes("trakteer")) { label = "Trakteer"; icon = "\ueb51"; tone = "coral" }
                else if (host.includes("ko-fi")) { label = "Ko-fi"; icon = "\ueb51"; tone = "coral" }
                links.push({
                    platform: "custom",
                    label: label,
                    handle: rawVal.replace(/^https?:\/\//i, ""),
                    url: url,
                    icon: icon,
                    tone: tone
                })
            } else if (platformMeta[key]) {
                const meta = platformMeta[key]
                const clean = rawVal.replace(/^@/, "")
                const url = /^https?:\/\//i.test(clean) ? clean : meta.build(clean)
                links.push({
                    platform: key,
                    label: meta.label,
                    handle: clean,
                    url: url,
                    icon: meta.icon,
                    tone: meta.tone
                })
            }
        }
    }
    return links
}
