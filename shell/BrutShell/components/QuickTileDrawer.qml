pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import ".."
import "../../BrutKit"
import "../../BrutSkin"

// Shared inline expandable panel for Control Center quick tiles (used by both the bar
// Control Center popup and the Control Center edge hotzone drawer).
// Supports: "Wi-Fi", "Bluetooth", "Display", and "Accessibility".
Rectangle {
    id: drawerBox

    required property Look kit
    required property string panelKey // "" | "Wi-Fi" | "Bluetooth" | "Display" | "Accessibility"
    required property var wifi
    required property var bt
    property string prefix: "cc"
    signal closeRequested()
    signal openExternal(string url)

    property string wifiPasswordSsid: ""
    property string wifiPasswordText: ""

    function syncOnOpen() {
        wifiPasswordSsid = ""
        wifiPasswordText = ""
        if (panelKey === "Display" || panelKey === "Accessibility") Shell.systemQuick.refresh()
        if (panelKey === "Wi-Fi" && wifi?.enabled && typeof wifi.scan === "function") wifi.scan()
        if (panelKey === "Bluetooth" && bt?.radioOn && typeof bt.refresh === "function") bt.refresh()
    }

    property bool initialized: false
    onPanelKeyChanged: if (initialized) syncOnOpen()
    Component.onCompleted: {
        initialized = true
        syncOnOpen()
    }

    function deviceGlyph(kind) {
        const map = {
            headphones: "\ue7f6", headset: "\ue95b", speaker: "\ue7f5",
            phone: "\ue8ea", tablet: "\ue70a", laptop: "\ue7f8",
            computer: "\ue950", keyboard: "\ue765", mouse: "\ue962",
            controller: "\ue7fc", watch: "\ue918", camera: "\ue722"
        }
        return map[kind] ?? "\ue702"
    }

    function wifiGlyph(quality) {
        const icons = ["\ue872", "\ue873", "\ue874", "\ue701"]
        return icons[Math.max(0, Math.min(3, Math.ceil(Math.max(0, Number(quality) || 0) * 4 / 100) - 1))]
    }

    objectName: prefix + "-tile-drawer"
    visible: panelKey === "Wi-Fi" || panelKey === "Bluetooth" || panelKey === "Display" || panelKey === "Accessibility"
    width: parent ? parent.width : 360
    implicitHeight: visible ? (innerCol.implicitHeight + 20) : 0
    height: implicitHeight
    radius: 10
    color: kit.inset
    border.width: 2
    border.color: kit.ink
    clip: true

    Column {
        id: innerCol
        x: 10; y: 10
        width: parent.width - 20
        spacing: 8

        // ==================== WI-FI NETWORK PICKER ====================
        Column {
            objectName: drawerBox.prefix + "-wifi-picker"
            visible: drawerBox.panelKey === "Wi-Fi"
            width: parent.width
            spacing: 8

            Item {
                width: parent.width; height: 28
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Text { text: "\ue701"; font.family: drawerBox.kit.iconFont.family; font.pixelSize: 15; color: drawerBox.kit.text; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "Wi-Fi networks"; font: drawerBox.kit.strongFont; color: drawerBox.kit.text; anchors.verticalCenter: parent.verticalCenter }
                }
                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    Raised {
                        objectName: drawerBox.prefix + "-wifi-scan"
                        visible: !!(drawerBox.wifi?.available && drawerBox.wifi?.enabled)
                        look: drawerBox.kit; width: 28; height: 26; glyph: "\ue72c"
                        Accessible.name: "Scan Wi-Fi networks"
                        enabled: !(drawerBox.wifi?.scanning)
                        onClicked: drawerBox.wifi.scan()
                    }
                    BrutSwitch {
                        objectName: drawerBox.prefix + "-wifi-switch"
                        visible: !!(drawerBox.wifi?.available)
                        anchors.verticalCenter: parent.verticalCenter
                        look: drawerBox.kit
                        checked: !!(drawerBox.wifi?.enabled)
                        Accessible.name: "Toggle Wi-Fi"
                        onClicked: drawerBox.wifi.setEnabled(!drawerBox.wifi.enabled)
                    }
                    Raised {
                        look: drawerBox.kit; height: 26; label: "Done"
                        onClicked: drawerBox.closeRequested()
                    }
                }
            }

            Text {
                visible: !!(drawerBox.wifi?.error)
                width: parent.width; wrapMode: Text.WordWrap
                text: drawerBox.wifi?.error || ""
                font: drawerBox.kit.smallFont; color: drawerBox.kit.danger
            }

            Text {
                visible: !(drawerBox.wifi?.available) || !(drawerBox.wifi?.enabled)
                width: parent.width
                text: !(drawerBox.wifi?.available) ? "No Wi-Fi adapter detected." : "Wi-Fi is turned off."
                font: drawerBox.kit.smallFont; color: drawerBox.kit.secondary
            }

            ListView {
                id: wifiList
                objectName: drawerBox.prefix + "-wifi-list"
                visible: !!(drawerBox.wifi?.available && drawerBox.wifi?.enabled && count > 0)
                width: parent.width
                height: Math.min(contentHeight, 210)
                clip: true
                spacing: 5
                boundsBehavior: Flickable.StopAtBounds
                model: drawerBox.panelKey === "Wi-Fi" ? (drawerBox.wifi?.networks ?? null) : null
                ScrollBar.vertical: BrutScrollBar { look: drawerBox.kit }
                SmoothWheel { flickable: wifiList; step: 56 }

                delegate: Rectangle {
                    id: wRow
                    required property string ssid
                    required property bool hidden
                    required property int quality
                    required property bool secured
                    required property bool connected
                    required property bool known
                    readonly property string displayName: hidden ? "Hidden network" : (ssid || "Network")
                    readonly property bool joining: !!(drawerBox.wifi?.connecting && drawerBox.wifi?.connectingTo === ssid)
                    readonly property bool needsPass: secured && !known && !connected
                    readonly property bool promptOpen: drawerBox.wifiPasswordSsid === ssid && ssid !== ""

                    width: wifiList.width - (wifiList.contentHeight > wifiList.height + 1 ? 14 : 0)
                    height: wCol.implicitHeight + 12
                    radius: 8
                    color: connected ? drawerBox.kit.face : drawerBox.kit.paper
                    border.width: connected ? 2 : 1.5
                    border.color: drawerBox.kit.ink

                    Column {
                        id: wCol
                        x: 10; y: 6
                        width: parent.width - 20
                        spacing: 6

                        RowLayout {
                            width: parent.width; spacing: 8
                            Text {
                                text: drawerBox.wifiGlyph(wRow.quality)
                                font.family: drawerBox.kit.iconFont.family; font.pixelSize: 15
                                color: drawerBox.kit.text
                            }
                            Column {
                                Layout.fillWidth: true; spacing: 1
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    text: wRow.displayName
                                    textFormat: Text.PlainText
                                    font: drawerBox.kit.strongFont; color: drawerBox.kit.text
                                }
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    text: (wRow.joining ? "Connecting…" : wRow.connected ? "Connected" : (wRow.secured ? "Secured" : "Open"))
                                        + "  ·  " + wRow.quality + "%"
                                    font: drawerBox.kit.smallFont; color: drawerBox.kit.secondary
                                }
                            }
                            Raised {
                                look: drawerBox.kit; height: 26
                                label: wRow.joining ? "…" : wRow.connected ? "Disconnect" : (wRow.hidden ? "Settings" : "Connect")
                                fill: wRow.connected ? drawerBox.kit.inset : drawerBox.kit.accent
                                enabled: !wRow.joining && !(drawerBox.wifi?.connecting)
                                onClicked: {
                                    if (wRow.hidden) {
                                        drawerBox.openExternal("ms-settings:network-wifi")
                                    } else if (wRow.connected) {
                                        drawerBox.wifi.disconnectNetwork()
                                    } else if (wRow.needsPass) {
                                        drawerBox.wifiPasswordSsid = wRow.promptOpen ? "" : wRow.ssid
                                        drawerBox.wifiPasswordText = ""
                                    } else {
                                        drawerBox.wifi.connectTo(wRow.ssid, "", true)
                                    }
                                }
                            }
                        }

                        RowLayout {
                            visible: wRow.promptOpen
                            width: parent.width; spacing: 6
                            BrutField {
                                Layout.fillWidth: true
                                look: drawerBox.kit
                                echoMode: TextInput.Password
                                placeholderText: "Network password…"
                                text: drawerBox.wifiPasswordText
                                onTextEdited: drawerBox.wifiPasswordText = text
                                Keys.onReturnPressed: {
                                    if (drawerBox.wifiPasswordText !== "") {
                                        drawerBox.wifi.connectTo(wRow.ssid, drawerBox.wifiPasswordText, true)
                                        drawerBox.wifiPasswordSsid = ""
                                        drawerBox.wifiPasswordText = ""
                                    }
                                }
                            }
                            Raised {
                                look: drawerBox.kit; height: 30; label: "Join"
                                fill: drawerBox.kit.green
                                enabled: drawerBox.wifiPasswordText !== ""
                                onClicked: {
                                    drawerBox.wifi.connectTo(wRow.ssid, drawerBox.wifiPasswordText, true)
                                    drawerBox.wifiPasswordSsid = ""
                                    drawerBox.wifiPasswordText = ""
                                }
                            }
                        }
                    }
                }
            }

            Text {
                visible: !!(drawerBox.wifi?.available && drawerBox.wifi?.enabled && wifiList.count === 0)
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                text: drawerBox.wifi?.scanning ? "Scanning for networks…" : "No Wi-Fi networks found."
                font: drawerBox.kit.smallFont; color: drawerBox.kit.secondary
            }

            Item {
                width: parent.width; height: 26
                Raised {
                    anchors.right: parent.right
                    look: drawerBox.kit; height: 26; label: "Wi-Fi settings ↗"; fill: drawerBox.kit.paper
                    onClicked: drawerBox.openExternal("ms-settings:network-wifi")
                }
            }
        }

        // ==================== BLUETOOTH DEVICE PICKER ====================
        Column {
            objectName: drawerBox.prefix + "-bt-picker"
            visible: drawerBox.panelKey === "Bluetooth"
            width: parent.width
            spacing: 8

            Item {
                width: parent.width; height: 28
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Text { text: "\ue702"; font.family: drawerBox.kit.iconFont.family; font.pixelSize: 15; color: drawerBox.kit.text; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "Bluetooth devices"; font: drawerBox.kit.strongFont; color: drawerBox.kit.text; anchors.verticalCenter: parent.verticalCenter }
                }
                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    Raised {
                        objectName: drawerBox.prefix + "-bt-scan"
                        visible: !!(drawerBox.bt?.radioOn)
                        look: drawerBox.kit; width: 28; height: 26; glyph: "\ue72c"
                        Accessible.name: "Scan Bluetooth devices"
                        enabled: !(drawerBox.bt?.busy)
                        onClicked: drawerBox.bt.scan()
                    }
                    BrutSwitch {
                        objectName: drawerBox.prefix + "-bt-switch"
                        anchors.verticalCenter: parent.verticalCenter
                        look: drawerBox.kit
                        checked: !!(drawerBox.bt?.radioOn)
                        Accessible.name: "Toggle Bluetooth"
                        onClicked: drawerBox.bt.setRadio(!drawerBox.bt.radioOn)
                    }
                    Raised {
                        look: drawerBox.kit; height: 26; label: "Done"
                        onClicked: drawerBox.closeRequested()
                    }
                }
            }

            Text {
                visible: !!(drawerBox.bt?.error)
                width: parent.width; wrapMode: Text.WordWrap
                text: drawerBox.bt?.error || ""
                font: drawerBox.kit.smallFont; color: drawerBox.kit.danger
            }

            Text {
                visible: !(drawerBox.bt?.radioOn)
                width: parent.width
                text: "Bluetooth is turned off."
                font: drawerBox.kit.smallFont; color: drawerBox.kit.secondary
            }

            ListView {
                id: btList
                objectName: drawerBox.prefix + "-bt-list"
                visible: !!(drawerBox.bt?.radioOn && count > 0)
                width: parent.width
                height: Math.min(contentHeight, 210)
                clip: true
                spacing: 5
                boundsBehavior: Flickable.StopAtBounds
                model: drawerBox.panelKey === "Bluetooth" ? (drawerBox.bt?.devices ?? null) : null
                ScrollBar.vertical: BrutScrollBar { look: drawerBox.kit }
                SmoothWheel { flickable: btList; step: 56 }

                delegate: Rectangle {
                    id: bRow
                    required property string address
                    required property string name
                    required property string kind
                    required property bool connected
                    required property int battery
                    required property bool canConnect
                    readonly property bool pending: drawerBox.bt?.pending === address

                    width: btList.width - (btList.contentHeight > btList.height + 1 ? 14 : 0)
                    height: 48; radius: 8
                    color: connected ? drawerBox.kit.face : drawerBox.kit.paper
                    border.width: connected ? 2 : 1.5
                    border.color: drawerBox.kit.ink

                    RowLayout {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        spacing: 8
                        Text {
                            text: drawerBox.deviceGlyph(bRow.kind)
                            font.family: drawerBox.kit.iconFont.family; font.pixelSize: 15
                            color: drawerBox.kit.text
                        }
                        Column {
                            Layout.fillWidth: true; spacing: 1
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: bRow.name || bRow.address
                                textFormat: Text.PlainText
                                font: drawerBox.kit.strongFont; color: drawerBox.kit.text
                            }
                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: (bRow.connected ? "Connected" : "Paired")
                                    + (bRow.battery >= 0 ? ("  ·  " + bRow.battery + "%") : "")
                                font: drawerBox.kit.smallFont; color: drawerBox.kit.secondary
                            }
                        }
                        Raised {
                            look: drawerBox.kit; height: 26
                            label: bRow.pending ? "…" : !bRow.canConnect ? "Settings" : bRow.connected ? "Disconnect" : "Connect"
                            fill: bRow.connected ? drawerBox.kit.inset : drawerBox.kit.accent
                            enabled: !bRow.pending
                            onClicked: {
                                if (!bRow.canConnect) drawerBox.openExternal("ms-settings:bluetooth")
                                else if (bRow.connected) drawerBox.bt.disconnectDevice(bRow.address)
                                else drawerBox.bt.connectDevice(bRow.address)
                            }
                        }
                    }
                }
            }

            Text {
                visible: !!(drawerBox.bt?.radioOn && btList.count === 0)
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                text: drawerBox.bt?.busy ? "Looking for Bluetooth devices…" : "No paired Bluetooth devices."
                font: drawerBox.kit.smallFont; color: drawerBox.kit.secondary
            }

            Item {
                width: parent.width; height: 26
                Raised {
                    anchors.right: parent.right
                    look: drawerBox.kit; height: 26; label: "Bluetooth settings ↗"; fill: drawerBox.kit.paper
                    onClicked: drawerBox.openExternal("ms-settings:bluetooth")
                }
            }
        }

        // ==================== DISPLAY PROJECTION (WIN+P) ====================
        Column {
            objectName: drawerBox.prefix + "-display-picker"
            visible: drawerBox.panelKey === "Display"
            width: parent.width
            spacing: 7

            Item {
                width: parent.width; height: 26
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Text { text: "\ue7f4"; font.family: drawerBox.kit.iconFont.family; font.pixelSize: 15; color: drawerBox.kit.text; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "Project (Win+P)"; font: drawerBox.kit.strongFont; color: drawerBox.kit.text; anchors.verticalCenter: parent.verticalCenter }
                }
                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    Raised {
                        objectName: drawerBox.prefix + "-display-settings"
                        look: drawerBox.kit; height: 26; label: "Settings ↗"; fill: drawerBox.kit.paper
                        onClicked: drawerBox.openExternal("ms-settings:display")
                    }
                    Raised {
                        look: drawerBox.kit; height: 26; label: "Done"
                        onClicked: drawerBox.closeRequested()
                    }
                }
            }

            Repeater {
                model: Shell.systemQuick.displayModes
                delegate: Rectangle {
                    id: dMode
                    required property var modelData
                    readonly property bool active: Shell.systemQuick.displayTopology === modelData.id
                    objectName: drawerBox.prefix + "-display-" + modelData.id
                    width: innerCol.width; height: 42; radius: 8
                    color: active ? drawerBox.kit.yellow : (dmArea.containsMouse ? drawerBox.kit.highlight : drawerBox.kit.paper)
                    border.width: active ? 2 : 1.5; border.color: drawerBox.kit.ink
                    readonly property color fg: active ? Skin.readable(color, drawerBox.kit.onFill) : drawerBox.kit.text

                    Row {
                        x: 10; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 20; spacing: 8
                        Text { text: dMode.modelData.glyph; font.family: drawerBox.kit.iconFont.family; font.pixelSize: 15; color: dMode.fg; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: (dMode.active ? "✓  " : "") + dMode.modelData.name; font: drawerBox.kit.strongFont; color: dMode.fg; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea {
                        id: dmArea
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: Shell.systemQuick.setDisplayMode(dMode.modelData.id)
                    }
                }
            }
        }

        // ==================== ACCESSIBILITY (WIN+A) ====================
        Column {
            objectName: drawerBox.prefix + "-a11y-picker"
            visible: drawerBox.panelKey === "Accessibility"
            width: parent.width
            spacing: 7

            Item {
                width: parent.width; height: 26
                Row {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Text { text: "\ue776"; font.family: drawerBox.kit.iconFont.family; font.pixelSize: 15; color: drawerBox.kit.text; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "Accessibility"; font: drawerBox.kit.strongFont; color: drawerBox.kit.text; anchors.verticalCenter: parent.verticalCenter }
                }
                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    Raised {
                        objectName: drawerBox.prefix + "-a11y-settings"
                        look: drawerBox.kit; height: 26; label: "Settings ↗"; fill: drawerBox.kit.paper
                        onClicked: drawerBox.openExternal("ms-settings:easeofaccess")
                    }
                    Raised {
                        look: drawerBox.kit; height: 26; label: "Done"
                        onClicked: drawerBox.closeRequested()
                    }
                }
            }

            Flickable {
                id: a11yScroll
                width: parent.width
                height: Math.min(a11yCol.implicitHeight, 236)
                contentWidth: width
                contentHeight: a11yCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: BrutScrollBar { look: drawerBox.kit }
                SmoothWheel { flickable: a11yScroll; step: 64 }

                Column {
                    id: a11yCol
                    width: a11yScroll.width - (a11yScroll.contentHeight > a11yScroll.height + 1 ? 14 : 0)
                    spacing: 8

                    Repeater {
                        model: Shell.systemQuick.accessibilityGroups
                        delegate: Column {
                            id: ag
                            required property var modelData
                            width: a11yCol.width; spacing: 5
                            Text {
                                text: ag.modelData.heading.toUpperCase()
                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.6
                                color: drawerBox.kit.secondary
                            }
                            Repeater {
                                model: ag.modelData.items
                                delegate: Rectangle {
                                    id: ar
                                    required property var modelData
                                    readonly property bool active: !!(Shell.systemQuick.accessibility?.[modelData.id])
                                    width: ag.width; height: 44; radius: 8
                                    color: active ? drawerBox.kit.face : drawerBox.kit.paper
                                    border.width: active ? 2 : 1.5; border.color: drawerBox.kit.ink

                                    RowLayout {
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        spacing: 8
                                        Text { text: ar.modelData.glyph; font.family: drawerBox.kit.iconFont.family; font.pixelSize: 15; color: drawerBox.kit.text }
                                        Column {
                                            Layout.fillWidth: true; spacing: 0
                                            Text { width: parent.width; elide: Text.ElideRight; text: ar.modelData.name; font: drawerBox.kit.strongFont; color: drawerBox.kit.text }
                                            Text { width: parent.width; elide: Text.ElideRight; text: ar.modelData.desc; font: drawerBox.kit.smallFont; color: drawerBox.kit.secondary }
                                        }
                                        BrutSwitch {
                                            objectName: drawerBox.prefix + "-a11y-" + ar.modelData.id
                                            look: drawerBox.kit
                                            checked: ar.active
                                            Accessible.name: ar.modelData.name
                                            onClicked: Shell.systemQuick.setAccessibility(ar.modelData.id, !ar.active)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
