pragma ComponentBehavior: Bound
import QtQuick
import "../../shell/BrutKit"
import "../../shell/BrutShell/Model.js" as Model

Column {
    id: picker
    required property Look kit
    required property string kind
    required property var config
    required property var options
    property bool compact: false
    readonly property bool forLyrics: kind === "lyrics"
    readonly property string field: kind + "App"
    readonly property string title: forLyrics ? "Lyrics" : "Media player"
    readonly property string primary: config[field] ?? ""
    readonly property string rule: config[kind + "Rule"]
    readonly property bool popupOpen: primaryCombo.popup.visible
    property bool custom: false
    signal edited(var patch)
    spacing: compact ? 6 : 9

    function resetInput() {
        custom = false
        customInput.text = primary
    }
    function setPrimary(value) {
        edited({[field]: value})
    }
    Item {
        width: parent.width; height: picker.compact ? 26 : 30
        Text {
            anchors { left: parent.left; right: rules.left; rightMargin: 5; verticalCenter: parent.verticalCenter }
            text: picker.title
            font: picker.kit.strongFont; color: picker.kit.text
            elide: Text.ElideRight
        }
        Row {
            id: rules
            anchors.right: parent.right; spacing: 5
            Repeater {
                model: ["priority", "enforce"]
                delegate: Raised {
                    required property string modelData
                    objectName: picker.compact ? "runtime-" + picker.kind + "-rule-" + modelData
                        : "lyrics-" + picker.kind + "Rule-" + modelData
                    look: picker.kit; height: picker.compact ? 23 : 27
                    label: modelData === "priority" ? "Priority" : "Enforce"
                    fill: picker.rule === modelData ? (modelData === "priority" ? picker.kit.yellow : picker.kit.coral) : picker.kit.face
                    onClicked: picker.edited({[picker.kind + "Rule"]: modelData})
                }
            }
        }
    }

    BrutCombo {
        id: primaryCombo
        objectName: picker.compact ? "runtime-" + picker.kind + "-combo" : "source-combo-" + picker.field
        width: parent.width
        look: picker.kit
        Accessible.name: picker.title + " app"
        model: {
            const list = [{value:"", label:picker.forLyrics ? "Follow media player" : "Auto (any active app)"}].concat(picker.options)
            if (picker.primary && !list.some(o => o.value.toLowerCase() === picker.primary.toLowerCase()))
                list.push({value:picker.primary, label:picker.primary})
            list.push({custom:true, label:"Custom app…"})
            return list
        }
        labelFormatter: item => item?.label ?? ""
        // The live app list can change after ComboBox initializes. Always resolve the
        // choice against the current options, including an offline saved app.
        readonly property int selected: picker.custom ? model.length - 1
            : model.findIndex(o => o.value?.toLowerCase() === picker.primary.toLowerCase())
        // ComboBox resets its index on model replacement even when selected
        // has the same numeric value. Reconcile after the model reset as well.
        function restoreSelection() {
            if (selected >= 0 && currentIndex !== selected) currentIndex = selected
        }
        onModelChanged: Qt.callLater(restoreSelection)
        onSelectedChanged: restoreSelection()
        Component.onCompleted: restoreSelection()
        onActivated: index => {
            const item = model[index]
            if (!item) return
            picker.custom = !!item.custom
            if (picker.custom) {
                customInput.text = picker.primary
                customInput.forceActiveFocus()
                customInput.selectAll()
            } else {
                picker.setPrimary(item.value)
            }
        }
    }
    BrutField {
        id: customInput
        objectName: picker.compact ? "runtime-" + picker.kind + "-source" : "source-" + picker.field
        width: parent.width; look: picker.kit
        visible: picker.custom
        placeholderText: "App name, process or AppUserModelId"
        Accessible.name: "Custom " + picker.title + " app"
        onTextEdited: {
            picker.custom = true
            picker.setPrimary(text)
        }
    }
    function currentApp() { return custom ? customInput.text.trim() : primary }

    Text {
        visible: !picker.compact
        width: parent.width; wrapMode: Text.Wrap
        font: picker.kit.smallFont; color: picker.kit.secondary
        text: !picker.primary ? (picker.forLyrics ? "Uses the media player's app and rule." : "Uses the active Windows media session.")
            : picker.rule === "enforce" ? "Wait for this app. Other players are ignored."
            : "Prefers the selected app when available."
    }
}
