pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import "../../shell/BrutShell"

Item {
    id: button
    required property BarBase bar
    readonly property QtObject settings: QtObject {
        property color textColor: button.bar.theme.colors.text
        property bool showNetwork: false
        property bool showVolume: false
        property bool showVolumePercent: false
        property bool showBluetooth: false
        property bool showBattery: false
        property bool showBatteryPercent: false
        property bool menuPower: true
        property bool menuSpeaker: true
        property bool menuBrightness: true
        property bool menuTiles: true
        property bool menuWeather: true
        property bool menuMedia: true
    }
    readonly property bool popupOpen: !!(Shell.center?.visible && Shell.center?.anchor === button)

    // Load status monitors on demand so disabled indicators consume zero background resources.
    Loader {
        id: netLoader
        active: button.settings.showNetwork
        sourceComponent: Component { NetworkConnections { signalInterval: 3000 } }
    }
    Loader {
        id: audioLoader
        active: button.settings.showVolume
        sourceComponent: Component { AudioOutput {} }
    }
    Loader {
        id: btLoader
        active: button.settings.showBluetooth
        sourceComponent: Component { BluetoothMonitor { watching: true } }
    }
    Loader {
        id: batLoader
        active: button.settings.showBattery
        sourceComponent: Component { BatteryMonitor { updateInterval: 15000 } }
    }

    readonly property var netPrimary: netLoader.item?.primary ?? ({ kind: "wifi", signal: 100 })
    readonly property string networkGlyph: {
        const k = netPrimary?.kind ?? "wifi"
        if (k === "ethernet") return "\ue839"
        if (k === "none") return "\uf384"
        if (k === "wifi") {
            const sig = Number(netPrimary?.signal ?? 100)
            const icons = ["\ue872", "\ue873", "\ue874", "\ue701"]
            return icons[Math.max(0, Math.min(3, Math.ceil(sig * 4 / 100) - 1))]
        }
        return "\ue968"
    }

    readonly property int volLevel: Math.max(0, Math.min(100, Number(audioLoader.item?.volume ?? 0)))
    readonly property bool volMuted: !!(audioLoader.item?.muted)
    readonly property string volumeGlyph: {
        if (volMuted) return "\ue74f"
        if (volLevel <= 0) return "\ue992"
        if (volLevel < 35) return "\ue993"
        if (volLevel < 70) return "\ue994"
        return "\ue995"
    }

    readonly property bool btOn: !!(btLoader.item?.radioOn)

    readonly property var batInfo: batLoader.item?.data ?? ({})
    readonly property int batLevel: Math.round(batInfo?.percent ?? -1)
    readonly property bool hasBattery: !!(batLoader.item?.available) && batLevel >= 0
    readonly property string batteryGlyph: String.fromCharCode(
        (batInfo?.charging ? 0xe85a : 0xe850) + Math.min(9, Math.floor(Math.max(0, batLevel) / 10))
    )

    readonly property bool showAnyIndicator: settings.showNetwork
        || settings.showVolume
        || settings.showBluetooth
        || (settings.showBattery && hasBattery)

    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Control center"
    function open() { Shell.controlCenter(bar, button) }
    Accessible.onPressAction: open()
    Keys.onSpacePressed: open()
    Keys.onReturnPressed: open()

    GridLayout {
        id: content
        columns: button.bar.vertical ? 1 : 6
        rowSpacing: 4
        columnSpacing: 6
        anchors.centerIn: parent

        // Generic Control Center icon when no quick-status indicators are enabled
        Text {
            objectName: "cc-generic-icon"
            visible: !button.showAnyIndicator
            Layout.alignment: Qt.AlignCenter
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "\ue9e9"
            font: button.bar.theme.bar.iconFont
            color: button.settings.textColor
        }

        // Network indicator
        Text {
            objectName: "cc-network-icon"
            visible: button.settings.showNetwork
            Layout.alignment: Qt.AlignCenter
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: button.networkGlyph
            font: button.bar.theme.bar.iconFont
            color: button.settings.textColor
        }

        // Volume icon + optional percentage
        GridLayout {
            objectName: "cc-volume-group"
            visible: button.settings.showVolume
            Layout.alignment: Qt.AlignCenter
            columns: button.bar.vertical ? 1 : 2
            rowSpacing: 1
            columnSpacing: 3

            Text {
                Layout.alignment: Qt.AlignCenter
                text: button.volumeGlyph
                font: button.bar.theme.bar.iconFont
                color: button.settings.textColor
            }
            Text {
                objectName: "cc-volume-percent"
                visible: button.settings.showVolumePercent
                Layout.alignment: Qt.AlignCenter
                text: button.volMuted ? "Off" : (button.volLevel + "%")
                font.family: "Segoe UI"
                font.pixelSize: button.bar.vertical ? 10 : 11
                font.weight: Font.Bold
                color: button.settings.textColor
            }
        }

        // Bluetooth indicator
        Text {
            objectName: "cc-bluetooth-icon"
            visible: button.settings.showBluetooth
            Layout.alignment: Qt.AlignCenter
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "\ue702"
            font: button.bar.theme.bar.iconFont
            color: button.settings.textColor
            opacity: button.btOn ? 1.0 : 0.45
        }

        // Battery icon + optional percentage
        GridLayout {
            objectName: "cc-battery-group"
            visible: button.settings.showBattery && button.hasBattery
            Layout.alignment: Qt.AlignCenter
            columns: button.bar.vertical ? 1 : 2
            rowSpacing: 1
            columnSpacing: 3

            Text {
                Layout.alignment: Qt.AlignCenter
                text: button.batteryGlyph
                font: button.bar.theme.bar.iconFont
                color: button.settings.textColor
            }
            Text {
                objectName: "cc-battery-percent"
                visible: button.settings.showBatteryPercent
                Layout.alignment: Qt.AlignCenter
                text: button.batLevel + "%"
                font.family: "Segoe UI"
                font.pixelSize: button.bar.vertical ? 10 : 11
                font.weight: Font.Bold
                color: button.settings.textColor
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: button.open()
    }
}
