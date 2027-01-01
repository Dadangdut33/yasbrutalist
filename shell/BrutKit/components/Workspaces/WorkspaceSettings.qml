import QtQuick
import Yasb.Themes
import "../../../BrutSkin"

QtObject {
    required property Theme theme
    property string serverUri: "ws://localhost:6123"
    property bool monitorExclusive: true
    property bool hideIfOffline: true
    property bool showLabels: true
    property bool enableScrollSwitching: true
    property bool reverseScrollDirection: false
    property int squareSize: 22
    property string tileStyle: "brutal" // "brutal", "pill", "flat", "dot", "underline"
    property string focusedTone: ""
    property string activeTone: ""
    property string populatedTone: ""
    property string emptyTone: ""
    property string borderTone: ""
    property int spacing: 6
    property string offlineLabel
    property color inkColor: theme.bar.border
    property color focusedColor: Skin.current.slab
    property color activeColor: Skin.current.sky
    property color populatedColor: Skin.current.yellow
    property color emptyColor: theme.colors.card
    property color textColor: theme.colors.text
    property font font
}
