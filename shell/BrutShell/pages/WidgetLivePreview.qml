pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../BrutKit"
import "../../../widgets/GitHub"
import "../../../widgets/GitHub/Heatmap.js" as Heatmap
import "../../BrutSkin"
import "../Model.js" as Model

// Faithful live neo-brutalist widget preview mirroring each real widget's horizontal & vertical
// bar layout, driven dynamically by bar.settings and bar.paint options.
Item {
    id: root

    required property string widgetName
    required property Look kit
    required property var bar
    required property var draft
    property bool vertical: false
    property bool compact: false
    property string meterObjectName: ""

    readonly property string baseName: Model.widgetType(widgetName)
    readonly property var opts: bar?.settings?.[widgetName] ?? ({})
    readonly property var defaults: Model.options[baseName] ?? ({})
    readonly property var meta: Model.meta(baseName)

    function opt(key, fallback) {
        if (opts && opts[key] !== undefined) return opts[key]
        if (defaults && defaults[key] !== undefined && defaults[key].length) return defaults[key][0]
        return fallback
    }

    readonly property color chipBg: {
        const key = (bar?.style !== "frame") ? (Model.groupOf(bar, widgetName)?.[0] ?? widgetName) : widgetName
        const keyType = Model.widgetType(key)
        const custom = bar?.paint?.[key]?.background
        if (custom) return Model.resolvedColor(Skin.current, custom, "face")
        const vivid = draft?.colorfulWidgets && Model.colorfulTone(keyType)
        if (vivid && Skin.current[vivid]) return Skin.current[vivid]
        if (keyType === "Divider") return Skin.current.inset
        if (keyType === "ControlCenter" || keyType === "Performance") return Skin.current.face
        const darkNeutral = ["Clipboard", "ClipboardPlus", "Notes", "Tasks", "Weather",
            "WallpaperChooser", "NetworkTraffic", "PowerPlan", "RecycleBin", "VolumeBrightness",
            "KomorebiControl", "GlazeWmControl", "MotionWmControl", "MotionWmKeybinds"]
        if (Skin.isDark && darkNeutral.includes(keyType)) return Skin.current.face
        return Skin.current[Model.meta(keyType).tone] ?? kit.face
    }
    readonly property color chipFg: {
        const custom = bar?.paint?.[widgetName]?.foreground
        if (custom) return Model.resolvedColor(Skin.current, custom, "text")
        return Skin.chipText(chipBg)
    }
    readonly property int iconPx: Math.max(12, Math.min(compact ? 18 : 24, Number(opt("iconSize", 15)) || 15))
    readonly property bool isMeter: ["Cpu", "Memory", "Gpu", "Disk"].includes(baseName)
    readonly property bool isDivider: baseName === "Divider"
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
        const pickMode = m => (m && m !== "inherit") ? String(m) : baseMode
        const out = []
        if (o.cpu !== false) out.push({ name: "CPU", glyph: o.cpuIcon || "\ueea1", pct: 34, mode: pickMode(o.cpuMode), color: o.cpuColor || "" })
        if (o.memory !== false) out.push({ name: "RAM", glyph: o.memoryIcon || "\ueea0", pct: 58, mode: pickMode(o.memoryMode), color: o.memoryColor || "" })
        if (o.gpu) {
            const gpus = Model.selectedGpus(o)
            for (const g of gpus) {
                const gs = Model.gpuStyle(o, g)
                const lbl = gs.label || (gpus.length > 1 ? ("G" + g) : "GPU")
                const gm = (gs.mode && gs.mode !== "inherit") ? gs.mode : pickMode(o.gpuMode)
                const gc = gs.color || (g === 0 ? o.gpuColor : (g === 1 ? o.gpu1Color : "")) || ""
                out.push({ name: lbl, glyph: gs.icon || o.gpuIcon || "\uf211", pct: g === 0 ? 46 : 18, mode: gm, color: gc })
            }
        }
        if (o.vram) {
            const gpus = Model.selectedGpus(o)
            for (const g of gpus) {
                const gs = Model.gpuStyle(o, g)
                const lbl = gs.label ? ("V·" + gs.label) : (gpus.length > 1 ? ("V" + g) : "VRAM")
                out.push({ name: lbl, glyph: o.vramIcon || "\ue7f4", pct: 41, mode: pickMode(o.vramMode), color: gs.vramColor || o.vramColor || "" })
            }
        }
        if (o.disk) {
            for (const d of Model.selectedDrives(o)) {
                out.push({ name: d + ":", glyph: o.diskIcon || "\ueda2", pct: 71, mode: pickMode(o.diskMode), color: o.diskColor || "" })
            }
        }
        if (!out.length) out.push({ name: "CPU", glyph: "\ueea1", pct: 34, mode: baseMode, color: "" })
        return out
    }

    readonly property string liveClockText: {
        if (widgetName !== "BrutClock") return ""
        const fmt = String(opt("format", "HH:mm")) || "HH:mm"
        try {
            const raw = Qt.formatDateTime(new Date(), fmt)
            if (root.vertical) return raw.replace(/[:\s]+/g, "\n")
            return raw
        } catch (_) {
            return root.vertical ? "12\n34" : "12:34"
        }
    }

    readonly property real contentW: isMeter ? meterItem.implicitWidth
        : isDivider ? (root.vertical ? Math.max(22, Math.min(44, Number(opt("length", 16)) + 12)) : 20)
        : bodyLoader.item ? bodyLoader.item.implicitWidth : 32
    readonly property real contentH: isMeter ? meterItem.implicitHeight
        : isDivider ? (root.vertical ? 20 : Math.max(22, Math.min(44, Number(opt("length", 16)) + 10)))
        : bodyLoader.item ? bodyLoader.item.implicitHeight : 22

    readonly property int shadowOff: compact ? 2 : 3
    readonly property int padX: root.vertical ? (compact ? 10 : 12) : (compact ? 16 : 22)
    readonly property int padY: root.vertical ? (compact ? 10 : 14) : (compact ? 10 : 14)
    implicitWidth: Math.min(compact ? 256 : 360, Math.max(root.vertical ? 36 : 42, contentW + padX)) + shadowOff
    implicitHeight: Math.min(compact && root.vertical ? 104 : 180, Math.max(compact ? 32 : 38, contentH + padY)) + shadowOff
    width: implicitWidth
    height: implicitHeight

    // Hard offset neo-brutalist shadow (skipped for Divider since Divider sits flush on the bar)
    Rectangle {
        visible: !root.isDivider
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
        border.width: root.isDivider ? 1 : 2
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

        // 2. Real Divider preview (rotates axis cleanly for horizontal vs vertical bars)
        Item {
            visible: root.isDivider
            anchors.centerIn: parent
            readonly property string divStyle: String(root.opt("dividerStyle", "line"))
            readonly property int divLen: Math.max(8, Math.min(30, Number(root.opt("length", 16)) || 16))
            readonly property int divThick: Math.max(1, Math.min(5, Number(root.opt("thickness", 2)) || 2))
            readonly property real divAlpha: Math.max(0.2, Math.min(1, (Number(root.opt("opacity", 65)) || 65) / 100))
            width: root.vertical ? divLen : Math.max(8, divThick + 4)
            height: root.vertical ? Math.max(8, divThick + 4) : divLen

            Rectangle {
                visible: parent.divStyle === "line" || parent.divStyle === "pill"
                anchors.centerIn: parent
                width: root.vertical ? parent.divLen : parent.divThick
                height: root.vertical ? parent.divThick : parent.divLen
                radius: parent.divStyle === "pill" ? Math.ceil(parent.divThick / 2) : 0
                color: root.kit.text
                opacity: parent.divAlpha
            }
            Grid {
                visible: parent.divStyle === "dots"
                anchors.centerIn: parent
                columns: root.vertical ? 3 : 1
                spacing: 3
                Repeater {
                    model: 3
                    delegate: Rectangle {
                        width: Math.max(3, parent.parent.divThick + 1)
                        height: width; radius: width / 2
                        color: root.kit.text; opacity: parent.parent.divAlpha
                    }
                }
            }
            Grid {
                visible: parent.divStyle === "dash"
                anchors.centerIn: parent
                columns: root.vertical ? 2 : 1
                spacing: 3
                Repeater {
                    model: 2
                    delegate: Rectangle {
                        width: root.vertical ? 6 : parent.parent.divThick
                        height: root.vertical ? parent.parent.divThick : 6
                        radius: 1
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

        // 3. Dedicated faithful live preview loader for every other widget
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
                case "GlazewmWorkspaces":
                case "MotionWmWorkspaces": return workspacesComp
                case "KomorebiControl":
                case "GlazeWmControl":
                case "MotionWmControl": return wmControlComp
                case "ActiveWindow": return activeWinComp
                case "Network": return networkComp
                case "NetworkTraffic": return netTrafficComp
                case "Pomodoro": return pomoComp
                case "Recording": return recComp
                case "Privacy": return privacyComp
                case "Systray": return trayComp
                case "ControlCenter": return ccComp
                case "Notifications": return notifComp
                case "AiUsage": return aiUsageComp
                case "GitHub": return githubComp
                case "Clipboard":
                case "ClipboardPlus":
                case "Notes":
                case "Tasks":
                case "FileShelf":
                case "RecycleBin": return countWidgetComp
                default: return labelWidgetComp
                }
            }
        }
    }

    // ---- Faithful live preview components (Horizontal + Vertical) ----

    // Real BrutClock is a clean label (stacked HH / mm on vertical bars)
    Component {
        id: clockComp
        Text {
            text: root.liveClockText
            horizontalAlignment: Text.AlignHCenter
            font.family: "Segoe UI"
            font.pixelSize: root.vertical ? 11 : 13
            font.weight: Font.Black
            lineHeight: 0.95
            color: root.chipFg
        }
    }

    // Real Weather uses the SVG icon + temp + optional horizontal condition
    Component {
        id: weatherComp
        GridLayout {
            columns: root.vertical ? 1 : 3
            rowSpacing: 2; columnSpacing: 5
            Image {
                visible: root.opt("showIcon", true)
                Layout.alignment: Qt.AlignCenter
                Layout.preferredWidth: root.vertical ? 16 : 18
                Layout.preferredHeight: root.vertical ? 16 : 18
                sourceSize: Qt.size(36, 36)
                source: Qt.resolvedUrl("../../../widgets/BrutClock/icons/sunny-day.svg")
            }
            Text {
                visible: root.opt("showTemp", true) || !root.opt("showIcon", true)
                Layout.alignment: Qt.AlignCenter
                text: root.opt("units", "metric") === "imperial" ? "72°" : "22°"
                font.family: "Segoe UI"; font.pixelSize: root.vertical ? 10 : 12; font.weight: Font.Bold
                color: root.chipFg
            }
            Text {
                visible: !root.vertical && root.opt("showCondition", false)
                Layout.alignment: Qt.AlignCenter
                text: "Sunny"
                font: root.kit.smallFont; color: root.chipFg; opacity: 0.85
            }
        }
    }

    Component {
        id: perfComp
        GridLayout {
            columns: root.vertical ? 1 : Math.min(root.compact ? 2 : 5, root.perfMetrics.length)
            rowSpacing: 3; columnSpacing: 6
            Repeater {
                model: root.perfMetrics.slice(0, root.vertical ? (root.compact ? 2 : 4) : (root.compact ? 2 : 5))
                delegate: Meter {
                    required property var modelData
                    required property int index
                    objectName: root.compact ? "" : ("perf-preview-meter-" + index)
                    Layout.alignment: Qt.AlignCenter
                    vertical: root.vertical
                    mode: modelData.mode
                    glyph: modelData.glyph
                    name: modelData.name
                    percent: modelData.pct
                    samples: [24, 30, 35, 32, 41, 38, 34, 44, 39, 36]
                    ink: modelData.color ? Model.resolvedColor(Skin.current, modelData.color, "text") : root.chipFg
                    iconFont: root.kit.iconFont
                    labelFont: root.kit.smallFont
                }
            }
        }
    }

    Component {
        id: vizComp
        Item {
            readonly property string style: String(root.opt("style", "wave"))
            readonly property int count: Math.max(5, Math.min(root.vertical ? 8 : 13, Math.round((Number(root.opt("barCount", 21)) || 21) / 2)))
            readonly property var heights: [0.32, 0.65, 0.92, 0.54, 0.78, 1.0, 0.68, 0.45, 0.84, 0.60, 0.36, 0.72, 0.42]
            implicitWidth: root.vertical ? 18 : (count * 6 + 4)
            implicitHeight: root.vertical ? (count * 6 + 4) : 20

            Grid {
                anchors.centerIn: parent
                columns: root.vertical ? 1 : parent.count
                spacing: 2
                Repeater {
                    model: parent.parent.count
                    delegate: Item {
                        required property int index
                        readonly property real hRatio: parent.parent.heights[index % parent.parent.heights.length]
                        readonly property string st: parent.parent.style
                        width: root.vertical ? 16 : 4
                        height: root.vertical ? 4 : 18
                        Rectangle {
                            readonly property int mag: st === "dots" ? 4 : Math.max(4, Math.round((root.vertical ? 16 : 18) * hRatio))
                            width: root.vertical ? mag : 4
                            height: root.vertical ? 4 : mag
                            radius: st === "dots" || st === "orbit" || st === "wave" ? 2 : 1
                            x: root.vertical
                                ? (st === "mirror" || st === "wave" || st === "ribbon" || st === "orbit"
                                    ? Math.round((parent.width - width) / 2)
                                    : st === "dots" ? Math.round((parent.width - width) * hRatio) : 0)
                                : 0
                            y: root.vertical ? 0
                                : (st === "mirror" || st === "wave" || st === "ribbon" || st === "orbit"
                                    ? Math.round((parent.height - height) / 2)
                                    : st === "dots" ? Math.round((parent.height - height) * (1 - hRatio)) : (parent.height - height))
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
            implicitWidth: mGrid.implicitWidth
            implicitHeight: mGrid.implicitHeight + (root.opt("showProgress", false) ? 4 : 0)
            GridLayout {
                id: mGrid
                anchors.horizontalCenter: parent.horizontalCenter
                columns: root.vertical ? 1 : 3
                rowSpacing: 3; columnSpacing: 6
                Rectangle {
                    visible: root.opt("showThumbnail", true)
                    Layout.alignment: Qt.AlignCenter
                    Layout.preferredWidth: 18; Layout.preferredHeight: 18; radius: 9
                    color: root.kit.yellow; border.width: 1; border.color: root.kit.ink
                    Text {
                        anchors.centerIn: parent; text: "\ue8d6"
                        font.family: root.kit.iconFont.family; font.pixelSize: 10
                        color: Skin.readable(parent.color, root.kit.onFill)
                    }
                }
                Text {
                    visible: (!root.vertical || root.opt("verticalTitle", false)) && (root.opt("showTitle", true) || root.opt("showArtist", true))
                    Layout.alignment: Qt.AlignCenter
                    text: {
                        if (root.vertical) return "M83"
                        const t = root.opt("showTitle", true)
                        const a = root.opt("showArtist", true)
                        if (t && a) return root.compact ? "Midnight City" : "Midnight City · M83"
                        return t ? "Midnight City" : "M83"
                    }
                    font.family: "Segoe UI"; font.pixelSize: root.vertical ? 9 : 11; font.weight: Font.Bold
                    color: root.chipFg
                }
                GridLayout {
                    visible: root.opt("controls", "play") !== "none"
                    Layout.alignment: Qt.AlignCenter
                    columns: root.vertical ? 1 : 3
                    rowSpacing: 2; columnSpacing: 4
                    Text { visible: root.opt("controls", "play") === "all"; Layout.alignment: Qt.AlignCenter; text: "\uf8ac"; font.family: root.kit.iconFont.family; font.pixelSize: 10; color: root.chipFg }
                    Text { Layout.alignment: Qt.AlignCenter; text: "\uf8ae"; font.family: root.kit.iconFont.family; font.pixelSize: 11; color: root.chipFg }
                    Text { visible: root.opt("controls", "play") === "all"; Layout.alignment: Qt.AlignCenter; text: "\uf8ad"; font.family: root.kit.iconFont.family; font.pixelSize: 10; color: root.chipFg }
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
            implicitHeight: root.vertical ? 18 : 22
            Row {
                id: lyrRow
                anchors.centerIn: parent
                spacing: 5
                Text {
                    visible: root.vertical || root.opt("showIcon", true)
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\ue8d6"
                    font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx
                    color: root.chipFg
                }
                Text {
                    visible: !root.vertical
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.compact ? "Waiting in a car…" : "♪ Waiting in a car…"
                    font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
                    color: root.chipFg
                }
            }
            Rectangle {
                visible: !root.vertical && root.opt("showProgress", true)
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 2; radius: 1; color: Qt.alpha(root.chipFg, 0.25)
                Rectangle { width: parent.width * 0.55; height: parent.height; radius: 1; color: root.chipFg }
            }
        }
    }

    Component {
        id: volumeComp
        GridLayout {
            columns: root.vertical ? 1 : 2
            rowSpacing: 2; columnSpacing: 5
            Text {
                Layout.alignment: Qt.AlignCenter
                text: "\ue994"
                font.family: root.kit.iconFont.family; font.pixelSize: 15
                color: root.chipFg
            }
            Text {
                visible: root.opt("showValue", false)
                Layout.alignment: Qt.AlignCenter
                text: "68%"
                font.family: "Segoe UI"; font.pixelSize: root.vertical ? 10 : 12; font.weight: Font.Bold
                color: root.chipFg
            }
        }
    }

    Component {
        id: volBrightComp
        GridLayout {
            columns: root.vertical ? 1 : 3
            rowSpacing: 3; columnSpacing: 5
            GridLayout {
                Layout.alignment: Qt.AlignCenter
                columns: root.vertical ? 1 : 2
                rowSpacing: 1; columnSpacing: 4
                Text { Layout.alignment: Qt.AlignCenter; text: "\ue994"; font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx; color: root.chipFg }
                Text { visible: root.opt("showValues", false); Layout.alignment: Qt.AlignCenter; text: "68%"; font.family: "Segoe UI"; font.pixelSize: root.vertical ? 9 : 11; font.weight: Font.Bold; color: root.chipFg }
            }
            Rectangle {
                Layout.alignment: Qt.AlignCenter
                Layout.preferredWidth: root.vertical ? 14 : 1.5
                Layout.preferredHeight: root.vertical ? 1.5 : 12
                color: root.chipFg; opacity: 0.45
            }
            GridLayout {
                Layout.alignment: Qt.AlignCenter
                columns: root.vertical ? 1 : 2
                rowSpacing: 1; columnSpacing: 4
                Text { Layout.alignment: Qt.AlignCenter; text: "\ue706"; font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx; color: root.chipFg }
                Text { visible: root.opt("showValues", false); Layout.alignment: Qt.AlignCenter; text: "75%"; font.family: "Segoe UI"; font.pixelSize: root.vertical ? 9 : 11; font.weight: Font.Bold; color: root.chipFg }
            }
        }
    }

    Component {
        id: batteryComp
        GridLayout {
            columns: root.vertical ? 1 : 2
            rowSpacing: 2; columnSpacing: 5
            Text {
                Layout.alignment: Qt.AlignCenter
                text: "\ue858"
                font.family: root.kit.iconFont.family; font.pixelSize: 15
                color: root.chipFg
            }
            Text {
                Layout.alignment: Qt.AlignCenter
                text: (!root.vertical && root.opt("showEstimate", false)) ? "84%  3h 20m" : "84%"
                font.family: "Segoe UI"; font.pixelSize: root.vertical ? 10 : 12; font.weight: Font.Bold
                color: root.chipFg
            }
        }
    }

    Component {
        id: kbComp
        GridLayout {
            columns: root.vertical ? 1 : 3
            rowSpacing: 2; columnSpacing: 5
            Text {
                visible: root.opt("showIcon", true)
                Layout.alignment: Qt.AlignCenter
                text: "\ue765"
                font.family: root.kit.iconFont.family; font.pixelSize: root.vertical ? 11 : 14
                color: root.chipFg
            }
            Text {
                Layout.alignment: Qt.AlignCenter
                text: (!root.vertical && root.opt("showCountry", false)) ? "JA · JP" : "JA"
                font.family: "Segoe UI"; font.pixelSize: root.vertical ? 10 : 12; font.weight: Font.Black
                color: root.chipFg
            }
            Rectangle {
                visible: root.opt("showInputMethod", true)
                Layout.alignment: Qt.AlignCenter
                Layout.preferredWidth: 20; Layout.preferredHeight: 17; radius: 4
                color: root.kit.yellow; border.width: 1.5; border.color: root.kit.ink
                Text {
                    anchors.centerIn: parent; text: "あ"
                    font.family: "Yu Gothic UI"; font.pixelSize: 10; font.weight: Font.Black
                    color: Skin.readable(parent.color, root.kit.onFill)
                }
            }
        }
    }

    // Faithful match to ActiveKeys.qml: rounded 24x22 icon keycaps (⇪, \ue8ef, \ue8cb, \ue70f)
    Component {
        id: lockKeysComp
        Grid {
            readonly property var keys: {
                const out = []
                if (root.opt("showCaps", true)) out.push({ glyph: "\u21ea", iconFont: false, on: true })
                if (root.opt("showNum", true)) out.push({ glyph: "\ue8ef", iconFont: true, on: true })
                if (root.opt("showScroll", true)) out.push({ glyph: "\ue8cb", iconFont: true, on: false })
                if (root.opt("showInsert", false)) out.push({ glyph: "\ue70f", iconFont: true, on: false })
                return out.length ? out : [{ glyph: "\ue765", iconFont: true, on: false }]
            }
            readonly property var shownKeys: root.vertical && root.compact ? keys.slice(0, 3) : keys
            columns: root.vertical ? 1 : shownKeys.length
            spacing: root.vertical ? 3 : 4
            Repeater {
                model: parent.shownKeys
                delegate: Rectangle {
                    required property var modelData
                    width: root.compact ? 22 : 26
                    height: root.compact ? 20 : 24
                    radius: 5
                    color: modelData.on ? root.kit.yellow : root.kit.inset
                    border.width: 1.5; border.color: root.kit.ink
                    opacity: modelData.on ? 1 : 0.72
                    Text {
                        anchors.centerIn: parent
                        text: modelData.glyph
                        font.family: modelData.iconFont ? root.kit.iconFont.family : "Segoe UI Symbol"
                        font.pixelSize: modelData.iconFont ? (root.compact ? 11 : 13) : (root.compact ? 12 : 14)
                        font.weight: Font.Black
                        color: Skin.readable(parent.color, modelData.on ? root.kit.onFill : root.kit.text)
                    }
                }
            }
        }
    }

    Component {
        id: workspacesComp
        Grid {
            id: wsPrevGrid
            readonly property string st: String(root.opt("tileStyle", "brutal"))
            readonly property bool isDot: st === "dot"
            readonly property bool isPill: st === "pill"
            readonly property bool isUnderline: st === "underline"
            readonly property bool hasShadow: st === "brutal" || st === "pill"
            readonly property int sq: Math.max(15, Math.min(root.compact ? 20 : 24, Number(root.opt("squareSize", 20)) || 20))
            readonly property int dotSz: Math.max(7, Math.round(sq * 0.45))
            readonly property bool labels: root.widgetName === "WindowsDesktops" ? isUnderline : !!root.opt("showLabels", true)
            readonly property bool appIcons: (root.widgetName === "KomorebiWorkspaces" || root.widgetName === "GlazewmWorkspaces") && !!root.opt("showAppIcons", false)
            readonly property color colFocused: String(root.opt("focusedTone", "")) ? Model.resolvedColor(Skin.current, root.opt("focusedTone", ""), "slab") : Skin.current.slab
            readonly property color colPopulated: String(root.opt("populatedTone", "")) ? Model.resolvedColor(Skin.current, root.opt("populatedTone", ""), "yellow") : Skin.current.yellow
            readonly property color colEmpty: String(root.opt("emptyTone", "")) ? Model.resolvedColor(Skin.current, root.opt("emptyTone", ""), "face") : root.kit.inset
            readonly property color colBorder: String(root.opt("borderTone", "")) ? Model.resolvedColor(Skin.current, root.opt("borderTone", ""), "ink") : root.kit.ink
            columns: root.vertical ? 1 : 4
            spacing: 4
            Repeater {
                model: [
                    { n: "1", active: true, dot: true },
                    { n: "2", active: false, dot: true },
                    { n: "3", active: false, dot: false }
                ]
                delegate: Item {
                    id: wsPrevTile
                    required property var modelData
                    readonly property color fillCol: modelData.active ? wsPrevGrid.colFocused
                        : modelData.dot ? wsPrevGrid.colPopulated : wsPrevGrid.colEmpty
                    readonly property int w: wsPrevGrid.isDot
                        ? (modelData.active && !root.vertical ? wsPrevGrid.dotSz * 2 + 4 : wsPrevGrid.dotSz)
                        : ((!root.vertical && wsPrevGrid.appIcons && modelData.dot) ? wsPrevGrid.sq + 12 : wsPrevGrid.sq)
                            + (wsPrevGrid.isPill && modelData.active && !root.vertical ? 6 : 0)
                    readonly property int h: wsPrevGrid.isDot
                        ? (modelData.active && root.vertical ? wsPrevGrid.dotSz * 2 + 4 : wsPrevGrid.dotSz)
                        : wsPrevGrid.sq + (wsPrevGrid.isPill && modelData.active && root.vertical ? 5 : 0)
                    readonly property real rad: (wsPrevGrid.isDot || wsPrevGrid.isPill) ? Math.ceil(Math.min(w, h) / 2) : 5
                    width: w + (wsPrevGrid.hasShadow ? 2 : 0)
                    height: h + (wsPrevGrid.hasShadow ? 2 : 0)

                    Rectangle {
                        visible: wsPrevGrid.hasShadow
                        x: 2; y: 2; width: wsPrevTile.w; height: wsPrevTile.h; radius: wsPrevTile.rad
                        color: wsPrevGrid.colBorder
                    }
                    Rectangle {
                        x: wsPrevGrid.hasShadow && wsPrevTile.modelData.active ? 1 : 0; y: x
                        width: wsPrevTile.w; height: wsPrevTile.h; radius: wsPrevTile.rad
                        color: wsPrevGrid.isUnderline ? "transparent" : wsPrevTile.fillCol
                        border.width: wsPrevGrid.isUnderline ? 0 : 1.5
                        border.color: wsPrevGrid.colBorder
                        Row {
                            visible: !wsPrevGrid.isDot
                            anchors.centerIn: parent; spacing: 3
                            Text {
                                visible: wsPrevGrid.labels
                                text: wsPrevTile.modelData.n
                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                                color: wsPrevGrid.isUnderline ? root.chipFg : Skin.chipText(wsPrevTile.fillCol)
                            }
                            Rectangle {
                                visible: !root.vertical && wsPrevGrid.appIcons && wsPrevTile.modelData.dot
                                anchors.verticalCenter: parent.verticalCenter
                                width: 6; height: 6; radius: 2
                                color: wsPrevTile.modelData.active ? wsPrevGrid.colBorder : root.kit.accent
                            }
                        }
                        Rectangle {
                            visible: wsPrevGrid.isUnderline && (wsPrevTile.modelData.active || wsPrevTile.modelData.dot)
                            radius: 1.5
                            color: wsPrevTile.modelData.active ? wsPrevGrid.colFocused : wsPrevGrid.colPopulated
                            width: root.vertical ? 3 : Math.max(8, parent.width - 4)
                            height: root.vertical ? Math.max(8, parent.height - 4) : 3
                            anchors.horizontalCenter: root.vertical ? undefined : parent.horizontalCenter
                            anchors.verticalCenter: root.vertical ? parent.verticalCenter : undefined
                            anchors.bottom: root.vertical ? undefined : parent.bottom
                            anchors.right: root.vertical ? parent.right : undefined
                        }
                    }
                }
            }
            Rectangle {
                visible: root.widgetName === "KomorebiWorkspaces" && !!root.opt("showWorkspaceLayer", false)
                width: 16; height: 16; radius: 4
                color: root.kit.accent; border.width: 1; border.color: root.kit.ink
                Text { anchors.centerIn: parent; text: "T"; font.pixelSize: 9; font.weight: Font.Black; color: Skin.readable(parent.color, root.kit.onFill) }
            }
        }
    }

    Component {
        id: wmControlComp
        GridLayout {
            columns: root.vertical ? 1 : 3
            rowSpacing: 3; columnSpacing: 5
            Item {
                Layout.alignment: Qt.AlignCenter
                readonly property int sz: Math.max(14, Math.min(20, Number(root.opt("iconSize", 18)) || 18))
                Layout.preferredWidth: sz; Layout.preferredHeight: sz
                Rectangle { x: 0; y: 0; width: Math.floor(parent.width * 0.48); height: parent.height; radius: 2; color: root.chipFg }
                Rectangle { x: Math.ceil(parent.width * 0.56); y: 0; width: Math.floor(parent.width * 0.44); height: Math.floor(parent.height * 0.46); radius: 2; color: root.chipFg; opacity: 0.7 }
                Rectangle { x: Math.ceil(parent.width * 0.56); y: Math.ceil(parent.height * 0.54); width: Math.floor(parent.width * 0.44); height: Math.floor(parent.height * 0.46); radius: 2; color: root.chipFg; opacity: 0.45 }
            }
            Text {
                visible: !root.vertical && !!root.opt("showLabel", false)
                Layout.alignment: Qt.AlignCenter
                text: root.widgetName === "KomorebiControl" ? "BSP"
                    : root.widgetName === "MotionWmControl" ? "Scroll" : "H-Split"
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: root.chipFg
            }
            Rectangle {
                visible: root.widgetName === "GlazeWmControl" && !!root.opt("showBindingMode", true)
                Layout.alignment: Qt.AlignCenter
                Layout.preferredHeight: 15; Layout.preferredWidth: root.vertical ? 22 : 34; radius: 4
                color: root.kit.yellow; border.width: 1; border.color: root.kit.ink
                Text { anchors.centerIn: parent; text: root.vertical ? "T" : "TILE"; font.pixelSize: 8; font.weight: Font.Black; color: Skin.readable(parent.color, root.kit.onFill) }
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
                font.family: root.kit.iconFont.family; font.pixelSize: 14
                color: root.chipFg
            }
            Text {
                visible: !root.vertical
                anchors.verticalCenter: parent.verticalCenter
                readonly property string sample: root.compact ? "VS Code" : (parent.fullTitle.length > parent.limit ? (parent.fullTitle.slice(0, parent.limit - 1) + "…") : parent.fullTitle)
                text: sample
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold; color: root.chipFg
            }
        }
    }

    // Real Network widget renders the crisp Wi-Fi glyph only
    Component {
        id: networkComp
        Text {
            text: "\ue701"
            font.family: root.kit.iconFont.family; font.pixelSize: 15
            color: root.chipFg
        }
    }

    Component {
        id: netTrafficComp
        GridLayout {
            id: ntGrid
            columns: root.vertical ? 1 : 3
            rowSpacing: showIcon ? 2 : 1
            columnSpacing: 6
            readonly property bool bits: !!root.opt("unitBits", false)
            readonly property bool showIcon: !!root.opt("showIcon", true)
            readonly property bool showUp: !!root.opt("showUpload", true)
            readonly property string downTok: String(root.opt("downloadColor", ""))
            readonly property string upTok: String(root.opt("uploadColor", ""))
            readonly property color downColor: downTok ? Model.resolvedColor(Skin.current, downTok, "text") : root.chipFg
            readonly property color upColor: upTok ? Model.resolvedColor(Skin.current, upTok, "text") : root.chipFg

            Text {
                visible: !root.vertical && ntGrid.showIcon
                Layout.alignment: Qt.AlignCenter
                text: "\ueda3"
                font.family: root.kit.iconFont.family
                font.pixelSize: root.iconPx
                color: root.chipFg
            }
            Column {
                Layout.alignment: Qt.AlignCenter
                spacing: 0
                Text {
                    visible: root.vertical && ntGrid.showIcon
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "↓"
                    font.family: "Segoe UI Symbol"; font.pixelSize: 10; font.bold: true
                    color: ntGrid.downColor
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.vertical ? (ntGrid.bits ? "12M" : "1.6M") : (ntGrid.bits ? "↓12.4 Mbps" : "↓1.6 MB/s")
                    font.family: ntGrid.showIcon && root.vertical ? "Segoe UI" : "Cascadia Mono"
                    font.pixelSize: root.vertical ? 9 : 11; font.weight: Font.Bold
                    color: ntGrid.downColor
                }
            }
            Rectangle {
                visible: root.vertical && ntGrid.showUp && ntGrid.showIcon
                Layout.alignment: Qt.AlignCenter
                Layout.preferredWidth: 20; Layout.preferredHeight: 1
                color: root.chipFg; opacity: 0.35
            }
            Column {
                visible: ntGrid.showUp
                Layout.alignment: Qt.AlignCenter
                spacing: 0
                Text {
                    visible: root.vertical && ntGrid.showIcon
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "↑"
                    font.family: "Segoe UI Symbol"; font.pixelSize: 10; font.bold: true
                    color: ntGrid.upColor
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.vertical ? (ntGrid.bits ? "3.4M" : "420K") : (ntGrid.bits ? "↑3.4 Mbps" : "↑420 KB/s")
                    font.family: ntGrid.showIcon && root.vertical ? "Segoe UI" : "Cascadia Mono"
                    font.pixelSize: root.vertical ? 9 : 11; font.weight: Font.Bold
                    color: ntGrid.upColor; opacity: (ntGrid.upTok || (ntGrid.showIcon && root.vertical)) ? 1 : 0.78
                }
            }
        }
    }

    Component {
        id: pomoComp
        GridLayout {
            columns: root.vertical ? 1 : 3
            rowSpacing: 2; columnSpacing: 5
            Text {
                Layout.alignment: Qt.AlignCenter
                text: "\ue916"
                font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx
                color: root.chipFg
            }
            Text {
                Layout.alignment: Qt.AlignCenter
                text: String(Number(root.opt("focusMinutes", 25)) || 25) + ":00"
                font.family: "Segoe UI"; font.pixelSize: root.vertical ? 10 : 12; font.weight: Font.Black
                color: root.chipFg
            }
            Text {
                visible: !root.vertical && !!root.opt("showMode", false)
                Layout.alignment: Qt.AlignCenter
                text: "FOC"
                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                color: root.chipFg
            }
        }
    }

    // Faithful match to Recording.qml (pulsing REC tally light + bold duration or REC/LIVE)
    Component {
        id: recComp
        GridLayout {
            columns: root.vertical ? 1 : 2
            rowSpacing: 3; columnSpacing: 6
            Rectangle {
                Layout.alignment: Qt.AlignCenter
                width: 12; height: 12; radius: 6
                color: root.kit.paper
                border.width: 1.5; border.color: root.kit.ink
                Rectangle {
                    anchors.centerIn: parent
                    width: 6; height: 6; radius: 3
                    color: root.kit.coral
                }
            }
            Text {
                Layout.alignment: Qt.AlignCenter
                horizontalAlignment: Text.AlignHCenter
                text: root.opt("showDuration", true) ? (root.vertical ? "04\n12" : "04:12") : (root.opt("showStreaming", true) ? "LIVE" : "REC")
                font.family: "Segoe UI"; font.pixelSize: root.vertical ? 10 : 12; font.weight: Font.Black
                lineHeight: 0.95
                color: root.chipFg
            }
        }
    }

    // Faithful match to Privacy.qml: live dot + mic + cam + screen-share (\uec15) + location (\ue81d)
    Component {
        id: privacyComp
        GridLayout {
            columns: root.vertical ? 1 : 5
            rowSpacing: 3; columnSpacing: 5
            Rectangle {
                Layout.alignment: Qt.AlignCenter
                width: 6; height: 6; radius: 3
                color: root.chipFg
            }
            Text { visible: !!root.opt("showMic", true); Layout.alignment: Qt.AlignCenter; text: "\ue720"; font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx - 1; color: root.chipFg }
            Text { visible: !!root.opt("showCamera", true); Layout.alignment: Qt.AlignCenter; text: "\ue714"; font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx - 1; color: root.chipFg }
            Text { visible: !!root.opt("showCapture", true); Layout.alignment: Qt.AlignCenter; text: "\uec15"; font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx - 1; color: root.chipFg }
            Text { visible: !!root.opt("showLocation", true); Layout.alignment: Qt.AlignCenter; text: "\ue81d"; font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx - 1; color: root.chipFg }
        }
    }

    Component {
        id: trayComp
        GridLayout {
            columns: root.vertical ? 1 : 4
            rowSpacing: 3; columnSpacing: 5
            Repeater {
                model: ["\ue701", "\ue767", "\ue702"]
                delegate: Text {
                    required property string modelData
                    Layout.alignment: Qt.AlignCenter
                    text: modelData
                    font.family: root.kit.iconFont.family; font.pixelSize: 13
                    color: root.chipFg
                }
            }
            Text {
                visible: !!root.opt("showBattery", false)
                Layout.alignment: Qt.AlignCenter
                text: "\ue858"
                font.family: root.kit.iconFont.family; font.pixelSize: 13
                color: root.chipFg
            }
        }
    }

    Component {
        id: ccComp
        GridLayout {
            columns: root.vertical ? 1 : 2
            rowSpacing: 2; columnSpacing: 5
            Text {
                Layout.alignment: Qt.AlignCenter
                text: "\ue9e9"
                font.family: root.kit.iconFont.family; font.pixelSize: 15
                color: root.chipFg
            }
            Text {
                visible: !!root.opt("showVolume", false)
                Layout.alignment: Qt.AlignCenter
                text: "68%"
                font.family: "Segoe UI"; font.pixelSize: root.vertical ? 10 : 11; font.weight: Font.Bold
                color: root.chipFg
            }
        }
    }

    // Faithful match to Notifications.qml: bell icon + small corner dot
    Component {
        id: notifComp
        Item {
            implicitWidth: root.iconPx + 6
            implicitHeight: root.iconPx + 4
            Text {
                anchors.centerIn: parent
                text: "\uea8f"
                font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx
                color: root.chipFg
            }
            Rectangle {
                anchors { top: parent.top; right: parent.right }
                width: 6; height: 6; radius: 3
                color: root.chipFg
            }
        }
    }

    // Faithful match to FileShelf, RecycleBin, Clipboard, ClipboardPlus, Notes, Tasks
    Component {
        id: countWidgetComp
        GridLayout {
            columns: root.vertical ? 1 : 3
            rowSpacing: 2; columnSpacing: 5
            readonly property string sampleLabel: root.widgetName === "FileShelf" ? "Files"
                : root.widgetName === "ClipboardPlus" ? "Clip+" : ""
            readonly property string sampleCount: root.widgetName === "Clipboard" || root.widgetName === "ClipboardPlus" ? "12"
                : root.widgetName === "Notes" ? "4"
                : root.widgetName === "Tasks" ? "5"
                : root.widgetName === "FileShelf" ? "18"
                : "7"
            readonly property bool showLbl: !root.vertical && ((root.widgetName === "FileShelf" && !!root.opt("showLabel", true))
                || (root.widgetName === "ClipboardPlus" && !!root.opt("showLabel", false)))
            readonly property bool showCountVal: !!root.opt("showCount", true)

            Text {
                Layout.alignment: Qt.AlignCenter
                text: root.meta.icon
                font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx
                color: root.chipFg
            }
            Text {
                visible: parent.showLbl || parent.showCountVal || (root.widgetName === "RecycleBin" && !root.vertical && !!root.opt("showSize", false))
                Layout.alignment: Qt.AlignCenter
                text: {
                    const parts = []
                    if (parent.showLbl) parts.push(parent.sampleLabel)
                    if (parent.showCountVal) parts.push(parent.sampleCount)
                    if (root.widgetName === "RecycleBin" && !root.vertical && !!root.opt("showSize", false)) parts.push("48 MB")
                    return parts.join(" · ")
                }
                font.family: "Segoe UI"; font.pixelSize: root.vertical ? 10 : 11; font.weight: Font.Bold
                color: root.chipFg
            }
            Text {
                visible: root.widgetName === "Tasks" && !root.vertical && !!root.opt("showPomodoro", false)
                Layout.alignment: Qt.AlignCenter
                text: "25:00"
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
                color: root.chipFg
            }
        }
    }

    Component {
        id: aiUsageComp
        GridLayout {
            columns: root.vertical ? 1 : 4
            rowSpacing: 2; columnSpacing: 5
            readonly property string mode: String(root.opt("viewMode", "bars"))
            Text {
                Layout.alignment: Qt.AlignCenter
                text: "\ue99a"
                font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx
                color: root.chipFg
            }
            Text {
                visible: !root.vertical && parent.mode === "bars"
                Layout.alignment: Qt.AlignCenter
                text: "CDX"
                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black
                color: root.chipFg
            }
            Rectangle {
                visible: parent.mode === "bars"
                Layout.alignment: Qt.AlignCenter
                width: root.vertical ? 20 : 28; height: root.vertical ? 4 : 8; radius: root.vertical ? 2 : 4
                color: root.kit.inset; border.width: 1; border.color: root.kit.ink
                clip: true
                Rectangle { width: Math.round(parent.width * 0.64); height: parent.height; color: root.kit.green }
            }
            Text {
                visible: parent.mode !== "icon"
                Layout.alignment: Qt.AlignCenter
                text: root.vertical ? "64%" : (parent.mode === "summary" ? "CDX 64% · AGY 42" : "64%")
                font.family: "Segoe UI"; font.pixelSize: root.vertical ? 9 : 11; font.weight: Font.Black
                color: root.chipFg
            }
        }
    }

    Component {
        id: githubComp
        GridLayout {
            id: ghGrid
            columns: root.vertical ? 1 : 3
            rowSpacing: 2; columnSpacing: 5
            readonly property string mode: String(root.opt("viewMode", "sparkline"))
            readonly property bool showLbl: !!root.opt("showLabel", false)
            readonly property string customFmt: String(root.opt("barFormat", "")).trim()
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
                size: root.vertical ? Math.min(16, root.iconPx) : root.iconPx
                color: root.chipFg
            }
            ContributionStrip {
                Layout.alignment: Qt.AlignCenter
                visible: ghGrid.mode === "sparkline"
                vertical: root.vertical
                days: visible ? Heatmap.sample(Model.githubHeatmapDays(root.opt("heatmapDays", 14))) : []
                colors: Heatmap.colors(Model.githubSettings(root.draft), root.kit, Skin.isDark)
            }
            Text {
                visible: ghGrid.customFmt !== ""
                    || (ghGrid.mode !== "icon" && (ghGrid.mode !== "sparkline" || ghGrid.showLbl))
                Layout.alignment: Qt.AlignCenter
                text: ghGrid.customFmt !== "" ? ghGrid.sampleCustom
                    : ghGrid.mode === "today" ? "+8"
                    : ghGrid.mode === "notifications" ? "3"
                    : ghGrid.mode === "sparkline" ? "+42"
                    : (!root.vertical && ghGrid.showLbl ? "11d · +8" : "11d")
                font.family: "Segoe UI"; font.pixelSize: root.vertical ? 9 : 11; font.weight: Font.Black
                color: root.chipFg
            }
        }
    }

    Component {
        id: labelWidgetComp
        GridLayout {
            columns: root.vertical ? 1 : 2
            rowSpacing: 2; columnSpacing: 5
            readonly property bool hasShowLabel: root.defaults && root.defaults.showLabel !== undefined
            readonly property bool showLbl: !root.vertical && hasShowLabel && !!root.opt("showLabel", true)
            readonly property string sampleText: root.widgetName === "PowerPlan" ? "Balanced"
                : root.widgetName === "Agenda" ? "14:00 Standup"
                : root.widgetName === "Reminder" ? "2 due"
                : root.widgetName === "ScreenTime" ? "3h 42m"
                : root.widgetName === "Dashboard" ? "Dashboard"
                : root.widgetName === "Launcher" ? "Search"
                : root.widgetName === "WallpaperChooser" ? "Walls"
                : root.widgetName === "MotionWmKeybinds" ? "Keys"
                : Model.label(root.widgetName)

            Text {
                Layout.alignment: Qt.AlignCenter
                text: root.meta.icon
                font.family: root.kit.iconFont.family; font.pixelSize: root.iconPx
                color: root.chipFg
            }
            Text {
                visible: parent.showLbl
                Layout.alignment: Qt.AlignCenter
                text: parent.sampleText
                font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
                color: root.chipFg
            }
        }
    }
}
