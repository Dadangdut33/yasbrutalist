import QtQuick
import Yasb.Themes
import "../BrutSkin"

// The colors, fonts and shapes the popup pieces in this folder share.
// Null-guarded so temporary bar reloads never emit TypeErrors during teardown.
QtObject {
    property var theme: null

    property color paper: theme?.popup?.background ?? Skin.current.paper
    property color face: theme?.colors?.card ?? Skin.current.face
    property color inset: theme?.colors?.backgroundSecondary ?? Skin.current.inset
    property color ink: theme?.popup?.border ?? Skin.current.ink
    property color text: theme?.colors?.text ?? Skin.current.text
    // Text on a colored fill
    property color onFill: theme?.colors?.textOnAccent ?? Skin.current.onFill
    property color secondary: theme?.colors?.textSecondary ?? Skin.current.secondary
    property color tertiary: theme?.colors?.textTertiary ?? Skin.current.tertiary
    property color accent: theme?.colors?.accent ?? Skin.current.accent
    property color highlight: theme?.colors?.controlHover ?? Skin.current.highlight
    property color danger: theme?.colors?.critical ?? Skin.current.critical
    // The colored slab under each card
    property color slab: Skin.current.slab
    property color yellow: Skin.current.yellow
    property color pink: Skin.current.pink
    property color green: Skin.current.green
    property color purple: Skin.current.purple
    property color coral: Skin.current.coral
    property color sky: Skin.current.sky ?? Skin.current.accent
    property color teal: Skin.current.teal ?? Skin.current.green
    property color orange: Skin.current.orange ?? Skin.current.slab
    property color lime: Skin.current.lime ?? Skin.current.green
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
