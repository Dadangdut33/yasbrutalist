pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import Yasb
import Yasb.Common
import "../BrutKit"
import "../BrutSkin"
import "../BrutShell"

StatusChip {
    id: chip
    heading: "Keyboard input"
    panelWidth: Math.min(344, (bar.screen?.width ?? 800) - (bar.vertical ? bar.width : 0) - 40)
    readonly property QtObject settings: QtObject {
        property bool showIcon: true
        property bool showCountry: false
        property bool showInputMethod: true
    }
    readonly property KeyboardLanguage keyboard: KeyboardLanguage { updateInterval: 1000 }
    readonly property var language: keyboard.language ?? {}
    readonly property string code: String(language.language_code || language.iso_language_code || "—").toUpperCase()
    property real rememberedHwnd: 0

    // Identify IME-capable languages from active keyboard language (Japanese, Chinese, Korean)
    readonly property string imeFamily: {
        const c = code
        if (c === "JA" || c === "JP" || c === "JPN") return "ja"
        if (c === "ZH" || c === "CHS" || c === "CHT") return "zh"
        if (c === "KO" || c === "KR" || c === "KOR") return "ko"
        const p = Number(Shell.imeState?.primary || 0)
        if (p === 0x11) return "ja"
        if (p === 0x04) return "zh"
        if (p === 0x12) return "ko"
        return ""
    }
    readonly property bool imeSupported: imeFamily !== ""

    readonly property var imeModes: {
        if (imeFamily === "ja") return [
            { id: "hiragana", badge: "あ", label: "Hiragana", open: true, conv: 0x0019, primary: true },
            { id: "alphanumeric", badge: "A", label: "Alphanumeric", open: false, conv: 0x0010, primary: true },
            { id: "katakana", badge: "カ", label: "Katakana", open: true, conv: 0x001B, primary: false },
            { id: "half-katakana", badge: "ｶ", label: "Half-width", open: true, conv: 0x0013, primary: false },
            { id: "full-alpha", badge: "Ａ", label: "Full-width A", open: true, conv: 0x0018, primary: false }
        ]
        if (imeFamily === "zh") return [
            { id: "chinese", badge: "中", label: "Chinese", open: true, conv: 0x0001, primary: true },
            { id: "english", badge: "英", label: "English", open: false, conv: 0x0000, primary: true }
        ]
        if (imeFamily === "ko") return [
            { id: "hangul", badge: "가", label: "Hangul", open: true, conv: 0x0001, primary: true },
            { id: "english", badge: "A", label: "English", open: false, conv: 0x0000, primary: true }
        ]
        return []
    }

    readonly property string activeImeId: {
        if (!imeSupported) return ""
        const st = Shell.imeState ?? {}
        const isOpen = !!st.open
        const conv = Number(st.conv) || 0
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

    label: {
        if (bar.vertical) return imeBadge !== "" ? imeBadge : code
        let out = code
        if (settings.showCountry && language.country_code) out += " · " + language.country_code
        if (imeBadge !== "") out += " · " + imeBadge
        return out
    }
    glyph: settings.showIcon && !bar.vertical ? "\ue765" : ""
    accent: kit.teal
    foreground: kit.onFill
    Accessible.name: "Keyboard input, " + (language.full_name || code) + (activeImeMode ? (", " + activeImeMode.label) : "")

    Component.onCompleted: Shell.setImeWatching(1)
    Component.onDestruction: Shell.setImeWatching(-1)

    // Middle-click on bar chip flips the primary IME mode (e.g. あ ↔ A) without opening the popup
    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: chip.togglePrimaryIme()
    }

    // Save the foreground window before the popup can take keyboard focus.
    onOpened: {
        rememberedHwnd = Number(Shell.pasteTarget.window?.hwnd || Shell.imeState?.hwnd || 0)
        keyboard.rememberWindow()
        keyboard.refresh()
        if (imeSupported) Shell.queryIme(rememberedHwnd)
    }

    details: Column {
        spacing: 10

        // Dedicated IME input method switcher (shown automatically when active language supports IME)
        Rectangle {
            objectName: "keyboard-ime-section"
            visible: chip.imeSupported && chip.imeModes.length > 0
            width: parent.width
            implicitHeight: imeCol.implicitHeight + 20
            radius: 10
            color: chip.kit.inset
            border.width: 2; border.color: chip.kit.ink

            Column {
                id: imeCol
                x: 10; y: 10
                width: parent.width - 20
                spacing: 8

                Item {
                    width: parent.width; height: 22
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "INPUT METHOD"
                        font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.7
                        color: chip.kit.secondary
                    }
                    Tag {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        look: chip.kit
                        fill: chip.kit.yellow
                        label: chip.activeImeMode ? (chip.activeImeMode.badge + "  " + chip.activeImeMode.label) : ""
                    }
                }

                // Primary 2-way toggle row (e.g. Hiragana あ / Alphanumeric A, Chinese 中 / English 英, Hangul 가 / English A)
                Row {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: chip.imeModes.filter(m => m.primary)
                        delegate: Raised {
                            required property var modelData
                            objectName: "ime-mode-" + modelData.id
                            look: chip.kit
                            width: Math.floor((parent.width - 8) / 2)
                            height: 36
                            label: modelData.badge + "  " + modelData.label
                            fill: chip.activeImeId === modelData.id ? chip.kit.yellow : chip.kit.paper
                            onClicked: chip.selectImeMode(modelData)
                        }
                    }
                }

                // Secondary IME modes (e.g. Japanese Katakana / Half-width / Full-width)
                Flow {
                    visible: chip.imeModes.some(m => !m.primary)
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: chip.imeModes.filter(m => !m.primary)
                        delegate: Raised {
                            required property var modelData
                            objectName: "ime-mode-" + modelData.id
                            look: chip.kit
                            height: 28
                            label: modelData.badge + " " + modelData.label
                            fill: chip.activeImeId === modelData.id ? chip.kit.yellow : chip.kit.face
                            onClicked: chip.selectImeMode(modelData)
                        }
                    }
                }
            }
        }

        Text {
            visible: layouts.count === 0
            width: parent.width; wrapMode: Text.Wrap
            text: "No keyboard layouts available."
            color: chip.kit.secondary; font: chip.kit.smallFont
        }
        ListView {
            id: layouts
            width: parent.width
            visible: count > 0
            height: Math.min(count * 58, 290, Math.max(58, (chip.bar.screen?.height ?? 800) - 244))
            clip: true; boundsBehavior: Flickable.StopAtBounds
            model: chip.keyboard.layouts
            ScrollBar.vertical: BrutScrollBar { look: chip.kit; visible: layouts.contentHeight > layouts.height }
            delegate: AbstractButton {
                id: option
                required property var modelData
                required property int index
                objectName: "keyboard-layout-" + index
                width: layouts.width - (layouts.contentHeight > layouts.height ? 16 : 0)
                height: 58; padding: 0; bottomPadding: 6
                Accessible.name: modelData.name + ", " + modelData.layout
                Accessible.checkable: true; Accessible.checked: !!modelData.current
                onVisualFocusChanged: if (visualFocus) layouts.positionViewAtIndex(index, ListView.Contain)
                onClicked: {
                    const target = modelData.id
                    chip.closePopup()
                    chip.keyboard.activate(target)
                }
                background: Rectangle {
                    anchors.top: parent.top; width: option.width
                    implicitHeight: 52
                    color: option.modelData.current ? chip.kit.teal : option.hovered ? chip.kit.highlight : chip.kit.face
                    radius: 8; border.color: chip.kit.ink; border.width: option.visualFocus ? 3 : 1
                }
                contentItem: Item {
                    readonly property color ink: Skin.readable(option.background.color, chip.kit.text)
                    Tag {
                        x: 10; anchors.verticalCenter: parent.verticalCenter
                        label: option.modelData.code || "—"
                        fill: chip.kit.yellow; look: chip.kit
                    }
                    Column {
                        x: 70; width: parent.width - 104; anchors.verticalCenter: parent.verticalCenter
                        Text {
                            width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                            text: option.modelData.name; color: option.contentItem.ink; font: chip.kit.strongFont
                        }
                        Text {
                            width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
                            text: option.modelData.layout; color: option.contentItem.ink; font: chip.kit.smallFont
                        }
                    }
                    Text {
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        text: "✓"; visible: !!option.modelData.current
                        font: chip.kit.strongFont; color: option.contentItem.ink
                    }
                }
            }
        }
        Raised {
            look: chip.kit; width: parent.width; label: "Language settings"; glyph: "\ue713"
            onClicked: { chip.closePopup(); Qt.openUrlExternally("ms-settings:regionlanguage") }
        }
    }
}
