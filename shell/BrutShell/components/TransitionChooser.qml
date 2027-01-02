pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../BrutKit"
import "../Model.js" as Model

Column {
    id: controls
    required property Look kit
    required property var profile
    required property string prefix
    signal patch(var changes)
    spacing: 12

    Grid {
        width: parent.width
        columns: 4
        columnSpacing: 8
        rowSpacing: 8

        Repeater {
            model: Model.transitionChoices
            delegate: Raised {
                required property var modelData
                readonly property bool active: controls.profile.transition === modelData.id
                objectName: controls.prefix + "-tr-shared-" + (modelData.id || "none")
                look: controls.kit
                width: Math.floor((parent.width - 24) / 4)
                height: 36
                glyph: active ? "\ue73e" : ""
                label: modelData.name
                fill: active
                    ? (modelData.id === "random" ? controls.kit.pink : controls.kit.yellow)
                    : controls.kit.paper
                onClicked: controls.patch({ transition: modelData.id })
            }
        }
    }

    Column {
        visible: controls.profile.transition !== ""
        width: parent.width
        spacing: 6
        RowLayout {
            width: parent.width
            Text { text: "Duration"; color: controls.kit.text; font: controls.kit.strongFont }
            Item { Layout.fillWidth: true }
            Tag { look: controls.kit; fill: controls.kit.inset; label: controls.profile.duration + " ms" }
        }
        RowLayout {
            width: parent.width
            spacing: 10
            BrutSlider {
                objectName: controls.prefix + "-duration-slider"
                Layout.fillWidth: true
                look: controls.kit
                from: 0; to: 3000; stepSize: controls.prefix === "wp" ? 50 : 10
                value: controls.profile.duration
                Accessible.name: "Transition duration in milliseconds"
                onMoved: controls.patch({ duration: Math.round(value) })
            }
            BrutField {
                objectName: controls.prefix + "-duration"
                Layout.preferredWidth: 68
                horizontalAlignment: TextInput.AlignHCenter
                leftPadding: 6; rightPadding: 6
                look: controls.kit
                Accessible.name: "Transition duration ms"
                text: String(controls.profile.duration)
                validator: IntValidator { bottom: 0; top: 3000 }
                onTextEdited: if (acceptableInput) controls.patch({ duration: Number(text) })
                onEditingFinished: text = Qt.binding(() => String(controls.profile.duration))
            }
        }
    }
}
