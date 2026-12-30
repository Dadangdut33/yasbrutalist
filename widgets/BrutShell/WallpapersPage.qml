pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import "../BrutKit"
import "../BrutSkin"
import "Model.js" as Model

// Dedicated Wallpapers settings page: shared or per-monitor folders, intervals,
// native transitions, customizable random transition pools, and Matugen link.
Column {
    id: page

    required property var win
    required property Look kit

    readonly property var wpConfig: Model.wallpaperSettings(win.draft)
    readonly property var monitors: {
        const names = []
        const screens = Qt.application.screens
        for (let i = 0; i < screens.length; ++i) {
            names.push({
                index: i,
                name: screens[i].name,
                size: screens[i].width + "×" + screens[i].height,
                connected: true
            })
        }
        for (const savedName of Object.keys(wpConfig.monitors)) {
            if (!names.some(n => n.name === savedName))
                names.push({ index: -1, name: savedName, size: "Disconnected", connected: false })
        }
        return names
    }

    spacing: 18

    function ensureWallpaper() {
        if (!win.draft.wallpaper) win.draft.wallpaper = Model.wallpaperSettings(win.draft)
        if (!win.draft.wallpaper.shared) win.draft.wallpaper.shared = Model.defaultWallpaperProfile()
        if (!win.draft.wallpaper.monitors) win.draft.wallpaper.monitors = {}
        return win.draft.wallpaper
    }

    function updateShared(patch) {
        const w = ensureWallpaper()
        w.shared = Object.assign({}, w.shared, patch)
        win.refresh()
    }

    function updateMonitor(screenName, patch) {
        const w = ensureWallpaper()
        const base = w.monitors[screenName] ?? Object.assign({ custom: false }, Model.copy(w.shared))
        w.monitors[screenName] = Object.assign({}, base, patch)
        win.refresh()
    }

    function setAllCustom(isCustom) {
        const w = ensureWallpaper()
        for (const m of monitors) {
            const base = w.monitors[m.name] ?? Object.assign({ custom: false }, Model.copy(w.shared))
            w.monitors[m.name] = Object.assign({}, base, { custom: isCustom })
        }
        win.refresh()
    }

    function togglePoolItem(currentPool, trId) {
        const list = Array.isArray(currentPool) ? currentPool.slice() : Model.allTransitionIds.slice()
        const idx = list.indexOf(trId)
        if (idx >= 0) {
            if (list.length <= 1) return list // Keep at least 1 transition selected
            list.splice(idx, 1)
        } else {
            list.push(trId)
        }
        return list
    }

    property string dialogTargetMonitor: ""
    FolderDialog {
        id: folderPicker
        title: "Choose wallpaper folder"
        onAccepted: {
            const folder = decodeURIComponent(selectedFolder.toString().replace("file:///", "")).replace(/\//g, "\\")
            if (page.dialogTargetMonitor === "__shared__") page.updateShared({ folder: folder })
            else if (page.dialogTargetMonitor) page.updateMonitor(page.dialogTargetMonitor, { folder: folder })
        }
    }

    component CardBox: Rectangle {
        id: box
        default property alias content: inner.data
        property string heading: ""
        width: page.width
        implicitHeight: inner.implicitHeight + 36
        color: page.kit.face
        border.width: 2
        border.color: page.kit.ink
        radius: 14
        Column {
            id: inner
            x: 20; y: 16
            width: parent.width - 40
            spacing: 14
            Text { visible: box.heading !== ""; text: box.heading; font: page.kit.titleFont; color: page.kit.text }
        }
    }

    component ProfileEditor: Column {
        id: ed
        required property var profile
        required property string scopeKey
        required property string monitorTarget
        signal patch(var changes)
        signal triggerNow()

        width: parent.width
        spacing: 14

        // Auto-change switch + Change now button
        Item {
            width: parent.width
            height: 36
            Row {
                spacing: 12
                anchors.verticalCenter: parent.verticalCenter
                BrutSwitch {
                    objectName: "wp-enable-" + ed.scopeKey
                    look: page.kit
                    anchors.verticalCenter: parent.verticalCenter
                    activeFocusOnTab: true
                    Accessible.name: "Enable wallpaper auto-change"
                    checked: !!ed.profile.enabled
                    Keys.onSpacePressed: clicked()
                    onClicked: ed.patch({ enabled: !checked })
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text { text: "Auto-change wallpaper"; font: page.kit.strongFont; color: page.kit.text }
                    Text {
                        text: ed.profile.enabled
                            ? "Changes every " + ed.profile.interval + " min"
                            : "Manual only — click Change now or enable timer"
                        font: page.kit.smallFont
                        color: page.kit.secondary
                    }
                }
            }
            Raised {
                objectName: "wp-now-" + ed.scopeKey
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                look: page.kit
                height: 34
                glyph: "\ue895"
                label: "Change now"
                fill: page.kit.green
                onClicked: ed.triggerNow()
            }
        }

        // Folder row
        Column {
            width: parent.width
            spacing: 6
            Text { text: "Wallpaper folder"; font: page.kit.smallFont; color: page.kit.secondary }
            Row {
                width: parent.width
                spacing: 8
                BrutField {
                    objectName: "wp-folder-" + ed.scopeKey
                    look: page.kit
                    width: parent.width - (ed.profile.folder ? 168 : 102)
                    placeholderText: "Default: Pictures folder"
                    Accessible.name: "Wallpaper folder path"
                    text: ed.profile.folder ?? ""
                    onTextEdited: ed.patch({ folder: text })
                }
                Raised {
                    look: page.kit
                    width: 94; height: 34
                    label: "Browse..."
                    fill: page.kit.accent
                    onClicked: {
                        page.dialogTargetMonitor = ed.monitorTarget
                        folderPicker.open()
                    }
                }
                Raised {
                    visible: !!(ed.profile.folder)
                    look: page.kit
                    width: 58; height: 34
                    label: "Clear"
                    fill: page.kit.paper
                    onClicked: ed.patch({ folder: "" })
                }
            }
        }

        // Interval row (presets + slider + numeric)
        Column {
            width: parent.width
            spacing: 8
            Row {
                width: parent.width; spacing: 10
                Text { width: 150; text: "Interval · minutes"; font: page.kit.strongFont; color: page.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
                BrutSlider {
                    objectName: "wp-interval-slider-" + ed.scopeKey
                    width: parent.width - 234
                    anchors.verticalCenter: parent.verticalCenter
                    look: page.kit
                    from: 1; to: 240; stepSize: 1
                    value: Math.min(240, ed.profile.interval ?? 15)
                    Accessible.name: "Wallpaper interval in minutes"
                    onMoved: ed.patch({ interval: Math.round(value) })
                }
                BrutField {
                    objectName: "wp-interval-" + ed.scopeKey
                    width: 64
                    horizontalAlignment: TextInput.AlignHCenter
                    leftPadding: 6; rightPadding: 6
                    look: page.kit
                    Accessible.name: "Interval minutes"
                    text: String(ed.profile.interval ?? 15)
                    validator: IntValidator { bottom: 1; top: 1440 }
                    onTextEdited: if (acceptableInput) ed.patch({ interval: Number(text) })
                    onEditingFinished: text = Qt.binding(() => String(ed.profile.interval ?? 15))
                }
            }
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: Model.intervalPresets
                    delegate: Raised {
                        required property int modelData
                        objectName: "wp-int-" + ed.scopeKey + "-" + modelData
                        look: page.kit
                        height: 28
                        label: modelData >= 60 ? (modelData / 60) + " h" : modelData + " min"
                        fill: (ed.profile.interval ?? 15) === modelData ? page.kit.yellow : page.kit.paper
                        onClicked: ed.patch({ interval: modelData })
                    }
                }
            }
        }

        // Transition selector
        Column {
            width: parent.width
            spacing: 8
            Text { text: "Transition effect"; font: page.kit.smallFont; color: page.kit.secondary }
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: Model.wallpaperTransitionChoices
                    delegate: Raised {
                        required property var modelData
                        objectName: "wp-tr-" + ed.scopeKey + "-" + (modelData.id || "none")
                        look: page.kit
                        height: 30
                        label: modelData.name
                        fill: ed.profile.transition === modelData.id
                            ? (modelData.id === "random" ? page.kit.pink : page.kit.yellow)
                            : page.kit.paper
                        onClicked: ed.patch({ transition: modelData.id })
                    }
                }
            }
        }

        // Random transition pool selector (visible when transition === "random")
        Rectangle {
            visible: ed.profile.transition === "random"
            width: parent.width
            height: poolCol.implicitHeight + 22
            radius: 10
            color: page.kit.inset
            border.width: 2
            border.color: page.kit.ink

            Column {
                id: poolCol
                x: 12; y: 11
                width: parent.width - 24
                spacing: 10

                Item {
                    width: parent.width
                    height: 28
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Random transition pool (" + (ed.profile.randomPool?.length ?? 0) + " / " + Model.allTransitionIds.length + " selected)"
                        font: page.kit.strongFont
                        color: page.kit.text
                    }
                    Row {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        Raised {
                            look: page.kit; height: 26
                            label: "All"
                            fill: page.kit.face
                            onClicked: ed.patch({ randomPool: Model.allTransitionIds.slice() })
                        }
                        Raised {
                            look: page.kit; height: 26
                            label: "Only 1"
                            fill: page.kit.face
                            onClicked: ed.patch({ randomPool: [Model.allTransitionIds[0]] })
                        }
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: Model.wallpaperTransitions
                        delegate: Raised {
                            required property var modelData
                            readonly property bool included: (ed.profile.randomPool ?? Model.allTransitionIds).includes(modelData.id)
                            objectName: "wp-pool-" + ed.scopeKey + "-" + modelData.id
                            look: page.kit
                            height: 28
                            glyph: included ? "\ue73e" : ""
                            label: modelData.name
                            fill: included ? page.kit.green : page.kit.face
                            onClicked: ed.patch({ randomPool: page.togglePoolItem(ed.profile.randomPool, modelData.id) })
                        }
                    }
                }
            }
        }

        // Transition duration
        Row {
            visible: ed.profile.transition !== ""
            width: parent.width; height: 34; spacing: 10
            Text { width: 150; text: "Transition duration · ms"; font: page.kit.strongFont; color: page.kit.secondary; anchors.verticalCenter: parent.verticalCenter }
            BrutSlider {
                width: parent.width - 234
                anchors.verticalCenter: parent.verticalCenter
                look: page.kit
                from: 0; to: 3000; stepSize: 50
                value: ed.profile.duration ?? 800
                Accessible.name: "Transition duration in milliseconds"
                onMoved: ed.patch({ duration: Math.round(value) })
            }
            BrutField {
                width: 64
                horizontalAlignment: TextInput.AlignHCenter
                leftPadding: 6; rightPadding: 6
                look: page.kit
                Accessible.name: "Transition duration ms"
                text: String(ed.profile.duration ?? 800)
                validator: IntValidator { bottom: 0; top: 3000 }
                onTextEdited: if (acceptableInput) ed.patch({ duration: Number(text) })
                onEditingFinished: text = Qt.binding(() => String(ed.profile.duration ?? 800))
            }
        }
    }

    // 1. Shared wallpaper settings card
    CardBox {
        heading: "Shared wallpaper settings"
        Row {
            width: parent.width; spacing: 12
            BrutSwitch {
                objectName: "wp-shortcut-effects"
                look: page.kit; checked: page.wpConfig.shortcutEffects
                Accessible.name: "Use profile transitions for the Next wallpaper shortcut"
                onClicked: {
                    page.ensureWallpaper().shortcutEffects = !checked
                    page.win.refresh()
                }
            }
            Text {
                width: parent.width - 64; wrapMode: Text.Wrap
                font: page.kit.strongFont; color: page.kit.text
                text: "Use profile effects for the Next wallpaper shortcut"
            }
        }
        Text {
            width: parent.width; wrapMode: Text.Wrap
            font: page.kit.smallFont; color: page.kit.secondary
            text: "Uses the transition and duration for the target monitor. Turn off for a direct Windows change."
        }
        Text {
            width: parent.width
            text: "Used by all monitors set to Follow shared below. Monitors switched to Custom use their own folder, interval and transitions."
            font: page.kit.smallFont
            color: page.kit.secondary
            wrapMode: Text.WordWrap
        }
        ProfileEditor {
            profile: page.wpConfig.shared
            scopeKey: "shared"
            monitorTarget: "__shared__"
            onPatch: changes => page.updateShared(changes)
            onTriggerNow: Shell.wallpapers.nextShared(page.wpConfig.shared)
        }

        // Per-monitor randomization options when monitors share this profile
        Rectangle {
            width: parent.width
            height: multiCol.implicitHeight + 22
            radius: 10
            color: page.kit.inset
            border.width: 2
            border.color: page.kit.ink

            Column {
                id: multiCol
                x: 12; y: 11
                width: parent.width - 24
                spacing: 10

                Text {
                    text: "Multi-monitor shared randomization"
                    font: page.kit.strongFont
                    color: page.kit.text
                }

                Item {
                    width: parent.width
                    height: 36
                    Column {
                        width: parent.width - 64
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Text { text: "Different random wallpaper on each monitor"; font: page.kit.strongFont; color: page.kit.text }
                        Text {
                            text: "Each Follow shared monitor picks a different image from the shared folder."
                            font: page.kit.smallFont; color: page.kit.secondary; elide: Text.ElideRight; width: parent.width
                        }
                    }
                    BrutSwitch {
                        objectName: "wp-shared-diff-img"
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: page.kit
                        activeFocusOnTab: true
                        Accessible.name: "Different random wallpaper on each monitor"
                        checked: !!page.wpConfig.shared.differentImagePerMonitor
                        Keys.onSpacePressed: clicked()
                        onClicked: page.updateShared({ differentImagePerMonitor: !checked })
                    }
                }

                Item {
                    width: parent.width
                    height: 36
                    opacity: page.wpConfig.shared.transition === "random" ? 1 : 0.55
                    Column {
                        width: parent.width - 64
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Text { text: "Different random transition on each monitor"; font: page.kit.strongFont; color: page.kit.text }
                        Text {
                            text: page.wpConfig.shared.transition === "random"
                                ? "Each Follow shared monitor plays its own random effect from the pool."
                                : "Select Random transition above to vary effects per monitor."
                            font: page.kit.smallFont; color: page.kit.secondary; elide: Text.ElideRight; width: parent.width
                        }
                    }
                    BrutSwitch {
                        objectName: "wp-shared-diff-tr"
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: page.kit
                        enabled: page.wpConfig.shared.transition === "random"
                        activeFocusOnTab: true
                        Accessible.name: "Different random transition on each monitor"
                        checked: !!page.wpConfig.shared.differentTransitionPerMonitor
                        Keys.onSpacePressed: clicked()
                        onClicked: page.updateShared({ differentTransitionPerMonitor: !checked })
                    }
                }
            }
        }

        Text {
            visible: Shell.wallpapers.status !== ""
            width: parent.width
            text: Shell.wallpapers.status
            font: page.kit.smallFont
            color: page.kit.secondary
        }
    }

    // 2. Per-monitor configuration
    CardBox {
        Item {
            width: parent.width
            height: 32
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Monitor assignments (" + page.monitors.length + ")"
                font: page.kit.titleFont
                color: page.kit.text
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                Raised {
                    objectName: "wp-all-shared"
                    look: page.kit; height: 30
                    label: "All follow shared"
                    fill: page.kit.paper
                    onClicked: page.setAllCustom(false)
                }
                Raised {
                    objectName: "wp-all-custom"
                    look: page.kit; height: 30
                    label: "Separate per monitor"
                    fill: page.kit.accent
                    onClicked: page.setAllCustom(true)
                }
            }
        }

        Text {
            width: parent.width
            text: "Choose whether each display shares the common wallpaper folder, interval and transitions, or runs its own independent schedule."
            font: page.kit.smallFont
            color: page.kit.secondary
            wrapMode: Text.WordWrap
        }

        Repeater {
            model: page.monitors
            delegate: Rectangle {
                id: monCard
                required property var modelData
                required property int index
                readonly property var monEntry: page.wpConfig.monitors[modelData.name]
                readonly property bool isCustom: !!monEntry?.custom
                readonly property var activeProfile: isCustom ? monEntry : page.wpConfig.shared

                width: parent.width
                height: monInner.implicitHeight + 28
                radius: 12
                color: isCustom ? page.kit.paper : page.kit.inset
                border.width: 2
                border.color: page.kit.ink

                Column {
                    id: monInner
                    x: 16; y: 14
                    width: parent.width - 32
                    spacing: 12

                    Item {
                        width: parent.width
                        height: 38
                        Row {
                            spacing: 10
                            anchors.verticalCenter: parent.verticalCenter
                            Rectangle {
                                width: 34; height: 34; radius: 8
                                color: monCard.isCustom ? page.kit.yellow : page.kit.accent
                                border.width: 2; border.color: page.kit.ink
                                Text {
                                    anchors.centerIn: parent
                                    text: monCard.modelData.index >= 0 ? String(monCard.modelData.index + 1) : "?"
                                    font: page.kit.strongFont
                                    color: page.kit.onFill
                                }
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                Text {
                                    text: monCard.modelData.name || ("Display " + (monCard.index + 1))
                                    font: page.kit.strongFont
                                    color: page.kit.text
                                }
                                Text {
                                    text: monCard.modelData.size + "   ·   "
                                        + (monCard.isCustom
                                            ? ("Custom · " + (monCard.activeProfile.folder || "Pictures") + " · " + monCard.activeProfile.interval + " min")
                                            : "Following shared settings")
                                    font: page.kit.smallFont
                                    color: page.kit.secondary
                                    elide: Text.ElideMiddle
                                    width: Math.max(120, monInner.width - 320)
                                }
                            }
                        }

                        Row {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 6
                            Raised {
                                objectName: "wp-mon-shared-" + monCard.index
                                look: page.kit; height: 30
                                label: "Follow shared"
                                fill: !monCard.isCustom ? page.kit.yellow : page.kit.face
                                onClicked: page.updateMonitor(monCard.modelData.name, { custom: false })
                            }
                            Raised {
                                objectName: "wp-mon-custom-" + monCard.index
                                look: page.kit; height: 30
                                label: "Custom"
                                fill: monCard.isCustom ? page.kit.yellow : page.kit.face
                                onClicked: page.updateMonitor(monCard.modelData.name, { custom: true })
                            }
                        }
                    }

                    Rectangle {
                        visible: monCard.isCustom
                        width: parent.width; height: 2
                        color: page.kit.ink; opacity: 0.14
                    }

                    ProfileEditor {
                        visible: monCard.isCustom
                        profile: monCard.activeProfile
                        scopeKey: "mon-" + monCard.index
                        monitorTarget: monCard.modelData.name
                        onPatch: changes => page.updateMonitor(monCard.modelData.name, Object.assign({ custom: true }, changes))
                        onTriggerNow: Shell.wallpapers.nextForMonitor(monCard.modelData.name, monCard.activeProfile)
                    }
                }
            }
        }
    }

    // 3. Matugen integration shortcut
    CardBox {
        heading: "Automatic theme colors (Matugen)"
        Item {
            width: parent.width
            height: 38
            Column {
                width: parent.width - 240
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text { text: "Sync shell colors when wallpaper changes"; font: page.kit.strongFont; color: page.kit.text }
                Text {
                    text: "Runs matugen on " + (Model.matugenSettings(win.draft).monitor === "primary" ? "the primary display" : Model.matugenSettings(win.draft).monitor)
                        + "'s wallpaper and applies the generated palette automatically."
                    font: page.kit.smallFont; color: page.kit.secondary; wrapMode: Text.WordWrap; width: parent.width
                }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 12
                BrutSwitch {
                    objectName: "wp-matugen-toggle"
                    look: page.kit
                    anchors.verticalCenter: parent.verticalCenter
                    activeFocusOnTab: true
                    Accessible.name: "Auto-theme from wallpaper with Matugen"
                    checked: Model.matugenSettings(win.draft).enabled
                    Keys.onSpacePressed: clicked()
                    onClicked: {
                        const cur = Model.matugenSettings(win.draft)
                        win.setValue(win.draft, "matugen", Object.assign({}, cur, { enabled: !cur.enabled }))
                    }
                }
                Raised {
                    look: page.kit; height: 34
                    label: "Matugen options"
                    fill: page.kit.purple
                    onClicked: win.page = 4
                }
            }
        }
    }
}
