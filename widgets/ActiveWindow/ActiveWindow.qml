pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Bar
import Yasb.Common
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"

Item {
    id: root
    required property BarBase bar
    readonly property Look look: Look { theme: root.bar.theme }
    readonly property QtObject settings: QtObject {
        property color textColor: root.look.text
        property int maxLength: 32
        property bool monitorExclusive: false
        property bool showEmpty: false
        property string emptyText: "Desktop"
        property string emptyIcon: "\ue7f4"
    }
    ActiveWindowTracker {
        id: tracker
        screenName: root.bar.screenName
        monitorExclusive: root.settings.monitorExclusive
        label: "{win[title]}"
        alternateLabel: "{win[process][name]}"
        ellipsis: "…"
        maxLength: root.settings.maxLength
    }
    TaskbarApps { id: apps }

    // Opening the popup changes focus. Keep the clicked HWND, never redirect an
    // action to the window that happens to be in front when the user clicks.
    property var target: ({})
    readonly property var app: target.hwnd ? apps.apps.find(a => a.windows.some(w => w.hwnd === target.hwnd)) : null
    readonly property bool known: !!app && !app.id.startsWith("window:")
    readonly property bool popupOpen: popup.visible
    readonly property bool usingPlaceholder: !tracker.hasWindow && settings.showEmpty && (settings.emptyText !== "" || settings.emptyIcon !== "")
    readonly property bool shown: tracker.hasWindow || popup.visible || usingPlaceholder
    implicitWidth: shown ? row.implicitWidth : 0
    implicitHeight: shown ? row.implicitHeight : 0
    visible: shown
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Item {
            visible: tracker.hasWindow || root.settings.emptyIcon !== ""
            width: 18
            height: 18
            anchors.verticalCenter: parent.verticalCenter
            Image {
                id: icon
                visible: tracker.hasWindow
                anchors.fill: parent
                source: tracker.hasWindow ? tracker.icon : ""
                sourceSize: Qt.size(18, 18)
            }
            Text {
                anchors.centerIn: parent
                visible: !tracker.hasWindow || icon.status !== Image.Ready
                font.family: (!tracker.hasWindow && root.settings.emptyIcon && root.settings.emptyIcon.charCodeAt(0) < 0xe000)
                    ? "Segoe UI Emoji" : root.bar.theme.bar.iconFont.family
                font.pixelSize: root.bar.theme.bar.iconFont.pixelSize
                color: root.settings.textColor
                text: tracker.hasWindow ? "\ue737" : (root.settings.emptyIcon || "\ue7f4")
            }
        }
        Text {
            objectName: "active-window-label"
            visible: !root.bar.vertical && text !== ""
            text: tracker.hasWindow ? tracker.text : root.settings.emptyText
            textFormat: Text.PlainText
            font: root.bar.theme.bar.font
            color: root.settings.textColor
            opacity: tracker.hasWindow ? 1 : 0.78
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    function placePopup() {
        Shell.placePopup(popup, root, bar, "center")
    }
    function toggle() {
        if (popup.visible) return popup.close()
        if (!tracker.window?.hwnd) return
        target = { hwnd: tracker.window.hwnd, title: tracker.window.title ?? "",
            process: tracker.window.process?.name || tracker.window.app_name || "Window" }
        placePopup()
        popup.open()
    }
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Window actions for " + tracker.text
    Accessible.onPressAction: toggle()
    Keys.onReturnPressed: toggle()
    Keys.onSpacePressed: toggle()
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => mouse.button === Qt.RightButton ? tracker.toggleLabel() : root.toggle()
    }
    Component.onDestruction: popup.hide()
    component Action: Raised {
        width: 142
        look: root.look
        enabled: !!root.app
    }
    MotionPopup {
        id: popup
        title: "Window actions"
        anchor: root
        theme: root.bar.theme
        backdropItem: card.backdropTarget
        width: 328 + (Skin.popupConnected ? 0 : root.look.shadow)
        height: card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow)
        onHeightChanged: if (visible && root.bar?.theme) root.placePopup()
        onVisibleChanged: if (visible) Qt.callLater(() => { if (popup.visible && root.bar?.theme) root.placePopup() })
        Card {
            id: card
            width: 328
            look: root.look
            attachEdge: root.bar.edge
            spacing: 12
            Text {
                width: parent.width
                text: root.target.process ?? ""
                textFormat: Text.PlainText
                font: root.look.titleFont
                color: root.look.text
                elide: Text.ElideMiddle
            }
            TextEdit {
                id: titleText
                width: parent.width
                text: root.target.title ?? ""
                textFormat: TextEdit.PlainText
                readOnly: true
                wrapMode: TextEdit.Wrap
                height: Math.min(62, contentHeight)
                clip: true
                font: root.look.strongFont
                color: root.look.secondary
            }
            Grid {
                columns: 2
                spacing: 12
                Action {
                    label: "Focus"
                    fill: root.look.accent
                    onClicked: { apps.focus(root.target.hwnd); popup.close() }
                }
                Action {
                    label: "Copy title"
                    enabled: titleText.length > 0
                    onClicked: { titleText.selectAll(); titleText.copy(); popup.close() }
                }
                Action {
                    label: root.app?.pinned ? "Unpin from dock" : "Pin to dock"
                    enabled: root.known || !!root.app?.pinned
                    onClicked: {
                        if (root.app.pinned) apps.unpin(root.app.id)
                        else apps.pin(root.app.id)
                        popup.close()
                    }
                }
                Action {
                    label: "Launch again"
                    enabled: root.known
                    onClicked: { apps.launch(root.app.id); popup.close() }
                }
                Action {
                    label: "Close window"
                    fill: root.look.coral
                    onClicked: { apps.close(root.target.hwnd); popup.close() }
                }
                Action { label: "Cancel"; enabled: true; onClicked: popup.close() }
            }
        }
    }
}
