pragma ComponentBehavior: Bound
import QtQuick
import "../../../BrutKit"
import "../../../BrutSkin"
import "../../Model.js" as Model

Column {
    id: editor
    required property Look kit
    required property string appId
    required property var overrides
    signal edited(var values)
    property string token: "accent"
    readonly property string source: overrides[token] ?? token
    readonly property bool custom: source.startsWith("#")
    readonly property int count: Object.keys(overrides).length
    spacing: 6

    function assign(value) {
        const next = Object.assign({}, overrides)
        if (value === token) delete next[token]
        else next[token] = value
        edited(next)
    }

    Text {
        text: "Export colors" + (editor.count ? "  ·  " + editor.count + " changed" : "")
        font: editor.kit.strongFont
        color: editor.kit.text
    }
    Text {
        width: parent.width
        wrapMode: Text.WordWrap
        text: "Choose a variable, then a palette color to follow. Click the swatch to pin a fixed color. Each app uses a subset of these variables."
        font: editor.kit.smallFont
        color: editor.kit.secondary
    }
    Flow {
        width: parent.width
        spacing: 8
        BrutCombo {
            look: editor.kit
            width: 128
            Accessible.name: "Export variable"
            model: Model.exportTokens
            currentIndex: model.indexOf(editor.token)
            labelFormatter: key => key + (editor.overrides[key] ? " •" : "")
            onActivated: i => editor.token = model[i]
        }
        BrutCombo {
            look: editor.kit
            objectName: "export-source-" + editor.appId
            width: 132
            Accessible.name: "Palette color"
            model: Model.exportTokens
            currentIndex: model.indexOf(editor.source)
            fallbackText: editor.source
            onActivated: i => editor.assign(model[i])
        }
        ColorPickButton {
            look: editor.kit
            objectName: "export-color-" + editor.appId
            dialogTitle: "Pin " + editor.token + " for " + editor.appId
            currentColor: editor.custom ? editor.source : (Skin.current[editor.source] ?? editor.kit.accent)
            onPicked: hex => editor.assign(hex)
        }
        Raised {
            look: editor.kit
            label: "Reset"
            enabled: editor.source !== editor.token
            onClicked: editor.assign(editor.token)
        }
        Raised {
            look: editor.kit
            label: "Reset all"
            enabled: editor.count > 0
            onClicked: editor.edited({})
        }
    }
}
