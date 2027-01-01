pragma ComponentBehavior: Bound
import QtQuick

// Menus combine system font glyphs and brand marks. Instantiate only the chosen one.
Loader {
    id: icon
    required property string glyph
    required property color color
    property font font
    active: glyph !== ""
    sourceComponent: glyph === "github" ? github : systemIcon
    Component {
        id: github
        GitHubMark { size: icon.font.pixelSize; color: icon.color }
    }
    Component {
        id: systemIcon
        Text { text: icon.glyph; font: icon.font; color: icon.color }
    }
}
