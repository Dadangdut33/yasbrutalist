pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"

// Neo-brutalist keyboard layout & Windows IME input method widget.
// Sits directly on the bar's raised chip (no nested inner box) and stacks cleanly
// on vertical bars so language code and active IME mode are both legible at a glance.
Item {
    id: chip
    required property BarBase bar
    readonly property string heading: "Keyboard input"
    readonly property int panelWidth: Math.min(356, (bar.screen?.width ?? 800) - (bar.vertical ? bar.width : 0) - 40)
    readonly property QtObject settings: QtObject {
        property bool showIcon: true
        property bool showCountry: false
        property bool showInputMethod: true
        property color textColor: chip.kit.text
    }
    readonly property Look kit: Look {
        theme: chip.bar.theme
        titleFont.family: "Segoe UI"; titleFont.weight: Font.Bold
        strongFont.family: "Segoe UI"; strongFont.pixelSize: 13
        smallFont.family: "Segoe UI"; smallFont.pixelSize: 11
    }
    readonly property KeyboardLanguage keyboard: KeyboardLanguage { updateInterval: 1000 }
    readonly property var language: keyboard.language ?? {}
    readonly property string code: String(language.language_code || language.iso_language_code || "—").toUpperCase()
    readonly property var currentLayout: {
        const list = keyboard.layouts
        if (list && typeof list.length === "number") {
            for (let i = 0; i < list.length; ++i) {
                if (list[i]?.current) return list[i]
            }
        }
        return null
    }
    property real rememberedHwnd: 0

    // Identify IME-capable languages from active keyboard language (Japanese, Chinese, Korean).
    // Only fall back to native HKL primary language while KeyboardLanguage hasn't reported
    // a valid code yet; never let stale IME state override an explicit non-IME language (e.g. EN).
    readonly property string imeFamily: {
        const c = code
        if (c === "JA" || c === "JP" || c === "JPN") return "ja"
        if (c === "ZH" || c === "CHS" || c === "CHT") return "zh"
        if (c === "KO" || c === "KR" || c === "KOR") return "ko"
        if (c && c !== "—") return ""
        const p = Number(Shell.imeState?.primary || 0)
        if (p === 0x11) return "ja"
        if (p === 0x04) return "zh"
        if (p === 0x12) return "ko"
        return ""
    }
    readonly property bool imeSupported: imeFamily !== ""
    readonly property string imeFontFamily: imeFamily === "ja" ? "Yu Gothic UI"
        : imeFamily === "zh" ? "Microsoft YaHei UI"
        : imeFamily === "ko" ? "Malgun Gothic"
        : kit.strongFont.family

    readonly property var imeModes: {
        if (imeFamily === "ja") return [
            { id: "hiragana", badge: "あ", label: "Hiragana", sublabel: "Japanese", open: true, conv: 0x0019, primary: true },
            { id: "alphanumeric", badge: "A", label: "Alphanumeric", sublabel: "Direct", open: false, conv: 0x0010, primary: true },
            { id: "katakana", badge: "カ", label: "Katakana", sublabel: "Full-width", open: true, conv: 0x001B, primary: false },
            { id: "half-katakana", badge: "ｶ", label: "Half-width", sublabel: "Katakana", open: true, conv: 0x0013, primary: false },
            { id: "full-alpha", badge: "Ａ", label: "Full-width", sublabel: "Alphanumeric", open: true, conv: 0x0018, primary: false }
        ]
        if (imeFamily === "zh") return [
            { id: "chinese", badge: "中", label: "Chinese", sublabel: "Native IME", open: true, conv: 0x0001, primary: true },
            { id: "english", badge: "英", label: "English", sublabel: "Direct", open: false, conv: 0x0000, primary: true }
        ]
        if (imeFamily === "ko") return [
            { id: "hangul", badge: "가", label: "Hangul", sublabel: "Korean", open: true, conv: 0x0001, primary: true },
            { id: "english", badge: "A", label: "English", sublabel: "Direct", open: false, conv: 0x0000, primary: true }
        ]
        return []
    }

    readonly property string activeImeId: {
        if (!imeSupported) return ""
        const st = Shell.imeState ?? {}
        const expectedPrimary = imeFamily === "ja" ? 0x11 : imeFamily === "zh" ? 0x04 : imeFamily === "ko" ? 0x12 : 0
        const statePrimary = Number(st.primary) || 0
        // Ignore stale IME flags still belonging to a different language until daemon sync completes.
        const staleFamily = statePrimary !== 0 && statePrimary !== expectedPrimary
        const isOpen = staleFamily ? false : !!st.open
        const conv = staleFamily ? 0 : (Number(st.conv) || 0)
        const hasNative = (conv & 0x0001) !== 0
        const hasKata = (conv & 0x0002) !== 0
        const hasFull = (conv & 0x0008) !== 0
        if (imeFamily === "ja") {
            if (!isOpen) return "alphanumeric"
            if (hasNative && hasKata) return hasFull ? "katakana" : "half-katakana"
            if (hasNative) return "hiragana"
            if (hasFull) return "full-alpha"
            return "alphanumeric"
        }
        if (imeFamily === "zh") return (isOpen && hasNative) ? "chinese" : "english"
        if (imeFamily === "ko") return (isOpen && hasNative) ? "hangul" : "english"
        return ""
    }

    readonly property var activeImeMode: imeModes.find(m => m.id === activeImeId) ?? (imeModes[0] ?? null)
    readonly property string imeBadge: (imeSupported && settings.showInputMethod && activeImeMode) ? activeImeMode.badge : ""
    readonly property bool imeNativeActive: !!(activeImeMode && activeImeMode.open)

    readonly property string label: {
        let out = code
        if (!bar.vertical && settings.showCountry && language.country_code) out += " · " + language.country_code
        if (imeBadge !== "") out += " · " + imeBadge
        return out
    }
    readonly property string subtitleText: {
        const name = String(language.full_name || currentLayout?.name || code)
        const layout = String(currentLayout?.layout || "")
        return layout && layout !== name ? (name + " · " + layout) : name
    }

    readonly property bool shown: true
    readonly property alias popupOpen: popup.visible

    function togglePrimaryIme() {
        if (!imeSupported || imeModes.length < 2) return
        const target = rememberedHwnd || Shell.pasteTarget.window?.hwnd || Shell.imeState?.hwnd || 0
        const isFirst = activeImeId === imeModes[0].id
        const next = isFirst ? imeModes[1] : imeModes[0]
        Shell.setImeMode(next.open, next.conv, target)
    }

    function selectImeMode(mode) {
        if (!mode) return
        const target = rememberedHwnd || Shell.imeState?.hwnd || 0
        Shell.setImeMode(mode.open, mode.conv, target)
        chip.closePopup()
    }

    function placePopup() {
        Shell.placePopup(popup, chip, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) { popup.close(); return }
        rememberedHwnd = Number(Shell.pasteTarget.window?.hwnd || Shell.imeState?.hwnd || 0)
        keyboard.rememberWindow()
        keyboard.refresh()
        Shell.queryIme(rememberedHwnd)
        placePopup()
        popup.open()
    }

    function closePopup() { popup.close() }

    onCodeChanged: {
        if (code && code !== "—") Shell.queryIme(0)
    }

    Timer {
        id: imeRefreshTimer
        interval: 140
        repeat: false
        onTriggered: Shell.queryIme(chip.rememberedHwnd)
    }

    visible: shown || popupOpen
    implicitWidth: bar.vertical ? vertContent.implicitWidth : horizContent.implicitWidth
    implicitHeight: bar.vertical ? vertContent.implicitHeight : horizContent.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Keyboard input, " + (language.full_name || code) + (activeImeMode ? (", " + activeImeMode.label) : "")
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    Component.onCompleted: Shell.setImeWatching(1)
    Component.onDestruction: {
        imeRefreshTimer.stop()
        Shell.setImeWatching(-1)
        popup.hide()
    }

    // Horizontal bar face: clean icon + language code + crisp IME keycap pill
    Row {
        id: horizContent
        visible: !chip.bar.vertical
        anchors.centerIn: parent
        spacing: 5

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: chip.settings.showIcon
            text: "\ue765"
            font.family: chip.kit.iconFont.family
            font.pixelSize: 14
            color: chip.settings.textColor
        }

        Text {
            objectName: "keyboard-bar-code"
            anchors.verticalCenter: parent.verticalCenter
            text: chip.settings.showCountry && chip.language.country_code
                ? (chip.code + " · " + chip.language.country_code)
                : chip.code
            textFormat: Text.PlainText
            font: chip.bar.theme.bar.font
            color: chip.settings.textColor
        }

        Rectangle {
            objectName: "keyboard-bar-ime"
            anchors.verticalCenter: parent.verticalCenter
            visible: chip.imeBadge !== ""
            width: Math.max(20, horizImeGlyph.implicitWidth + 8)
            height: 18
            radius: 4
            color: chip.imeNativeActive ? chip.kit.yellow : chip.kit.inset
            border.width: 1.5
            border.color: chip.kit.ink

            Text {
                id: horizImeGlyph
                anchors.centerIn: parent
                text: chip.imeBadge
                textFormat: Text.PlainText
                font.family: chip.imeFontFamily
                font.pixelSize: 11
                font.weight: Font.Black
                color: Skin.readable(parent.color, chip.imeNativeActive ? chip.kit.onFill : chip.kit.text)
            }
        }
    }

    // Vertical bar face: stacked icon + bold language code + crisp IME keycap directly on the bar chip
    Column {
        id: vertContent
        visible: chip.bar.vertical
        anchors.centerIn: parent
        spacing: 2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: chip.settings.showIcon && !(chip.bar.compact && chip.imeBadge !== "")
            text: "\ue765"
            font.family: chip.kit.iconFont.family
            font.pixelSize: chip.imeBadge !== "" ? 11 : 13
            color: chip.settings.textColor
            opacity: 0.9
        }

        Text {
            objectName: "keyboard-vbar-code"
            anchors.horizontalCenter: parent.horizontalCenter
            text: chip.code
            textFormat: Text.PlainText
            font.family: chip.bar.theme.bar.font.family
            font.pixelSize: chip.imeBadge !== "" ? 10 : 11
            font.weight: Font.Black
            color: chip.settings.textColor
        }

        Rectangle {
            objectName: "keyboard-vbar-ime"
            anchors.horizontalCenter: parent.horizontalCenter
            visible: chip.imeBadge !== ""
            width: 22
            height: 17
            radius: 4
            color: chip.imeNativeActive ? chip.kit.yellow : chip.kit.inset
            border.width: 1.5
            border.color: chip.kit.ink

            Text {
                anchors.centerIn: parent
                text: chip.imeBadge
                textFormat: Text.PlainText
                font.family: chip.imeFontFamily
                font.pixelSize: 11
                font.weight: Font.Black
                color: Skin.readable(parent.color, chip.imeNativeActive ? chip.kit.onFill : chip.kit.text)
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: chip.togglePopup()
    }

    // Middle-click on bar chip flips the primary IME mode (e.g. あ ↔ A) without opening the popup
    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: chip.togglePrimaryIme()
    }

    MotionPopup {
        id: popup
        title: chip.heading
        anchor: chip
        theme: chip.bar.theme
        backdropItem: panel.backdropTarget
        width: chip.panelWidth + (Skin.popupConnected ? 0 : chip.kit.shadow)
        height: panel.implicitHeight + (Skin.popupConnected ? 0 : chip.kit.shadow)
        onHeightChanged: if (visible) chip.placePopup()

        Card {
            id: panel
            width: chip.panelWidth
            look: chip.kit
            spacing: 12
            attachEdge: chip.bar.edge

            // Unified neo-brutalist popup header (matches Komorebi / GlazeWM style)
            RowLayout {
                width: parent.width
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: 8
                    color: chip.kit.inset
                    border.width: 2
                    border.color: chip.kit.ink

                    Text {
                        anchors.centerIn: parent
                        text: "\ue765"
                        font.family: chip.kit.iconFont.family
                        font.pixelSize: 16
                        color: chip.kit.text
                    }
                }

                Column {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        width: parent.width
                        text: chip.heading
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        color: chip.kit.text
                        font: chip.kit.titleFont
                    }

                    Text {
                        width: parent.width
                        text: chip.subtitleText
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        color: chip.kit.secondary
                        font: chip.kit.smallFont
                    }
                }

                Tag {
                    look: chip.kit
                    fill: chip.imeBadge !== ""
                        ? (chip.imeNativeActive ? chip.kit.yellow : chip.kit.face)
                        : chip.kit.teal
                    label: chip.imeBadge !== "" ? (chip.code + " · " + chip.imeBadge) : chip.code
                }
            }

            // Dedicated IME input method switcher (shown automatically when active language supports IME)
            Column {
                objectName: "keyboard-ime-section"
                visible: chip.imeSupported && chip.imeModes.length > 0
                width: parent.width
                spacing: 8

                RowLayout {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "INPUT METHOD"
                        font.family: "Segoe UI"
                        font.pixelSize: 10
                        font.weight: Font.Black
                        font.letterSpacing: 0.8
                        color: chip.kit.secondary
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "Middle-click bar to flip"
                        font.family: "Segoe UI"
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        color: chip.kit.tertiary
                    }
                }

                // Primary 2-way hero keycap row (50% / 50%)
                RowLayout {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: chip.imeModes.filter(m => m.primary)
                        delegate: AbstractButton {
                            id: primaryTile
                            required property var modelData
                            readonly property bool active: chip.activeImeId === modelData.id
                            readonly property color cardFill: active ? chip.kit.yellow
                                : (hovered ? chip.kit.highlight : chip.kit.face)
                            readonly property color cardInk: Skin.readable(cardFill, active ? chip.kit.onFill : chip.kit.text)

                            objectName: "ime-mode-" + modelData.id
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 52
                            padding: 0
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.label + ", " + modelData.sublabel
                            Accessible.checkable: true
                            Accessible.checked: active
                            Keys.onReturnPressed: clicked()
                            Keys.onSpacePressed: clicked()
                            onClicked: chip.selectImeMode(modelData)

                            background: Item {
                                Rectangle {
                                    x: 3; y: 3
                                    width: parent.width; height: parent.height
                                    radius: 9
                                    color: chip.kit.ink
                                }
                                Rectangle {
                                    x: primaryTile.down ? 2 : primaryTile.hovered ? -1 : 0
                                    y: x
                                    width: parent.width; height: parent.height
                                    radius: 9
                                    color: primaryTile.cardFill
                                    border.width: primaryTile.visualFocus ? 3 : 2
                                    border.color: chip.kit.ink
                                    Behavior on x { NumberAnimation { duration: Motion.ms(80); easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: Motion.ms(100) } }
                                }
                            }

                            contentItem: Item {
                                readonly property real pressOffset: primaryTile.down ? 2 : primaryTile.hovered ? -1 : 0
                                RowLayout {
                                    x: 10 + parent.pressOffset
                                    y: parent.pressOffset
                                    width: parent.width - 20
                                    height: parent.height
                                    spacing: 9

                                    // Keycap glyph badge
                                    Rectangle {
                                        Layout.preferredWidth: 32
                                        Layout.preferredHeight: 32
                                        Layout.alignment: Qt.AlignVCenter
                                        radius: 7
                                        color: primaryTile.active ? chip.kit.ink : chip.kit.inset
                                        border.width: 1.5
                                        border.color: chip.kit.ink

                                        Text {
                                            anchors.centerIn: parent
                                            text: primaryTile.modelData.badge
                                            textFormat: Text.PlainText
                                            font.family: chip.imeFontFamily
                                            font.pixelSize: 16
                                            font.weight: Font.Black
                                            color: primaryTile.active
                                                ? Skin.readable(chip.kit.ink, chip.kit.yellow)
                                                : Skin.readable(chip.kit.inset, chip.kit.text)
                                        }
                                    }

                                    Column {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        spacing: 0

                                        Text {
                                            width: parent.width
                                            text: primaryTile.modelData.label
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                            font.family: "Segoe UI"
                                            font.pixelSize: 13
                                            font.weight: Font.Bold
                                            color: primaryTile.cardInk
                                        }

                                        Text {
                                            width: parent.width
                                            text: primaryTile.modelData.sublabel
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                            font.family: "Segoe UI"
                                            font.pixelSize: 10
                                            font.weight: Font.DemiBold
                                            color: Qt.alpha(primaryTile.cardInk, 0.72)
                                        }
                                    }
                                }
                            }

                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                        }
                    }
                }

                // Secondary IME modes in a single balanced 3-column row (no orphan wrapping)
                RowLayout {
                    visible: chip.imeModes.some(m => !m.primary)
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: chip.imeModes.filter(m => !m.primary)
                        delegate: AbstractButton {
                            id: subTile
                            required property var modelData
                            readonly property bool active: chip.activeImeId === modelData.id
                            readonly property color cardFill: active ? chip.kit.yellow
                                : (hovered ? chip.kit.highlight : chip.kit.face)
                            readonly property color cardInk: Skin.readable(cardFill, active ? chip.kit.onFill : chip.kit.text)

                            objectName: "ime-mode-" + modelData.id
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 46
                            padding: 0
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.label + ", " + modelData.sublabel
                            Accessible.checkable: true
                            Accessible.checked: active
                            Keys.onReturnPressed: clicked()
                            Keys.onSpacePressed: clicked()
                            onClicked: chip.selectImeMode(modelData)

                            background: Item {
                                Rectangle {
                                    x: 2; y: 2
                                    width: parent.width; height: parent.height
                                    radius: 8
                                    color: chip.kit.ink
                                }
                                Rectangle {
                                    x: subTile.down ? 2 : subTile.hovered ? -1 : 0
                                    y: x
                                    width: parent.width; height: parent.height
                                    radius: 8
                                    color: subTile.cardFill
                                    border.width: subTile.visualFocus ? 3 : 2
                                    border.color: chip.kit.ink
                                    Behavior on x { NumberAnimation { duration: Motion.ms(80); easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: Motion.ms(100) } }
                                }
                            }

                            contentItem: Item {
                                readonly property real pressOffset: subTile.down ? 2 : subTile.hovered ? -1 : 0
                                Column {
                                    anchors.centerIn: parent
                                    anchors.horizontalCenterOffset: parent.pressOffset
                                    anchors.verticalCenterOffset: parent.pressOffset
                                    spacing: 1

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: subTile.modelData.badge
                                        textFormat: Text.PlainText
                                        font.family: chip.imeFontFamily
                                        font.pixelSize: 15
                                        font.weight: Font.Black
                                        color: subTile.cardInk
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: subTile.modelData.label
                                        textFormat: Text.PlainText
                                        font.family: "Segoe UI"
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        color: Qt.alpha(subTile.cardInk, 0.82)
                                    }
                                }
                            }

                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                        }
                    }
                }
            }

            // Keyboard layouts section
            Column {
                width: parent.width
                spacing: 6

                Text {
                    text: "KEYBOARD LAYOUTS"
                    font.family: "Segoe UI"
                    font.pixelSize: 10
                    font.weight: Font.Black
                    font.letterSpacing: 0.8
                    color: chip.kit.secondary
                }

                Text {
                    visible: layouts.count === 0
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: "No keyboard layouts available."
                    color: chip.kit.secondary
                    font: chip.kit.smallFont
                }

                ListView {
                    id: layouts
                    width: parent.width
                    visible: count > 0
                    height: Math.min(count * 56, 280, Math.max(56, (chip.bar.screen?.height ?? 800) - 260))
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: chip.keyboard.layouts
                    ScrollBar.vertical: BrutScrollBar { look: chip.kit; visible: layouts.contentHeight > layouts.height }
                    delegate: AbstractButton {
                        id: option
                        required property var modelData
                        required property int index
                        objectName: "keyboard-layout-" + index
                        width: layouts.width - (layouts.contentHeight > layouts.height ? 16 : 0)
                        height: 56
                        padding: 0
                        bottomPadding: 6
                        Accessible.name: modelData.name + ", " + modelData.layout
                        Accessible.checkable: true
                        Accessible.checked: !!modelData.current
                        onVisualFocusChanged: if (visualFocus) layouts.positionViewAtIndex(index, ListView.Contain)
                        onClicked: {
                            const target = modelData.id
                            chip.closePopup()
                            chip.keyboard.activate(target)
                            imeRefreshTimer.restart()
                        }
                        background: Rectangle {
                            anchors.top: parent.top
                            width: option.width
                            implicitHeight: 50
                            color: option.modelData.current ? chip.kit.teal : option.hovered ? chip.kit.highlight : chip.kit.face
                            radius: 8
                            border.color: chip.kit.ink
                            border.width: option.visualFocus ? 3 : (option.modelData.current ? 2 : 1.5)
                        }
                        contentItem: Item {
                            readonly property color ink: Skin.readable(option.background.color, chip.kit.text)
                            Tag {
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                label: option.modelData.code || "—"
                                fill: chip.kit.yellow
                                look: chip.kit
                            }
                            Column {
                                x: 68
                                width: parent.width - 100
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    text: option.modelData.name
                                    color: option.contentItem.ink
                                    font: chip.kit.strongFont
                                }
                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    text: option.modelData.layout
                                    color: Qt.alpha(option.contentItem.ink, 0.8)
                                    font: chip.kit.smallFont
                                }
                            }
                            Text {
                                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                text: "✓"
                                visible: !!option.modelData.current
                                font: chip.kit.strongFont
                                color: option.contentItem.ink
                            }
                        }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                    }
                }
            }

            Raised {
                look: chip.kit
                width: parent.width
                label: "Language settings"
                glyph: "\ue713"
                onClicked: {
                    chip.closePopup()
                    Qt.openUrlExternally("ms-settings:regionlanguage")
                }
            }
        }
    }
}
