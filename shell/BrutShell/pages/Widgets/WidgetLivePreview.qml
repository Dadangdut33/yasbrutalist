pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../BrutKit"
import "previews" as Preview
import "Chip.js" as Chip
import "../../../BrutSkin"
import "../../Model.js" as Model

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

    readonly property color chipBg: Chip.background(bar, widgetName, draft, Skin)
    readonly property color chipFg: Chip.foreground(bar, widgetName, chipBg, Skin)
    readonly property int iconPx: Math.max(12, Math.min(compact ? 18 : 24, Number(opt("iconSize", 15)) || 15))
    readonly property bool isMeter: ["Cpu", "Memory", "Gpu", "Disk"].includes(baseName)
    readonly property bool isDivider: baseName === "Divider"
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

    readonly property real contentW: isDivider ? (root.vertical ? Math.max(22, Math.min(44, Number(opt("length", 16)) + 12)) : 20)
        : bodyLoader.item ? bodyLoader.item.implicitWidth : 32
    readonly property real contentH: isDivider ? (root.vertical ? 20 : Math.max(22, Math.min(44, Number(opt("length", 16)) + 10)))
        : bodyLoader.item ? bodyLoader.item.implicitHeight : 22

    readonly property int shadowOff: compact ? 2 : 3
    readonly property int padX: root.vertical ? (compact ? 10 : 12) : (compact ? 16 : 22)
    readonly property int padY: root.vertical ? (compact ? 10 : 14) : (compact ? 10 : 14)
    implicitWidth: Math.min(compact ? 256 : root.widgetName === "Performance" ? 680 : 360, Math.max(root.vertical ? 36 : 42, contentW + padX)) + shadowOff
    implicitHeight: Math.min(compact && root.vertical ? 104 : root.widgetName === "Performance" ? 640 : 180, Math.max(compact ? 32 : 38, contentH + padY)) + shadowOff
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
            active: !root.isDivider
            visible: active
            anchors.centerIn: parent
            sourceComponent: {
                if (root.isMeter) return perfComp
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
    Component { id: weatherComp; Preview.WeatherPreview { preview: root } }

    Component { id: perfComp; Preview.PerformancePreview { preview: root } }

    Component { id: vizComp; Preview.VisualizerPreview { preview: root } }

    Component { id: mediaComp; Preview.MediaPreview { preview: root } }

    Component { id: lyricsComp; Preview.LyricsPreview { preview: root } }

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
    Component { id: lockKeysComp; Preview.LockKeysPreview { preview: root } }

    Component { id: workspacesComp; Preview.WorkspacesPreview { preview: root } }

    Component { id: wmControlComp; Preview.WindowManagerPreview { preview: root } }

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

    Component { id: netTrafficComp; Preview.NetworkTrafficPreview { preview: root } }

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

    // Faithful match to Systray.qml: chevron toggle + sample pinned app icon tiles
    Component {
        id: trayComp
        GridLayout {
            id: trayGrid
            readonly property bool chevronAfter: root.opt("labelPosition", "left") === "right"
            columns: root.vertical ? 1 : 4
            rowSpacing: 4; columnSpacing: 5

            Text {
                visible: !trayGrid.chevronAfter
                Layout.alignment: Qt.AlignCenter
                text: "\ue972"
                rotation: root.vertical ? -90 : 0
                font.family: root.kit.iconFont.family; font.pixelSize: 12
                color: root.chipFg
            }

            Repeater {
                model: [
                    { glyph: "\ue8f2", tone: root.kit.sky },
                    { glyph: "\ue713", tone: root.kit.green },
                    { glyph: "\ue715", tone: root.kit.pink }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.alignment: Qt.AlignCenter
                    Layout.preferredWidth: 16; Layout.preferredHeight: 16; radius: 4
                    color: modelData.tone
                    border.width: 1; border.color: root.kit.ink
                    Text {
                        anchors.centerIn: parent
                        text: modelData.glyph
                        font.family: root.kit.iconFont.family; font.pixelSize: 9
                        color: Skin.readable(modelData.tone, root.kit.onFill)
                    }
                }
            }

            Text {
                visible: trayGrid.chevronAfter
                Layout.alignment: Qt.AlignCenter
                text: "\ue972"
                rotation: root.vertical ? -90 : 0
                font.family: root.kit.iconFont.family; font.pixelSize: 12
                color: root.chipFg
            }
        }
    }

    // Faithful match to ControlCenter.qml: optional Network / Volume / Bluetooth / Battery (+ %) or fallback \ue9e9
    Component {
        id: ccComp
        GridLayout {
            id: ccGrid
            readonly property bool showNet: !!root.opt("showNetwork", false)
            readonly property bool showVol: !!root.opt("showVolume", false)
            readonly property bool showVolPct: showVol && !!root.opt("showVolumePercent", false)
            readonly property bool showBt: !!root.opt("showBluetooth", false)
            readonly property bool showBat: !!root.opt("showBattery", false)
            readonly property bool showBatPct: showBat && !!root.opt("showBatteryPercent", false)
            readonly property bool hasAny: showNet || showVol || showBt || showBat
            columns: root.vertical ? 1 : 6
            rowSpacing: 3; columnSpacing: 5

            Text {
                visible: !ccGrid.hasAny
                Layout.alignment: Qt.AlignCenter
                text: "\ue9e9"
                font.family: root.kit.iconFont.family; font.pixelSize: 15
                color: root.chipFg
            }
            Text {
                visible: ccGrid.showNet
                Layout.alignment: Qt.AlignCenter
                text: "\ue701"
                font.family: root.kit.iconFont.family; font.pixelSize: 13
                color: root.chipFg
            }
            GridLayout {
                visible: ccGrid.showVol
                Layout.alignment: Qt.AlignCenter
                columns: root.vertical ? 1 : 2
                rowSpacing: 1; columnSpacing: 3
                Text {
                    Layout.alignment: Qt.AlignCenter
                    text: "\ue994"
                    font.family: root.kit.iconFont.family; font.pixelSize: 13
                    color: root.chipFg
                }
                Text {
                    visible: ccGrid.showVolPct
                    Layout.alignment: Qt.AlignCenter
                    text: "68%"
                    font.family: "Segoe UI"; font.pixelSize: root.vertical ? 9 : 11; font.weight: Font.Bold
                    color: root.chipFg
                }
            }
            Text {
                visible: ccGrid.showBt
                Layout.alignment: Qt.AlignCenter
                text: "\ue702"
                font.family: root.kit.iconFont.family; font.pixelSize: 13
                color: root.chipFg
            }
            GridLayout {
                visible: ccGrid.showBat
                Layout.alignment: Qt.AlignCenter
                columns: root.vertical ? 1 : 2
                rowSpacing: 1; columnSpacing: 3
                Text {
                    Layout.alignment: Qt.AlignCenter
                    text: "\ue858"
                    font.family: root.kit.iconFont.family; font.pixelSize: 13
                    color: root.chipFg
                }
                Text {
                    visible: ccGrid.showBatPct
                    Layout.alignment: Qt.AlignCenter
                    text: "84%"
                    font.family: "Segoe UI"; font.pixelSize: root.vertical ? 9 : 11; font.weight: Font.Bold
                    color: root.chipFg
                }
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
    Component { id: countWidgetComp; Preview.CountPreview { preview: root } }

    Component { id: aiUsageComp; Preview.AiUsagePreview { preview: root } }

    Component { id: githubComp; Preview.GitHubPreview { preview: root } }

    Component { id: labelWidgetComp; Preview.LabelPreview { preview: root } }
}
