pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../BrutKit"

Column {
    id: control
    required property Look kit
    required property var cache
    required property int limit
    signal limitEdited(int value)
    spacing: 10

    RowLayout {
        width: parent.width
        spacing: 10
        Text { text: "Maximum palettes"; font: control.kit.strongFont; color: control.kit.text }
        BrutSlider {
            objectName: "matugen-cache-limit"
            Layout.fillWidth: true
            look: control.kit
            from: 0; to: 1000; stepSize: 1
            value: control.limit
            Accessible.name: "Maximum cached palettes"
            onMoved: control.limitEdited(Math.round(value))
        }
        BrutField {
            objectName: "matugen-cache-max"
            Layout.preferredWidth: 76
            look: control.kit
            text: String(control.limit)
            Accessible.name: "Maximum cached palettes"
            validator: IntValidator { bottom: 0; top: 1000 }
            onEditingFinished: {
                if (acceptableInput) control.limitEdited(Number(text))
                text = Qt.binding(() => String(control.limit))
            }
        }
    }
    RowLayout {
        width: parent.width
        spacing: 8
        Tag {
            objectName: "matugen-cache-count"
            look: control.kit; fill: control.kit.sky
            label: control.cache.limit ? control.cache.entries.length + " / " + control.cache.limit + " cached" : "Cache off"
        }
        Tag {
            objectName: "matugen-cache-size"
            look: control.kit; fill: control.kit.yellow
            label: control.cache.sizeLabel
        }
        Item { Layout.fillWidth: true }
        Raised {
            objectName: "matugen-cache-clear"
            look: control.kit; fill: control.kit.face
            glyph: "\ue74d"; label: "Clear cache"
            enabled: control.cache.entries.length > 0 || control.cache.writeFailed
            onClicked: control.cache.clear()
        }
    }
    Text {
        width: parent.width
        wrapMode: Text.WordWrap
        font: control.kit.smallFont
        color: control.kit.secondary
        text: control.cache.writeFailed ? "Could not save the palette cache to disk."
            : control.limit === 0 ? "Applying a limit of 0 clears the cache and turns off caching."
            : "Least recently used palettes are removed first. If you replace an image at the same path, use Generate now to refresh its colors."
    }
}
