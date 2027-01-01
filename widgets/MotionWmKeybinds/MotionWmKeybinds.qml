pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"
import "MotionKeybinds.js" as MotionKB

// Neo-brutalist MotionWM Keybind Helper widget.
// Reads %APPDATA%\MotionWM\config.toml (or a custom configPath), detects Niri vs Hyprland style,
// merges built-in defaults with [bindings], [niri.bindings], [hyprland.bindings], "unbind", and [modes.*],
// and presents a searchable, categorized keycap cheat sheet inside a MotionPopup.
Item {
    id: root

    component Settings: QtObject {
        required property Theme theme

        property string configPath: ""
        property bool showLabel: false
        property bool showDefaults: true
        property bool hideIfOffline: false
        property int iconSize: 16
        property color textColor: theme.colors.text
        property font font
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: root.theme
    }
    readonly property Look look: Look {
        theme: root.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    readonly property bool vertical: bar.vertical
    readonly property bool popupOpen: popup.visible
    readonly property bool wmOnline: Shell.motionWm.online
    readonly property bool shown: !settings.hideIfOffline || wmOnline

    property string resolvedPath: ""
    property bool configFound: false
    property string activeStyle: "hyprland"
    property var allEntries: []
    property var unboundKeys: []
    property int customCount: 0
    property string activeCategory: "All"
    property string searchQuery: ""

    readonly property var categories: {
        const list = ["All"]
        if (customCount > 0) list.push("Custom")
        const order = ["Navigation", "Workspaces", "Windows", "Layouts", "System", "Modes"]
        for (const c of order) {
            if (allEntries.some(e => e.category === c)) list.push(c)
        }
        return list
    }

    readonly property var filteredEntries: {
        const q = searchQuery.trim().toLowerCase()
        return (allEntries || []).filter(e => {
            if (activeCategory === "Custom" && e.source === "default") return false
            if (activeCategory !== "All" && activeCategory !== "Custom" && e.category !== activeCategory) return false
            if (!q) return true
            return String(e.combo || "").toLowerCase().includes(q)
                || String(e.label || "").toLowerCase().includes(q)
                || String(e.command || "").toLowerCase().includes(q)
                || String(e.category || "").toLowerCase().includes(q)
                || String(e.mode || "").toLowerCase().includes(q)
        })
    }

    function resolveConfigPath() {
        const custom = String(settings.configPath || "").trim()
        if (custom) return custom
        const dir = Environment.value("APPDATA")
        return dir ? (dir + "\\MotionWM\\config.toml") : ""
    }

    function loadKeybinds(overrideToml) {
        let raw = ""
        if (typeof overrideToml === "string") {
            raw = overrideToml
            configFound = true
        } else {
            const p = resolveConfigPath()
            resolvedPath = p
            const resolved = p ? FileStore.resolve(p) : ""
            configFound = !!(resolved && FileStore.exists(resolved))
            raw = configFound ? String(FileStore.read(resolved) || "") : ""
        }
        const parsed = MotionKB.parseConfig(raw, settings.showDefaults)
        activeStyle = parsed.style
        allEntries = parsed.entries
        unboundKeys = parsed.unbound
        customCount = parsed.customCount
        if (activeCategory !== "All" && !categories.includes(activeCategory)) {
            activeCategory = "All"
        }
    }

    function placePopup() {
        Shell.placePopup(popup, root, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        loadKeybinds()
        placePopup()
        popup.open()
        Qt.callLater(() => {
            if (popup.visible) {
                root.placePopup()
                searchField.forceActiveFocus()
            }
        })
    }

    Component.onCompleted: loadKeybinds()
    Component.onDestruction: popup.hide()

    Connections {
        target: root.settings
        function onShowDefaultsChanged() { root.loadKeybinds() }
        function onConfigPathChanged() { root.loadKeybinds() }
    }

    implicitWidth: shown ? barRow.implicitWidth : 0
    implicitHeight: shown ? Math.max(settings.iconSize + 4, barRow.implicitHeight) : 0
    visible: shown
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("MotionWM keybinds (%1)").arg(activeStyle)
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    Row {
        id: barRow
        anchors.centerIn: parent
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "\ue765"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }

        Text {
            visible: root.settings.showLabel && !root.vertical
            anchors.verticalCenter: parent.verticalCenter
            text: qsTr("Keys")
            textFormat: Text.PlainText
            font: root.settings.font.family ? root.settings.font : root.theme.bar.font
            color: root.settings.textColor
        }
    }

    MouseArea {
        objectName: "motionwm-kb-hit"
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) root.loadKeybinds()
            else root.togglePopup()
        }
    }

    MotionPopup {
        id: popup
        objectName: "motionwm-keybinds-popup"
        title: qsTr("MotionWM keybinds")
        width: card.width + (Skin.popupConnected ? 0 : root.look.shadow)
        height: card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow)
        anchor: root
        theme: root.theme
        font: root.theme.popup.font
        backdropItem: card.backdropTarget
        onHeightChanged: if (visible) root.placePopup()
        onVisibleChanged: {
            if (!visible) {
                reveal = 0
                root.searchQuery = ""
            } else {
                Qt.callLater(root.placePopup)
            }
        }

        Card {
            id: card
            look: root.look
            width: 500
            attachEdge: root.bar.edge
            spacing: 10

            // Header
            RowLayout {
                width: parent.width - 3
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 36; Layout.preferredHeight: 36
                    radius: 9
                    color: root.look.yellow
                    border.width: 2; border.color: root.look.ink
                    Text {
                        anchors.centerIn: parent
                        text: "\ue765"
                        font.family: root.look.iconFont.family; font.pixelSize: 17
                        color: Skin.chipText(root.look.yellow)
                    }
                }

                Column {
                    Layout.fillWidth: true
                    spacing: 1
                    Row {
                        spacing: 6
                        Text {
                            text: qsTr("MotionWM Keybinds")
                            font: root.look.titleFont
                            color: root.look.text
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Tag {
                            objectName: "motionwm-kb-style-tag"
                            look: root.look
                            fill: root.activeStyle === "niri" ? root.look.teal : root.look.purple
                            label: root.activeStyle === "niri" ? "Niri" : "Hyprland"
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Tag {
                            visible: root.customCount > 0
                            look: root.look
                            fill: root.look.yellow
                            label: root.customCount + " custom"
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: root.configFound
                            ? (root.filteredEntries.length + " shortcuts · Loaded from config.toml"
                                + (root.unboundKeys.length > 0 ? (" · " + root.unboundKeys.length + " unbound") : ""))
                            : "Default shortcuts (config.toml not found)"
                        font: root.look.smallFont
                        color: root.look.secondary
                    }
                }

                Raised {
                    objectName: "motionwm-kb-reload"
                    look: root.look; height: 30; width: 32
                    glyph: "\ue72c"; fill: root.look.paper
                    Accessible.name: "Reload MotionWM config"
                    onClicked: root.loadKeybinds()
                }
                Raised {
                    objectName: "motionwm-kb-open-config"
                    visible: root.resolvedPath !== ""
                    look: root.look; height: 30
                    glyph: "\ue70f"; label: "Config"
                    fill: root.look.face
                    Accessible.name: "Open MotionWM config.toml"
                    onClicked: Shell.openLocalPath(root.resolvedPath)
                }
            }

            // Search bar
            BrutField {
                id: searchField
                objectName: "motionwm-kb-search"
                width: parent.width - 3
                look: root.look
                placeholderText: qsTr("Search keys, actions, or commands (e.g. overview, float, Win+Z)…")
                text: root.searchQuery
                onTextEdited: root.searchQuery = text
                Keys.onEscapePressed: {
                    if (text !== "") { text = ""; root.searchQuery = "" }
                    else popup.close()
                }
            }

            // Category filter pills
            Flow {
                width: parent.width - 3
                spacing: 6
                Repeater {
                    model: root.categories
                    delegate: Raised {
                        required property string modelData
                        objectName: "motionwm-kb-cat-" + modelData.toLowerCase()
                        look: root.look; height: 26
                        label: modelData
                        fill: root.activeCategory === modelData ? root.look.yellow : root.look.paper
                        onClicked: root.activeCategory = modelData
                    }
                }
            }

            // Scrollable keybind list
            Flickable {
                id: listFlick
                width: parent.width - 3
                height: Math.min(340, Math.max(120, listCol.implicitHeight + 4))
                contentHeight: listCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: BrutScrollBar { look: root.look }

                Column {
                    id: listCol
                    width: listFlick.width - (listFlick.contentHeight > listFlick.height + 1 ? 14 : 0)
                    spacing: 6

                    Repeater {
                        model: root.filteredEntries
                        delegate: Rectangle {
                            id: kbRow
                            required property var modelData
                            required property int index
                            objectName: "motionwm-kb-row-" + index
                            width: listCol.width
                            height: Math.max(40, rowContent.implicitHeight + 14)
                            radius: 8
                            color: kbRow.modelData.source !== "default" ? root.look.face : root.look.inset
                            border.width: kbRow.modelData.source !== "default" ? 2 : 1.5
                            border.color: root.look.ink

                            RowLayout {
                                id: rowContent
                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 10 }
                                spacing: 10

                                // Action description + optional command/mode tag
                                Column {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Row {
                                        width: parent.width
                                        spacing: 6
                                        Text {
                                            width: Math.min(implicitWidth, parent.width - (kbRow.modelData.source !== "default" ? 64 : 0))
                                            elide: Text.ElideRight
                                            text: kbRow.modelData.label
                                            font: root.look.strongFont
                                            color: root.look.text
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Rectangle {
                                            visible: kbRow.modelData.source !== "default"
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: srcLbl.implicitWidth + 10; height: 18; radius: 5
                                            color: kbRow.modelData.source === "mode" ? root.look.purple : root.look.yellow
                                            border.width: 1.5; border.color: root.look.ink
                                            Text {
                                                id: srcLbl
                                                anchors.centerIn: parent
                                                text: kbRow.modelData.source === "mode" ? ("Mode: " + kbRow.modelData.mode) : "Custom"
                                                font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black
                                                color: Skin.chipText(parent.color)
                                            }
                                        }
                                    }
                                    Text {
                                        visible: kbRow.modelData.command !== ""
                                        width: parent.width; elide: Text.ElideRight
                                        text: kbRow.modelData.category + " · " + kbRow.modelData.command
                                        font.family: "Cascadia Mono"; font.pixelSize: 10
                                        color: root.look.secondary
                                    }
                                }

                                // Crisp neo-brutalist keycap chips
                                Row {
                                    Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                    spacing: 4
                                    Repeater {
                                        model: kbRow.modelData.keycaps ?? []
                                        delegate: Item {
                                            id: capWrap
                                            required property string modelData
                                            width: capBox.width + 2
                                            height: capBox.height + 2
                                            Rectangle {
                                                x: 2; y: 2; width: capBox.width; height: capBox.height
                                                radius: 5; color: root.look.ink
                                            }
                                            Rectangle {
                                                id: capBox
                                                width: Math.max(24, capText.implicitWidth + 12)
                                                height: 24
                                                radius: 5
                                                color: kbRow.modelData.source !== "default" ? root.look.yellow : root.look.paper
                                                border.width: 1.5; border.color: root.look.ink
                                                Text {
                                                    id: capText
                                                    anchors.centerIn: parent
                                                    text: capWrap.modelData
                                                    textFormat: Text.PlainText
                                                    font.family: "Cascadia Mono"; font.pixelSize: 11; font.weight: Font.Black
                                                    color: Skin.chipText(capBox.color)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: root.filteredEntries.length === 0
                        width: listCol.width
                        horizontalAlignment: Text.AlignHCenter
                        padding: 20
                        text: root.searchQuery
                            ? qsTr("No shortcuts match \"%1\"").arg(root.searchQuery)
                            : qsTr("No custom bindings in config.toml yet. Enable 'Show built-in defaults' to view all shortcuts.")
                        wrapMode: Text.WordWrap
                        font: root.look.smallFont
                        color: root.look.secondary
                    }
                }
            }

            // Footer tip
            Text {
                width: parent.width - 3
                wrapMode: Text.WordWrap
                text: "Tip: Uses Left Win (Right Win stays native Windows). Press Alt+Shift+O to reload config.toml."
                font.family: "Segoe UI"; font.pixelSize: 10
                color: root.look.secondary
            }
        }
    }
}
