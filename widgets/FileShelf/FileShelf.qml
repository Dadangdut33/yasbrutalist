pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Yasb.Bar
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"

// Neo-brutalist File Shelf bar widget:
// Renders directly inside the bar chip (no double border) and opens Recent / Grouped subfolder-tagged files.
Item {
    id: chip
    required property BarBase bar
    readonly property string heading: "File shelf"
    readonly property QtObject settings: QtObject {
        property bool showLabel: true
        property bool showCount: true
        property int iconSize: 15
        property color textColor: chip.kit.text
    }
    readonly property Look kit: Look {
        theme: chip.bar.theme
        titleFont.family: "Segoe UI"; titleFont.weight: Font.Bold
        strongFont.family: "Segoe UI"; strongFont.pixelSize: 14
        smallFont.family: "Segoe UI"; smallFont.pixelSize: 12
    }
    readonly property var service: Shell.fileShelf
    readonly property alias popupOpen: popup.visible
    readonly property string labelText: {
        if (bar.vertical) return ""
        const count = service.items?.length ?? 0
        if (settings.showLabel && settings.showCount && count > 0) return "Files · " + count
        if (settings.showLabel) return "Files"
        if (settings.showCount && count > 0) return String(count)
        return ""
    }

    implicitWidth: barContent.implicitWidth
    implicitHeight: barContent.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "File shelf " + labelText
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()
    Component.onCompleted: Qt.callLater(() => {
        if ((service.items?.length ?? 0) === 0 && !service.scanning) service.refresh(false)
    })
    Component.onDestruction: popup.hide()

    function togglePopup() {
        if (popup.visible) { popup.close(); return }
        service.refresh(false)
        Shell.placePopup(popup, chip, bar, "center")
        popup.open()
    }
    function closePopup() { popup.close() }

    GridLayout {
        id: barContent
        anchors.centerIn: parent
        columns: chip.bar.vertical || chip.labelText === "" ? 1 : 2
        rowSpacing: 2
        columnSpacing: 5

        Text {
            Layout.alignment: Qt.AlignCenter
            text: "\ue8b7"
            font.family: chip.kit.iconFont.family
            font.pixelSize: chip.settings.iconSize
            color: chip.settings.textColor
        }

        Text {
            Layout.alignment: Qt.AlignCenter
            visible: chip.labelText !== ""
            text: chip.labelText
            textFormat: Text.PlainText
            font: chip.bar.theme.bar.font
            color: chip.settings.textColor
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: chip.togglePopup()
    }

    MotionPopup {
        id: popup
        objectName: "fileshelf-popup"
        title: chip.heading
        anchor: chip
        theme: chip.bar.theme
        backdropItem: panel.backdropTarget
        width: Math.min(468, (chip.bar.screen?.width ?? 900) - (chip.bar.vertical ? chip.bar.width : 0) - 40) + (Skin.popupConnected ? 0 : chip.kit.shadow)
        height: panel.implicitHeight + (Skin.popupConnected ? 0 : chip.kit.shadow)
        onHeightChanged: if (visible) Shell.placePopup(popup, chip, chip.bar, "center")

        Card {
            id: panel
            width: popup.width - (Skin.popupConnected ? 0 : chip.kit.shadow)
            look: chip.kit
            spacing: 12
            attachEdge: chip.bar.edge

            FileShelfPanel {
                width: parent.width
                kit: chip.kit
                compact: true
                viewScope: "bar:" + chip.bar.name
                maxListHeight: Math.min(280, Math.max(90, (chip.bar.screen?.height ?? 800) - (chip.bar.vertical ? 0 : chip.bar.height) - 262))
                onManage: { chip.closePopup(); Shell.openSettingsPage(21) }
                onCloseRequested: chip.closePopup()
            }
        }
    }
}
