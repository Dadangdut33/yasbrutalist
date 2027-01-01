pragma ComponentBehavior: Bound
import QtQuick
import "../../Model.js" as Model
import "../../../BrutKit"

Flow {
    required property Look kit
    id: seg
    required property var values
    required property var currentValue
    required property string optionKey
    required property string widgetName
    signal picked(var val)
    width: parent.width
    spacing: 8
    Repeater {
        model: seg.values
        delegate: Raised {
            required property var modelData
            objectName: "pill-" + seg.widgetName + "-" + seg.optionKey + "-" + String(modelData)
            look: seg.kit
            height: 32
            label: Model.formatOptionValue(seg.optionKey, modelData)
            fill: seg.currentValue === modelData ? seg.kit.yellow : seg.kit.paper
            onClicked: seg.picked(modelData)
        }
    }
}
