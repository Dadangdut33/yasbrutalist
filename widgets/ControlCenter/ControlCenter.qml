pragma ComponentBehavior: Bound
import QtQuick
import Yasb
import Yasb.Bar
import "../../shell/BrutShell"

Item {
    id: button
    required property BarBase bar
    readonly property QtObject settings: QtObject {
        property color textColor: button.bar.theme.colors.text
        property bool showVolume: false
    }
    readonly property bool popupOpen: !!(Shell.center?.visible && Shell.center?.anchor === button)
    AudioOutput { id: sound }
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Control center"
    function open() { Shell.controlCenter(bar, button) }
    Accessible.onPressAction: open()
    Keys.onSpacePressed: open()
    Keys.onReturnPressed: open()
    Grid {
        id: content
        columns: button.bar.vertical ? 1 : 2
        spacing: 4
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        anchors.centerIn: parent
        Text { text: "\ue9e9"; font: button.bar.theme.bar.iconFont; color: button.settings.textColor }
        Text {
            visible: button.settings.showVolume
            text: sound.muted ? "Off" : sound.volume + "%"
            font.pixelSize: 11
            font.bold: true
            color: button.settings.textColor
        }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: button.open()
    }
}
