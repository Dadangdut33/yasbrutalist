pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"

// Neo-brutalist Windows Recycle Bin bar widget with safe 2-step empty confirmation.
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
        property bool showCount: true
        property bool showSize: false
        property string showRule: "always" // "always" | "either" | "both" | "items" | "size"
        property int minItems: 1
        property int minSizeMB: 100
        property bool hideWhenEmpty: false // legacy compatibility
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.onFill
    }

    property bool confirmEmpty: false

    RecycleBin { id: bin }

    readonly property bool isEmpty: (bin.itemCount ?? 0) === 0
    readonly property string effectiveRule: settings.showRule && settings.showRule !== "always"
        ? settings.showRule
        : (settings.hideWhenEmpty ? "items" : "always")
    readonly property bool meetsItems: (bin.itemCount ?? 0) >= Math.max(0, settings.minItems)
    readonly property bool meetsSize: (bin.sizeBytes ?? 0) >= Math.max(0, settings.minSizeMB) * 1048576
    readonly property bool shown: {
        switch (effectiveRule) {
        case "either": return meetsItems || meetsSize
        case "both": return meetsItems && meetsSize
        case "items": return meetsItems
        case "size": return meetsSize
        default: return true
        }
    }

    function formatSize(bytes) {
        const units = ["B", "KB", "MB", "GB", "TB"]
        let value = Math.max(0, Number(bytes) || 0)
        let i = 0
        while (i < units.length - 1 && value >= 1024) { value /= 1024; ++i }
        return (i === 0 || value >= 100 ? value.toFixed(0) : value.toFixed(1)) + " " + units[i]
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
        confirmEmpty = false
        placePopup()
        popup.open()
        Qt.callLater(() => { if (popup.visible) root.placePopup() })
    }

    Component.onDestruction: popup.hide()

    implicitWidth: shown ? barContent.implicitWidth : 0
    implicitHeight: shown ? barContent.implicitHeight : 0
    visible: shown
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: isEmpty ? "Recycle Bin · Empty" : ("Recycle Bin · " + bin.itemCount + " items, " + formatSize(bin.sizeBytes))
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    GridLayout {
        id: barContent
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : 2
        rowSpacing: 2
        columnSpacing: 5

        Text {
            Layout.alignment: Qt.AlignCenter
            text: "\ue74d"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
            opacity: root.isEmpty ? 0.65 : 1.0
        }

        Text {
            visible: (root.settings.showCount || root.settings.showSize) && (!root.bar.vertical || root.settings.showCount)
            Layout.alignment: Qt.AlignCenter
            text: {
                if (root.bar.vertical) return String(bin.itemCount ?? 0)
                const parts = []
                if (root.settings.showCount) parts.push(String(bin.itemCount ?? 0))
                if (root.settings.showSize && !root.isEmpty) parts.push(root.formatSize(bin.sizeBytes))
                return parts.join(" · ")
            }
            font: root.theme.bar.font
            color: root.settings.textColor
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) bin.open()
            else root.togglePopup()
        }
    }

    MotionPopup {
        id: popup
        objectName: "recyclebin-popup"
        title: "Recycle Bin"
        anchor: root
        theme: root.theme
        backdropItem: card.backdropTarget
        width: 316 + (Skin.popupConnected ? 0 : root.look.shadow)
        height: card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow)
        onHeightChanged: if (visible) root.placePopup()
        onVisibleChanged: {
            if (!visible) root.confirmEmpty = false
            else Qt.callLater(() => { if (popup.visible) root.placePopup() })
        }

        Card {
            id: card
            width: 316
            height: implicitHeight
            look: root.look
            attachEdge: root.bar.edge
            spacing: 12

            Item {
                width: parent.width; height: 28
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Recycle Bin"; font: root.look.titleFont; color: root.look.text }
                Tag {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    look: root.look
                    fill: root.isEmpty ? root.look.green : root.look.yellow
                    label: root.isEmpty ? "Clean" : (bin.itemCount + " item" + (bin.itemCount === 1 ? "" : "s"))
                }
            }

            Rectangle {
                width: parent.width; height: 74; radius: 10
                color: root.look.inset; border.width: 2; border.color: root.look.ink
                Row {
                    anchors.centerIn: parent; spacing: 26
                    Column {
                        Text { text: "ITEMS"; font: root.look.smallFont; color: root.look.secondary }
                        Text { text: String(bin.itemCount ?? 0); font: root.look.titleFont; color: root.look.text }
                    }
                    Rectangle { width: 2; height: 38; color: root.look.ink; anchors.verticalCenter: parent.verticalCenter }
                    Column {
                        Text { text: "SIZE"; font: root.look.smallFont; color: root.look.secondary }
                        Text { text: root.formatSize(bin.sizeBytes); font: root.look.titleFont; color: root.look.text }
                    }
                }
            }

            Row {
                width: parent.width; spacing: 8
                Raised {
                    objectName: "bin-open"
                    look: root.look
                    width: (parent.width - 8) / 2; height: 36
                    glyph: "\ue838"; label: "Open"
                    fill: root.look.accent
                    onClicked: { popup.close(); bin.open() }
                }
                Raised {
                    objectName: "bin-empty"
                    look: root.look
                    width: (parent.width - 8) / 2; height: 36
                    glyph: "\ue74d"
                    label: root.confirmEmpty ? "Confirm empty" : "Empty bin"
                    enabled: !root.isEmpty
                    fill: root.confirmEmpty ? root.look.danger : root.look.coral
                    onClicked: {
                        if (!root.confirmEmpty) {
                            root.confirmEmpty = true
                        } else {
                            root.confirmEmpty = false
                            bin.empty()
                            popup.close()
                        }
                    }
                }
            }
        }
    }
}
