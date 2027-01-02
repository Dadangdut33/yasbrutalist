pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQml.Models
import Yasb
import "../../BrutKit"
import "../../BrutSkin"
import "../Model.js" as Model

// Multi-monitor Custom Neo-Brutalist On-Screen Display (OSD) controller.
// Shows on the active/cursor monitor, primary monitor, a named monitor, OR all displays simultaneously.
QtObject {
    id: ctrl

    required property var theme
    readonly property Look kit: Look {
        theme: ctrl.theme
        strongFont.family: "Segoe UI"
        titleFont.family: "Segoe UI"
        smallFont.family: "Segoe UI"
    }
    readonly property var cfg: Shell.liveOsd
    readonly property var activeCfg: Model.osdConfigFor(cfg, kind)
    readonly property int shadowSize: 5

    property bool armed: false
    property bool active: false
    property string kind: "volume"
    property string heading: "Volume"
    property string subtitle: ""
    property string glyph: "\ue767"
    property int level: 50
    property string requestedScreen: ""
    property real reveal: 0

    property int lastVol: -1
    property bool lastMuted: false
    property int lastBri: -1
    property bool lastPlaying: false
    property string lastMediaTrack: ""
    property bool lastDnd: false

    function mediaSubtitle() {
        const t = media.title || ""
        const a = media.artist || ""
        if (t && a) return t + "  ·  " + a
        return t || a || media.appName || ""
    }

    function mediaTrackKey() {
        return (media.title || "") + "|" + (media.artist || "") + "|" + (media.appId || "")
    }

    readonly property Timer mediaSettleTimer: Timer {
        interval: 160
        repeat: false
        onTriggered: {
            if (!ctrl.cfg.enabled || !ctrl.cfg.media) return
            if (!media.available || !(media.title || media.artist || media.playing)) return
            ctrl.lastMediaTrack = ctrl.mediaTrackKey()
            ctrl.trigger("media", media.playing ? "Playing" : "Paused", -1, ctrl.mediaSubtitle(), media.playing ? "\uf5b0" : "\uf8ae", "")
        }
    }

    readonly property bool verticalStyle: activeCfg.style === "vertical"
    readonly property bool cardStyle: activeCfg.style === "card"
    readonly property bool hasLevel: level >= 0
    readonly property bool hasMeter: hasLevel && activeCfg.showBar
    readonly property int cardW: verticalStyle ? (hasMeter ? 66 : 84) : (cardStyle ? 324 : 284)
    readonly property int cardH: verticalStyle
        ? (hasMeter ? (activeCfg.showPercent ? 268 : 244) : 118)
        : (cardStyle ? (hasMeter ? 104 : 82) : 62)

    readonly property bool isLockOff: kind === "lock-off"
    readonly property bool isDndOff: kind === "dnd" && heading.toLowerCase().includes("off")
    readonly property bool isMediaPaused: kind === "media" && heading.toLowerCase().includes("pause")

    readonly property string statusTagText: {
        if (hasLevel) return level <= 0 && kind === "volume" ? "MUTED" : (level + "%")
        if (kind === "lock-on") return "ON"
        if (kind === "lock-off") return "OFF"
        if (kind === "dnd") return isDndOff ? "OFF" : "ON"
        if (kind === "media") return isMediaPaused ? "PAUSED" : "PLAYING"
        return ""
    }

    readonly property color statusTagFill: {
        if (kind === "volume" && level <= 0) return kit.coral
        if (kind === "lock-off" || isDndOff || isMediaPaused) return kit.inset
        if (kind === "lock-on") return kit.green
        return badgeTone
    }

    readonly property string cardHeadingText: {
        if (kind === "lock-on" || kind === "lock-off")
            return heading.replace(/\s+(On|Off)$/i, "").trim() || heading
        if (kind === "dnd") return "Do Not Disturb"
        return heading
    }

    readonly property string verticalTitleText: {
        if (kind === "lock-on" || kind === "lock-off") {
            const base = heading.replace(/\s+(On|Off)$/i, "").trim()
            if (/^scroll/i.test(base)) return "Scroll"
            if (/^insert/i.test(base)) return "Insert"
            return base || heading
        }
        if (kind === "dnd") return "DND"
        if (kind === "media") return subtitle || heading
        if (kind === "brightness") return "Bright"
        return heading
    }

    readonly property color badgeTone: {
        if (kind === "volume") return level <= 0 ? kit.coral : kit.accent
        if (kind === "brightness") return kit.yellow
        if (kind === "media") return isMediaPaused ? kit.inset : kit.pink
        if (kind === "dnd") return isDndOff ? kit.inset : kit.purple
        if (kind === "lock-on") return kit.yellow
        if (kind === "lock-off") return kit.inset
        return kit.green
    }
    readonly property color accentStripeTone: {
        if (kind === "lock-off") return kit.coral
        if (isDndOff || isMediaPaused) return kit.secondary
        return badgeTone
    }

    component OsdBadge: Rectangle {
        id: badge
        property int glyphSize: 18
        radius: 10
        color: ctrl.badgeTone
        border.width: 2
        border.color: ctrl.kit.ink

        Text {
            anchors.centerIn: parent
            text: ctrl.glyph
            font.family: ctrl.kit.iconFont.family
            font.pixelSize: badge.glyphSize
            color: (ctrl.isLockOff || ctrl.isDndOff || ctrl.isMediaPaused)
                ? ctrl.kit.secondary
                : Skin.readable(ctrl.badgeTone, ctrl.kit.onFill)
            opacity: ctrl.isLockOff ? 0.52 : 1.0
        }

        // Crossed-out diagonal slash for lock-key OFF states (Caps/Num/Scroll/Insert Off)
        Item {
            objectName: "osd-lock-off-slash"
            visible: ctrl.isLockOff
            anchors.centerIn: parent
            width: Math.round(parent.width * 0.78)
            height: 6
            rotation: -45
            Rectangle {
                anchors.centerIn: parent
                width: parent.width + 2
                height: 5
                radius: 2.5
                color: ctrl.badgeTone
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: 2.5
                radius: 1.25
                color: ctrl.kit.coral
            }
        }
    }

    readonly property var targetScreens: {
        const scrs = Qt.application.screens
        if (!scrs || scrs.length === 0) return []
        const pref = activeCfg.screen || "cursor"
        if (pref === "all") return Array.from(scrs)
        if (requestedScreen) {
            const exact = scrs.find(s => s.name === requestedScreen)
            if (exact) return [exact]
        }
        if (pref === "primary") return [scrs[0]]
        if (pref !== "cursor") {
            const named = scrs.find(s => s.name === pref)
            if (named) return [named]
        }
        const hostName = Shell.hostBar?.screenName ?? ""
        return [scrs.find(s => s.name === hostName) ?? scrs[0]]
    }

    property double lastContinuousSoundAt: 0

    function shouldPlaySound(k) {
        return !!Model.osdConfigFor(cfg, k).sound
    }

    function playFeedbackSound(k, lvl) {
        if (Shell.shuttingDown) return ""
        const kindName = String(k || "custom")
        const eff = Model.osdConfigFor(cfg, kindName)
        if (!eff.sound) return ""
        const st = eff.soundStyle || "pop"
        const numLevel = (typeof lvl === "number" && isFinite(lvl)) ? Math.max(-1, Math.min(100, Math.round(lvl))) : -1
        const isContinuous = (kindName === "volume" && numLevel > 0) || kindName === "brightness"
        const now = Date.now()
        if (isContinuous && (now - lastContinuousSoundAt) < 60) return ""
        if (isContinuous) lastContinuousSoundAt = now
        let wav = "pop"
        if (kindName === "lock-on") wav = st === "glass" ? "glass" : "toggle_on"
        else if (kindName === "lock-off" || (kindName === "volume" && numLevel <= 0)) wav = "toggle_off"
        else if (st === "marimba") wav = "toggle_on"
        else if (st === "glass") wav = "glass"
        Shell.playUiSound(wav, isContinuous)
        return wav
    }

    function volumeGlyph(v, m) {
        if (m) return "\ue74f"
        if (v <= 0) return "\ue992"
        if (v < 35) return "\ue993"
        if (v < 70) return "\ue994"
        return "\ue995"
    }

    function trigger(k, titleText, val, sub, iconGlyph, screenName) {
        if (Shell.shuttingDown) return
        kind = k || "custom"
        heading = titleText || "Status"
        level = (typeof val === "number" && isFinite(val)) ? Math.max(-1, Math.min(100, Math.round(val))) : -1
        subtitle = sub || ""
        glyph = iconGlyph || (kind === "brightness" ? "\ue706" : kind === "media" ? "\ue8d6" : kind === "dnd" ? "\ue708" : "\ue767")
        requestedScreen = screenName || ""
        hideAnim.stop()
        if (!active) {
            reveal = 0
            active = true
        }
        const eff = Model.osdConfigFor(cfg, kind)
        showAnim.restart()
        dismissTimer.interval = Math.max(600, Math.min(8000, eff.duration ?? 1800))
        dismissTimer.restart()
        playFeedbackSound(kind, level)
    }

    function hideAll() {
        mediaSettleTimer.stop()
        dismissTimer.stop()
        showAnim.stop()
        hideAnim.stop()
        active = false
        reveal = 0
    }

    readonly property Timer armTimer: Timer {
        interval: 650
        running: true
        repeat: false
        onTriggered: {
            ctrl.lastVol = audio.volume
            ctrl.lastMuted = audio.muted
            ctrl.lastBri = light.brightness
            ctrl.lastPlaying = media.playing
            ctrl.lastMediaTrack = ctrl.mediaTrackKey()
            ctrl.lastDnd = dnd.active
            ctrl.armed = true
        }
    }

    readonly property Timer dismissTimer: Timer {
        interval: 1800
        repeat: false
        onTriggered: hideAnim.restart()
    }

    readonly property NumberAnimation showAnim: NumberAnimation {
        target: ctrl; property: "reveal"
        to: 1; duration: Motion.ms(145); easing.type: Easing.OutCubic
    }

    readonly property SequentialAnimation hideAnim: SequentialAnimation {
        NumberAnimation { target: ctrl; property: "reveal"; to: 0; duration: Motion.ms(150); easing.type: Easing.InCubic }
        ScriptAction { script: ctrl.active = false }
    }

    function handleVolumeKey(key) {
        if (!audio.available) return
        if (key === "mute") audio.toggleMute()
        else if (key === "up" || key === "down") {
            if (audio.muted) audio.toggleMute()
            audio.setVolume(Math.max(0, Math.min(100, audio.volume + (key === "up" ? 2 : -2))))
        }
    }

    readonly property AudioOutput audio: AudioOutput {
        id: audio
        onVolumeChanged: {
            if (!ctrl.armed) { ctrl.lastVol = volume; return }
            if (volume === ctrl.lastVol) return
            ctrl.lastVol = volume
            if (ctrl.cfg.enabled && ctrl.cfg.volume && !Shell.isOsdSuppressed("volume"))
                ctrl.trigger("volume", muted ? "Muted" : "Volume", muted ? 0 : volume, deviceName, ctrl.volumeGlyph(volume, muted), "")
        }
        onMutedChanged: {
            if (!ctrl.armed) { ctrl.lastMuted = muted; return }
            if (muted === ctrl.lastMuted) return
            ctrl.lastMuted = muted
            if (ctrl.cfg.enabled && ctrl.cfg.volume && !Shell.isOsdSuppressed("volume"))
                ctrl.trigger("volume", muted ? "Muted" : "Volume", muted ? 0 : volume, deviceName, ctrl.volumeGlyph(volume, muted), "")
        }
    }

    readonly property DisplayBrightness light: DisplayBrightness {
        id: light
        // Only poll DDC/CI hardware brightness after startup settles and when brightness OSD is enabled;
        // avoids keeping BrightnessDDCPoll hammering monitor handles during YASB screen-update reloads.
        pollInterval: (ctrl.armed && ctrl.cfg.enabled && ctrl.cfg.brightness && !Shell.shuttingDown) ? 5000 : 0
        onBrightnessChanged: {
            if (!ctrl.armed) { ctrl.lastBri = brightness; return }
            if (brightness === ctrl.lastBri) return
            ctrl.lastBri = brightness
            if (ctrl.cfg.enabled && ctrl.cfg.brightness && available && !Shell.isOsdSuppressed("brightness"))
                ctrl.trigger("brightness", "Brightness", brightness, "Display", "\ue706", "")
        }
    }

    readonly property NowPlaying media: NowPlaying {
        id: media
        objectName: "osd-media-source"
        onPlayingChanged: {
            if (!ctrl.armed) {
                ctrl.lastPlaying = playing
                ctrl.lastMediaTrack = ctrl.mediaTrackKey()
                return
            }
            if (playing !== ctrl.lastPlaying) {
                ctrl.lastPlaying = playing
                // Wait briefly for Windows SMTC MediaPropertiesChanged so we show the NEW track title, not the previous one
                ctrl.mediaSettleTimer.restart()
            } else if (ctrl.active && ctrl.kind === "media" && available) {
                // Live-refresh the visible media OSD if metadata updates right after playback starts
                ctrl.heading = playing ? "Playing" : "Paused"
                ctrl.subtitle = ctrl.mediaSubtitle()
                ctrl.glyph = playing ? "\uf5b0" : "\uf8ae"
            }
        }
        onTitleChanged: {
            if (!ctrl.armed) { ctrl.lastMediaTrack = ctrl.mediaTrackKey(); return }
            const key = ctrl.mediaTrackKey()
            if (ctrl.active && ctrl.kind === "media" && available) {
                ctrl.subtitle = ctrl.mediaSubtitle()
            }
            if (key !== ctrl.lastMediaTrack) {
                ctrl.lastMediaTrack = key
                if (ctrl.cfg.enabled && ctrl.cfg.media && available && playing && title) {
                    ctrl.mediaSettleTimer.restart()
                }
            }
        }
        onArtistChanged: {
            if (ctrl.active && ctrl.kind === "media" && available)
                ctrl.subtitle = ctrl.mediaSubtitle()
        }
    }

    readonly property DoNotDisturb dnd: DoNotDisturb {
        id: dnd
        onActiveChanged: {
            if (!ctrl.armed) { ctrl.lastDnd = active; return }
            if (active === ctrl.lastDnd) return
            ctrl.lastDnd = active
            if (ctrl.cfg.enabled && ctrl.cfg.dnd && available)
                ctrl.trigger("dnd", active ? "Do Not Disturb On" : "Do Not Disturb Off", -1, active ? "Notifications silenced" : "Notifications resumed", "\ue708", "")
        }
    }

    // One click-through OSD surface per active target monitor
    readonly property Instantiator windows: Instantiator {
        model: ctrl.active && !Shell.shuttingDown ? ctrl.targetScreens : []
        delegate: Window {
            id: win

            required property var modelData
            required property int index
            readonly property var scr: modelData ?? Qt.application.screens[0]
            readonly property var insets: ctrl.activeCfg.afterBars ? Shell.visibleBarInsets(scr)
                : ({ left: 0, right: 0, top: 0, bottom: 0 })
            readonly property int offX: Math.max(0, Math.min(320, ctrl.activeCfg.offsetX ?? ctrl.activeCfg.offset ?? 48))
            readonly property int offY: Math.max(0, Math.min(320, ctrl.activeCfg.offsetY ?? ctrl.activeCfg.offset ?? 48))
            readonly property int shiftX: Math.max(-320, Math.min(320, ctrl.activeCfg.shiftX ?? 0))
            readonly property int shiftY: Math.max(-320, Math.min(320, ctrl.activeCfg.shiftY ?? 0))
            readonly property string pos: ctrl.activeCfg.position

            title: "Yasbrutalist OSD"
            objectName: index === 0 ? "yasbrutalist-osd" : ("yasbrutalist-osd-" + index)
            screen: scr
            transientParent: null
            flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
                | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput | Qt.NoDropShadowWindowHint
            color: "transparent"
            width: ctrl.cardW + ctrl.shadowSize
            height: ctrl.cardH + ctrl.shadowSize
            x: {
                const vx = (scr?.virtualX ?? 0) + insets.left
                const sw = (scr?.width ?? 1280) - insets.left - insets.right
                let target
                if (pos === "top-left" || pos === "bottom-left" || pos === "left-center") target = vx + offX
                else if (pos === "top-right" || pos === "bottom-right" || pos === "right-center") target = vx + sw - width - offX
                else target = vx + Math.round((sw - width) / 2) + shiftX
                return Math.max(vx, Math.min(vx + sw - width, target))
            }
            y: {
                const vy = (scr?.virtualY ?? 0) + insets.top
                const sh = (scr?.height ?? 720) - insets.top - insets.bottom
                let target
                if (pos.startsWith("top")) target = vy + offY
                else if (pos === "left-center" || pos === "right-center") target = vy + Math.round((sh - height) / 2) + shiftY
                else target = vy + sh - height - offY
                return Math.max(vy, Math.min(vy + sh - height, target))
            }
            visible: !!scr && ctrl.active && !Shell.shuttingDown
            Component.onCompleted: if (visible) raise()

            Item {
                anchors.fill: parent
                opacity: ctrl.reveal
                scale: 0.93 + 0.07 * ctrl.reveal
                transform: Translate {
                    x: win.pos === "left-center" ? (1 - ctrl.reveal) * -14 : win.pos === "right-center" ? (1 - ctrl.reveal) * 14 : 0
                    y: win.pos.startsWith("top") ? (1 - ctrl.reveal) * -12 : win.pos.startsWith("bottom") ? (1 - ctrl.reveal) * 12 : 0
                }

                // Hard neo-brutalist offset shadow
                Rectangle {
                    x: ctrl.shadowSize; y: ctrl.shadowSize
                    width: ctrl.cardW; height: ctrl.cardH
                    radius: ctrl.verticalStyle ? 16 : 14
                    color: ctrl.kit.slab
                    border.width: 2; border.color: ctrl.kit.ink
                }

                // Main OSD face
                Rectangle {
                    width: ctrl.cardW; height: ctrl.cardH
                    radius: ctrl.verticalStyle ? 16 : 14
                    color: Qt.alpha(ctrl.kit.paper, Skin.popupOpacity)
                    border.width: 3; border.color: ctrl.kit.ink

                    // 1. PILL STYLE
                    Row {
                        visible: !ctrl.verticalStyle && !ctrl.cardStyle
                        anchors { fill: parent; margins: 10 }
                        spacing: 10

                        OsdBadge {
                            width: 40; height: 40; radius: 10
                            glyphSize: 18
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Column {
                            readonly property int rightSlotW: (ctrl.hasLevel && ctrl.activeCfg.showPercent)
                                ? 52
                                : (!ctrl.hasLevel && ctrl.statusTagText !== "" ? pillStatusTag.width + 10 : 0)
                            width: Math.max(60, parent.width - 50 - rightSlotW)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5

                            Text {
                                width: parent.width; elide: Text.ElideRight
                                text: ctrl.hasLevel ? ctrl.heading : ctrl.cardHeadingText
                                textFormat: Text.PlainText
                                font: ctrl.kit.strongFont; color: ctrl.kit.text
                            }

                            Rectangle {
                                visible: ctrl.hasMeter
                                width: parent.width; height: 11; radius: 5
                                color: ctrl.kit.inset
                                border.width: 2; border.color: ctrl.kit.ink
                                Rectangle {
                                    x: 2; y: 2; height: parent.height - 4; radius: 3
                                    width: Math.max(0, Math.round((parent.width - 4) * Math.max(0, ctrl.level) / 100))
                                    color: ctrl.badgeTone
                                    Behavior on width { enabled: Motion.speed > 0; NumberAnimation { duration: Motion.ms(75) } }
                                }
                            }

                            Text {
                                visible: !ctrl.hasMeter && ctrl.subtitle !== ""
                                width: parent.width; elide: Text.ElideRight
                                text: ctrl.subtitle; textFormat: Text.PlainText
                                font: ctrl.kit.smallFont; color: ctrl.kit.secondary
                            }
                        }

                        Text {
                            visible: ctrl.hasLevel && ctrl.activeCfg.showPercent
                            width: 44
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            text: ctrl.level + "%"
                            font.family: "Cascadia Mono"; font.pixelSize: 15; font.weight: Font.Black
                            color: ctrl.kit.text
                        }

                        Rectangle {
                            id: pillStatusTag
                            visible: !ctrl.hasLevel && ctrl.statusTagText !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            height: 22; width: pillTagTxt.implicitWidth + 14; radius: 6
                            color: ctrl.statusTagFill
                            border.width: 1.5; border.color: ctrl.kit.ink
                            Text {
                                id: pillTagTxt
                                anchors.centerIn: parent
                                text: ctrl.statusTagText
                                font.family: "Segoe UI"; font.pixelSize: 10; font.weight: Font.Black; font.letterSpacing: 0.4
                                color: Qt.colorEqual(ctrl.statusTagFill, ctrl.kit.inset)
                                    ? ctrl.kit.text
                                    : Skin.readable(ctrl.statusTagFill, ctrl.kit.onFill)
                            }
                        }
                    }

                    // 2. CARD STYLE (adaptive height, left accent bar, state pill, full-width titles)
                    Row {
                        visible: ctrl.cardStyle
                        anchors { fill: parent; margins: 12 }
                        spacing: 11

                        // Crisp neo-brutalist vertical accent stripe
                        Rectangle {
                            width: 6
                            height: parent.height
                            radius: 3
                            color: ctrl.accentStripeTone
                            border.width: 1.5; border.color: ctrl.kit.ink
                        }

                        Column {
                            width: parent.width - 17
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 10

                            Item {
                                width: parent.width
                                height: 46

                                OsdBadge {
                                    id: cardBadge
                                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                    width: 44; height: 44; radius: 11
                                    glyphSize: 19
                                }

                                // Right-side metric pill (72% / MUTED) or status tag (ON / OFF / PLAYING / PAUSED)
                                Rectangle {
                                    id: cardRightPill
                                    visible: (ctrl.hasLevel && ctrl.activeCfg.showPercent) || (!ctrl.hasLevel && ctrl.statusTagText !== "")
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    height: ctrl.hasLevel ? 30 : 24
                                    width: cardPillTxt.implicitWidth + (ctrl.hasLevel ? 16 : 14)
                                    radius: 8
                                    color: ctrl.hasLevel
                                        ? (ctrl.kind === "volume" && ctrl.level <= 0 ? ctrl.kit.coral : ctrl.kit.inset)
                                        : ctrl.statusTagFill
                                    border.width: 2; border.color: ctrl.kit.ink

                                    Text {
                                        id: cardPillTxt
                                        anchors.centerIn: parent
                                        text: ctrl.hasLevel
                                            ? (ctrl.kind === "volume" && ctrl.level <= 0 ? "MUTE" : (ctrl.level + "%"))
                                            : ctrl.statusTagText
                                        font.family: ctrl.hasLevel ? "Cascadia Mono" : "Segoe UI"
                                        font.pixelSize: ctrl.hasLevel ? 15 : 10
                                        font.weight: Font.Black
                                        font.letterSpacing: ctrl.hasLevel ? 0 : 0.5
                                        color: Qt.colorEqual(parent.color, ctrl.kit.inset)
                                            ? ctrl.kit.text
                                            : Skin.readable(parent.color, ctrl.kit.onFill)
                                    }
                                }

                                Column {
                                    anchors {
                                        left: cardBadge.right; leftMargin: 10
                                        right: cardRightPill.visible ? cardRightPill.left : parent.right
                                        rightMargin: cardRightPill.visible ? 10 : 0
                                        verticalCenter: parent.verticalCenter
                                    }
                                    spacing: 2

                                    Text {
                                        width: parent.width; elide: Text.ElideRight
                                        text: ctrl.cardHeadingText; textFormat: Text.PlainText
                                        font: ctrl.kit.titleFont; color: ctrl.kit.text
                                    }
                                    Text {
                                        visible: ctrl.subtitle !== ""
                                        width: parent.width; elide: Text.ElideRight
                                        text: ctrl.subtitle; textFormat: Text.PlainText
                                        font: ctrl.kit.smallFont; color: ctrl.kit.secondary
                                    }
                                }
                            }

                            Rectangle {
                                visible: ctrl.hasMeter
                                width: parent.width; height: 16; radius: 7
                                color: ctrl.kit.inset
                                border.width: 2; border.color: ctrl.kit.ink
                                Rectangle {
                                    x: 2; y: 2; height: parent.height - 4; radius: 4
                                    width: Math.max(0, Math.round((parent.width - 4) * Math.max(0, ctrl.level) / 100))
                                    color: ctrl.badgeTone
                                    Behavior on width { enabled: Motion.speed > 0; NumberAnimation { duration: Motion.ms(75) } }
                                }
                            }
                        }
                    }

                    // 3. VERTICAL BAR STYLE (slim balanced gauge for meter events; compact totem for status events)
                    Column {
                        visible: ctrl.verticalStyle
                        anchors.centerIn: parent
                        width: parent.width - 14
                        spacing: ctrl.hasMeter ? 8 : 7

                        OsdBadge {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: ctrl.hasMeter ? 38 : 42
                            height: ctrl.hasMeter ? 38 : 42
                            radius: 10
                            glyphSize: ctrl.hasMeter ? 17 : 19
                        }

                        // Tall upright gauge for Volume / Brightness (matches volume hotzone height)
                        Rectangle {
                            visible: ctrl.hasMeter
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 34; height: 180; radius: 10
                            color: ctrl.kit.inset
                            border.width: 2; border.color: ctrl.kit.ink
                            Rectangle {
                                x: 2
                                width: parent.width - 4
                                height: Math.max(0, Math.round((parent.height - 4) * Math.max(0, ctrl.level) / 100))
                                y: parent.height - 2 - height
                                radius: 7
                                color: ctrl.badgeTone
                                Behavior on height { enabled: Motion.speed > 0; NumberAnimation { duration: Motion.ms(75) } }
                            }
                        }

                        // Crisp numeric percentage / MUTE readout under the gauge
                        Text {
                            visible: ctrl.hasMeter && ctrl.activeCfg.showPercent
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: (ctrl.kind === "volume" && ctrl.level <= 0) ? "MUTE" : (ctrl.level + "%")
                            font.family: "Cascadia Mono"; font.pixelSize: 12; font.weight: Font.Black
                            color: ctrl.kit.text
                        }

                        // Compact status pill + clean short title for Media / DND / Lock keys (and no-bar mode)
                        Rectangle {
                            objectName: "osd-vertical-status-pill"
                            visible: !ctrl.hasMeter && ctrl.statusTagText !== ""
                            anchors.horizontalCenter: parent.horizontalCenter
                            height: 20; width: Math.min(parent.width, vertTagTxt.implicitWidth + 12); radius: 6
                            color: ctrl.statusTagFill
                            border.width: 1.5; border.color: ctrl.kit.ink
                            Text {
                                id: vertTagTxt
                                anchors.centerIn: parent
                                width: Math.min(implicitWidth, parent.width - 8)
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: ctrl.statusTagText
                                font.family: "Segoe UI"; font.pixelSize: 9; font.weight: Font.Black; font.letterSpacing: 0.4
                                color: Qt.colorEqual(ctrl.statusTagFill, ctrl.kit.inset)
                                    ? ctrl.kit.text
                                    : Skin.readable(ctrl.statusTagFill, ctrl.kit.onFill)
                            }
                        }

                        Text {
                            objectName: "osd-vertical-title"
                            visible: !ctrl.hasMeter
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            maximumLineCount: 2
                            wrapMode: Text.WordWrap
                            elide: Text.ElideRight
                            text: ctrl.verticalTitleText
                            textFormat: Text.PlainText
                            font.family: "Segoe UI"; font.pixelSize: 11; font.weight: Font.Bold
                            color: ctrl.kit.text
                        }
                    }
                }
            }
        }
    }
}
