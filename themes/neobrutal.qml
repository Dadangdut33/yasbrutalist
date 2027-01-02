import QtQuick
import Yasb.Themes
import "../shell/BrutSkin"

// Neo-brutalism: paper, ink and flat colors. The colors come from shell\BrutSkin\Skin.qml, where the
// set in use is switched from the bar.
Theme {
    // JetBrains Mono if it is installed, otherwise the monospace font that comes with Windows 11
    readonly property string mono: Qt.fontFamilies().includes("JetBrains Mono") ? "JetBrains Mono" : "Cascadia Mono"

    colors {
        text: Skin.live.text
        textSecondary: Skin.live.secondary
        textTertiary: Skin.live.tertiary
        textDisabled: Skin.live.disabled
        textOnAccent: Skin.live.onFill

        background: Skin.live.paper
        backgroundSecondary: Skin.live.inset
        card: Skin.live.face
        cardBorder: Skin.live.ink
        border: Skin.live.ink
        divider: Skin.live.ink

        hover: Qt.alpha(Skin.live.text, 0.08)
        pressed: Qt.alpha(Skin.live.text, 0.15)
        selected: Qt.alpha(Skin.live.text, 0.14)

        control: Skin.live.face
        controlHover: Skin.live.highlight
        controlPressed: Skin.live.pressed
        controlBorder: Skin.live.ink
        smoke: Qt.alpha("#000000", 0.4)

        accent: Skin.live.accent
        success: Skin.live.success
        warning: Skin.live.warning
        critical: Skin.live.critical
    }

    bar {
        background: colors.background
        border: colors.border
        font.family: mono
        font.pixelSize: 13
        font.weight: Font.Bold
        iconFont.family: "Segoe Fluent Icons"
        iconFont.pixelSize: 15
    }

    popup {
        background: colors.background
        border: colors.border
        radius: 14
        gap: 12
        openDuration: Motion.ms(140)
        closeDuration: Motion.ms(100)
        font.family: mono
    }

    menu {
        background: colors.background
        border: colors.border
        radius: 10
        font.family: mono
        font.pixelSize: 13
        openDuration: Motion.ms(90)
    }
}
