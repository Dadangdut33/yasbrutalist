pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import "../BrutKit"
import "../BrutSkin"
import "Model.js" as Model

Column {
    id: perfStudio
    spacing: 14

    required property Look kit
    required property var perfOpts
    property bool barVertical: false
    property color chipBg: kit.face
    property color chipFg: kit.text
    signal edited(var patch)
    function change(key, value) { edited({[key]: value}) }

    DiskMonitor { id: detectedDisks; updateInterval: 30000 }
    readonly property var availableDriveLetters: {
        const list = []
        for (const d of (detectedDisks.drives ?? [])) {
            const ltr = String(d.letter || "").trim().toUpperCase().replace(/:$/, "")
            if (/^[A-Z]$/.test(ltr) && !list.includes(ltr)) list.push(ltr)
        }
        for (const d of Model.selectedDrives(perfOpts)) {
            if (!list.includes(d)) list.push(d)
        }
        if (!list.length) list.push("C")
        return list
    }
    readonly property var enabledGpuList: Model.selectedGpus(perfOpts)
    readonly property var defGlyphs: ({ cpu: "\ueea1", memory: "\ueea0", gpu: "\uf211", vram: "\ue7f4", disk: "\ueda2" })
    readonly property var gpuDefaultColors: ["accent", "teal", "sky", "orange"]
    readonly property var vramDefaultColors: ["pink", "purple", "coral", "yellow"]
    property int selectedGpuTab: 0
    readonly property int activeGpuId: enabledGpuList.includes(selectedGpuTab) ? selectedGpuTab : (enabledGpuList[0] ?? 0)

    function setGpuStyleField(gpuIdx, field, val) {
        const cur = Object.assign({}, perfOpts.gpuStyles ?? ({}))
        const key = String(gpuIdx)
        const nextEntry = Object.assign({}, cur[key] ?? ({}))
        if (val === "" || val === "inherit") delete nextEntry[field]
        else nextEntry[field] = val
        if (Object.keys(nextEntry).length === 0) delete cur[key]
        else cur[key] = nextEntry
        // Update legacy aliases in the same settings refresh.
        const patch = {gpuStyles: cur}
        if (field === "color" && gpuIdx === 0) patch.gpuColor = val
        if (field === "color" && gpuIdx === 1) patch.gpu1Color = val
        edited(patch)
    }

    readonly property var previewChips: {
        const list = []
        const p = perfOpts
        const defMode = p.display || Model.options.Performance.display[0]
        const resolveMode = ov => (ov && ov !== "inherit") ? ov : defMode
        const resolveInk = (custom, defTone) => custom ? Model.resolvedColor(Skin.current, custom, defTone) : perfStudio.chipFg
        if (p.cpu ?? true) list.push({
            id: "cpu",
            name: "CPU",
            icon: p.cpuIcon || defGlyphs.cpu,
            mode: resolveMode(p.cpuMode),
            percent: 34,
            samples: [22, 28, 25, 31, 39, 36, 30, 34, 42, 37, 32, 34, 38, 34],
            col: resolveInk(p.cpuColor, "green")
        })
        if (p.memory ?? true) list.push({
            id: "memory",
            name: "RAM",
            icon: p.memoryIcon || defGlyphs.memory,
            mode: resolveMode(p.memoryMode),
            percent: 58,
            samples: [52, 54, 55, 56, 57, 56, 58, 59, 57, 58, 60, 59, 58, 58],
            col: resolveInk(p.memoryColor, "purple")
        })
        if (p.gpu ?? false) {
            for (const g of enabledGpuList) {
                const gs = Model.gpuStyle(p, g)
                const lbl = gs.label || (enabledGpuList.length > 1 ? ("G" + g) : "GPU")
                const gMode = (gs.mode && gs.mode !== "inherit") ? gs.mode : resolveMode(p.gpuMode)
                const gCustomCol = gs.color || (g === 0 ? p.gpuColor : (g === 1 ? p.gpu1Color : ""))
                list.push({
                    id: "gpu-" + g,
                    name: lbl,
                    icon: gs.icon || p.gpuIcon || defGlyphs.gpu,
                    mode: gMode,
                    percent: g === 0 ? 46 : 18,
                    samples: g === 0
                        ? [30, 38, 44, 52, 48, 41, 45, 50, 47, 42, 44, 49, 45, 46]
                        : [12, 16, 14, 20, 18, 15, 19, 22, 17, 16, 18, 21, 17, 18],
                    col: resolveInk(gCustomCol, gpuDefaultColors[g % 4])
                })
            }
        }
        if (p.vram ?? false) {
            for (const g of enabledGpuList) {
                const gs = Model.gpuStyle(p, g)
                const lbl = gs.label ? ("V·" + gs.label) : (enabledGpuList.length > 1 ? ("V" + g) : "VRAM")
                list.push({
                    id: "vram-" + g,
                    name: lbl,
                    icon: p.vramIcon || defGlyphs.vram,
                    mode: resolveMode(p.vramMode),
                    percent: 41,
                    samples: [38, 39, 40, 41, 40, 42, 41, 41, 40, 42, 41, 41, 41, 41],
                    col: resolveInk(gs.vramColor || p.vramColor, vramDefaultColors[g % 4])
                })
            }
        }
        if (p.disk ?? false) {
            for (const d of Model.selectedDrives(p)) {
                list.push({
                    id: "disk-" + d,
                    name: d + ":",
                    icon: p.diskIcon || defGlyphs.disk,
                    mode: resolveMode(p.diskMode),
                    percent: 71,
                    samples: [70, 70, 71, 71, 71, 71, 71, 71, 71, 71, 71, 71, 71, 71],
                    col: resolveInk(p.diskColor, "yellow")
                })
            }
        }
        return list
    }

    // 1. Live Bar Chip Preview Banner (renders real Meter widgets matching the selected styles & bar orientation)
    Rectangle {
        objectName: "perf-live-preview"
        width: parent.width
        height: prevCol.implicitHeight + 22
        radius: 11
        color: perfStudio.kit.inset
        border.width: 2; border.color: perfStudio.kit.ink

        Column {
            id: prevCol
            x: 12; y: 11
            width: parent.width - 24
            spacing: 8

            Row {
                width: parent.width; spacing: 8
                Text { text: "Live bar preview"; font: perfStudio.kit.strongFont; color: perfStudio.kit.text; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: "Default: " + (perfStudio.perfOpts.display ?? Model.options.Performance.display[0])
                        + "  ·  " + (perfStudio.barVertical ? "Vertical bar" : "Horizontal bar")
                        + "  ·  " + perfStudio.previewChips.length + " active meter" + (perfStudio.previewChips.length === 1 ? "" : "s")
                    font: perfStudio.kit.smallFont; color: perfStudio.kit.secondary; anchors.verticalCenter: parent.verticalCenter
                }
            }

            Item {
                width: Math.min(parent.width, prevChipFace.width + 3)
                height: prevChipFace.height + 3

                Rectangle {
                    x: 3; y: 3
                    width: prevChipFace.width; height: prevChipFace.height
                    radius: 8; color: perfStudio.kit.ink
                }

                Rectangle {
                    id: prevChipFace
                    width: Math.min(prevCol.width - 3, Math.max(perfStudio.barVertical ? 44 : 72, prevMeters.implicitWidth + 24))
                    height: Math.max(36, prevMeters.implicitHeight + 14)
                    radius: 8
                    color: perfStudio.chipBg
                    border.width: 2; border.color: perfStudio.kit.ink
                    clip: true

                    GridLayout {
                        id: prevMeters
                        anchors.centerIn: parent
                        columns: perfStudio.barVertical ? 1 : Math.max(1, perfStudio.previewChips.length)
                        rowSpacing: 8
                        columnSpacing: 12

                        Repeater {
                            model: perfStudio.previewChips
                            delegate: Meter {
                                required property var modelData
                                required property int index
                                objectName: "perf-preview-meter-" + index
                                Layout.alignment: Qt.AlignCenter
                                vertical: perfStudio.barVertical
                                mode: modelData.mode
                                glyph: modelData.icon
                                name: modelData.name
                                percent: modelData.percent
                                samples: modelData.samples
                                ink: modelData.col
                                iconFont: perfStudio.kit.iconFont
                                labelFont: perfStudio.kit.strongFont
                            }
                        }
                    }
                }
            }
        }
    }

    // 2. Global Defaults Row
    Row {
        width: parent.width
        spacing: 16
        Column {
            width: 250; spacing: 6
            Text { text: "Default meter style"; font: perfStudio.kit.smallFont; color: perfStudio.kit.secondary }
            BrutCombo {
                objectName: "setting-Performance-display"
                look: perfStudio.kit
                width: parent.width; height: 36
                model: Model.options.Performance.display
                currentIndex: Math.max(0, model.indexOf(perfStudio.perfOpts.display ?? model[0]))
                Accessible.name: "Default meter style"
                onActivated: idx => perfStudio.change("display", model[idx])
            }
        }
        Column {
            width: Math.max(160, parent.width - 266); spacing: 6
            Text { text: "Refresh interval"; font: perfStudio.kit.smallFont; color: perfStudio.kit.secondary }
            BrutCombo {
                objectName: "setting-Performance-updateInterval"
                look: perfStudio.kit
                width: 220; height: 36
                model: Model.sortedOptionValues("updateInterval", Model.options.Performance.updateInterval)
                currentIndex: Math.max(0, model.indexOf(perfStudio.perfOpts.updateInterval ?? Model.options.Performance.updateInterval[0]))
                labelFormatter: v => Model.formatOptionValue("updateInterval", v)
                Accessible.name: "Performance refresh interval"
                onActivated: idx => perfStudio.change("updateInterval", model[idx])
            }
        }
    }

    Text { text: "Meters, icons & colors"; font: perfStudio.kit.strongFont; color: perfStudio.kit.text }

    // 3. Metric Customization Cards (CPU, Memory, GPU, VRAM, Storage)
    Column {
        width: parent.width
        spacing: 10
        Repeater {
            model: [
                { key: "cpu",    modeKey: "cpuMode",    colorKey: "cpuColor",    iconKey: "cpuIcon",    defTone: "green",  label: "CPU",                   def: true },
                { key: "memory", modeKey: "memoryMode", colorKey: "memoryColor", iconKey: "memoryIcon", defTone: "purple", label: "Memory (RAM)",          def: true },
                { key: "gpu",    modeKey: "gpuMode",    colorKey: "gpuColor",    iconKey: "gpuIcon",    defTone: "accent", label: "GPU (multi-GPU)",       def: false, extra: "gpuIndex" },
                { key: "vram",   modeKey: "vramMode",   colorKey: "vramColor",   iconKey: "vramIcon",   defTone: "pink",   label: "Video memory (VRAM)",   def: false },
                { key: "disk",   modeKey: "diskMode",   colorKey: "diskColor",   iconKey: "diskIcon",   defTone: "yellow", label: "Storage (drives)",      def: false, extra: "drive" }
            ]
            delegate: Rectangle {
                id: meterCard
                required property var modelData
                readonly property bool on: perfStudio.perfOpts[modelData.key] ?? modelData.def
                readonly property string curColor: perfStudio.perfOpts[modelData.colorKey] ?? ""
                readonly property string curIcon: perfStudio.perfOpts[modelData.iconKey] ?? ""
                readonly property string effIcon: curIcon || perfStudio.defGlyphs[modelData.key]
                readonly property color effColor: Model.resolvedColor(Skin.current, curColor || modelData.defTone, modelData.defTone)
                readonly property var iconChoices: Model.performanceIcons[modelData.key] ?? []
                width: parent.width
                height: meterInner.implicitHeight + 20
                radius: 11
                color: on ? perfStudio.kit.inset : perfStudio.kit.paper
                border.width: 2; border.color: perfStudio.kit.ink

                Column {
                    id: meterInner
                    x: 12; y: 10
                    width: parent.width - 24
                    spacing: 10

                    // Top toggle + badge + display mode + quick GPU/Drive picker
                    Row {
                        width: parent.width; spacing: 10

                        BrutSwitch {
                            objectName: "setting-Performance-" + meterCard.modelData.key
                            look: perfStudio.kit
                            anchors.verticalCenter: parent.verticalCenter
                            activeFocusOnTab: true
                            Accessible.name: meterCard.modelData.label
                            checked: meterCard.on
                            Keys.onSpacePressed: clicked()
                            onClicked: perfStudio.change(meterCard.modelData.key, !checked)
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 30; height: 30; radius: 7
                            color: meterCard.on ? meterCard.effColor : perfStudio.kit.face
                            border.width: 1.5; border.color: perfStudio.kit.ink
                            Text {
                                anchors.centerIn: parent
                                text: meterCard.effIcon
                                font.family: perfStudio.kit.iconFont.family; font.pixelSize: 14
                                color: meterCard.on ? Skin.readable(parent.color, perfStudio.kit.onFill) : perfStudio.kit.secondary
                            }
                        }

                        Text {
                            width: 162
                            anchors.verticalCenter: parent.verticalCenter
                            text: meterCard.modelData.label
                            font: perfStudio.kit.strongFont; color: perfStudio.kit.text
                        }

                        BrutCombo {
                            objectName: "perf-mode-" + meterCard.modelData.key
                            look: perfStudio.kit
                            width: 152; height: 30
                            anchors.verticalCenter: parent.verticalCenter
                            enabled: meterCard.on
                            opacity: enabled ? 1 : 0.45
                            model: Model.meterModes
                            currentIndex: Math.max(0, model.indexOf(perfStudio.perfOpts[meterCard.modelData.modeKey] ?? "inherit"))
                            Accessible.name: meterCard.modelData.label + " style"
                            onActivated: idx => perfStudio.change(meterCard.modelData.modeKey, model[idx])
                        }

                        // GPU indices quick toggles
                        Row {
                            visible: meterCard.modelData.extra === "gpuIndex"
                            spacing: 6
                            anchors.verticalCenter: parent.verticalCenter
                            Text { text: "GPUs:"; font: perfStudio.kit.smallFont; color: perfStudio.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                            Repeater {
                                model: Model.options.Performance.gpuIndex
                                delegate: Raised {
                                    required property int modelData
                                    readonly property var selectedList: perfStudio.enabledGpuList
                                    readonly property bool picked: selectedList.includes(modelData)
                                    objectName: "perf-gpu-" + modelData
                                    look: perfStudio.kit; height: 28; width: 40
                                    label: "#" + modelData
                                    Accessible.name: "Toggle GPU " + modelData
                                    fill: picked ? perfStudio.kit.yellow : perfStudio.kit.face
                                    onClicked: {
                                        const cur = selectedList.slice()
                                        const idx = cur.indexOf(modelData)
                                        if (idx >= 0) {
                                            if (cur.length <= 1) return
                                            cur.splice(idx, 1)
                                        } else {
                                            cur.push(modelData)
                                            cur.sort((a, b) => a - b)
                                        }
                                        perfStudio.edited({gpus: cur, gpuIndex: cur[0]})
                                        perfStudio.selectedGpuTab = modelData
                                    }
                                }
                            }
                        }
                    }

                    // Storage drives picker
                    Flow {
                        visible: meterCard.on && meterCard.modelData.extra === "drive"
                        width: parent.width; spacing: 6
                        Text { text: "Drives:"; height: 28; verticalAlignment: Text.AlignVCenter; font: perfStudio.kit.smallFont; color: perfStudio.kit.secondary }
                        Repeater {
                            model: perfStudio.availableDriveLetters
                            delegate: Raised {
                                required property string modelData
                                readonly property var selectedList: Model.selectedDrives(perfStudio.perfOpts)
                                readonly property bool picked: selectedList.includes(modelData)
                                objectName: "perf-drive-" + modelData
                                look: perfStudio.kit; height: 28; width: 42
                                label: modelData + ":"
                                Accessible.name: "Toggle drive " + modelData
                                fill: picked ? perfStudio.kit.yellow : perfStudio.kit.face
                                onClicked: {
                                    const cur = selectedList.slice()
                                    const idx = cur.indexOf(modelData)
                                    if (idx >= 0) {
                                        if (cur.length <= 1) return
                                        cur.splice(idx, 1)
                                    } else {
                                        cur.push(modelData)
                                    }
                                    perfStudio.edited({drives: cur, drive: cur[0]})
                                }
                            }
                        }
                        BrutCombo {
                            look: perfStudio.kit; width: 88; height: 28
                            model: ["+ Drive"].concat(Model.drives.filter(l => !perfStudio.availableDriveLetters.includes(l)).map(l => l + ":"))
                            currentIndex: 0
                            onActivated: idx => {
                                if (idx <= 0) return
                                const ltr = model[idx].replace(":", "")
                                const cur = Model.selectedDrives(perfStudio.perfOpts).slice()
                                if (!cur.includes(ltr)) {
                                    cur.push(ltr)
                                    perfStudio.edited({drives: cur, drive: cur[0]})
                                }
                                currentIndex = 0
                            }
                        }
                    }

                    // Per-metric Icon Picker row (curated MDL2 glyphs + custom glyph input)
                    Flow {
                        visible: meterCard.on
                        width: parent.width; spacing: 6
                        Text { text: "Icon:"; width: 44; height: 28; verticalAlignment: Text.AlignVCenter; font: perfStudio.kit.smallFont; color: perfStudio.kit.secondary }
                        Raised {
                            objectName: "perf-icon-" + meterCard.modelData.key + "-default"
                            look: perfStudio.kit; height: 28; label: "Default"
                            fill: meterCard.curIcon === "" ? perfStudio.kit.yellow : perfStudio.kit.face
                            onClicked: perfStudio.change(meterCard.modelData.iconKey, "")
                        }
                        Repeater {
                            model: meterCard.iconChoices
                            delegate: Raised {
                                required property var modelData
                                required property int index
                                objectName: "perf-icon-" + meterCard.modelData.key + "-" + index
                                look: perfStudio.kit; width: 32; height: 28
                                glyph: modelData.glyph; glyphSize: 13
                                fill: meterCard.curIcon === modelData.glyph ? perfStudio.kit.yellow : perfStudio.kit.face
                                ToolTip.visible: hovered; ToolTip.text: modelData.name
                                onClicked: perfStudio.change(meterCard.modelData.iconKey, modelData.glyph)
                            }
                        }
                        BrutField {
                            objectName: "perf-icon-custom-" + meterCard.modelData.key
                            look: perfStudio.kit; width: 78; height: 28
                            placeholderText: "Glyph"
                            maximumLength: 4
                            text: meterCard.curIcon
                            onTextEdited: perfStudio.change(meterCard.modelData.iconKey, text)
                        }
                    }

                    // Per-metric Color Swatch row (skipped on GPU when 2+ GPUs are active — handled individually below)
                    Row {
                        visible: meterCard.on && !(meterCard.modelData.key === "gpu" && perfStudio.enabledGpuList.length > 1)
                        width: parent.width; height: 28; spacing: 6
                        Text { text: "Color:"; width: 44; font: perfStudio.kit.smallFont; color: perfStudio.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                        Raised {
                            objectName: "perf-color-" + meterCard.modelData.key + "-auto"
                            look: perfStudio.kit; height: 24; label: "Auto"
                            fill: meterCard.curColor === "" ? perfStudio.kit.yellow : perfStudio.kit.face
                            onClicked: perfStudio.change(meterCard.modelData.colorKey, "")
                        }
                        Repeater {
                            model: ["accent", "green", "sky", "teal", "yellow", "orange", "coral", "pink", "purple"]
                            delegate: AbstractButton {
                                id: pSw
                                required property string modelData
                                objectName: "perf-color-" + meterCard.modelData.key + "-" + modelData
                                width: 22; height: 22; y: 2
                                onClicked: perfStudio.change(meterCard.modelData.colorKey, modelData)
                                background: Rectangle {
                                    radius: 5
                                    color: Model.resolvedColor(Skin.current, pSw.modelData, meterCard.modelData.defTone)
                                    border.color: perfStudio.kit.ink
                                    border.width: meterCard.curColor === pSw.modelData || pSw.hovered ? 3 : 1.5
                                }
                            }
                        }
                    }

                    // Dedicated Individual Per-GPU Studio (each enabled GPU gets its own label, icon, style, GPU color & VRAM color!)
                    Rectangle {
                        id: gpuStudioBox
                        objectName: "perf-multi-gpu-studio"
                        visible: meterCard.on && meterCard.modelData.key === "gpu"
                        width: parent.width
                        height: gpuStudioCol.implicitHeight + 22
                        radius: 10
                        color: perfStudio.kit.face
                        border.width: 2; border.color: perfStudio.kit.ink

                        Column {
                            id: gpuStudioCol
                            x: 12; y: 11
                            width: parent.width - 24
                            spacing: 10

                            Row {
                                width: parent.width; spacing: 8
                                Text {
                                    text: perfStudio.enabledGpuList.length > 1
                                        ? ("Per-GPU customization (" + perfStudio.enabledGpuList.length + " GPUs enabled)")
                                        : "GPU #0 customization"
                                    font: perfStudio.kit.strongFont; color: perfStudio.kit.text
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            // Individual GPU cards for every selected GPU (#0, #1, #2, #3)
                            Repeater {
                                model: perfStudio.enabledGpuList
                                delegate: Rectangle {
                                    id: gCard
                                    required property int modelData
                                    readonly property int gpuId: modelData
                                    readonly property var gs: Model.gpuStyle(perfStudio.perfOpts, gpuId)
                                    readonly property string defTone: perfStudio.gpuDefaultColors[gpuId % 4]
                                    readonly property string defVramTone: perfStudio.vramDefaultColors[gpuId % 4]
                                    readonly property color effCol: Model.resolvedColor(Skin.current, gs.color || defTone, defTone)
                                    objectName: "perf-gpu-card-" + gpuId
                                    width: gpuStudioCol.width
                                    height: gCardCol.implicitHeight + 20
                                    radius: 9
                                    color: perfStudio.kit.inset
                                    border.width: 2; border.color: perfStudio.kit.ink

                                    Column {
                                        id: gCardCol
                                        x: 10; y: 10
                                        width: parent.width - 20
                                        spacing: 8

                                        // GPU header: Badge + Custom Label + Style Override
                                        Row {
                                            width: parent.width; spacing: 8
                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 28; height: 28; radius: 7
                                                color: gCard.effCol; border.width: 1.5; border.color: perfStudio.kit.ink
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: gCard.gs.icon || perfStudio.perfOpts.gpuIcon || perfStudio.defGlyphs.gpu
                                                    font.family: perfStudio.kit.iconFont.family; font.pixelSize: 13
                                                    color: Skin.readable(parent.color, perfStudio.kit.onFill)
                                                }
                                            }
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "GPU #" + gCard.gpuId
                                                font: perfStudio.kit.strongFont; color: perfStudio.kit.text
                                            }
                                            BrutField {
                                                objectName: "perf-gpu-label-" + gCard.gpuId
                                                look: perfStudio.kit; width: 112; height: 28
                                                placeholderText: perfStudio.enabledGpuList.length > 1 ? ("Label (G" + gCard.gpuId + ")") : "Label (GPU)"
                                                maximumLength: 12
                                                text: gCard.gs.label
                                                onTextEdited: perfStudio.setGpuStyleField(gCard.gpuId, "label", text)
                                            }
                                            BrutCombo {
                                                objectName: "perf-gpu-mode-" + gCard.gpuId
                                                look: perfStudio.kit; width: 138; height: 28
                                                model: Model.meterModes
                                                currentIndex: Math.max(0, model.indexOf(gCard.gs.mode))
                                                Accessible.name: "GPU " + gCard.gpuId + " display style"
                                                onActivated: idx => perfStudio.setGpuStyleField(gCard.gpuId, "mode", model[idx])
                                            }
                                        }

                                        // Per-GPU Icon Picker
                                        Flow {
                                            width: parent.width; spacing: 6
                                            Text { text: "Icon:"; width: 46; height: 26; verticalAlignment: Text.AlignVCenter; font: perfStudio.kit.smallFont; color: perfStudio.kit.secondary }
                                            Raised {
                                                objectName: "perf-gpu-icon-" + gCard.gpuId + "-default"
                                                look: perfStudio.kit; height: 26; label: "Inherit"
                                                fill: gCard.gs.icon === "" ? perfStudio.kit.yellow : perfStudio.kit.face
                                                onClicked: perfStudio.setGpuStyleField(gCard.gpuId, "icon", "")
                                            }
                                            Repeater {
                                                model: Model.performanceIcons.gpu
                                                delegate: Raised {
                                                    required property var modelData
                                                    required property int index
                                                    objectName: "perf-gpu-icon-" + gCard.gpuId + "-" + index
                                                    look: perfStudio.kit; width: 30; height: 26
                                                    glyph: modelData.glyph; glyphSize: 12
                                                    fill: gCard.gs.icon === modelData.glyph ? perfStudio.kit.yellow : perfStudio.kit.face
                                                    ToolTip.visible: hovered; ToolTip.text: modelData.name
                                                    onClicked: perfStudio.setGpuStyleField(gCard.gpuId, "icon", modelData.glyph)
                                                }
                                            }
                                        }

                                        // Per-GPU Color Swatches
                                        Row {
                                            width: parent.width; height: 26; spacing: 6
                                            Text { text: "Color:"; width: 46; font: perfStudio.kit.smallFont; color: perfStudio.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                                            Raised {
                                                objectName: "perf-color-gpu" + gCard.gpuId + "-auto"
                                                look: perfStudio.kit; height: 24; label: "Auto"
                                                fill: gCard.gs.color === "" ? perfStudio.kit.yellow : perfStudio.kit.face
                                                onClicked: perfStudio.setGpuStyleField(gCard.gpuId, "color", "")
                                            }
                                            Repeater {
                                                model: ["accent", "teal", "sky", "green", "yellow", "orange", "coral", "pink", "purple"]
                                                delegate: AbstractButton {
                                                    id: gSw
                                                    required property string modelData
                                                    objectName: "perf-color-gpu" + gCard.gpuId + "-" + modelData
                                                    width: 22; height: 22; y: 2
                                                    onClicked: perfStudio.setGpuStyleField(gCard.gpuId, "color", modelData)
                                                    background: Rectangle {
                                                        radius: 5
                                                        color: Model.resolvedColor(Skin.current, gSw.modelData, gCard.defTone)
                                                        border.color: perfStudio.kit.ink
                                                        border.width: gCard.gs.color === gSw.modelData || gSw.hovered ? 3 : 1.5
                                                    }
                                                }
                                            }
                                        }

                                        // Optional Per-GPU VRAM Color Swatches when VRAM is enabled
                                        Row {
                                            visible: perfStudio.perfOpts.vram ?? false
                                            width: parent.width; height: 26; spacing: 6
                                            Text { text: "VRAM:"; width: 46; font: perfStudio.kit.smallFont; color: perfStudio.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                                            Raised {
                                                objectName: "perf-vram-color-gpu" + gCard.gpuId + "-auto"
                                                look: perfStudio.kit; height: 24; label: "Auto"
                                                fill: gCard.gs.vramColor === "" ? perfStudio.kit.yellow : perfStudio.kit.face
                                                onClicked: perfStudio.setGpuStyleField(gCard.gpuId, "vramColor", "")
                                            }
                                            Repeater {
                                                model: ["pink", "purple", "coral", "yellow", "sky", "teal", "green", "orange"]
                                                delegate: AbstractButton {
                                                    id: vSw
                                                    required property string modelData
                                                    objectName: "perf-vram-color-gpu" + gCard.gpuId + "-" + modelData
                                                    width: 22; height: 22; y: 2
                                                    onClicked: perfStudio.setGpuStyleField(gCard.gpuId, "vramColor", modelData)
                                                    background: Rectangle {
                                                        radius: 5
                                                        color: Model.resolvedColor(Skin.current, vSw.modelData, gCard.defVramTone)
                                                        border.color: perfStudio.kit.ink
                                                        border.width: gCard.gs.vramColor === vSw.modelData || vSw.hovered ? 3 : 1.5
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
