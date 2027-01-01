pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import "../../BrutKit"
import "../Model.js" as Model

Popup {
    id: editor
    required property Look kit
    signal saved(var entry)
    property var item: null
    property string headingPrefix: "dashboard shortcut"
    property string chosenIcon: ""
    property string imagePath: ""
    readonly property bool launch: !item || item.id.startsWith("launch:")
    readonly property bool valid: (!launch || (!!nameField.text.trim() && !!commandField.text.trim()))
        && (!imagePath || /^[a-z]:\/.+\.(png|svg|jpe?g|webp|ico)$/i.test(imagePath))
    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true; focus: true; padding: 20
    width: Math.min(536, (parent?.width ?? 576) - 40)
    closePolicy: Popup.CloseOnEscape
    background: Rectangle {
        color: editor.kit.paper; radius: 12; border.width: 3; border.color: editor.kit.ink
        Rectangle { width: parent.width; height: parent.height; x: 5; y: 5; radius: 12; z: -1; color: editor.kit.ink }
    }

    function edit(action) {
        item = action
        nameField.text = action?.name ?? ""
        commandField.text = action?.command ?? ""
        chosenIcon = action?.icon ?? ""
        imagePath = Model.photoPath(action?.image)
        open()
        if (launch) nameField.forceActiveFocus()
    }
    function submit() {
        if (!valid) return
        const entry = {id: item?.id ?? ("launch:" + Date.now())}
        if (launch) {
            entry.name = nameField.text.trim()
            entry.command = commandField.text.trim()
        }
        if (imagePath) entry.image = imagePath
        else if (chosenIcon) entry.icon = chosenIcon
        saved(entry)
        close()
    }
    FileDialog {
        id: browse
        property bool iconMode: false
        title: iconMode ? "Choose a shortcut icon" : "Choose an application or file"
        nameFilters: iconMode ? ["Images (*.png *.svg *.jpg *.jpeg *.webp *.ico)"] : ["Applications and scripts (*.exe *.lnk *.ps1 *.cmd *.bat)", "All files (*)"]
        onAccepted: {
            const path = Model.photoPath(selectedFile)
            if (iconMode) editor.imagePath = path
            else {
                commandField.text = '"' + path + '"'
                if (!nameField.text.trim()) nameField.text = path.split("/").pop().replace(/\.[^.]+$/, "")
            }
        }
    }
    contentItem: Column {
        spacing: 12
        Text {
            width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText
            font: editor.kit.titleFont; color: editor.kit.text
            text: !editor.item ? ("New " + editor.headingPrefix) : ("Edit " + editor.item.name)
        }
        BrutField {
            id: nameField
            objectName: "dashboard-launch-name"
            visible: editor.launch; width: parent.width
            look: editor.kit; placeholderText: "Shortcut name"; maximumLength: 48
            Accessible.name: "Shortcut name"
        }
        Row {
            visible: editor.launch
            width: parent.width; spacing: 8
            BrutField {
                id: commandField
                objectName: "dashboard-launch-command"
                look: editor.kit; width: parent.width - pick.width - 8
                placeholderText: "Application, command with arguments or URL"
                Accessible.name: placeholderText
            }
            Raised {
                id: pick
                look: editor.kit; label: "Browse"; fill: editor.kit.sky
                onClicked: { browse.iconMode = false; browse.open() }
            }
        }
        Text {
            visible: editor.launch; text: 'Quote paths with spaces, for example "C:\\My Apps\\Editor.exe" --new'
            font: editor.kit.smallFont; color: editor.kit.secondary
        }
        Row {
            width: parent.width; spacing: 8
            Raised {
                look: editor.kit; fill: editor.kit.yellow
                label: editor.launch ? nameField.text.trim() || "Preview" : editor.item?.name ?? ""
                width: 174; height: 34
                glyph: image ? "" : editor.chosenIcon || editor.item?.defaultIcon || "\ue8a7"
                image: editor.imagePath ? Model.photoUrl(editor.imagePath) : ""
                enabled: false; opacity: 1
            }
            Raised {
                look: editor.kit; label: "Choose image…"; height: 34
                onClicked: { browse.iconMode = true; browse.open() }
            }
            Raised {
                look: editor.kit; label: "Default icon"; height: 34
                onClicked: { editor.chosenIcon = ""; editor.imagePath = "" }
            }
        }
        Grid {
            columns: 12; spacing: 6
            Repeater {
                model: Model.barMenuIcons
                Raised {
                    required property string modelData
                    required property int index
                    objectName: "dashboard-pick-icon-" + index
                    width: 35; height: 33; glyph: modelData
                    look: editor.kit
                    Accessible.name: "Icon " + (index + 1)
                    fill: !editor.imagePath && editor.chosenIcon === modelData ? editor.kit.green : editor.kit.face
                    onClicked: { editor.imagePath = ""; editor.chosenIcon = modelData }
                }
            }
        }
        Text {
            visible: !!editor.imagePath; width: parent.width; elide: Text.ElideMiddle
            text: editor.valid ? editor.imagePath : "Choose an image stored on a local drive."
            font: editor.kit.smallFont; color: editor.kit.secondary
        }
        Row {
            anchors.right: parent.right; spacing: 8
            Raised { look: editor.kit; label: "Cancel"; onClicked: editor.close() }
            Raised {
                objectName: "save-dashboard-launch"
                look: editor.kit; label: editor.item ? "Save shortcut" : "Add shortcut"
                fill: editor.kit.green; enabled: editor.valid
                onClicked: editor.submit()
            }
        }
    }
}
