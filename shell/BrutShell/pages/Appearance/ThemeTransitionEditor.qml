pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../../BrutKit"
import "../../../BrutSkin"
import "../../components"
import "../../Model.js" as Model

Column {
    id: editor
    required property Look kit
    required property var profile
    signal edited(var value)
    spacing: 14

    function update(changes) {
        edited(Object.assign({}, profile, changes))
        if (changes.transition !== undefined) Qt.callLater(preview.play)
    }

    RowLayout {
        width: parent.width
        spacing: 14
        ThemeTransitionPreview {
            id: preview
            Layout.fillWidth: true
            profile: editor.profile
            kit: editor.kit
        }
        Raised {
            objectName: "theme-transition-preview"
            look: editor.kit
            label: "Preview"
            glyph: "\ue768"
            height: 36
            fill: editor.kit.sky
            onClicked: preview.play()
        }
    }

    TransitionChooser {
        width: parent.width
        prefix: "theme"
        kit: editor.kit
        profile: editor.profile
        onPatch: changes => editor.update(changes)
    }
    Text {
        visible: Motion.speed !== 1 && editor.profile.transition !== ""
        color: editor.kit.secondary
        font: editor.kit.smallFont
        text: Motion.speed === 0 ? "Animation speed is Off. Theme changes are instant."
            : "With the current animation speed this takes " + Motion.ms(editor.profile.duration) + " ms."
    }
    TransitionPool {
        width: parent.width
        visible: editor.profile.transition === "random"
        prefix: "theme"
        kit: editor.kit
        profile: editor.profile
        onPatch: changes => editor.update(changes)
    }
    RowLayout {
        width: parent.width
        visible: editor.profile.transition === "random"
        Text {
            Layout.fillWidth: true
            text: "Different random effect on each monitor"
            font: editor.kit.strongFont
            color: editor.kit.text
        }
        BrutSwitch {
            objectName: "theme-effect-per-monitor"
            look: editor.kit
            Accessible.name: "Different random effect on each monitor"
            activeFocusOnTab: true
            Keys.onSpacePressed: clicked()
            Keys.onReturnPressed: clicked()
            checked: editor.profile.differentTransitionPerMonitor
            onClicked: editor.update({ differentTransitionPerMonitor: !checked })
        }
    }
}
