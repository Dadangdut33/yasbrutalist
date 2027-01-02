pragma ComponentBehavior: Bound

import QtQuick
import ".."
import Yasb

// Shared Shell-owned service for Display projection (Win+P), Windows Accessibility
// toggles (Win+A), and Airplane Mode radio state. On-demand only (zero idle polling).
QtObject {
    id: svc

    readonly property string scriptPath: decodeURIComponent(Qt.resolvedUrl("../scripts/system_quick.ps1").toString().replace("file:///", ""))

    property string displayTopology: "extend" // "internal" | "clone" | "extend" | "external"
    property bool airplaneOs: false
    property bool airplaneActive: false
    property bool _restoreWifi: false
    property bool _restoreBt: false
    property var accessibility: ({
        magnifier: false,
        narrator: false,
        colorFilters: false,
        liveCaptions: false,
        monoAudio: false,
        voiceAccess: false,
        stickyKeys: false
    })
    readonly property bool busy: runner.running

    readonly property var displayModes: [
        { id: "internal", name: "PC screen only", desc: "Use only your primary display", glyph: "\ue7f8" },
        { id: "clone", name: "Duplicate", desc: "Show the same image on all displays", glyph: "\ue7f4" },
        { id: "extend", name: "Extend", desc: "Expand your desktop across displays", glyph: "\uea14" },
        { id: "external", name: "Second screen only", desc: "Use only your external display", glyph: "\ue7f3" }
    ]

    readonly property var accessibilityGroups: [
        {
            heading: "Vision",
            items: [
                { id: "magnifier", name: "Magnifier", desc: "See words and images better", glyph: "\ue721" },
                { id: "narrator", name: "Narrator", desc: "Your built-in screen reader", glyph: "\ue7f4" },
                { id: "colorFilters", name: "Color filters", desc: "Distinguish among colors easily", glyph: "\ue790" }
            ]
        },
        {
            heading: "Hearing",
            items: [
                { id: "liveCaptions", name: "Live captions", desc: "Real time audio transcription", glyph: "\ue8c1" },
                { id: "monoAudio", name: "Mono audio", desc: "Combine left and right audio channels", glyph: "\ue767" }
            ]
        },
        {
            heading: "Motor and Mobility",
            items: [
                { id: "voiceAccess", name: "Voice access", desc: "Interact with your PC using voice", glyph: "\ue720" },
                { id: "stickyKeys", name: "Sticky keys", desc: "Use shortcuts one key at a time", glyph: "\ue765" }
            ]
        }
    ]

    function displayModeLabel(id) {
        const m = displayModes.find(e => e.id === (id || displayTopology))
        return m ? m.name : "Extend"
    }

    function activeAccessibilityCount() {
        let n = 0
        for (const k of Object.keys(accessibility || {})) if (accessibility[k]) n++
        return n
    }

    function _run(args) {
        if (Shell.shuttingDown) return false
        if (runner.running) return false
        runner.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", scriptPath
        ].concat(args || [])
        if (typeof runner.run === "function") runner.run()
        else if (typeof runner.start === "function") runner.start()
        return true
    }

    function refresh() {
        return _run(["-Action", "query"])
    }

    function setDisplayMode(mode) {
        if (!mode) return false
        displayTopology = mode
        return _run(["-Action", "setDisplay", "-Mode", String(mode)])
    }

    function setAccessibility(feature, enabled) {
        if (!feature) return false
        const next = Object.assign({}, accessibility)
        next[feature] = !!enabled
        accessibility = next
        return _run(["-Action", "setAccessibility", "-Feature", String(feature), "-Enable", enabled ? "1" : "0"])
    }

    // Toggles Wi-Fi & Bluetooth radios off cleanly without admin, remembering which
    // radios were on so toggling Airplane mode off restores them.
    function toggleAirplane(wifiObj, btObj) {
        const currentlyOn = airplaneActive || airplaneOs
        if (!currentlyOn) {
            _restoreWifi = !!(wifiObj?.available && wifiObj?.enabled)
            _restoreBt = !!(btObj?.radioOn)
            airplaneActive = true
            if (wifiObj?.available && wifiObj?.enabled) wifiObj.setEnabled(false)
            if (btObj?.radioOn) btObj.setRadio(false)
        } else {
            airplaneActive = false
            if (_restoreWifi && wifiObj?.available) wifiObj.setEnabled(true)
            if (_restoreBt && btObj) btObj.setRadio(true)
            // If OS-level Airplane mode is locked on, open Windows Airplane settings so user can release it.
            if (airplaneOs) Qt.openUrlExternally("ms-settings:network-airplanemode")
        }
    }

    readonly property Process runner: Process {
        id: runner
        objectName: "system-quick-runner"
        format: "json"
        timeout: 12000
        onFinished: {
            if (!data || !data.ok) return
            if (typeof data.display === "string" && data.display) svc.displayTopology = data.display
            if (typeof data.airplaneOs === "boolean") svc.airplaneOs = data.airplaneOs
            if (data.accessibility && typeof data.accessibility === "object") {
                svc.accessibility = {
                    magnifier: !!data.accessibility.magnifier,
                    narrator: !!data.accessibility.narrator,
                    colorFilters: !!data.accessibility.colorFilters,
                    liveCaptions: !!data.accessibility.liveCaptions,
                    monoAudio: !!data.accessibility.monoAudio,
                    voiceAccess: !!data.accessibility.voiceAccess,
                    stickyKeys: !!data.accessibility.stickyKeys
                }
            }
        }
    }
}
