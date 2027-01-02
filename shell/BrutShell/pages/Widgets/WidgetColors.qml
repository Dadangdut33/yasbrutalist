pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../../BrutSkin"
import "../../Model.js" as Model
import "../../../BrutKit"

Column {
    required property var page
    width: parent.width
    spacing: 14
    // Network traffic per-direction speed colors (Download / Upload)
    Column {
        id: ntColorsSec
        objectName: "network-speed-colors"
        visible: Model.widgetType(page.activeWidget) === "NetworkTraffic"
        width: parent.width
        spacing: 10

        Rectangle { width: parent.width; height: 2; color: page.kit.ink; opacity: 0.15 }

        Text {
            text: "Speed colors"
            font: page.kit.strongFont
            color: page.kit.text
        }

        Repeater {
            model: [
                { key: "downloadColor", label: "Download speed (↓)", fallback: "green" },
                { key: "uploadColor", label: "Upload speed (↑)", fallback: "coral" }
            ]
            delegate: Column {
                id: ntRow
                required property var modelData
                readonly property string chosen: String(page.bar.settings[page.activeWidget]?.[modelData.key] ?? "")
                width: ntColorsSec.width
                spacing: 6

                Row {
                    width: parent.width
                    spacing: 8
                    Text {
                        width: Math.max(110, parent.width - 230)
                        anchors.verticalCenter: parent.verticalCenter
                        text: ntRow.modelData.label
                        font: page.kit.smallFont
                        color: page.kit.secondary
                    }
                    Raised {
                        objectName: "nt-auto-" + ntRow.modelData.key
                        look: page.kit
                        height: 28; width: 64
                        label: "Auto"
                        fill: ntRow.chosen === "" ? page.kit.yellow : page.kit.paper
                        onClicked: page.setWidgetOption(page.activeWidget, ntRow.modelData.key, "")
                    }
                    BrutField {
                        objectName: "nt-color-" + ntRow.modelData.key
                        look: page.kit
                        width: 96
                        leftPadding: 8; rightPadding: 8
                        placeholderText: "#RRGGBB"
                        Accessible.name: ntRow.modelData.label + " hex"
                        text: ntRow.chosen ? String(Model.resolvedColor(Skin.current, ntRow.chosen, ntRow.modelData.fallback)) : ""
                        validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                        onTextEdited: if (acceptableInput) page.setWidgetOption(page.activeWidget, ntRow.modelData.key, text)
                    }
                    ColorPickButton {
                        look: page.kit
                        swatchSize: 28
                        currentColor: ntRow.chosen
                            ? Model.resolvedColor(Skin.current, ntRow.chosen, ntRow.modelData.fallback)
                            : Model.resolvedColor(Skin.current, ntRow.modelData.fallback, "text")
                        dialogTitle: "Pick " + ntRow.modelData.label.toLowerCase()
                        onPicked: hex => page.setWidgetOption(page.activeWidget, ntRow.modelData.key, hex)
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: Model.colors
                        delegate: Item {
                            id: ntSw
                            required property string modelData
                            readonly property bool picked: ntRow.chosen === modelData
                            width: 22; height: 22
                            Rectangle {
                                anchors.fill: parent
                                radius: 5
                                color: Model.resolvedColor(Skin.current, ntSw.modelData, "face")
                                border.width: ntSw.picked ? 3 : 1.5
                                border.color: ntSw.picked ? page.kit.accent : page.kit.ink
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.setWidgetOption(page.activeWidget, ntRow.modelData.key, ntSw.modelData)
                            }
                        }
                    }
                }
            }
        }
    }

    // Workspace tile colors (Focused, Displayed, Populated, Empty, Border) for all 4 workspace widgets
    Column {
        id: wsColorsSec
        objectName: "workspace-tile-colors"
        visible: ["WindowsDesktops", "KomorebiWorkspaces", "GlazewmWorkspaces", "MotionWmWorkspaces"].includes(page.activeWidget)
        width: parent.width
        spacing: 10

        Rectangle { width: parent.width; height: 2; color: page.kit.ink; opacity: 0.15 }

        Text {
            text: "Workspace tile colors"
            font: page.kit.strongFont
            color: page.kit.text
        }

        readonly property var wsRows: {
            const list = [
                { key: "focusedTone", label: "Focused / Active tile", fallback: "slab" }
            ]
            if (page.activeWidget === "GlazewmWorkspaces" || page.activeWidget === "MotionWmWorkspaces")
                list.push({ key: "activeTone", label: "Displayed (other monitor)", fallback: "sky" })
            list.push({ key: "populatedTone", label: "Populated (has windows)", fallback: "yellow" })
            list.push({ key: "emptyTone", label: "Empty workspace", fallback: "face" })
            list.push({ key: "borderTone", label: "Tile outline & shadow", fallback: "ink" })
            return list
        }

        Repeater {
            model: wsColorsSec.wsRows
            delegate: Column {
                id: wsRow
                required property var modelData
                readonly property string chosen: String(page.bar.settings[page.activeWidget]?.[modelData.key] ?? "")
                width: wsColorsSec.width
                spacing: 6

                Row {
                    width: parent.width
                    spacing: 8
                    Text {
                        width: Math.max(110, parent.width - 230)
                        anchors.verticalCenter: parent.verticalCenter
                        text: wsRow.modelData.label
                        font: page.kit.smallFont
                        color: page.kit.secondary
                    }
                    Raised {
                        look: page.kit
                        height: 28; width: 64
                        label: "Auto"
                        fill: wsRow.chosen === "" ? page.kit.yellow : page.kit.paper
                        onClicked: page.setWidgetOption(page.activeWidget, wsRow.modelData.key, "")
                    }
                    BrutField {
                        objectName: "ws-tone-" + wsRow.modelData.key
                        look: page.kit
                        width: 96
                        leftPadding: 8; rightPadding: 8
                        placeholderText: "#RRGGBB"
                        text: wsRow.chosen ? String(Model.resolvedColor(Skin.current, wsRow.chosen, wsRow.modelData.fallback)) : ""
                        validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                        onTextEdited: if (acceptableInput) page.setWidgetOption(page.activeWidget, wsRow.modelData.key, text)
                    }
                    ColorPickButton {
                        look: page.kit
                        swatchSize: 28
                        currentColor: wsRow.chosen
                            ? Model.resolvedColor(Skin.current, wsRow.chosen, wsRow.modelData.fallback)
                            : Model.resolvedColor(Skin.current, wsRow.modelData.fallback, "accent")
                        dialogTitle: "Pick " + wsRow.modelData.label.toLowerCase()
                        onPicked: hex => page.setWidgetOption(page.activeWidget, wsRow.modelData.key, hex)
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: Model.colors
                        delegate: Item {
                            id: wsSw
                            required property string modelData
                            readonly property bool picked: wsRow.chosen === modelData
                            width: 22; height: 22
                            Rectangle {
                                anchors.fill: parent
                                radius: 5
                                color: Model.resolvedColor(Skin.current, wsSw.modelData, "face")
                                border.width: wsSw.picked ? 3 : 1.5
                                border.color: wsSw.picked ? page.kit.accent : page.kit.ink
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.setWidgetOption(page.activeWidget, wsRow.modelData.key, wsSw.modelData)
                            }
                        }
                    }
                }
            }
        }
    }

    // Divider before colors
    Rectangle { width: parent.width; height: 2; color: page.kit.ink; opacity: 0.15 }

    // Visual swatch color customizer
    Column {
        width: parent.width
        spacing: 12

        Row {
            width: parent.width
            spacing: 8
            Text {
                width: Math.max(120, parent.width - 158)
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
                text: "Colors for " + Model.label(page.activeWidget) + " on this bar"
                font: page.kit.strongFont
                color: page.kit.text
            }
            Raised {
                objectName: "reset-widget-colors"
                look: page.kit
                height: 30; width: 150
                visible: !!(page.bar.paint?.[page.activeWidget] || page.bar.settings?.[page.activeWidget])
                label: "Reset to defaults"
                fill: page.kit.paper
                onClicked: {
                    if (page.bar.paint) {
                        delete page.bar.paint[page.activeWidget]
                        if (!Object.keys(page.bar.paint).length) delete page.bar.paint
                    }
                    delete page.bar.settings[page.activeWidget]
                    page.win.refresh()
                }
            }
        }

        Repeater {
            model: [
                { key: "background", label: "Chip background", fallback: "face" },
                { key: "foreground", label: "Text & icon", fallback: "text" }
            ]
            delegate: Column {
                id: colorRow
                required property var modelData
                readonly property string chosen: page.bar.paint?.[page.activeWidget]?.[modelData.key] ?? ""
                width: parent.width
                spacing: 8

                Row {
                    width: parent.width
                    spacing: 8
                    Text {
                        width: Math.max(96, parent.width - 224)
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                        text: colorRow.modelData.label
                        font: page.kit.smallFont
                        color: page.kit.secondary
                    }
                    Raised {
                        look: page.kit
                        height: 30; width: 68
                        label: "Auto"
                        fill: colorRow.chosen === "" ? page.kit.yellow : page.kit.paper
                        onClicked: page.setWidgetColor(page.activeWidget, colorRow.modelData.key, "")
                    }
                    BrutField {
                        objectName: "paint-" + page.activeWidget + "-" + colorRow.modelData.key
                        look: page.kit
                        width: 100
                        leftPadding: 10; rightPadding: 8
                        placeholderText: "#RRGGBB"
                        Accessible.name: colorRow.modelData.label + " hex"
                        text: colorRow.chosen ? String(Model.resolvedColor(Skin.current, colorRow.chosen, colorRow.modelData.fallback)) : ""
                        validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                        onTextEdited: if (acceptableInput) page.setWidgetColor(page.activeWidget, colorRow.modelData.key, text)
                        onEditingFinished: if (!acceptableInput) text = Qt.binding(() => colorRow.chosen
                            ? String(Model.resolvedColor(Skin.current, colorRow.chosen, colorRow.modelData.fallback)) : "")
                    }
                    ColorPickButton {
                        objectName: "picker-" + page.activeWidget + "-" + colorRow.modelData.key
                        look: page.kit
                        swatchSize: 30
                        anchors.verticalCenter: parent.verticalCenter
                        dialogTitle: Model.label(page.activeWidget) + " " + colorRow.modelData.label
                        currentColor: colorRow.modelData.key === "background"
                            ? page.resolvedChipBg(page.activeWidget)
                            : page.resolvedChipFg(page.activeWidget)
                        onPicked: hex => page.setWidgetColor(page.activeWidget, colorRow.modelData.key, hex)
                    }
                }
                Flow {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: Model.colors
                        delegate: AbstractButton {
                            id: sw
                            required property string modelData
                            width: 26; height: 26
                            Accessible.name: colorRow.modelData.label + " " + modelData
                            ToolTip.visible: hovered
                            ToolTip.text: modelData
                            ToolTip.delay: 250
                            onClicked: page.setWidgetColor(page.activeWidget, colorRow.modelData.key, modelData)
                            background: Rectangle {
                                radius: 6
                                color: Model.resolvedColor(Skin.current, sw.modelData, colorRow.modelData.fallback)
                                border.color: page.kit.ink
                                border.width: colorRow.chosen === sw.modelData ? 3 : sw.hovered ? 2 : 1
                            }
                        }
                    }
                }
            }
        }
    }
}
