pragma ComponentBehavior: Bound
import QtQuick
import Yasb.Bar
import "../../BrutSkin"
import "../../BrutShell"

Item {
    id: chip
    required property BarBase bar
    required property string heading
    property bool shown: true
    property string glyph
    property string label
    property color accent: look.face
    property color foreground: look.text
    property int panelWidth: 326
    property bool showHeading: true
    property alias panel: panel
    property alias kit: look
    property alias popupOpen: popup.visible
    property Component details
    signal opened()
    Look {
        id: look; theme: chip.bar.theme
        titleFont.family: "Segoe UI"; titleFont.weight: Font.Bold
        strongFont.family: "Segoe UI"; strongFont.pixelSize: 14
        smallFont.family: "Segoe UI"; smallFont.pixelSize: 12
    }
    visible: shown || popupOpen
    implicitWidth: shown || popupOpen ? badge.width : 0
    implicitHeight: shown || popupOpen ? badge.height : 0
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: heading + " " + label
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()
    function togglePopup() {
        if (popup.visible) { popup.close(); return }
        opened()
        Shell.placePopup(popup, chip, bar, "center")
        popup.open()
    }
    function closePopup() { popup.close() }
    Component.onDestruction: popup.hide()
    Rectangle {
        id: badge
        anchors.centerIn: parent
        radius: 6; border.width: 2; border.color: look.ink
        color: area.containsMouse ? look.highlight : chip.accent
        width: chips.implicitWidth + (chip.bar.vertical ? 4 : chip.label === "" || chip.glyph === "" ? 8 : 14)
        height: chips.implicitHeight + (chip.bar.vertical ? 8 : 5)
        Grid {
            id: chips
            anchors.centerIn: parent
            columns: chip.bar.vertical || chip.label === "" || chip.glyph === "" ? 1 : 2
            spacing: chip.label === "" || chip.glyph === "" ? 0 : 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            Text {
                text: chip.glyph; visible: text !== ""
                font: look.iconFont; color: area.containsMouse ? look.text : Skin.readable(chip.accent, chip.foreground)
            }
            Text {
                text: chip.label; visible: text !== ""
                font.family: look.strongFont.family; font.bold: true
                font.pixelSize: chip.bar.vertical ? 10 : 12
                textFormat: Text.PlainText
                color: area.containsMouse ? look.text : Skin.readable(chip.accent, chip.foreground)
            }
        }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.togglePopup() }
    MotionPopup {
        id: popup
        title: chip.heading; anchor: chip; theme: chip.bar.theme; backdropItem: panel.backdropTarget
        width: chip.panelWidth + (Skin.popupConnected ? 0 : look.shadow)
        height: panel.implicitHeight + (Skin.popupConnected ? 0 : look.shadow)
        onHeightChanged: if (visible) Shell.placePopup(popup, chip, chip.bar, "center")
        Card {
            id: panel
            width: chip.panelWidth; look: chip.kit; spacing: 12; attachEdge: chip.bar.edge
            Text { visible: chip.showHeading; text: chip.heading; color: chip.kit.text; font: chip.kit.titleFont }
            Loader { width: parent.width; sourceComponent: chip.details }
        }
    }
}
