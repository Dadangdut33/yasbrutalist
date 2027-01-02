pragma ComponentBehavior: Bound
import QtQuick
import "../../../BrutKit"
import "../../../BrutSkin"
import "../../Model.js" as Model

Column {
    id: editor
    required property Look kit
    required property string widget
    required property var options
    property string metric: ""
    readonly property var rows: Model.sensorOptions(widget, options).filter(s =>
        !metric || (metric === "gpu" ? s.device.startsWith("gpu") : s.device === metric))
    signal edited(var sensors)
    spacing: 8

    function setOption(key, field, value) {
        const sensors = Object.assign({}, options.sensors ?? {})
        sensors[key] = Object.assign({}, sensors[key] ?? {}, {[field]: value})
        edited(sensors)
    }

    Repeater {
        model: editor.rows
        delegate: Rectangle {
            id: card
            required property var modelData
            readonly property string displayMode: Model.meterMode(editor.options, { sensor: modelData })
            width: editor.width
            height: content.implicitHeight + 20
            radius: 9
            color: editor.kit.face
            border.width: 2
            border.color: editor.kit.ink
            function set(field, value) { editor.setOption(modelData.key, field, value) }
            Column {
                id: content
                x: 12; y: 10; width: parent.width - 24
                spacing: 8
                Item {
                    width: parent.width; height: 30
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        font: editor.kit.strongFont
                        text: card.modelData.title + " (" + card.modelData.unit + ")"
                        color: editor.kit.text
                    }
                    BrutSwitch {
                        objectName: "toggle-" + card.modelData.key
                        activeFocusOnTab: true
                        Keys.onSpacePressed: clicked()
                        look: editor.kit
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        Accessible.name: "Show " + card.modelData.title
                        checked: card.modelData.enabled
                        onClicked: card.set("enabled", !checked)
                    }
                }
                Loader {
                    active: card.modelData.enabled
                    visible: active
                    width: parent.width
                    sourceComponent: Flow {
                        spacing: 8
                        BrutCombo {
                            look: editor.kit
                            width: 145
                            objectName: "mode-" + card.modelData.key
                            model: Model.meterModes
                            currentIndex: model.indexOf(card.modelData.mode)
                            Accessible.name: card.modelData.title + " display"
                            onActivated: i => card.set("mode", model[i])
                        }
                        BrutCombo {
                            look: editor.kit
                            width: 125
                            visible: card.displayMode !== "value only" && card.displayMode !== "text"
                            model: [{glyph:"\ue9ca", name:"Heat"}, {glyph:"\ue945", name:"Power"}].concat(Model.performanceIcons.cpu)
                            currentIndex: model.findIndex(x => x.glyph === card.modelData.icon)
                            labelFormatter: item => item.name
                            Accessible.name: card.modelData.title + " icon"
                            onActivated: i => card.set("icon", model[i].glyph)
                        }
                        BrutCombo {
                            look: editor.kit
                            width: 110
                            model: card.modelData.power ? [10,25,50,100,150,250,350,500,750,1000] : [60,80,100,120]
                            currentIndex: model.indexOf(card.modelData.scale)
                            labelFormatter: value => "Max " + value + card.modelData.unit
                            Accessible.name: "Graph and ring scale"
                            onActivated: i => card.set("scale", model[i])
                        }
                        BrutCombo {
                            look: editor.kit
                            width: 112
                            model: [""].concat(Model.colors)
                            currentIndex: model.indexOf(card.modelData.color)
                            labelFormatter: value => value || "Default"
                            fallbackText: card.modelData.color
                            Accessible.name: card.modelData.title + " color"
                            onActivated: i => card.set("color", model[i])
                        }
                        ColorPickButton {
                            look: editor.kit
                            dialogTitle: card.modelData.title + " color"
                            currentColor: Model.resolvedColor(Skin.current, card.modelData.color, "text")
                            onPicked: hex => card.set("color", hex)
                        }
                        Rectangle {
                            width: sample.implicitWidth + 20
                            height: 34; radius: 8
                            color: editor.kit.face
                            border.width: 2; border.color: editor.kit.ink
                            Meter {
                                id: sample
                                anchors.centerIn: parent
                                vertical: false
                                name: card.modelData.label
                                objectName: "sensor-sample-" + card.modelData.key
                                mode: card.displayMode
                                glyph: card.modelData.icon
                                label: (card.modelData.power ? 75 : 56) + card.modelData.unit
                                percent: Math.min(100, (card.modelData.power ? 7500 : 5600) / card.modelData.scale)
                                samples: [32, 40, 45, 34, 62, 30, 36, 44, 24, 32, 55, 48, 60]
                                ink: Model.resolvedColor(Skin.current, card.modelData.color, "text")
                                iconFont: editor.kit.iconFont
                                labelFont: editor.kit.smallFont
                            }
                        }
                    }
                }
            }
        }
    }
}
