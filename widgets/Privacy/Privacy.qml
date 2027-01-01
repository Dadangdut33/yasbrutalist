pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../../shell/BrutKit"
import "../../shell/BrutSkin"
import "../../shell/BrutShell"

// Live Windows Privacy Indicator bar widget:
// Monitors active Microphone, Camera, and Location access via CapabilityAccessManager.
// Auto-hides cleanly when idle (or shows a calm privacy shield when hideWhenIdle is off),
// and opens a crisp popup listing active apps with one-click links to Windows Privacy Settings.
Item {
    id: root

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Look look: Look {
        theme: root.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }

    readonly property QtObject settings: QtObject {
        property bool hideWhenIdle: true
        property bool showMic: true
        property bool showCamera: true
        property bool showLocation: true
        property bool showCapture: true
        property int iconSize: root.theme.bar.iconFont.pixelSize
        property color textColor: root.look.onFill
    }

    property string screenshot: ""
    property var captureApps: []
    property var shareApps: []
    readonly property bool sharing: settings.showCapture && (shareApps.length > 0 || captureApps.length > 0)
    readonly property bool captured: sharing || (settings.showCapture && screenshot.length > 0)
    property var micApps: []
    property var camApps: []
    property var locApps: []
    readonly property bool micActive: settings.showMic && micApps.length > 0
    readonly property bool camActive: settings.showCamera && camApps.length > 0
    readonly property bool locActive: settings.showLocation && locApps.length > 0
    readonly property bool anyActive: captured || micActive || camActive || locActive
    readonly property bool shown: anyActive || !settings.hideWhenIdle || popup.visible
    readonly property bool popupOpen: popup.visible
    readonly property string scriptPath: decodeURIComponent(Qt.resolvedUrl("privacy_status.ps1").toString().replace("file:///", ""))

    function applyStatus(raw) {
        let obj = raw
        if (typeof obj === "string") {
            const s = obj.replace(/^\ufeff/, "").trim()
            if (!s) return
            try { obj = JSON.parse(s) } catch (_) { return }
        }
        if (!obj || typeof obj !== "object") return
        const norm = arr => {
            if (!arr) return []
            if (typeof arr === "string") return arr ? [arr] : []
            if (Array.isArray(arr) || typeof arr.length === "number") {
                const out = []
                for (let i = 0; i < arr.length; ++i) {
                    const v = arr[i]
                    if (v) out.push(String(v))
                }
                return out
            }
            return []
        }
        screenshot = String(obj.screenshot || "")
        shareApps = norm(obj.screenshare)
        const merged = norm(obj.capture)
        for (const s of shareApps) if (!merged.includes(s)) merged.push(s)
        captureApps = merged
        micApps = norm(obj.mic)
        camApps = norm(obj.cam)
        locApps = norm(obj.loc)
    }

    function pollStatus() {
        if (probe.running || Shell.shuttingDown) return
        probe.command = [
            "powershell.exe", "-Mta", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", scriptPath
        ]
        if (typeof probe.run === "function") probe.run()
        else if (typeof probe.start === "function") probe.start()
    }

    Process {
        id: probe
        format: "json"
        timeout: 8500
        onFinished: {
            if (data) root.applyStatus(data)
            else if (output) root.applyStatus(output)
        }
    }

    Connections {
        target: Shell
        function onPrivacySnapshotChanged() { root.applyStatus(Shell.privacySnapshot) }
    }

    function placePopup() {
        Shell.placePopup(popup, root, bar, "center")
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        placePopup()
        popup.open()
        Qt.callLater(() => { if (popup.visible) root.placePopup() })
    }

    Component.onCompleted: { ++Shell.privacyUsers; applyStatus(Shell.privacySnapshot) }
    Component.onDestruction: { --Shell.privacyUsers; popup.hide() }

    implicitWidth: shown ? iconGrid.implicitWidth : 0
    implicitHeight: shown ? iconGrid.implicitHeight : 0
    visible: shown
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: anyActive
        ? ("Privacy alert: " + [captured ? "Screen capture" : "", micActive ? "Microphone" : "", camActive ? "Camera" : "", locActive ? "Location" : ""].filter(Boolean).join(", ") + " in use")
        : "Privacy indicator · Idle"
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    GridLayout {
        id: iconGrid
        anchors.centerIn: parent
        columns: root.bar.vertical ? 1 : 6
        rowSpacing: 4
        columnSpacing: 6

        // Pulsing live dot when any sensor is actively used
        Rectangle {
            objectName: "privacy-live-dot"
            visible: root.anyActive
            Layout.alignment: Qt.AlignCenter
            width: 7; height: 7; radius: 4
            color: root.settings.textColor
            SequentialAnimation on opacity {
                running: root.anyActive && Motion.speed > 0
                loops: Animation.Infinite
                NumberAnimation { from: 1.0; to: 0.3; duration: Motion.ms(620) }
                NumberAnimation { from: 0.3; to: 1.0; duration: Motion.ms(620) }
            }
        }

        // Calm shield when idle and hideWhenIdle is off
        Text {
            objectName: "privacy-idle-icon"
            visible: !root.anyActive
            Layout.alignment: Qt.AlignCenter
            text: "\ue72e"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
            opacity: 0.78
        }

        Text {
            objectName: "privacy-mic-icon"
            visible: root.micActive
            Layout.alignment: Qt.AlignCenter
            text: "\ue720"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }

        Text {
            objectName: "privacy-cam-icon"
            visible: root.camActive
            Layout.alignment: Qt.AlignCenter
            text: "\ue714"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }

        Text {
            visible: root.captured
            objectName: "privacy-capture"
            Layout.alignment: Qt.AlignCenter
            text: root.sharing ? "\uec15" : "\ue7f4"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }
        Text {
            objectName: "privacy-loc-icon"
            visible: root.locActive
            Layout.alignment: Qt.AlignCenter
            text: "\ue81d"
            font.family: root.theme.bar.iconFont.family
            font.pixelSize: root.settings.iconSize
            color: root.settings.textColor
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.togglePopup()
    }

    MotionPopup {
        id: popup
        objectName: "privacy-popup"
        property bool flushLeft: false
        property bool flushRight: false
        property bool flushTop: false
        property bool flushBottom: false
        title: "Privacy indicator"
        anchor: root
        theme: root.theme
        backdropItem: card.backdropTarget
        width: 342 + (Skin.popupConnected ? 0 : root.look.shadow)
        height: card.implicitHeight + (Skin.popupConnected ? 0 : root.look.shadow)
        onHeightChanged: if (visible) root.placePopup()
        onVisibleChanged: if (visible) Qt.callLater(() => { if (popup.visible) root.placePopup() })

        Card {
            id: card
            width: 342
            look: root.look
            attachEdge: root.bar.edge
            flushLeft: popup.flushLeft
            flushRight: popup.flushRight
            flushTop: popup.flushTop
            flushBottom: popup.flushBottom
            spacing: 12

            Item {
                width: parent.width; height: 32
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    Text { text: "Privacy"; font: root.look.titleFont; color: root.look.text; anchors.verticalCenter: parent.verticalCenter }
                    Tag {
                        anchors.verticalCenter: parent.verticalCenter
                        look: root.look
                        fill: root.anyActive ? root.look.coral : root.look.green
                        label: root.captured && root.screenshot ? "Captured" : root.anyActive ? "Active" : "Idle"
                    }
                }
                Raised {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    look: root.look; width: 32; height: 28; glyph: "\ue72c"
                    Accessible.name: "Refresh privacy sensors"
                    onClicked: root.pollStatus()
                }
            }

            Repeater {
                model: [
                    { id: "capture", title: "Screen share & capture", glyph: "\ue7f4", tone: root.look.coral, apps: root.captureApps, uri: "ms-settings:privacy-graphicsCaptureProgrammatic", enabled: root.settings.showCapture },
                    { id: "mic", title: "Microphone", glyph: "\ue720", tone: root.look.coral, apps: root.micApps, uri: "ms-settings:privacy-microphone", enabled: root.settings.showMic },
                    { id: "cam", title: "Camera", glyph: "\ue714", tone: root.look.orange, apps: root.camApps, uri: "ms-settings:privacy-webcam", enabled: root.settings.showCamera },
                    { id: "loc", title: "Location", glyph: "\ue81d", tone: root.look.sky, apps: root.locApps, uri: "ms-settings:privacy-location", enabled: root.settings.showLocation }
                ]
                delegate: Rectangle {
                    id: sCard
                    required property var modelData
                    readonly property bool live: modelData.apps.length > 0
                    visible: modelData.enabled
                    width: parent.width
                    height: sCol.implicitHeight + 18
                    radius: 10
                    color: live ? Qt.alpha(modelData.tone, Skin.isDark ? 0.24 : 0.20) : root.look.inset
                    border.width: 2; border.color: root.look.ink

                    Column {
                        id: sCol
                        x: 12; y: 9; width: parent.width - 24; spacing: 6

                        Item {
                            width: parent.width; height: 26
                            Row {
                                anchors.verticalCenter: parent.verticalCenter; spacing: 8
                                Rectangle {
                                    width: 24; height: 24; radius: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: sCard.live ? sCard.modelData.tone : root.look.face
                                    border.width: 1.5; border.color: root.look.ink
                                    Text {
                                        anchors.centerIn: parent
                                        text: sCard.modelData.glyph
                                        font.family: root.look.iconFont.family; font.pixelSize: 12
                                        color: sCard.live ? root.look.onFill : root.look.text
                                    }
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: sCard.modelData.title
                                    font: root.look.strongFont; color: root.look.text
                                }
                            }
                            Raised {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                look: root.look; height: 24
                                label: "Settings"
                                fill: root.look.paper
                                onClicked: { popup.close(); Qt.openUrlExternally(sCard.modelData.uri) }
                            }
                        }

                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            textFormat: Text.PlainText
                            text: {
                                const recent = sCard.modelData.id === "capture" && root.screenshot
                                const activity = sCard.live ? "In use by " + sCard.modelData.apps.join(", ") : ""
                                if (recent) return "Recent screenshot · " + root.screenshot + (activity ? "\n" + activity : "")
                                return activity || "No active apps reported."
                            }
                            font: root.look.smallFont
                            color: sCard.live ? root.look.text : root.look.secondary
                        }
                    }
                }
            }
        }
    }
}
