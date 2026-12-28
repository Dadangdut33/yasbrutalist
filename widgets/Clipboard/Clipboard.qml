pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"
import "."

// Neo-brutalist rich clipboard history widget with live multi-type capture (text, images, colors,
// links, code, emoji, files), category filtering, pinning, 1-click copy, and Clipboard+ Workspace launch.
Item {
    id: root

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Look look: Look {
        theme: root.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    readonly property QtObject settings: QtObject {
        property int maxItems: 50
        property bool showCount: true
        property bool autoCapture: true
        property string openMode: "popup" // "popup" or "workspace"
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.onFill
    }

    property string query: ""
    property string category: "all"
    property string copiedUid: ""

    readonly property var filtered: ClipboardStore.entries.filter(e => {
        if (category !== "all" && (e.type || "text") !== category) return false
        const q = query.trim().toLowerCase()
        if (!q) return true
        const hay = ((e.text || "") + " " + (e.type || "") + " " + (e.colorHex || "") + " " + ((e.files || []).join(" "))).toLowerCase()
        return hay.includes(q)
    })

    function fileUrl(p) {
        if (!p) return ""
        const clean = String(p).replace(/\\/g, "/")
        return clean.startsWith("file:///") ? clean : ("file:///" + clean)
    }

    readonly property bool popupOpen: popup.visible

    function placePopup() {
        Shell.placePopup(popup, root, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        captureOnce()
        query = ""
        placePopup()
        popup.open()
        Qt.callLater(() => { if (popup.visible) root.placePopup() })
    }

    function activatePrimary() {
        if (settings.openMode === "workspace") {
            if (popup.visible) popup.close()
            Shell.openClipboardPlus(bar.screenName)
        } else {
            togglePopup()
        }
    }

    function captureOnce() {
        if (ClipboardStore.paused) return
        ClipboardStore.pollWindowsClipboard()
        probe.text = ""
        probe.paste()
        if (probe.text && probe.text.length <= 100000) ClipboardStore.record(probe.text)
        probe.text = ""
    }

    function recordText(text) {
        return ClipboardStore.record(text)
    }

    function copyEntry(entry) {
        if (!entry) return
        copiedUid = entry.uid || ""
        copiedReset.restart()
        if (entry.type === "image" || entry.type === "files") {
            ClipboardStore.copyEntry(entry)
        } else {
            ClipboardStore.lastSeen = entry.text || ""
            probe.text = entry.text || ""
            probe.selectAll()
            probe.copy()
            ClipboardStore.copyEntry(entry)
        }
    }

    Component.onCompleted: {
        ClipboardStore.applyConfig(Shell.liveClipboard)
        ClipboardStore.claimPoller(root)
    }
    Connections {
        target: Shell
        function onLiveClipboardChanged() { ClipboardStore.applyConfig(Shell.liveClipboard) }
    }
    Component.onDestruction: {
        ClipboardStore.releasePoller(root)
        popup.hide()
    }

    TextEdit {
        id: probe
        visible: false
        width: 0; height: 0
    }

    Timer {
        id: copiedReset
        interval: 1200
        onTriggered: root.copiedUid = ""
    }

    implicitWidth: barContent.implicitWidth
    implicitHeight: barContent.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Clipboard (" + ClipboardStore.count + " items)"
    Accessible.onPressAction: activatePrimary()
    Keys.onReturnPressed: activatePrimary()
    Keys.onSpacePressed: activatePrimary()

    GridLayout {
        id: barContent
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : 2
        rowSpacing: 2
        columnSpacing: 5
        Text {
            Layout.alignment: Qt.AlignCenter
            text: "\ue77f"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }
        Text {
            Layout.alignment: Qt.AlignCenter
            visible: root.settings.showCount && ClipboardStore.count > 0
            text: ClipboardStore.formatBadgeCount(ClipboardStore.count)
            font: root.theme.bar.font
            color: root.settings.textColor
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton || mouse.button === Qt.RightButton) {
                if (popup.visible) popup.close()
                Shell.openClipboardPlus(root.bar.screenName)
            } else {
                root.activatePrimary()
            }
        }
    }

    Connections {
        target: root.Window.window
        function onVisibleChanged() { if (!root.Window.window?.visible) popup.hide() }
        function onXChanged() { if (popup.visible) root.placePopup() }
        function onYChanged() { if (popup.visible) root.placePopup() }
    }

    BackdropPopup {
        id: popup
        objectName: "clipboard-popup"
        property real reveal: 0
        readonly property real maxH: Math.max(320, (root.Screen?.desktopAvailableHeight ?? 800) - 24)
        title: "Clipboard"
        width: 416 + (Skin.popupConnected ? 0 : root.look.shadow)
        height: Math.min(card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow), maxH)
        anchor: root
        theme: root.theme
        font: root.look.strongFont
        backdropItem: surface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: Motion.ms(140); easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: Motion.ms(100); easing.type: Easing.InCubic }
        onHeightChanged: if (visible) root.placePopup()
        onVisibleChanged: {
            if (!visible) reveal = 0
            else Qt.callLater(root.placePopup)
        }

        Item {
            id: surface
            anchors.fill: parent
            opacity: popup.reveal
            transform: Translate {
                x: root.bar.edge === "left" ? (1 - popup.reveal) * -12 : root.bar.edge === "right" ? (1 - popup.reveal) * 12 : 0
                y: root.bar.edge === "top" ? (1 - popup.reveal) * -12 : root.bar.edge === "bottom" ? (1 - popup.reveal) * 12 : 0
            }

            Card {
                id: card
                width: 416
                height: implicitHeight
                look: root.look
                attachEdge: root.bar.edge
                spacing: 10

                // Header row
                Item {
                    width: parent.width
                    height: 32
                    Row {
                        spacing: 8
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: "Clipboard"; font: root.look.titleFont; color: root.look.text; anchors.verticalCenter: parent.verticalCenter }
                        Tag { look: root.look; label: String(ClipboardStore.count); fill: root.look.sky ?? root.look.accent }
                    }
                    Row {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        Raised {
                            objectName: "clip-open-plus"
                            look: root.look
                            height: 28
                            glyph: "\ue740"
                            label: "Clip+"
                            fill: root.look.accent
                            onClicked: { popup.close(); Shell.openClipboardPlus(root.bar.screenName) }
                        }
                        Raised {
                            objectName: "clip-clear"
                            look: root.look
                            height: 28
                            label: "Clear"
                            fill: root.look.coral
                            enabled: ClipboardStore.entries.some(e => !e.pinned)
                            onClicked: ClipboardStore.clearUnpinned()
                        }
                    }
                }

                // Category filter row
                Flow {
                    width: parent.width
                    spacing: 5
                    Repeater {
                        model: ClipboardStore.categories
                        delegate: Raised {
                            required property var modelData
                            readonly property int cnt: ClipboardStore.countsByType[modelData.id] ?? 0
                            readonly property bool active: root.category === modelData.id
                            objectName: "clip-cat-" + modelData.id
                            look: root.look
                            height: 26
                            glyph: modelData.icon
                            glyphSize: 11
                            label: cnt > 0 && modelData.id !== "all" ? (modelData.label + " " + cnt) : modelData.label
                            fill: active ? root.look.yellow : root.look.face
                            onClicked: root.category = modelData.id
                        }
                    }
                }

                BrutField {
                    objectName: "clip-search"
                    width: parent.width
                    look: root.look
                    placeholderText: "Search clipboard history..."
                    text: root.query
                    onTextEdited: root.query = text
                }

                Flickable {
                    id: clipListScroll
                    width: parent.width
                    height: Math.min(360, Math.max(92, listCol.implicitHeight + 4))
                    contentWidth: width
                    contentHeight: listCol.implicitHeight + 4
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: BrutScrollBar { look: root.look }
                    SmoothWheel { flickable: clipListScroll; step: 92 }

                    Column {
                        id: listCol
                        width: parent.width
                        spacing: 8

                        Text {
                            visible: root.filtered.length === 0
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            topPadding: 24
                            text: ClipboardStore.count === 0
                                ? "Copy text, images, colors, links, code or files."
                                : "No matching clipboard entries."
                            font: root.look.smallFont
                            color: root.look.secondary
                        }

                        Repeater {
                            model: root.filtered
                            delegate: Rectangle {
                                id: row
                                required property var modelData
                                readonly property var meta: ClipboardStore.categoryMeta(modelData.type || "text")
                                readonly property bool copied: root.copiedUid === modelData.uid
                                width: listCol.width
                                height: Math.max(58, rowInner.implicitHeight + 18)
                                radius: 10
                                color: copied ? root.look.green : (rowArea.containsMouse ? root.look.highlight : (modelData.pinned ? root.look.face : root.look.inset))
                                border.width: 2
                                border.color: root.look.ink
                                Behavior on color { enabled: Motion.speed > 0; ColorAnimation { duration: Motion.ms(90) } }

                                MouseArea {
                                    id: rowArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.copyEntry(row.modelData)
                                }

                                Column {
                                    id: rowInner
                                    x: 10; y: 9
                                    width: parent.width - 84
                                    spacing: 5

                                    // Category pill + timestamp header
                                    Row {
                                        spacing: 6
                                        Text {
                                            text: row.meta.icon
                                            font.family: root.look.iconFont.family; font.pixelSize: 12
                                            color: row.copied ? root.look.onFill : root.look.secondary
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                        Text {
                                            text: row.copied ? "Copied to clipboard!"
                                                : row.meta.label + (row.modelData.pinned ? " · Pinned" : "") + " · " + Qt.formatTime(new Date(row.modelData.created), "HH:mm")
                                            font: root.look.smallFont
                                            color: row.copied ? root.look.onFill : root.look.secondary
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    // Image thumbnail
                                    Rectangle {
                                        visible: row.modelData.type === "image" && !!row.modelData.imagePath
                                        width: parent.width; height: 82; radius: 7
                                        color: root.look.paper
                                        border.width: 1; border.color: root.look.ink
                                        clip: true
                                        Image {
                                            anchors { fill: parent; margins: 4 }
                                            source: row.modelData.type === "image" ? root.fileUrl(row.modelData.imagePath) : ""
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                            cache: false
                                        }
                                    }

                                    // Color swatch preview
                                    Row {
                                        visible: row.modelData.type === "color" && !!row.modelData.colorHex
                                        spacing: 8
                                        Rectangle {
                                            width: 44; height: 24; radius: 6
                                            color: row.modelData.colorHex || root.look.accent
                                            border.width: 2; border.color: root.look.ink
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: row.modelData.text
                                            font.family: "Cascadia Mono"; font.pixelSize: 12; font.bold: true
                                            color: row.copied ? root.look.onFill : root.look.text
                                        }
                                    }

                                    // Link preview + quick open
                                    Row {
                                        visible: row.modelData.type === "link"
                                        width: parent.width; spacing: 6
                                        Text {
                                            width: parent.width - openLinkBtn.width - 6
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: row.modelData.text
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            font: root.look.strongFont
                                            color: row.copied ? root.look.onFill : root.look.text
                                        }
                                        Raised {
                                            id: openLinkBtn
                                            look: root.look; height: 24
                                            label: "Open"
                                            fill: root.look.sky
                                            onClicked: ClipboardStore.openTarget(row.modelData.text)
                                        }
                                    }

                                    // Text / Code / Emoji / Files snippet
                                    Text {
                                        visible: !["image", "color", "link"].includes(row.modelData.type || "text")
                                        width: parent.width
                                        text: row.modelData.type === "files"
                                            ? ((row.modelData.files ?? []).slice(0, 2).map(f => String(f).split(/[\\/]/).pop()).join(", ") || row.modelData.text)
                                            : row.modelData.text.replace(/\r?\n/g, " ↵ ")
                                        textFormat: Text.PlainText
                                        wrapMode: Text.WrapAnywhere
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                        font.family: row.modelData.type === "code" ? "Cascadia Mono" : root.look.strongFont.family
                                        font.pixelSize: row.modelData.type === "code" ? 11 : 13
                                        font.weight: row.modelData.type === "code" ? Font.Medium : Font.Bold
                                        color: row.copied ? root.look.onFill : root.look.text
                                    }
                                }

                                Row {
                                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                    spacing: 5
                                    Raised {
                                        look: root.look
                                        width: 28; height: 28
                                        glyph: "\ue718"
                                        fill: row.modelData.pinned ? root.look.yellow : root.look.face
                                        Accessible.name: row.modelData.pinned ? "Unpin entry" : "Pin entry"
                                        onClicked: ClipboardStore.togglePin(row.modelData.uid)
                                    }
                                    Raised {
                                        look: root.look
                                        width: 28; height: 28
                                        label: "×"
                                        fill: root.look.coral
                                        Accessible.name: "Delete entry"
                                        onClicked: ClipboardStore.remove(row.modelData.uid)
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
