pragma ComponentBehavior: Bound
import QtQuick
import "../components"
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

Column {
    id: page
    objectName: "control-center-settings"
    required property var win
    readonly property var screenshot: Model.screenshotSettings(win.draft)
    function updateScreenshot(patch) {
        win.setValue(win.draft, "screenshot", Object.assign({ mode: screenshot.mode, command: screenshot.command }, patch))
    }
    DashboardShortcutEditor {
        id: customEditor
        kit: page.win.kit
        headingPrefix: "custom control"
        onSaved: entry => {
            const draft = page.win.draft
            const cfg = Model.quickControlSettings(draft)
            const creating = !cfg.shortcuts.some(s => s.id === entry.id)
            cfg.shortcuts = cfg.shortcuts.filter(s => s.id !== entry.id).concat(entry)
            draft.quickControl = cfg
            if (creating) draft.quickTiles = Model.tileOrder(draft).concat(entry.id)
            page.win.refresh()
        }
    }

    function deleteControl(id) {
        const draft = win.draft
        const cfg = Model.quickControlSettings(draft)
        cfg.actions = cfg.actions.filter(key => key !== id)
        cfg.shortcuts = cfg.shortcuts.filter(s => s.id !== id)
        draft.quickControl = cfg
        draft.quickTiles = Model.tileOrder(draft).filter(key => key !== id)
        if (draft.tileSizes) delete draft.tileSizes[id]
        win.refresh()
    }

    component Group: Rectangle {
        id: groupBox
        default property alias childrenHere: inner.data
        property string heading: ""
        width: parent.width
        implicitHeight: inner.implicitHeight + 36
        color: page.win.kit.face
        border.color: page.win.kit.ink
        border.width: 2
        radius: 14
        Column {
            id: inner
            x: 20; y: 16
            width: parent.width - 40
            spacing: 14
            Text { color: page.win.kit.text; font: page.win.kit.titleFont; visible: text !== ""; text: groupBox.heading }
        }
    }
    spacing: 16
    Group {
        heading: "Quick settings"
        Text { color: page.win.kit.secondary; font: page.win.kit.strongFont; wrapMode: Text.WordWrap; width: parent.width; text: "Drag the grip or use the arrows to reorder. Click a size to cycle through compact, standard and wide tiles." }
        Flow {
            id: tileGrid
            width: parent.width
            spacing: 12
            property int target: -1
            function hit(x, y) {
                for (let i = 0; i < arrangement.count; i++) {
                    const t = arrangement.itemAt(i)
                    if (x >= t.x && x <= t.x + t.width && y >= t.y && y <= t.y + t.height) return i
                }
                return -1
            }
            Repeater {
                id: arrangement
                model: Model.tileOrder(page.win.draft)
                delegate: Rectangle {
                    id: entry
                    required property int index
                    required property string modelData
                    readonly property int span: Model.tileSpan(page.win.draft, modelData)
                    width: Math.floor((tileGrid.width + 12) * span / 4) - 12
                    height: 96; radius: 10
                    color: tileGrid.target === index ? page.win.kit.highlight : page.win.kit.inset
                    border.width: 2; border.color: page.win.kit.ink
                    Behavior on color { ColorAnimation { duration: Motion.ms(100) } }
                    function moveTo(target) {
                        if (target < 0 || index === target) return
                        const order = Model.tileOrder(page.win.draft).slice()
                        order.splice(index, 1)
                        order.splice(target, 0, modelData)
                        page.win.setValue(page.win.draft, "quickTiles", order)
                    }
                    Row {
                        x: 10; y: 10; spacing: 8
                        Text {
                            text: "⠿"; color: page.win.kit.text; font.pixelSize: 18
                            width: 16; anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            width: entry.width - 44; text: Model.tileTitle(page.win.draft, entry.modelData); textFormat: Text.PlainText
                            elide: Text.ElideRight; font: page.win.kit.strongFont; color: page.win.kit.text
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    MouseArea {
                        x: 0; y: 0; width: parent.width; height: 42
                        objectName: "grip-" + entry.modelData
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        preventStealing: true
                        onPositionChanged: mouse => {
                            if (!pressed) return
                            const point = mapToItem(tileGrid, mouse.x, mouse.y)
                            tileGrid.target = tileGrid.hit(point.x, point.y)
                        }
                        onCanceled: tileGrid.target = -1
                        onReleased: {
                            const target = tileGrid.target
                            tileGrid.target = -1
                            entry.moveTo(target)
                        }
                    }
                    Row {
                        x: 9; y: 49; spacing: entry.span === 1 && entry.width < 158 ? 4 : 6
                        Raised {
                            look: page.win.kit
                            objectName: "size-" + entry.modelData
                            width: entry.span === 1 ? 28 : 102
                            label: entry.span === 1 ? "S" : Model.tileSize(page.win.draft, entry.modelData)
                            Accessible.name: Model.tileTitle(page.win.draft, entry.modelData) + " size " + Model.tileSize(page.win.draft, entry.modelData)
                            fill: page.win.kit.accent
                            onClicked: {
                                const sizes = Model.tileSizes
                                const i = sizes.indexOf(Model.tileSize(page.win.draft, entry.modelData))
                                const next = Object.assign({}, page.win.draft.tileSizes ?? {}, { [entry.modelData]: sizes[(i+1)%3] })
                                page.win.setValue(page.win.draft, "tileSizes", next)
                            }
                        }
                        Repeater {
                            model: [-1, 1, 0]
                            delegate: Raised {
                                look: page.win.kit
                                required property int modelData
                                width: entry.span === 1 && entry.width < 158 ? 25 : 30
                                label: modelData < 0 ? "←" : modelData > 0 ? "→" : "×"
                                Accessible.name: modelData < 0 ? "Move earlier" : modelData > 0 ? "Move later" : "Remove"
                                enabled: entry.index + modelData >= 0 && entry.index + modelData < Model.tileOrder(page.win.draft).length
                                onClicked: {
                                    if (modelData) entry.moveTo(entry.index + modelData)
                                    else page.win.askConfirm(
                                        "Remove quick tile?",
                                        "Remove \"" + Model.tileTitle(page.win.draft, entry.modelData) + "\" from the Control Center grid?",
                                        "Remove tile",
                                        () => page.win.setValue(page.win.draft, "quickTiles", Model.tileOrder(page.win.draft).filter(t => t !== entry.modelData))
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
        Flow {
            width: parent.width; spacing: 12
            Repeater {
                model: Model.availableTiles(page.win.draft).filter(t => !Model.tileOrder(page.win.draft).includes(t))
                delegate: Raised {
                    look: page.win.kit
                    required property string modelData
                    label: "+ " + Model.tileTitle(page.win.draft, modelData)
                    objectName: "quick-add-" + modelData
                    fill: page.win.kit.green
                    onClicked: page.win.setValue(page.win.draft, "quickTiles", Model.tileOrder(page.win.draft).concat(modelData))
                }
            }
        }
    }
    Group {
        heading: "Screenshot"
        Row {
            width: parent.width; spacing: 14
            BrutCombo {
                id: shotMode
                objectName: "controls-screenshot-mode"
                look: page.win.kit
                width: Math.min(220, parent.width * 0.42)
                Accessible.name: "Screenshot action"
                model: Model.screenshotModes
                labelFormatter: item => item.label
                currentIndex: model.findIndex(item => item.id === page.screenshot.mode)
                onActivated: i => page.updateScreenshot({ mode: model[i].id })
            }
            Text {
                width: parent.width - shotMode.width - parent.spacing
                anchors.verticalCenter: parent.verticalCenter
                wrapMode: Text.WordWrap; font: page.win.kit.smallFont; color: page.win.kit.secondary
                text: "Shared by Control Center, its hotzone and Quick Control. Bar images are saved in Pictures / YASB_Screenshots."
            }
        }
        BrutField {
            objectName: "controls-screenshot-command"
            visible: page.screenshot.mode === "command"
            look: page.win.kit; width: parent.width
            Accessible.name: "Screenshot command"
            placeholderText: "Executable or command, including any capture arguments"
            text: page.screenshot.command
            onTextEdited: page.updateScreenshot({ command: text })
        }
    }
    Group {
        heading: "Custom controls"
        Text {
            width: parent.width; wrapMode: Text.WordWrap
            font: page.win.kit.strongFont; color: page.win.kit.secondary
            text: "New controls appear in the grid above. Add them to Quick Control separately. Editing a command updates both panels."
        }
        Raised {
            objectName: "cc-new-custom"
            look: page.win.kit; label: "+ Custom control"; fill: page.win.kit.green
            onClicked: customEditor.edit(null)
        }
        Repeater {
            model: Model.customControls(page.win.draft)
            delegate: Row {
                id: control
                required property var modelData
                width: parent.width; spacing: 8
                Column {
                    width: parent.width - editControl.width - deleteControl.width - 16
                    Text {
                        text: control.modelData.name; textFormat: Text.PlainText; elide: Text.ElideRight
                        width: parent.width; font: page.win.kit.strongFont; color: page.win.kit.text
                    }
                    Text {
                        text: control.modelData.command; textFormat: Text.PlainText; elide: Text.ElideMiddle
                        width: parent.width; font: page.win.kit.smallFont; color: page.win.kit.secondary
                    }
                }
                Raised {
                    id: editControl
                    look: page.win.kit; label: "Edit"; fill: page.win.kit.sky
                    Accessible.name: "Edit " + control.modelData.name
                    onClicked: customEditor.edit(control.modelData)
                }
                Raised {
                    id: deleteControl
                    look: page.win.kit; label: "Delete"; fill: page.win.kit.coral
                    Accessible.name: "Delete " + control.modelData.name
                    onClicked: {
                        const key = control.modelData.id
                        page.win.askConfirm("Delete custom control?", "Remove this command from both panels?",
                            "Delete", () => page.deleteControl(key))
                    }
                }
            }
        }
    }
    Group {
        heading: "Open the panel"
        Text { color: page.win.kit.secondary; font: page.win.kit.strongFont; wrapMode: Text.WordWrap; width: parent.width; text: "Right-click a bar gap and choose Control Center, or add Control center to any bar for one-click access." }
        Raised { look: page.win.kit; label: "Arrange bar widgets"; fill: page.win.kit.accent; onClicked: page.win.page = 1 }
    }
}
