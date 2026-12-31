pragma ComponentBehavior: Bound

import QtQuick
import "../BrutKit"
import "../BrutSkin"
import "Model.js" as Model

// Live neo-brutalist widget chip preview driven by each widget's real bar.settings & bar.paint options.
// Used both inside the Widget Catalogue cards and the Widget Inspector stage so changes reflect live.
Item {
    id: root

    required property string widgetName
    required property Look kit
    required property var bar
    required property var draft
    property bool vertical: false
    property bool compact: false
    property string meterObjectName: ""

    readonly property var opts: bar?.settings?.[widgetName] ?? ({})
    readonly property var defaults: Model.options[widgetName] ?? ({})
    readonly property var meta: Model.meta(widgetName)

    function opt(key, fallback) {
        if (opts && opts[key] !== undefined) return opts[key]
        if (defaults && defaults[key] !== undefined && defaults[key].length) return defaults[key][0]
        return fallback
    }

    readonly property color chipBg: {
        const key = (bar?.style !== "frame") ? (Model.groupOf(bar, widgetName)?.[0] ?? widgetName) : widgetName
        const custom = bar?.paint?.[key]?.background
        if (custom) return Model.resolvedColor(Skin.current, custom, "face")
        const vivid = draft?.colorfulWidgets && Model.colorfulTone(key)
        if (vivid && Skin.current[vivid]) return Skin.current[vivid]
        if (key === "Divider") return Skin.current.inset
        if (key === "ControlCenter" || key === "Performance") return Skin.current.face
        const darkNeutral = ["Clipboard", "ClipboardPlus", "Notes", "Tasks", "Weather",
            "WallpaperChooser", "NetworkTraffic", "PowerPlan", "RecycleBin", "VolumeBrightness",
            "KomorebiControl", "GlazeWmControl"]
        if (Skin.isDark && darkNeutral.includes(key)) return Skin.current.face
        return Skin.current[Model.meta(key).tone] ?? kit.face
    }
    readonly property color chipFg: {
        const custom = bar?.paint?.[widgetName]?.foreground
        if (custom) return Model.resolvedColor(Skin.current, custom, "text")
        return Skin.chipText(chipBg)
    }
    readonly property int iconPx: Math.max(12, Math.min(compact ? 18 : 24, Number(opt("iconSize", 15)) || 15))
    readonly property bool isMeter: ["Cpu", "Memory", "Gpu", "Disk"].includes(widgetName)
    readonly property bool isDivider: widgetName === "Divider"
    readonly property string meterMode: String(opt("display", "icon + text"))
    readonly property string meterGlyph: widgetName === "Cpu" ? "\ueea1"
        : widgetName === "Memory" ? "\ueea0"
        : widgetName === "Gpu" ? "\uf211" : "\ueda2"
    readonly property string meterName: widgetName === "Cpu" ? "CPU"
        : widgetName === "Memory" ? "RAM"
        : widgetName === "Gpu" ? ("GPU" + (Number(opt("gpuIndex", 0)) > 0 ? (" " + opt("gpuIndex", 0)) : ""))
        : (String(opt("drive", "C") || "C") + ":")
    readonly property real meterPercent: widgetName === "Cpu" ? 34
        : widgetName === "Memory" ? 58
        : widgetName === "Gpu" ? 46 : 71
    readonly property var meterSamples: widgetName === "Cpu"
        ? [22, 28, 25, 31, 39, 36, 30, 34, 42, 37, 32, 34, 38, 34]
        : widgetName === "Memory"
        ? [52, 54, 55, 56, 57, 56, 58, 59, 57, 58, 60, 59, 58, 58]
        : widgetName === "Gpu"
        ? [30, 38, 44, 52, 48, 41, 45, 50, 47, 42, 44, 49, 45, 46]
        : [70, 70, 71, 71, 71, 71, 71, 71, 71, 71, 71, 71, 71, 71]

    readonly property var perfMetrics: {
        if (widgetName !== "Performance") return []
        const o = opts ?? {}
        const baseMode = String(o.display ?? "icon + text")
        const out = []
        if (o.cpu !== false) out.push({ name: "CPU", glyph: o.cpuIcon || "\ueea1", pct: 34, mode: (o.cpuMode && o.cpuMode !== "inherit") ? o.cpuMode : baseMode, color: o.cpuColor || "" })
        if (o.memory !== false) out.push({ name: "RAM", glyph: o.memoryIcon || "\ueea0", pct: 58, mode: (o.memoryMode && o.memoryMode !== "inherit") ? o.memoryMode : baseMode, color: o.memoryColor || "" })
        if (o.gpu) out.push({ name: "GPU", glyph: o.gpuIcon || "\uf211", pct: 46, mode: (o.gpuMode && o.gpuMode !== "inherit") ? o.gpuMode : baseMode, color: o.gpuColor || "" })
        if (o.vram) out.push({ name: "VRAM", glyph: o.vramIcon || "\ue7f4", pct: 52, mode: (o.vramMode && o.vramMode !== "inherit") ? o.vramMode : baseMode, color: o.vramColor || "" })
        if (o.disk) out.push({ name: (o.drive || "C") + ":", glyph: o.diskIcon || "\ueda2", pct: 71, mode: (o.diskMode && o.diskMode !== "inherit") ? o.diskMode : baseMode, color: o.diskColor || "" })
        if (!out.length) out.push({ name: "CPU", glyph: "\ueea1", pct: 34, mode: baseMode, color: "" })
        return out
    }

    readonly property string liveClockText: {
        if (widgetName !== "BrutClock") return ""
        try { return Qt.formatDateTime(new Date(), String(opt("format", "HH:mm")) || "HH:mm") }
        catch (_) { return "12:34" }
    }

    readonly property real contentW: isMeter ? meterItem.implicitWidth
        : isDivider ? Math.max(24, Math.min(48, Number(opt("length", 16)) + 16))
        : bodyLoader.item ? bodyLoader.item.implicitWidth : 40
    readonly property real contentH: isMeter ? meterItem.implicitHeight
        : isDivider ? 26
        : bodyLoader.item ? bodyLoader.item.implicitHeight : 22

    readonly property int shadowOff: compact ? 2 : 3
    implicitWidth: Math.min(compact ? 256 : 360, Math.max(isMeter && vertical ? 44 : 46, contentW + (compact ? 18 : 24))) + shadowOff
    implicitHeight: Math.max(compact ? 32 : 38, contentH + (compact ? 10 : 14)) + shadowOff
    width: implicitWidth
    height: implicitHeight

    // Hard offset neo-brutalist shadow (skipped for spacer Divider)
    Rectangle {
        visible: !(root.isDivider && root.opt("dividerStyle", "line") === "spacer")
        x: root.shadowOff; y: root.shadowOff
        width: parent.width - root.shadowOff
        height: parent.height - root.shadowOff
        radius: root.compact ? 7 : 8
        color: root.kit.ink
    }

    // Main chip face
    Rectangle {
        id: face
        width: parent.width - root.shadowOff
        height: parent.height - root.shadowOff
        radius: root.compact ? 7 : 8
        color: root.isDivider ? root.kit.inset : root.chipBg
        border.width: root.isDivider && root.opt("dividerStyle", "line") === "spacer" ? 1 : 2
        border.color: root.kit.ink
        clip: true

        // 1. Real Meter preview for Cpu / Memory / Gpu / Disk
        Meter {
            id: meterItem
            objectName: root.meterObjectName
            visible: root.isMeter
            anchors.centerIn: parent
            vertical: root.vertical
            mode: root.meterMode
            glyph: root.meterGlyph
            name: root.meterName
            percent: root.meterPercent
            samples: root.meterSamples
            ink: root.chipFg
            iconFont: root.kit.iconFont
            labelFont: root.kit.strongFont
        }

        // 2. Real Divider preview
        Item {
            visible: root.isDivider
            anchors.centerIn: parent
            width: Math.max(12, Math.min(36, Number(root.opt("length", 16)) || 16))
            height: 22
            readonly property string divStyle: String(root.opt("dividerStyle", "line"))
            readonly property int divThick: Math.max(1, Math.min(5, Number(root.opt("thickness", 2)) || 2))
            readonly property real divAlpha: Math.max(0.2, Math.min(1, (Number(root.opt("opacity", 65)) || 65) / 100))

            Rectangle {
                visible: parent.divStyle === "line" || parent.divStyle === "pill"
                anchors.centerIn: parent
                width: parent.divThick
                height: Math.min(20, parent.width)
                radius: parent.divStyle === "pill" ? width / 2 : 0
                color: root.kit.text
                opacity: parent.divAlpha
            }
            Column {
                visible: parent.divStyle === "dots"
                anchors.centerIn: parent
                spacing: 3
                Repeater {
                    model: 3
                    delegate: Rectangle {
                        width: Math.max(2, parent.parent.divThick)
                        height: width; radius: width / 2
                        color: root.kit.text; opacity: parent.parent.divAlpha
                    }
                }
            }
            Column {
                visible: parent.divStyle === "dash"
                anchors.centerIn: parent
                spacing: 3
                Repeater {
                    model: 2
                    delegate: Rectangle {
                        width: parent.parent.divThick; height: 6; radius: 1
                        color: root.kit.text; opacity: parent.parent.divAlpha
                    }
                }
            }
            Text {
                visible: parent.divStyle === "spacer"
                anchors.centerIn: parent
                text: "···"
                font: root.kit.smallFont; color: root.kit.secondary; opacity: 0.7
            }
        }

        // 3. Dedicated live preview loader for every other widget
        Loader {
            id: bodyLoader
            active: !root.isMeter && !root.isDivider
            visible: active
            anchors.centerIn: parent
            sourceComponent: {
                switch (root.widgetName) {
                case "BrutClock": return clockComp
                case "Weather": return weatherComp
                case "Performance": return perfComp
                case "Visualizer": return vizComp
                case "Media": return mediaComp
                case "Lyrics": return lyricsComp
                case "Volume": return volumeComp
                case "VolumeBrightness": return volBrightComp
                case "Battery": return batteryComp
                case "KeyboardInput": return kbComp
                case "ActiveKeys": return lockKeysComp
                case "WindowsDesktops":
                case "KomorebiWorkspaces":
                case "GlazewmWorkspaces": return workspacesComp
                case "KomorebiControl":
                case "GlazeWmControl": return wmControlComp
                case "ActiveWindow": return activeWinComp
                case "Network": return networkComp
                case "NetworkTraffic": return netTrafficComp
                case "Pomodoro": return pomoComp
                case "Recording": return recComp
                case "Privacy": return privacyComp
                case "Systray": return trayComp
                case "ControlCenter": return ccComp
                case "Clipboard":
                case "ClipboardPlus":
                case "Notes":
                case "Tasks":
                case "FileShelf":
                case "RecycleBin":
                case "Notifications": return badgeWidgetComp
                default: return labelWidgetComp
                }
            }
        }
    }

    // ---- Specialized live preview components ----

    Component {
        id: clockComp
        Row {
            spacing: 6
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\ue823"
                font.family: root.kit.iconFont.family; font.pixelSize: 14
                color: root.chipFg
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.liveClockText
                font.family: "Segoe UI"; font.pixelSize: 13; font.weight: Font.Black
                color: root.chipFg
            }
        }
    }

    Component {
        id: weatherComp
        Row {
            spacing: 5
            Text {
                visible: root.opt("showIcon", true)
                anchors.verticalCenter: parent.verticalCenter
                text: "\ue753"
                font.family: root.kit.iconFont.family; font.pixelSize: 14
                color: root.chipFg
            }
            Text {
                visible: root.opt("showTemp", true)
                anchors.verticalCenter: parent.verticalCenter
                text: root.opt("units", "metric") === "imperial" ? "72°F" : "22°C"
                font: root.kit.strongFont; color: root.chipFg
            }
            Text {
                visible: root.opt("showCondition", false)
                anchors.verticalCenter: parent.verticalCenter
                text: "Sunny"
                font: root.kit.smallFont; color: root.chipFg; opacity: 0.85
            }
        }
    }

    Component {
        id: perfComp
        Row {
            spacing: 6
            Repeater {
                model: root.perfMetrics.slice(0, root.compact ? 2 : 4)
                delegate: Row {
                    required property var modelData
                    spacing: 3
                    readonly property color tone: modelData.color
                        ? Model.resolvedColor(Skin.current, modelData.color, "text")
                        : root.chipFg
                    Meter {
                        anchors.verticalCenter: parent.verticalCenter
                        vertical: false
                        mode: modelData.mode
                        glyph: modelData.glyph
                        name: modelData.name
                        percent: modelData.pct
                        samples: [24, 30, 35, 32, 41, 38, 34, 44, 39, 36]
                        ink: tone
                        iconFont: root.kit.iconFont
                        labelFont: root.kit.smallFont
                    }
                }
            }
        }
    }

    Component {
        id: vizComp
        Item {
            readonly property string style: String(root.opt("style", "wave"))
            readonly property int count: Math.max(5, Math.min(13, Math.round((Number(root.opt("barCount", 21)) || 21) / 2)))
            readonly property var heights: [0.32, 0.65, 0.92, 0.54, 0.78, 1.0, 0.68, 0.45, 0.84, 0.60, 0.36, 0.72, 0.42]
            implicitWidth: count * 6 + 4
            implicitHeight: 20

            Row {
                anchors.centerIn: parent
                spacing: 2
                Repeater {
                    model: parent.parent.count
                    delegate: Item {
                        required property int index
                        readonly property real hRatio: parent.parent.heights[index % parent.parent.heights.length]
                        readonly property string st: parent.parent.style
                        width: 4; height: 18
                        Rectangle {
                            width: 4
                            height: st === "dots" ? 4 : Math.max(4, Math.round(18 * hRatio))
                            radius: st === "dots" || st === "orbit" || st === "wave" ? 2 : 1
                            y: st === "mirror" || st === "wave" || st === "ribbon" || st === "orbit"
                                ? Math.round((parent.height - height) / 2)
                                : st === "dots"
                                ? Math.round((parent.height - height) * (1 - hRatio))
                                : (parent.height - height)
                            color: root.chipFg
                        }
                    }
                }
            }
        }
    }

    Component {
        id: mediaComp
        Item {
            implicitWidth: mRow.implicitWidth
            implicitHeight: 22
            Row {
                id: mRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Rectangle {
                    visible: root.opt("showThumbnail", true)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18; height: 18; radius: 4
                    color: root.kit.yellow; border.width: 1; border.color: root.kit.ink
                    Text {
                        anchors.centerIn: parent; text: "\ue8d6"
                        font.family: root.kit.iconFont.family; font.pixelSize: 10
                        color: Skin.readable(parent.color, root.kit.onFill)
                    }
                }
                Text {
                    visible: root.opt("showTitle", true) || root.opt("showArtist", true)
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        const t = root.opt("showTitle", true)
                        const a = root.opt("showArtist", true)
                        if (t && a) return root.compact ? "Midnight City" : "Midnight City · M83"
                        return t ? "Midnight City" : "M83"
                    }
                    font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
                    color: root.chipFg
                }
                Row {
                    visible: root.opt("controls", "play") !== "none"
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Text { visible: root.opt("controls", "play") === "all"; text: "\ue892"; font.family: root.kit.iconFont.family; font.pixelSize: 10; color: root.chipFg }
                    Text { text: "\ue769"; font.family: root.kit.iconFont.family; font.pixelSize: 11; color: root.chipFg }
                    Text { visible: root.opt("controls", "play") === "all"; text: "\ue893"; font.family: root.kit.iconFont.family; font.pixelSize: 10; color: root.chipFg }
                }
            }
            Rectangle {
                visible: root.opt("showProgress", false)
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 2; radius: 1; color: Qt.alpha(root.chipFg, 0.25)
                Rectangle { width: parent.width * 0.62; height: parent.height; radius: 1; color: root.chipFg }
            }
        }
    }

    Component {
        id: lyricsComp
        Item {
            implicitWidth: lyrRow.implicitWidth
            implicitHeight: 22
            Row {
                id: lyrRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5
                Text {
                    visible: root.opt("showIcon", true)
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\ue8d6"
                    font.family: root.kit.iconFont.family; font.pixelSize: 13
                    color: root.chipFg
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.compact ? "Waiting in a car…" : "♪ Waiting in a car…"
                    font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
                    color: root.chipFg
                }
            }
            Rectangle {
                visible: root.opt("showProgress", true)
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 2; radius: 1; color: Qt.alpha(root.chipFg, 0.25)
                Rectangle { width: parent.width * 0.55; height: parent.height; radius: 1; color: root.chipFg }
            }
        }
    }

    Component {
        id: volumeComp
        Row {
            spacing: 5
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\ue767"
                font.family: root.kit.iconFont.family; font.pixelSize: 15
                color: root.chipFg
            }
            Text {
                visible: root.opt("showValue", false)
                anchors.verticalCenter: parent.verticalCenter
                text: "68%"
                font: root.kit.strongFont; color: root.chipFg
            }
        }
    }

    Component {
        id: volBrightComp
        Row {
            spacing: 5
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\ue767"
                font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx
                color: root.chipFg
            }
            Text {
                visible: root.opt("showValues", false)
                anchors.verticalCenter: parent.verticalCenter
                text: "68%"
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: root.chipFg
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1.5; height: 12; color: root.chipFg; opacity: 0.45
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\ue706"
                font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx
                color: root.chipFg
            }
            Text {
                visible: root.opt("showValues", false)
                anchors.verticalCenter: parent.verticalCenter
                text: "75%"
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: root.chipFg
            }
        }
    }

    Component {
        id: batteryComp
        Row {
            spacing: 5
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\ue83f"
                font.family: root.kit.iconFont.family; font.pixelSize: 15
                color: root.chipFg
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.opt("showEstimate", false) ? "84% · 3h 20m" : "84%"
                font: root.kit.strongFont; color: root.chipFg
            }
        }
    }

    Component {
        id: kbComp
        Row {
            spacing: 5
            Text {
                visible: root.opt("showIcon", true)
                anchors.verticalCenter: parent.verticalCenter
                text: "\ue765"
                font.family: root.kit.iconFont.family; font.pixelSize: 14
                color: root.chipFg
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.opt("showCountry", false) ? "JA-JP" : "JA"
                font: root.kit.strongFont; color: root.chipFg
            }
            Rectangle {
                visible: root.opt("showInputMethod", true)
                anchors.verticalCenter: parent.verticalCenter
                width: 20; height: 18; radius: 4
                color: root.kit.yellow; border.width: 1; border.color: root.kit.ink
                Text {
                    anchors.centerIn: parent; text: "あ"
                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                    color: Skin.readable(parent.color, root.kit.onFill)
                }
            }
        }
    }

    Component {
        id: lockKeysComp
        Row {
            spacing: 4
            readonly property var keys: {
                const out = []
                if (root.opt("showCaps", true)) out.push({ label: "CAPS", on: true })
                if (root.opt("showNum", true)) out.push({ label: "NUM", on: true })
                if (root.opt("showScroll", true)) out.push({ label: "SCRL", on: false })
                if (root.opt("showInsert", false)) out.push({ label: "INS", on: false })
                return out.length ? out : [{ label: "CAPS", on: false }]
            }
            Repeater {
                model: parent.keys
                delegate: Rectangle {
                    required property var modelData
                    height: 19; width: lkTxt.implicitWidth + 10; radius: 4
                    color: modelData.on ? root.kit.yellow : Qt.alpha(root.chipFg, 0.14)
                    border.width: 1; border.color: root.kit.ink
                    Text {
                        id: lkTxt
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                        color: modelData.on ? Skin.readable(parent.color, root.kit.onFill) : root.chipFg
                    }
                }
            }
        }
    }

    Component {
        id: workspacesComp
        Row {
            spacing: 4
            readonly property int sq: Math.max(16, Math.min(24, Number(root.opt("squareSize", 20)) || 20))
            readonly property bool labels: root.widgetName === "WindowsDesktops" ? true : !!root.opt("showLabels", true)
            readonly property bool appIcons: root.widgetName !== "WindowsDesktops" && !!root.opt("showAppIcons", false)
            Repeater {
                model: [
                    { n: "1", active: true, dot: true },
                    { n: "2", active: false, dot: true },
                    { n: "3", active: false, dot: false }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: (parent.appIcons && modelData.dot) ? parent.sq + 14 : parent.sq
                    height: parent.sq; radius: 5
                    color: modelData.active ? root.kit.yellow : root.kit.inset
                    border.width: 1.5; border.color: root.kit.ink
                    Row {
                        anchors.centerIn: parent; spacing: 3
                        Text {
                            visible: parent.parent.parent.labels
                            text: modelData.n
                            font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                            color: modelData.active ? Skin.readable(root.kit.yellow, root.kit.onFill) : root.kit.text
                        }
                        Rectangle {
                            visible: parent.parent.parent.appIcons && modelData.dot
                            anchors.verticalCenter: parent.verticalCenter
                            width: 7; height: 7; radius: 2
                            color: modelData.active ? root.kit.ink : root.kit.accent
                        }
                    }
                }
            }
            Rectangle {
                visible: root.widgetName === "KomorebiWorkspaces" && !!root.opt("showWorkspaceLayer", false)
                anchors.verticalCenter: parent.verticalCenter
                width: 16; height: 16; radius: 4
                color: root.kit.accent; border.width: 1; border.color: root.kit.ink
                Text { anchors.centerIn: parent; text: "T"; font.pixelSize: 9; font.weight: Font.Black; color: Skin.readable(parent.color, root.kit.onFill) }
            }
        }
    }

    Component {
        id: wmControlComp
        Row {
            spacing: 5
            // Mini tiling split glyph
            Item {
                anchors.verticalCenter: parent.verticalCenter
                readonly property int sz: Math.max(14, Math.min(20, Number(root.opt("iconSize", 18)) || 18))
                width: sz; height: sz
                Rectangle { x: 0; y: 0; width: Math.floor(parent.width * 0.48); height: parent.height; radius: 2; color: root.chipFg }
                Rectangle { x: Math.ceil(parent.width * 0.56); y: 0; width: Math.floor(parent.width * 0.44); height: Math.floor(parent.height * 0.46); radius: 2; color: root.chipFg; opacity: 0.7 }
                Rectangle { x: Math.ceil(parent.width * 0.56); y: Math.ceil(parent.height * 0.54); width: Math.floor(parent.width * 0.44); height: Math.floor(parent.height * 0.46); radius: 2; color: root.chipFg; opacity: 0.45 }
            }
            Text {
                visible: !!root.opt("showLabel", false)
                anchors.verticalCenter: parent.verticalCenter
                text: root.widgetName === "KomorebiControl" ? "BSP" : "H-Split"
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: root.chipFg
            }
            Rectangle {
                visible: root.widgetName === "GlazeWmControl" && !!root.opt("showBindingMode", true)
                anchors.verticalCenter: parent.verticalCenter
                height: 16; width: 34; radius: 4
                color: root.kit.yellow; border.width: 1; border.color: root.kit.ink
                Text { anchors.centerIn: parent; text: "TILE"; font.pixelSize: 8; font.weight: Font.Black; color: Skin.readable(parent.color, root.kit.onFill) }
            }
        }
    }

    Component {
        id: activeWinComp
        Row {
            spacing: 6
            readonly property string fullTitle: "VS Code — neobrutal.qml"
            readonly property int limit: Math.max(8, Number(root.opt("maxLength", 32)) || 32)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.opt("emptyIcon", "\ue737") || "\ue737"
                font.family: root.kit.iconFont.family; font.pixelSize: 13
                color: root.chipFg
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                readonly property string sample: root.compact ? "VS Code" : (parent.fullTitle.length > parent.limit ? (parent.fullTitle.slice(0, parent.limit - 1) + "…") : parent.fullTitle)
                text: sample
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: root.chipFg
            }
        }
    }

    Component {
        id: networkComp
        Row {
            spacing: 5
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\ue701"
                font.family: root.kit.iconFont.family; font.pixelSize: 14
                color: root.chipFg
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Wi-Fi"
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: root.chipFg
            }
        }
    }

    Component {
        id: netTrafficComp
        Row {
            spacing: 6
            readonly property bool bits: !!root.opt("unitBits", false)
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: bits ? "↓ 12.4 Mbps" : "↓ 1.6 MB/s"
                font.family: "Cascadia Mono"; font.pixelSize: 11; font.weight: Font.Bold
                color: root.chipFg
            }
            Text {
                visible: !!root.opt("showUpload", true)
                anchors.verticalCenter: parent.verticalCenter
                text: bits ? "↑ 3.4 Mbps" : "↑ 420 KB/s"
                font.family: "Cascadia Mono"; font.pixelSize: 11; font.weight: Font.Bold
                color: root.chipFg; opacity: 0.78
            }
        }
    }

    Component {
        id: pomoComp
        Row {
            spacing: 5
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\ue916"
                font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx
                color: root.chipFg
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: String(Number(root.opt("focusMinutes", 25)) || 25) + ":00"
                font.family: "Segoe UI"; font.pixelSize: 12; font.weight: Font.Black
                color: root.chipFg
            }
            Rectangle {
                visible: !!root.opt("showMode", false)
                anchors.verticalCenter: parent.verticalCenter
                height: 16; width: 38; radius: 4
                color: root.kit.ink
                Text { anchors.centerIn: parent; text: "FOCUS"; font.pixelSize: 8; font.weight: Font.Black; color: root.kit.yellow }
            }
        }
    }

    Component {
        id: recComp
        Row {
            spacing: 5
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 8; height: 8; radius: 4
                color: "#e63946"; border.width: 1; border.color: root.kit.ink
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.opt("showDuration", true) ? "REC 04:12" : "REC"
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Black
                color: root.chipFg
            }
            Rectangle {
                visible: !!root.opt("showStreaming", true)
                anchors.verticalCenter: parent.verticalCenter
                height: 15; width: 28; radius: 4
                color: root.kit.yellow; border.width: 1; border.color: root.kit.ink
                Text { anchors.centerIn: parent; text: "LIVE"; font.pixelSize: 8; font.weight: Font.Black; color: Skin.readable(parent.color, root.kit.onFill) }
            }
        }
    }

    Component {
        id: privacyComp
        Row {
            spacing: 5
            Text { visible: !!root.opt("showMic", true); text: "\ue720"; font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx - 1; color: root.chipFg }
            Text { visible: !!root.opt("showCamera", true); text: "\ue714"; font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx - 1; color: root.chipFg }
            Text { visible: !!root.opt("showLocation", true); text: "\ue707"; font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx - 1; color: root.chipFg }
            Text { visible: !!root.opt("showCapture", true); text: "\ue7f4"; font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx - 1; color: root.chipFg }
        }
    }

    Component {
        id: trayComp
        Row {
            spacing: 5
            Repeater {
                model: ["\ue701", "\ue767", "\ue702"]
                delegate: Text {
                    required property string modelData
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData
                    font.family: root.kit.iconFont.family; font.pixelSize: 13
                    color: root.chipFg
                }
            }
            Text {
                visible: !!root.opt("showBattery", false)
                anchors.verticalCenter: parent.verticalCenter
                text: "\ue83f"
                font.family: root.kit.iconFont.family; font.pixelSize: 13
                color: root.chipFg
            }
        }
    }

    Component {
        id: ccComp
        Row {
            spacing: 5
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "\ue9e9"
                font.family: root.kit.iconFont.family; font.pixelSize: 15
                color: root.chipFg
            }
            Text {
                visible: !!root.opt("showVolume", false)
                anchors.verticalCenter: parent.verticalCenter
                text: "68%"
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: root.chipFg
            }
        }
    }

    Component {
        id: badgeWidgetComp
        Row {
            spacing: 5
            readonly property string sampleLabel: root.widgetName === "FileShelf" ? "Files"
                : root.widgetName === "ClipboardPlus" ? "Clip+" : ""
            readonly property string sampleCount: root.widgetName === "Clipboard" || root.widgetName === "ClipboardPlus" ? "12"
                : root.widgetName === "Notes" ? "4"
                : root.widgetName === "Tasks" ? "5"
                : root.widgetName === "FileShelf" ? "18"
                : root.widgetName === "RecycleBin" ? "7"
                : "3"
            readonly property bool showLbl: (root.widgetName === "FileShelf" && !!root.opt("showLabel", true))
                || (root.widgetName === "ClipboardPlus" && !!root.opt("showLabel", false))
            readonly property bool showBadge: root.widgetName === "Notifications" ? true : !!root.opt("showCount", true)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.meta.icon
                font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx
                color: root.chipFg
            }
            Text {
                visible: parent.showLbl
                anchors.verticalCenter: parent.verticalCenter
                text: parent.sampleLabel
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: root.chipFg
            }
            Rectangle {
                visible: parent.showBadge
                anchors.verticalCenter: parent.verticalCenter
                height: 17; width: Math.max(17, bdgTxt.implicitWidth + 8); radius: 5
                color: root.kit.yellow; border.width: 1; border.color: root.kit.ink
                Text {
                    id: bdgTxt
                    anchors.centerIn: parent
                    text: parent.parent.sampleCount
                    font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                    color: Skin.readable(parent.color, root.kit.onFill)
                }
            }
            Text {
                visible: root.widgetName === "RecycleBin" && !!root.opt("showSize", false)
                anchors.verticalCenter: parent.verticalCenter
                text: "48 MB"
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: root.chipFg
            }
            Text {
                visible: root.widgetName === "Tasks" && !!root.opt("showPomodoro", false)
                anchors.verticalCenter: parent.verticalCenter
                text: "25:00"
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: root.chipFg
            }
        }
    }

    Component {
        id: labelWidgetComp
        Row {
            spacing: 6
            readonly property bool hasShowLabel: root.defaults && root.defaults.showLabel !== undefined
            readonly property bool showLbl: hasShowLabel ? !!root.opt("showLabel", true) : false
            readonly property string sampleText: root.widgetName === "PowerPlan" ? "Balanced"
                : root.widgetName === "Agenda" ? "14:00 Standup"
                : root.widgetName === "Reminder" ? "2 due"
                : root.widgetName === "ScreenTime" ? "3h 42m"
                : root.widgetName === "Dashboard" ? "Dashboard"
                : root.widgetName === "Launcher" ? "Search"
                : root.widgetName === "WallpaperChooser" ? "Walls"
                : Model.label(root.widgetName)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.meta.icon
                font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx
                color: root.chipFg
            }
            Text {
                visible: parent.showLbl
                anchors.verticalCenter: parent.verticalCenter
                text: parent.sampleText
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: root.chipFg
            }
        }
    }
}
