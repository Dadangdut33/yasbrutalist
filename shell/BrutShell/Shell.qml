pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import QtQml.Models
import Yasb
import Yasb.Common
import Yasb.Themes
import "desktop/Grid"
import "desktop/Tiles"
import "overlays"
import "services"
import "services/Matugen" as Matugen
import "../BrutSkin"
import "../../widgets/Agenda"
import "../../widgets/Clipboard"
import "Model.js" as Model
import "Release.js" as Release

QtObject {
    id: shell

    readonly property string path: decodeURIComponent(Qt.resolvedUrl("../../config.yaml").toString().replace("file:///", ""))
    readonly property string configDir: path.replace(/[\\/][^\\/]+$/, "")
    // YASB can replace every bar without recreating this singleton.
    property string source: FileStore.read(path)
    readonly property var state: Model.parse(source)
    // One writer across all bars, dashboards, and displays.
    property bool historyReady: {
        try { return !!JSON.parse(FileStore.read(shellData.file("onboarding.json")) || "{}").completed }
        catch (_) { return false }
    }
    readonly property NetworkHistory networkLog: NetworkHistory {
        policy: Model.networkSettings(shell.state)
        ready: shell.historyReady
    }
    readonly property ScreenTimeLog screenTime: ScreenTimeLog {
        policy: Model.screenTimeSettings(shell.state)
        ready: shell.historyReady && shell.shellDaemonReady && !shell.shuttingDown
        onRecordingChanged: syncScreenTimeDaemon()
        onPolicyChanged: syncScreenTimeDaemon()
        onAppLimitReached: (appId, appName, limitMin) => {
            if (!shell.shuttingDown)
                shell.showScreenTimeReminder(appId, appName, limitMin, false, false)
        }
        function syncScreenTimeDaemon() {
            if (!shell.shuttingDown && shell.shellDaemonReady)
                shell.enqueueDaemonCmd({action:"screenTime", enabled:recording, trackApps:!!policy.trackApps})
        }
    }
    readonly property var bars: Model.surfaces(state ?? Model.defaults())
    property Window editor: null
    property var center: null
    property Window desktopEditor: null
    property Window quickDrawer: null
    property Window dashboardDrawer: null
    property Window launcherOverlay: null
    property Window quickDeckOverlay: null
    property Window wallpaperPicker: null
    property Window clipboardPlus: null
    property Window screenTimeReminderWin: null
    property Window powerMenuOverlay: null
    // Read the foreground HWND before creating a tool window changes focus.
    readonly property ActiveWindowTracker pasteTarget: ActiveWindowTracker { monitorExclusive: false }
    property Window onboarding: null
    property QtObject osdOverlay: null
    property QtObject toastStack: null
    property bool hotkeysMounted: false
    property bool windowsTaskbarHidden: false
    property bool shuttingDown: false
    property var externalWmStates: ({})
    readonly property bool externalWmConnected: {
        const map = externalWmStates || {}
        for (const k of Object.keys(map)) if (map[k]) return true
        return false
    }
    function reportExternalWm(key, connected) {
        const k = String(key || "")
        if (!k) return
        const nextVal = !!connected
        if (!!externalWmStates[k] === nextVal) return
        const next = Object.assign({}, externalWmStates)
        if (nextVal) next[k] = true
        else delete next[k]
        externalWmStates = next
    }
    property var hostBar: null
    property var desktopTheme: null
    // Declarative persistent Theme owned by the Shell singleton so bar reloads never destroy
    // the Theme bound to open Settings, Onboarding, Desktop widgets, or overlay windows.
    readonly property Theme shellTheme: Theme {
        readonly property string mono: Qt.fontFamilies().includes("JetBrains Mono") ? "JetBrains Mono" : "Cascadia Mono"
        colors {
            text: Skin.live.text
            textSecondary: Skin.live.secondary
            textTertiary: Skin.live.tertiary
            textDisabled: Skin.live.disabled
            textOnAccent: Skin.live.onFill
            background: Skin.live.paper
            backgroundSecondary: Skin.live.inset
            card: Skin.live.face
            cardBorder: Skin.live.ink
            border: Skin.live.ink
            divider: Skin.live.ink
            hover: Qt.alpha(Skin.live.text, 0.08)
            pressed: Qt.alpha(Skin.live.text, 0.15)
            selected: Qt.alpha(Skin.live.text, 0.14)
            control: Skin.live.face
            controlHover: Skin.live.highlight
            controlPressed: Skin.live.pressed
            controlBorder: Skin.live.ink
            smoke: Qt.alpha("#000000", 0.4)
            accent: Skin.live.accent
            success: Skin.live.success
            warning: Skin.live.warning
            critical: Skin.live.critical
        }
        bar {
            background: colors.background
            border: colors.border
            font.family: mono
            font.pixelSize: 13
            font.weight: Font.Bold
            iconFont.family: "Segoe Fluent Icons"
            iconFont.pixelSize: 15
        }
        popup {
            background: colors.background
            border: colors.border
            radius: 14
            gap: 12
            openDuration: Motion.ms(140)
            closeDuration: Motion.ms(100)
            font.family: mono
        }
        menu {
            background: colors.background
            border: colors.border
            radius: 10
            font.family: mono
            font.pixelSize: 13
            openDuration: Motion.ms(90)
        }
    }
    readonly property var activeTheme: shellTheme
    property var hotzoneHovers: ({})
    readonly property bool hotzoneHovered: Object.keys(hotzoneHovers).some(k => !!hotzoneHovers[k])
    property int hotzoneRaiseTick: 0
    readonly property Timer hotzoneRaiseTimer: Timer {
        interval: 380
        repeat: false
        onTriggered: shell.hotzoneRaiseTick += 1
    }
    function raiseHotzones() {
        hotzoneRaiseTimer.restart()
    }
    // Only the launcher belongs to QML. Recovery must survive the outgoing process.
    readonly property Process guardLauncher: Process {
        command: ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", shell.configDir + "/shell/BrutShell/scripts/reload_guard.ps1"]
        format: "lines"
        timeout: 10000
    }

    // Stagger background daemons after bar creation so YASB finishes building all bars & monitors smoothly
    // on startup / display hotplug reloads without spawning 4+ PowerShell instances in the same tick.
    readonly property Timer startupStage1: Timer {
        interval: 260; repeat: false
        onTriggered: {
            if (shell.shuttingDown) return
            shell.syncWindowsTaskbar()
            shell.ensureOsd()
            shell.ensureToastStack()
            startupStage2.start()
        }
    }
    readonly property Timer startupStage2: Timer {
        interval: 380; repeat: false
        onTriggered: {
            if (shell.shuttingDown) return
            shell.startShellDaemon()
            shell.syncHotkeys()
            startupStage3.start()
        }
    }
    readonly property Timer startupStage3: Timer {
        interval: 520; repeat: false
        onTriggered: {
            if (shell.shuttingDown) return
            AgendaStore.start()
            if (Model.screenRecovery(shell.state)) shell.guardLauncher.run()
            shell.networkLog.start()
            shell.screenTime.start()
            shell.syncLockKeysWatcher()
            shell.syncNativeSuppression()
        }
    }

    function teardown() {
        if (shuttingDown) return
        shuttingDown = true
        try { motionWm.disconnectNow() } catch (_) {}
        try { ClipboardStore?.stopWatcher() } catch (_) {}
        networkLog.flush()
        screenTime.flush()
        for (const t of [
            startupStage1, startupStage2, startupStage3,
            hotzoneRaiseTimer, gridHideTimer, hotkeyRestartTimer, suppressRestartTimer,
            privacyRetry, clipboardCheck, autoUpdateTimer,
            ClipboardStore?.watchRetry,
            aiUsage?.warmTimer, aiUsage?.pollTimer, aiUsage?.clockTick,
            github?.warmTimer, github?.pollTimer,
            fileShelf?.warmTimer,
            networkLog?.checkpoint, screenTime?.checkpoint
        ]) {
            if (t) try { t.stop() } catch (_) {}
        }
        for (const proc of [
            privacyWatcher, hotkeyDaemon, nativeSuppressor, lockKeysDaemon, shellDaemon,
            taskbarKeeper, taskbarRunner, clipboardHelper, dwmRunner, customCmdRunner, autoUpdateProc,
            aiUsage?.proc, fileShelf?.scanner, fileShelf?.cleaner, github?.fetchProc, github?.authProc,
            matugen?.checker, matugen?.runner, themeSync?.detectProc, themeSync?.exportProc,
            ClipboardStore?.watchRunner, ClipboardStore?.pollRunner, ClipboardStore?.copyRunner, ClipboardStore?.openRunner
        ]) {
            if (proc && proc.running) {
                try {
                    if (typeof proc.kill === "function") proc.kill()
                    else if (typeof proc.stop === "function") proc.stop()
                } catch (_) {}
            }
        }
        // Never spawn a new powershell Process during aboutToQuit; it can stall YASB's 10s screen-update reload.
        windowsTaskbarHidden = false
        suppressedBars = []
        externalWmStates = ({})
        for (const inst of [grids, gridHuds, hotzones, tiles]) {
            if (!inst) continue
            for (let i = 0; i < inst.count; ++i) {
                const o = inst.objectAt(i)
                if (o) try {
                    if (typeof o.close === "function") o.close()
                    if (typeof o.hide === "function") o.hide()
                } catch (_) {}
            }
        }
        for (const w of [editor, desktopEditor, quickDrawer, dashboardDrawer, launcherOverlay, quickDeckOverlay, wallpaperPicker, clipboardPlus, screenTimeReminderWin, powerMenuOverlay, adminWindow, onboarding, osdOverlay, toastStack, center]) {
            if (!w) continue
            try {
                if (typeof w.hideAll === "function") w.hideAll()
                else {
                    if (typeof w.close === "function") w.close()
                    if (typeof w.hide === "function") w.hide()
                }
            } catch (_) {}
        }
    }

    readonly property Connections appQuitWatcher: Connections {
        target: Qt.application
        function onAboutToQuit() { shell.teardown() }
    }

    Component.onCompleted: {
        if (!desktopTheme) desktopTheme = shellTheme
        protectSettings(source, false)
        startupStage1.start()
    }
    Component.onDestruction: teardown()
    readonly property string taskbarScript: decodeURIComponent(Qt.resolvedUrl("scripts/taskbar_visibility.ps1").toString().replace("file:///", ""))
    readonly property Process taskbarKeeper: Process {
        id: taskbarKeeper
        format: "lines"
        timeout: 0
    }
    readonly property Process taskbarRunner: Process {
        id: taskbarRunner
        format: "json"
        timeout: 4000
    }
    readonly property bool wantHideWindowsTaskbar: !!(shell.state?.dock?.enabled && shell.state?.dock?.hideWindowsTaskbar)
    onWantHideWindowsTaskbarChanged: syncWindowsTaskbar()

    function syncWindowsTaskbar() {
        if (wantHideWindowsTaskbar) {
            if (windowsTaskbarHidden && taskbarKeeper.running) return
            windowsTaskbarHidden = true
            taskbarKeeper.command = [
                "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                "-File", taskbarScript, "-Action", "keepHidden"
            ]
            if (typeof taskbarKeeper.run === "function") taskbarKeeper.run()
            else if (typeof taskbarKeeper.start === "function") taskbarKeeper.start()
        } else if (windowsTaskbarHidden || taskbarKeeper.running) {
            restoreWindowsTaskbar()
        }
    }

    function restoreWindowsTaskbar() {
        windowsTaskbarHidden = false
        if (taskbarKeeper.running && typeof taskbarKeeper.kill === "function")
            taskbarKeeper.kill()
        runTaskbarAction("show")
    }

    function runTaskbarAction(action) {
        taskbarRunner.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", taskbarScript, "-Action", action
        ]
        if (typeof taskbarRunner.run === "function") taskbarRunner.run()
        else if (typeof taskbarRunner.start === "function") taskbarRunner.start()
    }
    readonly property var liveClipboard: Model.clipboardSettings(shell.editor ? shell.editor.draft : shell.state)
    readonly property var liveOsd: Model.osdSettings(shell.editor ? shell.editor.draft : shell.state)
    readonly property var liveNotifications: Model.notificationSettings(shell.editor ? shell.editor.draft : shell.state)
    readonly property var liveBackdrop: Model.backdropSettings(shell.editor ? shell.editor.draft : shell.state)
    readonly property string backdropScript: decodeURIComponent(Qt.resolvedUrl("scripts/backdrop.ps1").toString().replace("file:///", ""))
    readonly property string shellDaemonScript: decodeURIComponent(Qt.resolvedUrl("scripts/shell_daemon.ps1").toString().replace("file:///", ""))
    readonly property string shellDaemonCmdFile: shellData.file("shell_daemon_cmd.json")
    property bool shellDaemonReady: false
    property var everythingInfo: ({ state: "unknown", connected: false, instance: "", version: "", dbLoaded: false })
    property var imeState: ({ langId: 0, primary: 0, supported: false, open: false, conv: 0, hwnd: 0 })
    property int _imeWatchers: 0
    signal everythingSearchResult(string seq, var payload)
    // Follow actual instances so hidden windows and missing monitors reserve no space.
    property var barInstances: []
    function visibleBarInsets(display) {
        const result = { left: 0, right: 0, top: 0, bottom: 0 }
        if (!display || screenCovered(display)) return result
        for (const item of barInstances) {
            if (!item?.visible || !item.spec) continue
            const host = item.barWindow
            if (!host?.visible || (item.screenName || host.screen?.name || Qt.application.screens[0]?.name) !== display.name) continue
            const edge = item.edge
            const x = host.x - display.virtualX
            const y = host.y - display.virtualY
            const extent = edge === "left" ? x + host.width : edge === "right" ? display.width - x
                : edge === "top" ? y + host.height : display.height - y
            result[edge] = Math.max(result[edge], Math.min(Model.depth(item.spec), extent))
        }
        return result
    }

    property var coveredScreens: []
    function screenCovered(display) {
        if (!display || shuttingDown) return false
        return coveredScreens.some(origin => origin[0] === display.virtualX && origin[1] === display.virtualY)
    }
    // The host window survives layout reloads. Track it here so destruction
    // of the previous layout cannot make a covered window visible again.
    property var suppressedBars: []
    function syncBarVisibility(host, covered) {
        if (!host || shuttingDown) return
        const suppressed = suppressedBars.includes(host)
        if (covered && host.visible) {
            if (!suppressed) suppressedBars = suppressedBars.filter(w => !!w).concat([host])
            host.hide()
        } else if (!covered && suppressed) {
            suppressedBars = suppressedBars.filter(w => w && w !== host)
            if (!host.visible) host.show()
        }
    }

    property int _daemonSeq: 0

    readonly property Process shellDaemon: Process {
        id: shellDaemon
        format: "lines"
        timeout: 0
        onReceived: line => {
            if (shell.shuttingDown || !line) return
            const text = String(line).trim()
            if (!text.startsWith("{")) return
            try {
                const msg = JSON.parse(text)
                if (msg.ready === true) {
                    shell.shellDaemonReady = true
                    if (shell._imeWatchers > 0) shell.enqueueDaemonCmd({ action: "imeWatch", enabled: true })
                }
                if (Number.isFinite(msg.photoX) && Number.isFinite(msg.photoY) && shell.watchPhotoHover)
                    shell.photoPointer = Qt.point(msg.photoX, msg.photoY)
                if (msg.type === "ime") {
                    shell.imeState = {
                        langId: Number(msg.langId) || 0,
                        primary: Number(msg.primary) || 0,
                        supported: !!msg.supported,
                        open: !!msg.open,
                        conv: Number(msg.conv) || 0,
                        hwnd: Number(msg.hwnd) || 0
                    }
                }
                if (Number.isFinite(msg.idleMs)) shell.screenTime.capture(msg.idleMs, Date.now(), msg.appId || "", msg.appName || "", msg.appPath || "")
                if (Array.isArray(msg.covered)) shell.coveredScreens = msg.covered
                if (msg.action === "copyPaste") ClipboardStore.finishFastCopy(msg)
                if (msg.action === "getSystemWallpaper" && typeof msg.path === "string" && msg.path) {
                    shell.systemWallpaperReceived(msg.path)
                }
                if (msg.action === "everythingSearch") {
                    shell.everythingInfo = {
                        state: msg.state || (msg.connected ? "connected" : "offline"),
                        connected: !!msg.connected,
                        instance: msg.instance || "",
                        version: msg.version || "",
                        dbLoaded: !!msg.dbLoaded
                    }
                    shell.everythingSearchResult(String(msg.seq || ""), msg)
                }
            } catch (_) {
                if (text.includes('"ready":true')) shell.shellDaemonReady = true
            }
        }
        onFinished: { shell.shellDaemonReady = false; shell.coveredScreens = [] }
        onFailed: { shell.shellDaemonReady = false; shell.coveredScreens = [] }
    }

    function setImeWatching(delta) {
        const prev = _imeWatchers
        _imeWatchers = Math.max(0, _imeWatchers + delta)
        if (!shuttingDown && shellDaemonReady) {
            if (prev === 0 && _imeWatchers > 0) enqueueDaemonCmd({ action: "imeWatch", enabled: true })
            else if (prev > 0 && _imeWatchers === 0) enqueueDaemonCmd({ action: "imeWatch", enabled: false })
        }
    }

    function queryIme(hwnd) {
        if (!shuttingDown && shellDaemonReady)
            enqueueDaemonCmd({ action: "imeQuery", hwnd: Number(hwnd || 0) })
    }

    function setImeMode(open, conv, hwnd) {
        const target = Number(hwnd || imeState.hwnd || 0)
        // Optimistic UI update so the bar badge responds immediately (also works in offscreen tests)
        imeState = Object.assign({}, imeState, {
            open: !!open,
            conv: Number(conv) >= 0 ? Number(conv) : imeState.conv,
            hwnd: target
        })
        if (!shuttingDown && shellDaemonReady) {
            enqueueDaemonCmd({ action: "imeSet", hwnd: target, open: !!open, conv: Number(conv) })
            return true
        }
        return false
    }

    function fastCopyPaste(text, target, delayMs, paste) {
        if (!shellDaemonReady || typeof text !== "string" || text.length > 65536) return false
        return enqueueDaemonCmd({
            action: "copyPaste",
            text: text,
            target: Number(target || 0),
            delayMs: Math.max(0, Math.min(1000, Math.round(delayMs ?? 50))),
            paste: !!paste
        })
    }

    function startShellDaemon() {
        if (shuttingDown || shellDaemon.running) return
        ClipboardStore.fastPasteHandler = shell.fastCopyPaste
        shellDaemon.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", shellDaemonScript, "-CommandFile", shellDaemonCmdFile
        ]
        if (typeof shellDaemon.run === "function") shellDaemon.run()
        else if (typeof shellDaemon.start === "function") shellDaemon.start()
    }

    function enqueueDaemonCmd(obj) {
        if (!shellDaemonReady || !shellDaemon.running) return false
        _daemonSeq += 1
        const seqStr = String(_daemonSeq).padStart(6, "0") + "-" + Date.now()
        const payload = Object.assign({ seq: seqStr }, obj)
        const qFile = shellData.file("sdq_" + seqStr + ".json")
        return FileStore.write(qFile, JSON.stringify(payload)) ? seqStr : false
    }

    function searchEverything(query, maxResults) {
        if (shuttingDown || !shellDaemonReady) return ""
        const seq = enqueueDaemonCmd({
            action: "everythingSearch",
            query: String(query || ""),
            max: Math.max(1, Math.min(80, Number(maxResults || 40)))
        })
        return typeof seq === "string" ? seq : ""
    }

    property string lastUiSound: ""
    property int uiSoundCount: 0
    function playUiSound(soundName, noStop) {
        if (shuttingDown || !soundName) return
        lastUiSound = String(soundName)
        uiSoundCount += 1
        const wavPath = decodeURIComponent(Qt.resolvedUrl("sounds/" + soundName + ".wav").toString().replace("file:///", ""))
        if (enqueueDaemonCmd({ action: "sound", wav: wavPath, noStop: !!noStop })) return
        // Instant fallback if backdrop daemon is still starting up
        if (typeof Notifier !== "undefined" && typeof Notifier.playSound === "function") {
            try { Notifier.playSound(wavPath) } catch (_) {
                try { Notifier.playSound() } catch (__) {}
            }
        }
    }

    property double lastNotificationSoundAt: 0
    function playNotificationSound(soundId, force) {
        const id = soundId || "none"
        if (id === "none" || shuttingDown) return
        const now = Date.now()
        if (!force && (now - lastNotificationSoundAt) < 1200) return
        lastNotificationSoundAt = now
        const map = {
            "default": "message",
            "chime": "message_instant",
            "pop": "pop",
            "alert": "toggle_on"
        }
        playUiSound(map[id] ?? "message")
    }

    // Zero-CPU Win32 keyboard hook watching Caps Lock, Num Lock, Scroll Lock, and Insert for OSD
    readonly property string lockKeysScript: decodeURIComponent(Qt.resolvedUrl("scripts/lockkeys_daemon.ps1").toString().replace("file:///", ""))
    property string lastBatteryMode: ""
    property double lastBatteryNotice: 0
    function batteryStatus(mode, level) {
        if (!mode || mode === lastBatteryMode) return
        const first = lastBatteryMode === ""
        lastBatteryMode = mode
        if ((first && !mode.startsWith("Battery")) || Date.now() - lastBatteryNotice < 1500) return
        lastBatteryNotice = Date.now()
        showToast("Battery", mode, level + "%" + (mode.startsWith("Battery") ? " left · plug in" : " battery"), mode.startsWith("Battery") ? "warning" : "normal", "\ue83f")
    }

    property int privacyUsers: 0
    property string privacySnapshot: ""
    onPrivacyUsersChanged: {
        if (privacyUsers > 0) startPrivacyWatcher()
        else if (privacyWatcher.running) privacyWatcher.kill()
    }
    function startPrivacyWatcher() {
        if (shuttingDown || privacyUsers < 1 || privacyWatcher.running) return
        const args = ["powershell.exe", "-Mta", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", configDir + "/widgets/Privacy/privacy_status.ps1", "-Watch"]
        const folder = Model.fileShelfSettings(state).categories.find(c => c.id === "screenshots")?.path
        if (folder) args.push("-ScreenshotFolder", folder)
        privacyWatcher.command = args
        privacyWatcher.run()
    }
    readonly property Process privacyWatcher: Process {
        format: "lines"; timeout: 0
        onReceived: line => {
            const snapshot = String(line).trim()
            if (snapshot.startsWith("{")) shell.privacySnapshot = snapshot
        }
        onFinished: if (!shell.shuttingDown && shell.privacyUsers > 0) shell.privacyRetry.restart()
        onFailed: if (!shell.shuttingDown && shell.privacyUsers > 0) shell.privacyRetry.restart()
    }
    readonly property Timer privacyRetry: Timer { interval: 15000; onTriggered: shell.startPrivacyWatcher() }

    property var lockState: ({})
    property int lockWidgets: 0
    readonly property bool wantLockKeysOsd: lockWidgets > 0 || !!(liveOsd.enabled && (liveOsd.capslock || liveOsd.numlock || liveOsd.scrolllock || liveOsd.insertKey))
    onWantLockKeysOsdChanged: syncLockKeysWatcher()

    readonly property Process lockKeysDaemon: Process {
        id: lockKeysDaemon
        format: "lines"
        timeout: 0
        onReceived: line => {
            if (shell.shuttingDown || !line) return
            const text = String(line).trim()
            if (!text.startsWith("{")) return
            try {
                const msg = JSON.parse(text)
                if (msg.initial) { shell.lockState = msg.initial; return }
                if (!msg.key) return
                const keys = Object.assign({}, shell.lockState)
                keys[msg.key] = !!msg.on
                shell.lockState = keys
                const o = shell.liveOsd
                if (!o.enabled) return
                if (msg.key === "capslock" && o.capslock)
                    shell.showOsd(msg.on ? "lock-on" : "lock-off", msg.on ? "Caps Lock On" : "Caps Lock Off", -1, msg.on ? "Uppercase enabled" : "Lowercase", "\ue755", "")
                else if (msg.key === "numlock" && o.numlock)
                    shell.showOsd(msg.on ? "lock-on" : "lock-off", msg.on ? "Num Lock On" : "Num Lock Off", -1, msg.on ? "Numeric keypad active" : "Navigation keys", "\ue8ef", "")
                else if (msg.key === "scrolllock" && o.scrolllock)
                    shell.showOsd(msg.on ? "lock-on" : "lock-off", msg.on ? "Scroll Lock On" : "Scroll Lock Off", -1, msg.on ? "Scroll lock enabled" : "Scroll lock off", "\ue8cb", "")
                else if (msg.key === "insertKey" && o.insertKey)
                    shell.showOsd(msg.on ? "lock-on" : "lock-off", msg.on ? "Overwrite Mode" : "Insert Mode", -1, "Insert key toggled", "\ue70f", "")
            } catch (_) {}
        }
    }

    function syncLockKeysWatcher() {
        if (shuttingDown) return
        if (wantLockKeysOsd) {
            if (lockKeysDaemon.running) return
            lockKeysDaemon.command = [
                "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                "-File", lockKeysScript
            ]
            if (typeof lockKeysDaemon.run === "function") lockKeysDaemon.run()
            else if (typeof lockKeysDaemon.start === "function") lockKeysDaemon.start()
        } else if (lockKeysDaemon.running && typeof lockKeysDaemon.kill === "function") {
            lockKeysDaemon.kill()
        }
    }

    function toggleLockKey(name) {
        const vkMap = { capslock: 0x14, numlock: 0x90, scrolllock: 0x91, insertKey: 0x2D }
        const vk = vkMap[name] || 0
        if (!vk) return false
        if (shellDaemonReady && enqueueDaemonCmd({ action: "toggleLockKey", vk: vk })) return true
        // Fallback for offscreen tests or when daemon hasn't started yet
        const next = Object.assign({}, lockState)
        next[name] = !next[name]
        lockState = next
        return true
    }
    property bool gridOverride: false
    property bool liveGridEnabled: false
    property int liveGridSize: Model.defaultGridSize
    property bool liveGridAutoShow: true
    property bool draggingDesktop: false
    property var dragScreen: null
    property bool gridLinger: false
    property bool gridPinned: false
    property var gridHudHovers: ({})
    readonly property bool gridHudHovered: Object.keys(gridHudHovers).some(k => !!gridHudHovers[k])
    readonly property var savedGrid: Model.gridSettings(state)
    readonly property bool gridEnabled: gridOverride ? liveGridEnabled : savedGrid.enabled
    readonly property int gridSize: gridOverride ? liveGridSize : savedGrid.size
    readonly property bool gridAutoShow: gridOverride ? liveGridAutoShow : savedGrid.autoShow
    readonly property bool gridVisible: gridPinned || (!gridAutoShow && gridEnabled) || (gridAutoShow && (draggingDesktop || gridLinger))
    readonly property bool gridHudActive: gridVisible && !draggingDesktop
    readonly property Timer gridHideTimer: Timer {
        interval: 2200
        repeat: false
        running: shell.gridLinger && !shell.draggingDesktop && !shell.gridHudHovered && !shell.gridPinned
        onTriggered: shell.gridLinger = false
    }
    readonly property Binding motion: Binding {
        target: Motion
        property: "speed"
        value: Model.speed(shell.editor ? shell.editor.draft.animation : shell.state?.animation)
    }
    readonly property Binding skinBackdropMode: Binding { target: Skin; property: "backdropMode"; value: shell.liveBackdrop.mode }
    readonly property Binding skinBlurEnabled: Binding { target: Skin; property: "blurEnabled"; value: shell.liveBackdrop.blur }
    readonly property Binding themeMotion: Binding {
        target: Skin; property: "themeTransition"
        value: Model.themeTransitionSettings(shell.editor ? shell.editor.draft : shell.state)
    }
    readonly property Binding popupMotion: Binding {
        target: Motion; property: "popupEffect"
        value: (shell.editor ? shell.editor.draft : shell.state)?.popupEffect ?? "slide"
    }
    readonly property Binding skinPopupConnected: Binding { target: Skin; property: "popupConnected"; value: Model.popupStyle(shell.editor ? shell.editor.draft : shell.state) === "connected" }
    readonly property Binding skinBarOpacity: Binding { target: Skin; property: "barOpacity"; value: shell.liveBackdrop.barOpacity / 100 }
    readonly property Binding skinPopupOpacity: Binding { target: Skin; property: "popupOpacity"; value: shell.liveBackdrop.popupOpacity / 100 }
    readonly property Binding skinSettingsOpacity: Binding { target: Skin; property: "settingsOpacity"; value: shell.liveBackdrop.settingsOpacity / 100 }

    readonly property bool hotkeysEnabled: Model.hotkeySettings(shell.state).enabled
    readonly property string hotkeyScreen: Model.hotkeySettings(shell.state).screen
    readonly property var activeHotkeys: {
        const hk = Model.hotkeySettings(shell.state)
        if (!hk.enabled) return []
        const list = []
        for (const action of Model.hotkeyActions) {
            const entry = hk.items[action.id]
            const norm = entry && entry.enabled && entry.keys ? Model.normalizeHotkey(entry.keys) : ""
            if (norm) list.push({ id: action.id, keys: norm })
        }
        for (const c of hk.custom) {
            const norm = c.enabled && c.keys && c.command.trim() !== "" ? Model.normalizeHotkey(c.keys) : ""
            if (norm) list.push({ id: "custom:" + c.id, keys: norm, command: c.command })
        }
        return list
    }
    readonly property var blockedHotkeys: {
        const hk = Model.hotkeySettings(shell.state)
        if (!hk.enabled) return []
        // A block suppresses the Windows action even if the shell owns the same keys.
        const list = []
        for (const b of hk.blocked) {
            const norm = b.enabled && b.keys ? Model.normalizeHotkey(b.keys) : ""
            if (norm && !list.includes(norm)) list.push(norm)
        }
        return list
    }
    readonly property var hotkeyMap: {
        const m = {}
        for (const item of activeHotkeys) m[item.id] = item.keys
        return m
    }
    readonly property string hotkeySpec: activeHotkeys.map(a => a.id + "=" + a.keys).join(";")
    readonly property string blockedHotkeySpec: blockedHotkeys.join(";")
    readonly property string hotkeyScript: decodeURIComponent(Qt.resolvedUrl("scripts/hotkey_daemon.ps1").toString().replace("file:///", ""))
    property string _activeHotkeySig: ""

    property int clipboardOwner: 0
    property string adminKeys: ""
    readonly property int adminKeyCount: adminKeys ? adminKeys.split(",").filter(Boolean).length : 0
    property bool ignoreAdminPrompts: false
    property var dismissedAdminPids: ({})
    readonly property bool hasAdminPromptOverrides: ignoreAdminPrompts || Object.keys(dismissedAdminPids).length > 0
    property bool adminPromptOpen: false
    property Window adminWindow: null
    function dismissAdminPid(pid) {
        const id = Number(pid || 0)
        if (!id) return
        const next = Object.assign({}, dismissedAdminPids)
        next[String(id)] = true
        dismissedAdminPids = next
    }
    function resumeAdminPrompts() {
        ignoreAdminPrompts = false
        dismissedAdminPids = ({})
    }
    function hotkeyLabel(actionId) {
        const id = String(actionId ?? "")
        if (id.startsWith("custom:")) {
            const cid = id.slice("custom:".length)
            const entry = Model.hotkeySettings(shell.state).custom.find(c => c.id === cid)
            return entry?.name || "Custom shortcut"
        }
        return Model.hotkeyActions.find(a => a.id === id)?.name || "Shell shortcut"
    }
    function offerShortcutHelper(action, display, adminPid, adminApp) {
        if (ignoreAdminPrompts || adminPromptOpen || adminWindow || clipboardAdmin || !clipboardOwner
            || !adminKeys || clipboardHelperBusy || shuttingDown) return
        const pidNum = Number(adminPid || 0)
        if (pidNum > 0 && dismissedAdminPids[String(pidNum)]) return
        const isWindowPrompt = action === "*"
        const shortcut = isWindowPrompt ? "" : hotkeyFor(action)
        if (!isWindowPrompt && !shortcut) return
        const comp = Qt.createComponent(Qt.resolvedUrl("overlays/ShortcutAdminWindow.qml"))
        if (comp.status !== Component.Ready) { console.error(comp.errorString()); return }
        adminWindow = comp.createObject(null, {
            theme: activeTheme,
            display: display ?? Qt.application.screens[0],
            shortcut: shortcut,
            actionName: isWindowPrompt ? (String(adminApp || "").trim() || "Administrator app") : hotkeyLabel(action),
            adminPid: pidNum,
            adminApp: String(adminApp || "").trim()
        })
        if (adminWindow) adminWindow.present()
    }
    property bool clipboardAdmin: false
    property string clipboardHelperState: "idle"
    readonly property bool clipboardHelperBusy: clipboardHelper.running ||
        ["requesting", "starting", "verifying", "stopping"].includes(clipboardHelperState)
    readonly property string clipboardHelperError: {
        switch (clipboardHelperState) {
        case "cancelled": return "Windows approval was cancelled. The helper is off."
        case "failed": return "Windows could not launch the helper. Check that Windows PowerShell can run win_v_admin.ps1."
        case "startFailed": return "Windows approved the request, but the shortcut listener did not start."
        case "unconfirmed": return "The shortcut service did not confirm that the helper is active. Check your bindings and try again."
        case "stopFailed": return "The helper is still active. Try stopping it again."
        default: return ""
        }
    }
    // The launcher and shortcut daemon report independently. Only the daemon
    // can confirm the listener is active, even if PowerShell exits successfully.
    readonly property Timer clipboardCheck: Timer {
        interval: 3000
        onTriggered: {
            if (shell.clipboardHelperState === "verifying") shell.clipboardHelperState = "unconfirmed"
            else if (shell.clipboardHelperState === "stopping") shell.clipboardHelperState = "stopFailed"
        }
    }
    readonly property Process clipboardHelper: Process {
        timeout: 0
        format: "lines"
        onReceived: line => {
            if (shell.clipboardHelperState !== "requesting") return
            if (String(line).trim() === "approved") shell.clipboardHelperState = "starting"
            if (String(line).trim() === "cancelled") shell.clipboardHelperState = "cancelled"
        }
        onFinished: code => shell.finishClipboardHelper(code)
        onFailed: shell.finishClipboardHelper(-1)
    }

    function finishClipboardHelper(code) {
        if (shuttingDown || !clipboardOwner) return
        const state = clipboardHelperState
        if (state === "stopping") {
            if (code) clipboardHelperState = "stopFailed"
            else clipboardCheck.restart()
        } else if (state === "requesting" || state === "starting") {
            if (code === 1223) clipboardHelperState = "cancelled"
            else if (code) clipboardHelperState = state === "starting" ? "startFailed" : "failed"
            else {
                clipboardHelperState = "verifying"
                clipboardCheck.restart()
            }
        }
    }

    function setClipboardHelper(start) {
        if (!clipboardOwner || !adminKeys || clipboardHelperBusy || shuttingDown || start === clipboardAdmin) return
        clipboardHelperState = start ? "requesting" : "stopping"
        clipboardHelper.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-File",
            shell.configDir + "/shell/BrutShell/scripts/win_v_admin.ps1",
            "-Keys", adminKeys,
            "-OwnerId", String(clipboardOwner), "-Mode", start ? "Start" : "Stop"
        ]
        clipboardHelper.run()
    }

    function resetClipboardHelper() {
        clipboardCheck.stop()
        clipboardOwner = 0
        adminKeys = ""
        clipboardAdmin = false
        clipboardHelperState = "idle"
    }

    readonly property Process hotkeyDaemon: Process {
        id: hotkeyDaemon
        onFinished: shell.resetClipboardHelper()
        onFailed: shell.resetClipboardHelper()
        format: "lines"
        timeout: 0
        onReceived: line => {
            if (shell.shuttingDown || !line) return
            const text = String(line).trim()
            if (!text.startsWith("{")) return
            try {
                const msg = JSON.parse(text)
                if (msg.ready) {
                    shell.clipboardOwner = Number(msg.clipboardOwner || 0)
                    if (!shell.clipboardOwner) shell.adminKeys = ""
                }
                if (msg.adminKeys && /^[0-9]{1,7}(,[0-9]{1,7})*$/.test(msg.adminKeys)) shell.adminKeys = msg.adminKeys
                if (typeof msg.clipboardAdmin === "boolean" && shell.clipboardOwner) {
                    clipboardCheck.stop()
                    shell.clipboardAdmin = msg.clipboardAdmin
                    shell.clipboardHelperState = msg.clipboardAdmin ? "active" : "idle"
                }
                if (msg.ready && !msg.hookActive && (msg.blocked || msg.hooked))
                    console.warn("Windows shortcut interception unavailable", msg.hookError)
                if (msg.action || msg.needsAdmin) {
                    let display = Qt.application.screens[0]
                    if (msg.hasPt) {
                        const scrs = Qt.application.screens
                        for (let i = 0; i < scrs.length; ++i) {
                            const s = scrs[i]
                            if (msg.x >= s.virtualX && msg.x < s.virtualX + s.width
                                && msg.y >= s.virtualY && msg.y < s.virtualY + s.height) {
                                display = s
                                break
                            }
                        }
                    }
                    if (msg.needsAdmin) shell.offerShortcutHelper(msg.needsAdmin, display, msg.adminPid, msg.adminApp)
                    else shell.triggerAction(msg.action, display?.name ?? "", msg.target)
                }
            } catch (_) {}
        }
    }
    readonly property Timer hotkeyRestartTimer: Timer {
        id: hotkeyRestartTimer
        interval: 80
        repeat: false
        onTriggered: shell.startHotkeyDaemon()
    }

    onHotkeySpecChanged: syncHotkeys()
    onBlockedHotkeySpecChanged: syncHotkeys()
    onHotkeyScreenChanged: syncHotkeys()
    onIgnoreAdminPromptsChanged: syncHotkeys()

    function syncHotkeys() {
        if (shuttingDown) return
        const sig = hotkeySpec + "|" + blockedHotkeySpec + "|" + hotkeyScreen + "|" + (ignoreAdminPrompts ? "1" : "0")
        const hasAny = hotkeySpec !== "" || blockedHotkeySpec !== ""
        if (sig === _activeHotkeySig && (!hasAny || hotkeyDaemon.running)) return
        _activeHotkeySig = sig
        if (hotkeyDaemon.running && typeof hotkeyDaemon.kill === "function")
            hotkeyDaemon.kill()
        if (!hasAny) return
        hotkeyRestartTimer.restart()
    }

    function startHotkeyDaemon() {
        if (shuttingDown || (!hotkeySpec && !blockedHotkeySpec)) return
        const args = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", hotkeyScript, "-Spec", hotkeySpec, "-BlockSpec", blockedHotkeySpec, "-ScreenMode", hotkeyScreen || "cursor"
        ]
        if (ignoreAdminPrompts) args.push("-IgnoreAdminPrompts")
        hotkeyDaemon.command = args
        if (typeof hotkeyDaemon.run === "function") hotkeyDaemon.run()
        else if (typeof hotkeyDaemon.start === "function") hotkeyDaemon.start()
    }

    // Opt-in Win32 suppressor for native Windows OSD and Notification Toast popups (OFF by default).
    readonly property string suppressScript: decodeURIComponent(Qt.resolvedUrl("scripts/native_suppress.ps1").toString().replace("file:///", ""))
    readonly property bool wantHideWindowsOsd: !!(liveOsd.enabled && liveOsd.hideWindowsOsd)
    readonly property bool wantHideWindowsToasts: !!(liveNotifications.enabled && liveNotifications.hideWindowsToasts)
    readonly property bool routeVolumeKeys: wantHideWindowsOsd && !!osdOverlay?.armed && !!osdOverlay?.audio?.available
    readonly property string suppressSig: [wantHideWindowsOsd, wantHideWindowsToasts, routeVolumeKeys].join("|")
    property string _activeSuppressSig: ""

    readonly property Process nativeSuppressor: Process {
        id: nativeSuppressor
        format: "lines"
        timeout: 0
        onReceived: line => {
            if (!shell.shuttingDown && shell.routeVolumeKeys)
                shell.osdOverlay.handleVolumeKey(String(line).trim())
        }
    }
    readonly property Timer suppressRestartTimer: Timer {
        id: suppressRestartTimer
        interval: 450
        repeat: false
        onTriggered: shell.startNativeSuppressor()
    }

    onSuppressSigChanged: syncNativeSuppression()

    function syncNativeSuppression() {
        if (shuttingDown) return
        if (suppressSig === _activeSuppressSig && ((!wantHideWindowsOsd && !wantHideWindowsToasts) || nativeSuppressor.running)) return
        _activeSuppressSig = suppressSig
        if (nativeSuppressor.running && typeof nativeSuppressor.kill === "function")
            nativeSuppressor.kill()
        if (!wantHideWindowsOsd && !wantHideWindowsToasts) return
        suppressRestartTimer.restart()
    }

    function startNativeSuppressor() {
        if (shuttingDown || (!wantHideWindowsOsd && !wantHideWindowsToasts)) return
        nativeSuppressor.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", suppressScript,
            "-HideOsd", wantHideWindowsOsd ? "1" : "0",
            "-VolumeKeys", routeVolumeKeys ? "1" : "0",
            "-HideToasts", wantHideWindowsToasts ? "1" : "0"
        ]
        if (typeof nativeSuppressor.run === "function") nativeSuppressor.run()
        else if (typeof nativeSuppressor.start === "function") nativeSuppressor.start()
    }

    function hotkeyFor(actionId) {
        return hotkeyMap[actionId] ?? ""
    }

    function hotkeyOwnerFor(screenName) {
        const primary = Qt.application.screens[0]?.name ?? ""
        const all = shell.bars ?? []
        const matches = b => b.screen === "**" || b.screen === screenName || (b.screen === "primary" && (!primary || screenName === primary))
        const preferred = all.find(b => b.style !== "border" && b.id !== "dock" && matches(b))
        if (preferred) return preferred.id
        const fallback = all.find(matches)
        return fallback ? fallback.id : ""
    }

    // Unified popup placement for Floating vs Connected-to-bar/frame attachment.
    // Resolves the exact monitor from bar.screenName, respects adjacent frame insets so
    // right/left-side popups never slide beneath a frame border, and reports flush corner flags.
    function placePopup(popup, widget, bar, alignment) {
        if (!popup || !widget) return
        const edge = bar?.edge ?? "top"
        const scrs = Qt.application.screens
        const scr = scrs.find(s => s.name === (bar?.screenName ?? "")) ?? widget.Screen ?? scrs[0]
        const virtX = scr?.virtualX ?? 0
        const virtY = scr?.virtualY ?? 0
        const scrW = scr?.width ?? 1280
        const scrH = scr?.height ?? 720
        const availH = scr?.desktopAvailableHeight ?? scrH
        const connected = !!Skin.popupConnected
        const gap = connected ? 0 : (bar?.theme?.popup?.gap ?? 10)
        const barWin = widget.Window?.window ?? bar?.Window?.window ?? null
        const wPos = widget.mapToGlobal(0, 0)
        const barX = barWin ? barWin.x : wPos.x
        const barY = barWin ? barWin.y : wPos.y
        const barW = barWin ? barWin.width : widget.width
        const barH = barWin ? barWin.height : widget.height

        const mode = bar?.mode ?? ""
        const inset = bar?.inset ?? 0
        const cross = bar?.cross ?? (edge === "left" || edge === "right" ? barW : barH)
        const islShadow = bar?.islandShadow ?? 0
        const thick = mode === "frame"
            ? (bar?.frameWidth ?? cross)
            : mode === "separated"
                ? ((bar?.chipCrossPos ?? 0) + (bar?.chipCrossSize ?? cross))
                : Math.max(0, cross - islShadow)
        const overlap = connected ? (mode === "frame" && !bar?.spec?.borderColor ? 0 : 2) : 0

        const safe = Model.safeInsets(shell.state, scr?.name ?? "", scrs[0]?.name ?? "")
        const sideLeft = connected ? Math.max(0, safe.left - overlap) : Math.max(8, safe.left > 0 ? safe.left + 6 : 8)
        const sideRight = connected ? Math.max(0, safe.right - overlap) : Math.max(8, safe.right > 0 ? safe.right + 6 : 8)
        const sideTop = connected ? Math.max(0, safe.top - overlap) : Math.max(8, safe.top > 0 ? safe.top + 6 : 8)
        const sideBottom = connected ? Math.max(0, safe.bottom - overlap) : Math.max(8, safe.bottom > 0 ? safe.bottom + 6 : 8)

        let px = 0
        let py = 0
        if (edge === "left") {
            const surfaceRight = barX + (mode === "frame" ? thick : inset + thick)
            px = surfaceRight + gap - overlap
        } else if (edge === "right") {
            const surfaceLeft = mode === "frame"
                ? (barX + barW - thick)
                : mode === "separated"
                    ? (barX + (bar?.chipCrossPos ?? 0))
                    : barX
            px = surfaceLeft - popup.width - gap + overlap
        } else if (edge === "bottom") {
            const surfaceTop = mode === "frame"
                ? (barY + barH - thick)
                : mode === "separated"
                    ? (barY + (bar?.chipCrossPos ?? 0))
                    : barY
            py = surfaceTop - popup.height - gap + overlap
        } else {
            const surfaceBottom = barY + (mode === "frame" ? thick : inset + thick)
            py = surfaceBottom + gap - overlap
        }

        const align = alignment || "center"
        if (edge === "left" || edge === "right") {
            if (align === "top") py = wPos.y
            else if (align === "bottom") py = wPos.y + widget.height - popup.height
            else py = wPos.y + (widget.height - popup.height) / 2
        } else {
            if (align === "left") px = wPos.x
            else if (align === "right") px = wPos.x + widget.width - popup.width
            else px = wPos.x + (widget.width - popup.width) / 2
        }

        const maxH = connected ? scrH : availH
        if (edge === "left" || edge === "right") {
            const minY = virtY + sideTop
            const maxY = Math.max(minY, virtY + maxH - sideBottom - popup.height)
            popup.x = Math.round(Math.max(virtX, Math.min(px, virtX + scrW - popup.width)))
            popup.y = Math.round(Math.max(minY, Math.min(py, maxY)))
            if (popup.flushTop !== undefined) popup.flushTop = connected && safe.top > 0 && popup.y <= minY + 2
            if (popup.flushBottom !== undefined) popup.flushBottom = connected && safe.bottom > 0 && popup.y >= maxY - 2
            if (popup.flushLeft !== undefined) popup.flushLeft = false
            if (popup.flushRight !== undefined) popup.flushRight = false
        } else {
            const minX = virtX + sideLeft
            const maxX = Math.max(minX, virtX + scrW - sideRight - popup.width)
            popup.x = Math.round(Math.max(minX, Math.min(px, maxX)))
            popup.y = Math.round(Math.max(virtY, Math.min(py, virtY + maxH - popup.height)))
            if (popup.flushLeft !== undefined) popup.flushLeft = connected && safe.left > 0 && popup.x <= minX + 2
            if (popup.flushRight !== undefined) popup.flushRight = connected && safe.right > 0 && popup.x >= maxX - 2
            if (popup.flushTop !== undefined) popup.flushTop = false
            if (popup.flushBottom !== undefined) popup.flushBottom = false
        }
    }

    // Popup overrides are shared by players until saved playback settings change.
    property var sessionSources: null
    readonly property string savedSourceSignature: JSON.stringify(Model.playbackSources(state?.lyrics))
    readonly property var playbackSources: sessionSources ?? Model.playbackSources(state?.lyrics)
    onSavedSourceSignatureChanged: sessionSources = null

    function savePlaybackSources(values) {
        const disk = FileStore.read(path)
        const next = Model.parse(disk)
        if (!next) return "Cannot read config.yaml."
        const patch = Model.playbackSources(values)
        if (editor && JSON.stringify(Model.playbackSources(editor.draft.lyrics)) !== JSON.stringify(Model.playbackSources(next.lyrics)))
            return "Apply or discard your playback changes in Settings first."
        next.lyrics = Object.assign({}, next.lyrics, patch)
        const err = save(next, disk)
        if (!err) {
            sessionSources = null
            if (editor && Model.normalize(editor.baseline) === Model.normalize(disk)) {
                editor.draft.lyrics = Object.assign({}, editor.draft.lyrics, patch)
                editor.baseline = source
                editor.refresh()
            }
        }
        return err
    }

    function saveQuickTiles(order, sizes) {
        const disk = FileStore.read(path)
        const next = Model.parse(disk)
        if (!next) return "Cannot read config.yaml."
        next.quickTiles = order.slice()
        next.tileSizes = Object.assign({}, sizes)
        const err = save(next, disk)
        if (!err && editor && Model.normalize(editor.baseline) === Model.normalize(disk)) {
            editor.draft.quickTiles = Model.copy(next.quickTiles)
            editor.draft.tileSizes = Model.copy(next.tileSizes)
            editor.baseline = source
            editor.refresh()
        }
        return err
    }

    function saveDashboardPerf(perfCfg) {
        const disk = FileStore.read(path)
        const next = Model.parse(disk)
        if (!next) return "Cannot read config.yaml."
        next.dashboardPerf = Model.dashboardPerfSettings({ dashboardPerf: perfCfg })
        const err = save(next, disk)
        if (!err && editor && Model.normalize(editor.baseline) === Model.normalize(disk)) {
            editor.draft.dashboardPerf = Model.copy(next.dashboardPerf)
            editor.baseline = source
            editor.refresh()
        }
        return err
    }

    function saveDashboardTabs(tabIds) {
        if (!Array.isArray(tabIds) || !tabIds.length) return "Keep at least one dashboard tab."
        const disk = FileStore.read(path)
        const next = Model.parse(disk)
        if (!next) return "Cannot read config.yaml."
        next.dashboardTabs = tabIds.slice()
        const err = save(next, disk)
        if (!err && editor && Model.normalize(editor.baseline) === Model.normalize(disk)) {
            editor.draft.dashboardTabs = tabIds.slice()
            editor.baseline = source
            editor.refresh()
        }
        return err
    }

    function ensureOsd() {
        if (osdOverlay || shuttingDown) return osdOverlay
        const themeObj = activeTheme
        if (!themeObj) return null
        const comp = Qt.createComponent(Qt.resolvedUrl("overlays/OsdOverlay.qml"))
        if (comp.status !== Component.Ready) { console.error(comp.errorString()); return null }
        osdOverlay = comp.createObject(null, { theme: themeObj })
        return osdOverlay
    }

    function ensureToastStack() {
        if (toastStack || shuttingDown) return toastStack
        const themeObj = activeTheme
        if (!themeObj) return null
        const comp = Qt.createComponent(Qt.resolvedUrl("overlays/NotificationToastStack.qml"))
        if (comp.status !== Component.Ready) { console.error(comp.errorString()); return null }
        toastStack = comp.createObject(null, { theme: themeObj })
        return toastStack
    }

    property var _osdSuppressUntil: ({})
    function suppressOsd(kind, ms) {
        const k = String(kind || "")
        if (!k) return
        const until = Date.now() + Math.max(150, Number(ms) || 900)
        const next = Object.assign({}, _osdSuppressUntil)
        next[k] = Math.max(Number(next[k] || 0), until)
        _osdSuppressUntil = next
    }
    function isOsdSuppressed(kind) {
        const k = String(kind || "")
        if (!k) return false
        if (Number(_osdSuppressUntil[k] || 0) > Date.now()) return true
        if (quickDrawer?.visible) {
            const dk = quickDrawer.kind
            if (k === "volume" && (dk === "volume" || dk === "volumeBrightness" || dk === "controlCenter")) return true
            if (k === "brightness" && (dk === "brightness" || dk === "volumeBrightness" || dk === "controlCenter")) return true
        }
        return false
    }

    function showOsd(kind, title, value, subtitle, icon, screenName) {
        const host = ensureOsd()
        if (host && typeof host.trigger === "function")
            host.trigger(kind, title, value, subtitle || "", icon || "", screenName || "")
    }

    function playOsdFeedbackSound(kind, level) {
        const host = ensureOsd()
        if (host && typeof host.playFeedbackSound === "function")
            return host.playFeedbackSound(kind, level)
        return ""
    }

    function showToast(appName, title, body, urgency, icon) {
        const host = ensureToastStack()
        if (host && typeof host.pushToast === "function")
            host.pushToast(appName || "Yasbrutalist", title || "", body || "", urgency || "normal", icon || "", 0)
    }

    function clearToasts() {
        if (toastStack && typeof toastStack.dismissAll === "function")
            toastStack.dismissAll()
    }

    function openOnboarding(startTab, offerRestore) {
        const themeObj = activeTheme
        if (!themeObj) return
        if (onboarding) {
            if (offerRestore) onboarding.offerRestore = true
            if (startTab !== undefined) onboarding.tab = startTab
            if (startTab === 0) onboarding.step = 0
            onboarding.showNormal()
            onboarding.raise()
            onboarding.requestActivate()
            return
        }
        const comp = Qt.createComponent(Qt.resolvedUrl("overlays/Onboarding/OnboardingWindow.qml"))
        if (comp.status !== Component.Ready) { console.error(comp.errorString()); return }
        onboarding = comp.createObject(null, { theme: themeObj, tab: startTab ?? 0, offerRestore: !!offerRestore })
        onboarding?.showNormal()
        onboarding?.raise()
        onboarding?.requestActivate()
    }

    property bool firstRunChecked: false
    readonly property ShellData shellData: ShellData { scope: "BrutShell" }
    readonly property string onboardingFile: shellData.file("onboarding.json")
    readonly property string recoveryDismissedFile: shellData.file("restore-dismissed.txt")
    readonly property string settingsFile: shellData.file("settings.yaml")
    readonly property string transferFile: shellData.file("addon-transfer.json")
    property string protectedSettings: FileStore.read(settingsFile) || ""
    property string settingsWarning: ""
    readonly property bool starterConfig: !!state && Model.isStarterConfig(source)
    readonly property bool recoveryAvailable: starterConfig && !!protectedSettings
        && Model.normalize(source) !== Model.normalize(protectedSettings) && !!Model.parse(protectedSettings)

    function protectSettings(raw, explicitSave) {
        if (!raw || !Model.parse(raw)) return false
        // A freshly installed config must never replace the user's separate copy.
        if (!explicitSave && Model.isStarterConfig(raw)) return true
        if (raw === protectedSettings && FileStore.read(settingsFile) === raw) {
            settingsWarning = ""
            return true
        }
        if (!FileStore.write(settingsFile, raw) || Model.normalize(FileStore.read(settingsFile) || "") !== Model.normalize(raw)) {
            settingsWarning = "Could not verify the external settings copy. Check the data folder permissions."
            return false
        }
        if (FileStore.read(recoveryDismissedFile)) FileStore.write(recoveryDismissedFile, "")
        protectedSettings = raw
        settingsWarning = ""
        return true
    }
    readonly property string updateCheckFile: shellData.file("update_check.json")
    readonly property string updaterScript: decodeURIComponent(Qt.resolvedUrl("scripts/updater.ps1").toString().replace("file:///", ""))
    property var _autoCheckMeta: null

    function installedUpdateMeta() {
        let version = ""
        let meta = {}
        try { version = String(JSON.parse(FileStore.read(Qt.resolvedUrl("../../manifest.json"))).shellVersion ?? "") } catch (_) {}
        try {
            const raw = FileStore.read(Qt.resolvedUrl("../../.yasbrutalist-install.json"))
            if (raw) meta = JSON.parse(raw) || {}
        } catch (_) {}
        const rawChan = String(meta.channel || "").toLowerCase()
        const isNightly = rawChan === "nightly" || rawChan === "main"
        const repo = typeof meta.repo === "string" && /^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/.test(meta.repo)
            ? meta.repo : "Dadangdut33/yasbrutalist"
        return {
            channel: isNightly ? "nightly" : "release",
            version: version,
            commit: typeof meta.commit === "string" ? meta.commit.trim() : "",
            installedAt: typeof meta.installedAt === "string" ? meta.installedAt.trim() : "",
            repo: repo
        }
    }

    function isRevisionNewer(meta, revision, compareStatus) {
        const rev = String(revision || "").trim()
        if (!rev) return false
        if (meta.channel === "nightly") {
            if (!/^[a-f0-9]{7,40}$/i.test(rev) || meta.commit === rev) return false
            if (compareStatus === "behind" || compareStatus === "identical") return false
            return true
        }
        const diff = meta.version ? Release.compare(rev, meta.version) : null
        return diff !== null && diff > 0
    }

    function isUpdateCacheFreshForInstall(prev, meta) {
        if (!prev || typeof prev !== "object") return false
        if ((prev.channel || "release") !== meta.channel) return false
        if (prev.installedVersion === undefined || prev.installedVersion !== meta.version) return false
        if (prev.installedCommit === undefined || prev.installedCommit !== meta.commit) return false
        if (prev.installedAt === undefined || prev.installedAt !== meta.installedAt) return false
        return true
    }

    function saveUpdateCheckCache(channel, revision, notes, compareStatus, aheadBy) {
        const meta = installedUpdateMeta()
        if (channel !== meta.channel) return
        FileStore.write(updateCheckFile, JSON.stringify({
            checkedAt: Date.now(),
            channel: meta.channel,
            installedVersion: meta.version,
            installedCommit: meta.commit,
            installedAt: meta.installedAt,
            latest: String(revision || "").trim(),
            notes: String(notes || ""),
            compareStatus: String(compareStatus || ""),
            aheadBy: Number(aheadBy) || 0
        }))
    }

    function clearUpdateCheckCache() {
        FileStore.write(updateCheckFile, "")
    }

    function handleAutoUpdateResult(data, notify) {
        if (shuttingDown || !data?.ok || !data.revision) return false
        const meta = _autoCheckMeta || installedUpdateMeta()
        _autoCheckMeta = null
        const rev = String(data.revision).trim()
        const notes = typeof data.notes === "string" ? data.notes : ""
        const cmpStatus = typeof data.compareStatus === "string" ? data.compareStatus : ""
        const aheadBy = Number(data.aheadBy) || 0
        const available = isRevisionNewer(meta, rev, cmpStatus)
        FileStore.write(updateCheckFile, JSON.stringify({
            checkedAt: Date.now(),
            channel: meta.channel,
            installedVersion: meta.version,
            installedCommit: meta.commit,
            installedAt: meta.installedAt,
            latest: rev,
            notes: notes,
            compareStatus: cmpStatus,
            aheadBy: aheadBy
        }))
        maintenance.applyAutoCheckResult(meta, rev, notes, available, cmpStatus, aheadBy)
        if (available && notify !== false) {
            const title = meta.channel === "nightly"
                ? ("Nightly update " + rev.slice(0, 7) + " available")
                : ("Update " + rev + " available")
            showToast("Yasbrutalist", title,
                "Open Shell Settings → Updates to review and install.", "normal", "\ue895")
        }
        return available
    }

    function restoreCachedUpdateStatus() {
        try {
            const prev = JSON.parse(FileStore.read(updateCheckFile) || "{}")
            const meta = installedUpdateMeta()
            if (prev.latest && isUpdateCacheFreshForInstall(prev, meta)) {
                const available = isRevisionNewer(meta, prev.latest, prev.compareStatus || "")
                maintenance.applyAutoCheckResult(meta, prev.latest, prev.notes || "", available, prev.compareStatus || "", prev.aheadBy || 0)
            }
        } catch (_) {}
    }

    readonly property Process autoUpdateProc: Process {
        id: autoUpdateProc
        format: "json"
        timeout: 20000
        onFailed: { shell._autoCheckMeta = null }
        onFinished: shell.handleAutoUpdateResult(data, true)
    }

    readonly property Timer autoUpdateTimer: Timer {
        interval: 12000
        repeat: false
        onTriggered: shell.runAutoUpdateCheck(Model.autoUpdateOnStartup(shell.state))
    }

    // Re-check periodically while YASB stays running so multi-day sessions honor the chosen interval.
    readonly property Timer autoUpdatePeriodicTimer: Timer {
        interval: 900000
        repeat: true
        running: !shell.shuttingDown && shell.historyReady
            && Model.autoUpdateCheck(shell.state) && Model.autoUpdateIntervalHours(shell.state) > 0
        onTriggered: shell.runAutoUpdateCheck(false)
    }

    function runAutoUpdateCheck(force) {
        if (shuttingDown || !historyReady || !Model.autoUpdateCheck(state) || autoUpdateProc.running) return
        const meta = installedUpdateMeta()
        const intervalHours = Model.autoUpdateIntervalHours(state)
        if (!force && intervalHours <= 0) return
        try {
            const prev = JSON.parse(FileStore.read(updateCheckFile) || "{}")
            const fresh = isUpdateCacheFreshForInstall(prev, meta)
            if (prev.latest && fresh) {
                maintenance.applyAutoCheckResult(meta, prev.latest, prev.notes || "", isRevisionNewer(meta, prev.latest, prev.compareStatus || ""), prev.compareStatus || "", prev.aheadBy || 0)
            }
            if (!force && fresh && prev.checkedAt && (Date.now() - Number(prev.checkedAt)) < intervalHours * 3600000) {
                return
            }
        } catch (_) {}
        _autoCheckMeta = meta
        autoUpdateProc.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", updaterScript, "-Action", "check", "-Channel", meta.channel, "-Repo", meta.repo
        ]
        if (typeof autoUpdateProc.run === "function") autoUpdateProc.run()
        else if (typeof autoUpdateProc.start === "function") autoUpdateProc.start()
    }

    function checkFirstRun() {
        if (firstRunChecked) return
        firstRunChecked = true
        restoreCachedUpdateStatus()
        // The detached updater finishes after Settings has already closed.
        try {
            const report = JSON.parse(FileStore.read(transferFile) || "{}")
            const lastAlert = shellData.file("transfer-alert.txt")
            if (report.ok === false && report.attempt && FileStore.read(lastAlert) !== report.attempt) {
                FileStore.write(lastAlert, report.attempt)
                Qt.callLater(() => {
                    if (!shuttingDown) showToast("Yasbrutalist", "Addon installation failed",
                        "Open Settings → Backups for the error and safety copy.", "normal", "\ue895")
                })
            }
        } catch (_) {}
        let seen = null
        try {
            const raw = FileStore.read(onboardingFile)
            if (raw) seen = JSON.parse(raw)
        } catch (_) {}
        let currentVersion = "1.0"
        try {
            currentVersion = JSON.parse(FileStore.read(Qt.resolvedUrl("../../manifest.json"))).shellVersion ?? "1.0"
        } catch (_) {}
        // A native install can replace config.yaml before this shell first loads.
        // Show recovery and release notes together, once across all monitors.
        if (recoveryAvailable && FileStore.read(recoveryDismissedFile) !== currentVersion) {
            Qt.callLater(() => { if (!shuttingDown) openOnboarding(1, true) })
            return
        }
        if (!seen || !seen.completed) {
            Qt.callLater(() => openOnboarding(0))
        } else {
            if (seen.seenVersion !== currentVersion) {
                Qt.callLater(() => openOnboarding(1))
            }
            if (Model.autoUpdateCheck(state)) autoUpdateTimer.restart()
        }
    }

    property var pendingBackdrop: null
    readonly property Process dwmRunner: Process {
        id: dwmRunner
        format: "json"
        timeout: 5000
        onFinished: {
            if (shell.pendingBackdrop) {
                const next = shell.pendingBackdrop
                shell.pendingBackdrop = null
                shell.applyWindowBackdrop(next.title, next.mode, next.alpha, next.square, next.corners, next.boxSize)
            }
        }
    }

    function applyWindowBackdrop(windowTitle, modeOverride, alphaOverride, squareCorners, corners, boxSize) {
        if (!windowTitle) return
        const mode = modeOverride ?? liveBackdrop.mode
        const alpha = alphaOverride !== undefined && alphaOverride !== null ? Math.round(alphaOverride) : -1
        const square = !!squareCorners
        const cmd = {
            title: windowTitle,
            mode: mode,
            dark: Skin.isDark ? 1 : 0,
            alpha: alpha,
            square: square
        }
        if (Array.isArray(corners) && corners.length === 4) {
            cmd.tl = Math.max(0, Math.round(corners[0]))
            cmd.tr = Math.max(0, Math.round(corners[1]))
            cmd.br = Math.max(0, Math.round(corners[2]))
            cmd.bl = Math.max(0, Math.round(corners[3]))
        }
        if (Array.isArray(boxSize) && boxSize.length === 2) {
            cmd.bw = Math.max(0, Math.round(boxSize[0]))
            cmd.bh = Math.max(0, Math.round(boxSize[1]))
        }
        // Fast zero-delay queued path via resident pre-compiled backdrop daemon (< 10 ms, safe for simultaneous multi-monitor toasts)
        if (enqueueDaemonCmd(cmd)) return
        if (dwmRunner.running) {
            pendingBackdrop = { title: windowTitle, mode: mode, alpha: alpha, square: square, corners: corners, boxSize: boxSize }
            return
        }
        dwmRunner.command = [
            "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
            "-File", backdropScript, "-Title", windowTitle, "-Mode", mode,
            "-Dark", Skin.isDark ? "1" : "0", "-Alpha", String(alpha)
        ]
        if (typeof dwmRunner.run === "function") dwmRunner.run()
        else if (typeof dwmRunner.start === "function") dwmRunner.start()
    }

    function setHotzoneHover(key, hovered) {
        if (!key || shuttingDown) return
        const next = Object.assign({}, hotzoneHovers)
        if (hovered) next[key] = true
        else delete next[key]
        hotzoneHovers = next
    }

    function clearAllHotzoneHovers() {
        if (Object.keys(hotzoneHovers).length > 0)
            hotzoneHovers = ({})
    }

    function openDashboard(display, edge, align, pinned, trigRect, closeDelay) {
        const themeObj = activeTheme
        if (!themeObj) return
        if (!dashboardDrawer) {
            const comp = Qt.createComponent(Qt.resolvedUrl("overlays/DashboardDrawer.qml"))
            if (comp.status !== Component.Ready) { console.error(comp.errorString()); return }
            dashboardDrawer = comp.createObject(null, { theme: themeObj })
        }
        if (!dashboardDrawer) return
        const targetScreen = display ?? Qt.application.screens[0]
        if (pinned && dashboardDrawer.closedByFocusLoss
                && (dashboardDrawer.closing || (Date.now() - dashboardDrawer.lastClosedAt) < 350)) {
            dashboardDrawer.closedByFocusLoss = false
            return
        }
        const sameScreen = (dashboardDrawer.display?.name || "") === (targetScreen?.name || "")
        if (pinned && dashboardDrawer.visible && !dashboardDrawer.closing && dashboardDrawer.pinned
                && sameScreen && (!edge || dashboardDrawer.edge === edge || dashboardDrawer.effectiveEdge === edge)) {
            dashboardDrawer.closeDashboard()
            return
        }
        dashboardDrawer.openDashboard(targetScreen, edge || "top", align || "center", !!pinned, trigRect, closeDelay)
    }

    function openQuickOverlay(kind, display, edge, align, pinned, trigRect, closeDelay, options) {
        if (kind === "dashboard") {
            openDashboard(display, edge || "top", align || "center", pinned, trigRect, closeDelay)
            return
        }
        if (kind === "launcher") {
            const opts = Model.hotzonePopupOptions("launcher", options)
            openLauncher(display?.name ?? "", {
                mode: opts.launcherMode,
                edge: edge || "top",
                align: align || "center",
                anchorRect: trigRect
            })
            return
        }
        if (kind === "quickDeck") {
            openQuickDeck(display?.name ?? "")
            return
        }
        if (kind === "wallpapers") {
            openWallpaperPicker(display?.name ?? "", edge, Model.hotzonePopupOptions("wallpapers", options))
            return
        }
        if (kind === "clipboardPlus") {
            openClipboardPlus(display?.name ?? "")
            return
        }
        const themeObj = activeTheme
        if (!themeObj) return
        if (!quickDrawer) {
            const comp = Qt.createComponent(Qt.resolvedUrl("overlays/QuickOverlayDrawer.qml"))
            if (comp.status !== Component.Ready) { console.error(comp.errorString()); return }
            quickDrawer = comp.createObject(null, { theme: themeObj })
        }
        if (!quickDrawer) return
        const targetScreen = display ?? Qt.application.screens[0]
        if (pinned && quickDrawer.visible && quickDrawer.kind === kind && quickDrawer.pinned
                && quickDrawer.display === targetScreen && quickDrawer.edge === edge) {
            quickDrawer.closeDrawer()
            return
        }
        quickDrawer.openDrawer(kind, targetScreen, edge || "right", align || "center", !!pinned, trigRect, closeDelay, options)
    }

    function toggleQuickOverlay(kind, screenName) {
        const screens = Qt.application.screens
        const display = screens.find(s => s.name === screenName) ?? screens[0]
        openQuickOverlay(kind, display, kind === "dashboard" ? "top" : "right", "center", true)
    }

    function openWallpaperPicker(screenName, edge, options) {
        const themeObj = activeTheme
        if (!themeObj) return
        if (!wallpaperPicker) {
            const comp = Qt.createComponent(Qt.resolvedUrl("overlays/WallpaperPickerOverlay.qml"))
            if (comp.status !== Component.Ready) { console.error(comp.errorString()); return }
            wallpaperPicker = comp.createObject(null, { theme: themeObj })
        }
        if (!wallpaperPicker) return
        if (wallpaperPicker.visible && wallpaperPicker.display?.name === screenName && wallpaperPicker.originEdge === (edge ?? "")) {
            wallpaperPicker.closePicker()
            return
        }
        wallpaperPicker.openPicker(screenName || Qt.application.screens[0]?.name || "", edge, options)
    }

    function openLauncher(screenName, options) {
        const themeObj = activeTheme
        if (!themeObj) return
        if (!launcherOverlay) {
            const comp = Qt.createComponent(Qt.resolvedUrl("overlays/LauncherOverlay.qml"))
            if (comp.status !== Component.Ready) { console.error(comp.errorString()); return }
            launcherOverlay = comp.createObject(null, { theme: themeObj })
        }
        if (!launcherOverlay) return
        const targetName = screenName || Qt.application.screens[0]?.name || ""
        const targetMode = (options && options.mode === "popup") ? "popup" : "overlay"
        if (launcherOverlay.visible && launcherOverlay.presentation === targetMode && (launcherOverlay.display?.name ?? "") === targetName) {
            launcherOverlay.closeLauncher()
            return
        }
        launcherOverlay.openLauncher(targetName, options)
    }

    function openQuickDeck(screenName) {
        const themeObj = activeTheme
        if (!themeObj) return
        if (!quickDeckOverlay) {
            const comp = Qt.createComponent(Qt.resolvedUrl("overlays/QuickDeckOverlay.qml"))
            if (comp.status !== Component.Ready) { console.error(comp.errorString()); return }
            quickDeckOverlay = comp.createObject(null, { theme: themeObj })
        }
        if (!quickDeckOverlay) return
        if (quickDeckOverlay.visible) {
            quickDeckOverlay.closeDeck()
            return
        }
        quickDeckOverlay.openDeck(screenName || Qt.application.screens[0]?.name || "")
    }

    function showScreenTimeReminder(appId, appName, limitMin, forceDialog, isPreview) {
        if (shuttingDown) return
        const mins = Math.max(1, Number(limitMin) || 60)
        const dur = mins >= 60 ? (Math.floor(mins / 60) + "h" + (mins % 60 ? (" " + (mins % 60) + "m") : "")) : (mins + "m")
        const useDialog = forceDialog === true || (forceDialog !== false && Model.screenTimeSettings(shell.state).reminderDialog)
        if (useDialog) {
            if (!screenTimeReminderWin) {
                const comp = Qt.createComponent(Qt.resolvedUrl("overlays/ScreenTimeReminderDialog.qml"))
                if (comp.status === Component.Ready)
                    screenTimeReminderWin = comp.createObject(null, { theme: shell.shellTheme })
            }
            if (screenTimeReminderWin) {
                screenTimeReminderWin.showReminder(appId || "", appName || "App", mins, !!isPreview)
                return
            }
        }
        shell.showToast("Screen time", (appName || "App") + " daily timer reached",
            "You've reached your " + dur + " limit for " + (appName || "App") + " today.", "warning", "\ue916")
    }

    function openClipboardPlus(screenName, target) {
        const themeObj = activeTheme
        if (!themeObj) return
        if (clipboardPlus) {
            if (clipboardPlus.visible) {
                clipboardPlus.closeWorkspace()
                return
            }
            try { clipboardPlus.destroy() } catch (_) {}
            clipboardPlus = null
        }
        const destination = target || (pasteTarget.hasWindow ? Number(pasteTarget.window?.hwnd || 0) : 0)
        const comp = Qt.createComponent(Qt.resolvedUrl("../../widgets/ClipboardPlus/ClipboardPlusOverlay.qml"))
        if (comp.status !== Component.Ready) { console.error(comp.errorString()); return }
        clipboardPlus = comp.createObject(null, { theme: themeObj, destination: destination })
        clipboardPlus?.openWorkspace(screenName || Qt.application.screens[0]?.name || "")
    }

    function openSettingsPage(pageIndex) {
        const refBar = hostBar
        const themeObj = activeTheme
        if (!refBar && !themeObj) return
        if (refBar) open(refBar)
        else if (!editor && themeObj) {
            refreshSource()
            const comp = Qt.createComponent(Qt.resolvedUrl("pages/Settings/SettingsWindow.qml"))
            if (comp.status === Component.Ready) {
                editor = comp.createObject(null, { theme: themeObj, initialBar: state?.bars?.[0]?.id ?? "yasb-bar", baseline: source })
                editor?.showNormal()
                editor?.requestActivate()
            }
        }
        if (editor && typeof pageIndex === "number") editor.showSettingsPage(pageIndex)
    }

    function openWidgetSettings(barObj, widgetName) {
        if (barObj) open(barObj)
        else openSettingsPage(1)
        if (!editor) return
        const barId = barObj?.name ?? state?.bars?.[0]?.id ?? "yasb-bar"
        if (typeof editor.focusBarWidget === "function") editor.focusBarWidget(barId, widgetName)
        else {
            editor.openWidget = widgetName || ""
            editor.page = 1
        }
    }

    function openBarSettings(barObj) {
        if (barObj) open(barObj)
        else openSettingsPage(0)
        if (!editor) return
        const barId = barObj?.name ?? state?.bars?.[0]?.id ?? "yasb-bar"
        if (typeof editor.focusBar === "function") editor.focusBar(barId)
        else editor.page = 0
    }

    function openPowerMenu(origin, opts) {
        if (shuttingDown) return null
        const themeObj = activeTheme
        if (!themeObj) return null
        if (powerMenuOverlay) {
            try { powerMenuOverlay.dismiss("") } catch (_) {
                try { powerMenuOverlay.close() } catch (__) {}
            }
            powerMenuOverlay = null
            return null
        }
        const scrs = Qt.application.screens
        let screen = null
        if (origin) {
            if (origin.Screen) screen = origin.Screen
            else if (origin.screenName) screen = scrs.find(s => s.name === origin.screenName) ?? null
            else if (origin.virtualX !== undefined && origin.width !== undefined) screen = origin
        }
        if (!screen) screen = scrs[0]
        if (!screen) return null
        const backdropWin = origin?.Window?.window ?? origin?.bar?.Window?.window ?? hostBar?.Window?.window ?? null
        const comp = Qt.createComponent(Qt.resolvedUrl("overlays/PowerMenuOverlay.qml"))
        if (comp.status !== Component.Ready) { console.error(comp.errorString()); return null }
        const props = Object.assign({
            theme: themeObj,
            area: Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height),
            backdropBar: backdropWin
        }, opts || {})
        const win = comp.createObject(null, props)
        if (!win) return null
        powerMenuOverlay = win
        win.closed.connect(() => {
            if (shell.powerMenuOverlay === win) shell.powerMenuOverlay = null
        })
        return win
    }

    signal dismissBarPopups()
    function closeOpenPopups() {
        dismissBarPopups()
        if (center?.visible) { try { center.close() } catch (_) {} }
        if (dashboardDrawer?.visible) { try { dashboardDrawer.closeDashboard() } catch (_) {} }
        if (quickDrawer?.visible) { try { quickDrawer.closeDrawer() } catch (_) {} }
        if (quickDeckOverlay?.visible) { try { quickDeckOverlay.closeDeck() } catch (_) {} }
        if (wallpaperPicker?.visible) { try { wallpaperPicker.closePicker() } catch (_) {} }
        if (powerMenuOverlay?.visible) { try { powerMenuOverlay.dismiss("") } catch (_) {} }
    }

    property var activeBarContextMenu: null
    function openWidgetContextMenu(barObj, widgetName, globalPos, forceBar) {
        if (!barObj) return
        closeOpenPopups()
        if (activeBarContextMenu) {
            try { activeBarContextMenu.close() } catch (_) {}
            activeBarContextMenu = null
        }
        const screen = Qt.application.screens.find(s => s.name === barObj.screenName) ?? Qt.application.screens[0]
        const areaRect = screen
            ? Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height)
            : Qt.rect(0, 0, 1920, 1080)
        const comp = Qt.createComponent(Qt.resolvedUrl("../BrutMenu/components/BrutBarMenu.qml"))
        if (comp.status !== Component.Ready) { console.error(comp.errorString()); return }
        activeBarContextMenu = comp.createObject(null, {
            bar: barObj,
            position: globalPos,
            area: areaRect,
            targetWidget: forceBar ? "" : (widgetName || ""),
            forceBarMenu: !!forceBar
        })
    }

    readonly property Process customCmdRunner: Process {
        timeout: 10000
        onFinished: code => {
            if (code !== 0 && !shell.shuttingDown)
                shell.showToast("Shortcuts", "Could not open app", "Check the app name or path in Hotkeys.", "warning")
        }
    }

    function normalizeLocalPath(rawPath) {
        const clean = String(rawPath ?? "").trim()
        if (!clean) return ""
        if (/^file:\/\//i.test(clean)) {
            let body = clean.replace(/^file:\/+/i, "")
            try { body = decodeURIComponent(body) } catch (_) {}
            return body.replace(/\//g, "\\")
        }
        return clean.replace(/\//g, "\\")
    }

    // Fire-and-forget local file/folder opener routed off the Qt GUI thread via the
    // resident daemon (with detached launch.ps1 fallback) so opening files never freezes the bar.
    function openLocalPath(rawPath) {
        const winPath = normalizeLocalPath(rawPath)
        if (!winPath) return
        if (enqueueDaemonCmd({ action: "openPath", path: winPath })) return
        runCustomCommand(winPath)
    }

    function revealLocalPath(rawPath) {
        const winPath = normalizeLocalPath(rawPath)
        if (!winPath) return
        if (enqueueDaemonCmd({ action: "revealPath", path: winPath })) return
        runCustomCommand('explorer.exe /select,"' + winPath.replace(/"/g, "") + '"')
    }

    function runCustomCommand(rawCmd) {
        const cmd = String(rawCmd ?? "").trim()
        if (!cmd) return
        if (/^file:/i.test(cmd)) {
            openLocalPath(cmd)
            return
        }
        if (/^(https?:|ms-settings:|mailto:|shell:)/i.test(cmd)) {
            Qt.openUrlExternally(cmd)
            return
        }
        if (customCmdRunner.running) return
        // Pass a single argument through QProcess. cmd.exe interprets escaped
        // empty quotes as a literal backslash when used with start.
        customCmdRunner.command = ["powershell.exe", "-NoProfile", "-NonInteractive",
            "-ExecutionPolicy", "Bypass", "-File", configDir + "/shell/BrutShell/scripts/launch.ps1",
            "-CommandText", encodeURIComponent(cmd)]
        customCmdRunner.run()
    }

    function openConfigFolder() {
        if (!configDir) return
        openLocalPath(configDir)
    }

    function toggleThemeMode() {
        const prefs = Model.themeSwitchSettings(state)
        Skin.select(Skin.paletteForMode(!Skin.isDark, Skin.isDark ? prefs.light : prefs.dark).id)
    }

    function screenshotBar(display) {
        return barInstances.find(b => b?.visible && (b.screenName || b.barWindow?.screen?.name) === display?.name) ?? hostBar
    }

    function captureScreenshot(barObj) {
        const shot = Model.screenshotSettings(state)
        if (shot.mode === "bar") {
            if (barObj?.context) triggerBarMenuAction("takeScreenshot", barObj)
            else showToast("Yasbrutalist", "No bar to capture", "Open Control Center from a bar.", "warning", "\ue722")
            return
        }
        // Let the compositor present the desktop after hiding the panel.
        screenshotDelay.restart()
    }

    readonly property Timer screenshotDelay: Timer {
        id: screenshotDelay
        interval: 140
        onTriggered: {
            if (shell.shuttingDown) return
            const shot = Model.screenshotSettings(shell.state)
            if (shot.mode === "command") shell.runCustomCommand(shot.command)
            else if (shot.mode === "snip" && !Qt.openUrlExternally("ms-screenclip:"))
                shell.showToast("Yasbrutalist", "Could not open Snipping Tool", "Check the screenshot action in Control Center.", "warning", "\ue722")
        }
    }

    readonly property Component screenshotCheck: Component {
        Process {
            format: "json"
            timeout: 7000
            property bool reported: false
            function report(result) {
                if (reported) return
                reported = true
                if (!shell.shuttingDown) shell.screenshotResult(result)
                destroy()
            }
            onFinished: report(data)
            onFailed: report(null)
        }
    }

    function screenshotResult(result) {
        const stack = ensureToastStack()
        if (!stack) return
        if (result?.name && result.url)
            stack.pushToast("Yasbrutalist", "Bar screenshot saved", result.name, "normal", "\ue722", 0, result.url)
        else
            showToast("Yasbrutalist", "Couldn’t confirm screenshot", "Check Pictures\\YASB_Screenshots.", "warning", "\ue722")
    }

    function triggerBarMenuAction(actionId, barObj) {
        const sn = barObj?.screenName ?? Qt.application.screens[0]?.name ?? ""
        const display = Qt.application.screens.find(s => s.name === sn) ?? Qt.application.screens[0]
        switch (actionId) {
        case "launcher": openLauncher(sn); break
        case "dashboard": openDashboard(display, barObj?.edge, "center", true); break
        case "quickDeck": openQuickDeck(sn); break
        case "controlCenter":
            if (barObj) controlCenter(barObj, barObj)
            else toggleQuickOverlay("controlCenter", sn)
            break
        case "wallpapers": openWallpaperPicker(sn, barObj?.edge); break
        case "nextWallpaper": wallpapers.nextAny(); break
        case "clipboardPlus": openClipboardPlus(sn); break
        case "notes":
        case "tasks":
        case "volume":
        case "brightness":
        case "volumeBrightness":
            openQuickOverlay(actionId, display, barObj?.edge, "center", true)
            break
        case "addDesktopWidget":
            editWidget(-1, display)
            break
        case "toggleGrid":
            toggleGridOverlay()
            break
        case "toggleAutoHide":
            if (barObj?.context) barObj.context.autoHide = !barObj.context.autoHide
            break
        case "takeScreenshot":
            if (barObj?.context) {
                const check = screenshotCheck.createObject(shell, {
                    command: ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                        "-File", shell.configDir + "/shell/BrutShell/scripts/check_screenshot.ps1",
                        "-Bar", barObj.name, "-Since", String(Date.now())]
                })
                barObj.context.screenshot()
                check.run()
            }
            break
        case "taskManager":
            runCustomCommand("taskmgr")
            break
        case "settings":
            if (barObj) open(barObj)
            else openSettingsPage(0)
            break
        case "barMenuSettings":
            openSettingsPage(14)
            break
        case "diagnostics":
            openSettingsPage(12)
            break
        case "onboarding":
            openOnboarding(0)
            break
        case "openConfigFolder":
            openConfigFolder()
            break
        case "togglePalette":
            toggleThemeMode()
            break
        case "reloadYasb":
            barObj?.context?.reload()
            break
        case "exitYasb":
            barObj?.context?.exit()
            break
        }
    }

    function runQuickAction(id, display, edge, align, rect) {
        if (id.startsWith("launch:")) {
            const action = Model.quickMenu(state, "dashboard").find(a => a.id === id)
            if (action?.command) runCustomCommand(action.command)
            return
        }
        if (id === "settings" || id === "taskmgr" || id === "terminal" || id === "snip" || id === "lock" || id.startsWith("custom:"))
            triggerAction(id, display?.name ?? "")
        else openQuickOverlay(id, display, edge || (id === "dashboard" ? "top" : "right"), align || "center", true, rect)
    }

    function triggerAction(actionId, screenName, target) {
        if (typeof actionId === "string" && actionId.startsWith("custom:")) {
            const cid = actionId.slice("custom:".length)
            const hk = Model.hotkeySettings(shell.state)
            const entry = hk.custom.find(c => c.id === cid)
            if (entry && entry.command) runCustomCommand(entry.command)
            return
        }
        switch (actionId) {
        case "launcher": openLauncher(screenName, { mode: "overlay" }); break
        case "quickDeck": openQuickDeck(screenName); break
        case "dashboard": toggleQuickOverlay("dashboard", screenName); break
        case "wallpapers": openWallpaperPicker(screenName); break
        case "clipboardPlus": openClipboardPlus(screenName, target); break
        case "nextWallpaper":
            if (wallpaperPicker?.visible) wallpaperPicker.closePicker()
            wallpapers.nextFromShortcut(screenName)
            break
        case "volume":
        case "brightness":
        case "volumeBrightness":
        case "controlCenter":
        case "notes":
        case "tasks":
            toggleQuickOverlay(actionId, screenName)
            break
        case "settings":
            openSettingsPage(0)
            break
        case "taskmgr":
            runCustomCommand("taskmgr.exe")
            break
        case "terminal":
            runCustomCommand("wt.exe")
            break
        case "snip":
            Qt.openUrlExternally("ms-screenclip:")
            break
        case "lock":
            runCustomCommand("rundll32.exe user32.dll,LockWorkStation")
            break
        }
    }

    signal systemWallpaperReceived(string path)
    readonly property Loader wallpaperLayerLoader: Loader {
        active: !shell.shuttingDown && Model.wallpaperSettings(shell.state).engine === "shell"
        source: Qt.resolvedUrl("overlays/WallpaperLayer/WallpaperLayerHost.qml")
    }
    readonly property var wallpaperLayer: wallpaperLayerLoader.item

    function attachWallpaperWindow(title, physX, physY, physW, physH) {
        if (shuttingDown || !title) return false
        return enqueueDaemonCmd({
            action: "attachWallpaper",
            title: String(title),
            x: Math.round(Number(physX) || 0),
            y: Math.round(Number(physY) || 0),
            w: Math.max(1, Math.round(Number(physW) || 1)),
            h: Math.max(1, Math.round(Number(physH) || 1))
        })
    }

    function detachWallpaperWindow(title) {
        if (!title) return false
        return enqueueDaemonCmd({ action: "detachWallpaper", title: String(title) })
    }

    function requestSystemWallpaper() {
        if (shuttingDown || !shellDaemonReady) return false
        return enqueueDaemonCmd({ action: "getSystemWallpaper" })
    }

    function syncWindowsAccent(imagePath, hexColor) {
        if (shuttingDown || !shellDaemonReady) return false
        if (!imagePath && !hexColor) return false
        return enqueueDaemonCmd({
            action: "syncAccent",
            path: String(imagePath || ""),
            color: String(hexColor || "")
        })
    }

    readonly property Matugen.MatugenService matugen: Matugen.MatugenService {}
    readonly property WallpaperEngine wallpapers: WallpaperEngine {}
    readonly property FileShelfService fileShelf: FileShelfService {}
    readonly property AiUsageService aiUsage: AiUsageService {}
    readonly property GitHubService github: GitHubService {}
    readonly property MotionWmService motionWm: MotionWmService {}
    readonly property HardwareSensors hardwareSensors: HardwareSensors {}
    readonly property ThemeSyncService themeSync: ThemeSyncService {}
    readonly property MaintenanceService maintenance: MaintenanceService {}
    readonly property SystemQuickService systemQuick: SystemQuickService {}

    function setGridHudHover(screenName, hovered) {
        if (!screenName) return
        const next = Object.assign({}, gridHudHovers)
        if (hovered) next[screenName] = true
        else delete next[screenName]
        gridHudHovers = next
    }

    function flashGrid() {
        gridLinger = true
        if (!draggingDesktop && !gridHudHovered && !gridPinned) gridHideTimer.restart()
    }

    function startDesktopDrag(display) {
        dragScreen = display ?? null
        draggingDesktop = true
        gridLinger = false
        gridHideTimer.stop()
    }

    function endDesktopDrag() {
        if (!draggingDesktop) return
        draggingDesktop = false
        if (gridAutoShow) flashGrid()
    }

    function dismissGrid() {
        dragScreen = null
        gridPinned = false
        gridLinger = false
        draggingDesktop = false
        gridHudHovers = ({})
        gridHideTimer.stop()
    }

    function previewGrid(enabled, size, autoShow) {
        liveGridEnabled = !!enabled
        liveGridSize = Math.max(Model.minGridSize, Math.min(Model.maxGridSize, Math.round(size)))
        liveGridAutoShow = autoShow !== undefined ? !!autoShow : savedGrid.autoShow
        gridOverride = true
        if (liveGridAutoShow) flashGrid()
    }

    function saveGrid(enabled, size, autoShow) {
        const clamped = Math.max(Model.minGridSize, Math.min(Model.maxGridSize, Math.round(size)))
        const auto = autoShow !== undefined ? !!autoShow : gridAutoShow
        previewGrid(enabled, clamped, auto)
        const disk = FileStore.read(path)
        const next = Model.parse(disk)
        if (!next) return "Cannot read config.yaml. Check the file and its backup."
        next.desktopGrid = { enabled: !!enabled, size: clamped, autoShow: auto }
        const error = save(next, disk)
        if (!error) {
            gridOverride = false
            if (editor && Model.normalize(editor.baseline) === Model.normalize(disk)) {
                editor.draft.desktopGrid = Model.copy(next.desktopGrid)
                editor.baseline = source
                editor.refresh()
            }
        }
        return error
    }

    function stepGrid(delta) {
        const nextSize = Model.stepGridSize(gridSize, delta)
        const err = saveGrid(gridEnabled, nextSize, gridAutoShow)
        if (gridAutoShow && !gridPinned) flashGrid()
        return err
    }

    function toggleGridSnap() {
        const err = saveGrid(!gridEnabled, gridSize, gridAutoShow)
        if (gridAutoShow && !gridPinned) flashGrid()
        return err
    }

    function toggleGridOverlay() {
        if (gridVisible) {
            dismissGrid()
            if (!gridAutoShow && gridEnabled) saveGrid(false, gridSize, gridAutoShow)
        } else {
            gridPinned = true
        }
    }

    function toggleGrid() {
        return toggleGridOverlay()
    }

    function snapAllToGrid() {
        const disk = FileStore.read(path)
        const next = Model.parse(disk)
        if (!next) return "Cannot read config.yaml. Check the file and its backup."
        const grid = { enabled: true, size: gridSize }
        const screens = Qt.application.screens
        for (const tile of next.desktop) {
            const display = screens.find(s => s.name === tile.screen) ?? screens[0]
            if (!display) continue
            Model.editTile(tile, tile.x, tile.y, tile.size, display.width, display.height, grid)
        }
        const error = save(next, disk)
        if (!error && editor && Model.normalize(editor.baseline) === Model.normalize(disk)) {
            editor.draft.desktop = Model.copy(next.desktop)
            editor.baseline = source
            editor.refresh()
        }
        return error
    }

    function patchWidget(index, patch) {
        const disk = FileStore.read(path)
        const next = Model.parse(disk)
        if (!next || !next.desktop[index]) return "Desktop widget no longer exists."
        const updated = Object.assign({}, next.desktop[index], patch)
        for (const k of Object.keys(updated)) {
            if (updated[k] === undefined) delete updated[k]
        }
        next.desktop[index] = updated
        const error = save(next, disk)
        if (!error && editor && Model.normalize(editor.baseline) === Model.normalize(disk)) {
            editor.draft.desktop = Model.copy(next.desktop)
            editor.baseline = source
            editor.refresh()
        }
        return error
    }

    function removeWidget(index) {
        const disk = FileStore.read(path)
        const next = Model.parse(disk)
        if (!next || !next.desktop[index]) return "Desktop widget no longer exists."
        if (desktopEditor && desktopEditor.widgetIndex === index) desktopEditor.close()
        next.desktop.splice(index, 1)
        const error = save(next, disk)
        if (!error && editor && Model.normalize(editor.baseline) === Model.normalize(disk)) {
            editor.draft.desktop = Model.copy(next.desktop)
            editor.baseline = source
            editor.refresh()
        }
        return error
    }

    function editWidget(index, display, kind, screenOverride) {
        refreshSource()
        const themeObj = activeTheme
        if (!state || !themeObj || (index >= 0 && !state.desktop[index])) return
        if (desktopEditor) desktopEditor.close()
        const spec = index < 0 ? Model.newTile(kind ?? "Clock") : Model.copy(state.desktop[index])
        if (index < 0) {
            if (screenOverride) spec.screen = screenOverride
            else if (display !== Qt.application.screens[0]) spec.screen = display.name
            spec.y += state.desktop.length * 48
        }
        const component = Qt.createComponent(Qt.resolvedUrl("desktop/Editor/DesktopEditor.qml"))
        if (component.status !== Component.Ready) { console.error(component.errorString()); return }
        desktopEditor = component.createObject(null, { theme: themeObj, widgetIndex: index,
            draft: spec, baseline: source, display: display })
        desktopEditor?.show()
        desktopEditor?.requestActivate()
    }

    function saveWidget(index, spec, baseline) {
        const disk = FileStore.read(path)
        const base = Model.parse(baseline)
        const next = Model.parse(disk)
        if (!base || !next) return "Cannot read the desktop layout. Check config.yaml and its backup."
        const conflict = Model.mergeWidget(base, next, index, spec)
        if (conflict) return conflict
        const error = save(next, disk)
        if (!error && editor && Model.normalize(editor.baseline) === Model.normalize(disk)) {
            editor.draft.desktop = Model.copy(next.desktop)
            editor.baseline = source
            editor.refresh()
        }
        return error
    }

    function controlCenter(bar, anchor) {
        if (center) {
            const toggle = center.visible && center.anchor === anchor
            center.hide()
            center.destroy()
            center = null
            if (toggle) return
        }
        const component = Qt.createComponent(Qt.resolvedUrl("../../widgets/ControlCenter/Panel.qml"))
        if (component.status !== Component.Ready) {
            console.error(component.errorString())
            return
        }
        center = component.createObject(bar, { host: bar, anchor: anchor, theme: activeTheme ?? bar.theme })
        center?.showPanel()
    }

    function refreshSource() {
        source = FileStore.read(path)
    }

    function open(bar) {
        if (!editor) {
            refreshSource()
            const component = Qt.createComponent(Qt.resolvedUrl("pages/Settings/SettingsWindow.qml"))
            if (component.status !== Component.Ready) {
                console.error(component.errorString())
                return
            }
            // Always bind SettingsWindow to the persistent Shell theme so bar reloads never destroy it.
            editor = component.createObject(null, {
                theme: activeTheme ?? bar.theme, initialBar: bar.name, baseline: source
            })
        }
        if (!editor) return
        if (!editor.visible) {
            const display = Qt.application.screens.find(s => s.name === bar.screenName) ?? Qt.application.screens[0]
            editor.x = display.virtualX + Math.round((display.width - editor.width) / 2)
            editor.y = display.virtualY + Math.round((display.height - editor.height) / 2)
        }
        editor.showNormal()
        editor.raise()
        editor.requestActivate()
    }

    function save(draft, baseline) {
        // Compare with the version this window opened, even if a bar refreshed
        // the runtime state while the user was editing.
        const disk = FileStore.read(path)
        if (!disk) return "Cannot read config.yaml. Check the file and folder permissions."
        if (Model.normalize(disk) !== Model.normalize(baseline))
            return "config.yaml changed while this window was open. Reload to discard your unsaved edits."
        if (!Model.parse(disk)) return "The settings header and bars in config.yaml do not match. Check config.yaml.bak."
        const error = Model.validate(draft, Qt.application.screens.map(s => s.name))
        if (error) return error
        const next = Model.render(draft)
        if (Model.normalize(next) !== Model.normalize(disk)) {
            if (!FileStore.write(path + ".bak", disk)) return "Cannot back up config.yaml."
            if (!FileStore.write(path, next)) return "Cannot write config.yaml. Check folder permissions."
            protectSettings(next, true)
        }
        source = next
        return ""
    }

    // Pre-created click-through grid canvas per screen so auto-showing on drag never cancels pointer grab.
    readonly property Instantiator grids: Instantiator {
        model: Qt.application.screens
        delegate: DesktopGrid {}
    }

    // Floating clickable grid controls shown when not mid-drag, kept clear of bars and frames.
    readonly property Instantiator gridHuds: Instantiator {
        model: shell.gridHudActive ? (shell.dragScreen && shell.gridLinger && !shell.gridPinned ? [shell.dragScreen] : Qt.application.screens) : []
        delegate: DesktopGridHud {}
    }

    // Single-owner edge hotzones expanded across matching screens.
    readonly property Instantiator hotzones: Instantiator {
        model: {
            const cfg = Model.hotzoneSettings(shell.state)
            if (!cfg.enabled) return []
            const screens = Qt.application.screens
            const instances = []
            for (const zone of cfg.zones) {
                if (!zone.enabled || !Model.hotzoneTarget(zone)) continue
                for (let i = 0; i < screens.length; ++i) {
                    const display = screens[i]
                    if (zone.screen === "**" || zone.screen === display.name
                        || (zone.screen === "primary" && i === 0))
                        instances.push({ zone: zone, display: display })
                }
            }
            return instances
        }
        delegate: HotzoneTrigger {}
        onObjectAdded: shell.raiseHotzones()
    }

    // Keep window identity when a drag only changes coordinates in config.yaml.
    readonly property var tileInstances: {
        const instances = []
        const screens = Qt.application.screens
        const items = shell.state?.desktop ?? []
        for (let index = 0; index < items.length; index++) {
            const tile = items[index]
            if (tile.enabled === false) continue
            for (const display of screens) {
                if (tile.screen === "**" || tile.screen === display.name ||
                    (tile.screen === "primary" && display === screens[0]))
                    instances.push({ tile, display, index, baseline: shell.source })
            }
        }
        return instances
    }
    // One pointer sample for all locked photo widgets, only while hover mode needs it.
    property var photoPointer: null
    readonly property bool watchPhotoHover: shellDaemonReady && !shuttingDown && tileInstances.some(({tile}) =>
        (tile.kind === "Gallery" || tile.kind === "Collage") && tile.clickThrough
        && tile.interactiveControls && tile.photoButtons === "hover")
    onWatchPhotoHoverChanged: {
        if (!watchPhotoHover) photoPointer = null
        if (shellDaemonReady && !shuttingDown)
            enqueueDaemonCmd({action: "photoHover", enabled: watchPhotoHover})
    }
    readonly property Instantiator tiles: Instantiator {
        model: shell.tileInstances.length
        delegate: DesktopTile {
            required property int index
            modelData: shell.tileInstances[index]
        }
    }
}
