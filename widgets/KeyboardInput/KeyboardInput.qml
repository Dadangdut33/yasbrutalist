pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import Yasb
import Yasb.Common
import "../BrutKit"
import "../BrutSkin"

StatusChip {
    id: chip
    heading: "Keyboard input"
    panelWidth: Math.min(340, (bar.screen?.width ?? 800) - (bar.vertical ? bar.width : 0) - 40)
    readonly property QtObject settings: QtObject {
        property bool showIcon: true
        property bool showCountry: false
    }
    readonly property KeyboardLanguage keyboard: KeyboardLanguage { updateInterval: 1000 }
    readonly property var language: keyboard.language ?? {}
    readonly property string code: String(language.language_code || language.iso_language_code || "—").toUpperCase()
    label: code + (settings.showCountry && !bar.vertical && language.country_code ? " · " + language.country_code : "")
    glyph: settings.showIcon && !bar.vertical ? "\ue765" : ""
    accent: kit.teal
    foreground: kit.onFill
    Accessible.name: "Keyboard input, " + (language.full_name || code)
    // Save the foreground window before the popup can take keyboard focus.
    onOpened: {
        keyboard.rememberWindow()
        keyboard.refresh()
    }

    details: Column {
        spacing: 10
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
