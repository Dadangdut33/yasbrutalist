import QtQuick
import Yasb.Themes
import "../../BrutSkin"

// The colors, fonts and shapes the popup pieces in this folder share.
// Null-guarded so temporary bar reloads never emit TypeErrors during teardown.
QtObject {
    property var theme: null

    // When the host Theme is destroyed, bindings below re-evaluate. Read the
    // local palette then, without resolving a singleton in a dying QML engine.
    readonly property var palette: Skin.current

    property color paper: theme?.popup?.background ?? palette.paper
    property color face: theme?.colors?.card ?? palette.face
    property color inset: theme?.colors?.backgroundSecondary ?? palette.inset
    property color ink: theme?.popup?.border ?? palette.ink
    property color text: theme?.colors?.text ?? palette.text
    // Text on a colored fill
    property color onFill: theme?.colors?.textOnAccent ?? palette.onFill
    property color secondary: theme?.colors?.textSecondary ?? palette.secondary
    property color tertiary: theme?.colors?.textTertiary ?? palette.tertiary
    property color accent: theme?.colors?.accent ?? palette.accent
    property color highlight: theme?.colors?.controlHover ?? palette.highlight
    property color danger: theme?.colors?.critical ?? palette.critical
    // The colored slab under each card
    property color slab: palette.slab
    property color yellow: palette.yellow
    property color pink: palette.pink
    property color green: palette.green
    property color purple: palette.purple
    property color coral: palette.coral
    property color sky: palette.sky ?? palette.accent
    property color teal: palette.teal ?? palette.green
    property color orange: palette.orange ?? palette.slab
    property color lime: palette.lime ?? palette.green
    property real radius: theme?.popup?.radius ?? 14
    property int shadow: 6

    readonly property string _fontFamily: theme?.popup?.font?.family ?? "Segoe UI"
    readonly property string _iconFamily: theme?.popup?.iconFont?.family ?? "Segoe Fluent Icons"

    property font bigFont
    bigFont.family: _fontFamily
    bigFont.pixelSize: 42
    bigFont.weight: 800
    property font titleFont
    titleFont.family: _fontFamily
    titleFont.pixelSize: 17
    titleFont.weight: 800
    property font strongFont
    strongFont.family: _fontFamily
    strongFont.pixelSize: 13
    strongFont.weight: 700
    property font smallFont
    smallFont.family: _fontFamily
    smallFont.pixelSize: 11
    smallFont.weight: 600
    property font iconFont
    iconFont.family: _iconFamily
    iconFont.pixelSize: 13
}
