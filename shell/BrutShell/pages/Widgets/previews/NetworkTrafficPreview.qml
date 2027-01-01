pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../Model.js" as Model
import "../../../../BrutSkin"

GridLayout {
    required property var preview
    id: ntGrid
    columns: preview.vertical ? 1 : 3
    rowSpacing: showIcon ? 2 : 1
    columnSpacing: 6
    readonly property bool bits: !!preview.opt("unitBits", false)
    readonly property bool showIcon: !!preview.opt("showIcon", true)
    readonly property bool showUp: !!preview.opt("showUpload", true)
    readonly property string downTok: String(preview.opt("downloadColor", ""))
    readonly property string upTok: String(preview.opt("uploadColor", ""))
    readonly property color downColor: downTok ? Model.resolvedColor(Skin.current, downTok, "text") : preview.chipFg
    readonly property color upColor: upTok ? Model.resolvedColor(Skin.current, upTok, "text") : preview.chipFg

    Text {
        visible: !preview.vertical && ntGrid.showIcon
        Layout.alignment: Qt.AlignCenter
        text: "\ueda3"
        font.family: preview.kit.iconFont.family
        font.pixelSize: preview.iconPx
        color: preview.chipFg
    }
    Column {
        Layout.alignment: Qt.AlignCenter
        spacing: 0
        Text {
            visible: preview.vertical && ntGrid.showIcon
            anchors.horizontalCenter: parent.horizontalCenter
            text: "↓"
            font.family: "Segoe UI Symbol"; font.pixelSize: 10; font.bold: true
            color: ntGrid.downColor
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: preview.vertical ? (ntGrid.bits ? "12M" : "1.6M") : (ntGrid.bits ? "↓12.4 Mbps" : "↓1.6 MB/s")
            font.family: ntGrid.showIcon && preview.vertical ? "Segoe UI" : "Cascadia Mono"
            font.pixelSize: preview.vertical ? 9 : 11; font.weight: Font.Bold
            color: ntGrid.downColor
        }
    }
    Rectangle {
        visible: preview.vertical && ntGrid.showUp && ntGrid.showIcon
        Layout.alignment: Qt.AlignCenter
        Layout.preferredWidth: 20; Layout.preferredHeight: 1
        color: preview.chipFg; opacity: 0.35
    }
    Column {
        visible: ntGrid.showUp
        Layout.alignment: Qt.AlignCenter
        spacing: 0
        Text {
            visible: preview.vertical && ntGrid.showIcon
            anchors.horizontalCenter: parent.horizontalCenter
            text: "↑"
            font.family: "Segoe UI Symbol"; font.pixelSize: 10; font.bold: true
            color: ntGrid.upColor
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: preview.vertical ? (ntGrid.bits ? "3.4M" : "420K") : (ntGrid.bits ? "↑3.4 Mbps" : "↑420 KB/s")
            font.family: ntGrid.showIcon && preview.vertical ? "Segoe UI" : "Cascadia Mono"
            font.pixelSize: preview.vertical ? 9 : 11; font.weight: Font.Bold
            color: ntGrid.upColor; opacity: (ntGrid.upTok || (ntGrid.showIcon && preview.vertical)) ? 1 : 0.78
        }
    }
}
