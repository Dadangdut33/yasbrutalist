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

    function togglePoolItem(currentPool, trId) {
        const list = Array.isArray(currentPool) ? currentPool.slice() : Model.allTransitionIds.slice()
        const idx = list.indexOf(trId)
        if (idx >= 0) {
            if (list.length <= 1) return list
            list.splice(idx, 1)
        } else {
            list.push(trId)
        }
        return list
    }

    RowLayout {
        width: parent.width
        spacing: 10
        Column {
            Layout.fillWidth: true
            spacing: 2
            Text {
                text: "Random effects"
                font: controls.kit.titleFont; color: controls.kit.text
            }
            Text {
                text: (controls.profile.randomPool?.length ?? 0) + " of " + Model.allTransitionIds.length + " effects selected"
                font: controls.kit.smallFont; color: controls.kit.secondary
            }
        }
        Raised {
            look: controls.kit; height: 30
            objectName: controls.prefix + "-pool-all"
            label: "Select all"
            fill: controls.kit.paper
            onClicked: controls.patch({ randomPool: Model.allTransitionIds.slice() })
        }
        Raised {
            look: controls.kit; height: 30
            objectName: controls.prefix + "-pool-first"
            label: "Only first"
            fill: controls.kit.paper
            onClicked: controls.patch({ randomPool: [Model.allTransitionIds[0]] })
        }
    }

    Grid {
        width: parent.width
        columns: 4
        columnSpacing: 8
        rowSpacing: 8

        Repeater {
            model: Model.transitionEffects
            delegate: Raised {
                required property var modelData
                readonly property bool included: (controls.profile.randomPool ?? Model.allTransitionIds).includes(modelData.id)
                objectName: controls.prefix + "-pool-shared-" + modelData.id
                look: controls.kit
                width: Math.floor((parent.width - 24) / 4)
                height: 34
                glyph: included ? "\ue73e" : ""
                label: modelData.name
                fill: included ? controls.kit.green : controls.kit.inset
                onClicked: controls.patch({ randomPool: controls.togglePoolItem(controls.profile.randomPool, modelData.id) })
            }
        }
    }
}
