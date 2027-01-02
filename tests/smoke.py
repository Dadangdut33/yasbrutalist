"""Exercise YASB's real QML layouts with in-memory stand-ins for native services."""
import base64
import json
import os
import shutil
import sys
import tempfile
import time
from pathlib import Path

os.environ["QT_QPA_PLATFORM"] = "offscreen"
os.environ["QT_QUICK_BACKEND"] = "software"

import yaml
from PySide6.QtCore import QPointF, QUrl, QObject, Slot, QPoint, QRect, Qt
from PySide6.QtGui import QWheelEvent, QGuiApplication, QFontDatabase, QFont
from PySide6.QtQml import QQmlEngine, QQmlComponent, qmlRegisterSingletonType
from PySide6.QtTest import QTest
from PySide6.QtQuick import QQuickWindow

root = Path(__file__).resolve().parents[1]
temp = tempfile.TemporaryDirectory()
base = Path(temp.name)
if "--legacy-pages" in sys.argv:
    # Pre-0.5.3 ZIP installs can leave old page types in the parent directory.
    # These deliberately incomplete copies must never be selected by Settings.
    staged = base / "legacy"
    for folder in ("shell", "widgets", "themes", "layouts", ".github"):
        shutil.copytree(root / folder, staged / folder)
    for filename in ("config.yaml", "manifest.json", "changelog.json"):
        shutil.copy2(root / filename, staged / filename)
    root = staged
    for name in ("SettingsCatalog", "WidgetsPage", "AppearancePage", "HotkeysPage"):
        (root / "shell/BrutShell/pages" / (name + ".qml")).write_text("import QtQuick\nItem {}\n")
path = (root / "config.yaml").as_posix()
config = Path(path).read_text(encoding="utf8")
assert yaml.safe_load(config)["bars"]["yasb-bar"]["screens"] == ["**"]


class Store(QObject):
    data = {
        path: config,
        (root / "manifest.json").as_posix(): (root / "manifest.json").read_text(encoding="utf8"),
        (root / "changelog.json").as_posix(): (root / "changelog.json").read_text(encoding="utf8"),
        (root / ".github" / "FUNDING.yml").as_posix(): (root / ".github" / "FUNDING.yml").read_text(encoding="utf8"),
    }

    @Slot(str, result=str)
    def read(self, path):
        if path.endswith("theme.json") and path not in self.data:
            return json.dumps({"theme": os.environ.get("SHELL_PALETTE", "paper")})
        if path.endswith("onboarding.json") and path not in self.data:
            return json.dumps({"completed": True, "seenVersion": json.loads(self.data[(root / "manifest.json").as_posix()])["shellVersion"]})
        return self.data.get(path.removeprefix("file:///"), "")

    @Slot(str, result="QVariantList")
    def photos(self, path):
        folder = Path(path.replace("\\", "/"))
        if not folder.is_dir() or not folder.is_relative_to(base):
            return []
        return [{"path": str(p), "name": p.name} for p in sorted(folder.glob("*.png"))]

    @Slot(str, result=bool)
    def exists(self, path):
        return path in self.data or (Path(path).is_relative_to(base) and Path(path).is_file())

    @Slot(str, result=str)
    def resolve(self, path):
        if "wallpaper-preview-" in path:
            return str(base / Path(path).name)
        return path

    @Slot(QObject, str, result=str)
    def dataPath(self, obj, name):
        return name

    @Slot(str, str, result=bool)
    def write(self, path, text):
        self.data[path] = text
        return True


dual_toasts = "--dual-toasts" in sys.argv
if dual_toasts:
    # Qt splits platform arguments at colons, so use a drive-less relative path.
    with tempfile.TemporaryDirectory(dir=".") as tmp:
        screens_path = Path(tmp) / "screens.json"
        screens_path.write_text(json.dumps({"screens": [
            {"name": "Main", "x": 0, "y": 0, "width": 800, "height": 800},
            {"name": "Left", "x": -1280, "y": -90, "width": 1280, "height": 800},
        ]}))
        os.environ["QT_QPA_PLATFORM"] = "offscreen:configfile=" + Path(os.path.relpath(screens_path)).as_posix()
        app = QGuiApplication([])
        assert len(app.screens()) == 2
else:
    app = QGuiApplication([])
for file in ["segoeui.ttf", "segoeuib.ttf", "consola.ttf", "seguisym.ttf", "seguisb.ttf", "SegoeIcons.ttf", "seguiemj.ttf", "YuGothR.ttc", "YuGothB.ttc"]:
    fp = f"C:/Windows/Fonts/{file}"
    if os.path.exists(fp):
        QFontDatabase.addApplicationFont(fp)
app.setFont(QFont("Segoe UI"))
store = Store()
_stores = [store]
def _make_store(_eng):
    s = Store()
    _stores.append(s)
    return s
qmlRegisterSingletonType(Store, "Yasb", 1, 0, "FileStore", _make_store)
engine = QQmlEngine()
errors = []
engine.warnings.connect(lambda messages: errors.extend(m.toString() for m in messages))
yasb = base / "Yasb"
installed = Path(os.environ["ProgramFiles"]) / "YASB/core/qml/Yasb"
# Simulate the Qt WebSockets plugin packaged by YASB without connecting to a live WM.
ws_stub = base / "QtWebSockets"
ws_stub.mkdir()
(ws_stub / "qmldir").write_text("module QtWebSockets\nWebSocket 1.0 WebSocket.qml\n")
(ws_stub / "WebSocket.qml").write_text("""import QtQuick
QtObject {
    enum Status { Connecting, Open, Closing, Closed, Error }
    property int status: WebSocket.Open
    property bool active: false
    property url url
    property string errorString
    property string sent
    signal textMessageReceived(string message)
    function sendTextMessage(text) { sent = text }
}
""")
for name in ["Themes", "Common", "Bar"]:
    shutil.copytree(installed / name, yasb / name)
(yasb / "qmldir").write_text("module Yasb\nProcess 1.0 Process.qml\nBarContext 1.0 BarContext.qml\nWallpaperLibrary 1.0 WallpaperLibrary.qml\nsingleton PowerPlans 1.0 PowerPlans.qml\nsingleton PowerModes 1.0 PowerModes.qml\nsingleton Notifier 1.0 Notifier.qml\n")
(yasb / "PowerPlans.qml").write_text("""pragma Singleton
import QtQuick
QtObject {
    property var plans: [{id:"bal", name:"Balanced"}, {id:"high", name:"High performance"}, {id:"eco", name:"Power saver"}]
    property string activeId: "bal"
    property bool loading: false
    property string error: ""
    function refresh() {}
    function selectPlan(id) { activeId = id }
}
""")
(yasb / "PowerModes.qml").write_text("""pragma Singleton
import QtQuick
QtObject {
    property var modes: [{id:"eff", name:"Best power efficiency"}, {id:"bal", name:"Balanced"}, {id:"perf", name:"Best performance"}]
    property string acModeId: "bal"
    property string dcModeId: "eff"
    property bool supported: true
    property bool loading: false
    property string error: ""
    function refresh() {}
    function setMode(kind, id) { if (kind === "ac") acModeId = id; else dcModeId = id }
}
""")
(yasb / "Notifier.qml").write_text("""pragma Singleton
import QtQuick
QtObject {
    property string lastTitle: ""
    property string lastBody: ""
    property string lastSound: ""
    function toast(title, body) { lastTitle = title; lastBody = body }
    function playSound(name) { lastSound = name || "default" }
    function stopSound() {}
}
""")
(yasb / "Process.qml").write_text("""import QtQuick
QtObject {
    property var command: ""
    property bool shell: false
    property string format: ""
    property int timeout: 10000
    property bool running: false
    property string output: ""
    property var data: null
    property string errorOutput: ""
    property bool deferPalette: false
    signal received(string line)
    signal finished(int code)
    signal failed(string error)
    function start() { run() }
    function run() {
        if (String(command).includes("matugen.ps1") && !deferPalette) {
            data = {ok: false, error: "Matugen unavailable"}
            finished(0)
        }
        if (String(command).includes("theme_export.ps1") && command.includes("detect")) {
            data = {ok: true, apps: [{id: "spicetify", name: "Spicetify (Spotify)", category: "Music",
                    detected: true, desc: "Spotify theme", path: "Themes/Yasbrutalist/color.ini"}]}
            finished(0)
        }
        if (Array.isArray(command) && command[0] === "powershell.exe"
                && String(command).includes("repo_community.ps1") && format === "json") {
            const forced = command.includes("-Force")
            data = {ok: true, cached: !forced, fetchedAt: Date.now(), starCount: forced ? 42 : 35,
                    contributors: [{login: "test", contributions: forced ? 12 : 10}]}
            finished(0)
        }
        if (String(command).includes("check_screenshot.ps1")) {
            data = {name: "test.png", url: "file:///test.png"}
            finished(0)
        }
    }
    function kill() { running = false }
}
""")
# Generate two real tiny sample wallpaper images in temp so QQuickImage loads cleanly with zero warnings
from PySide6.QtGui import QImage, QColor
wp_a = (base / "sample-a.jpg").as_posix()
wp_b = (base / "sample-b.jpg").as_posix()
img_a = QImage(320, 180, QImage.Format_RGB32); img_a.fill(QColor("#38bdf8")); img_a.save(wp_a)
img_b = QImage(320, 180, QImage.Format_RGB32); img_b.fill(QColor("#f472b6")); img_b.save(wp_b)
photo_folder = base / "photos #1 100%"
photo_folder.mkdir()
for i, color in enumerate(["#38bdf8", "#f472b6", "#57e6ae", "#ffb332", "#795be9", "#ff685d"]):
    photo = QImage(240, 180, QImage.Format_RGB32)
    photo.fill(QColor(color))
    assert photo.save(str(photo_folder / f"{i} # photo.png"))
(yasb / "WallpaperLibrary.qml").write_text(f"""import QtQuick
import Yasb
QtObject {{
    property var folders: []
    property string transition: ""
    property int transitionDuration: 800
    property var images: folders.length ? [] : [{{ path: "{wp_a}", name: "Ocean Sky" }}, {{ path: "{wp_b}", name: "Coral Sunset" }}]
    property bool scanning: false
    property int refreshed: 0
    property string lastSetPath: ""
    property int lastSetScreen: -2
    property bool deferCommit: false
    signal wallpaperSet(string path)
    signal currentChanged()
    function refresh() {{
        refreshed++
        if (folders.length) {{
            scanning = true
            Qt.callLater(() => {{ images = FileStore.photos(folders[0]); scanning = false }})
        }}
    }}
    function screenCount() {{ return Qt.application.screens.length }}
    function currentIndex(name) {{ return 0 }}
    function setWallpaper(path) {{ lastSetPath = path; lastSetScreen = -1; if (!deferCommit) wallpaperSet(path); return true }}
    function setWallpaperOn(path, idx) {{ lastSetPath = path; lastSetScreen = idx; wallpaperSet(path); return true }}
    function setRandomWallpaper() {{ return setWallpaper(images[0].path) }}
}}
""")
(yasb / "BarContext.qml").write_text("""import QtQuick
QtObject {
    property QtObject theme
    property string name: "yasb-bar"
    property string screenName: ""
    property string edge: "top"
    property var widgets: ({})
    property int screenshots: 0
    function screenshot() { screenshots++ }
}
""")
engine.addImportPath(str(base))

# The native providers aren't registered in this isolated engine.
services = {
    "AudioOutput": """
        property string deviceName: "Speakers"
        property bool available: true; property bool muted; property int volume: 70
        property var devices: [{id:1,name:"Speakers",current:true},{id:2,name:"Headphones",current:false}]
        property var apps: [{pid:101,name:"Spotify",volume:80,muted:false},{pid:202,name:"Browser",volume:65,muted:false}]
        function refreshApps() {}
        function toggleMute() { muted = !muted }
        function setVolume(n) { volume = n }
        function setDevice(id) {}
        function setAppVolume(pid, n) {}
        function setAppMuted(pid, m) {}
    """,
    "TimeZones": """function format(zone, fmt, locale) { return "" }""",
    "BatteryMonitor": """
        property bool available: true
        property var data: ({percent: 15, charging: false, pluggedIn: false, timeNatural: "44 minutes"})
    """,
    "ObsStudio": """
        property string host; property int port; property string password
        property string scene: "Desktop"; property var scenes: ["Desktop", "Gaming", "BRB"]
        property bool connected: true; property string error: ""
        property var recording: ({active:true,paused:false,duration:83000})
        property var streaming: ({active:false,reconnecting:false,duration:0,skippedFrames:0})
        property var replayBuffer: ({available:true,active:false})
        property bool virtualCam: false; property bool studioMode: false
        property var microphone: ({name:"Mic/Aux",muted:false})
        property var desktopAudio: ({name:"Desktop Audio",muted:false})
        signal replaySaved(string path)
        function refresh() {}
        function toggleRecord() { recording = Object.assign({}, recording, {active: !recording.active, paused: false}) }
        function toggleRecordPause() { if (recording.active) recording = Object.assign({}, recording, {paused: !recording.paused}) }
        function toggleStream() { streaming = Object.assign({}, streaming, {active: !streaming.active}) }
        function toggleReplayBuffer() { replayBuffer = Object.assign({}, replayBuffer, {active: !replayBuffer.active}) }
        function saveReplay() { replaySaved("replay.mp4") }
        function showScene(s) { scene = s }
        function toggleVirtualCam() { virtualCam = !virtualCam }
        function toggleStudioMode() { studioMode = !studioMode }
        function toggleMicrophone() { microphone = Object.assign({}, microphone, {muted: !microphone.muted}) }
        function toggleDesktopAudio() { desktopAudio = Object.assign({}, desktopAudio, {muted: !desktopAudio.muted}) }
    """,
    "LaunchpadApps": """
        property var apps: [{id:"pad",name:"Notepad",icon:""}, {id:"code",name:"Visual Studio Code",icon:""}]
        property int iconRevision: 0
        property string launched
        function launch(id) { launched = id }
        function actions(id) { return ["location"] }
        function run(id, action) {}
    """,
    "NowPlaying": """
        property bool available: true; property bool playing: true; property int sessionCount: 1
        property string title: "Test track"; property string artist: "Test artist"; property string albumTitle: ""
        property string thumbnail; property string process; property string appName: "Audio"; property string appId: "mock.app"
        property int positionInterval; property real position: 23; property real duration: 90
        property bool canNext: true; property bool canPrevious: true; property bool canPlayPause: true
        property bool canSeek; property bool canRepeat; property bool canShuffle; property string repeat: "none"; property bool shuffle
        property int switchCalls: 0
        function playPause() { playing = !playing }
        function previous() {}
        function next() {}
        function seek(v) { position = v }
        function toggleShuffle() { shuffle = !shuffle }
        function cycleRepeat() {}
        function switchSession(d) { switchCalls += d }
        function openApp() {}
    """,
    "WeatherForecast": """
        property string locationId: "weather"; property string units: "metric"; property bool hideDecimal: true
        property bool hasLocation: true; property bool ready: true
        property bool searching: false; property string searchError: ""
        property var searchResults: []
        // Native forecast sequences expose indices and length without being JS arrays.
        property bool loading: false
        property var upcoming: Object.assign({length: samples.length}, samples)
        property var samples: [
            {now: true, timeText: "Now", condition: "sunnyDay", temperature: 22, temperatureText: "22°", precipitationChance: 10, text: "Sunny"},
            {now: false, timeText: "13:00", condition: "cloudyDay", temperature: 24, temperatureText: "24°", precipitationChance: 20, text: "Partly cloudy"},
            {now: false, timeText: "14:00", condition: "rainyDay", temperature: 21, temperatureText: "21°", precipitationChance: 65, text: "Light rain"},
            {now: false, timeText: "15:00", condition: "sunnyDay", temperature: 20, temperatureText: "20°", precipitationChance: 15, text: "Clearing"},
            {now: false, timeText: "16:00", condition: "clearNight", temperature: 18, temperatureText: "18°", precipitationChance: 5, text: "Clear"},
            {now: false, timeText: "17:00", condition: "clearNight", temperature: 17, temperatureText: "17°", precipitationChance: 5, text: "Clear"}
        ]
        property var hours: [upcoming, upcoming, upcoming, upcoming, upcoming]
        property var days: [
            {weekday: 2, condition: "sunnyDay", low: 17, high: 25, lowText: "17°", highText: "25°", precipitationChance: 20, text: "Partly cloudy"},
            {weekday: 3, condition: "cloudyDay", low: 16, high: 23, lowText: "16°", highText: "23°", precipitationChance: 35, text: "Cloudy"},
            {weekday: 4, condition: "rainyDay", low: 15, high: 21, lowText: "15°", highText: "21°", precipitationChance: 70, text: "Showers"},
            {weekday: 5, condition: "sunnyDay", low: 18, high: 26, lowText: "18°", highText: "26°", precipitationChance: 10, text: "Sunny"},
            {weekday: 6, condition: "sunnyDay", low: 19, high: 27, lowText: "19°", highText: "27°", precipitationChance: 5, text: "Clear"}
        ]
        property string condition: "sunnyDay"
        property var location: ({name: "Tokyo", country: "Japan"})
        property string error: ""
        property var values: ({temp: "22°", feelslike: "23°", condition_text: "Partly cloudy", humidity: "58%", wind: "12 km/h", wind_dir: "NE", uv: "5", rain_chance: "20%", pressure: "1014 hPa", sunrise: "06:48", sunset: "16:36", max_temp: "25°", min_temp: "17°"})
        function search(term) { searchResults = term ? [{name: term, country: "Test"}] : [] }
        function setLocation(loc) { location = loc; hasLocation = true; ready = true }
        function refresh() {}
    """,
    "WifiNetworks": """
        property bool watching
        property bool enabled: false
        property bool available: true
        property bool scanning: false
        property bool connecting: false
        property string connectingTo: ""
        property string error: ""
        readonly property ListModel networks: ListModel {
            ListElement { ssid: "Home-5G"; hidden: false; quality: 88; secured: true; connected: true; known: true; autoConnect: true }
            ListElement { ssid: "Cafe-WiFi"; hidden: false; quality: 62; secured: true; connected: false; known: false; autoConnect: false }
        }
        function setEnabled(b) { enabled = b }
        function scan() {}
        function connectTo(ssid, password, autoConn) { connectingTo = ssid }
        function disconnectNetwork() {}
    """,
    "NetworkConnections": 'property int signalInterval: 1000; property var primary: ({kind:"wifi",signal:85,ssid:"Wi-Fi",name:"Local",connectivity:"internet"})',
    "SystrayModel": """
        property string screenName: ""
        property bool showBattery: false
        property bool showVolume: false
        property bool showNetwork: false
        property var hideIcons: []
        property bool useHook: true
        property bool menuOpen: false
        readonly property ListModel pinnedIcons: ListModel {
            ListElement { iconId: 101; tip: "Discord"; source: "" }
        }
        readonly property ListModel unpinnedIcons: ListModel {
            ListElement { iconId: 201; tip: "Steam"; source: "" }
            ListElement { iconId: 202; tip: "OBS Studio"; source: "" }
        }
        function togglePinned(id) {
            for (let i = 0; i < unpinnedIcons.count; ++i) {
                const it = unpinnedIcons.get(i)
                if (it.iconId === id) {
                    pinnedIcons.append({ iconId: it.iconId, tip: it.tip, source: it.source })
                    unpinnedIcons.remove(i)
                    return
                }
            }
            for (let i = 0; i < pinnedIcons.count; ++i) {
                const it = pinnedIcons.get(i)
                if (it.iconId === id) {
                    unpinnedIcons.append({ iconId: it.iconId, tip: it.tip, source: it.source })
                    pinnedIcons.remove(i)
                    return
                }
            }
        }
        function moveIcon(id, pinned, idx) { togglePinned(id) }
        function click(id, btn) {}
        function doubleClick(id) {}
        function refresh() {}
    """,
    "BluetoothMonitor": """
        property bool watching
        property bool busy: false
        property bool radioOn: true
        property string pending: ""
        property string error: ""
        property var connected: ["Headphones"]
        readonly property ListModel devices: ListModel {
            ListElement { address: "AA:BB:CC:DD:EE:01"; name: "WH-1000XM5"; kind: "headphones"; connected: true; known: true; battery: 82; canConnect: true }
            ListElement { address: "AA:BB:CC:DD:EE:02"; name: "MX Master 3S"; kind: "mouse"; connected: false; known: true; battery: 64; canConnect: true }
        }
        readonly property ListModel nearby: ListModel {}
        function setRadio(b) { radioOn = b }
        function refresh() {}
        function scan() {}
        function connectDevice(addr) { pending = addr }
        function disconnectDevice(addr) { pending = addr }
    """,
    "DisplayBrightness": "property QtObject window; property int pollInterval; property int brightness: 55; property bool available: true; function setBrightness(v) { brightness = v }",
    "DoNotDisturb": "property bool active; property bool available: true; function toggle(m) { active = !active }",
    "AudioLevels": """
        property string source; property int bands; property bool stereo; property string monoChannel
        property int sensitivity; property int smoothness; property bool autoGain; property int freqMin; property int freqMax
        property int framerate; property int idleAfter; property bool running; property bool playing: true
        property var levels: Array.from({length: bands}, (_,i) => 0.02 + 0.9 * Math.pow(Math.cos(i * 0.31), 2) * (1 - i / bands))
    """,
    "CpuMonitor": "property var data: ({percent:{total:52},freq:{current:3200,max:4000},cores:{physical:4,total:8}})",
    "MemoryMonitor": "property var data: ({virtual:{percent:68,used:680,total:1000,available:320},swap:{percent:0,used:0},cached_bytes:0})",
    "GpuMonitor": "property int gpuIndex; property bool available: true; property var data: ({utilization:49 + gpuIndex*7, mem_used:2147483648, mem_total:8589934592, name: 'Mock GPU ' + gpuIndex, temp: 54 + gpuIndex*5, power_draw: 75 + gpuIndex*25})",
    "DiskMonitor": 'property var drives: [{letter:"C",percent:72,label:"System",used:360000000000,total:500000000000},{letter:"G",percent:44,label:"Games",used:880000000000,total:2000000000000}]',
    "Backdrop": "property QtObject bar; property Item item",
    "GraphicsMemory": "property QtObject window",
    "Hotkey": "property string keys; property string screen; signal activated()",
    "ActiveWindowTracker": """
        property string screenName; property bool monitorExclusive
        property string label; property string alternateLabel
        property string ellipsis; property int maxLength
        property string text: "Editor"; property string icon
        property bool hasWindow: true
        property var window: ({hwnd:1, title:"Editor", process:{name:"Editor.exe"}})
    """,
    "RecycleBin": """
        property int itemCount: 7
        property real sizeBytes: 52428800
        property bool opened: false
        function open() { opened = true }
        function empty() { itemCount = 0; sizeBytes = 0 }
    """,
    "KeyboardLanguage": """
        property var language: ({language_code:"EN",country_code:"US",full_name:"English"})
        property var layouts: [{id:"en",code:"EN",name:"English (United States)",layout:"US",current:true},
            {id:"id",code:"ID",name:"Indonesian",layout:"US",current:false},
            {id:"jp",code:"JA",name:"Japanese",layout:"Microsoft IME",current:false}]
        property string sequence: ""
        function rememberWindow() { sequence = "remember" }
        function refresh() { sequence += "-refresh" }
        function activate(id) { sequence += "-" + id }
    """,
    "NetworkTrafficMonitor": """
        property string interfaceName: "auto"
        property bool loading: false
        property string error: ""
        property var data: ({downloadRate: 4404019, uploadRate: 393216, sessionDownloaded: 1288490188, sessionUploaded: 157286400, sessionSeconds: 3600, profileName: "Home Wi-Fi", adapterName: "Intel Wi-Fi 6", ipAddress: "192.168.1.42"})
        property var history: ({hourly: [], daily: []})
        function reset() { data = Object.assign({}, data, {sessionDownloaded: 0, sessionUploaded: 0}) }
        function refresh() {}
    """,
    "TaskbarApps": """
        property string screenName: ""
        property bool strictFiltering: true
        property bool peekAvailable: false
        property var apps: [{id:"pwsh", name:"PowerShell", pinned:true, icon:"", windows:[{hwnd:1, title:"PowerShell", process:"powershell.exe", active:true, flashing:false}]}]
        function activate(hwnd) {}
        function focus(hwnd) {}
        function close(hwnd) {}
        function launch(id) {}
        function pin(id, hwnd) {}
        function unpin(id) {}
        function peek(hwnd, keep) {}
    """,
    "PowerSession": """
        property int uptime: 7200
        property string lastAction: ""
        function refresh() {}
        function run(action) { lastAction = action }
    """,
    "User": """
        property string name: "Yasbrutalist"
        property string email: "user@local"
        property string accountType: "Administrator"
        property string picture: ""
    """,
    "NotificationCenter": """
        property var notifications: []
        property int count: notifications.length
        property bool allowed: true
        property bool doNotDisturb: false
        property bool doNotDisturbAvailable: true
        property bool centerOpened: false
        property int lastActivatedId: 0
        function refresh() {}
        function dismiss(id) { notifications = notifications.filter(n => n.id !== id) }
        function clearAll() { notifications = [] }
        function clearApp(appId) {}
        function activate(id) { lastActivatedId = id }
        function setDoNotDisturb(v) { doNotDisturb = v }
        function openNotificationCenter() { centerOpened = true }
    """,
    "KomorebiWorkspacesModel": """
        property string screenName: ""
        property var appIcons: ({})
        property bool connected: true
        property int monitorIndex: 0
        property bool floatOverride: false
        property bool paused: false
        property int lastActivated: -1
        property var workspaces: [
            {index: 0, name: "1", active: true, populated: true, windowCount: 3, layout: "BSP", monocle: false, tile: true, layer: "Tiling", icons: []},
            {index: 1, name: "2", active: false, populated: true, windowCount: 2, layout: "Columns", monocle: false, tile: true, layer: "Tiling", icons: []},
            {index: 2, name: "3", active: false, populated: false, windowCount: 0, layout: "BSP", monocle: false, tile: true, layer: "Tiling", icons: []}
        ]
        signal dataChanged()
        function activateWorkspace(idx) {
            lastActivated = idx
            workspaces = workspaces.map(w => Object.assign({}, w, {active: w.index === idx}))
            dataChanged()
        }
        function switchWorkspace(delta) {
            const cur = workspaces.findIndex(w => w.active)
            if (cur >= 0) activateWorkspace((cur + delta + workspaces.length) % workspaces.length)
        }
    """,
    "GlazewmWorkspaceList": """
        property string serverUri: "ws://localhost:6123"
        property bool connected: true
        property string screenName: ""
        property bool monitorExclusive: true
        property var appIcons: ({})
        property string lastActivated: ""
        property int lastSwitchDelta: 0
        property var workspaces: [
            {name: "1", displayName: "1", status: "focused_populated", windowCount: 2, focused: true, displayed: true, icons: []},
            {name: "2", displayName: "2", status: "populated", windowCount: 1, focused: false, displayed: false, icons: []},
            {name: "3", displayName: "3", status: "empty", windowCount: 0, focused: false, displayed: false, icons: []}
        ]
        signal dataChanged()
        function activateWorkspace(name) {
            lastActivated = name
            workspaces = workspaces.map(w => Object.assign({}, w, {focused: w.name === name, displayed: w.name === name}))
            dataChanged()
        }
        function switchWorkspace(delta) { lastSwitchDelta = delta }
    """,
    "GlazewmTiling": """
        property string serverUri: "ws://localhost:6123"
        property bool connected: true
        property string direction: "horizontal"
        function toggleTilingDirection() {
            direction = direction === "horizontal" ? "vertical" : "horizontal"
        }
    """,
    "GlazewmBindingModes": """
        property string serverUri: "ws://localhost:6123"
        property bool connected: true
        property string name: "resize"
        property string displayName: "Resize"
        property bool active: true
        signal bindingModeChanged()
        function enableBindingMode(n) { name = n; displayName = n; active = true; bindingModeChanged() }
        function disableBindingMode() { name = ""; displayName = ""; active = false; bindingModeChanged() }
    """,
    "VirtualDesktops": """
        property int current: 1
        property var desktops: [{number: 1, name: "Main", populated: true}, {number: 2, name: "Code", populated: true}, {number: 3, name: "Chat", populated: false}]
        property bool hasWindow: true
        property bool windowPinned: false
        property bool appPinned: false
        property bool wallpaperSupported: true
        function switchTo(n) { current = n }
        function step(d) { current = Math.max(1, Math.min(desktops.length, current + d)) }
        function readForeground() {}
        function rename(n, txt) {}
        function create() {}
        function remove(n) {}
        function moveFrontWindowTo(n) {}
        function moveWindowTo(n) {}
        function toggleWindowPin() { windowPinned = !windowPinned }
        function toggleAppPin() { appPinned = !appPinned }
        function setWallpaper(n, p) {}
        function setWallpaperAll(p) {}
    """
}
services["AudioInput"] = services["AudioOutput"]
with (yasb / "qmldir").open("a") as out:
    out.write("singleton Environment 1.0 Environment.qml\n")
    (yasb / "Environment.qml").write_text('pragma Singleton\nimport QtQuick\nQtObject { function value(key) { return "" } }')
    out.write("WindowThumbnail 1.0 WindowThumbnail.qml\n")
    (yasb / "WindowThumbnail.qml").write_text("""import QtQuick
Rectangle {
    property int hwnd: 0
    property int sourceWidth: 320
    property int sourceHeight: 180
    color: "#1e1e2e"
    Text { anchors.centerIn: parent; text: "PS W:\\\\> live preview"; color: "#a6e3a1"; font.family: "Cascadia Mono"; font.pixelSize: 10 }
}
""")
    out.write("QuickLaunchSearch 1.0 QuickLaunchSearch.qml\n")
    (yasb / "QuickLaunchSearch.qml").write_text("""import QtQuick
QtObject {
    property var providers: ({})
    objectName: "mock-launch-search"
    property int maxResults: 30
    property bool homePage: true
    property bool loading: false
    property string lastQuery: ""
    property int lastExecuted: -1
    signal closeRequested()
    signal queryRequested(string text)
    readonly property ListModel results: ListModel {
        ListElement { title: "Applications"; description: ""; icon: ""; iconText: ""; separator: true; path: "" }
        ListElement { title: "Visual Studio Code"; description: "Code Editor"; icon: ""; iconText: "💻"; separator: false; path: "C:/Program Files/Microsoft VS Code/Code.exe" }
        ListElement { title: "Windows Terminal"; description: "Terminal"; icon: ""; iconText: ">_"; separator: false; path: "wt.exe" }
    }
    function activate(win) {}
    function deactivate() {}
    function search(q) { lastQuery = q }
    function execute(idx) { lastExecuted = idx; closeRequested() }
    function contextActions(idx) { return [{ id: "open", title: "Open containing folder" }] }
    function runContextAction(idx, act) {}
}
""")
    for name, props in services.items():
        out.write(f"{name} 1.0 {name}.qml\n")
        (yasb / f"{name}.qml").write_text("import QtQuick\nQtObject { property int updateInterval\n" + props + "\n}")


def create(path, **props):
    comp = QQmlComponent(engine)
    if isinstance(path, bytes):
        comp.setData(path, QUrl.fromLocalFile(str(root / "Bridge.qml")))
    else:
        comp.loadUrl(QUrl.fromLocalFile(str(root / path)))
    assert comp.isReady(), comp.errorString()
    obj = comp.createWithInitialProperties(props)
    assert obj, comp.errorString()
    obj.comp = comp
    return obj


def evaluate(obj, code):
    engine.globalObject().setProperty("subject", engine.newQObject(obj))
    value = engine.evaluate("subject." + code)
    assert not value.isError(), value.toString()
    return value


theme = create("themes/neobrutal.qml")
sample = base / "Sample.qml"
sample.write_text("""import QtQuick
Item {
    required property QtObject bar
    readonly property QtObject settings: QtObject { property int iconSize: 15; property color textColor: "black" }
    implicitWidth: settings.iconSize
    implicitHeight: settings.iconSize
}
""")
widgets = {"left": [{"name": "PowerMenu", "url": QUrl.fromLocalFile(str(sample))}]}
context = create(yasb / "BarContext.qml", theme=theme, widgets=widgets)
bar = create("layouts/neobrutal.qml", context=context, width=1080, height=48)
bridge = b"""import QtQuick
import "shell/BrutShell"
import "shell/BrutSkin"
import "widgets/Clipboard"
import "widgets/Notes"
import "widgets/Tasks"
import "shell/BrutShell/Model.js" as Model
QtObject {
    function testMatugen() {
        const sample = {
            colors: {
                surface: { dark: { color: "#191206" }, default: { color: "#191206" } },
                surface_container_low: { dark: { color: "#221a0d" }, default: { color: "#221a0d" } },
                surface_container_high: { dark: { color: "#32291a" }, default: { color: "#32291a" } },
                surface_container_highest: { dark: { color: "#3d3424" }, default: { color: "#3d3424" } },
                surface_container_lowest: { dark: { color: "#120d04" }, default: { color: "#120d04" } },
                on_surface: { dark: { color: "#f0e1cf" }, default: { color: "#f0e1cf" } },
                on_surface_variant: { dark: { color: "#d5c5b0" }, default: { color: "#d5c5b0" } },
                primary: { dark: { color: "#fcbc00" }, default: { color: "#fcbc00" } },
                secondary: { dark: { color: "#dec290" }, default: { color: "#dec290" } },
                tertiary: { dark: { color: "#b1cfa8" }, default: { color: "#b1cfa8" } },
                error: { dark: { color: "#ffb4ab" }, default: { color: "#ffb4ab" } }
            },
            palettes: { neutral: { "5": { color: "#110d05" } } }
        }
        const prev = Skin.currentId
        const built = Skin.buildMatugenTheme(sample, "dark", "sample.jpg")
        const ok = Skin.applyMatugen(built, true) && Skin.currentId === "matugen"
            && Skin.current.accent === "#fcbc00" && Skin.current.dark === true
            && Skin.current.frame === "#120d04" && Skin.isDark === true
        Skin.select(prev)
        return ok
    }
    function frameDemo() {
        const layout = Model.defaults()
        const left = layout.bars[0]
        left.edge = "left"
        left.thickness = 44
        left.style = "frame"
        left.frameColor = "#f2a458"
        left.frameRadius = 24
        Model.addBar(layout)
        Model.setBarStyle(layout,layout.bars[1],"frame")
        return Model.render(layout)
    }
    required property QtObject bar
    property QtObject editor: Shell.editor
    property int tileCount: Shell.tiles.count
    function reopen() { Shell.open(bar) }
    function refreshSource() { Shell.refreshSource() }
    function removeDesktopForTest(index) { return Shell.removeWidget(index) }
    function photoPointer(x, y) { Shell.photoPointer = x === null ? null : Qt.point(x, y) }
    function openPanel() { Shell.controlCenter(bar, bar) }
    function cancelCapture() { const pending = Shell.screenshotDelay.running; Shell.screenshotDelay.stop(); return pending }
    property QtObject center: Shell.center
    property QtObject toastStack: Shell.toastStack
    property QtObject osdOverlay: Shell.osdOverlay
    function ensureOsd() { return Shell.ensureOsd() }
    function isOsdSuppressed(kind) { return Shell.isOsdSuppressed(kind) }
    function clearOsdSuppress() { Shell._osdSuppressUntil = ({}) }
    function openHotzonePopup(kind, edge, options, screenName = "") {
        const target = Qt.application.screens.find(s => s.name === screenName) ?? Qt.application.screens[0]
        Shell.openQuickOverlay(kind, target, edge || "right", "center", true, Qt.rect(0, 0, 0, 0), 280, options || ({}))
    }
    function triggerHotkey(actionId) { Shell.triggerAction(actionId, "") }
    property string lastUiSound: Shell.lastUiSound
    property int uiSoundCount: Shell.uiSoundCount
    function getOsdRaw() { return JSON.parse(JSON.stringify((Shell.editor ? Shell.editor.draft : Shell.state).osd ?? ({}))) }
    function getOsdJson() { return JSON.stringify(getOsdRaw()) }
    function setOsdConfig(obj) {
        if (Shell.editor) {
            const next = JSON.parse(JSON.stringify(Shell.editor.draft))
            next.osd = obj
            Shell.editor.draft = next
        } else {
            const next = JSON.parse(JSON.stringify(Shell.state))
            next.osd = obj
            Shell.state = next
        }
    }
    function setOsdJson(raw) { setOsdConfig(JSON.parse(raw)) }
    function coverScreen(on) {
        const s = Qt.application.screens[0]
        Shell.coveredScreens = on ? [[s.virtualX, s.virtualY]] : []
    }
    function coverSecondary() {
        const s = Qt.application.screens[1]
        Shell.coveredScreens = [[s.virtualX, s.virtualY]]
    }
    function coverAllScreens() { Shell.coveredScreens = Qt.application.screens.map(s => [s.virtualX, s.virtualY]) }
    function pushToastRaw(app, title, body) { Shell.showToast(app, title, body, "normal", "") }
    function clearAllToasts() { Shell.clearToasts() }
    property QtObject clipboardPlus: Shell.clipboardPlus
    property var clipboardCopyArgs: ClipboardStore.copyRunner.command
    property QtObject shortcutService: Shell.hotkeyDaemon
    property QtObject adminLauncher: Shell.clipboardHelper
    property QtObject adminWindow: Shell.adminWindow
    property bool adminPromptOpen: Shell.adminPromptOpen
    property bool ignoreAdminPrompts: Shell.ignoreAdminPrompts
    property string hotkeySpec: Shell.hotkeySpec
    property string blockSpec: Shell.blockedHotkeySpec
    property var launchArgs: Shell.customCmdRunner.command
    property QtObject wallpapers: Shell.wallpapers
    readonly property var wallpaperLayer: Shell.wallpaperLayer
    property QtObject matugen: Shell.matugen
    property QtObject fileShelf: Shell.fileShelf
    property QtObject shell: Shell
    property var skin: Skin
    property var motion: Motion
    property int hotzoneCount: Shell.hotzones.count
    property int hotkeyCount: Shell.activeHotkeys.length
    property int motionWmConsumers: Shell.motionWm.consumers
    function dismissGrid() { Shell.dismissGrid() }
    function setImeState(s) { Shell.imeState = s }
    function openOverlay(kind) { Shell.toggleQuickOverlay(kind, "") }
    function openWallpaperPicker() { Shell.openWallpaperPicker("") }
    function openClipboardPlus() { Shell.openClipboardPlus("") }
    function openLauncher() { Shell.openLauncher("") }
    function seedClipboardPlus(imgPath) {
        ClipboardStore.recordRich({ type: "image", text: "Image 320x180", imagePath: imgPath, imageWidth: 320, imageHeight: 180, hash: "mockimg1" })
        ClipboardStore.record("#ff7a45")
        ClipboardStore.record("https://github.com/Dadangdut33/dms-plugins")
        ClipboardStore.record("layer-rule {\\n  match namespace='^yasbrutalist'\\n  background-effect {\\n    blur true\\n  }\\n}")
        ClipboardStore.record("\\uD83D\\uDD25\\u2728")
        ClipboardStore.recordRich({ type: "files", text: "2 files: setup.ps1, theme.json", files: ["C:\\\\Users\\\\PC\\\\setup.ps1", "C:\\\\Users\\\\PC\\\\theme.json"] })
        ClipboardStore.record("control the backdrop")
        if (ClipboardStore.entries.length >= 2) {
            ClipboardStore.togglePin(ClipboardStore.entries[0].uid)
            const imgEntry = ClipboardStore.entries.find(e => e.type === "image")
            if (imgEntry) ClipboardStore.togglePin(imgEntry.uid)
        }
        NotesStore.addCanvasNote("test", "layer-rule {\\n  background-effect {\\n    blur true\\n  }\\n}", "yellow", 40, 64)
        TasksStore.add("control the backdrop", 1, "Today")
        return ClipboardStore.countsByType
    }
    function checkRecovery() {
        Shell.firstRunChecked = false
        Shell.checkFirstRun()
    }
    function openOnboarding(tab) { Shell.openOnboarding(tab) }
    Component.onCompleted: Shell.open(bar)
}
"""
host = create(bridge, bar=bar)
editor = host.property("editor")
assert not editor.property("fileError"), editor.property("fileError")
assert not evaluate(editor, "draft.dock.enabled").toBool()
# Frameless custom window decoration and initial clean dirty-state gating
assert editor.flags() & Qt.FramelessWindowHint
assert not evaluate(editor, "hasChanges").toBool()
editor.resize(1140, 840)
editor.show()
# Item 1: Pressing Escape while focused in Shell Settings must NOT close the window
QTest.keyClick(editor, Qt.Key_Escape)
QTest.qWait(60)
assert editor.isVisible(), "Pressing Escape in Shell Settings must not close Settings"

def find_w(root_item, obj_name):
    q = [root_item]
    while q:
        c = q.pop()
        if c.objectName() == obj_name:
            return c
        q.extend(c.childItems())
    return None

def lookup(name, window=None):
    queue = [(window or editor).contentItem()]
    while queue:
        item = queue.pop()
        if item.objectName() == name and item.isVisible():
            return item
        queue.extend(item.childItems())
    raise AssertionError(name)

assert evaluate(host, 'skin.readable("#004965","#121016")').toString() == "#ffffff"
# Theme changes paint the new palette once, then reveal it behind one old frame.
def wait_for_reveal(condition, timeout=1.5):
    deadline = time.monotonic() + timeout
    while not condition():
        assert time.monotonic() < deadline, "Theme reveal timed out"
        QTest.qWait(8)


def reveal_progress():
    return evaluate(host, "skin.reveal").toNumber()


def reveal_surface(vertical):
    surface = create(b"""import QtQuick
import "shell/BrutSkin"
Window {
    width: 220; height: 140
    visible: true
    required property bool vertical
    Rectangle { anchors.fill: parent; color: Skin.live.paper }
    ThemeReveal { vertical: parent.Window.window.vertical }
}""", vertical=vertical)
    assert QTest.qWaitForWindowExposed(surface)
    return surface


_horizontal = reveal_surface(False)
_vertical = reveal_surface(True)
if "--matugen-sync" in sys.argv:
    from matugen_sync import exercise
    exercise(base, host, evaluate, create, wait_for_reveal)
    assert not errors, errors[:5]
    print("Matugen synchronization and cache tests passed", flush=True)
    os._exit(0)

_orig_theme = evaluate(host, "skin.currentId").toString()
_alt_theme = "night" if _orig_theme != "night" else "paper"
assert evaluate(host, "skin._ready").toBool() is True
_start_paper = evaluate(host, "skin.live.paper.toString()").toString().lower()
_start_adapt = evaluate(host, 'skin.live.adaptive("pink", "face").toString()').toString().lower()
_shapes_probe = create(b'''import QtQuick
QtObject {
    required property var targetBar
    property int rebuilds: 0
    readonly property Connections watch: Connections {
        target: targetBar
        function onShapesChanged() { rebuilds++ }
    }
}''', targetBar=bar)
evaluate(host, f"skin.select({json.dumps(_alt_theme)})")
_target_paper = evaluate(host, "skin.current.paper.toString()").toString().lower()
assert _start_paper != _target_paper
wait_for_reveal(lambda: 0.25 < reveal_progress() < 0.75)
assert evaluate(host, "skin.live.paper.toString()").toString().lower() == _target_paper
assert evaluate(host, 'skin.live.adaptive("pink", "face").toString()').toString().lower() != _start_adapt
for window, vertical in ((_horizontal, False), (_vertical, True)):
    frame = window.grabWindow()
    right = frame.pixelColor(frame.width() - 8, 8).name()
    bottom = frame.pixelColor(8, frame.height() - 8).name()
    expected = (_target_paper, _start_paper) if vertical else (_start_paper, _target_paper)
    assert (right, bottom) == expected, (vertical, right, bottom, expected)
wait_for_reveal(lambda: reveal_progress() == 1)
# Exercise each transition on actual captured items, including the non-GPU masks.
for i, style in enumerate(("circle", "circle_top", "diamond", "split", "drops", "zoom",
                           "dive", "hyperspeed", "transform", "random")):
    cfg = {"transition": style, "duration": 380, "randomPool": ["split"]}
    evaluate(editor, f'setValue(subject.draft, "themeTransition", {json.dumps(cfg)})')
    assert evaluate(host, "skin.transitionMs").toInt() == 380
    previous, target = (_target_paper, _start_paper) if i % 2 == 0 else (_start_paper, _target_paper)
    evaluate(host, f'skin.select("{_orig_theme if i % 2 == 0 else _alt_theme}")')
    wait_for_reveal(lambda: 0.32 < reveal_progress() < 0.63)
    assert evaluate(host, 'skin.effectFor("")').toString() == ("split" if style == "random" else style)
    frame = _horizontal.grabWindow()
    if style in ("circle", "diamond", "split", "random"):
        assert frame.pixelColor(110, 70).name() == target, style
        assert frame.pixelColor(4, 4).name() == previous, style
    elif style in ("circle_top", "drops"):
        assert frame.pixelColor(110, 5).name() == target, style
        assert frame.pixelColor(110, 135).name() == previous, style
    else:
        assert frame.pixelColor(110, 70).name() not in (previous, target), style
    wait_for_reveal(lambda: reveal_progress() == 1)
if dual_toasts:
    evaluate(editor, 'setValue(subject.draft, "themeTransition", {transition:"random", randomPool:["circle","split"], differentTransitionPerMonitor:true})')
    evaluate(host, "skin._chooseEffects()")
    assert evaluate(host, 'skin.effectFor("Main") !== subject.skin.effectFor("Left")').toBool()
editor.reloadFile()
for window in (_horizontal, _vertical):
    assert window.grabWindow().pixelColor(8, 8).name() == _target_paper
    assert window.findChild(QObject, "theme-reveal").property("snapshot") is None
    window.close()
# An interrupted transition must discard late grabs from the previous request.
evaluate(host, f"skin.select({json.dumps(_orig_theme)})")
wait_for_reveal(lambda: 0 < reveal_progress() < 1)
evaluate(host, 'skin.select("mint")')
evaluate(host, f"skin.select({json.dumps(_alt_theme)})")
wait_for_reveal(lambda: reveal_progress() == 1 and evaluate(host, "skin._waiting").toInt() == 0)
assert evaluate(host, "skin.live.paper.toString()").toString().lower() == _target_paper
assert evaluate(_shapes_probe, "rebuilds").toInt() == 0, "Theme transition must not rebuild bar.shapes Repeaters"
# Reduced motion (speed == 0) must snap immediately with zero animation delay.
evaluate(host, "motion.speed = 0")
evaluate(host, f"skin.select({json.dumps(_orig_theme)})")
assert evaluate(host, "skin.live.paper.toString()").toString().lower() == _start_paper
assert evaluate(_shapes_probe, "rebuilds").toInt() == 0
evaluate(host, "motion.speed = 1")
# Exercise both directions of the JSON bridge used by the PowerShell services.
process_data = create(b'''import QtQuick
import "shell/BrutShell/ProcessData.js" as Data
QtObject {
    function encode(text: string): string { return Data.toBase64Utf8(text) }
    function list(values: var): var { return Data.toList(values) }
}''')
for sample in ("", "ASCII", "Café", "写真", "📂", json.dumps({"folder": r"C:\Fotos\日本語\é %"}, ensure_ascii=False)):
    assert base64.b64decode(process_data.encode(sample), validate=True) == sample.encode("utf-8")
assert evaluate(process_data, "list({0:'a', 1:'b', length:2}).join(',')").toString() == "a,b"
assert evaluate(process_data, "list(null).length").toInt() == 0

# Save both playback orders, destroy the page and reload the actual config header.
playback_baseline = store.data[path]
editor.setProperty("page", 17)
QTest.qWait(80)
def choose_app(combo, name):
    index = evaluate(combo, f"model.findIndex(o => o.value === {json.dumps(name)})").toInt()
    assert index > 0, name
    evaluate(combo, f"activated({index})")

choose_app(lookup("source-combo-mediaApp"), "Spotify")
choose_app(lookup("media-add-fallback"), "VLC")
choose_app(lookup("media-add-fallback"), "Firefox")
evaluate(lookup("media-order-up-2"), "clicked()")
evaluate(lookup("source-combo-lyricsApp"), "activated(subject.count-1)")
custom_source = lookup("source-lyricsApp")
custom_source.setProperty("text", "Offline Player.exe")
evaluate(custom_source, "textEdited()")
# Keeping the same numeric index across model changes must not show Auto.
custom_source.setProperty("text", "Offline Music Player.exe")
evaluate(custom_source, "textEdited()")
QTest.qWait(40)
assert evaluate(lookup("source-combo-mediaApp"), "model[subject.currentIndex].value").toString() == "Spotify"
assert evaluate(lookup("source-combo-lyricsApp"), "model[subject.currentIndex].custom").toBool()
choose_app(lookup("lyrics-add-fallback"), "TIDAL")
evaluate(editor, "requestApply()")
QTest.qWait(60)
evaluate(lookup("confirm-accept"), "clicked()")
QTest.qWait(80)
saved_sources = json.loads(store.data[path].splitlines()[0].removeprefix("# Yasbrutalist v1 "))["lyrics"]
assert saved_sources["mediaApp"] == "Spotify" and saved_sources["mediaFallbacks"] == ["Firefox", "VLC"]
assert saved_sources["lyricsApp"] == "Offline Music Player.exe" and saved_sources["lyricsFallbacks"] == ["TIDAL"]
editor.setProperty("page", 0)
QTest.qWait(60)
editor.reloadFile()
editor.setProperty("page", 17)
QTest.qWait(80)
for key in ("mediaApp", "lyricsApp"):
    assert evaluate(lookup("source-combo-" + key), "model[subject.currentIndex].value").toString() == saved_sources[key]
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "playback-priority.png"))

# The order in Windows differs from the preference order. Wait for a full selection,
# including any return step to a higher priority session already passed.
probe_source = create(b"""import QtQuick
import "widgets/Media"
QtObject {
    id: player
    property var names: ["Other", "Firefox", "VLC", "TIDAL"]
    property int current: 0
    readonly property int sessionCount: names.length
    readonly property string appName: names[current] ?? ""
    property string appId: ""
    property string process: ""
    property bool available: true
    property bool playing: true
    property int steps: 0
    function switchSession(delta: int) {
        steps++
        current = (current + delta + sessionCount) % sessionCount
    }
    readonly property PreferredPlayer selection: PreferredPlayer { sourcePlayer: player }
}""")
def wait_player(app_name):
    deadline = time.monotonic() + 4
    while time.monotonic() < deadline:
        QTest.qWait(25)
        if not evaluate(probe_source, "selection.selecting").toBool() and probe_source.property("appName") == app_name:
            return
    raise AssertionError((app_name, probe_source.property("appName"), probe_source.property("steps"), errors))

wait_player("Firefox")
evaluate(probe_source, 'names = ["VLC", "Other", "Spotify"]')
wait_player("Spotify")
evaluate(probe_source, 'names = ["Other", "TIDAL", "VLC"]')
wait_player("VLC")
evaluate(probe_source, "selection.forLyrics = true")
wait_player("TIDAL")
evaluate(lookup("lyrics-order-remove-1"), "clicked()")
assert evaluate(editor, "draft.lyrics.lyricsFallbacks.length").toInt() == 0
evaluate(lookup("source-combo-lyricsApp"), "activated(0)")
evaluate(editor, "requestApply()")
QTest.qWait(50)
evaluate(lookup("confirm-accept"), "clicked()")
wait_player("VLC")
probe_source.deleteLater()
QTest.qWait(50)
# Popup Save must update Settings and the disk, unlike a session override.
source_surface = QQuickWindow()
source_surface.resize(900, 760)
source_surface.show()
source_widget = create("widgets/Media/Media.qml", bar=bar)
source_widget.setParentItem(source_surface.contentItem())
evaluate(source_widget, "togglePopup()")
QTest.qWait(120)
source_window = next(w for w in app.topLevelWindows() if w.title() == "Now playing" and w.isVisible())
evaluate(lookup("media-source-picker", source_window), "clicked()")
QTest.qWait(100)
choose_app(lookup("runtime-media-combo", source_window), "TIDAL")
choose_app(lookup("runtime-lyrics-combo", source_window), "Spotify")
evaluate(lookup("save-media-source", source_window), "clicked()")
QTest.qWait(80)
assert evaluate(editor, "draft.lyrics.mediaApp").toString() == "TIDAL"
assert evaluate(editor, "draft.lyrics.lyricsApp").toString() == "Spotify"
assert json.loads(store.data[path].splitlines()[0].removeprefix("# Yasbrutalist v1 "))["lyrics"]["mediaFallbacks"] == ["Firefox", "VLC"]
source_widget.deleteLater()
source_surface.close()
source_surface.deleteLater()
QTest.qWait(70)
store.data[path] = playback_baseline
editor.reloadFile()
editor.setProperty("page", 0)
QTest.qWait(50)

page_count = evaluate(editor, "pages.length").toInt()
assert page_count >= 26
assert evaluate(editor, "pages.every(p => p.title && p.icon && p.desc && p.terms && p.view && subject.kit[p.tone])").toBool()
assert sorted(evaluate(editor, "catalog.matches").toVariant()) == list(range(page_count))
assert evaluate(editor, "catalog.searchCatalog.every(e => !!subject.pages[e.item.page])").toBool()
for page in range(page_count):
    editor.setProperty("page", page)
    if page == 2:
        evaluate(editor, f'draft.desktop.push({{kind:"Clock",screen:"primary",size:100,x:30,y:40,fill:"pink",format:"HH:mm"}}, {{kind:"Collage",screen:"primary",size:100,x:340,y:40,fill:"yellow",foreground:"onFill",preset:"scrapbook",images:["{wp_a}","{wp_b}"],gap:6,caption:"Memories"}})')
        editor.refresh()
    QTest.qWait(200)
    if page == 4:
        evaluate(lookup("colorful-widgets"),"clicked()")
        assert evaluate(editor,"draft.colorfulWidgets").toBool()
        evaluate(lookup("colorful-widgets"),"clicked()")
    if page == 21:
        for field in ("maxDepth", "maxPerCategory", "maxPerSubfolder"):
            evaluate(lookup("unlimited-"+field),"clicked()")
        assert evaluate(editor,"draft.fileShelf.maxPerSubfolder").toInt()==20
        assert evaluate(editor,"draft.fileShelf.maxDepth").toInt()==0
        assert evaluate(editor,"draft.fileShelf.maxPerCategory").toInt()==0
        evaluate(lookup("fileshelf-preset-screenshots"),"clicked()")
        assert evaluate(editor,"draft.fileShelf.categories.length").toInt()==2
        evaluate(lookup("custom-scan-screenshots"),"clicked()")
        evaluate(lookup("screenshots-fileshelf-default-grouped"),"clicked()")
        assert evaluate(editor,"draft.fileShelf.categories[1].options.defaultView").toString()=="grouped"
        assert evaluate(editor,"draft.fileShelf.defaultView").toString()=="recent"
        evaluate(lookup("fileshelf-default-gallery"),"clicked()")
        assert evaluate(editor,"draft.fileShelf.defaultView").toString()=="gallery"
        evaluate(lookup("fileshelf-default-grouped"),"clicked()")
        assert evaluate(editor,"draft.fileShelf.defaultView").toString()=="grouped"
        assert lookup("fileshelf-cache-size").isVisible()
        assert "fileshelf-cache.json" in lookup("fileshelf-cache-path").property("text")
        assert lookup("fileshelf-clear-cache") is not None
        QTest.qWait(60)
    if page == 20:
        activity = lookup("screen-time-page").property("log")
        activity.start()
        activity.setProperty("ready",True)
        activity.clear()
        now = int(time.time()*1000)
        for i, idle in enumerate([0,100,301000,0,-1,0,50]):
            evaluate(activity, "capture(%d,%d)" % (idle,now-(6-i)*5000))
        assert activity.property("session")==5000 and evaluate(activity,"hours.reduce((s,r)=>s+r[1],0)").toNumber()==10000
        activity.setProperty("ready",False)
        evaluate(activity,"capture(0,%d)" % (now+5000))
        assert activity.property("session")==0 and not activity.property("recording")
        activity.setProperty("hours",[[start-i*3600000,1000000+(i*72366)%2500000] for i in range(720,0,-1) if (i%24)<(i//24%9+4)])
        today_stamp = int(activity.property("todayStamp"))
        sample_apps = {
            str(today_stamp): {
                "chrome": {"name": "Google Chrome", "ms": 96 * 60000, "path": "C:\\Chrome\\chrome.exe"},
                "code": {"name": "VS Code", "ms": 54 * 60000, "path": "C:\\VSCode\\Code.exe"},
                "discord": {"name": "Discord", "ms": 28 * 60000, "path": "C:\\Discord\\Discord.exe"},
                "spotify": {"name": "Spotify", "ms": 19 * 60000, "path": "C:\\Spotify\\Spotify.exe"},
            }
        }
        activity.setProperty("apps", sample_apps)
        activity.setProperty("activeAppId", "code")
        activity.setProperty("activeAppName", "VS Code")
        activity.setProperty("activity", "Active")
        QTest.qWait(50)
        assert lookup("wellbeing-app-chrome") is not None
        # Resolve the first app and leave the others without an extractable icon.
        icons = activity.findChild(QObject, "screen-time-icons")
        args = evaluate(icons, "worker.command").toVariant()
        assert "screen_time_icons.ps1" in args[-3]
        assert json.loads(base64.b64decode(args[-1])) == [a["path"] for a in sample_apps[str(today_stamp)].values()]
        sample_icon = "data:image/jpeg;base64," + base64.b64encode(Path(wp_a).read_bytes()).decode("ascii")
        icons.finish({"icons": [sample_icon, "", "", ""]})
        deadline = time.monotonic() + 1
        while time.monotonic() < deadline:
            try:
                lookup("wellbeing-icon-chrome")
                break
            except AssertionError:
                QTest.qWait(10)
        assert lookup("wellbeing-icon-chrome").isVisible()
        assert lookup("wellbeing-initials-code").property("text") == "VC"
        info_card = lookup("wellbeing-timer-info")
        assert info_card.isVisible()
        evaluate(lookup("wellbeing-timer-chrome"), "clicked()")
        QTest.qWait(50)
        assert lookup("wellbeing-timer-dialog").isVisible()
        hours = lookup("wellbeing-wheel-hours")
        pt = hours.mapToScene(QPointF(48,63))
        app.sendEvent(editor, QWheelEvent(pt, pt, QPoint(), QPoint(0,-120), Qt.NoButton, Qt.NoModifier, Qt.ScrollUpdate, False))
        QTest.qWait(90)
        assert hours.property("currentIndex") == 1, hours.property("currentIndex")
        minutes = lookup("wellbeing-wheel-mins")
        pt = minutes.mapToScene(QPointF(48, 63))
        previous = minutes.property("currentIndex")
        QTest.mousePress(editor, Qt.LeftButton, Qt.NoModifier, pt.toPoint())
        QTest.mouseMove(editor, pt.toPoint() - QPoint(0, 42), 30)
        QTest.mouseRelease(editor, Qt.LeftButton, Qt.NoModifier, pt.toPoint() - QPoint(0, 42))
        QTest.qWait(160)
        assert minutes.property("currentIndex") == (previous + 1) % 12
        for _ in range(2):
            app.sendEvent(editor, QWheelEvent(pt, pt, QPoint(0, 21), QPoint(0, 60), Qt.NoButton, Qt.NoModifier, Qt.NoScrollPhase, False))
        QTest.qWait(400)
        assert minutes.property("currentIndex") == previous
        assert hours.property("currentIndex") == 1
        if os.environ.get("SHELL_PREVIEWS"):
            editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "wellbeing-timer-modal.png"))
        evaluate(lookup("wellbeing-timer-ok"), "clicked()")
        QTest.qWait(40)
        assert evaluate(activity, "timers.chrome").toInt() == 60 + previous * 5
        evaluate(lookup("wellbeing-timer-info-close"), "clicked()")
        QTest.qWait(30)
        assert not info_card.isVisible()
        assert evaluate(activity, "timerInfoDismissed").toBool() is True
        st_path = evaluate(activity, "path").toString()
        assert json.loads(_stores[-1].data[st_path]).get("timerInfoDismissed") is True
        evaluate(lookup("wellbeing-timer-info-open"), "clicked()")
        QTest.qWait(30)
        assert info_card.isVisible()
        assert evaluate(activity, "timerInfoDismissed").toBool() is False
        assert json.loads(_stores[-1].data[st_path]).get("timerInfoDismissed") is False
        evaluate(lookup("wellbeing-timer-info-close"), "clicked()")
        QTest.qWait(30)
        assert not info_card.isVisible()
        # Verify browser-style scroll chaining from nested app list up to settings-scroll
        st_scroll = lookup("settings-scroll")
        st_scroll.setProperty("contentY", 0)
        QTest.qWait(40)
        app_row = lookup("wellbeing-app-chrome")
        ar_pt = app_row.mapToScene(QPointF(app_row.width() / 2, app_row.height() / 2))
        for _ in range(4):
            app.sendEvent(editor, QWheelEvent(ar_pt, ar_pt, QPoint(), QPoint(0, -120), Qt.NoButton, Qt.NoModifier, Qt.ScrollUpdate, False))
            QTest.qWait(25)
        assert st_scroll.property("contentY") > 0, "Scrolling past nested app list must chain to outer page scroll"
        st_scroll.setProperty("contentY", 0)
        QTest.qWait(40)
        evaluate(lookup("screen-time-track-apps"), "clicked()")
        assert not evaluate(editor, "draft.screenTime.trackApps").toBool()
        evaluate(lookup("screen-time-track-apps"), "clicked()")
        assert evaluate(editor, "draft.screenTime.trackApps").toBool()
        evaluate(lookup("record-screen-time"),"clicked()")
        assert not evaluate(editor,"draft.screenTime.enabled").toBool()
        evaluate(lookup("record-screen-time"),"clicked()")
        evaluate(lookup("screen-time-unlimited-days"),"clicked()")
        assert evaluate(editor,"draft.screenTime.days").toInt()==0
        evaluate(lookup("screen-time-unlimited-days"),"clicked()")
        assert evaluate(editor,"draft.screenTime.days").toInt()==30
        evaluate(lookup("usage-days-30"),"clicked()")
        QTest.qWait(90)
    if page == 19:
        network = lookup("network-page")
        evaluate(lookup("record-network"),"clicked()")
        assert evaluate(editor,"draft.networkHistory.mode").toString()=="off"
        evaluate(lookup("record-network"),"clicked()")
        evaluate(lookup("network-unlimited-days"),"clicked()")
        evaluate(lookup("network-unlimited-kib"),"clicked()")
        assert evaluate(editor,"draft.networkHistory.days").toInt()==0 and evaluate(editor,"draft.networkHistory.kib").toInt()==0
        evaluate(lookup("network-unlimited-days"),"clicked()")
        evaluate(lookup("network-unlimited-kib"),"clicked()")
        assert evaluate(editor,"draft.networkHistory.days").toInt()==30 and evaluate(editor,"draft.networkHistory.kib").toInt()==256
        traffic_log = network.property("log")
        now = int(time.time()*1000)
        start = now // 3600000 * 3600000
        traffic_log.clear()
        traffic_log.setProperty("rows", [[start-i*3600000, (1000+i*68129%320000)*240,
            (2000+i*7000%180000)*150,3000000+i*4000,340000] for i in range(156,0,-1)])
        for i in range(2):
            evaluate(traffic_log, 'capture({adapterName:"Test",sessionDownloaded:%d,sessionUploaded:10,downloadRate:200},%d)' % (i*1000,now-5000+i*5000))
        traffic_log.flush()
        assert evaluate(traffic_log,"current[1]").toInt() == 1000
        assert traffic_log.property("diskBytes") > 1000
        evaluate(lookup("network-saved"),"clicked()")
        evaluate(lookup("network-peaks"),"clicked()")
        assert evaluate(network,"peakChart && subject.report.peakDown > 0").toBool()
        evaluate(lookup("network-peaks"),"clicked()")
        QTest.qWait(120)
    if page == 15:
        evaluate(lookup("launcher-backend-disk"), "clicked()")
        assert evaluate(editor, "draft.launcher.backend").toString() == "disk"
        evaluate(lookup("launcher-backend-auto"), "clicked()")
        evaluate(lookup("add-launcher-notes"), "clicked()")
        assert evaluate(editor, "draft.quickMenus.launcher.length").toInt() == 5
        evaluate(lookup("remove-launcher-notes"), "clicked()")
    if page == 18:
        evaluate(lookup("calendar-new"), "clicked()")
        QTest.qWait(50)
        lookup("calendar-event-title").setProperty("text","Planning")
        lookup("calendar-event-date").setProperty("text","2027-02-30")
        evaluate(lookup("calendar-event-save"), "clicked()")
        assert lookup("calendar-event-title").property("text") == "Planning"
        lookup("calendar-event-date").setProperty("text","2027-02-28")
        evaluate(lookup("calendar-event-save"), "clicked()")
        QTest.qWait(50)
        evaluate(lookup("calendar-edit-0"), "clicked()")
        QTest.qWait(40)
        assert lookup("calendar-event-title").property("text") == "Planning"
        lookup("calendar-event-title").setProperty("text","Planning review")
        evaluate(lookup("calendar-event-save"), "clicked()")
        QTest.qWait(80)
    if page == 17:
        assert lookup("lyrics-source-section").isVisible()
        assert lookup("lyrics-scan-apps").isVisible()
        assert lookup("source-combo-mediaApp").isVisible()
        assert lookup("source-combo-lyricsApp").isVisible()
        evaluate(lookup("lyrics-mediaRule-enforce"), "clicked()")
        assert evaluate(editor, "draft.lyrics.mediaRule").toString() == "enforce"
        evaluate(lookup("lyrics-lyricsRule-enforce"), "clicked()")
        assert evaluate(editor, "draft.lyrics.lyricsRule").toString() == "enforce"
        evaluate(lookup("lyrics-mediaRule-priority"), "clicked()")
        evaluate(lookup("lyrics-lyricsRule-priority"), "clicked()")
        assert evaluate(editor, "draft.lyrics.mediaRule").toString() == "priority"
        assert evaluate(editor, "draft.lyrics.lyricsRule").toString() == "priority"
        assert lookup("lyrics-local-section").isVisible()
        assert lookup("lyrics-cache-limit").isVisible()
        evaluate(lookup("lyrics-prov-up-netease"), "clicked()")
        assert evaluate(editor, "draft.lyrics.providers[0]").toString() == "netease"
        evaluate(lookup("lyrics-prov-down-netease"), "clicked()")
        assert evaluate(editor, "draft.lyrics.providers[0]").toString() == "lrclib"
        evaluate(lookup("lyrics-empty-hide"), "clicked()")
        assert evaluate(editor, "draft.lyrics.emptyMode").toString() == "hide"
        evaluate(lookup("lyrics-empty-compact"), "clicked()")
        evaluate(lookup("lyrics-manualOnly"), "clicked()")
        assert evaluate(editor, "draft.lyrics.manualOnly").toBool() is True
        evaluate(lookup("lyrics-manualOnly"), "clicked()")
        evaluate(lookup("lyrics-underline-line"), "clicked()")
        assert evaluate(editor, "draft.lyrics.underlineMode").toString() == "line"
        evaluate(lookup("lyrics-underline-word"), "clicked()")
        # Verify Lyrics cache path display, disk persistence filtering, reload, and Clear cache UI
        cache_comp = QQmlComponent(engine)
        cache_comp.setData(
            b'import QtQuick\nimport "widgets/Media"\nQtObject {\n'
            b'  readonly property var store: LyricsStore\n'
            b'  function seed() {\n'
            b'    store._putCache("found-k", {status:"found",provider:"lrclib",providerLabel:"LRCLIB",syncedLyrics:"[00:01.00]Hello",plainLyrics:"",manual:false})\n'
            b'    store._putCache("empty-k", {status:"empty",message:"No lyrics found",provider:"",providerLabel:"",syncedLyrics:"",plainLyrics:"",manual:false})\n'
            b'  }\n'
            b'  function testReload() {\n'
            b'    store.loadCache()\n'
            b'    return [store.cacheCount, store.manualCount, store.sessionCount]\n'
            b'  }\n'
            b'  function testArgs() {\n'
            b'    return {\n'
            b'      autoFb: store.buildSearchArgs("Song","Art",120,{source:"lrclib",fallback:true,providers:["lrclib","netease"],disabledProviders:[]},"auto"),\n'
            b'      autoNoFb: store.buildSearchArgs("Song","Art",120,{source:"lrclib",fallback:false,providers:["lrclib","netease"],disabledProviders:[]},"auto"),\n'
            b'      autoCached: store.buildSearchArgs("Song","Art",120,{source:"cached",fallback:true,providers:["lrclib","netease"],disabledProviders:[]},"auto"),\n'
            b'      specific: store.buildSearchArgs("Song","Art",120,{source:"lrclib",fallback:true,providers:["lrclib","netease"],disabledProviders:[]},"netease"),\n'
            b'      fetchSingle: store.buildFetchArgs({title:"Song",artist:"Art",album:"",duration:120,providers:"kugou",fallback:false,allowPlain:true,cachedOnly:false})\n'
            b'    }\n'
            b'  }\n'
            b'  function testManualSwitchFinish() {\n'
            b'    store.activeJob = {inFlightKey:"prov:sw-k",cKey:"sw-c",bKey:"sw-k",title:"T",artist:"A",album:"",duration:120,providers:"kugou",fallback:false,allowPlain:true,cachedOnly:false,isManualSwitch:true,providerId:"kugou"}\n'
            b'    store._finishJob({ok:true,status:"empty",entry:null}, false)\n'
            b'    var emptyMsg = store.manualOverrides["sw-k"] ? store.manualOverrides["sw-k"].message : ""\n'
            b'    var emptyCount = store.manualCount\n'
            b'    store.activeJob = {inFlightKey:"prov:sw-k2",cKey:"sw-c2",bKey:"sw-k2",title:"T2",artist:"A2",album:"",duration:120,providers:"netease",fallback:false,allowPlain:true,cachedOnly:false,isManualSwitch:true,providerId:"netease"}\n'
            b'    store._finishJob({ok:true,status:"found",entry:{provider:"netease",providerLabel:"NetEase",syncedLyrics:"[00:01.00]Yo",plainLyrics:""}}, false)\n'
            b'    return {emptyMsg: emptyMsg, emptyCount: emptyCount, foundCount: store.manualCount, foundLabel: store.manualOverrides["sw-k2"].providerLabel}\n'
            b'  }\n'
            b'}\n',
            QUrl.fromLocalFile(str(root / "probe.qml"))
        )
        assert cache_comp.isReady(), cache_comp.errorString()
        lprobe = cache_comp.create()
        assert lprobe is not None
        lstore = lprobe.property("store")
        largs = evaluate(lprobe, "testArgs()").toVariant()
        assert "-Fallback" in largs["autoFb"] and "-CachedOnly" not in largs["autoFb"], largs["autoFb"]
        assert "-Fallback" not in largs["autoNoFb"] and largs["autoNoFb"][largs["autoNoFb"].index("-Providers") + 1] == "lrclib", largs["autoNoFb"]
        assert "-CachedOnly" not in largs["autoCached"], largs["autoCached"]
        assert largs["specific"][largs["specific"].index("-Providers") + 1] == "netease" and "-Fallback" not in largs["specific"] and "-CachedOnly" not in largs["specific"], largs["specific"]
        assert largs["fetchSingle"][largs["fetchSingle"].index("-Providers") + 1] == "kugou" and "-Fallback" not in largs["fetchSingle"], largs["fetchSingle"]
        sw_res = evaluate(lprobe, "testManualSwitchFinish()").toVariant()
        assert sw_res["emptyMsg"] == "No lyrics found on Kugou" and sw_res["emptyCount"] == 0, sw_res
        assert sw_res["foundCount"] == 1 and sw_res["foundLabel"] == "NetEase", sw_res
        lstore.clearCache()
        evaluate(lprobe, "seed()")
        QTest.qWait(30)
        assert "lyrics-cache.json" in lookup("lyrics-cache-path").property("text")
        lstore.adjust("track-a", 250)
        lstore.loadCache()
        assert evaluate(lstore, 'offsets["track-a"]').toInt() == 250
        assert evaluate(lstore, 'romanized({romanizedLyrics:"[00:01.00]reading"}, 1.1)').toString() == "reading"
        disk_payload = json.loads(store.data["lyrics-cache.json"])
        assert "found-k" in disk_payload["entries"] and "empty-k" not in disk_payload["entries"], disk_payload
        assert lstore.property("cacheCount") == 1 and lstore.property("cacheSizeBytes") > 0
        assert lookup("lyrics-clear-cache").property("enabled") is True
        if os.environ.get("SHELL_PREVIEWS"):
            sc_win = lookup("lyrics-clear-cache")
            flick = sc_win.parentItem()
            while flick and flick.property("contentHeight") is None:
                flick = flick.parentItem()
            if flick:
                old_cy = flick.property("contentY")
                flick.setProperty("contentY", max(0, (flick.property("contentHeight") or 0) - flick.height()))
                QTest.qWait(60)
                editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "page-17-cache.png"))
                flick.setProperty("contentY", old_cy or 0)
        # Round-trip reload ignores negative entries stored on disk
        store.data["lyrics-cache.json"] = json.dumps({
            "version": 1,
            "entries": {
                "r-ok": {"status": "found", "provider": "lrclib", "providerLabel": "LRCLIB", "syncedLyrics": "[00:01.00]Hi"},
                "r-miss": {"status": "empty", "message": "No lyrics found"}
            },
            "manual": {
                "r-man": {"status": "found", "provider": "netease", "providerLabel": "NetEase", "syncedLyrics": "[00:01.00]Man", "manual": True}
            }
        })
        counts = evaluate(lprobe, "testReload()").toVariant()
        assert counts == [1, 1, 2], counts
        evaluate(lookup("lyrics-clear-cache"), "clicked()")
        QTest.qWait(40)
        evaluate(lookup("confirm-accept"), "clicked()")
        QTest.qWait(40)
        assert lstore.property("cacheCount") == 0 and lstore.property("manualCount") == 0 and lstore.property("sessionCount") == 0
        assert json.loads(store.data["lyrics-cache.json"]) == {"version": 1, "entries": {}, "manual": {}}
        # Re-seed one entry briefly so page-17 preview shows non-zero path & clean state, then clear right after screenshot
        lprobe.deleteLater()
    if page == 15:
        # Capture Launcher File Search & Everything Diagnostics UI
        if os.environ.get("SHELL_PREVIEWS"):
            editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "launcher-diagnostics.png"))
    if page == 16:
        evaluate(lookup("dashboard-compact-tabs"),"clicked()")
        assert not evaluate(editor,"draft.dashboardCompactTabs").toBool()
        evaluate(lookup("show-dash-network"), "clicked()")
        assert not evaluate(editor,"draft.dashboardTabs.includes('network')").toBool()
        evaluate(lookup("show-dash-network"), "clicked()")
        evaluate(lookup("remove-dashboard-notes"), "clicked()")
        evaluate(lookup("add-dashboard-notes"), "clicked()")
        assert evaluate(editor, "draft.quickMenus.dashboard.join(',')").toString() == "wallpapers,tasks,notes"
        evaluate(lookup("add-dashboard-controlCenter"), "clicked()")
        assert evaluate(editor, "draft.quickMenus.dashboard.length").toInt() == 4
        evaluate(lookup("remove-dashboard-controlCenter"), "clicked()")
        evaluate(lookup("edit-dashboard-notes"), "clicked()")
        QTest.qWait(80)
        evaluate(lookup("dashboard-pick-icon-1"), "clicked()")
        evaluate(lookup("save-dashboard-launch"), "clicked()")
        QTest.qWait(80)
        assert evaluate(editor,"draft.dashboardShortcuts[0].icon").toString() == "\ue8b7"
        evaluate(lookup("new-dashboard-launch"), "clicked()")
        QTest.qWait(80)
        assert not lookup("save-dashboard-launch").isEnabled()
        lookup("dashboard-launch-name").setProperty("text","Terminal")
        lookup("dashboard-launch-command").setProperty("text","wt.exe")
        evaluate(lookup("dashboard-pick-icon-0"), "clicked()")
        if os.environ.get("SHELL_PREVIEWS"):
            editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dashboard-shortcut-editor.png"))
        evaluate(lookup("save-dashboard-launch"), "clicked()")
        QTest.qWait(80)
        assert evaluate(editor,"draft.dashboardShortcuts[1].command").toString() == "wt.exe"
        launch_id = evaluate(editor,"draft.quickMenus.dashboard[3]").toString()
        evaluate(lookup("remove-dashboard-"+launch_id),"clicked()")
        assert evaluate(editor,"draft.dashboardShortcuts.length").toInt() == 1
        evaluate(lookup("move-dash-tab-down-overview"), "clicked()")
        assert evaluate(editor, "draft.dashboardTabs[1]").toString() == "overview"
        evaluate(lookup("move-dash-tab-up-overview"), "clicked()")
        assert evaluate(editor, "draft.dashboardTabs[0]").toString() == "overview"
    if page == 13:
        # Verify About page parsed .github/FUNDING.yml live (Ko-fi + PayPal)
        kofi_btn = lookup("about-funding-open-0")
        paypal_btn = lookup("about-funding-open-1")
        assert "Ko-fi" in kofi_btn.property("label"), "About page must load Ko-fi from FUNDING.yml"
        assert "PayPal" in paypal_btn.property("label"), "About page must load PayPal from FUNDING.yml"
        # Verify cached contributors, star total, star CTA, and offline fallback
        about_view = lookup("about-community-card").parentItem()
        assert lookup("about-hero-star") is not None
        assert lookup("about-star-cta") is not None
        evaluate(about_view, """applyCommunity({
            ok: true, cached: true, offline: false, error: '',
            fetchedAt: Date.now(), starCount: 35, forkCount: 4,
            contributors: [
                { login: 'Dadangdut33', avatarUrl: '', contributions: 151, url: 'https://github.com/Dadangdut33' },
                { login: 'contributor2', avatarUrl: '', contributions: 12, url: 'https://github.com/contributor2' }
            ],
            stargazers: [
                { login: 'fan1', avatarUrl: '', url: 'https://github.com/fan1' },
                { login: 'fan2', avatarUrl: '', url: 'https://github.com/fan2' }
            ]
        })""")
        QTest.qWait(40)
        assert "35" in lookup("about-hero-star").property("label")
        assert lookup("about-contributor-0") is not None
        assert lookup("about-contributor-1") is not None
        assert about_view.findChild(QObject, "about-stargazers-section") is None
        # Drive the actual button and the one-argument Yasb.Process.finished contract.
        evaluate(lookup("about-community-refresh"), "clicked()")
        assert about_view.property("starCount") == 42
        assert evaluate(about_view, "contributors[0].contributions").toInt() == 12
        assert not about_view.property("communityCached")
        evaluate(about_view, "applyCommunity({ok:true, starCount:0, fetchedAt:Date.now(), contributors:[]})")
        assert "0 stars" in lookup("about-community-card").property("badge")
        # Offline fallback with cached data stays clean
        evaluate(about_view, "applyCommunity({ ok: false, offline: true, error: 'Offline test' })")
        QTest.qWait(30)
        assert lookup("about-community-status").isVisible()
        # Restore populated state for preview capture
        evaluate(about_view, """applyCommunity({
            ok: true, cached: true, offline: false, error: '',
            fetchedAt: Date.now(), starCount: 35, forkCount: 4,
            contributors: [
                { login: 'Dadangdut33', avatarUrl: '', contributions: 151, url: 'https://github.com/Dadangdut33' },
                { login: 'contributor2', avatarUrl: '', contributions: 12, url: 'https://github.com/contributor2' }
            ]
        })""")
        QTest.qWait(30)
    image = editor.grabWindow()
    assert not image.isNull()
    if os.environ.get("SHELL_PREVIEWS"):
        image.save(str(Path(os.environ["SHELL_PREVIEWS"]) / f"page-{page}.png"))

# Reset the preview-only desktop tile so clean-state checks start clean
evaluate(editor, "draft.desktop = []; delete subject.draft.launcher; delete subject.draft.quickMenus; delete subject.draft.dashboardShortcuts; delete subject.draft.lyrics; delete subject.draft.colorfulWidgets; delete subject.draft.networkHistory; delete subject.draft.screenTime; delete subject.draft.dashboardTabs; delete subject.draft.dashboardCompactTabs; delete subject.draft.fileShelf")
editor.refresh()
QTest.qWait(60)
# Keep the entire sidebar reachable when moving pages between groups.
nav_groups = evaluate(editor, "catalog.navGroups").toVariant()
assert sorted(i for group in nav_groups for i in group["items"]) == list(range(page_count))
assert lookup("nav-group-integrations").isVisible()
assert lookup("nav-group-features").isVisible()
evaluate(lookup("settings-search"), "text = 'external integrations'; subject.textEdited()")
QTest.qWait(50)
assert set(evaluate(editor, "catalog.matches").toVariant()) == {17, 24, 25, 27}
assert set(evaluate(editor, "searchResults.map(r => r.page)").toVariant()) == {17, 24, 25, 27}
# A dedicated right-click action must work even with another page's search open.
for widget_id, page_id in (("Performance", 27), ("Cpu", 27), ("GitHub", 25), ("AiUsage", 24), ("Lyrics", 17), ("BrutTheme", 4), ("BrutClock", 18),
                           ("Network", 19), ("Volume", 11), ("VolumeBrightness", 11), ("ActiveKeys", 11)):
    link_menu = create("shell/BrutMenu/components/BrutBarMenu.qml", bar=bar, position=QPoint(40, 56),
                       area=QRect(0, 0, 1280, 720), selfManaged=False, targetWidget=widget_id)
    link_item = link_menu.findChild(QObject, "widget-ctx-dedicated")
    assert link_item is not None and evaluate(link_item, "entryData.page").toInt() == page_id
    if widget_id in ("GitHub", "AiUsage", "BrutTheme"):
        evaluate(link_item, "triggered()")
        QTest.qWait(60)
        assert editor.property("page") == page_id and not editor.property("showingSearch")
        if widget_id == "GitHub":
            group = lookup("nav-group-integrations")
            sidebar = lookup("settings-sidebar")
            top = group.mapToItem(sidebar, QPointF(0, 0)).y()
            assert top >= 0 and top + group.height() <= sidebar.height()
    link_menu.close()
    link_menu.deleteLater()
# Exercise Settings right-pane search results and jump to Matugen sub-tab
search_box = lookup("settings-search")
search_box.setProperty("text", "matugen")
evaluate(search_box, "textEdited()")
QTest.qWait(60)
assert lookup("settings-search-results").isVisible()
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "settings-search.png"))
evaluate(lookup("search-result-0"), "clicked()")
QTest.qWait(80)
assert editor.property("page") == 4
evaluate(lookup("settings-search"), "text = ''; subject.textEdited()")
QTest.qWait(40)
editor.setProperty("page", 0)
QTest.qWait(40)
assert not evaluate(editor, "hasChanges").toBool()
# Provider previews only affect this page until the draft is applied.
editor.showSettingsPage(27)
QTest.qWait(80)
hardware_page = lookup("system-monitor-page")
assert hardware_page.property("provider") == "auto"
for i, name in enumerate(["LibreHardwareMonitor", "OpenHardwareMonitor", "off", "auto"], 1):
    evaluate(lookup("monitor-provider"), f"activated({i % 4})")
    QTest.qWait(20)
    assert hardware_page.property("provider") == name
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "monitor-integration.png"))
assert not editor.property("hasChanges")
# All snapshots remain accessible, including records beyond both old cutoffs.
editor.setProperty("page", 5)
QTest.qWait(80)
updates = lookup("updates-page")
updates_svc = updates.property("svc")
updates_svc.setProperty("version", "1.0.0")
updates_svc.setProperty("nativeInstall", True)
evaluate(updates, 'checked({ok:true,revision:"v1.1",notes:"### Changes\\n- Faster updates"})')
assert lookup("updates-release-notes").property("text") == "Changes\n• Faster updates"
assert lookup("updates-install-btn").property("enabled")
evaluate(lookup("updates-install-btn"), "clicked()")
QTest.qWait(60)
assert lookup("settings-confirm").isVisible()
evaluate(lookup("confirm-cancel"), "clicked()")
# Selecting a different tab never turns a Stable installation into Nightly.
evaluate(updates, 'selectChannel("nightly")')
evaluate(updates, 'selectChannel("release")')
evaluate(updates, 'checked({ok:true,revision:"v0.9.0"})')
assert not updates.property("canInstall")
inspector = updates.property("inspector")
worker = updates.property("worker")
evaluate(inspector, 'data = {ok:true,channel:"nightly",source:"Nightly (abcdef1)",commit:"abcdef123456",shellVersion:"1.0.0"}')
evaluate(inspector, "finished(0)")
assert updates.property("channel") == "nightly"
evaluate(updates, 'selectChannel("release")')
assert not updates.property("canInstall")
evaluate(updates, 'checked({ok:true,revision:"v1.0.0-beta"})')
assert updates.property("failed") and not updates.property("canInstall")
evaluate(updates, 'checked({ok:true,revision:"v1.0.0"})')
assert "Switch to Stable v1.0.0" in lookup("updates-install-btn").property("label")
evaluate(lookup("updates-install-btn"), "clicked()")
assert "Nightly-only" in lookup("settings-confirm").property("body")
evaluate(lookup("confirm-cancel"), "clicked()")
assert not worker.property("command")
evaluate(updates, 'checked({ok:true,revision:"v0.9.0"})')
assert "downgrades" in updates.property("message")
assert "abcdef1" in updates.property("message")
if os.environ.get("SHELL_PREVIEWS"):
    QTest.qWait(120)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "updates-switch.png"))
evaluate(lookup("updates-install-btn"), "clicked()")
assert updates.property("message") in lookup("settings-confirm").property("body")
if os.environ.get("SHELL_PREVIEWS"):
    QTest.qWait(160)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "updates-confirm.png"))
evaluate(lookup("confirm-accept"), "clicked()")
assert evaluate(worker, 'command.slice(-8).join(" ")').toString() == (
    "-Action update -Channel release -Repo Dadangdut33/yasbrutalist -Revision v0.9.0")
# Verify running update survives switching away from Updates page and streams live step + percentage.
worker.setProperty("running", True)
worker.received.emit(json.dumps({"progress": True, "percent": 42, "step": "Downloading update package…", "detail": "1.70 / 4.00 MB"}))
QTest.qWait(40)
ubanner = lookup("updates-loading-banner")
assert ubanner.isVisible() and ubanner.property("progress") == 42
assert "Downloading update package" in ubanner.property("title")
editor.setProperty("page", 0)
QTest.qWait(60)
# Progress updates received while on another page must stay live when returning to Updates.
worker.received.emit(json.dumps({"progress": True, "percent": 78, "step": "Staging shell files…", "detail": "Processed 240 of 310 files"}))
editor.setProperty("page", 5)
QTest.qWait(60)
updates = lookup("updates-page")
ubanner = lookup("updates-loading-banner")
assert updates.property("busy") is True
assert ubanner.isVisible() and ubanner.property("progress") == 78
assert "Staging shell files" in ubanner.property("title")
worker.received.emit(json.dumps({"ok": True, "updatedFiles": 0, "message": "Already up to date."}))
worker.setProperty("running", False)
worker.finished.emit(0)
QTest.qWait(40)
assert updates.property("busy") is False
assert updates.property("message") == "Already up to date."
updates_svc.setProperty("installedNightly", False)
updates_svc.setProperty("installedCommit", "")
evaluate(lookup("open-backups"), "clicked()")
QTest.qWait(80)
assert editor.property("page") == 26
backups = lookup("backups-page")
bworker = backups.property("worker")
snapshots = [{"name": f"snapshot-{i}", "date": "2027-01-01 16:01:30", "issue": "", "kind": "addon",
              "hasShell": True, "hasSettings": True, "hasConfig": True, "isZip": True, "fileCount": 259}
             for i in range(27)]
backups.complete({"ok": True, "backups": snapshots, "hasYasbc": True, "nativeInstall": False})
assert backups.property("pageCount") == 5
for _ in range(4):
    evaluate(lookup("backups-next"), "clicked()")
assert not lookup("backups-next").property("enabled")
assert evaluate(backups, "visibleRows[2].name").toString() == "snapshot-26"
evaluate(lookup("restore-settings-2"), "clicked()")
assert lookup("settings-confirm").isVisible()
evaluate(lookup("confirm-accept"), "clicked()")
assert backups.property("action") == "readSettings"
assert evaluate(bworker, "command[subject.command.length-1]").toString() == "snapshot-26"
# Verify running backup task survives navigating away from Backups and returning.
bworker.setProperty("running", True)
bworker.received.emit(json.dumps({"progress": True, "percent": 64, "step": "Copying & verifying backup files…", "detail": "Backed up 220 of 350 files"}))
editor.setProperty("page", 0)
QTest.qWait(60)
editor.setProperty("page", 26)
QTest.qWait(60)
backups = lookup("backups-page")
bbanner = lookup("backups-loading-banner")
assert backups.property("busy") is True
assert bbanner.isVisible() and bbanner.property("progress") == 64
assert "Copying & verifying" in bbanner.property("title")
bworker.setProperty("running", False)
before_restore = store.data[path]
backups.complete({"ok": True, "configText": "invalid"})
assert backups.property("failed") and store.data[path] == before_restore
# A valid settings-only restore uses the editor's save and backup checks. Emulate
# a native addon replacing the config, then recover the separate copy.
header, body = before_restore.split("\n", 1)
restored_settings = header[:-1] + ',"screenRecovery":false}\n' + body
backups.complete({"ok": True, "configText": restored_settings})
assert store.data[path] == restored_settings == store.data["settings.yaml"]
assert store.data[path + ".bak"] == before_restore
store.data[path] = before_restore
evaluate(editor, "reloadFile()")
# Native installs present release notes and a single cancellable restore timer.
def recovery_prompt():
    host.checkRecovery()
    deadline = time.monotonic() + 3
    window = None
    while not window and time.monotonic() < deadline:
        QTest.qWait(20)
        window = next((w for w in app.topLevelWindows() if w.objectName() == "onboarding-window" and w.isVisible()), None)
    assert window and window.property("tab") == 1
    assert lookup("changelog-release-0", window)
    banner = lookup("saved-settings-prompt", window)
    assert banner.property("seconds") == 30
    return window, banner

store.data[path] = config
evaluate(editor, "reloadFile()")
recovery, banner = recovery_prompt()
evaluate(lookup("restore-cancel", recovery), "clicked()")
assert store.data[path] == config and store.data["settings.yaml"] == restored_settings
assert store.data.get("restore-dismissed.txt")
recovery.close()
QTest.qWait(40)
store.data.pop("restore-dismissed.txt")
recovery, banner = recovery_prompt()
banner.setProperty("seconds", 1)
deadline = time.monotonic() + 3
while store.data[path] != restored_settings and time.monotonic() < deadline:
    QTest.qWait(20)
assert store.data[path] == restored_settings and store.data[path + ".bak"] == config
recovery.close()
QTest.qWait(40)
store.data[path] = before_restore
evaluate(editor, "reloadFile()")
assert lookup("recover-settings").property("enabled")
evaluate(lookup("recover-settings"), "clicked()")
evaluate(lookup("confirm-accept"), "clicked()")
assert store.data[path] == restored_settings
backups.importSettings(before_restore)
assert store.data[path] == before_restore and not editor.property("hasChanges")
editor.setProperty("page", 0)
QTest.qWait(60)
assert not lookup("apply").property("enabled")
assert not lookup("cancel-changes").property("enabled")
assert lookup("custom-titlebar").isVisible()
assert lookup("win-minimize").isVisible() and lookup("win-maximize").isVisible() and lookup("win-close").isVisible()


def scroll_to(name):
    item = lookup(name)
    scr = lookup("settings-scroll")
    top = item.mapToItem(scr.property("contentItem"), QPoint(0, 0)).y()
    scr.setProperty("contentY", max(0, top - 160))
    QTest.qWait(60)
    return item

def hit(name, fraction=0.5):
    item = lookup(name)
    assert item and item.isVisible(), name
    point = item.mapToScene(QPoint(round(item.width()*fraction), round(item.height()/2)))
    click(round(point.x()), round(point.y()))


def click(x, y):
    QTest.mouseClick(editor, Qt.LeftButton, Qt.NoModifier, QPoint(x, y))
    QTest.qWait(50)


def visible_toast_windows():
    return {w.objectName(): w for w in app.topLevelWindows()
            if w.objectName().startswith("yasbrutalist-toasts") and w.isVisible()}


# A second Qt screen changes the coordinate system of the single-screen drag
# fixtures below. Run the multi-monitor delivery check in its own Qt process.
if dual_toasts:
    host.clearAllToasts()
    QTest.qWait(320)
    evaluate(editor, 'draft.notifications = {screen: "all", hideOnFullscreen: true}')
    editor.refresh()
    host.pushToastRaw("Test", "Both screens", "Before fullscreen")
    QTest.qWait(100)
    previous = visible_toast_windows()
    assert len(previous) == 2, previous
    host.coverScreen(True)
    QTest.qWait(40)
    other = "yasbrutalist-toasts-1"
    assert visible_toast_windows() == {other: previous[other]}
    host.pushToastRaw("Test", "Secondary only", "Keep the original window")
    QTest.qWait(50)
    assert visible_toast_windows() == {other: previous[other]}
    host.coverSecondary()
    QTest.qWait(50)
    first = "yasbrutalist-toasts"
    assert visible_toast_windows() == {first: previous[first]}
    assert min(w.x() for w in previous.values()) < 0
    assert host.property("toastStack").property("toastCount") == 2
    host.coverAllScreens()
    QTest.qWait(50)
    assert not visible_toast_windows()
    assert host.property("toastStack").property("toastCount") == 0
    host.coverScreen(True)
    evaluate(editor, 'draft.notifications.screen = "primary"')
    editor.refresh()
    host.pushToastRaw("Test", "Primary only", "Do not redirect to a different screen")
    QTest.qWait(50)
    assert not visible_toast_windows()
    assert not errors, errors
    # A bar on the negative-coordinate display must only move that display's OSD.
    host.coverScreen(False)
    secondary = next(screen for screen in app.screens() if screen.geometry().x() < 0)
    bounds = secondary.geometry()
    context.setProperty("screenName", secondary.name())
    native_bar = QQuickWindow()
    native_bar.setScreen(secondary)
    native_bar.setGeometry(bounds.x(), bounds.y() + 6, bounds.width(), 48)
    bar.setParentItem(native_bar.contentItem())
    native_bar.show()
    evaluate(host, 'setOsdConfig({screen:"all", position:"top-left", afterBars:true, offset:12})')
    evaluate(host, 'ensureOsd().trigger("volume", "Volume", 50, "", "", "")')
    deadline = time.monotonic() + 2
    while time.monotonic() < deadline:
        meters = {w.screen().name(): w for w in app.topLevelWindows()
                  if w.objectName().startswith("yasbrutalist-osd") and w.isVisible()}
        if len(meters) == 2:
            break
        QTest.qWait(10)
    assert len(meters) == 2
    assert meters["Main"].y() == 12
    left_meter = meters[secondary.name()]
    assert left_meter.x() == bounds.x() + 12
    assert left_meter.y() == bounds.y() + 54 + 12, left_meter.geometry()
    host.coverAllScreens()
    assert left_meter.y() == bounds.y() + 12
    host.coverScreen(False)
    evaluate(host, "ensureOsd().hideAll()")
    evaluate(host, 'openHotzonePopup("controlCenter", "right", {}, "Left")')
    drawer = next(w for w in app.topLevelWindows() if w.objectName() == "quick-overlay-drawer" and w.isVisible())
    find_w(drawer.contentItem(), "drawer-cc-power").clicked.emit()
    power = next(w for w in app.topLevelWindows() if w.objectName() == "power-menu-overlay" and w.isVisible())
    assert power.geometry() == bounds, power.geometry()
    evaluate(power, 'dismiss("")')
    assert not errors, errors
    print("Dual-screen toast test passed", flush=True)
    temp.cleanup()
    os._exit(0)


# Create a widget and interact with its normal desktop window directly.
evaluate(editor, "draft.desktop = []")
evaluate(editor, "launchDesktop(-1, 'Clock')")
QTest.qWait(70)
def desktop_window(title):
    return next(w for w in app.topLevelWindows() if w.title() == title and w.isVisible())

dialog = desktop_window("Add desktop widget")
evaluate(dialog, "update('x',30)")
evaluate(dialog, "update('y',40)")
evaluate(dialog, "commit(false)")
QTest.qWait(70)
# Auto-show desktop grid on drag, non-overlapping interactive HUD with size controls, then auto-hide / dismiss.
grid_overlay = next(w for w in app.topLevelWindows() if w.title() == "Desktop grid")
assert grid_overlay.flags() & Qt.WindowTransparentForInput
assert not grid_overlay.property("shown")
assert not any(w.title() == "Desktop grid controls" and w.isVisible() for w in app.topLevelWindows())
tile = desktop_window("Desktop widget · Clock")
assert tile.x() == 30 and tile.y() == 40
assert not tile.flags() & Qt.WindowTransparentForInput
QTest.mousePress(tile, Qt.LeftButton, Qt.NoModifier, QPoint(60, 70))
QTest.mouseMove(tile, QPoint(130, 110))
QTest.qWait(80)
# Grid must automatically appear while dragging without canceling the pointer grab!
assert grid_overlay.property("shown")
QTest.mouseRelease(tile, Qt.LeftButton, Qt.NoModifier, QPoint(60, 70))
QTest.qWait(90)
assert evaluate(editor, "draft.desktop[0].x").toInt() == 100
tile = desktop_window("Desktop widget · Clock")
assert tile.x() == 100 and tile.y() == 80
# On drop, interactive HUD appears at the exact safe-inset coordinates clear of the 54px top bar!
hud = desktop_window("Desktop grid controls")
assert not (hud.flags() & Qt.WindowTransparentForInput)
top_inset = 54  # starter bar: 48px thickness + 6px gap
assert hud.y() >= hud.screen().virtualGeometry().y() + top_inset + 16, hud.y()
if os.environ.get("SHELL_PREVIEWS"):
    hud.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "grid-hud.png"))
# Click + and - buttons directly on the HUD beside the grid indicator
inc_btn = hud.findChild(QObject, "grid-hud-inc")
dec_btn = hud.findChild(QObject, "grid-hud-dec")
close_btn = hud.findChild(QObject, "grid-hud-close")
QTest.mouseClick(hud, Qt.LeftButton, Qt.NoModifier, inc_btn.mapToScene(QPoint(13, 13)).toPoint())
QTest.qWait(70)
assert evaluate(editor, "draft.desktopGrid.size").toInt() == 48
QTest.mouseClick(hud, Qt.LeftButton, Qt.NoModifier, dec_btn.mapToScene(QPoint(13, 13)).toPoint())
QTest.qWait(70)
assert evaluate(editor, "draft.desktopGrid.size").toInt() == 32
QTest.mouseClick(hud, Qt.LeftButton, Qt.NoModifier, close_btn.mapToScene(QPoint(13, 13)).toPoint())
QTest.qWait(70)
assert not grid_overlay.property("shown")
assert not any(w.title() == "Desktop grid controls" and w.isVisible() for w in app.topLevelWindows())

tile = desktop_window("Desktop widget · Clock")
QTest.mousePress(tile, Qt.LeftButton, Qt.NoModifier, QPoint(265, 118))
QTest.mouseMove(tile, QPoint(295, 130))
QTest.mouseRelease(tile, Qt.LeftButton, Qt.NoModifier, QPoint(295, 130))
QTest.qWait(70)
assert evaluate(editor, "draft.desktop[0].size").toInt() > 100

# Desktop grid snap toggle + 1x1 px support + preset 64 px + snapped drag + clean dismiss
editor.requestActivate()
editor.setProperty("page", 2)
QTest.qWait(80)
hit("desktop-subtab-2")
QTest.qWait(70)
hit("toggle-desktop-grid")
QTest.qWait(90)
hit("grid-preset-1")
QTest.qWait(60)
assert evaluate(editor, "draft.desktopGrid.size").toInt() == 1
hit("grid-preset-64")
QTest.qWait(60)
assert evaluate(editor, "draft.desktopGrid.size").toInt() == 64
tile = desktop_window("Desktop widget · Clock")
QTest.mousePress(tile, Qt.LeftButton, Qt.NoModifier, QPoint(60, 60))
QTest.mouseMove(tile, QPoint(110, 95))
QTest.mouseRelease(tile, Qt.LeftButton, Qt.NoModifier, QPoint(60, 60))
QTest.qWait(80)
snapped_x = evaluate(editor, "draft.desktop[0].x").toInt()
snapped_y = evaluate(editor, "draft.desktop[0].y").toInt()
assert snapped_x % 64 == 0 and snapped_y % 64 == 0, (snapped_x, snapped_y)
editor.requestActivate()
hit("toggle-desktop-grid")
host.dismissGrid()
QTest.qWait(80)
assert not grid_overlay.property("shown")
assert not any(w.title() == "Desktop grid controls" and w.isVisible() for w in app.topLevelWindows())
hit("desktop-subtab-0")
QTest.qWait(70)

# Reproduce a custom dark foreground on dark widget backgrounds in both previews.
before_preview = evaluate(editor, "draft.desktop").toVariant()
previews = [dict(kind=k, screen="primary", x=15 + i * 140, y=100 + i * 140,
                 size=100, fill=fill, foreground="#101010") for i, (k, fill) in enumerate(
                     (("GitHub", "#181b23"), ("Weather", "#004965"), ("Gallery", "#181b23")))]
evaluate(editor, f"setValue(subject.draft, 'desktop', {json.dumps(previews)})")
QTest.qWait(60)
for i in range(3):
    for style in ("map", "list"):
        assert lookup(f"desktop-{style}-icon-{i}").property("color").name() == "#ffffff"
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "desktop-contrast.png"))
evaluate(editor, f"setValue(subject.draft, 'desktop', {json.dumps(before_preview)})")
hit("desktop-mon-add-0")
assert lookup("desktop-quick-Clock")
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "desktop-quick-add.png"))
hit("desktop-quick-next")
assert lookup("desktop-quick-GitHub")
hit("desktop-quick-back")
lookup("desktop-quick-search").setProperty("text", "Gallery")
hit("desktop-quick-Gallery")
photo_dialog = desktop_window("Add desktop widget")
assert evaluate(photo_dialog, "draft.screen").toString() == "primary"
assert lookup("photo-buttons-always", photo_dialog).isVisible()
evaluate(lookup("desktop-click-through", photo_dialog), "clicked()")
evaluate(lookup("desktop-click-through-controls", photo_dialog), "clicked()")
evaluate(lookup("photo-buttons-hover", photo_dialog), "clicked()")
assert evaluate(photo_dialog, "draft.photoButtons").toString() == "hover"
photo_dialog.close()
QTest.qWait(50)
hit("desktop-mon-add-0")
hit("desktop-quick-browse")
gallery_search = lookup("desktop-search")
gallery_search.setProperty("text", "github")
assert lookup("desktop-gallery-add-GitHub").isVisible()
hit("desktop-gallery-add-GitHub")
board_dialog = desktop_window("Add desktop widget")
board_grid = lookup("github-tile-calendar", board_dialog)
board_head = lookup("github-tile-header", board_dialog)
board_foot = lookup("github-tile-footer", board_dialog)
for layout in ("heatmap", "compact"):
    evaluate(lookup("desktop-github-style-" + layout, board_dialog), "clicked()")
    QTest.qWait(50)
    assert board_grid.property("showMonths")
    assert board_grid.mapToItem(board_head, QPointF(0, 0)).y() > board_head.height()
    assert board_grid.mapToItem(board_foot, QPointF(0, board_grid.height())).y() < 0
    assert all(c.y() >= 0 and c.y() + c.height() <= board_grid.height() + 1 for c in board_grid.childItems())
    if os.environ.get("SHELL_PREVIEWS"):
        board_dialog.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / ("desktop-github-" + layout + ".png")))
for field in ("showMonths", "showTotal", "showBest", "showStars", "showProfile", "showStreak", "showToday"):
    evaluate(lookup("desktop-github-" + field, board_dialog), "clicked()")
assert not board_grid.property("showMonths") and not board_head.isVisible() and not board_foot.isVisible()
board_dialog.close()
QTest.qWait(50)
assert not find_w(editor.contentItem(), "desktop-gallery-add-Clock")
gallery_search.setProperty("text", "")
hit("desktop-category-Time")
assert lookup("desktop-gallery-add-Clock").isVisible()
hit("desktop-category-Usage")
for kind in ("NetworkHistory", "ScreenTime"):
    hit("desktop-gallery-add-" + kind)
    usage_dialog = desktop_window("Add desktop widget")
    evaluate(lookup("desktop-history-30", usage_dialog), "clicked()")
    QTest.qWait(50)
    assert evaluate(usage_dialog, "draft.historyDays").toInt() == 30
    if os.environ.get("SHELL_PREVIEWS"):
        usage_dialog.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / (kind + "-desktop.png")))
    evaluate(usage_dialog, "commit(false)")
    QTest.qWait(60)
    evaluate(editor, "launchDesktop(1)")
    title = "Edit " + ("Network usage" if kind == "NetworkHistory" else "Screen time")
    usage_dialog = desktop_window(title)
    assert lookup("desktop-editor-heading", usage_dialog).property("text") == title
    usage_dialog.close()
    evaluate(host, "removeDesktopForTest(1)")
    QTest.qWait(50)
hit("desktop-category-All")
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "desktop-catalog.png"))
hit("desktop-subtab-0")

# Inline notes persist across a config reload, with Escape to discard changes.
evaluate(editor, "launchDesktop(-1, 'Note')")
evaluate(desktop_window("Add desktop widget"), "commit(false)")
QTest.qWait(70)
note = desktop_window("Desktop widget · Note")
assert not note.flags() & Qt.WindowDoesNotAcceptFocus
QTest.mouseClick(note, Qt.LeftButton, Qt.NoModifier, QPoint(50, 70))
note_input = lookup("desktop-note-input", note)
note_input.setProperty("text", "First line\n東京")
QTest.keyClick(note, Qt.Key_Return, Qt.ControlModifier)
assert evaluate(editor, "draft.desktop[1].text").toString() == "First line\n東京"
QTest.mouseClick(note, Qt.LeftButton, Qt.NoModifier, QPoint(50, 70))
lookup("desktop-note-input", note).setProperty("text", "discard")
QTest.keyClick(note, Qt.Key_Escape)
assert evaluate(note, "spec.text").toString() == "First line\n東京"
# The note stays locked. Only the text area accepts input when explicitly enabled.
evaluate(editor, "launchDesktop(1)")
note_dialog = desktop_window("Edit Note")
evaluate(lookup("desktop-click-through", note_dialog), "clicked()")
evaluate(lookup("desktop-click-through-controls", note_dialog), "clicked()")
evaluate(note_dialog, "commit(false)")
QTest.qWait(80)
note = desktop_window("Desktop widget · Note")
assert note.flags() & Qt.WindowTransparentForInput
note_zone = desktop_window("Desktop controls · Note")
assert note_zone.width() < note.width() and note_zone.height() < note.height()
assert not note_zone.flags() & (Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput)
QTest.mouseClick(note_zone, Qt.LeftButton, Qt.NoModifier, QPoint(30, 25))
lookup("desktop-note-input", note_zone).setProperty("text", "Locked note")
QTest.keyClick(note_zone, Qt.Key_Return, Qt.ControlModifier)
QTest.qWait(80)
assert evaluate(editor, "draft.desktop[1].text").toString() == "Locked note"
assert evaluate(editor, "draft.desktop[1].clickThrough && subject.draft.desktop[1].interactiveControls").toBool()
note_zone = desktop_window("Desktop controls · Note")
QTest.mouseClick(note_zone, Qt.LeftButton, Qt.NoModifier, QPoint(30, 25))
lookup("desktop-note-input", note_zone).setProperty("text", "cancel this")
QTest.keyClick(note_zone, Qt.Key_Escape)
assert not find_w(note_zone.contentItem(), "desktop-note-input")
assert evaluate(editor, "draft.desktop[1].text").toString() == "Locked note"
evaluate(host, "removeDesktopForTest(1)")
QTest.qWait(50)

# The desktop dashboard stays open, accepts real tab clicks and remembers its initial page.
evaluate(editor, "launchDesktop(-1, 'Dashboard')")
QTest.qWait(120)
dd_dialog = desktop_window("Add desktop widget")
evaluate(lookup("desktop-dashboard-start",dd_dialog),"activated(1)")
assert evaluate(dd_dialog,"draft.startTab").toString() == "media"
assert lookup("desktop-dashboard-compact",dd_dialog).property("checked")
evaluate(lookup("desktop-dashboard-compact",dd_dialog),"clicked()")
QTest.qWait(250)
assert lookup("dash-tab-network", dd_dialog).width() > 45
evaluate(lookup("desktop-dashboard-compact",dd_dialog),"clicked()")
evaluate(dd_dialog, "commit(false)")
QTest.qWait(260)
desktop_dash = desktop_window("Desktop widget · Dashboard")
dd_panel = lookup("desktop-dashboard",desktop_dash)
assert dd_panel.property("currentTab") == 1
assert desktop_dash.flags() & Qt.WindowStaysOnBottomHint
dd_size = desktop_dash.size()
for tab_id, tab in [("overview",0), ("perf",2), ("weather",3), ("wellbeing",5), ("network",6), ("files",7), ("overview",0)]:
    btn = lookup("dash-tab-"+tab_id,desktop_dash)
    assert btn.width() < 45
    QTest.mouseClick(desktop_dash, Qt.LeftButton, Qt.NoModifier, btn.mapToScene(QPointF(12,16)).toPoint())
    QTest.qWait(260)
    assert dd_panel.property("currentTab") == tab and btn.width() > 45, tab_id
    assert desktop_dash.size() == dd_size
if os.environ.get("SHELL_PREVIEWS"):
    desktop_dash.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "desktop-dashboard.png"))
editor.requestActivate()
scroll_to("desktop-remove-1")
hit("desktop-remove-1")
QTest.qWait(60)
hit("confirm-accept")
QTest.qWait(90)
assert evaluate(editor,"draft.desktop.length").toInt() == 1

# Desktop Weather, Gallery, and Collage Book widgets creation, render previews, and cleanup
evaluate(editor, "launchDesktop(-1, 'Weather')")
QTest.qWait(70)
w_dialog = desktop_window("Add desktop widget")
evaluate(w_dialog, "update('x', 360)")
evaluate(w_dialog, "update('y', 64)")
evaluate(w_dialog, "commit(false)")
QTest.qWait(80)
w_tile = desktop_window("Desktop widget · Weather")
assert w_tile.isVisible()
if os.environ.get("SHELL_PREVIEWS"):
    w_tile.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "desktop-weather.png"))
# The canvas is a separate draft. Drawing, moving and resizing affect only the draft.
evaluate(editor, "launchDesktop(-1, 'Gallery')")
QTest.qWait(100)
gdlg = next(w for w in app.topLevelWindows() if w.title()=="Add desktop widget" and w.isVisible())
evaluate(gdlg, f'addPhotos(["{wp_a}", "{wp_b}"])')
# Verify long-range Auto change slider (1h = step index 12, 10s = step index 2, Off = 0) + Random delay slider
evaluate(lookup("desktop-media-interval",gdlg),"value=12; subject.moved()")
assert evaluate(gdlg,"draft.interval").toInt()==3600
evaluate(lookup("desktop-media-interval",gdlg),"value=2; subject.moved()")
assert evaluate(gdlg,"draft.interval").toInt()==10
evaluate(lookup("desktop-media-random-interval",gdlg),"clicked()")
evaluate(lookup("desktop-media-min-interval",gdlg),"value=3; subject.moved()")
assert evaluate(gdlg,"draft.minInterval").toInt()==4
evaluate(lookup("desktop-media-interval",gdlg),"value=0; subject.moved()")
assert evaluate(gdlg,"draft.interval").toInt()==0
evaluate(lookup("gallery-canvas", gdlg), "clicked()")
QTest.qWait(140)
cw=next(w for w in app.topLevelWindows() if w.title()=="Gallery canvas" and w.isVisible())
board=lookup("canvas-board",cw)
def canvas_drag(ax,ay,bx,by):
    start = board.mapToScene(QPointF(board.width()*ax,board.height()*ay)).toPoint()
    end = board.mapToScene(QPointF(board.width()*bx,board.height()*by)).toPoint()
    QTest.mousePress(cw,Qt.LeftButton,Qt.NoModifier,start)
    QTest.mouseMove(cw,end)
    QTest.mouseRelease(cw,Qt.LeftButton,Qt.NoModifier,end)
    QTest.qWait(60)
evaluate(lookup("canvas-draw",cw),"clicked()")
canvas_drag(.25,.25,.65,.65)
assert evaluate(cw,"boxes.length").toInt()==4
canvas_drag(.35,.35,.45,.4)
assert evaluate(cw,"current.x").toInt()==350
canvas_drag(.75,.70,.85,.75)
assert evaluate(cw,"current.w").toInt()==500
evaluate(lookup("canvas-undo",cw),"clicked()")
assert evaluate(cw,"current.w").toInt()==400
evaluate(lookup("canvas-right",cw),"clicked()")
assert evaluate(cw,"current.rotation").toInt()==90
canvas_drag(.5,.5,.45,.45)
assert evaluate(cw,"current.rotation").toInt()==90
index_field=lookup("canvas-index",cw)
index_field.forceActiveFocus()
index_field.setProperty("text","2")
QTest.keyClick(cw,Qt.Key_Return)
QTest.qWait(80)
assert evaluate(cw,"boxes[1].rotation").toInt()==90
assert lookup("canvas-image-1",cw).property("rotation")==90
evaluate(lookup("canvas-rotation",cw),"value = -30; subject.moved()")
assert evaluate(cw,"boxes[1].rotation").toInt()==-30
cw.stack(2)
lookup("canvas-width",cw).setProperty("text","540")
QTest.qWait(120)
if os.environ.get("SHELL_PREVIEWS"):
    cw.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"])/"gallery-canvas.png"))
evaluate(lookup("canvas-apply",cw),"clicked()")
QTest.qWait(80)
assert evaluate(gdlg,"draft.frames.length").toInt()==4 and evaluate(gdlg,"draft.canvasWidth").toInt()==540
assert lookup("canvas-photo-3",gdlg)
gdlg.close()
QTest.qWait(80)

# Gallery + Collage Book desktop widget test
evaluate(editor, "launchDesktop(-1, 'Collage')")
QTest.qWait(70)
c_dialog = desktop_window("Add desktop widget")
evaluate(c_dialog, f'addPhotos(["{wp_a}", "{wp_b}"])')
toggle_bg = c_dialog.findChild(QObject, "collage-frameless")
assert toggle_bg and not toggle_bg.property("checked")
QTest.mouseClick(c_dialog, Qt.LeftButton, Qt.NoModifier, toggle_bg.mapToScene(QPoint(20, 12)).toPoint())
assert evaluate(c_dialog, "draft.frameless").toBool()
if os.environ.get("SHELL_PREVIEWS"):
    QTest.qWait(80)
    c_dialog.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "collage-editor.png"))
evaluate(lookup("collage-preset-custom", c_dialog), "clicked()")
evaluate(lookup("collage-add-band", c_dialog), "clicked()")
evaluate(lookup("collage-more-1", c_dialog), "clicked()")
evaluate(lookup("collage-direction-1", c_dialog), "clicked()")
assert evaluate(c_dialog, "draft.customColumns").toBool()
assert evaluate(c_dialog, "draft.customBands.join(',')").toString() == "2,3,2"
evaluate(c_dialog, "editBand(0, 1, 2)")
evaluate(lookup("collage-photo-limit", c_dialog), "value = 5; subject.moved()")
assert evaluate(c_dialog, "draft.photoLimit").toInt() == 5
evaluate(c_dialog, "update('folder', " + json.dumps(str(photo_folder)) + ")")
QTest.qWait(450)
assert lookup("desktop-folder-status", c_dialog).property("text") == "6 in folder  ·  8 total"
if os.environ.get("SHELL_PREVIEWS"):
    lookup("desktop-editor-scroll", c_dialog).setProperty("contentY", 316)
    QTest.qWait(70)
    c_dialog.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "collage-custom-editor.png"))
evaluate(c_dialog, "update('folder', '')")
evaluate(c_dialog, "update('preset', 'scrapbook')")
evaluate(c_dialog, "update('x', 420)")
evaluate(c_dialog, "update('y', 240)")
evaluate(c_dialog, "commit(false)")
QTest.qWait(90)
c_tile = desktop_window("Desktop widget · Collage")
assert c_tile.isVisible() and c_tile.width() == 344
assert evaluate(c_tile, "spec.frameless").toBool()
assert c_tile.grabWindow().pixelColor(8, 40).alpha() == 0
if os.environ.get("SHELL_PREVIEWS"):
    c_tile.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "desktop-collage-transparent.png"))
editor.requestActivate()
scroll_to("desktop-remove-2")
hit("desktop-remove-2")
QTest.qWait(60)
hit("confirm-accept")
QTest.qWait(60)
scroll_to("desktop-remove-1")
hit("desktop-remove-1")
QTest.qWait(60)
hit("confirm-accept")
QTest.qWait(60)
assert evaluate(editor, "draft.desktop.length").toInt() == 1
scroll_to("desktop-lock-0")

# Desktop widget click-through toggle makes the window transparent for input and back.
hit("desktop-lock-0")
QTest.qWait(80)
tile = desktop_window("Desktop widget · Clock")
assert tile.flags() & Qt.WindowTransparentForInput
hit("desktop-lock-0")
QTest.qWait(80)
tile = desktop_window("Desktop widget · Clock")
assert not (tile.flags() & Qt.WindowTransparentForInput)

# Desktop widget popup closes automatically when clicking outside (deactivating), unless pinned.
QTest.mouseClick(tile, Qt.RightButton, Qt.NoModifier, QPoint(75, 80))
QTest.qWait(220)
dialog = desktop_window("Edit Clock")
editor.requestActivate()
QTest.qWait(90)
assert not any(w.title() == "Edit Clock" and w.isVisible() for w in app.topLevelWindows()), "Desktop editor should auto-close when losing focus"
tile = desktop_window("Desktop widget · Clock")
QTest.mouseClick(tile, Qt.RightButton, Qt.NoModifier, QPoint(75, 80))
QTest.qWait(220)
dialog = desktop_window("Edit Clock")
pin_btn = dialog.findChild(QObject, "desktop-pin")
QTest.mouseClick(dialog, Qt.LeftButton, Qt.NoModifier, pin_btn.mapToScene(QPoint(20, 14)).toPoint())
assert dialog.property("pinned") and pin_btn.property("checked")
QTest.qWait(60)
editor.requestActivate()
QTest.qWait(90)
assert any(w.title() == "Edit Clock" and w.isVisible() for w in app.topLevelWindows()), "Pinned desktop editor should remain open"

# Edit custom clock format and save.
dialog = desktop_window("Edit Clock")
dialog.requestActivate()
QTest.qWait(50)
evaluate(dialog, "update('x', 100)")
field = dialog.findChild(QObject, "desktop-format")
field.forceActiveFocus()
QTest.keyClick(dialog, Qt.Key_A, Qt.ControlModifier)
for key in [Qt.Key_H,Qt.Key_H,Qt.Key_Period,Qt.Key_M,Qt.Key_M]:
    QTest.keyClick(dialog, key)
assert evaluate(dialog, "draft.format").toString() == "hh.mm"
evaluate(dialog, "update('captionFormat', 'yyyy-MM-dd')")
QTest.qWait(50)
if os.environ.get("SHELL_PREVIEWS"):
    dialog.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "desktop-edit.png"))
save_button = dialog.findChild(QObject, "save-widget")
QTest.mouseClick(dialog, Qt.LeftButton, Qt.NoModifier, save_button.mapToScene(QPoint(28,15)).toPoint())
QTest.qWait(70)
assert evaluate(editor, "draft.desktop[0].format").toString() == "hh.mm"
assert evaluate(editor, "draft.desktop[0].captionFormat").toString() == "yyyy-MM-dd"
desktop_config = store.data[path]
editor.requestActivate()
editor.setProperty("page", 0)
QTest.qWait(50)
hit("add-bar")
assert evaluate(editor, "bar.id").toString() == "bar-1"
# Dirty state activates Apply/Cancel, shows Unsaved badge, and prompts confirmation on close/cancel
assert evaluate(editor, "hasChanges").toBool()
assert lookup("unsaved-pill").isVisible()
assert lookup("apply").property("enabled")
assert lookup("cancel-changes").property("enabled")
hit("win-close")
QTest.qWait(60)
assert lookup("settings-confirm").isVisible()
hit("confirm-cancel")
QTest.qWait(50)
assert editor.isVisible()
hit("cancel-changes")
QTest.qWait(60)
assert lookup("settings-confirm").isVisible()
hit("confirm-cancel")
QTest.qWait(50)
assert evaluate(editor, "draft.bars.length").toInt() == 2

# Bar remove triggers confirmation modal; cancel preserves bar.
hit("remove-bar")
QTest.qWait(60)
assert lookup("settings-confirm").isVisible()
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "confirm-modal.png"))
hit("confirm-cancel")
QTest.qWait(60)
assert evaluate(editor, "draft.bars.length").toInt() == 2

hit("earlier-bar")
assert evaluate(editor, "draft.bars[0].id").toString() == "bar-1"
assert evaluate(editor, "bar.id").toString() == "bar-1"
hit("later-bar")
assert evaluate(editor, "draft.bars[0].id").toString() == "yasb-bar"
assert evaluate(editor, "bar.id").toString() == "bar-1"
if os.environ.get("SHELL_PREVIEWS"):
    QTest.qWait(140)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "bar-priority.png"))
hit("bar-name")
QTest.keyClick(editor, Qt.Key_A)
QTest.keyClick(editor, Qt.Key_B)
assert evaluate(editor, "bar.title.toLowerCase()").toString() == "ab"
# Switch to Size & Padding sub-tab (2)
hit("bars-subtab-2")
QTest.qWait(60)
hit("slider-gap", 0.6)
assert evaluate(editor, "bar.gap").toInt() > 6
hit("input-thickness")
QTest.keyClick(editor, Qt.Key_A, Qt.ControlModifier)
QTest.keyClick(editor, Qt.Key_6)
QTest.keyClick(editor, Qt.Key_4)
QTest.keyClick(editor, Qt.Key_Return)
assert evaluate(editor, "bar.thickness").toInt() == 64

# Bar widget spacing, edge padding and outside border/outline color
evaluate(editor, "setValue(subject.bar, 'widgetGap', 12)")
evaluate(editor, "setValue(subject.bar, 'padStart', 16)")
evaluate(editor, "setValue(subject.bar, 'padEnd', 10)")
evaluate(editor, "setValue(subject.bar, 'padOuter', 4)")
evaluate(editor, "setValue(subject.bar, 'padInner', 8)")
evaluate(editor, "setValue(subject.bar, 'borderColor', '#cc2288')")
assert evaluate(editor, "bar.widgetGap").toInt() == 12
assert evaluate(editor, "bar.padStart").toInt() == 16
assert evaluate(editor, "bar.borderColor").toString() == "#cc2288"
if os.environ.get("SHELL_PREVIEWS"):
    QTest.qWait(100)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "bar-spacing.png"))

# Switch to Colors & Border sub-tab (3) and verify Auto reset
hit("bars-subtab-3")
QTest.qWait(60)
evaluate(editor, "setValue(subject.bar, 'color', 'green')")
assert evaluate(editor, "bar.color").toString() == "green"
scroll_to("swatch-color-auto")
hit("swatch-color-auto")
QTest.qWait(50)
assert evaluate(editor, "bar.color").isUndefined()
lookup("settings-scroll").setProperty("contentY", 0)
QTest.qWait(50)

# Switch to Style & Frame sub-tab (1)
hit("bars-subtab-1")
QTest.qWait(60)
hit("style-frame")
assert evaluate(editor, "bar.style").toString() == "frame"
evaluate(editor, "setValue(subject.bar, 'frameRadius', 32)")
evaluate(editor, "setValue(subject.bar, 'frameColor', '#eb9dcb')")
hit("select-yasb-bar")
hit("style-frame")
assert evaluate(editor,"bar.frameRadius").toInt() == 32
hit("select-bar-1")
assert evaluate(editor,"frameSettings.id").toString() == "yasb-bar"
scroll_to("toggle-joinFrame")
hit("toggle-joinFrame")
assert evaluate(editor, "frameSettings.id").toString() == "bar-1"
hit("toggle-joinFrame")
assert evaluate(editor,"frameSettings.id").toString() == "yasb-bar"
if os.environ.get("SHELL_PREVIEWS"):
    QTest.qWait(120)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "join-frames.png"))
lookup("settings-scroll").setProperty("contentY", 0)
QTest.qWait(70)
hit("select-yasb-bar")
hit("style-island")
hit("select-bar-1")
assert evaluate(editor,"bar.style").toString() == "frame"
assert lookup("nav-group-layout").isVisible()
assert lookup("nav-group-system").isVisible()
hit("nav-page-1")  # widgets (redesigned WidgetsPage with selected-bar switcher)
QTest.qWait(120)
# Header add-bar / remove-bar controls were moved into BarsPage and must not appear on WidgetsPage
assert editor.findChild(QObject, "add-bar") is None, "add-bar should only live in BarsPage, not the Settings header"
assert editor.findChild(QObject, "remove-bar") is None, "remove-bar should only live in BarsPage, not the Settings header"
active_bar_tag = lookup("widgets-active-bar-tag")
assert active_bar_tag.isVisible()
assert "widget" not in str(active_bar_tag.property("label")).lower(), f"Redundant widget count should be removed from active bar tag: {active_bar_tag.property('label')}"
assert lookup("widgets-bar-card-bar-1").isVisible()
# Horizontal 2-column Bar Widgets Studio: bar rail on the left, Widget Catalogue side-by-side on the right
rail_item = lookup("widgets-live-rail")
cat_card = lookup("widget-catalog-card")
assert rail_item.isVisible() and cat_card.isVisible()
assert cat_card.mapToScene(QPointF(0, 0)).x() >= rail_item.mapToScene(QPointF(rail_item.width(), 0)).x(), "Catalogue must render to the right of the bar rail"
# Orientation and multi-add controls are compact icon-only buttons
for icon_btn_name in ("catalog-orient-horizontal", "catalog-orient-vertical", "catalog-stay-toggle"):
    ib = lookup(icon_btn_name)
    assert ib.isVisible() and ib.width() <= 36 and ib.height() <= 36, f"{icon_btn_name} should be a compact icon button ({ib.width()}x{ib.height()})"
assert lookup("catalog-preview-BrutClock").isVisible()
assert lookup("catalog-preview-Weather").isVisible()
# Disabled bar shows clear OFF indicator pill + active Disabled tag in Bar Widgets
evaluate(editor, "draft.bars[1].enabled = false; subject.refresh()")
QTest.qWait(60)
off_pill = lookup("widgets-bar-disabled-bar-1")
off_tag = lookup("widgets-active-bar-disabled-tag")
assert off_pill.isVisible(), "Disabled bar must show OFF pill in WidgetsPage switcher"
assert off_tag.isVisible(), "Active disabled bar must show Disabled tag"
evaluate(editor, "draft.bars[1].enabled = true; delete subject.draft.bars[1].enabled; subject.refresh()")
QTest.qWait(60)
assert not off_pill.isVisible()
assert not off_tag.isVisible()
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "page-1-catalog-default.png"))
# Verify Bar Widgets contrast helper handles hex strings cleanly (no white-on-white)
wp_item = lookup("widgets-page")
assert evaluate(wp_item, 'contrastFor("#ffffff")').toString().lower() == "#141210"
assert evaluate(wp_item, 'contrastFor("#121216")').toString().lower() == "#f7f4ee"
assert evaluate(wp_item, 'resolvedChipFg("BrutClock")').toString() != evaluate(wp_item, 'resolvedChipBg("BrutClock")').toString()
# Drag-and-drop directly from Widget Catalogue into the Left lane on the Bar Rail
drag_src = lookup("catalog-drag-Divider")
assert drag_src.isVisible()
assert not evaluate(editor, "bar.left.includes('Divider')").toBool()
evaluate(wp_item, "startCatalogDrag('Divider', subject.lanesView.lanes.itemAt(0), 20, 20)")
QTest.qWait(40)
assert evaluate(wp_item, "dragFromCatalog").toBool() is True
assert evaluate(wp_item, "dropSlot").toString() == "left"
assert lookup("widgets-drag-ghost").isVisible()
evaluate(wp_item, "finishDrag()")
QTest.qWait(50)
assert evaluate(editor, "bar.left.includes('Divider')").toBool(), "Dragging Divider from catalog onto Left lane must add it there"
assert lookup("widget-catalog-card").isVisible(), "Catalog drag-drop keeps catalogue open for further drops"
hit("widget-Divider")
QTest.qWait(40)
evaluate(lookup("widget-remove-Divider"), "clicked()")
QTest.qWait(40)
hit("confirm-accept")
QTest.qWait(50)
assert not evaluate(editor, "bar.left.includes('Divider')").toBool()
evaluate(lookup("open-catalog"), "clicked()")
QTest.qWait(50)
# Multi-add toggle keeps the catalogue open while adding widgets to the rail on the left
evaluate(lookup("catalog-stay-toggle"), "clicked()")
QTest.qWait(40)
assert evaluate(wp_item, "stayInCatalog").toBool() is True
evaluate(lookup("catalog-add-Divider"), "clicked()")
QTest.qWait(60)
assert lookup("widget-catalog-card").isVisible(), "Multi-add mode should stay in the catalogue after adding"
assert evaluate(editor, "bar.center.includes('Divider')").toBool()
evaluate(lookup("catalog-stay-toggle"), "clicked()")
QTest.qWait(30)
hit("widget-Divider")
QTest.qWait(40)
evaluate(lookup("widget-remove-Divider"), "clicked()")
QTest.qWait(40)
hit("confirm-accept")
QTest.qWait(50)
assert not evaluate(editor, "bar.center.includes('Divider')").toBool()
evaluate(lookup("open-catalog"), "clicked()")
QTest.qWait(50)
scroll_to("widget-PowerMenu")
hit("widget-PowerMenu")
perf_loader = wp_item.findChild(QObject, "performance-editor-loader")
assert perf_loader is not None and not perf_loader.property("active")
scroll_to("slider-PowerMenu-iconSize")
pm_slider = lookup("slider-PowerMenu-iconSize")
pm_slider.setProperty("value", 18)
evaluate(pm_slider, "moved()")
QTest.qWait(60)
assert evaluate(editor, "bar.settings.PowerMenu.iconSize").toInt() == 18
for key, color in [("foreground", "#102030"), ("background", "#abcdef")]:
    picker = lookup("paint-PowerMenu-" + key)
    evaluate(picker, f'text = "{color}"')
    evaluate(picker, "textEdited()")
    QTest.qWait(130)
    assert evaluate(editor, "bar.paint.PowerMenu." + key).toString() == color
assert evaluate(editor, "draft.bars[0].paint").isUndefined()
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "page-1-inspector.png"))
scroll_to("widget-BrutClock")
hit("widget-BrutClock")
clock_format = lookup("custom-format")
evaluate(clock_format, "text = 'hh.mm.ss'")
evaluate(clock_format, "textEdited()")
assert evaluate(editor, "bar.settings.BrutClock.format").toString() == "hh.mm.ss"
scroll_to("pill-BrutClock-clickAction-dashboard")
hit("pill-BrutClock-clickAction-dashboard")
assert evaluate(editor, "bar.settings.BrutClock.clickAction").toString() == "dashboard"
hit("pill-BrutClock-clickAction-popup")
# Exercise revamped System monitor (Performance) Studio: custom icons + multi-GPU per-GPU customization
scroll_to("open-catalog")
hit("open-catalog")
QTest.qWait(60)
scroll_to("catalog-add-Performance")
hit("catalog-add-Performance")
QTest.qWait(120)
assert perf_loader.property("active")
evaluate(lookup("toggle-cpuTemp"), "clicked()")
assert evaluate(editor, "bar.settings.Performance.sensors.cpuTemp.enabled").toBool()
evaluate(lookup("mode-cpuTemp"), 'activated(subject.model.indexOf("value only"))')
assert lookup("preview-cpuTemp").property("mode") == "value only"
if os.environ.get("SHELL_PREVIEWS"):
    scroll_to("toggle-cpuTemp")
    QTest.qWait(60)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "monitor-cpu-meters.png"))
scroll_to("setting-Performance-gpu")
hit("setting-Performance-gpu")
QTest.qWait(50)
scroll_to("perf-gpu-1")
hit("perf-gpu-1")
QTest.qWait(60)
assert evaluate(editor, "bar.settings.Performance.gpus.join(',')").toString() == "0,1"
scroll_to("perf-icon-cpu-1")
hit("perf-icon-cpu-1")
assert evaluate(editor, "bar.settings.Performance.cpuIcon").toString() == "\ue950"
scroll_to("perf-gpu-label-0")
g0_lbl = lookup("perf-gpu-label-0")
evaluate(g0_lbl, "text = 'RTX'; subject.textEdited()")
scroll_to("perf-color-gpu0-coral")
hit("perf-color-gpu0-coral")
scroll_to("perf-gpu-label-1")
g1_lbl = lookup("perf-gpu-label-1")
evaluate(g1_lbl, "text = 'iGPU'; subject.textEdited()")
scroll_to("perf-gpu-icon-1-2")
hit("perf-gpu-icon-1-2")
scroll_to("perf-color-gpu1-teal")
hit("perf-color-gpu1-teal")
QTest.qWait(60)
assert evaluate(editor, "bar.settings.Performance.gpuStyles['0'].label").toString() == "RTX"
assert evaluate(editor, "bar.settings.Performance.gpuStyles['0'].color").toString() == "coral"
assert evaluate(editor, "bar.settings.Performance.gpuStyles['1'].label").toString() == "iGPU"
assert evaluate(editor, "bar.settings.Performance.gpuStyles['1'].color").toString() == "teal"
# Inherit follows the selected adapter in both the inspector and live preview.
evaluate(lookup("toggle-gpu0Temp"), "clicked()")
evaluate(lookup("perf-gpu-mode-0"), 'activated(subject.model.indexOf("ring + text"))')
assert lookup("sensor-sample-gpu0Temp").property("mode") == "ring + text"
assert lookup("preview-gpu0Temp").property("mode") == "ring + text"
evaluate(lookup("mode-gpu0Temp"), 'activated(subject.model.indexOf("text"))')
evaluate(lookup("perf-gpu-mode-0"), 'activated(subject.model.indexOf("graph"))')
assert lookup("sensor-sample-gpu0Temp").property("mode") == "text"
evaluate(lookup("mode-gpu0Temp"), 'activated(subject.model.indexOf("inherit"))')
assert lookup("sensor-sample-gpu0Temp").property("mode") == "graph"
assert lookup("preview-gpu0Temp").property("mode") == "graph"
# Verify Performance live bar preview dynamically reflects selected display & per-metric modes
evaluate(editor, "bar.settings.Performance.display = 'ring + text'")
evaluate(editor, "bar.settings.Performance.cpuMode = 'graph + text'")
evaluate(editor, "refresh()")
QTest.qWait(50)
perf_m0 = lookup("perf-preview-meter-0")
assert lookup("preview-cpuTemp").property("label") == "56°C"
perf_m1 = lookup("perf-preview-meter-2")
assert str(perf_m0.property("mode")) == "graph + text" and bool(perf_m0.property("graph")), perf_m0.property("mode")
assert str(perf_m1.property("mode")) == "ring + text" and bool(perf_m1.property("ring")), perf_m1.property("mode")
if os.environ.get("SHELL_PREVIEWS"):
    scroll_to("perf-multi-gpu-studio")
    QTest.qWait(60)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "system-monitor-studio.png"))
scroll_to("remove-active-widget")
hit("remove-active-widget")
QTest.qWait(60)
hit("confirm-accept")
QTest.qWait(60)
scroll_to("open-catalog")
hit("open-catalog")
QTest.qWait(60)
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "page-1-catalog.png"))
scroll_to("catalog-add-Gpu")
hit("catalog-add-Gpu")
QTest.qWait(60)
assert evaluate(editor, "bar.center.includes('Gpu')").toBool()
# Verify standalone Gpu inspector live chip preview updates when display style changes
evaluate(editor, "bar.settings.Gpu = {display: 'ring + text'}")
evaluate(editor, "refresh()")
QTest.qWait(50)
gpu_prev = lookup("inspector-meter-preview")
assert str(gpu_prev.property("mode")) == "ring + text" and bool(gpu_prev.property("ring")), gpu_prev.property("mode")
evaluate(editor, "bar.settings.Gpu = {display: 'graph'}")
evaluate(editor, "refresh()")
QTest.qWait(50)
assert str(gpu_prev.property("mode")) == "graph" and bool(gpu_prev.property("graph")), gpu_prev.property("mode")
# Remove Gpu via confirmation modal (cancel keeps it, accept removes it)
scroll_to("remove-active-widget")
hit("remove-active-widget")
QTest.qWait(60)
hit("confirm-cancel")
QTest.qWait(60)
assert evaluate(editor, "bar.center.includes('Gpu')").toBool()
scroll_to("remove-active-widget")
hit("remove-active-widget")
QTest.qWait(60)
hit("confirm-accept")
QTest.qWait(60)
assert not evaluate(editor, "bar.center.includes('Gpu')").toBool()

scroll_to("group-builder")
hit("group-builder")
scroll_to("combine")
hit("combine")
assert evaluate(editor, "bar.groups[0].join(',')").toString() == "Media,Visualizer"
grp_card = lookup("widget-group-Media")
grp_lbl = lookup("widget-group-label-Media")
assert grp_lbl.property("text") == "GROUP · 2", grp_lbl.property("text")
scroll_to("widget-Media")
hit("widget-Media")
scroll_to("slider-Media-popupWidth")
assert lookup("slider-Media-maxLabelWidth").isVisible()
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "widgets-media.png"))
editor.setProperty("openWidget", "Visualizer")
QTest.qWait(100)
scroll_to("inspector-live-preview")
viz_canvas = lookup("visualizer-preview-canvas")
assert viz_canvas.property("mode") == "wave"
# Verify all 8 visualizer styles render distinct live preview frames matching SpectrumDraw.js
viz_styles = ["wave", "bars", "dots", "spectrum", "steps", "ribbon", "mirror", "orbit"]
viz_hashes = {}
for vst in viz_styles:
    hit("visual-style-" + vst)
    QTest.qWait(50)
    assert viz_canvas.property("mode") == vst, (vst, viz_canvas.property("mode"))
    prev_item = lookup("inspector-live-preview")
    pt = prev_item.mapToScene(QPointF(0, 0)).toPoint()
    crop = editor.grabWindow().copy(QRect(pt.x(), pt.y(), int(prev_item.width()), int(prev_item.height())))
    viz_hashes[vst] = bytes(crop.constBits())
    if os.environ.get("SHELL_PREVIEWS"):
        crop.save(str(Path(os.environ["SHELL_PREVIEWS"]) / f"viz-style-{vst}.png"))
assert len(set(viz_hashes.values())) == len(viz_styles), f"Expected all {len(viz_styles)} visualizer preview styles to render distinctly, got {len(set(viz_hashes.values()))}"
hit("visual-style-wave")
QTest.qWait(40)
scroll_to("visual-slider-sensitivity")
QTest.qWait(60)
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "visual-controls.png"))
# Quick inline ungroup from the grouped chip card header, then re-group to preserve downstream expectations
hit("ungroup-lane-Media")
QTest.qWait(60)
assert evaluate(editor, "bar.groups ? bar.groups.length : 0").toInt() == 0
scroll_to("group-builder")
hit("group-builder")
scroll_to("combine")
hit("combine")
QTest.qWait(60)
assert evaluate(editor, "bar.groups[0].join(',')").toString() == "Media,Visualizer"
editor.setProperty("openWidget", "Visualizer")
QTest.qWait(80)
vr_combo = lookup("visual-rate-combo")
assert vr_combo.property("count") == 13
evaluate(vr_combo, "activated(9)")
assert evaluate(editor, "bar.settings.Visualizer.framerate").toInt() == 144
evaluate(vr_combo, "activated(0)")
assert evaluate(editor, "bar.settings.Visualizer.framerate").toInt() == 0
editor.setProperty("page", 6)
QTest.qWait(80)
assert find_w(editor.contentItem(), "nav-page-23") is None
evaluate(lookup("controls-screenshot-mode"), "activated(2)")
assert lookup("controls-screenshot-command").isVisible()
evaluate(lookup("controls-screenshot-mode"), "activated(0)")
assert evaluate(editor, "draft.screenshot.mode").toString() == "snip"
hit("quick-add-Network")
a = lookup("grip-Microphone").mapToScene(QPoint(14,18)).toPoint()
b = lookup("grip-Do not disturb").mapToScene(QPoint(14,18)).toPoint()
QTest.mousePress(editor, Qt.LeftButton, Qt.NoModifier, a)
QTest.mouseMove(editor, b)
QTest.mouseRelease(editor, Qt.LeftButton, Qt.NoModifier, b)
QTest.qWait(60)
assert evaluate(editor, "draft.quickTiles[3]").toString() == "Microphone"
hit("size-Wi-Fi")
assert evaluate(editor, "draft.tileSizes['Wi-Fi']").toString() == "Wide"
hit("size-Bluetooth")
hit("size-Bluetooth")
assert evaluate(editor, "draft.tileSizes.Bluetooth").toString() == "Compact"
assert evaluate(editor, "draft.quickTiles.includes('Network')").toBool()
assert evaluate(editor, "draft.bars[0].settings.PowerMenu").isUndefined()
assert evaluate(bar, "shapes.chips.length").toInt() == 1
editor.setProperty("page", 7)
QTest.qWait(100)
# Test Wallpaper Engine choice (Windows Native vs Shell Layer) + sync & fit options
assert evaluate(editor, "draft.wallpaper?.engine ?? 'windows'").toString() == "windows"
hit("wp-engine-shell")
QTest.qWait(40)
assert evaluate(editor, "draft.wallpaper.engine").toString() == "shell"
assert lookup("wp-sync-windows").isVisible()
assert lookup("wp-sync-windows").property("checked") is False
assert lookup("wp-sync-windows-warning").isVisible()
assert lookup("wp-cache-preview").property("checked")
for expected in (False, True):
    hit("wp-cache-preview")
    assert evaluate(editor, "draft.wallpaper.cachePreview").toBool() == expected
assert lookup("wp-fit-contain").isVisible()
if os.environ.get("SHELL_PREVIEWS"):
    scroll_to("wp-engine-shell")
    QTest.qWait(50)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "wallpapers-engine-shell.png"))
hit("wp-sync-windows")
assert evaluate(editor, "draft.wallpaper.syncWindows").toBool() is True
hit("wp-fit-contain")
assert evaluate(editor, "draft.wallpaper.fillMode").toString() == "contain"
hit("wp-sync-windows")
assert evaluate(editor, "draft.wallpaper.syncWindows").toBool() is False
hit("wp-fit-cover")
hit("wp-engine-windows")
QTest.qWait(40)
assert evaluate(editor, "draft.wallpaper.engine").toString() == "windows"
scroll_to("wp-enable-shared")
hit("wp-enable-shared")
assert evaluate(editor, "draft.wallpaper.shared.enabled").toBool()
scroll_to("wp-int-shared-30")
hit("wp-int-shared-30")
assert evaluate(editor, "draft.wallpaper.shared.interval").toInt() == 30
scroll_to("wp-tab-transitions")
hit("wp-tab-transitions")
QTest.qWait(60)
scroll_to("wp-pool-shared-circle")
hit("wp-pool-shared-circle")
assert not evaluate(editor, "draft.wallpaper.shared.randomPool.includes('circle')").toBool()
scroll_to("wp-tab-monitors")
hit("wp-tab-monitors")
QTest.qWait(60)
scroll_to("wp-shared-diff-img")
hit("wp-shared-diff-img")
hit("wp-shared-diff-tr")
assert evaluate(editor, "draft.wallpaper.shared.differentImagePerMonitor").toBool()
assert evaluate(editor, "draft.wallpaper.shared.differentTransitionPerMonitor").toBool()
scroll_to("wp-mon-custom-0")
hit("wp-mon-custom-0")
QTest.qWait(90)
assert evaluate(editor, "draft.wallpaper.monitors[Object.keys(subject.draft.wallpaper.monitors)[0]].custom").toBool()
scroll_to("wp-int-mon-0-5")
hit("wp-int-mon-0-5")
assert evaluate(editor, "draft.wallpaper.monitors[Object.keys(subject.draft.wallpaper.monitors)[0]].interval").toInt() == 5
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "wallpapers-custom.png"))
scroll_to("wp-mon-shared-0")
hit("wp-mon-shared-0")
QTest.qWait(60)
lookup("settings-scroll").setProperty("contentY", 0)
QTest.qWait(50)
editor.setProperty("page", 4)
QTest.qWait(80)
for mode, theme_id in (("light", "mint"), ("dark", "nord")):
    choice = lookup("theme-switch-" + mode)
    idx = evaluate(choice, f'model.findIndex(t => t.id === "{theme_id}")').toInt()
    assert idx >= 0
    evaluate(choice, f"activated({idx})")
    assert evaluate(editor, "draft.themeSwitch." + mode).toString() == theme_id
hit("appearance-subtab-3")
scroll_to("theme-tr-shared-random")
hit("theme-tr-shared-random")
assert evaluate(editor, "draft.themeTransition.transition").toString() == "random"
scroll_to("theme-pool-first")
hit("theme-pool-first")
assert evaluate(editor, "draft.themeTransition.randomPool.join()").toString() == "circle"
assert not evaluate(editor, "draft.wallpaper.shared.randomPool.includes('circle')").toBool()
scroll_to("theme-effect-per-monitor")
hit("theme-effect-per-monitor")
assert evaluate(editor, "draft.themeTransition.differentTransitionPerMonitor").toBool()
scroll_to("theme-duration")
evaluate(lookup("theme-duration"), 'text = "520"')
evaluate(lookup("theme-duration"), "textEdited()")
assert evaluate(host, "skin.transitionMs").toInt() == 520
scroll_to("theme-transition-preview")
before_preview = evaluate(host, "skin.currentId").toString()
hit("theme-transition-preview")
sample = lookup("theme-transition-sample")
wait_for_reveal(lambda: 0 < sample.property("progress") < 1)
assert sample.property("effect") == "circle"
assert evaluate(host, "skin.currentId").toString() == before_preview
hit("theme-tr-shared-none")
assert evaluate(host, "skin.transitionMs").toInt() == 0
scroll_to("appearance-subtab-1")
hit("appearance-subtab-1")
QTest.qWait(60)
scroll_to("matugen-cache-limit")
assert lookup("matugen-cache-size").property("label") == "0 B"
assert lookup("matugen-cache-count").property("label") == "0 / 100 cached"
evaluate(lookup("matugen-cache-limit"), "value = 27")
evaluate(lookup("matugen-cache-limit"), "moved()")
assert evaluate(editor, "draft.matugen.cacheLimit").toInt() == 27
assert evaluate(host, "matugen.cache.limit").toInt() == 100
scroll_to("matugen-enabled")
hit("matugen-enabled")
assert evaluate(editor, "draft.matugen.enabled").toBool()
assert not lookup("matugen-sync-transitions").property("checked")
for expected in (True, False):
    hit("matugen-sync-transitions")
    assert evaluate(editor, "draft.matugen.syncTransitions").toBool() == expected
scroll_to("matugen-monitor-primary")
hit("matugen-monitor-primary")
assert evaluate(editor, "draft.matugen.monitor").toString() == "primary"
scroll_to("matugen-scheme-scheme-vibrant")
hit("matugen-scheme-scheme-vibrant")
assert evaluate(editor, "draft.matugen.scheme").toString() == "scheme-vibrant"
# Changing scheme must automatically invoke matugen with the chosen scheme and monitor coords
mat_cmd = evaluate(host, "matugen.runner.command.join(' ')").toString()
assert "scheme-vibrant" in mat_cmd and "-MonitorIndex" in mat_cmd and "-MonitorX" in mat_cmd, mat_cmd
assert evaluate(host, "testMatugen()").toBool()
QTest.qWait(80)
assert lookup("matugen-palette-preview").isVisible()
assert lookup("matugen-swatch-accent") is not None
if os.environ.get("SHELL_PREVIEWS"):
    scroll_to("matugen-palette-preview")
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "matugen-studio.png"))
    lookup("settings-scroll").setProperty("contentY", 0)
    QTest.qWait(40)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "matugen-top.png"))
    evaluate(host, "skin.select('" + os.environ.get("SHELL_PALETTE", "paper") + "')")
    QTest.qWait(40)
# Channel checks are read-only and install requires a matching result plus confirmation.
editor.setProperty("page", 5)
QTest.qWait(80)
assert lookup("updates-card-version").isVisible()
assert lookup("updates-card-inapp").isVisible()
assert lookup("updates-auto-check").property("checked")
assert lookup("updates-auto-interval-box").isVisible()
assert lookup("updates-auto-startup").property("checked")
hit("updates-auto-startup")
assert not evaluate(editor, "draft.autoUpdateOnStartup").toBool()
hit("updates-auto-startup")
assert evaluate(editor, "draft.autoUpdateOnStartup").toBool()
hit("updates-auto-check")
QTest.qWait(40)
assert not evaluate(editor, "draft.autoUpdateCheck").toBool()
assert not find_w(editor.contentItem(), "updates-auto-interval-box").isVisible()
hit("updates-auto-check")
QTest.qWait(40)
assert evaluate(editor, "draft.autoUpdateCheck").toBool()
assert lookup("updates-auto-interval-box").isVisible()
hit("updates-auto-interval-12")
assert evaluate(editor, "draft.autoUpdateIntervalHours").toInt() == 12
hit("updates-auto-interval-24")
assert evaluate(editor, "draft.autoUpdateIntervalHours").toInt() == 24
assert lookup("updates-source-tag").isVisible()
updates = lookup("updates-page")
assert not updates.property("canInstall")
evaluate(updates, 'checked({ok:true,revision:"v" + subject.version})')
assert not updates.property("canInstall")
assert not find_w(editor.contentItem(), "settings-update-pill").isVisible()
assert not find_w(editor.contentItem(), "nav-update-badge").isVisible()
# Use a known stable pair even when testing an RC or a newer major version.
updates.property("svc").setProperty("version", "1.0.0")
evaluate(updates, 'checked({ok:true,revision:"v1.1"})')
assert updates.property("canInstall")
assert lookup("settings-update-pill").isVisible()
assert find_w(editor.contentItem(), "nav-update-badge").isVisible()
# Clicking the titlebar update pill from another page navigates straight to Updates.
editor.setProperty("page", 0)
QTest.qWait(40)
hit("settings-update-pill")
QTest.qWait(50)
assert editor.property("page") == 5
updates = lookup("updates-page")
# Verify channel-aware Nightly background update check, stale cache invalidation, behind check, toast, and indicator.
install_meta_key = (root / ".yasbrutalist-install.json").as_posix()
store.data[install_meta_key] = json.dumps({"channel": "nightly", "commit": "1111111111111111111111111111111111111111", "installedAt": "2027-01-02 19:00:00", "repo": "Dadangdut33/yasbrutalist"})
evaluate(host, "shell.runAutoUpdateCheck(true)")
cmd_list = [str(x) for x in evaluate(host, "shell.autoUpdateProc.command").toVariant()]
assert "-Channel" in cmd_list and cmd_list[cmd_list.index("-Channel") + 1] == "nightly", cmd_list
# A Nightly commit behind our installed commit must never trigger an update alert or install button.
assert not evaluate(host, "shell.handleAutoUpdateResult({ok: true, revision: '0000000000000000000000000000000000000000', compareStatus: 'behind', aheadBy: 0}, true)").toBool()
assert not evaluate(host, "shell.maintenance.updateAvailable").toBool()
# A genuinely newer Nightly commit ahead of our install triggers indicator + toast.
assert evaluate(host, "shell.handleAutoUpdateResult({ok: true, revision: '2222222222222222222222222222222222222222', compareStatus: 'ahead', aheadBy: 2}, true)").toBool()
assert evaluate(host, "shell.maintenance.updateAvailable").toBool()
assert evaluate(host, "shell.maintenance.availableLabel").toString() == "Nightly 2222222"
assert lookup("settings-update-pill").isVisible()
assert find_w(editor.contentItem(), "nav-update-badge").isVisible()
toast_titles = evaluate(host, "shell.toastStack ? Array.from({length: subject.shell.toastStack.toastModel.count}, (_, i) => subject.shell.toastStack.toastModel.get(i).title) : []").toVariant()
assert any("Nightly update 2222222 available" in str(t) for t in toast_titles), toast_titles
host.clearAllToasts()
# After installing a newer Nightly build, stale update_check.json from an older install must be ignored on startup restore.
store.data[install_meta_key] = json.dumps({"channel": "nightly", "commit": "3333333333333333333333333333333333333333", "installedAt": "2027-01-02 19:39:22", "repo": "Dadangdut33/yasbrutalist"})
evaluate(host, "shell.maintenance.updateAvailable = false; subject.shell.restoreCachedUpdateStatus()")
assert not evaluate(host, "shell.maintenance.updateAvailable").toBool()
# Re-populate Nightly indicator for preview capture of the fixed pill
store.data[install_meta_key] = json.dumps({"channel": "nightly", "commit": "1111111111111111111111111111111111111111", "installedAt": "2027-01-02 19:00:00", "repo": "Dadangdut33/yasbrutalist"})
evaluate(host, "shell.handleAutoUpdateResult({ok: true, revision: '2222222222222222222222222222222222222222', compareStatus: 'ahead', aheadBy: 1}, false)")
del store.data[install_meta_key]
evaluate(host, "shell.maintenance.installedNightly = false; subject.shell.maintenance.installedCommit = ''; subject.shell.maintenance.selectChannel('release')")
hit("updates-channel-nightly")
assert not updates.property("canInstall")
evaluate(updates, 'checked({ok:true,revision:"1234567890abcdef"})')
assert "1234567" in lookup("updates-install-btn").property("label")
QTest.qWait(70)
assert editor.property("hasChanges") and not lookup("updates-install-btn").property("enabled")
assert lookup("updates-recovery").isVisible()
if os.environ.get("SHELL_PREVIEWS"):
    QTest.qWait(160)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "updates-reviewed.png"))
# Verify Hotzones page (page 8) — empty by default, unassigned click until popup picked, Free drag/resize box
editor.setProperty("page", 8)
QTest.qWait(100)
# Presets strip must be removed and zones start empty even if master toggled
try:
    lookup("hz-preset-corners")
    raise AssertionError("Hotzones presets strip should be removed")
except AssertionError as exc:
    if str(exc) != "hz-preset-corners":
        raise
assert evaluate(editor, "draft.hotzones?.zones?.length ?? 0").toInt() == 0
hit("hz-master-enable")
QTest.qWait(50)
assert evaluate(editor, "draft.hotzones.enabled").toBool()
assert evaluate(editor, "draft.hotzones.zones.length").toInt() == 0, "Hotzones must start empty by default"
# Item 18: Clicking an empty edge pad creates an UNASSIGNED zone until a popup is chosen!
hit("hz-pad-top")
QTest.qWait(60)
assert evaluate(editor, "draft.hotzones.zones.length").toInt() == 1
assert evaluate(editor, "draft.hotzones.zones[0].edge").toString() == "top"
assert evaluate(editor, "draft.hotzones.zones[0].popup").toString() == ""
assert not evaluate(editor, "draft.hotzones.zones[0].enabled").toBool()
# Defaults to Shell popups tab and does not retain MotionWM while browsing built-in popups
assert lookup("hz-popup-dashboard").isVisible()
assert host.property("motionWmConsumers") == 0
if os.environ.get("SHELL_PREVIEWS"):
    scroll_to("hz-action-tab-popups")
    QTest.qWait(80)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "hotzones-popups.png"))
# Switch to Integrations tab for optional external commands (MotionWM)
scroll_to("hz-action-tab-integrations")
hit("hz-action-tab-integrations")
QTest.qWait(60)
assert lookup("hz-integration-motionwm").isVisible()
assert host.property("motionWmConsumers") == 1
scroll_to("hz-motion-toggle-overview")
hit("hz-motion-toggle-overview")
assert evaluate(editor, "draft.hotzones.zones[0].motionCommand").toString() == "toggle-overview"
assert evaluate(editor, "draft.hotzones.zones[0].enabled").toBool()
if os.environ.get("SHELL_PREVIEWS"):
    QTest.qWait(80)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "hotzones-integrations.png"))
hit("hz-motion-switcher-next")
assert lookup("hz-navigation-requirement").isVisible()
hit("hz-scope-workspace")
assert evaluate(editor, "draft.hotzones.zones[0].motionCommand").toString() == "switcher --next --scope workspace"
hit("hz-motion-switcher-previous")
assert evaluate(editor, "draft.hotzones.zones[0].motionCommand").toString() == "switcher --previous --scope workspace"
# Switching back to Shell popups and assigning a popup releases the MotionWM subscription
scroll_to("hz-action-tab-popups")
hit("hz-action-tab-popups")
QTest.qWait(60)
scroll_to("hz-popup-dashboard")
hit("hz-popup-dashboard")
assert evaluate(editor, "draft.hotzones.zones[0].motionCommand").isUndefined()
QTest.qWait(50)
assert evaluate(editor, "draft.hotzones.zones[0].popup").toString() == "dashboard"
assert evaluate(editor, "draft.hotzones.zones[0].enabled").toBool()
assert host.property("motionWmConsumers") == 0
# Add a Free custom hotzone and verify its draggable/resizable box on the monitor map
scroll_to("hz-add-free")
hit("hz-add-free")
QTest.qWait(70)
assert evaluate(editor, "draft.hotzones.zones.length").toInt() == 2
assert evaluate(editor, "draft.hotzones.zones[1].edge").toString() == "free"
assert evaluate(editor, "draft.hotzones.zones[1].popup").toString() == ""
scroll_to("hz-popup-volume")
hit("hz-popup-volume")
QTest.qWait(60)
assert lookup("hz-popup-options-card") is not None and lookup("hz-popup-options-card").isVisible()
scroll_to("hz-opt-volumeStep")
evaluate(lookup("hz-opt-volumeStep"), "value = 10; subject.moved()")
hit("hz-opt-invertWheel")
QTest.qWait(50)
assert evaluate(editor, "draft.hotzones.zones[1].options.volumeStep").toInt() == 10
assert evaluate(editor, "draft.hotzones.zones[1].options.invertWheel").toBool() is True
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "page-hotzones-volume-opts.png"))
scroll_to("hz-popup-launcher")
hit("hz-popup-launcher")
QTest.qWait(60)
assert evaluate(editor, "draft.hotzones.zones[1].options").isUndefined(), "Switching hotzone popup must clear stale options"
scroll_to("hz-opt-launcherMode-overlay")
hit("hz-opt-launcherMode-overlay")
QTest.qWait(50)
assert evaluate(editor, "draft.hotzones.zones[1].options.launcherMode").toString() == "overlay"
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "page-hotzones-launcher-opts.png"))
scroll_to("hz-popup-notes")
hit("hz-popup-notes")
QTest.qWait(60)
assert evaluate(editor, "draft.hotzones.zones[1].popup").toString() == "notes"
assert evaluate(editor, "draft.hotzones.zones[1].enabled").toBool()
lookup("settings-scroll").setProperty("contentY", 0)
QTest.qWait(60)
free_box = lookup("hz-free-box-1")
assert free_box is not None and free_box.isVisible()
old_fx = evaluate(editor, "draft.hotzones.zones[1].fx").toNumber()
fb_pt = free_box.mapToScene(QPoint(round(free_box.width() / 2), round(free_box.height() / 2))).toPoint()
QTest.mousePress(editor, Qt.LeftButton, Qt.NoModifier, fb_pt)
QTest.mouseMove(editor, QPoint(fb_pt.x() + 60, fb_pt.y() + 45))
QTest.mouseRelease(editor, Qt.LeftButton, Qt.NoModifier, QPoint(fb_pt.x() + 60, fb_pt.y() + 45))
QTest.qWait(60)
assert evaluate(editor, "draft.hotzones.zones[1].fx").toNumber() > old_fx
# Verify slim right-edge Free hotzone snaps flush to right wall (fx + fw == 1.0) without right-edge gap!
evaluate(editor, "draft.hotzones.zones[1].fw = 0.01; subject.draft.hotzones.zones[1].fx = 0.99; subject.draft.hotzones.zones[1].fy = 0.25; subject.draft.hotzones.zones[1].fh = 0.35; subject.refresh()")
QTest.qWait(50)
free_box = lookup("hz-free-box-1")
screen_map = lookup("hz-screen-map")
assert abs((free_box.x() + free_box.width()) - screen_map.width()) <= 1, (free_box.x(), free_box.width(), screen_map.width())
# Verify real HotzoneTrigger places a flush right-edge Free zone right at display.virtualX + display.width - width
hz_trig_sample = create("shell/BrutShell/overlays/HotzoneTrigger.qml", modelData={
    "zone": {"id": "hz-right-test", "enabled": True, "popup": "volume", "edge": "free", "fx": 0.99, "fy": 0.25, "fw": 0.01, "fh": 0.35, "screen": "**"}
})
QTest.qWait(40)
scr0 = app.screens()[0]
assert hz_trig_sample.x() + hz_trig_sample.width() == scr0.geometry().x() + scr0.geometry().width(), (hz_trig_sample.x(), hz_trig_sample.width(), scr0.geometry())
host.coverScreen(True)
assert not hz_trig_sample.isVisible()
host.coverScreen(False)
assert hz_trig_sample.isVisible()
hz_trig_sample.close()
hz_trig_sample.deleteLater()
QTest.qWait(30)
# Add one more zone and remove it via confirmation modal
hit("hz-pad-right")
QTest.qWait(50)
assert evaluate(editor, "draft.hotzones.zones.length").toInt() == 3
scroll_to("hz-remove-selected")
hit("hz-remove-selected")
QTest.qWait(60)
hit("confirm-accept")
QTest.qWait(60)
assert evaluate(editor, "draft.hotzones.zones.length").toInt() == 2
if os.environ.get("SHELL_PREVIEWS"):
    lookup("settings-scroll").setProperty("contentY", 0)
    QTest.qWait(80)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "hotzones-populated.png"))

# Verify dedicated Global Hotkeys page (page 9) + Alt+Space registration (Item 14)
editor.setProperty("page", 9)
QTest.qWait(100)
assert not evaluate(editor, "draft.hotkeys?.enabled ?? false").toBool()
hit("hk-master-enable")
scroll_to("hk-record-launcher")
hit("hk-record-launcher")
QTest.qWait(60)
assert lookup("hk-record-helper-launcher").isVisible()
hit("hk-add-win-launcher")
QTest.keyClick(editor, Qt.Key_Y, Qt.ShiftModifier)
QTest.qWait(60)
assert evaluate(editor, "draft.hotkeys.items.launcher.keys").toString() == "Win+Shift+Y"
hit("hk-record-launcher")
hit("hk-quick-launcher-alt-space")
QTest.qWait(60)
assert evaluate(editor, "draft.hotkeys.items.launcher.keys").toString() == "Alt+Space"
scroll_to("hk-suggest-dashboard")
hit("hk-suggest-dashboard")
scroll_to("hk-suggest-clipboardPlus")
hit("hk-suggest-clipboardPlus")
scroll_to("hk-suggest-wallpapers")
hit("hk-suggest-wallpapers")
scroll_to("hk-suggest-volume")
hit("hk-suggest-volume")
QTest.qWait(60)
assert evaluate(editor, "draft.hotkeys.enabled").toBool()
assert evaluate(editor, "draft.hotkeys.items.launcher.keys").toString() == "Alt+Space"
assert evaluate(editor, "draft.hotkeys.items.dashboard.keys").toString() == "Alt+Shift+D"
assert evaluate(editor, "draft.hotkeys.items.clipboardPlus.keys").toString() == "Alt+Shift+X"
assert evaluate(editor, "draft.hotkeys.items.wallpapers.keys").toString() == "Alt+Shift+W"
assert evaluate(editor, "draft.hotkeys.items.volume.keys").toString() == "Alt+Shift+V"
# Verify Custom App/Command Shortcuts & Windows Keybind Blocker sections on Hotkeys page
scroll_to("hk-custom-tpl-0")
hit("hk-custom-tpl-0")
QTest.qWait(60)
assert evaluate(editor, "draft.hotkeys.custom.length").toInt() == 1
assert evaluate(editor, "draft.hotkeys.custom[0].command").toString() == "wt.exe"
# Each edit refreshes the draft. Recreating this delegate loses keyboard focus.
for field_name, key, sample in (("name", "name", "work terminal"), ("cmd", "command", "wt.exe -p cmd")):
    field = lookup("hk-custom-" + field_name + "-0")
    field.forceActiveFocus()
    field.selectAll()
    for char in sample:
        QTest.keyClick(editor, char)
    QTest.qWait(40)
    assert field.hasActiveFocus() and field.property("text") == sample
    assert evaluate(editor, "draft.hotkeys.custom[0]." + key).toString() == sample
QTest.keyClick(editor, Qt.Key_Home)
QTest.keyClick(editor, "x")
QTest.keyClick(editor, Qt.Key_Backspace)
assert field.property("cursorPosition") == 0
field.selectAll()
for char in "wt.exe":
    QTest.keyClick(editor, char)
hit("hk-custom-test-0")
assert evaluate(host, "launchArgs.slice(-1)[0]").toString() == "wt.exe"
assert evaluate(host, "launchArgs[0]").toString() == "powershell.exe"
scroll_to("hk-block-sw-0")
hit("hk-block-sw-0")
QTest.qWait(50)
assert evaluate(editor, "draft.hotkeys.blocked.length").toInt() == 1
assert evaluate(editor, "draft.hotkeys.blocked[0].keys").toString() == "Win+W"
assert not lookup("hk-admin-clipboard").property("enabled")
# Simulate the two independent processes. Never request actual elevation here.
def admin_screen(title, name=None):
    QTest.qWait(175)
    assert lookup("admin-heading").property("text") == title, lookup("admin-heading").property("text")
    if name and os.environ.get("SHELL_PREVIEWS"):
        editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / f"admin-{name}.png"))

evaluate(host, """shortcutService.received('{"ready":true,"clipboardOwner":123}')""")
evaluate(host, """shortcutService.received('{"adminKeys":"524374"}')""")
scroll_to("hk-admin-clipboard")
hit("hk-admin-clipboard")
admin_screen("Use shell shortcuts in administrator apps?", "review")
assert host.property("adminPromptOpen"), "adminPromptOpen must be true while Settings prompt is open"
QTest.keyClick(editor, Qt.Key_Escape)
QTest.qWait(60)
assert not host.property("adminPromptOpen"), "adminPromptOpen must reset after Settings prompt closes"
assert evaluate(host, "adminLauncher.command").toString() == ""
hit("hk-admin-clipboard")
admin_screen("Use shell shortcuts in administrator apps?")
hit("admin-continue")
assert evaluate(host, "adminLauncher.command.slice(-6).join(' ')").toString() == "-Keys 524374 -OwnerId 123 -Mode Start"
admin_screen("Waiting for Windows")
evaluate(host, "adminLauncher.received('cancelled')")
evaluate(host, "adminLauncher.finished(1223)")
admin_screen("Request cancelled", "cancelled")
assert lookup("admin-countdown").property("text").startswith("Closing in ")
hit("admin-continue")
evaluate(host, "adminLauncher.received('approved')")
evaluate(host, "adminLauncher.finished(1)")
admin_screen("Couldn’t confirm shortcuts", "failed")
hit("admin-continue")
evaluate(host, "adminLauncher.received('approved')")
evaluate(host, "adminLauncher.finished(0)")
admin_screen("Checking the shortcut")
evaluate(host, """shortcutService.received('{"clipboardAdmin":true}')""")
admin_screen("Shortcuts are ready", "active")
assert lookup("admin-countdown").property("text").startswith("Closing in ")
QTest.qWait(5150)
assert not host.property("adminPromptOpen"), "completed helper prompt should close automatically"
assert lookup("hk-admin-clipboard").property("label") == "Stop helper"
hit("hk-admin-clipboard")
assert evaluate(host, "adminLauncher.command.slice(-1)[0]").toString() == "Stop"
evaluate(host, """shortcutService.received('{"clipboardAdmin":false}')""")
evaluate(host, "adminLauncher.finished(0)")
evaluate(host, """shortcutService.received('{"adminKeys":"524374,65568"}')""")
hit("hk-admin-clipboard")
admin_screen("Use shell shortcuts in administrator apps?")
evaluate(host, "shortcutService.finished(0)")
admin_screen("Shortcut settings changed")
hit("admin-dismiss")
assert not lookup("hk-admin-clipboard").property("enabled")
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "hotkeys-custom-block.png"))
    lookup("settings-scroll").setProperty("contentY", 0)
    QTest.qWait(80)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "hotkeys-populated.png"))

# Verify OSD page (page 11): All displays, lock-key triggers, sounds, native suppression on by default
editor.setProperty("page", 11)
QTest.qWait(100)
# OSD defaults: hideWindowsOsd is ON by default, soundMedia is OFF by default
assert evaluate(editor, "draft.osd?.hideWindowsOsd ?? true").toBool()
scroll_to("osd-screen-all")
hit("osd-screen-all")
QTest.qWait(40)
assert evaluate(editor, "draft.osd.screen").toString() == "all"
scroll_to("osd-opt-capslock")
assert evaluate(editor, "draft.osd?.capslock ?? true").toBool()
assert evaluate(editor, "draft.osd?.numlock ?? true").toBool()
assert evaluate(editor, "draft.osd?.scrolllock ?? true").toBool()
assert evaluate(editor, "draft.osd?.insertKey ?? true").toBool()
scroll_to("osd-opt-sound")
hit("osd-opt-sound")
QTest.qWait(40)
scroll_to("osd-sound-marimba")
hit("osd-sound-marimba")
QTest.qWait(40)
assert evaluate(editor, "draft.osd.soundStyle").toString() == "marimba"
assert not evaluate(editor, "draft.osd?.soundMedia ?? false").toBool()
scroll_to("osd-snd-ev-soundVolume")
hit("osd-snd-ev-soundVolume")
QTest.qWait(40)
assert not evaluate(editor, "draft.osd.soundVolume").toBool()
hit("osd-snd-ev-soundVolume")
QTest.qWait(40)
assert evaluate(editor, "draft.osd.soundVolume").toBool()
scroll_to("osd-opt-sound")
hit("osd-opt-sound")
scroll_to("osd-opt-hideWindowsOsd")
hit("osd-opt-hideWindowsOsd")
QTest.qWait(40)
assert not evaluate(editor, "draft.osd.hideWindowsOsd").toBool()
hit("osd-opt-hideWindowsOsd")
QTest.qWait(40)
assert evaluate(editor, "draft.osd.hideWindowsOsd").toBool()
initial_volume = evaluate(host, "osdOverlay.audio.volume").toInt()
evaluate(host, 'osdOverlay.handleVolumeKey("down")')
assert evaluate(host, "osdOverlay.audio.volume").toInt() == initial_volume - 2
evaluate(host, 'osdOverlay.handleVolumeKey("up")')
assert evaluate(host, "osdOverlay.audio.volume").toInt() == initial_volume
lookup("settings-scroll").setProperty("contentY", 0)
QTest.qWait(50)
hit("osd-style-card")
hit("osd-pos-top-center")
# Customize Volume independently (style + position) while Brightness inherits defaults
evaluate(lookup("osd-placement-kind"), "activated(1)")
QTest.qWait(40)
hit("osd-pos-top-right")
hit("osd-style-vertical")
QTest.qWait(40)
# Verify explicit X (Right) and Y (Top) directional badges and independent X/Y margin sliders
assert lookup("osd-x-badge").property("text") == "← RIGHT", lookup("osd-x-badge").property("text")
assert lookup("osd-y-badge").property("text") == "TOP ↓", lookup("osd-y-badge").property("text")
assert lookup("osd-offset-x-slider") is not None and lookup("osd-offset-y-slider") is not None
evaluate(lookup("osd-offset-x-slider"), "value = 88; subject.moved()")
evaluate(lookup("osd-offset-y-slider"), "value = 24; subject.moved()")
QTest.qWait(40)
assert evaluate(editor, "draft.osd.overrides.volume.offsetX").toInt() == 88
assert evaluate(editor, "draft.osd.overrides.volume.offsetY").toInt() == 24
assert "Right margin (X) · 88 px" in lookup("osd-x-label").property("text") and "Top margin (Y) · 24 px" in lookup("osd-y-label").property("text")
assert "X: Right 88 px" in lookup("osd-map-margins").property("text") and "Y: Top 24 px" in lookup("osd-map-margins").property("text")
if os.environ.get("SHELL_PREVIEWS"):
    scroll_to("osd-offset-y-slider")
    QTest.qWait(40)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "page-12-osd-margins.png"))
    lookup("settings-scroll").setProperty("contentY", 0)
    QTest.qWait(40)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "page-12-osd-per-kind.png"))
hit("osd-test-volume")
QTest.qWait(220)
osd_win = next((w for w in app.topLevelWindows() if w.objectName() == "yasbrutalist-osd" and w.isVisible()), None)
assert osd_win is not None, "OSD preview window should appear when clicking Test Volume"
assert osd_win.property("pos") == "top-right"
assert osd_win.width() == 71 and osd_win.height() == 273, f"Volume vertical meter style should be 66+5 x 268+5, got {osd_win.width()}x{osd_win.height()}"
if os.environ.get("SHELL_PREVIEWS"):
    osd_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "osd-vertical-volume.png"))
osd_scr = osd_win.screen().geometry()
assert osd_win.x() == osd_scr.x() + osd_scr.width() - osd_win.width() - 88, (osd_win.x(), osd_scr, osd_win.width())
assert osd_win.y() == osd_scr.y() + 24, (osd_win.y(), osd_scr)
# The same visible OSD follows the bar as fullscreen starts and ends.
bar_host = QQuickWindow()
bar_gap = evaluate(bar, "spec.gap ?? 0").toInt()
bar_host.setGeometry(osd_scr.x(), osd_scr.y() + bar_gap, osd_scr.width(), 48)
bar.setParentItem(bar_host.contentItem())
bar_host.show()
QTest.qWait(40)
assert osd_win.y() == osd_scr.y() + 24
evaluate(lookup("osd-after-bars"), "clicked()")
assert evaluate(editor, "draft.osd.overrides.volume.afterBars").toBool()
bar_depth = bar_gap + bar_host.height()
osd_win = next(w for w in app.topLevelWindows() if w.objectName() == "yasbrutalist-osd" and w.isVisible())
assert osd_win.y() == osd_scr.y() + 24 + bar_depth, (osd_win.y(), bar_depth)
host.coverScreen(True)
QTest.qWait(40)
assert osd_win.y() == osd_scr.y() + 24
host.coverScreen(False)
QTest.qWait(40)
assert osd_win.y() == osd_scr.y() + 24 + bar_depth
bar_host.hide()
assert osd_win.y() == osd_scr.y() + 24
bar.setParentItem(None)
bar_host.close()
# Brightness must still use Default style (card = 324+5=329px) and Default position (top-center)
hit("osd-test-brightness")
QTest.qWait(160)
osd_bri_win = next((w for w in app.topLevelWindows() if w.objectName() == "yasbrutalist-osd" and w.isVisible()), None)
assert osd_bri_win is not None and osd_bri_win.property("pos") == "top-center" and osd_bri_win.width() == 329
# Switching to top-center should reveal horizontal X shift slider (Left / Right) and keep Top Y margin
evaluate(lookup("osd-placement-kind"), "activated(0)")
QTest.qWait(40)
assert lookup("osd-x-badge").property("text") == "← X →" and lookup("osd-y-badge").property("text") == "TOP ↓"
evaluate(lookup("osd-shift-x-slider"), "value = 40; subject.moved()")
QTest.qWait(40)
hit("osd-test-brightness")
QTest.qWait(120)
bri_scr = osd_bri_win.screen().geometry()
assert osd_bri_win.x() == bri_scr.x() + round((bri_scr.width() - osd_bri_win.width()) / 2) + 40, (osd_bri_win.x(), bri_scr)
scroll_to("osd-shift-x-reset")
QTest.qWait(40)
hit("osd-shift-x-reset")
QTest.qWait(40)
assert evaluate(editor, "draft.osd.shiftX").toInt() == 0
lookup("settings-scroll").setProperty("contentY", 0)
QTest.qWait(40)
evaluate(lookup("osd-placement-kind"), "activated(1)")
QTest.qWait(40)
# Card style for non-meter event (Media) must adapt height cleanly without empty meter void
hit("osd-test-media")
QTest.qWait(140)
osd_media_win = next((w for w in app.topLevelWindows() if w.objectName() == "yasbrutalist-osd" and w.isVisible()), None)
assert osd_media_win is not None and osd_media_win.width() == 329 and osd_media_win.height() == 87, f"Card non-meter OSD should be compact 329x87, got {osd_media_win.width()}x{osd_media_win.height()}"
if os.environ.get("SHELL_PREVIEWS"):
    osd_media_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "osd-card-media.png"))
# Vertical style for non-meter event (Locks) must render compact totem with status pill and clean title
evaluate(lookup("osd-placement-kind"), "activated(5)")
QTest.qWait(40)
hit("osd-style-vertical")
QTest.qWait(40)
hit("osd-test-capslock")
QTest.qWait(140)
osd_vlock = next((w for w in app.topLevelWindows() if w.objectName() == "yasbrutalist-osd" and w.isVisible()), None)
assert osd_vlock is not None and osd_vlock.width() == 89 and osd_vlock.height() == 123, f"Vertical non-meter OSD should be compact totem 89x123, got {osd_vlock.width()}x{osd_vlock.height()}"
if os.environ.get("SHELL_PREVIEWS"):
    osd_vlock.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "osd-vertical-lock.png"))
evaluate(lookup("osd-reset-placement"), "clicked()")
QTest.qWait(40)
# Back to Volume and reset all Volume overrides to default
evaluate(lookup("osd-placement-kind"), "activated(1)")
QTest.qWait(40)
hit("osd-test-volume")
QTest.qWait(120)
evaluate(lookup("osd-reset-placement"), "clicked()")
QTest.qWait(80)
assert osd_win.property("pos") == "top-center"
assert osd_win.width() == 329, f"Resetting Volume overrides should return to default card style, got {osd_win.width()}"
evaluate(lookup("osd-placement-kind"), "activated(0)")
if os.environ.get("SHELL_PREVIEWS"):
    osd_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "osd-preview.png"))
hit("osd-test-capslock")
QTest.qWait(100)
hit("osd-test-capslock-off")
QTest.qWait(140)
osd_off_win = next((w for w in app.topLevelWindows() if w.objectName() == "yasbrutalist-osd" and w.isVisible()), None)
assert osd_off_win is not None, "Caps Lock Off OSD preview should be visible"
def find_osd_item(root_item, obj_name):
    q = [root_item]
    while q:
        c = q.pop()
        if c.objectName() == obj_name and c.isVisible():
            return c
        q.extend(c.childItems())
    return None
off_slash = find_osd_item(osd_off_win.contentItem(), "osd-lock-off-slash")
assert off_slash is not None and off_slash.isVisible(), "Lock-off OSD must show crossed-out off icon"
if os.environ.get("SHELL_PREVIEWS"):
    osd_off_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "osd-lock-off.png"))
hit("osd-style-pill")
hit("osd-pos-bottom-center")
# Separate Notifications page (page 22)
editor.setProperty("page", 22)
QTest.qWait(100)
# Notifications defaults: hideWindowsToasts ON by default, connectToFrame & connectedStack ON
assert evaluate(editor, "draft.notifications?.hideWindowsToasts ?? true").toBool()
assert evaluate(editor, "draft.notifications?.connectToFrame ?? true").toBool()
assert evaluate(editor, "draft.notifications?.connectedStack ?? true").toBool()
scroll_to("notif-screen-all")
hit("notif-screen-all")
QTest.qWait(40)
assert evaluate(editor, "draft.notifications.screen").toString() == "all"
scroll_to("notif-opt-hideOnFullscreen")
assert lookup("notif-opt-hideOnFullscreen").property("checked")
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "toast-displays.png"))
hit("notif-opt-hideOnFullscreen")
assert not evaluate(editor, "draft.notifications.hideOnFullscreen").toBool()
host.coverScreen(True)
host.pushToastRaw("Test", "Opt out", "All displays still show toasts")
QTest.qWait(50)
assert len(visible_toast_windows()) == len(app.screens())
hit("notif-opt-hideOnFullscreen")
assert evaluate(editor, "draft.notifications.hideOnFullscreen").toBool()
assert "yasbrutalist-toasts" not in visible_toast_windows()
host.coverAllScreens()
QTest.qWait(50)
assert not visible_toast_windows()
assert host.property("toastStack").property("toastCount") == 0
host.coverScreen(False)
QTest.qWait(40)
assert not visible_toast_windows()
scroll_to("notif-backdrop-acrylic")
hit("notif-backdrop-acrylic")
QTest.qWait(40)
assert evaluate(editor, "draft.notifications.backdrop").toString() == "acrylic"
hit("notif-backdrop-none")
QTest.qWait(40)
scroll_to("notif-opt-hideWindowsToasts")
hit("notif-opt-hideWindowsToasts")
QTest.qWait(40)
assert not evaluate(editor, "draft.notifications.hideWindowsToasts").toBool()
hit("notif-opt-hideWindowsToasts")
QTest.qWait(40)
assert evaluate(editor, "draft.notifications.hideWindowsToasts").toBool()
# First test FLOATING connected multi-toast stack (connectToFrame = false, connectedStack = true)
scroll_to("notif-opt-connectToFrame")
hit("notif-opt-connectToFrame")
QTest.qWait(40)
assert not evaluate(editor, "draft.notifications.connectToFrame").toBool()
lookup("settings-scroll").setProperty("contentY", 0)
QTest.qWait(50)
hit("notif-test-normal")
hit("notif-test-warning")
hit("notif-test-critical")
QTest.qWait(320)
toast_win = next((w for w in app.topLevelWindows() if w.objectName() == "yasbrutalist-toasts" and w.isVisible()), None)
assert toast_win is not None, "Notification toast stack window should appear when sending test toasts"
assert not toast_win.property("frameDocked"), "Floating toast stack should not be frameDocked when connectToFrame is false"
assert toast_win.property("joinedStack"), "Multiple toasts must connect together when connectedStack is enabled"
# Verify toast card finished its show animation cleanly (full opacity 1.0, never recreated by countdown ticks!)
toast_card0 = None
q_tc = [toast_win.contentItem()]
while q_tc:
    cur = q_tc.pop()
    if cur.objectName() == "toast-card-0":
        toast_card0 = cur
        break
    q_tc.extend(cur.childItems())
assert toast_card0 is not None and toast_card0.opacity() > 0.98, f"Toast card must animate to full opacity 1.0, got {toast_card0.opacity() if toast_card0 else None}"
if os.environ.get("SHELL_PREVIEWS"):
    toast_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "toast-preview.png"))
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "page-11-toasts.png"))
# Verify smooth animated single-toast dismissal
toast_ctrl = host.property("toastStack")
assert toast_ctrl is not None and evaluate(toast_ctrl, "toastCount").toInt() == 3
first_uid = evaluate(toast_ctrl, "uidAt(0)").toString()
evaluate(toast_ctrl, f'beginDismiss("{first_uid}")')
QTest.qWait(320)
assert evaluate(toast_ctrl, "toastCount").toInt() == 2, "Animated beginDismiss must remove toast cleanly"
# Now test FRAME-CONNECTED redesigned toasts (connectToFrame = true; bar-1 is a frame bar!)
scroll_to("notif-opt-connectToFrame")
hit("notif-opt-connectToFrame")
QTest.qWait(90)
assert evaluate(editor, "draft.notifications.connectToFrame").toBool()
toast_win_f = next((w for w in app.topLevelWindows() if w.objectName() == "yasbrutalist-toasts" and w.isVisible()), None)
assert toast_win_f is not None and toast_win_f.property("frameDocked"), "Toast stack must dock into frame when frame is enabled"
assert toast_win_f.property("shadowSize") == 0, "Frame-connected toast stack should sit flush without offset shadow"
if os.environ.get("SHELL_PREVIEWS"):
    toast_win_f.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "toast-frame-preview.png"))
lookup("settings-scroll").setProperty("contentY", 0)
QTest.qWait(40)
hit("notif-test-clear")
assert toast_ctrl.property("toastCount") == 2, "Keep both toasts mounted during their exit"
QTest.qWait(360)
assert not any(w.objectName() == "yasbrutalist-toasts" and w.isVisible() for w in app.topLevelWindows()), "Clear all must dismiss toast stack"
editor.setProperty("page", 11)
QTest.qWait(50)

# Page 23 remains a deep link to the Quick Control tab.
editor.setProperty("page", 23)
QTest.qWait(100)
assert lookup("quick-control-page").isVisible()
scroll_to("qc-scroll-step-slider")
qc_step_sl = lookup("qc-scroll-step-slider")
assert int(round(qc_step_sl.property("value"))) == 2
evaluate(qc_step_sl, "value = 6; subject.moved()")
QTest.qWait(40)
assert evaluate(editor, "draft.quickControl.scrollStep").toInt() == 6
evaluate(qc_step_sl, "value = 2; subject.moved()")
QTest.qWait(40)
assert evaluate(editor, "draft.quickControl.scrollStep").toInt() == 2
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "page-23-quick-control.png"))
scroll_to("qc-action-add-lock")
hit("qc-action-add-lock")
QTest.qWait(60)
assert evaluate(editor, "draft.quickControl.actions.includes('lock')").toBool()
# Test editing a built-in tile's icon and adding a custom launch entry
scroll_to("qc-action-edit-dnd")
hit("qc-action-edit-dnd")
QTest.qWait(60)
hit("dashboard-pick-icon-0")
hit("save-dashboard-launch")
QTest.qWait(60)
assert evaluate(editor, "draft.quickControl.shortcuts.some(s => s.id === 'dnd' && !!s.icon)").toBool()
scroll_to("qc-new-custom")
hit("qc-new-custom")
QTest.qWait(60)
evaluate(lookup("dashboard-launch-name"), 'text = "Terminal"')
evaluate(lookup("dashboard-launch-command"), 'text = "wt.exe"')
hit("dashboard-pick-icon-2")
hit("save-dashboard-launch")
QTest.qWait(60)
assert evaluate(editor, "draft.quickControl.shortcuts.some(s => s.id.startsWith('launch:') && s.name === 'Terminal' && s.command === 'wt.exe')").toBool()
custom_id = evaluate(editor, "draft.quickControl.shortcuts.find(s => s.name === 'Terminal').id").toString()
evaluate(lookup("controls-tab-6"), "clicked()")
QTest.qWait(80)
assert lookup("quick-add-" + custom_id).isVisible()
evaluate(lookup("controls-tab-23"), "clicked()")
QTest.qWait(80)
scroll_to("qc-reset-defaults")
hit("qc-reset-defaults")
QTest.qWait(60)
assert evaluate(editor, "draft.quickControl").isUndefined()
# Create a bar action, reuse it in the overlay, then reset just the overlay.
evaluate(lookup("controls-tab-6"), "clicked()")
QTest.qWait(80)
evaluate(lookup("cc-new-custom"), "clicked()")
QTest.qWait(80)
evaluate(lookup("dashboard-launch-name"), 'text = "Terminal"')
evaluate(lookup("dashboard-launch-command"), 'text = "wt.exe"')
evaluate(lookup("save-dashboard-launch"), "clicked()")
QTest.qWait(80)
shared_id = evaluate(editor, "draft.quickControl.shortcuts[0].id").toString()
assert lookup("size-" + shared_id).isVisible()
evaluate(lookup("controls-tab-23"), "clicked()")
QTest.qWait(80)
evaluate(lookup("qc-action-add-" + shared_id), "clicked()")
assert evaluate(editor, f'draft.quickControl.actions.includes("{shared_id}")').toBool()
evaluate(lookup("qc-reset-defaults"), "clicked()")
assert evaluate(editor, "draft.quickControl.shortcuts[0].command").toString() == "wt.exe"
evaluate(lookup("controls-tab-6"), "clicked()")
QTest.qWait(80)
assert lookup("size-" + shared_id).isVisible()
evaluate(lookup("control-center-settings"), f'deleteControl("{shared_id}")')
assert not evaluate(editor, f'draft.quickTiles.includes("{shared_id}")').toBool()

# Verify revamped 2-column Bar Right-Click Menu Studio (page 14): live canvas, instant feedback banner, templates, headers & remove confirmation
editor.setProperty("page", 14)
QTest.qWait(100)
bm_page = lookup("bar-menu-page")
assert bm_page.isVisible()
bm_init_count = evaluate(bm_page, "items.length").toInt()
scroll_to("bm-tpl-0")
hit("bm-tpl-0")
QTest.qWait(80)
assert evaluate(editor, "draft.barMenu.items.length").toInt() == bm_init_count + 1
assert evaluate(bm_page, "selectedItem.label").toString() == "Windows Terminal"
assert lookup("bm-status-banner").isVisible()
scroll_to("bm-add-header")
hit("bm-add-header")
QTest.qWait(70)
assert evaluate(editor, "draft.barMenu.items.length").toInt() == bm_init_count + 2
assert evaluate(bm_page, "selectedItem.type").toString() == "header"
# Remove the newly added header via Inspector Remove button + confirmation modal
scroll_to("bm-inspector-remove")
hit("bm-inspector-remove")
QTest.qWait(60)
assert lookup("settings-confirm").isVisible()
hit("confirm-accept")
QTest.qWait(60)
assert evaluate(editor, "draft.barMenu.items.length").toInt() == bm_init_count + 1
# Toggle visibility to verify clear VISIBLE / HIDDEN tag and high-contrast switch, then restore
bm_vis_before = lookup("bm-selected-vis-tag").property("label")
bm_vis_flipped = "HIDDEN" if bm_vis_before == "VISIBLE" else "VISIBLE"
scroll_to("bm-selected-enable")
hit("bm-selected-enable")
QTest.qWait(50)
assert lookup("bm-selected-vis-tag").property("label") == bm_vis_flipped
# Verify BarMenuPage icon buttons and right-tab buttons have zero padding & proper alignment
assert lookup("bm-right-tab-0").property("padding") == 0
bm_sel_idx = evaluate(bm_page, "selectedIndex").toInt()
assert lookup(f"bm-up-{bm_sel_idx}").property("padding") == 0
assert lookup(f"bm-down-{bm_sel_idx}").property("padding") == 0
assert lookup(f"bm-remove-{bm_sel_idx}").property("padding") == 0
if os.environ.get("SHELL_PREVIEWS"):
    lookup("settings-scroll").setProperty("contentY", 0)
    QTest.qWait(70)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "bar-menu-page.png"))
    lookup("settings-scroll").setProperty("contentY", 260)
    QTest.qWait(60)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "bar-menu-icons.png"))
    lookup("settings-scroll").setProperty("contentY", 0)
scroll_to("bm-selected-enable")
hit("bm-selected-enable")
QTest.qWait(50)
assert lookup("bm-selected-vis-tag").property("label") == bm_vis_before

# Verify dedicated Clipboard Settings page (page 10)
editor.setProperty("page", 10)
QTest.qWait(90)
hit("clip-max-items-200")
hit("clip-age-14")
scroll_to("clip-backdrop-mica")
hit("clip-backdrop-mica")
scroll_to("clip-click-outside")
hit("clip-click-outside")
QTest.qWait(60)
assert evaluate(editor, "draft.clipboard.maxItems").toInt() == 200
assert evaluate(editor, "draft.clipboard.maxAgeDays").toInt() == 14
assert evaluate(editor, "draft.clipboard.backdrop").toString() == "mica"
assert not evaluate(editor, "draft.clipboard.clickOutsideToClose").toBool()
# Re-enable clickOutsideToClose so we also test clicking empty space to auto-close later!
hit("clip-click-outside")
QTest.qWait(40)
assert evaluate(editor, "draft.clipboard.clickOutsideToClose").toBool()
if os.environ.get("SHELL_PREVIEWS"):
    lookup("settings-scroll").setProperty("contentY", 0)
    QTest.qWait(60)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "clipboard-settings.png"))

editor.setProperty("page", 4)
QTest.qWait(80)
hit("appearance-subtab-2")
QTest.qWait(60)
scroll_to("backdrop-mode-acrylic")
hit("backdrop-mode-acrylic")
QTest.qWait(80)
assert evaluate(editor, "draft.backdrop.mode").toString() == "acrylic"
assert evaluate(editor, "draft.backdrop.blur").toBool()
assert evaluate(host, "skin.barOpacity").toNumber() < 1.0
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "backdrop-acrylic.png"))
# Verify connected popup style option
scroll_to("popup-style-connected")
hit("popup-style-connected")
QTest.qWait(50)
assert evaluate(editor, "draft.popupStyle").toString() == "connected"
assert evaluate(host, "skin.popupConnected").toBool()
hit("popup-style-floating")
QTest.qWait(50)
assert not evaluate(host, "skin.popupConnected").toBool()
# Reset backdrop to none for the frame pixel-exact opacity check later, after verifying acrylic works
scroll_to("backdrop-mode-none")
hit("backdrop-mode-none")
QTest.qWait(60)
assert evaluate(editor, "draft.backdrop.mode").toString() == "none"
lookup("settings-scroll").setProperty("contentY", 0)
QTest.qWait(50)
evaluate(editor, "setValue(subject.draft, 'animation', 'Off')")
QTest.qWait(40)
assert evaluate(theme, "popup.openDuration").toInt() == 0
evaluate(editor, "setValue(subject.draft, 'animation', 'Fast')")
QTest.qWait(40)
assert 0 < evaluate(theme, "popup.openDuration").toInt() < 140
editor.setProperty("page", 3)
QTest.qWait(70)
# Verify Windhawk Windows 11 Taskbar Styler mode + preset switching + valid generated JSON
hit("dock-mode-windhawk")
QTest.qWait(90)
assert evaluate(editor, "draft.dock.taskbarMode").toString() == "windhawk"
assert not evaluate(editor, "draft.dock.enabled").toBool()
assert not evaluate(editor, "draft.dock.hideWindowsTaskbar ?? false").toBool()
scroll_to("wh-preset-acrylic")
hit("wh-preset-acrylic")
QTest.qWait(60)
scroll_to("wh-opt-showTray")
hit("wh-opt-showTray")
scroll_to("wh-opt-showWidgets")
hit("wh-opt-showWidgets")
QTest.qWait(60)
wh_json_txt = lookup("wh-json-preview").property("text")
wh_parsed = json.loads(wh_json_txt)
assert wh_parsed.get("theme") == "DockLike" and any("AcrylicBrush" in str(v) for v in wh_parsed.values()), wh_parsed
assert any("SystemTrayFrameGrid" in str(v) for v in wh_parsed.values()) and any("BackgroundSizing=OuterBorderEdge" in str(v) for v in wh_parsed.values())
scroll_to("wh-preset-floating")
hit("wh-preset-floating")
QTest.qWait(60)
if os.environ.get("SHELL_PREVIEWS"):
    lookup("settings-scroll").setProperty("contentY", 0)
    QTest.qWait(60)
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dock-windhawk.png"))
# Switch back to Yasbrutalist Dock mode for built-in dock checks
scroll_to("dock-mode-dock")
hit("dock-mode-dock")
QTest.qWait(70)
assert evaluate(editor, "draft.dock.taskbarMode").toString() == "dock"
hit("toggle-enabled")
assert evaluate(editor, "draft.dock.enabled").toBool()
assert lookup("toggle-hideWindowsTaskbar").isVisible()
assert not evaluate(editor, "draft.dock.hideWindowsTaskbar ?? false").toBool()
# Item 16: turning dock OFF must automatically turn hideWindowsTaskbar OFF!
evaluate(editor, "setValue(subject.draft.dock, 'hideWindowsTaskbar', true)")
assert evaluate(editor, "draft.dock.hideWindowsTaskbar").toBool()
hit("toggle-enabled")
QTest.qWait(50)
assert not evaluate(editor, "draft.dock.enabled").toBool()
assert not evaluate(editor, "draft.dock.hideWindowsTaskbar").toBool()
hit("toggle-enabled")
QTest.qWait(50)
assert evaluate(editor, "draft.dock.enabled").toBool()
# Item 15: Launcher & Everything Search sub-tab (subTab 1)
scroll_to("dock-subtab-1")
hit("dock-subtab-1")
QTest.qWait(70)
scroll_to("dock-launcher-pos-center")
hit("dock-launcher-pos-center")
assert evaluate(editor, "draft.dock.settings.Taskbar.launcherPosition").toString() == "center"
hit("dock-launcher-pos-start")
assert evaluate(editor, "draft.dock.settings.Taskbar.launcherPosition").toString() == "start"
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dock-launcher-tab.png"))
# Previews & Processes sub-tab (subTab 2)
scroll_to("dock-subtab-2")
hit("dock-subtab-2")
QTest.qWait(70)
assert lookup("dock-process-stats").isVisible()
if os.environ.get("SHELL_PREVIEWS"):
    editor.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dock-previews-tab.png"))
hit("apply")
QTest.qWait(60)
assert lookup("settings-confirm").isVisible()
hit("confirm-accept")
QTest.qWait(60)
# Saving keeps Shell Settings open and clears hasChanges cleanly!
assert editor.isVisible()
assert not evaluate(editor, "hasChanges").toBool()
assert editor.property("savedNotice") != ""
saved = yaml.safe_load(store.data[path])
assert len(saved["bars"]) == 4
assert saved["bars"]["dock"]["edge"] == "bottom"
assert saved["bars"]["dock"]["length"] == "100%"
assert saved["bars"]["bar-1"]["thickness"] == 64
assert store.data[path + ".bak"] == desktop_config
assert store.data["settings.yaml"] == store.data[path]
editor.close()
QTest.qWait(50)


def reopen():
    host.reopen()
    QTest.qWait(70)
    window = host.property("editor")
    window.resize(1140, 840)
    QTest.qWait(30)
    assert window and not window.property("fileError") and not window.property("message")
    return window


# YASB can rebuild the bars while keeping the engine and singletons alive.
first_save = store.data[path]
editor = reopen()
assert not evaluate(editor, "hasChanges").toBool()
assert evaluate(editor, "draft.dock.enabled").toBool(), "Dock reverted after Apply"
assert evaluate(editor, "draft.bars[1].title.toLowerCase()").toString() == "ab"
assert evaluate(editor, "draft.bars[1].settings.PowerMenu.iconSize").toInt() == 18
assert evaluate(editor, "draft.desktop[0].x").toInt() == 100
assert host.property("tileCount") == 1
assert host.property("hotzoneCount") >= 2
assert host.property("hotkeyCount") == 6  # 5 built-in + 1 custom Windows Terminal shortcut
assert "BrutHotkeys" in saved["bars"]["yasb-bar"]["widgets"]["left"]
# Verify BrutHotkeys widget exposes native Hotkey QObjects discoverable by YASB WidgetHotkeys
hk_widget = create("widgets/BrutHotkeys/BrutHotkeys.qml", bar=bar)
assert not hk_widget.property("shown") and hk_widget.implicitWidth() == 0
hk_clip = hk_widget.findChild(QObject, "hk-clipboardPlus")
hk_dash = hk_widget.findChild(QObject, "hk-dashboard")
hk_launch = hk_widget.findChild(QObject, "hk-launcher")
assert hk_clip and hk_clip.property("keys") == "alt+shift+x", hk_clip.property("keys") if hk_clip else None
assert hk_dash and hk_dash.property("keys") == "alt+shift+d", hk_dash.property("keys") if hk_dash else None
assert hk_launch and hk_launch.property("keys") == "alt+space", hk_launch.property("keys") if hk_launch else None
# Automatic floating admin shortcut prompt triggered by daemon needsAdmin message
def hit_in(name, win):
    item = lookup(name, win)
    assert item and item.isVisible(), name
    point = item.mapToScene(QPoint(round(item.width() / 2), round(item.height() / 2)))
    QTest.mouseClick(win, Qt.LeftButton, Qt.NoModifier, QPoint(round(point.x()), round(point.y())))
    QTest.qWait(50)

# Foreground elevated-window detection (works even when UIPI blocks key polling)
evaluate(host, """shortcutService.received('{"ready":true,"clipboardOwner":456}')""")
evaluate(host, """shortcutService.received('{"adminKeys":"524374"}')""")
evaluate(host, """shortcutService.received('{"needsAdmin":"*","adminPid":30752,"adminApp":"Wuthering Waves","hasPt":true,"x":10,"y":10}')""")
QTest.qWait(120)
auto_win = host.property("adminWindow")
assert auto_win is not None and auto_win.isVisible(), "Auto admin window prompt did not appear"
assert auto_win.objectName() == "shortcut-admin-window"
assert lookup("admin-heading", auto_win).property("text") == "Wuthering Waves is running as administrator", lookup("admin-heading", auto_win).property("text")
scr_geom = app.primaryScreen().geometry()
assert auto_win.x() >= scr_geom.left() and auto_win.x() + auto_win.width() <= scr_geom.right()
if os.environ.get("SHELL_PREVIEWS"):
    auto_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "admin-auto-window.png"))
hit_in("admin-dismiss", auto_win)
QTest.qWait(80)
assert host.property("adminWindow") is None
assert not host.property("ignoreAdminPrompts")
# Same app PID stays dismissed for this session; a different elevated app still prompts
evaluate(host, """shortcutService.received('{"needsAdmin":"*","adminPid":30752,"adminApp":"Wuthering Waves","hasPt":true,"x":10,"y":10}')""")
QTest.qWait(80)
assert host.property("adminWindow") is None, "Dismissed admin PID must not re-prompt immediately"
evaluate(host, """shortcutService.received('{"needsAdmin":"*","adminPid":9999,"adminApp":"Terminal","hasPt":true,"x":10,"y":10}')""")
QTest.qWait(120)
auto_win = host.property("adminWindow")
assert auto_win is not None and auto_win.isVisible()
assert lookup("admin-heading", auto_win).property("text") == "Terminal is running as administrator"
hit_in("admin-ignore", auto_win)
QTest.qWait(140)
assert host.property("adminWindow") is None
assert host.property("ignoreAdminPrompts")
assert "-IgnoreAdminPrompts" in list(evaluate(host, "shortcutService.command").toVariant()), evaluate(host, "shortcutService.command").toVariant()
evaluate(host, """shortcutService.received('{"needsAdmin":"*","adminPid":12345,"adminApp":"Other","hasPt":true,"x":10,"y":10}')""")
QTest.qWait(80)
assert host.property("adminWindow") is None, "Ignored session prompt must not reopen"
editor.setProperty("page", 9)
QTest.qWait(100)
scroll_to("hk-admin-resume")
assert lookup("hk-admin-resume").isVisible()
hit("hk-admin-resume")
QTest.qWait(140)
assert not host.property("ignoreAdminPrompts")
assert "-IgnoreAdminPrompts" not in list(evaluate(host, "shortcutService.command").toVariant()), evaluate(host, "shortcutService.command").toVariant()
# After Resume prompts, dismissed PIDs and action-specific HookCallback fallback both work again
evaluate(host, """shortcutService.received('{"adminKeys":"524374,65568"}')""")
evaluate(host, """shortcutService.received('{"needsAdmin":"clipboardPlus","hasPt":true,"x":10,"y":10}')""")
QTest.qWait(120)
auto_win = host.property("adminWindow")
assert auto_win is not None and auto_win.isVisible()
assert lookup("admin-heading", auto_win).property("text") == "Use Alt+Shift+X in administrator apps?", lookup("admin-heading", auto_win).property("text")
if os.environ.get("SHELL_PREVIEWS"):
    auto_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "admin-auto.png"))
hit_in("admin-dismiss", auto_win)
QTest.qWait(80)
evaluate(host, "shortcutService.finished(0)")
editor.setProperty("page", 0)
QTest.qWait(60)
evaluate(editor, "draft.desktop[0].x = 77")
evaluate(editor, "draft.bars[1].settings.PowerMenu.iconSize = 20")
editor.refresh()
hit("apply")
QTest.qWait(60)
hit("confirm-accept")
QTest.qWait(60)
assert editor.isVisible() and not evaluate(editor, "hasChanges").toBool()
editor.close()
QTest.qWait(50)
assert store.data[path + ".bak"] == first_save
second_save = store.data[path]
metadata = json.loads(second_save.splitlines()[0].removeprefix("# Yasbrutalist v1 "))
assert metadata["desktop"][0]["x"] == 77
assert metadata["bars"][1]["settings"]["PowerMenu"]["iconSize"] == 20
assert metadata["dock"]["enabled"]

# A real concurrent change must leave the draft, file and backup intact, even
# if another bar has already picked up the new config in this engine.
editor = reopen()
evaluate(editor, "draft.desktop[0].x = 90")
editor.refresh()
store.data[path] = first_save
host.refreshSource()
hit("apply")
QTest.qWait(60)
hit("confirm-accept")
QTest.qWait(60)
assert "changed while" in editor.property("message")
assert evaluate(editor, "draft.desktop[0].x").toInt() == 90
assert store.data[path] == first_save and store.data[path + ".bak"] == first_save
editor.reloadFile()
assert not editor.property("message")
assert evaluate(editor, "draft.desktop[0].x").toInt() == 100
editor.close()
QTest.qWait(50)

# If the file changed while the editor was closed, the next open reads it.
store.data[path] = second_save
editor = reopen()
assert evaluate(editor, "draft.desktop[0].x").toInt() == 77
assert not evaluate(editor, "hasChanges").toBool()
editor.close()
QTest.qWait(50)
assert not host.property("editor")
assert store.data[path + ".bak"] == first_save

# Simulate YASB recreating its QML engine after the config write.
for w in list(app.topLevelWindows()):
    if w.isVisible():
        w.hide()
QTest.qWait(80)
_old_engine = engine
_old_refs = [bar, context, theme, host, hk_widget]
engine = QQmlEngine()
engine.warnings.connect(lambda messages: errors.extend(m.toString() for m in messages))
engine.addImportPath(str(base))
theme = create("themes/neobrutal.qml")
context = create(yasb / "BarContext.qml", theme=theme, widgets=widgets)
bar = create("layouts/neobrutal.qml", context=context, width=1080, height=48)
context2 = create(yasb / "BarContext.qml", theme=theme, name="bar-1", edge="right", widgets=widgets)
bar2 = create("layouts/neobrutal.qml", context=context2, width=saved["bars"]["bar-1"]["thickness"], height=1080)
surface = QQuickWindow()
surface.resize(1080, 1080)
bar.setParentItem(surface.contentItem())
bar2.setParentItem(surface.contentItem())
surface.show()
QTest.qWait(100)
host2 = create(bridge, bar=bar2)
# The cache singleton belongs to the replacement engine after reload.
cache_comp = QQmlComponent(engine)
cache_comp.setData(b'import QtQuick\nimport "widgets/Media"\nQtObject { readonly property var store: LyricsStore }', QUrl.fromLocalFile(str(root / "probe.qml")))
lprobe = cache_comp.create()
lstore = lprobe.property("store")
assert evaluate(host2, "editor.draft.dock.enabled").toBool()
assert evaluate(host2, "editor.draft.desktop[0].x").toInt() == 77
assert host2.property("tileCount") == 1
assert evaluate(bar2, "mode").toString() == "frame"
assert evaluate(bar2, "cross").toInt() == 64
assert evaluate(bar2, "inset").toInt() == 0
assert evaluate(bar2, "chipGap").toInt() == 12
assert evaluate(bar2, "chipCrossPos").toInt() == 8
assert evaluate(bar2, "chipCrossSize").toInt() == 52
assert evaluate(bar2, "ink").toString() == "#cc2288"
assert evaluate(host2, "testMatugen()").toBool()
assert evaluate(host2, "wallpapers.nextShared()").toBool()
assert evaluate(host2, "wallpapers.sharedLib.lastSetPath").toString().endswith(".jpg")
assert evaluate(host2, "wallpapers.sharedLib.transition").toString() != "circle"
# Slow native image decode must not let a second transition interrupt the first.
wp = host2.property("wallpapers")
assert evaluate(wp, "activeStep === null").toBool()
evaluate(wp, "queueTimer.stop()")
evaluate(wp, "sharedLib.deferCommit = true")
assert evaluate(wp, 'applyToScreens(subject.sharedLib, "first", [], 100, "zoom")').toBool()
assert evaluate(wp, 'applyToScreens(subject.sharedLib, "stale", [], 100, "zoom")').toBool()
assert evaluate(wp, 'applyToScreens(subject.sharedLib, "latest", [], 100, "zoom")').toBool()
assert evaluate(wp, "pendingQueue.length").toInt() == 1
assert evaluate(wp, "sharedLib.lastSetPath").toString() == "first"
evaluate(wp, 'sharedLib.wallpaperSet("first")')
assert evaluate(wp, "queueTimer.running").toBool()
evaluate(wp, "sharedLib.deferCommit = false")
QTest.qWait(evaluate(wp, "queueTimer.interval").toInt() + 100)
assert evaluate(wp, "sharedLib.lastSetPath").toString() == "latest"
assert not evaluate(wp, 'applyToScreens(subject.sharedLib, "bad", [99], 100, "")').toBool()
evaluate(wp, "queueTimer.stop()")
before_scan = evaluate(wp, "sharedLib.refreshed").toInt()
evaluate(wp, "sharedLib.scanning = true")
evaluate(wp, 'nextFromShortcut(subject.screens[0].name)')
QTest.qWait(200)
assert evaluate(wp, "sharedLib.lastSetPath").toString() == "latest"
evaluate(wp, "sharedLib.scanning = false")
QTest.qWait(400)
assert evaluate(wp, "sharedLib.refreshed").toInt() == before_scan + 1
assert evaluate(wp, "config.shared.randomPool.includes(subject.sharedLib.transition)").toBool()
assert evaluate(wp, "sharedLib.transitionDuration").toInt() == evaluate(wp, "config.shared.duration").toInt() > 0
assert evaluate(wp, "sharedLib.lastSetPath").toString().endswith(".jpg")
assert evaluate(host2, "editor.draft.desktop[0].format").toString() == "hh.mm"
assert evaluate(host2, "editor.bar.settings.BrutClock.format").toString() == "hh.mm.ss"
clock = create("widgets/BrutClock/BrutClock.qml", bar=bar)
evaluate(clock, "settings.format = 'hh.mm.ss'")
assert clock.property("text").count(".") == 2

# Verify BrutClock at the bottom of a vertical left bar stays strictly within screen bounds on FIRST open.
left_ctx = create(yasb / "BarContext.qml", theme=theme, name="yasb-bar", edge="left", widgets={
    "right": [{"name": "BrutClock", "url": QUrl.fromLocalFile(str(root / "widgets/BrutClock/BrutClock.qml"))}]
})
left_bar = create("layouts/neobrutal.qml", context=left_ctx, width=48, height=900)
left_win = QQuickWindow()
left_win.resize(48, 900)
left_win.setPosition(0, 0)
left_bar.setParentItem(left_win.contentItem())
left_win.show()
QTest.qWait(120)
fresh_clock = create("widgets/BrutClock/BrutClock.qml", bar=left_bar)
fresh_clock.setParentItem(left_win.contentItem())
fresh_clock.setX(8)
fresh_clock.setY(840)
fresh_clock.setWidth(32)
fresh_clock.setHeight(44)
QTest.qWait(40)
fresh_clock.togglePopup()
QTest.qWait(260)
clock_popup = fresh_clock.findChild(QObject, "clock-popup")
assert clock_popup and clock_popup.property("visible")
assert fresh_clock.property("popupOpen") is True
# Item 2: Clock popup must NOT contain 12/24, Dashboard or Settings buttons
assert clock_popup.findChild(QObject, "clock-toggle-24h") is None
assert clock_popup.findChild(QObject, "clock-open-dashboard") is None
assert clock_popup.findChild(QObject, "clock-open-settings") is None
# Item 26: Clock bar text always matches bar orientation (stacked on vertical bar); orientation controls popup layout
assert "\n" in fresh_clock.property("text")
evaluate(fresh_clock, "settings.orientation = 'horizontal'")
QTest.qWait(30)
assert "\n" in fresh_clock.property("text")
evaluate(fresh_clock, "settings.orientation = 'auto'")
scr = left_win.screen()
virt_y = scr.virtualGeometry().y()
avail_h = scr.availableGeometry().height()
pop_y = clock_popup.property("y")
pop_h = clock_popup.property("height")
assert pop_y >= virt_y and (pop_y + pop_h) <= virt_y + avail_h, (pop_y, pop_h, virt_y, avail_h)
# The backdrop must cover the visible surface even when the calendar scrolls.
assert clock_popup.property("backdropItem") is not None
assert clock_popup.findChild(QObject, "clock-world-grid") is None
# Item 2: Verify long custom format ("hh:mm AP [dd/MM/yy]") fits cleanly and NEVER bleeds behind the analog clock dial!
evaluate(fresh_clock, 'settings.format = "hh:mm AP [dd/MM/yy]"')
QTest.qWait(90)
cpop_win = next((w for w in app.topLevelWindows() if w.title() == "Clock" and w.isVisible()), None)
assert cpop_win is not None, "Clock popup window should be capturable"
evaluate(lookup("clock-calendar-sync", cpop_win), "clicked()")
assert lookup("calendar-name", cpop_win)
evaluate(lookup("clock-calendar-sync", cpop_win), "clicked()")
hero_time = None
analog_dial = None
q_clk = [cpop_win.contentItem()]
while q_clk:
    cur = q_clk.pop()
    if cur.objectName() == "clock-hero-time":
        hero_time = cur
    elif cur.objectName() == "clock-analog-dial":
        analog_dial = cur
    q_clk.extend(cur.childItems())
assert hero_time is not None and analog_dial is not None
ht_right = hero_time.mapToScene(QPoint(round(hero_time.width()), 0)).x()
ad_left = analog_dial.mapToScene(QPoint(0, 0)).x()
assert ht_right <= ad_left + 1, f"Long clock format overflowed behind analog dial: hero right={ht_right}, dial left={ad_left}"
if os.environ.get("SHELL_PREVIEWS"):
    cpop_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "clock-popup.png"))
# Item 26: Clock popup orientation = "horizontal" renders wide 2-column landscape popup!
evaluate(fresh_clock, 'settings.orientation = "horizontal"')
QTest.qWait(90)
assert cpop_win.width() > 650, f"Horizontal clock popup must widen into 2-column layout, got {cpop_win.width()}"
if os.environ.get("SHELL_PREVIEWS"):
    cpop_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "clock-popup-wide.png"))
evaluate(fresh_clock, 'settings.orientation = "vertical"')
evaluate(fresh_clock, 'settings.format = "HH:mm"')
QTest.qWait(40)
fresh_clock.togglePopup()
# Item 10: Clock clickAction defaults to "dashboard" and opens Dashboard directly!
assert evaluate(fresh_clock, "settings.clickAction").toString() == "dashboard"
fresh_clock.activatePrimary()
QTest.qWait(120)
clk_dash = next((w for w in app.topLevelWindows() if w.objectName() == "top-dashboard-drawer" and w.isVisible()), None)
assert clk_dash is not None, "Clock clickAction=dashboard must open Dashboard"
clk_dash.closeDashboard()
left_win.hide()
QTest.qWait(60)
assert evaluate(bar2, "shapes.islands.length").toInt() == 0
assert evaluate(bar2, "leftSlot.contentLength").toInt() == 20
assert evaluate(bar2, "chipFillFor(subject.shapes.chips[0].key)").toString() == "#abcdef"
assert evaluate(bar2, "leftSlot.content.children[0].item.settings.textColor").toString() == "#102030"
assert evaluate(bar, "leftSlot.contentLength").toInt() == 15
items = []
for panel in [bar, bar2]:
    for name in ["Performance", "Gpu", "Disk", "Cpu", "Memory", "ActiveWindow"]:
        item = create(f"widgets/{name}/{name}.qml", bar=panel)
        items.append(item)
        item.setParentItem(surface.contentItem())
        if name == "ActiveWindow":
            item.toggle()
            assert evaluate(item, "target.hwnd").toInt() == 1
            item.toggle()
            # Item 25: ActiveWindow idle placeholder text & icon when no window is active
            evaluate(item, "settings.showEmpty = true")
            evaluate(item, 'settings.emptyText = "Desktop"')
            evaluate(item, 'settings.emptyIcon = "\\ue7f4"')
            aw_tracker = next(c for c in item.children() if c.property("hasWindow") is not None)
            aw_tracker.setProperty("hasWindow", False)
            QTest.qWait(30)
            assert item.property("shown") and item.implicitWidth() > 0
            assert item.findChild(QObject, "active-window-label").property("text") == "Desktop"
            aw_tracker.setProperty("hasWindow", True)
            evaluate(item, "settings.showEmpty = false")
            continue
        if name == "Performance":
            for key in ["gpu", "vram", "disk"]:
                evaluate(item, f"settings.{key} = true")
            evaluate(item, "settings.gpus = [0, 1]")
            evaluate(item, 'settings.drives = ["C", "G"]')
            QTest.qWait(40)
            assert evaluate(item, "series.vram.value").toInt() == 25
            assert evaluate(item, "series['gpu-0'].value").toInt() == 49
            assert evaluate(item, "series['gpu-1'].value").toInt() == 56
            assert evaluate(item, "series['disk-C'].value").toInt() == 72
            assert evaluate(item, "series['disk-G'].value").toInt() == 44
            assert evaluate(item, "metrics.length").toInt() == 8
            evaluate(item, 'settings.sensors=({gpu1Temp:{enabled:true},gpu0Power:{enabled:true,mode:"graph + text",scale:50},cpuTemp:{enabled:true}})')
            QTest.qWait(50)
            evaluate(item, 'settings.gpuStyles = ({"1": {mode:"ring + text"}})')
            assert find_w(item, "sensor-gpu1Temp").property("mode") == "ring + text"
            evaluate(item, 'settings.gpuStyles = ({}); subject.settings.gpuMode = "ring"')
            assert find_w(item, "sensor-gpu1Temp").property("mode") == "ring"
            assert find_w(item, "sensor-gpu0Power").property("mode") == "graph + text"
            evaluate(item, 'settings.gpuMode = "inherit"')
            assert find_w(item, "sensor-gpu1Temp").property("label") == "59°C"
            assert find_w(item, "sensor-gpu0Power").property("label") == "75W"
            assert find_w(item, "sensor-gpu0Power").property("percent") == 100
            assert find_w(item, "sensor-cpuTemp").property("label") == "N/A"
            assert evaluate(item, "barMeters.map(x => x.id).join(',')").toString() == (
                "cpu,cpuTemp,memory,gpu-0,gpu0Power,gpu-1,gpu1Temp,vram-0,vram-1,disk-C,disk-G")
            evaluate(item, 'settings.cpuMode="value only"')
            QTest.qWait(40)
            meter = find_w(item, "usage-cpu")
            assert meter.property("mode") == "value only"
            assert find_w(item, "sensor-cpuTemp").property("mode") == "value only"
            assert [c.property("text") for c in meter.childItems() if c.isVisible() and c.property("text")] == [meter.property("label")]
            evaluate(item, 'settings.cpuMode="inherit"')
            evaluate(item, "settings.sensors=({})")
            if panel is bar:
                # Verify extractProcesses handles wrapped JSON object, JSON string, and ignores blank {} objects
                assert evaluate(item, "extractProcesses({}).length").toInt() == 0
                assert evaluate(item, 'extractProcesses(\'{"ok":true,"items":[{"pid":202,"name":"code","ram":312.4,"cpu":8.1,"started":"11:02:14"}]}\')[0].name').toString() == "code"
                item.toggle()
                QTest.qWait(80)
                item.setProperty("activeTab", 1)
                evaluate(item, 'processes = subject.extractProcesses({ok:true, items:[{pid:100,name:"yasb",ram:128,cpu:4.2,started:"10:15:00"},{pid:204,name:"firefox",ram:640,cpu:11.6,started:"10:18:22"},{pid:312,name:"code",ram:418,cpu:6.4,started:"10:21:09"}]})')
                QTest.qWait(60)
                assert evaluate(item, "processes.length").toInt() == 3
                proc_window = next(w for w in app.topLevelWindows() if w.title() == "System monitor" and w.isVisible())
                proc_view = lookup("process-monitor", proc_window)
                evaluate(lookup("proc-sort-ram", proc_window), "clicked()")
                assert evaluate(proc_view, "rows[0].name").toString() == "firefox"
                proc_search = lookup("proc-search", proc_window)
                proc_search.setProperty("text", "312")
                assert evaluate(proc_view, "rows.length").toInt() == 1
                proc_search.setProperty("text", "")
                evaluate(lookup("proc-pause", proc_window), "clicked()")
                assert proc_view.property("paused")
                evaluate(proc_view, 'choose({pid:312, name:"code", ticks:"123"})')
                evaluate(lookup("proc-end", proc_window), "clicked()")
                assert proc_view.property("confirming")
                evaluate(lookup("proc-clear", proc_window), "clicked()")
                assert not proc_view.property("confirming")
                evaluate(lookup("proc-pause", proc_window), "clicked()")
                if os.environ.get("SHELL_PREVIEWS"):
                    perf_win = next(w for w in app.topLevelWindows() if w.title() == "System monitor" and w.isVisible())
                    perf_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "perf-processes.png"))
                item.setProperty("activeTab", 0)
                QTest.qWait(50)
                assert find_w(proc_window.contentItem(), "process-monitor") is None
                if os.environ.get("SHELL_PREVIEWS"):
                    perf_win = next(w for w in app.topLevelWindows() if w.title() == "System monitor" and w.isVisible())
                    perf_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "perf-overview.png"))
                item.toggle()
                QTest.qWait(40)
        for mode in ["icon + text", "ring", "ring + text", "graph", "graph + text", "icon", "text"]:
            evaluate(item, f'settings.display = "{mode}"')
            QTest.qWait(20)
            assert item.implicitHeight() > 0 and item.implicitWidth() > 0, (name, mode)
            if panel is bar2:
                assert item.implicitWidth() <= 34, (name, mode, item.implicitWidth())
            else:
                assert item.implicitHeight() <= 26, (name, mode, item.implicitHeight())
    for name in ["Media", "Lyrics", "SpeakerWave", "Visualizer", "ControlCenter", "Bluetooth", "Display", "Accessibility", "AirplaneMode", "Systray", "Clipboard", "Notes", "Tasks", "Weather", "WallpaperChooser"]:
        item = create(f"widgets/{name}/{name}.qml", bar=panel)
        items.append(item)
        item.setParentItem(surface.contentItem())
        QTest.qWait(40)
        assert item.implicitWidth() > 0 and item.implicitHeight() > 0
        if name == "ControlCenter" and panel is bar:
            cc_generic = find_w(item, "cc-generic-icon")
            assert cc_generic is not None and cc_generic.isVisible(), "ControlCenter should show generic icon when all indicators are off"
            # Verify no phantom Grid columnSpacing shifts the generic icon left
            assert abs(item.implicitWidth() - cc_generic.implicitWidth()) <= 1, (item.implicitWidth(), cc_generic.implicitWidth())
            evaluate(item, "settings.showNetwork = true; subject.settings.showVolume = true; subject.settings.showVolumePercent = true; subject.settings.showBluetooth = true; subject.settings.showBattery = true; subject.settings.showBatteryPercent = true")
            QTest.qWait(50)
            assert not cc_generic.isVisible(), "ControlCenter generic icon should hide once indicators are enabled"
            assert find_w(item, "cc-network-icon") is not None
            assert find_w(item, "cc-volume-group") is not None
            assert find_w(item, "cc-volume-percent") is not None
            assert find_w(item, "cc-bluetooth-icon") is not None
            assert find_w(item, "cc-battery-group") is not None
            cc_bat_pct = find_w(item, "cc-battery-percent")
            assert cc_bat_pct is not None and "%" in str(cc_bat_pct.property("text"))
            evaluate(item, "settings.showNetwork = false; subject.settings.showVolume = false; subject.settings.showVolumePercent = false; subject.settings.showBluetooth = false; subject.settings.showBattery = false; subject.settings.showBatteryPercent = false")
            QTest.qWait(40)
            assert cc_generic.isVisible(), "ControlCenter should fall back to generic icon when all indicators are turned off"
        if name in ("Bluetooth", "Display", "Accessibility", "AirplaneMode") and panel is bar:
            item.togglePopup()
            QTest.qWait(70)
            expected_title = {"Bluetooth": "Bluetooth", "Display": "Display projection", "Accessibility": "Accessibility", "AirplaneMode": "Airplane mode"}[name]
            w_pop = next((w for w in app.topLevelWindows() if w.title() == expected_title and w.isVisible()), None)
            assert w_pop is not None, f"{name} popup should open"
            item.togglePopup()
            QTest.qWait(40)
        if name == "Systray" and panel is bar:
            item.openPopup()
            QTest.qWait(90)
            st_win = next((w for w in app.topLevelWindows() if w.title() == "Systray" and w.isVisible()), None)
            assert st_win is not None, "Systray popup should open"
            pin_btn = lookup("systray-pin-mode", st_win)
            evaluate(pin_btn, "clicked()")
            QTest.qWait(60)
            assert evaluate(item, "pinMode").toBool() is True
            assert lookup("systray-pinned-section", st_win).isVisible()
            if os.environ.get("SHELL_PREVIEWS"):
                st_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "systray-pin-mode.png"))
            # Pin unpinned tray icon 201 (Steam) onto the bar and verify it moves from unpinned -> pinned
            assert evaluate(item, "pinnedCount").toInt() == 1 and evaluate(item, "unpinnedCount").toInt() == 2
            pin_201 = lookup("tray-pin-btn-201", st_win)
            QTest.mouseClick(st_win, Qt.LeftButton, Qt.NoModifier, pin_201.mapToScene(QPoint(8, 8)).toPoint())
            QTest.qWait(60)
            assert evaluate(item, "pinnedCount").toInt() == 2 and evaluate(item, "unpinnedCount").toInt() == 1
            # Unpin 201 back to the popup
            QTest.mouseClick(st_win, Qt.LeftButton, Qt.NoModifier, lookup("tray-pin-btn-201", st_win).mapToScene(QPoint(8, 8)).toPoint())
            QTest.qWait(60)
            assert evaluate(item, "pinnedCount").toInt() == 1 and evaluate(item, "unpinnedCount").toInt() == 2
            evaluate(pin_btn, "clicked()")
            QTest.qWait(40)
            assert evaluate(item, "pinMode").toBool() is False
            item.togglePopup()
            QTest.qWait(50)
        if name == "Weather" and panel is bar:
            item.togglePopup()
            QTest.qWait(100)
            w_win = next(w for w in app.topLevelWindows() if w.title() == "Weather" and w.isVisible())
            w_pop = item.findChild(QObject, "weather-popup")
            assert w_pop is not None
            # Verify interactive hourly temperature curve + scrubber
            assert find_w(w_win.contentItem(), "weather-temp-canvas") is not None
            w_scrub = find_w(w_win.contentItem(), "weather-hour-scrub")
            w_flick = find_w(w_win.contentItem(), "weather-hour-flick")
            assert w_scrub is not None and w_flick is not None
            # Verify mouse drag actually pans the hourly temperature graph smoothly!
            drag_start = w_scrub.mapToScene(QPoint(round(w_scrub.width() * 0.75), round(w_scrub.height() * 0.5))).toPoint()
            drag_end = w_scrub.mapToScene(QPoint(round(w_scrub.width() * 0.25), round(w_scrub.height() * 0.5))).toPoint()
            QTest.mousePress(w_win, Qt.LeftButton, Qt.NoModifier, drag_start)
            QTest.mouseMove(w_win, drag_end)
            QTest.mouseRelease(w_win, Qt.LeftButton, Qt.NoModifier, drag_end)
            QTest.qWait(60)
            assert w_flick.property("contentX") > 10, f"Mouse drag must pan hourly graph, got contentX={w_flick.property('contentX')}"
            w_flick.setProperty("contentX", 0)
            w_pop.setProperty("selectedHour", 2)
            QTest.qWait(70)
            if os.environ.get("SHELL_PREVIEWS"):
                w_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "weather-popup.png"))
            # Switch to Detailed Forecast tab and expand Day 0 collapsible accordion
            w_pop.setProperty("activeTab", 1)
            QTest.qWait(90)
            w_pop.setProperty("expandedDay", 0)
            QTest.qWait(90)
            day0_details = find_w(w_win.contentItem(), "weather-day-details-0")
            assert day0_details is not None and day0_details.isVisible(), "Detailed forecast Day 0 accordion must expand"
            if os.environ.get("SHELL_PREVIEWS"):
                w_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "weather-detailed.png"))
            w_pop.setProperty("activeTab", 0)
            item.togglePopup()
        if name == "WallpaperChooser" and panel is bar:
            item.openChooser()
            QTest.qWait(100)
            wp_win = next(w for w in app.topLevelWindows() if w.title() == "Wallpaper chooser" and w.isVisible())
            assert wp_win.property("expanded") and not wp_win.property("strip")
            wp_grid = find_w(wp_win.contentItem(), "wp-picker-grid")
            assert wp_grid is not None
            cw = wp_grid.property("cardW")
            ch = wp_grid.property("cardH")
            assert abs((cw - 20) / max(1, ch - 20) - (16.0 / 9.0)) < 0.12, (cw, ch)
            if os.environ.get("SHELL_PREVIEWS"):
                wp_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "wallpaper-picker.png"))
            evaluate(find_w(wp_win.contentItem(), "wp-aspect"), "clicked()")
            assert wp_win.property("fitImage") is True
            evaluate(find_w(wp_win.contentItem(), "wp-aspect"), "clicked()")
            library = wp_win.findChild(QObject, "wallpaper-picker-library")
            sample = library.property("images")
            library.setProperty("images", [{"path": wp_a, "name": f"Wall {i}"} for i in range(1001)])
            QTest.qWait(30)
            assert wp_grid.property("count") == 48
            wp_win.moveSelection(47)
            wp_win.moveSelection(1)
            assert wp_win.property("pageIndex") == 1 and wp_win.property("localIndex") == 0
            wp_win.turnPage(19)
            assert wp_grid.property("count") == 41 and wp_win.property("selectedIndex") == 960
            wp_win.setProperty("query", "Wall 1000")
            assert wp_grid.property("count") == 1 and wp_win.property("selectedIndex") == 0
            wp_win.setProperty("query", "")
            library.setProperty("images", sample)
            wp_win.closePicker()
            QTest.qWait(40)
            assert wp_grid.property("count") == 0
        if name == "Clipboard" and panel is bar:
            item.togglePopup()
            QTest.qWait(60)
            assert evaluate(item, "recordText('https://github.com/Dadangdut33/yasbrutalist')").toBool()
            assert evaluate(item, "recordText('#ff7a45')").toBool()
            assert evaluate(item, "recordText('const ok = true;\\nfunction run() { return ok }')").toBool()
            assert evaluate(item, "recordText('Hello from Yasbrutalist clipboard!')").toBool()
            QTest.qWait(50)
            if os.environ.get("SHELL_PREVIEWS"):
                c_win = next(w for w in app.topLevelWindows() if w.title() == "Clipboard" and w.isVisible())
                c_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "clipboard-popup.png"))
            item.togglePopup()
        if name == "Notes" and panel is bar:
            item.togglePopup()
            QTest.qWait(50)
            item.startNew()
            item.setProperty("draftText", "Quick brutalist note\nLine two")
            item.saveActiveDraft()
            QTest.qWait(50)
            if os.environ.get("SHELL_PREVIEWS"):
                n_win = next(w for w in app.topLevelWindows() if w.title() == "Notes" and w.isVisible())
                n_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "notes-popup.png"))
            item.togglePopup()
        if name == "Tasks" and panel is bar:
            item.togglePopup()
            QTest.qWait(60)
            t_win = next(w for w in app.topLevelWindows() if w.title() == "Tasks" and w.isVisible())
            q = [t_win.contentItem()]
            t_in = None
            while q:
                cur = q.pop()
                if cur.objectName() == "tasks-input":
                    t_in = cur
                    break
                q.extend(cur.childItems())
            assert t_in is not None
            assert item.property("settings").property("showPomodoro") is False
            focus_btn = None
            qf = [t_win.contentItem()]
            while qf:
                cur = qf.pop()
                if cur.objectName() == "tasks-focus-toggle":
                    focus_btn = cur
                    break
                qf.extend(cur.childItems())
            assert focus_btn is None or not focus_btn.isVisible(), "Pomodoro card must be hidden in Tasks by default"
            t_in.setProperty("text", "Ship Yasbrutalist update")
            item.setProperty("newPriority", 2)
            item.submitTask()
            QTest.qWait(60)
            if os.environ.get("SHELL_PREVIEWS"):
                t_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "tasks-popup.png"))
            item.togglePopup()
        if name == "Visualizer":
            item.togglePlayer()
            QTest.qWait(60)
            assert evaluate(item, "children[0].item.playerVisible").toBool()
            item.togglePlayer()
            # Test hiding when audio stops playing (hideIdle) and when no media is playing (hideNoMedia)
            audio_src = item.findChild(QObject, "visualizer-audio")
            media_src = item.findChild(QObject, "visualizer-media")
            audio_src.setProperty("playing", False)
            QTest.qWait(20)
            assert item.implicitWidth() == 0 and item.implicitHeight() == 0 and not item.property("shown")
            evaluate(item, "settings.hideIdle = false")
            assert item.implicitWidth() > 0 and item.implicitHeight() > 0
            evaluate(item, "settings.hideNoMedia = true")
            media_src.setProperty("playing", False)
            QTest.qWait(20)
            assert item.implicitWidth() == 0 and item.implicitHeight() == 0
            media_src.setProperty("playing", True)
            audio_src.setProperty("playing", True)
            evaluate(item, "settings.hideIdle = true")
            evaluate(item, "settings.hideNoMedia = false")
            QTest.qWait(20)
            assert item.implicitWidth() > 0 and item.implicitHeight() > 0
        if name == "Lyrics":
            evaluate(item, "settings.maxWidth = 220")
            evaluate(item, "settings.fixedWidth = true")
            QTest.qWait(30)
            if panel is bar:
                assert abs(item.implicitWidth() - 220) <= 2
                item.togglePopup()
                QTest.qWait(70)
                lp_win = next(w for w in app.topLevelWindows() if w.title() == "Lyrics" and w.isVisible())
                if os.environ.get("SHELL_PREVIEWS"):
                    lp_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "bar-lyrics-popup.png"))
                item.togglePopup()
                QTest.qWait(240)
            evaluate(item, "settings.hideEmpty = true")
            bar_player = item.findChild(QObject, "bar-lyrics-player")
            assert item.property("shown") and item.implicitWidth() > 0
            bar_player.setProperty("title", "")
            bar_player.setProperty("artist", "")
            assert item.property("shown") and not item.property("canFetch")
            assert item.property("displayText") == bar_player.property("appName")
            bar_player.setProperty("available", False)
            assert not item.property("shown") and item.implicitWidth() == 0
            bar_player.setProperty("available", True)
            bar_player.setProperty("playing", False)
            assert not item.property("shown")
            bar_player.setProperty("title", "Waiting for manual search")
            assert item.property("shown")
            evaluate(item, "settings.hidePaused = true")
            assert not item.property("shown")
            bar_player.setProperty("playing", True)
            assert item.property("shown") and item.property("canFetch")
            assert item.property("displayText") == "Waiting for manual search"
            lstore._setInFlight(item.property("cKey"), True)
            assert item.property("loading") and item.property("shown")
            lstore._setInFlight(item.property("cKey"), False)
            evaluate(item, "settings.hidePaused = false")
            bar_player.setProperty("artist", "Test artist")
            if panel is bar:
                item.setWidth(180)
                item.setHeight(32)
                bar_player.setProperty("title", "Scrolling demo")
                lstore._putManual(item.property("bKey"), {"status":"found", "syncedLyrics":"[00:00.00]" + "Unbroken" * 8})
                QTest.qWait(50)
                bartext = item.findChild(QObject, "bar-lyrics-text")
                clip = item.findChild(QObject, "bar-lyrics-clip")
                assert clip.property("marquee"), (clip.width(), item.property("displayText"))
                assert not bartext.property("truncated")
                QTest.qWait(1400)
                assert bartext.x() < 0, (item.property('displayText'), bartext.x())
                bar_player.setProperty("title", "No lyrics yet")
                assert item.property("displayText") == "No lyrics yet"
                evaluate(item, 'settings.missingText = "hide"')
                assert not item.property("shown")
                evaluate(item, 'settings.missingText = "track"')
                bar_player.setProperty("playing", False)
                assert item.property("verticalIconOnly")
        if name == "Media":
            evaluate(item, 'settings.controls = "all"')
            evaluate(item, 'settings.verticalTitle = true')
            QTest.qWait(60)
            if panel is bar2:
                assert item.implicitHeight() > 82 and item.implicitWidth() < 32
            if panel is bar:
                evaluate(item, 'settings.popupLayout = "compact"')
                evaluate(item, 'settings.showLyrics = true')
                evaluate(item, 'settings.popupWidth = 360')
                item.togglePopup(item)
                QTest.qWait(100)
                mp_win = next(w for w in app.topLevelWindows() if w.title() == "Now playing" and w.isVisible())
                q_mp = [mp_win.contentItem()]
                mp_vol = None; mp_lyr = None; mp_cmp = None
                while q_mp:
                    cur = q_mp.pop()
                    if cur.objectName() == "media-volume-row": mp_vol = cur
                    elif cur.objectName() == "media-popup-lyrics": mp_lyr = cur
                    elif cur.objectName() == "media-compact-layout": mp_cmp = cur
                    q_mp.extend(cur.childItems())
                assert mp_cmp is not None and mp_cmp.isVisible(), "Compact Media popup layout must be visible"
                assert mp_vol is not None and mp_lyr is not None
                src_btn = lookup("media-source-picker", mp_win)
                evaluate(src_btn, "clicked()")
                QTest.qWait(70)
                media_combo = lookup("runtime-media-combo", mp_win)
                lyrics_combo = lookup("runtime-lyrics-combo", mp_win)
                assert media_combo.isVisible() and lyrics_combo.isVisible(), "Media popup source picker must show app dropdown combos"
                assert lookup("runtime-scan-apps", mp_win).isVisible()
                if os.environ.get("SHELL_PREVIEWS"):
                    mp_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "media-source-menu.png"))
                # Pick Custom app... from both combos and verify custom fields open and apply cleanly
                evaluate(media_combo, "activated(subject.count - 1)")
                evaluate(lyrics_combo, "activated(subject.count - 1)")
                QTest.qWait(40)
                assert lookup("runtime-media-source", mp_win).isVisible()
                assert lookup("runtime-lyrics-source", mp_win).isVisible()
                lookup("runtime-media-source", mp_win).setProperty("text", "Audio.exe")
                lookup("runtime-lyrics-source", mp_win).setProperty("text", "Other")
                evaluate(lookup("apply-media-source", mp_win), "clicked()")
                QTest.qWait(80)
                session = item.findChild(QObject, "media-source")
                selection = session.findChild(QObject, "player-selection")
                assert selection.property("preferred") == "audio.exe" and selection.property("matches")
                assert evaluate(mp_lyr, "player.selection.preferred").toString() == "other"
                session.setProperty("sessionCount", 2)
                session.setProperty("appName", "Other")
                selection.selectPreferred()
                for _ in range(50):
                    if not selection.property("selecting"):
                        break
                    QTest.qWait(20)
                assert session.property("switchCalls") == 2 and not selection.property("selecting")
                # Enforce rule must block non-matching sessions until the enforced app is active
                evaluate(src_btn, "clicked()")
                QTest.qWait(70)
                evaluate(lookup("runtime-media-rule-enforce", mp_win), "clicked()")
                evaluate(lookup("apply-media-source", mp_win), "clicked()")
                QTest.qWait(70)
                assert selection.property("enforced") is True and selection.property("blocked") is True
                assert item.property("hasTrack") is False
                session.setProperty("sessionCount", 1)
                session.setProperty("appName", "Audio")
                QTest.qWait(40)
                assert selection.property("blocked") is False and item.property("hasTrack") is True
                evaluate(src_btn, "clicked()")
                QTest.qWait(70)
                evaluate(lookup("reset-media-source", mp_win), "clicked()")
                QTest.qWait(70)
                assert not selection.property("preferred") and not selection.property("lyricsApp") and selection.property("mediaRule") == "priority"
                evaluate(mp_lyr, r'lines = subject.parse("[00:01.00]First line\n[00:20.00]<00:20.00>This <00:20.80>is <00:21.40>a <00:22.00>very <00:22.70>long <00:23.40>wrapped <00:24.20>lyric <00:25.00>line <00:26.00>with <00:27.00>real <00:28.00>word-by-word <00:29.50>underline <00:31.00>timing<00:33.00>\n[00:35.00]Following line")')
                QTest.qWait(140)
                assert mp_lyr.mapToScene(QPointF(0, 0)).y() > mp_vol.mapToScene(QPointF(0, 0)).y(), "Lyrics must render below volume row"
                wt_found = 0
                qw = [mp_lyr]
                while qw:
                    cur = qw.pop()
                    if cur.objectName() == "lyrics-word-track" and cur.isVisible():
                        wt_found += 1
                    qw.extend(cur.childItems())
                assert wt_found >= 6, f"Expected visible per-word underline tracks, found {wt_found}"
                if os.environ.get("SHELL_PREVIEWS"):
                    mp_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "media-compact-lyrics.png"))
                # Verify provider switcher button & dropdown menu on active lyrics
                sw_btn = None
                q_sw = [mp_lyr]
                while q_sw:
                    cur = q_sw.pop()
                    if cur.objectName() == "lyrics-provider-switch": sw_btn = cur; break
                    q_sw.extend(cur.childItems())
                assert sw_btn is not None
                evaluate(mp_lyr, "providerMenuOpen = true")
                QTest.qWait(70)
                if os.environ.get("SHELL_PREVIEWS"):
                    mp_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "media-compact-lyrics-provider.png"))
                evaluate(mp_lyr, "providerMenuOpen = false")
                # Verify manual search does NOT auto-run on open and exposes provider dropdown defaulting to 'auto'
                mp_lyr.openSearch()
                QTest.qWait(70)
                assert mp_lyr.property("searchOpen") is True
                assert mp_lyr.property("searchProvider") == "auto"
                sp_combo = None
                q_sp = [mp_lyr]
                while q_sp:
                    cur = q_sp.pop()
                    if cur.objectName() == "lyrics-search-provider": sp_combo = cur; break
                    q_sp.extend(cur.childItems())
                assert sp_combo is not None and sp_combo.property("currentIndex") == 0
                assert lstore.property("searching") is False, "Opening lyrics search must not auto-search"
                evaluate(sp_combo, "activated(2)")
                QTest.qWait(30)
                assert mp_lyr.property("searchProvider") == "netease" and sp_combo.property("currentIndex") == 2, (
                    mp_lyr.property("searchProvider"), sp_combo.property("currentIndex"), sp_combo.property("displayText"))
                if os.environ.get("SHELL_PREVIEWS"):
                    mp_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "media-compact-lyrics-search.png"))
                lstore.setProperty("searchTargetKey",mp_lyr.property("bKey"))
                lstore.rememberSearch(dict(key=mp_lyr.property("bKey"),title="Studio version",artist="Example",provider="netease",results=[],selected=-1))
                lstore.setProperty("searching", True)
                QTest.qWait(100)
                assert lookup("lyrics-search-status",mp_win)
                if os.environ.get("SHELL_PREVIEWS"):
                    mp_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"])/"lyrics-search-busy.png"))
                lstore.finishSearch({"ok":True,"candidates":[dict(provider="netease",title="Recording A",hasSynced=True,syncedLyrics="[00:00.00]Sample A"),dict(provider="netease",title="Recording B",hasSynced=True,syncedLyrics="[00:00.00]Sample B")]}, "")
                QTest.qWait(80)
                evaluate(lookup("lyrics-cand-1",mp_win),"clicked()")
                QTest.qWait(50)
                assert not mp_lyr.property("searchOpen")
                mp_lyr.openSearch()
                QTest.qWait(100)
                assert mp_lyr.property("searchTitle")=="Studio version"
                assert mp_lyr.property("searchProvider")=="netease"
                assert lookup("lyrics-search-results",mp_win).property("count")==2
                assert lookup("lyrics-search-results",mp_win).property("currentIndex")==1
                if os.environ.get("SHELL_PREVIEWS"):
                    mp_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"])/"lyrics-search-cache.png"))
                mp_lyr.closeSearch()
                QTest.qWait(30)
                item.togglePopup(item)
                evaluate(item, 'settings.popupLayout = "classic"')
                evaluate(item, 'settings.showLyrics = false')
                evaluate(item, 'settings.popupWidth = 280')
            bar_thumb = item.findChild(QObject, "media-bar-thumb")
            assert bar_thumb is not None and bar_thumb.property("cache") is False, "Media bar thumbnail must disable Qt cache"
            assert bar_thumb.property("asynchronous") is False, "Python media provider must stay on the UI thread"
            source = item.findChild(QObject, "media-source")
            source.setProperty("playing", False)
            assert item.implicitHeight() > 0
            evaluate(item, "settings.hidePaused = true")
            assert item.implicitHeight() == 0
            evaluate(item, "settings.hidePaused = false")
            source.setProperty("title", "")
            source.setProperty("artist", "")
            assert item.implicitWidth() == 0 and item.implicitHeight() == 0
            assert item.property("label") == ""
            evaluate(item, "settings.hideEmpty = false")
            assert item.implicitWidth() > 0
# Exercise compact vertical Volume, Brightness & combined Volume+Brightness OSDs + Control Center/Notes/Tasks drawers + Top Dashboard
for ov_kind in ["volume", "brightness", "volumeBrightness", "controlCenter", "notes", "tasks"]:
    host2.openOverlay(ov_kind)
    QTest.qWait(90)
    ov_win = next(w for w in app.topLevelWindows() if w.objectName() == "quick-overlay-drawer" and w.isVisible())
    if ov_kind in ("volume", "brightness"):
        assert ov_win.width() <= 100, (ov_kind, ov_win.width())
    if ov_kind == "volume":
        evaluate(host2, "ensureOsd().hideAll()")
        assert evaluate(host2, 'isOsdSuppressed("volume")').toBool() is True
        assert evaluate(host2, 'isOsdSuppressed("brightness")').toBool() is False
        evaluate(host2, "ensureOsd().audio.volume = (subject.ensureOsd().audio.volume + 5) % 90 + 5")
        QTest.qWait(40)
        assert evaluate(host2, "ensureOsd().active").toBool() is False, "Volume OSD must stay hidden while hotzone volume drawer is open"
        # Hotzone volume scroll/mute must follow per-function OSD sound settings without showing visual OSD
        prev_osd = evaluate(host2, "getOsdJson()").toString()
        evaluate(host2, 'setOsdConfig(Object.assign({}, subject.getOsdRaw(), { sound: false, overrides: {} }))')
        evaluate(host2, "ensureOsd().lastContinuousSoundAt = 0")
        before_snd = host2.property("uiSoundCount")
        evaluate(ov_win, "setVolumeWithFeedback(62)")
        assert host2.property("uiSoundCount") == before_snd, "Hotzone volume must stay silent when OSD sound is disabled"
        evaluate(host2, 'setOsdConfig(Object.assign({}, subject.getOsdRaw(), { sound: true, soundStyle: "pop", overrides: { volume: { sound: true, soundStyle: "glass" } } }))')
        evaluate(host2, "ensureOsd().lastContinuousSoundAt = 0")
        before_snd = host2.property("uiSoundCount")
        evaluate(ov_win, "setVolumeWithFeedback(66)")
        assert host2.property("uiSoundCount") == before_snd + 1 and host2.property("lastUiSound") == "glass"
        assert evaluate(host2, "ensureOsd().active").toBool() is False
        # Clamped / unchanged value must not re-fire sound
        evaluate(host2, "ensureOsd().lastContinuousSoundAt = 0")
        evaluate(ov_win, "setVolumeWithFeedback(66)")
        assert host2.property("uiSoundCount") == before_snd + 1
        # Mute plays toggle_off; unmute plays the configured per-function volume sound
        evaluate(ov_win, "toggleMuteWithFeedback()")
        assert host2.property("uiSoundCount") == before_snd + 2 and host2.property("lastUiSound") == "toggle_off"
        evaluate(host2, "ensureOsd().lastContinuousSoundAt = 0")
        evaluate(ov_win, "toggleMuteWithFeedback()")
        assert host2.property("uiSoundCount") == before_snd + 3 and host2.property("lastUiSound") == "glass"
        assert evaluate(host2, "ensureOsd().active").toBool() is False
        evaluate(host2, f"setOsdJson({json.dumps(prev_osd)})")
    if ov_kind == "brightness":
        evaluate(host2, "clearOsdSuppress()")
        evaluate(host2, "ensureOsd().hideAll()")
        assert evaluate(host2, 'isOsdSuppressed("brightness")').toBool() is True
        assert evaluate(host2, 'isOsdSuppressed("volume")').toBool() is False
        evaluate(host2, "ensureOsd().light.brightness = (subject.ensureOsd().light.brightness + 5) % 90 + 5")
        QTest.qWait(40)
        assert evaluate(host2, "ensureOsd().active").toBool() is False, "Brightness OSD must stay hidden while hotzone brightness drawer is open"
        # Hotzone brightness scroll must follow per-function OSD sound settings without showing visual OSD
        prev_osd = evaluate(host2, "getOsdJson()").toString()
        evaluate(host2, 'setOsdConfig(Object.assign({}, subject.getOsdRaw(), { sound: true, soundStyle: "pop", overrides: { brightness: { sound: false } } }))')
        evaluate(host2, "ensureOsd().lastContinuousSoundAt = 0")
        before_snd = host2.property("uiSoundCount")
        evaluate(ov_win, "setBrightnessWithFeedback(64)")
        assert host2.property("uiSoundCount") == before_snd, "Hotzone brightness must stay silent when per-function brightness sound is off"
        evaluate(host2, 'setOsdConfig(Object.assign({}, subject.getOsdRaw(), { sound: false, overrides: { brightness: { sound: true, soundStyle: "marimba" } } }))')
        evaluate(host2, "ensureOsd().lastContinuousSoundAt = 0")
        before_snd = host2.property("uiSoundCount")
        evaluate(ov_win, "setBrightnessWithFeedback(70)")
        assert host2.property("uiSoundCount") == before_snd + 1 and host2.property("lastUiSound") == "toggle_on"
        assert evaluate(host2, "ensureOsd().active").toBool() is False
        evaluate(host2, "ensureOsd().lastContinuousSoundAt = 0")
        evaluate(ov_win, "setBrightnessWithFeedback(70)")
        assert host2.property("uiSoundCount") == before_snd + 1
        evaluate(host2, f"setOsdJson({json.dumps(prev_osd)})")
    if ov_kind == "volumeBrightness":
        assert 120 <= ov_win.width() <= 180, (ov_kind, ov_win.width())
        assert evaluate(host2, 'isOsdSuppressed("volume")').toBool() is True
        assert evaluate(host2, 'isOsdSuppressed("brightness")').toBool() is True
    # Item 11: Expanding Volume output devices on the right edge must NEVER clip offscreen!
    if ov_kind in ("volume", "volumeBrightness"):
        ov_scr = ov_win.screen().geometry()
        assert ov_win.x() >= ov_scr.x() and ov_win.x() + ov_win.width() <= ov_scr.x() + ov_scr.width()
        ov_win.setProperty("devicesOpen", True)
        QTest.qWait(90)
        assert ov_win.x() >= ov_scr.x() and ov_win.x() + ov_win.width() <= ov_scr.x() + ov_scr.width(), (ov_win.x(), ov_win.width(), ov_scr)
        ov_win.setProperty("devicesOpen", False)
        QTest.qWait(50)
    if ov_kind == "controlCenter":
        assert not find_w(ov_win.contentItem(), "drawer-pin").isVisible(), "Control center hotzone must not show pin icon"
        assert find_w(ov_win.contentItem(), "drawer-cc-power").isVisible(), "Control center hotzone must show power button"
        assert find_w(ov_win.contentItem(), "drawer-cc-tiles").isVisible()
    if os.environ.get("SHELL_PREVIEWS") and ov_kind in ("volume", "brightness", "volumeBrightness", "controlCenter", "notes"):
        ov_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / f"quick-drawer-{ov_kind}.png"))
    if ov_kind == "controlCenter":
        evaluate(ov_win, 'toggleCcExpand("Bluetooth")')
        QTest.qWait(260)
        def drawer_y(name):
            return lookup("drawer-cc-" + name, ov_win).mapToScene(QPointF()).y()
        assert drawer_y("tile-Bluetooth") < drawer_y("bt-picker") < drawer_y("tile-Microphone")
        evaluate(ov_win, 'toggleCcExpand("Bluetooth")')
        QTest.qWait(260)
        assert find_w(ov_win.contentItem(), "drawer-cc-bt-picker") is None
    # Verify cursor leaving bounds auto-closes hover-opened drawer reliably
    ov_win.setProperty("pinned", False)
    for _ in range(3):
        ov_win.handleCursorPoint("-9999 -9999")
    QTest.qWait(40)
    assert not ov_win.isVisible(), f"Drawer {ov_kind} failed to auto-close when cursor left bounds"

# Verify per-hotzone popup options take effect at runtime (scroll step, hide devices, hide weather/brightness/power/tiles)
evaluate(host2, 'openHotzonePopup("volume", "right", { volumeStep: 10, invertWheel: true, showDevices: false })')
QTest.qWait(80)
ov_custom = next(w for w in app.topLevelWindows() if w.objectName() == "quick-overlay-drawer" and w.isVisible())
v_slider = lookup("drawer-vol-slider", ov_custom)
assert v_slider is not None and v_slider.property("scrollStep") == 10 and v_slider.property("invertWheel") is True
assert not find_w(ov_custom.contentItem(), "drawer-vol-devices").isVisible()
ov_custom.closeDrawer()
QTest.qWait(40)
evaluate(host2, 'openHotzonePopup("controlCenter", "top-right", { showPower: false, showVolume: false, showWeather: false, showBrightness: false, showMedia: false, tiles: ["Wi-Fi", "Palette"], volumeStep: 8 })')
QTest.qWait(80)
ov_custom = next(w for w in app.topLevelWindows() if w.objectName() == "quick-overlay-drawer" and w.isVisible())
assert not find_w(ov_custom.contentItem(), "drawer-cc-power").isVisible()
assert not find_w(ov_custom.contentItem(), "drawer-cc-volume-row").isVisible()
assert not find_w(ov_custom.contentItem(), "drawer-cc-weather").isVisible()
assert not find_w(ov_custom.contentItem(), "drawer-cc-brightness-row").isVisible()
assert not find_w(ov_custom.contentItem(), "drawer-cc-media").isVisible()
assert find_w(ov_custom.contentItem(), "drawer-cc-tile-Wi-Fi").isVisible()
assert find_w(ov_custom.contentItem(), "drawer-cc-tile-Palette").isVisible()
assert find_w(ov_custom.contentItem(), "drawer-cc-tile-Bluetooth") is None
ov_custom.closeDrawer()
QTest.qWait(40)

# Exercise keybind-openable Quick Control overlay (quickDeck) + launcher-style backdrop & click-outside close
host2.openOverlay("quickDeck")
QTest.qWait(220)
qd_win = next((w for w in app.topLevelWindows() if w.objectName() == "quick-deck-overlay" and w.isVisible()), None)
assert qd_win is not None, "Quick Control overlay should open via quickDeck action"
assert qd_win.title() == "Quick Control", qd_win.title()
assert lookup("quick-deck-scrim", qd_win) is not None
assert lookup("quick-deck-mixer", qd_win) is not None
assert lookup("quick-deck-app-0", qd_win) is not None
assert lookup("quick-deck-app-1", qd_win) is not None
assert lookup("quick-deck-tile-dnd", qd_win) is not None
assert lookup("quick-deck-tile-power", qd_win) is not None
if os.environ.get("SHELL_PREVIEWS"):
    qd_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "quick-deck.png"))
# Top system sliders (Master volume, Microphone, Brightness) adjust on mouse-wheel scroll using quickControl.scrollStep (default 2)
for slider_name in ("quick-deck-master-slider", "quick-deck-mic-slider", "quick-deck-brightness-slider"):
    sl = lookup(slider_name, qd_win)
    before = int(round(sl.property("value")))
    pt = sl.mapToScene(QPointF(sl.width() / 2, sl.height() / 2))
    app.sendEvent(qd_win, QWheelEvent(pt, pt, QPoint(), QPoint(0, 120), Qt.NoButton, Qt.NoModifier, Qt.ScrollUpdate, False))
    QTest.qWait(30)
    up_val = int(round(sl.property("value")))
    assert up_val == min(100, before + 2), (slider_name, before, up_val)
    app.sendEvent(qd_win, QWheelEvent(pt, pt, QPoint(), QPoint(0, -120), Qt.NoButton, Qt.NoModifier, Qt.ScrollUpdate, False))
    QTest.qWait(30)
    down_val = int(round(sl.property("value")))
    assert down_val == max(0, up_val - 2), (slider_name, up_val, down_val)
evaluate(lookup("quick-deck-devices-btn", qd_win), "clicked()")
QTest.qWait(50)
assert lookup("quick-deck-devices-panel", qd_win).isVisible()
original_palette = evaluate(host2, "skin.currentId").toString()
evaluate(lookup("quick-deck-tile-palette", qd_win), "clicked()")
QTest.qWait(180)
picker = lookup("quick-deck-palette-chooser", qd_win)
assert lookup("quick-deck-tile-palette", qd_win).mapToScene(QPointF()).y() < picker.mapToScene(QPointF()).y() < lookup("quick-deck-tile-settings", qd_win).mapToScene(QPointF()).y()
if os.environ.get("SHELL_PREVIEWS"):
    qd_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "quick-deck-palettes.png"))
evaluate(lookup("quick-deck-palette-nord", qd_win), "clicked()")
QTest.qWait(300)
for expected in ("mint", "nord"):
    evaluate(lookup("quick-deck-tile-theme", qd_win), "clicked()")
    QTest.qWait(320)
    assert evaluate(host2, "skin.currentId").toString() == expected
evaluate(host2, f'skin.select("{original_palette}")')
QTest.qWait(320)
# Clicking the backdrop scrim outside the card closes Quick Control
evaluate(lookup("quick-deck-scrim", qd_win), "clicked(null)")
QTest.qWait(60)
assert not qd_win.isVisible(), "Clicking backdrop scrim outside Quick Control must close it"
# Re-open and verify keybind toggle also closes it
host2.openOverlay("quickDeck")
QTest.qWait(160)
assert qd_win.isVisible()
host2.openOverlay("quickDeck")
QTest.qWait(60)
assert not qd_win.isVisible(), "Triggering quickDeck again must toggle it closed"

# Exercise NEW Yasbelestia-style Top Dashboard drawer across all 4 tabs + cursor-outside auto-close
host2.openOverlay("dashboard")
QTest.qWait(140)
dash_win = next(w for w in app.topLevelWindows() if w.objectName() == "top-dashboard-drawer" and w.isVisible())
if os.environ.get("SHELL_PREVIEWS"):
    dash_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dashboard.png"))
# Seed FileShelf snapshot for Dashboard Files tab & FileShelf bar widget verification
sample_shelf = {
    "ok": True,
    "scannedAt": int(time.time() * 1000),
    "categories": [
        {"id": "downloads", "name": "Downloads", "path": str(photo_folder), "icon": "\ue896", "tone": "sky", "exists": True, "count": 2, "tags": [{"name": "Work", "count": 1}]},
        {"id": "screenshots", "name": "Screenshots", "path": str(photo_folder), "icon": "\ue722", "tone": "pink", "exists": True, "count": 2, "tags": [{"name": "Wallpapers", "count": 2}]}
    ],
    "items": [
        {"categoryId": "screenshots", "categoryName": "Screenshots", "categoryTone": "pink", "categoryIcon": "\ue722", "name": "0 # photo.png", "ext": ".png", "kind": "image", "path": str(photo_folder / "0 # photo.png"), "dir": str(photo_folder), "tag": "Wallpapers", "topTag": "Wallpapers", "size": 42000, "mtime": int(time.time() * 1000) - 60000},
        {"categoryId": "downloads", "categoryName": "Downloads", "categoryTone": "sky", "categoryIcon": "\ue896", "name": "quarterly-report.pdf", "ext": ".pdf", "kind": "doc", "path": str(photo_folder / "quarterly-report.pdf"), "dir": str(photo_folder), "tag": "Work", "topTag": "Work", "size": 318000, "mtime": int(time.time() * 1000) - 360000},
        {"categoryId": "screenshots", "categoryName": "Screenshots", "categoryTone": "pink", "categoryIcon": "\ue722", "name": "1 # photo.png", "ext": ".png", "kind": "image", "path": str(photo_folder / "1 # photo.png"), "dir": str(photo_folder), "tag": "Wallpapers", "topTag": "Wallpapers", "size": 51000, "mtime": int(time.time() * 1000) - 720000},
        {"categoryId": "downloads", "categoryName": "Downloads", "categoryTone": "sky", "categoryIcon": "\ue896", "name": "installer.zip", "ext": ".zip", "kind": "archive", "path": str(photo_folder / "installer.zip"), "dir": str(photo_folder), "tag": "", "topTag": "", "size": 4250000, "mtime": int(time.time() * 1000) - 1800000}
    ]
}
evaluate(host2, f"fileShelf.applySnapshot({json.dumps(sample_shelf)})")
for t_idx in [1, 2, 3, 5, 6, 7, 0]:
    dash_win.setProperty("currentTab", t_idx)
    QTest.qWait(60)
    if t_idx in (0, 1):
        player = dash_win.findChild(QObject, "dashboard-player")
        seek = lookup("dash-overview-seek" if t_idx == 0 else "dash-media-seek", dash_win)
        assert seek.isVisible() and not seek.isEnabled()
        player.setProperty("canSeek", True)
        assert seek.isEnabled()
        def seek_point(fraction):
            return seek.mapToScene(QPointF(seek.width() * fraction, seek.height() / 2)).toPoint()
        QTest.mousePress(dash_win, Qt.LeftButton, Qt.NoModifier, seek_point(0.25))
        assert abs(player.property("position") - 22.5) < 1, (t_idx, player.property("position"), seek_point(0.25))
        QTest.mouseMove(dash_win, seek_point(0.75), 20)
        assert abs(player.property("position") - 67.5) < 1, (t_idx, player.property("position"))
        QTest.mouseRelease(dash_win, Qt.LeftButton, Qt.NoModifier, seek_point(0.75))
        player.setProperty("duration", 0)
        assert not seek.isEnabled()
        player.setProperty("canSeek", False)
        player.setProperty("duration", 90)
        player.setProperty("position", 23)
    if t_idx == 7:
        assert lookup("fileshelf-view-grouped", dash_win).isVisible()
        if os.environ.get("SHELL_PREVIEWS"):
            dash_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dashboard-files-recent.png"))
        tag_picker = lookup("fileshelf-tags",dash_win)
        evaluate(tag_picker,"popup.open()")
        QTest.qWait(120)
        assert lookup("fileshelf-tag-Wallpapers",dash_win)
        if os.environ.get("SHELL_PREVIEWS"):
            dash_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dashboard-files-tags.png"))
        evaluate(tag_picker,"popup.close()")
        evaluate(tag_picker,"activated(1)")
        assert tag_picker.property("currentIndex") == 1
        evaluate(tag_picker,"activated(0)")
        evaluate(lookup("fileshelf-view-gallery", dash_win), "clicked()")
        QTest.qWait(60)
        dash_win.setProperty("currentTab", 6)
        QTest.qWait(60)
        assert not find_w(dash_win.contentItem(), "fileshelf-gallery-grid")
        evaluate(host2, "fileShelf.viewChoices = ({})")
        evaluate(host2, "fileShelf.loadViews()")
        assert evaluate(host2, "fileShelf.viewFor('dashboard', 'all')").toString() == "gallery"
        assert evaluate(host2, "fileShelf.viewFor('bar:yasb-bar', 'all')").toString() == "recent"
        evaluate(host2, "fileShelf.rememberView('dashboard', 'downloads', 'grouped')")
        assert evaluate(host2, "fileShelf.viewFor('dashboard', 'downloads')").toString() == "grouped"
        dash_win.setProperty("currentTab", 7)
        QTest.qWait(60)
        gal_grid = lookup("fileshelf-gallery-grid", dash_win)
        assert gal_grid is not None and gal_grid.isVisible() and gal_grid.property("count") == 4
        if os.environ.get("SHELL_PREVIEWS"):
            dash_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dashboard-files-gallery.png"))
        evaluate(lookup("fileshelf-view-grouped", dash_win), "clicked()")
        QTest.qWait(50)
        assert lookup("fileshelf-group-Wallpapers", dash_win).isVisible()
        if os.environ.get("SHELL_PREVIEWS"):
            dash_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dashboard-files-grouped.png"))
        assert lookup("fileshelf-cache-bar", dash_win).isVisible()
        evaluate(lookup("fileshelf-panel-clear-cache", dash_win), "clicked()")
        QTest.qWait(60)
        assert evaluate(host2, "fileShelf.items.length").toInt() == 0
        assert evaluate(host2, "fileShelf.cacheSizeBytes").toInt() == 0
        evaluate(host2, f"fileShelf.applySnapshot({json.dumps(sample_shelf)})")
        QTest.qWait(40)
        evaluate(lookup("fileshelf-view-recent", dash_win), "clicked()")
    if t_idx in (5,6):
        assert lookup("usage-settings",dash_win)
        if os.environ.get("SHELL_PREVIEWS"):
            dash_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / ("dashboard-wellbeing.png" if t_idx==5 else "dashboard-network.png")))
    if t_idx == 1:
        output = lookup("dashboard-output", dash_win)
        assert output.property("count") == 2
        assert output.property("currentText") == "Speakers"
        vol = lookup("dash-media-volume", dash_win)
        audio = dash_win.findChild(QObject, "dashboard-audio")
        pt = vol.mapToScene(QPointF(vol.width()/2, vol.height()/2))
        wheel = QWheelEvent(pt, pt, QPoint(), QPoint(0, 120), Qt.NoButton, Qt.NoModifier, Qt.ScrollUpdate, False)
        app.sendEvent(dash_win, wheel)
        assert audio.property("volume") == 72
        evaluate(output, "popup.open()")
        QTest.qWait(90)
        assert evaluate(output, "popup.visible").toBool()
        evaluate(output, "popup.close()")
        if os.environ.get("SHELL_PREVIEWS"):
            dash_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dashboard-media.png"))
    if t_idx == 3:
        assert lookup("weather-hour-scrub", dash_win).isVisible()
        if os.environ.get("SHELL_PREVIEWS"):
            dash_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dashboard-weather.png"))
    if t_idx == 2:
        # Verify multi-drive storage (C: and G:) + inline Performance customization picker!
        assert evaluate(dash_win, "shownDrives.length").toInt() == 2
        dash_win.setProperty("perfCustomizeOpen", True)
        QTest.qWait(50)
        if os.environ.get("SHELL_PREVIEWS"):
            dash_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dashboard-perf.png"))
        dash_win.setProperty("perfCustomizeOpen", False)
evaluate(lookup("dashboard-sync", dash_win), "clicked()")
assert lookup("calendar-name", dash_win)
QTest.qWait(80)
if os.environ.get("SHELL_PREVIEWS"):
    dash_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dashboard-calendars.png"))
dash_win.calendar(False)
assert lookup("dash-upcoming", dash_win)
dash_win.setProperty("currentTab", 0)
QTest.qWait(50)
# Verify rearranging tabs right inside the Dashboard popup
evaluate(lookup("dash-arrange-tabs", dash_win), "clicked()")
QTest.qWait(40)
assert dash_win.property("reorderingTabs") is True
orig_first = evaluate(dash_win, "tabItems[0].id").toString()
dash_win.moveDashboardTab(0, 1)
QTest.qWait(60)
assert evaluate(dash_win, "tabItems[1].id").toString() == orig_first
dash_win.moveDashboardTab(1, -1)
QTest.qWait(60)
assert evaluate(dash_win, "tabItems[0].id").toString() == orig_first
evaluate(lookup("dash-arrange-tabs", dash_win), "clicked()")
QTest.qWait(40)
# Verify 4+ dashboard shortcuts switch automatically to compact icon buttons
raw_d = store.data[path]
hl_d = raw_d.splitlines()[0]
ho_d = json.loads(hl_d.removeprefix("# Yasbrutalist v1 "))
ho_d.setdefault("quickMenus", {})["dashboard"] = ["wallpapers", "notes", "tasks", "controlCenter", "terminal"]
store.data[path] = "# Yasbrutalist v1 " + json.dumps(ho_d, separators=(",", ":"), ensure_ascii=False) + "\n" + "\n".join(raw_d.splitlines()[1:]) + "\n"
host2.refreshSource()
QTest.qWait(60)
d_short = lookup("dashboard-shortcuts", dash_win)
assert d_short.property("iconOnly") is True
assert lookup("dashboard-terminal", dash_win).property("label") == ""
if os.environ.get("SHELL_PREVIEWS"):
    dash_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dashboard-many-shortcuts.png"))
store.data[path] = raw_d
host2.refreshSource()
QTest.qWait(50)
# Simulate unpinned hover dashboard closing reliably when cursor moves outside
dash_win.setProperty("pinned", False)
for _ in range(3):
    dash_win.handleCursorPoint("-9999 -9999")
QTest.qWait(40)
assert dash_win.isVisible() and dash_win.property("closing")
QTest.qWait(210)
assert not dash_win.isVisible(), "Top Dashboard failed to auto-close when cursor left bounds"
side_clock = create("widgets/BrutClock/BrutClock.qml", bar=bar2)
side_clock.setParentItem(surface.contentItem())
side_clock.openDashboardFromClock()
QTest.qWait(100)
assert dash_win.isVisible() and dash_win.property("effectiveEdge") == "right"
# Clicking Clock while Dashboard is open must toggle Dashboard closed
side_clock.openDashboardFromClock()
QTest.qWait(40)
assert dash_win.property("closing") or not dash_win.isVisible(), "Clock must toggle Dashboard closed on second click"
QTest.qWait(220)
assert not dash_win.isVisible()
# Simulate Windows focus-loss race (deactivate closes Dashboard right before Clock click fires)
side_clock.openDashboardFromClock()
QTest.qWait(100)
assert dash_win.isVisible()
dash_win.closeOnFocusLoss()
QTest.qWait(20)
side_clock.openDashboardFromClock()
QTest.qWait(220)
assert not dash_win.isVisible(), "Clock click right after focus-loss close must NOT reopen Dashboard"
side_clock.openDashboardFromClock()
QTest.qWait(100)
assert dash_win.isVisible() and dash_win.property("effectiveEdge") == "right"
for target in ("notes", "tasks", "walls"):
    if not dash_win.isVisible():
        side_clock.openDashboardFromClock()
        QTest.qWait(100)
    action = lookup("dashboard-" + ("wallpapers" if target == "walls" else target), dash_win)
    assert action is not None, target
    evaluate(action, "clicked()")
    QTest.qWait(220)
    if target == "walls":
        picker = next(w for w in app.topLevelWindows() if w.objectName() == "wallpaper-picker-overlay" and w.isVisible())
        assert picker.property("anchorEdge") == "right"
        assert picker.property("expanded") and not picker.property("strip")
        picker.closePicker()
    else:
        assert ov_win.isVisible() and ov_win.property("kind") == target
        assert ov_win.property("effectiveEdge") == "right"
        ov_win.closeDrawer()
side_clock.setParentItem(None)

# Exercise optional Dashboard & Launcher bar widgets + revamped Dock Taskbar widget & LauncherOverlay
dash_bar_item = create("widgets/Dashboard/Dashboard.qml", bar=bar)
dash_bar_item.setParentItem(surface.contentItem())
launch_bar_item = create("widgets/Launcher/Launcher.qml", bar=bar)
launch_bar_item.setParentItem(surface.contentItem())
QTest.qWait(30)
assert dash_bar_item.implicitWidth() > 0 and dash_bar_item.implicitHeight() > 0
assert launch_bar_item.implicitWidth() > 0 and launch_bar_item.implicitHeight() > 0
# Item 7: Exercise revamped Dock Taskbar inside a real neobrutal bar (no whole-dock hover scale, per-icon magnification + stable live previews!)
dock_widgets = {"center": [{"name": "Taskbar", "url": QUrl.fromLocalFile(str(root / "widgets/Taskbar/Taskbar.qml"))}]}
dock_ctx = create(yasb / "BarContext.qml", theme=theme, name="dock", edge="bottom", widgets=dock_widgets)
dock_bar = create("layouts/neobrutal.qml", context=dock_ctx, width=900, height=58)
dock_win = QQuickWindow()
dock_win.resize(900, 58)
dock_win.setPosition(0, 700)
dock_bar.setParentItem(dock_win.contentItem())
dock_win.show()
QTest.qWait(100)
tb_loader = evaluate(dock_bar, "centerSlot.content.children[0]").toQObject()
assert tb_loader.findChild(QObject, "widget-feedback") is None, "Taskbar must NOT get whole-dock hover scaling"
tb_item = evaluate(dock_bar, "centerSlot.content.children[0].item").toQObject()
assert tb_item is not None and tb_item.implicitWidth() > 0 and tb_item.implicitHeight() > 0
tb_preview = tb_item.findChild(QObject, "dock-preview-popup")
assert tb_preview is not None
tb_preview.setProperty("statsCache", {"powershell": {"ok": True, "name": "powershell", "count": 5, "cpu": 0.0, "ramMb": 126, "gpu": 0.0}})
assert evaluate(tb_preview, 'statsLine("powershell.exe")').toString() == "CPU: 0.0% · RAM: 126 MB · GPU: 0.0% · 5 processes"
assert evaluate(tb_item, "dockItems.length").toInt() == 3  # launcher + divider + PowerShell
assert evaluate(tb_item, "dockItems[0].kind").toString() == "launcher"
evaluate(tb_item, "settings.launcherPosition = 'end'")
QTest.qWait(30)
assert evaluate(tb_item, "dockItems[2].kind").toString() == "launcher"
evaluate(tb_item, "settings.launcherPosition = 'start'")
QTest.qWait(30)
q_tb = [tb_item]
tb_btn = None
tb_launcher = None
while q_tb:
    cur = q_tb.pop()
    if cur.objectName() == "dock-app-pwsh":
        tb_btn = cur
    if cur.objectName() == "dock-launcher-btn":
        tb_launcher = cur
    if hasattr(cur, "childItems"):
        q_tb.extend(cur.childItems())
assert tb_btn is not None and tb_launcher is not None
# Verify ONLY the hovered icon enlarges (not the whole dock or sibling icons!)
btn_pt = tb_btn.mapToScene(QPoint(round(tb_btn.width() / 2), round(tb_btn.height() / 2))).toPoint()
QTest.mouseMove(dock_win, btn_pt)
QTest.qWait(220)
assert tb_btn.property("hoverScale") > 1.10, f"Hovered dock icon must enlarge individually, got {tb_btn.property('hoverScale')}"
assert abs(tb_launcher.property("hoverScale") - 1.0) < 0.02, f"Un-hovered sibling icon must stay 1.0x, got {tb_launcher.property('hoverScale')}"
assert abs(tb_loader.property("scale") - 1.0) < 0.02, "Whole dock must NOT scale on hover"
# Verify stable live preview opens via hoverButton() and survives syncDockModel() refreshes!
evaluate(tb_item, "settings.previewDelay = 25")
evaluate(tb_preview, 'hoverButton(subject.host.dockItems[2] ? subject.pendingItem : null, "pwsh", false)')
tb_preview.hoverButton(tb_btn, "pwsh", True)
QTest.qWait(200)
assert tb_preview.isVisible(), "Dock live window preview must open on hover"
assert tb_preview.property("previewKey") == "pwsh"
assert tb_preview.property("reveal") > 0.9
# Live model refresh mid-hover must NOT destroy the hovered button or close the preview
tb_item.syncDockModel()
QTest.qWait(50)
assert tb_preview.isVisible(), "Live TaskbarApps refresh must not close an active dock preview"
if os.environ.get("SHELL_PREVIEWS"):
    tb_preview.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "dock-preview.png"))
tb_preview.dismiss()
dock_win.hide()
QTest.qWait(50)

# Exercise App & Everything Launcher overlay across Files (/), Open Windows (w), Win Settings (@), Commands (>) & search indicator
host2.openLauncher()
QTest.qWait(140)
ln_win = next(w for w in app.topLevelWindows() if w.objectName() == "launcher-overlay" and w.isVisible())
if os.environ.get("SHELL_PREVIEWS"):
    ln_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "launcher.png"))
assert ln_win.property("mode") == "apps"
assert lookup("launcher-quick-dashboard", ln_win)
query = lookup("launcher-search", ln_win)
query.setProperty("text", "vsc")
ln_win.runSearch()
QTest.qWait(25)
assert ln_win.property("localApps") and not ln_win.property("isSearching")
assert lookup("launcher-result-0", ln_win).property("title") == "Visual Studio Code"
query.setProperty("text", "")
for m_id in ["files", "windows", "winsettings", "system", "calc", "apps"]:
    ln_win.setProperty("mode", m_id)
    ln_win.runSearch()
    QTest.qWait(40)
    service = ln_win.findChild(QObject, "mock-launch-search")
    assert service.property("lastQuery") == {"files":"/ ", "windows":"w ", "winsettings":"@ ", "system":"> ", "calc":"= ", "apps":""}[m_id]
# Exercise Everything 1.5a direct IPC result rendering & live status bar inside Launcher Files mode
ln_win.setProperty("mode", "files")
QTest.qWait(30)
assert lookup("launcher-files-status", ln_win).isVisible()
ln_win.applyEverythingResult("s1", {
    "connected": True, "state": "connected_15a", "instance": "1.5a", "version": "1.5.0.1409",
    "dbLoaded": True, "total": 42, "ms": 7,
    "items": [
        {"name": "README.md", "dir": "W:\\Codes\\Open-Source\\yasbrutalist", "path": "W:\\Codes\\Open-Source\\yasbrutalist\\README.md", "isDir": False},
        {"name": "screenshots", "dir": "W:\\Codes\\Open-Source\\yasbrutalist\\assets", "path": "W:\\Codes\\Open-Source\\yasbrutalist\\assets\\screenshots", "isDir": True}
    ]
})
QTest.qWait(50)
assert ln_win.property("localFiles") is True and ln_win.property("evState") == "connected_15a"
assert lookup("launcher-result-0", ln_win).property("title") == "README.md"
if os.environ.get("SHELL_PREVIEWS"):
    ln_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "launcher-files-ev.png"))
ln_win.closeLauncher()
QTest.qWait(40)

# Verify Launcher 2 modes: hotzone defaults to anchored popup (no fullscreen scrim), can switch to overlay, and keybind is ALWAYS overlay
evaluate(host2, 'openHotzonePopup("launcher", "left", {})')
QTest.qWait(140)
ln_pop = next(w for w in app.topLevelWindows() if w.objectName() == "launcher-overlay" and w.isVisible())
assert ln_pop.property("presentation") == "popup", ln_pop.property("presentation")
assert ln_pop.width() < ln_pop.screen().geometry().width(), (ln_pop.width(), ln_pop.screen().geometry().width())
assert not find_w(ln_pop.contentItem(), "launcher-scrim").isVisible(), "Popup mode must not render fullscreen backdrop scrim"
if os.environ.get("SHELL_PREVIEWS"):
    ln_pop.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "launcher-popup.png"))
evaluate(host2, 'openHotzonePopup("launcher", "left", { launcherMode: "overlay" })')
QTest.qWait(120)
assert ln_pop.property("presentation") == "overlay"
assert ln_pop.width() == ln_pop.screen().geometry().width()
ln_pop.closeLauncher()
QTest.qWait(40)
evaluate(host2, 'triggerHotkey("launcher")')
QTest.qWait(120)
assert ln_pop.isVisible() and ln_pop.property("presentation") == "overlay", "Keybind must always launch Launcher in overlay mode"
ln_pop.closeLauncher()
QTest.qWait(40)

# Exercise Onboarding & Changelog window
host2.openOnboarding(0)
QTest.qWait(100)
ob_win = next(w for w in app.topLevelWindows() if w.objectName() == "onboarding-window" and w.isVisible())
if os.environ.get("SHELL_PREVIEWS"):
    ob_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "onboarding-welcome.png"))
setup_editor = host2.property("editor")
if setup_editor:
    setup_editor.reloadFile()
    disk_before_setup = store.data[path]
    evaluate(setup_editor, "setValue(subject.draft, 'colorfulWidgets', !subject.draft.colorfulWidgets)")
    evaluate(lookup("welcome-screenTime",ob_win),"clicked()")
    assert setup_editor.property("hasChanges") and store.data[path] == disk_before_setup
    assert "Save or discard" in ob_win.property("statusMsg")
    setup_editor.reloadFile()
for option in ("screenTime","networkHistory","autoUpdateCheck"):
    switch=lookup("welcome-"+option,ob_win)
    assert switch.property("checked")
    evaluate(switch,"clicked()")
    assert not switch.property("checked"),ob_win.property("statusMsg")
    evaluate(switch,"clicked()")
    assert switch.property("checked")
assert lookup("welcome-update-interval-box", ob_win).isVisible()
startup_sw = lookup("welcome-autoUpdateOnStartup", ob_win)
assert startup_sw.property("checked")
evaluate(startup_sw, "clicked()")
assert not evaluate(ob_win, "currentState.autoUpdateOnStartup").toBool()
evaluate(startup_sw, "clicked()")
assert evaluate(ob_win, "currentState.autoUpdateOnStartup").toBool()
for hours in (0, 6, 12, 168, 24):
    evaluate(lookup(f"welcome-update-interval-{hours}", ob_win), "clicked()")
    assert evaluate(ob_win, "currentState.autoUpdateIntervalHours").toInt() == hours
for step, setting in enumerate(("colorfulWidgets", "pasteOnSelect", "dashboardCompactTabs"), 1):
    evaluate(lookup("onboarding-finish", ob_win), "clicked()")
    QTest.qWait(200)
    assert ob_win.property("step") == step
    if step == 1:
        preview = lookup("welcome-bar-preview", ob_win)
        assert preview.width() > 200
        assert lookup("welcome-bar-preview-frame", ob_win).isVisible()
        assert lookup("welcome-frame-notice", ob_win).isVisible()
        original = preview.property("attached")
        for connected in (not original, original):
            evaluate(lookup("welcome-popup-" + ("connected" if connected else "floating"), ob_win), "clicked()")
            assert preview.property("attached") == connected
        # Clicking Frame style shows inline reload confirmation notice without forcing immediate reload
        evaluate(lookup("welcome-style-frame", ob_win), "clicked(null)")
        QTest.qWait(50)
        assert lookup("welcome-frame-confirm", ob_win).isVisible()
        evaluate(lookup("welcome-frame-cancel", ob_win), "clicked()")
        QTest.qWait(40)
        assert not ob_win.findChild(QObject, "welcome-frame-confirm").isVisible()
        # Matugen, Wallpapers, and Popup animation preview now live on Appearance step
        sync_toggle = lookup("welcome-syncTransitions", ob_win)
        assert not sync_toggle.property("checked")
        for expected in (True, False):
            evaluate(sync_toggle, "clicked()")
            assert evaluate(ob_win, "currentState.matugen.syncTransitions").toBool() == expected
        assert lookup("welcome-motion-preview-stage", ob_win).isVisible()
        assert lookup("welcome-motion-replay-btn", ob_win).isVisible()
        evaluate(lookup("welcome-animation-zoom", ob_win), "clicked()")
        assert evaluate(ob_win, "currentState.popupEffect").toString() == "zoom"
        evaluate(lookup("welcome-animation-slide", ob_win), "clicked()")
        assert evaluate(ob_win, "currentState.popupEffect").toString() == "slide"
        # Exercise Onboarding wallpaper engine selection and live Shell Layer load/teardown
        evaluate(lookup("welcome-wp-engine-shell", ob_win), "clicked()")
        QTest.qWait(120)
        assert evaluate(host2, "wallpaperLayer !== null").toBool(), "Shell Wallpaper Layer must load when engine=shell"
        assert evaluate(host2, "wallpaperLayer.surfaces.count").toInt() >= 1
        sample_wp = (base / "wp-layer-test.png")
        sample_wp2 = (base / "wp-layer-test-2.png")
        if not sample_wp.exists() or not sample_wp2.exists():
            from PySide6.QtGui import QImage
            img = QImage(32, 32, QImage.Format_RGB32)
            img.fill(0xFF336699)
            img.save(str(sample_wp))
            img.fill(0xFFCC5522)
            img.save(str(sample_wp2))
        assert evaluate(host2, f"wallpaperLayer.applyStep(0, {json.dumps(str(sample_wp))}, 'circle', 60)").toBool()
        deadline = time.monotonic() + 2
        while evaluate(host2, "wallpaperLayer.currentPathFor('')").toString() != str(sample_wp):
            assert time.monotonic() < deadline, "First Shell Layer image did not finish decoding and displaying"
            QTest.qWait(15)
        native_before = evaluate(host2, "wallpapers.sharedLib.lastSetPath").toString()
        # With syncWindows off by default, wallpaper changes must not schedule a Windows accent sync
        step_data = dict(screen=0, path=str(sample_wp2), transition="circle", duration=60)
        assert evaluate(host2, f"wallpapers.enqueueSteps([Object.assign({json.dumps(step_data)}, {{ lib: subject.wallpapers.sharedLib }})])").toBool()
        assert evaluate(host2, "wallpapers.accentSyncTimer.pendingPath").toString() == ""
        assert evaluate(host2, "wallpapers.accentSyncTimer.running").toBool() is False
        deadline = time.time() + 2.0
        while time.time() < deadline and evaluate(host2, "wallpaperLayer.currentPathFor('')").toString() != str(sample_wp2):
            QTest.qWait(40)
        assert evaluate(host2, "wallpaperLayer.currentPathFor('')").toString() == str(sample_wp2), "Shell Layer must transition to second wallpaper"
        assert evaluate(host2, "wallpaperLayer.surfaces.objectAt(0).animating").toBool() is False
        # When syncWindows is explicitly enabled, accent sync waits until the transition finishes
        evaluate(ob_win, "applyQuickPatch(s => { const w = subject.currentState.wallpaper ? Object.assign({}, subject.currentState.wallpaper) : {}; w.syncWindows = true; s.wallpaper = w }, 'Enable sync')")
        QTest.qWait(40)
        step_back = dict(screen=0, path=str(sample_wp), transition="circle", duration=60)
        assert evaluate(host2, f"wallpapers.enqueueSteps([Object.assign({json.dumps(step_back)}, {{ lib: subject.wallpapers.sharedLib }})])").toBool()
        assert evaluate(host2, "wallpapers.accentSyncTimer.pendingPath").toString() == str(sample_wp)
        deadline = time.time() + 2.5
        while time.time() < deadline and evaluate(host2, "wallpaperLayer.currentPathFor('')").toString() != str(sample_wp):
            QTest.qWait(30)
        assert evaluate(host2, "wallpaperLayer.currentPathFor('')").toString() == str(sample_wp)
        while evaluate(host2, "wallpapers.accentSyncTimer.running").toBool():
            assert time.time() < deadline
            QTest.qWait(20)
        evaluate(ob_win, "applyQuickPatch(s => { const w = Object.assign({}, s.wallpaper); w.syncWindows = false; s.wallpaper = w }, 'Disable sync')")
        assert evaluate(host2, "wallpapers.sharedLib.lastSetPath").toString() == native_before
        evaluate(lookup("welcome-wp-engine-windows", ob_win), "clicked()")
        QTest.qWait(80)
        assert evaluate(host2, "wallpaperLayer === null").toBool(), "Shell Wallpaper Layer must unload when switching back to windows"
    if step == 3:
        tab = lookup("welcome-tab-1", ob_win)
        evaluate(tab, "clicked()")
        assert tab.property("current")
    switch = lookup("welcome-" + setting, ob_win)
    before = switch.property("checked")
    evaluate(switch, "clicked()")
    assert switch.property("checked") != before, ob_win.property("statusMsg")
    evaluate(switch, "clicked()")
    assert switch.property("checked") == before
    if os.environ.get("SHELL_PREVIEWS"):
        QTest.qWait(350)
        ob_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / f"onboarding-{step}.png"))
ob_win.setProperty("tab", 1)
QTest.qWait(80)
if os.environ.get("SHELL_PREVIEWS"):
    ob_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "onboarding-changelog.png"))
ob_win.close()
QTest.qWait(50)

# Exercise connected mode on WallpaperPickerOverlay and verify it defaults to the current monitor (not "all")
evaluate(host2, "skin.popupConnected = true")
host2.openWallpaperPicker()
QTest.qWait(90)
wp_conn = next(w for w in app.topLevelWindows() if w.title() == "Wallpaper chooser" and w.isVisible())
assert wp_conn.property("connected") and wp_conn.property("shadowSize") == 0
expected_scr = (app.screens()[0].name() if app.screens() else "") or "display-0"
assert wp_conn.property("targetScreen") == expected_scr, (wp_conn.property("targetScreen"), expected_scr)
wp_conn.closePicker()
evaluate(host2, "skin.popupConnected = false")
QTest.qWait(40)

# Clear All keeps rows mounted for the fade before clearing the native center.
notes = create("widgets/Notifications/Notifications.qml", bar=bar)
items.append(notes)
notes.setParentItem(surface.contentItem())
nc = notes.findChild(QObject, "bar-notification-center")
nc.setProperty("notifications", [dict(id=1, title="Review", body="Ready", appName="Calendar", appId="calendar",
    icon="", hero="", logo="", logoCircle=False, image="", attribution="", time=0)])
notes.togglePopup()
QTest.qWait(260)
nw = next(w for w in app.topLevelWindows() if w.title() == "Notifications" and w.isVisible())
assert notes.property("popupOpen")
evaluate(lookup("notifications-clear", nw), "clicked()")
assert nc.property("count") == 1
# Sample the two animation phases independently. The saved Fast preset runs at 65% duration.
tray = lookup("notification-tray", nw)
empty_card = next(c for c in tray.childItems() if c.objectName() == "notification-empty")
outgoing = lookup("notification-list-body", nw)
slide_positions, empty_opacities = [], []
for _ in range(100):
    QTest.qWait(12)
    if nc.property("count"):
        slide_positions.append(outgoing.x())
    else:
        empty_opacities.append(empty_card.opacity())
        if empty_card.opacity() == 1:
            break
assert any(0 < x < outgoing.width() for x in slide_positions), slide_positions
assert nc.property("count") == 0
assert any(0 < a < 1 for a in empty_opacities), empty_opacities
QTest.qWait(60)
assert lookup("notification-empty", nw).opacity() == 1
assert lookup("notification-tray", nw).height() == 112
notes.togglePopup()
QTest.qWait(190)

# Exercise native widgets + Privacy Indicator + ClipboardPlus in horizontal + vertical bars
for panel in [bar, bar2]:
    for name in ("Battery", "ActiveKeys", "Recording", "Agenda", "Reminder", "ScreenTime", "FileShelf", "KeyboardInput"):
        chip = create(f"widgets/{name}/{name}.qml", bar=panel)
        items.append(chip)
        chip.setParentItem(surface.contentItem())
        if name == "ActiveKeys":
            evaluate(chip, "settings.hideWhenIdle = false")
        if name == "ScreenTime" and panel is bar:
            full_w = chip.implicitWidth()
            evaluate(chip, "settings.showLabel = false")
            QTest.qWait(30)
            icon_w = chip.implicitWidth()
            assert icon_w == 20 and icon_w < full_w, (icon_w, full_w)
            evaluate(chip, "settings.showLabel = true")
            QTest.qWait(30)
        if name == "Recording":
            assert chip.property("recording") and chip.clock(83000) == "01:23"
        if name == "Battery":
            assert chip.property("low")
        assert chip.implicitWidth() > 0, name
        chip.togglePopup()
        QTest.qWait(245)
        window = next(w for w in app.topLevelWindows() if w.title() == chip.property("heading") and w.isVisible())
        if panel is bar and name == "Recording":
            assert lookup("obs-record-pause", window) is not None
            assert lookup("obs-record-toggle", window) is not None
            assert lookup("obs-stream-toggle", window) is not None
            assert lookup("obs-scene-combo", window) is not None
            assert lookup("obs-mic-toggle", window) is not None
            assert lookup("obs-vcam-toggle", window) is not None
            assert lookup("obs-studio-toggle", window) is not None
            evaluate(lookup("obs-record-pause", window), "clicked()")
            QTest.qWait(40)
            assert chip.property("paused")
            evaluate(lookup("obs-record-pause", window), "clicked()")
            QTest.qWait(40)
            assert not chip.property("paused")
        if panel is bar and name == "ScreenTime":
            assert lookup("wellbeing-app-chrome", window) is not None
            # Verify Show all toggle expands beyond the top-15 cap inside the bar popup
            st_log = evaluate(chip, "log").toQObject()
            orig_apps = st_log.property("apps")
            st_day = str(int(st_log.property("todayStamp")))
            many = {f"app{i:02d}": {"name": f"App {i:02d}", "ms": (20 - i) * 60000, "path": ""} for i in range(1, 19)}
            st_log.setProperty("apps", {st_day: many})
            QTest.qWait(50)
            show_all_btn = lookup("wellbeing-show-all-apps", window)
            assert show_all_btn is not None and show_all_btn.isVisible()
            assert "18" in show_all_btn.property("label"), show_all_btn.property("label")
            assert find_w(window.contentItem(), "wellbeing-app-app18") is None
            evaluate(show_all_btn, "clicked()")
            QTest.qWait(50)
            assert find_w(window.contentItem(), "wellbeing-app-app18") is not None
            assert show_all_btn.property("label") == "Show top 15 apps"
            evaluate(show_all_btn, "clicked()")
            QTest.qWait(40)
            assert find_w(window.contentItem(), "wellbeing-app-app18") is None
            st_log.setProperty("apps", orig_apps)
            QTest.qWait(40)
        if panel is bar and name == "ActiveKeys":
            caps_sw = lookup("lock-toggle-capslock", window)
            assert caps_sw is not None
            before_caps = bool(caps_sw.property("checked"))
            evaluate(caps_sw, "clicked()")
            QTest.qWait(50)
            assert bool(caps_sw.property("checked")) != before_caps
            evaluate(caps_sw, "clicked()")
            QTest.qWait(40)
        if panel is bar and name == "Agenda":
            lookup("agenda-title", window).setProperty("text", "Design review")
            evaluate(lookup("agenda-add", window), "clicked()")
            QTest.qWait(120)
            assert evaluate(chip, "entries.some(e => e.title === 'Design review')").toBool()
        if panel is bar and os.environ.get("SHELL_PREVIEWS"):
            window.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / (name.lower()+"-popup.png")))
        if name == "KeyboardInput":
            if panel is bar:
                # Non-IME language hides IME section
                assert not evaluate(chip, "imeSupported").toBool()
                # Switching to Japanese exposes Hiragana / Alphanumeric + Katakana IME modes
                evaluate(chip, "keyboard.language = {language_code:'JA',country_code:'JP',full_name:'Japanese'}")
                QTest.qWait(40)
                assert lookup("keyboard-ime-section", window).isVisible()
                assert lookup("ime-mode-hiragana", window) is not None
                assert lookup("ime-mode-alphanumeric", window) is not None
                assert lookup("ime-mode-katakana", window) is not None
                assert lookup("ime-mode-half-katakana", window) is not None
                assert lookup("ime-mode-full-alpha", window) is not None
                if os.environ.get("SHELL_PREVIEWS"):
                    window.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "keyboardinput-ja-ime.png"))
                evaluate(lookup("ime-mode-hiragana", window), "clicked()")
                QTest.qWait(185)
                assert "あ" in str(chip.property("label")), chip.property("label")
                chip.togglePrimaryIme()
                QTest.qWait(30)
                assert chip.property("activeImeId") == "alphanumeric" and "A" in str(chip.property("label")), chip.property("label")
                # Switching out of an IME language to EN must hide the IME badge immediately
                # even when Shell.imeState still holds stale primary=0x11 from the previous layout.
                evaluate(host2, "setImeState({langId: 0x0411, primary: 0x11, supported: true, open: true, conv: 0x0019, hwnd: 123})")
                QTest.qWait(20)
                evaluate(chip, "keyboard.language = {language_code:'EN',country_code:'US',full_name:'English'}")
                QTest.qWait(30)
                assert not evaluate(chip, "imeSupported").toBool(), "Non-IME EN must not inherit stale JA IME state"
                assert str(chip.property("imeBadge")) == "", chip.property("imeBadge")
                assert "あ" not in str(chip.property("label")) and "A" not in str(chip.property("label")), chip.property("label")
                bar_ime = chip.findChild(QObject, "keyboard-bar-ime")
                assert bar_ime is not None and not bar_ime.isVisible()
                # Switching to another IME family (ZH) with stale JA primary must not misread JA open flag
                evaluate(chip, "keyboard.language = {language_code:'ZH',country_code:'CN',full_name:'Chinese'}")
                QTest.qWait(20)
                assert chip.property("activeImeId") == "english", chip.property("activeImeId")
                evaluate(host2, "setImeState({langId: 0, primary: 0, supported: false, open: false, conv: 0, hwnd: 0})")
                evaluate(chip, "keyboard.language = {language_code:'EN',country_code:'US',full_name:'English'}")
                QTest.qWait(30)
                chip.togglePopup()
                QTest.qWait(245)
                window = next(w for w in app.topLevelWindows() if w.title() == chip.property("heading") and w.isVisible())
            else:
                # Vertical bar must show language code AND IME badge cleanly within vertical chip width
                evaluate(chip, "keyboard.language = {language_code:'JA',country_code:'JP',full_name:'Japanese'}")
                QTest.qWait(40)
                vcode = lookup("keyboard-vbar-code", surface)
                vime = lookup("keyboard-vbar-ime", surface)
                assert vcode is not None and str(vcode.property("text")) == "JA"
                assert vime is not None and vime.isVisible()
                assert chip.implicitWidth() <= 28, chip.implicitWidth()
                evaluate(chip, "keyboard.language = {language_code:'EN',country_code:'US',full_name:'English'}")
                QTest.qWait(30)
            evaluate(lookup("keyboard-layout-1", window), "clicked()")
            assert evaluate(chip,"keyboard.sequence").toString() == "remember-refresh-id"
        else:
            chip.togglePopup()
        QTest.qWait(185)
        assert not chip.property("popupOpen")
    for wname in ["Pomodoro", "NetworkTraffic", "Privacy", "PowerPlan", "RecycleBin", "ClipboardPlus"]:
        witem = create(f"widgets/{wname}/{wname}.qml", bar=panel)
        items.append(witem)
        witem.setParentItem(surface.contentItem())
        QTest.qWait(30)
        if wname == "Privacy":
            # Idle hidden by default; lights up cleanly when Mic/Camera/Location apps are active
            assert witem.implicitWidth() == 0 and not witem.property("shown")
            evaluate(witem, 'applyStatus({screenshot:"ShareX"})')
            assert witem.property("shown") and witem.property("captured")
            evaluate(witem, 'applyStatus({mic:["Voice"]})')
            assert witem.property("micActive") and not witem.property("captured")
            evaluate(witem, 'applyStatus({cam:["Camera"]})')
            assert witem.property("camActive") and not witem.property("micActive")
            evaluate(witem, 'applyStatus({mic:["Discord"], cam:["OBS"], loc:[], screenshare:["Chrome"], capture:["Screen share"]})')
            QTest.qWait(30)
            assert witem.property("captured") and witem.property("sharing")
            assert evaluate(witem, "captureApps.includes('Chrome')").toBool()
            assert witem.property("shown") and witem.implicitWidth() > 0 and witem.implicitHeight() > 0
            if panel is bar:
                witem.togglePopup()
                QTest.qWait(120)
                if os.environ.get("SHELL_PREVIEWS"):
                    pr_win = next((w for w in app.topLevelWindows() if w.title() == "Privacy indicator" and w.isVisible()), None)
                    if pr_win:
                        pr_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "privacy-popup.png"))
                witem.togglePopup()
                QTest.qWait(40)
            continue
        assert witem.implicitWidth() > 0 and witem.implicitHeight() > 0, (wname, panel is bar2)
        if wname == "NetworkTraffic":
            if panel is bar2:
                original_width = panel.width()
                panel.setWidth(44)
                QTest.qWait(30)
                assert witem.implicitWidth() <= panel.property("chipCrossSize") - 4
                for direction in ["down", "up"]:
                    label = witem.findChild(QObject, "net-rate-" + direction)
                    assert label and label.property("contentWidth") * label.scale() <= label.width() + 0.1
                panel.setWidth(original_width)
                QTest.qWait(30)
                assert witem.implicitWidth() <= 34, ("Vertical NetworkTraffic overflow", witem.implicitWidth())
            else:
                evaluate(witem, "settings.consistentWidth = true")
                evaluate(witem, "settings.minWidth = 168")
                QTest.qWait(20)
                assert witem.implicitWidth() >= 168, ("Consistent width must lock minWidth", witem.implicitWidth())
            evaluate(witem, "settings.downloadColor = '#00cc66'")
            evaluate(witem, "settings.uploadColor = '#ff4488'")
            QTest.qWait(20)
            down_obj = witem.findChild(QObject, "net-rate-down" if panel is bar2 else "net-down-text")
            up_obj = witem.findChild(QObject, "net-rate-up" if panel is bar2 else "net-up-text")
            assert down_obj and down_obj.property("color").name() == "#00cc66", down_obj.property("color").name()
            assert up_obj and up_obj.property("color").name() == "#ff4488", up_obj.property("color").name()
            evaluate(witem, "settings.downloadColor = ''")
            evaluate(witem, "settings.uploadColor = ''")
            QTest.qWait(20)
        if panel is bar and wname == "RecycleBin":
            # Mock RecycleBin has itemCount=7, sizeBytes=52428800 (50 MB); test either / both / items / size / always rules
            evaluate(witem, "settings.showRule = 'either'; subject.settings.minItems = 10; subject.settings.minSizeMB = 100")
            assert not witem.property("shown") and witem.implicitWidth() == 0
            evaluate(witem, "settings.minItems = 5")
            assert witem.property("shown") and witem.implicitWidth() > 0
            evaluate(witem, "settings.minItems = 20; subject.settings.minSizeMB = 40")
            assert witem.property("shown")
            evaluate(witem, "settings.showRule = 'both'; subject.settings.minItems = 5; subject.settings.minSizeMB = 100")
            assert not witem.property("shown")
            evaluate(witem, "settings.minSizeMB = 40")
            assert witem.property("shown")
            evaluate(witem, "settings.showRule = 'items'; subject.settings.minItems = 10")
            assert not witem.property("shown")
            evaluate(witem, "settings.showRule = 'size'; subject.settings.minSizeMB = 60")
            assert not witem.property("shown")
            evaluate(witem, "settings.minSizeMB = 50")
            assert witem.property("shown")
            evaluate(witem, "settings.showRule = 'always'; subject.settings.minItems = 1; subject.settings.minSizeMB = 100")
            assert witem.property("shown")
        if panel is bar and wname != "ClipboardPlus":
            witem.togglePopup()
            QTest.qWait(140)
            pop_name = {"Pomodoro": "pomodoro-popup", "NetworkTraffic": "traffic-popup", "PowerPlan": "powerplan-popup", "RecycleBin": "recyclebin-popup"}[wname]
            pop_title = {"Pomodoro": "Pomodoro", "NetworkTraffic": "Network traffic", "PowerPlan": "Power plan", "RecycleBin": "Recycle Bin"}[wname]
            wpop = witem.findChild(QObject, pop_name)
            assert wpop and wpop.property("visible"), (wname, pop_name)
            if os.environ.get("SHELL_PREVIEWS"):
                wpop_win = next((w for w in app.topLevelWindows() if w.title() == pop_title and w.isVisible()), None)
                if wpop_win:
                    wpop_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / f"{pop_name}.png"))
            witem.togglePopup()
            QTest.qWait(40)

# Exercise full-screen Clipboard+ Workspace: categories (no emoji category!), Emoji Chooser, full-header note drag, click-outside
counts = evaluate(host2, f'seedClipboardPlus("{wp_a}")').toVariant()
assert counts["image"] >= 1 and counts["color"] >= 1 and counts["link"] >= 1 and counts["code"] >= 1 and counts["files"] >= 1, counts
assert "emoji" not in counts, "Emoji must NOT be a clipboard category"


def open_clipboard_overlay():
    host2.openClipboardPlus()
    # A loaded offscreen renderer can miss several frames while building the window.
    deadline = time.monotonic() + 2
    while time.monotonic() < deadline:
        window = host2.property("clipboardPlus")
        if window and window.isVisible() and window.property("reveal") > 0.5:
            assert window.objectName() == "clipboard-plus-overlay"
            return window
        QTest.qWait(15)
    raise AssertionError("Clipboard+ did not open and animate within two seconds")


cp_win = open_clipboard_overlay()
# Verify pinned items are excluded from bottom history strip and render in compact pinned cards
assert evaluate(cp_win, "filteredEntries.every(e => !e.pinned)").toBool(), "Pinned entries must not clutter bottom history strip"
assert cp_win.property("focusZone") == "history"
assert lookup("cp-history-keys", cp_win).hasActiveFocus()
QTest.keyClick(cp_win, Qt.Key_Right)
assert cp_win.property("historyIndex") == 1
QTest.keyClick(cp_win, Qt.Key_Left)
assert cp_win.property("historyIndex") == 0
# Verify keyboard Tab navigation cycles through configured tabFlow
cp_win.focusTabZone("search")
QTest.qWait(30)
assert cp_win.property("focusZone") == "search", (cp_win.property("focusZone"),cp_win.property("awaitingFocus"),errors[-5:])
cp_win.stepTabZone(1)
QTest.qWait(30)
assert cp_win.property("focusZone") == "history"
cp_win.stepTabZone(1)
QTest.qWait(30)
assert cp_win.property("focusZone") == "pinned"
cp_win.stepTabZone(-1)
QTest.qWait(30)
assert cp_win.property("focusZone") == "history"
if os.environ.get("SHELL_PREVIEWS"):
    cp_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "clipboard-plus.png"))
# Item 1: Emoji Chooser toggle & pick
cp_win.setProperty("emojiOpen", True)
QTest.qWait(80)
if os.environ.get("SHELL_PREVIEWS"):
    cp_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "clipboard-plus-emoji.png"))
cp_win.pickEmoji("🔥")
QTest.qWait(40)
assert cp_win.property("copiedEmoji") == "🔥"
cp_win.setProperty("emojiOpen", False)
# Item 3: Drag sticky note from CENTER of colored header (previously blocked by TextInput!)
def find_obj_in(win_obj, obj_name):
    q = [win_obj.contentItem()]
    while q:
        cur = q.pop()
        if cur.objectName() == obj_name:
            return cur
        q.extend(cur.childItems())
    return None
note_item = find_obj_in(cp_win, "cp-note-0")
note_drag = find_obj_in(cp_win, "cp-note-drag-0")
assert note_item is not None and note_drag is not None
assert note_drag.width() > 140, f"Note drag handle should cover full header width, got {note_drag.width()}"
start_x = note_item.x()
mid_pt = note_drag.mapToScene(QPoint(round(note_drag.width() * 0.55), 18)).toPoint()
QTest.mousePress(cp_win, Qt.LeftButton, Qt.NoModifier, mid_pt)
QTest.mouseMove(cp_win, QPoint(mid_pt.x() + 90, mid_pt.y() + 24))
QTest.mouseRelease(cp_win, Qt.LeftButton, Qt.NoModifier, QPoint(mid_pt.x() + 90, mid_pt.y() + 24))
QTest.qWait(60)
note_item = find_obj_in(cp_win, "cp-note-0")
assert note_item is not None and note_item.x() > start_x + 40, (start_x, note_item.x() if note_item else None)
# Debounced saves must preserve the editor, caret, and next keystroke.
body = lookup("cp-note-body-0", cp_win)
body.forceActiveFocus()
body.setProperty("cursorPosition", 2)
for position, key in enumerate((Qt.Key_A, Qt.Key_B), 3):
    QTest.keyClick(cp_win, key)
    QTest.qWait(480)
    assert lookup("cp-note-body-0", cp_win) == body and body.hasActiveFocus()
    assert body.property("cursorPosition") == position
    assert body.property("savedText") == body.property("text")
# Switch category filter inside Clipboard+ Workspace
cp_win.setProperty("category", "code")
QTest.qWait(40)
assert evaluate(cp_win, "filteredEntries.length").toInt() >= 1
cp_win.setProperty("category", "all")
# Item 2: Verify clickOutsideToClose dismisses & cleanly destroys Clipboard+ (fresh HWND on every open!)
body.forceActiveFocus()
QTest.keyClick(cp_win, Qt.Key_C)
closing_text = body.property("text")
assert closing_text != body.property("savedText")
QTest.mouseClick(cp_win, Qt.LeftButton, Qt.NoModifier, QPoint(cp_win.width() - 22, 160))
QTest.qWait(90)
assert host2.property("clipboardPlus") is None, "Clipboard+ must destroy its HWND on close so 2nd open never inherits stale DWM state"
# Item 1: Verify 2nd open succeeds cleanly with backdrop active AND again cleanly with backdrop = none (Off)
cp_win2 = open_clipboard_overlay()
assert cp_win2.property("backdropActive"), "Mica/blur backdrop must be active when selected"
assert lookup("cp-note-body-0", cp_win2).property("text") == closing_text
# The process stub records arguments without touching the Windows clipboard.
QTest.keyClick(cp_win2, Qt.Key_Return)
assert evaluate(host2, "clipboardCopyArgs.slice(-2).join(',')").toString() == "-PasteTo,1"
QTest.qWait(90)
assert host2.property("clipboardPlus") is None
# Switch clipboard backdrop to 'none' (Off) via Shell.source and verify a fresh open has backdropActive == False
raw_cfg = store.data[path]
hdr_line = raw_cfg.splitlines()[0]
hdr_obj = json.loads(hdr_line.removeprefix("# Yasbrutalist v1 "))
hdr_obj["clipboard"]["backdrop"] = "none"
hdr_obj["clipboard"]["coverBars"] = False
hdr_obj["clipboard"]["pasteOnSelect"] = False
store.data[path] = "# Yasbrutalist v1 " + json.dumps(hdr_obj, separators=(",", ":"), ensure_ascii=False) + "\n" + "\n".join(raw_cfg.splitlines()[1:]) + "\n"
host2.refreshSource()
if host2.property("editor"):
    host2.property("editor").reloadFile()
QTest.qWait(40)
cp_win3 = open_clipboard_overlay()
assert not cp_win3.property("backdropActive"), "Backdrop Off ('none') must NOT activate DWM blur"
# Both the input area and the backdrop must stay clear of the bars.
insets = evaluate(cp_win3, "insets").toVariant()
assert sum(insets.values()) > 0
assert cp_win3.geometry() == cp_win3.screen().geometry().adjusted(
    insets["left"], insets["top"], -insets["right"], -insets["bottom"])
QTest.keyClick(cp_win3, Qt.Key_Enter)
assert cp_win3.isVisible() and cp_win3.property("copiedUid")
assert evaluate(host2, "clipboardCopyArgs.slice(-2).join(',')").toString() == "-PasteTo,0"
cp_win3.closeWorkspace()
QTest.qWait(90)
assert host2.property("clipboardPlus") is None
# Restore original config
store.data[path] = raw_cfg
host2.refreshSource()
if host2.property("editor"):
    host2.property("editor").reloadFile()
QTest.qWait(40)

# Exercise Diagnostics page (page 12) in Shell Settings with a realistic simulated report
diag_ed = host2.property("editor")
if diag_ed:
    diag_ed.setProperty("page", 12)
    QTest.qWait(90)
    diag_page = diag_ed.findChild(QObject, "diagnostics-page")
    assert diag_page is not None
    assert evaluate(diag_page, 'storageRows.some(r => r.id === "lyrics-cache" && r.path.endsWith("lyrics-cache.json"))').toBool()
    diag_page.setProperty("loading", False)
    diag_page.setProperty("report", {
        "ok": True, "os": "Windows 11 26H2 (Build 26300)", "build": 26300, "checkedAt": "13:55:00",
        "yasb": {"running": True, "pid": 12345, "memoryMb": 118.4, "yasbcPath": "C:\\Program Files\\YASB\\yasbc.exe", "version": "YASB v3.0.0"},
        "dependencies": [
            {"id": "yasb", "name": "YASB 3 & yasbc CLI", "category": "Required", "status": "ok", "detail": "YASB v3.0.0 · Running (PID 12345, 118.4 MB)", "path": "C:\\Program Files\\YASB\\yasbc.exe", "installCmd": ""},
            {"id": "matugen", "name": "Matugen (Wallpaper color generator)", "category": "Optional", "status": "ok", "detail": "matugen 4.2.0", "path": "C:\\Users\\PC\\.cargo\\bin\\matugen.exe", "installCmd": ""},
            {"id": "pipx", "name": "pipx (Global Python CLI installer)", "category": "Optional", "status": "missing", "detail": "Not installed · Optional alternative to uvx", "path": "", "installCmd": "pip install --user pipx"}
        ],
        "storage": [
            {"id": "config", "label": "Shell configuration (bars, widgets, hotzones, hotkeys)", "path": "C:\\Users\\PC\\.config\\yasb\\config.yaml", "exists": True, "kind": "file", "info": "3.9 KB"},
            {"id": "dataDir", "label": "Widget & theme data (Matugen, Notes, Tasks, Clipboard, Pomodoro)", "subtitle": "backdrop_cmd.json, onboarding.json, matugen.json, theme.json, clipboard.json (+3 more)", "path": "C:\\Users\\PC\\AppData\\Local\\yasb\\data", "exists": True, "kind": "dir", "info": "8 files · 42.1 KB"}
        ],
        "logHealth": {"exists": True, "totalLines": 120, "errorCount": 0, "crashCount": 0, "bindingLoops": 0, "timerWarnCount": 0, "lastError": ""},
        "hotkeyProbes": [{"action": "wallpapers", "keys": "Alt+Shift+W", "status": "ok", "note": "Claimed by YASB"}]
    })
    QTest.qWait(70)
    if os.environ.get("SHELL_PREVIEWS"):
        diag_ed.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "page-12.png"))
        scr_d = diag_ed.findChild(QObject, "settings-scroll")
        if scr_d:
            scr_d.setProperty("contentY", 540)
            QTest.qWait(60)
            diag_ed.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "diag-storage.png"))
            scr_d.setProperty("contentY", 0)
    diag_ed.setProperty("page", 0)
    QTest.qWait(40)

# Exercise new Divider, Volume (showValue), VolumeBrightness, Active Open Indicator, AND Live Bar Widget Updates without bar reload!
mod_widgets = {
    "center": [
        {"name": "Volume", "url": QUrl.fromLocalFile(str(root / "widgets/Volume/Volume.qml"))},
        {"name": "Divider", "url": QUrl.fromLocalFile(str(root / "widgets/Divider/Divider.qml"))},
        {"name": "VolumeBrightness", "url": QUrl.fromLocalFile(str(root / "widgets/VolumeBrightness/VolumeBrightness.qml"))},
        {"name": "Clipboard", "url": QUrl.fromLocalFile(str(root / "widgets/Clipboard/Clipboard.qml"))},
        {"name": "BrutClock", "url": QUrl.fromLocalFile(str(root / "widgets/BrutClock/BrutClock.qml"))}
    ]
}
mod_ctx = create(yasb / "BarContext.qml", theme=theme, name="yasb-bar", edge="top", widgets=mod_widgets)
mod_bar = create("layouts/neobrutal.qml", context=mod_ctx, width=900, height=48)
mod_win = QQuickWindow()
mod_win.resize(900, 48)
mod_win.setPosition(0, 0)
mod_bar.setParentItem(mod_win.contentItem())
mod_win.show()
QTest.qWait(140)
# Divider must NOT get a raised chip in bar.shapes.chips (4 chips for Volume, VolumeBrightness, Clipboard, BrutClock)
assert evaluate(mod_bar, "shapes.chips.length").toInt() == 4, evaluate(mod_bar, "shapes.chips.length").toInt()
# Divider neighbor-aware auto-hide: hiding Volume leaves no visible widget to Divider's left, so Divider hides automatically!
assert evaluate(mod_bar, "centerSlot.content.children[1].visible").toBool(), "Divider should be visible between Volume and VolumeBrightness"
evaluate(mod_bar, "centerSlot.content.children[0].visible = false")
QTest.qWait(40)
assert not evaluate(mod_bar, "centerSlot.content.children[1].visible").toBool(), "Divider must auto-hide when left neighbor is hidden"
evaluate(mod_bar, "centerSlot.content.children[1].item.settings.autoHide = false")
QTest.qWait(40)
assert evaluate(mod_bar, "centerSlot.content.children[1].visible").toBool(), "Divider must stay visible when autoHide is off"
evaluate(mod_bar, "centerSlot.content.children[1].item.settings.autoHide = true")
evaluate(mod_bar, "centerSlot.content.children[0].visible = true")
QTest.qWait(40)
assert evaluate(mod_bar, "centerSlot.content.children[1].visible").toBool(), "Divider must reappear when left neighbor returns"
vol_item = evaluate(mod_bar, "centerSlot.content.children[0].item").toQObject()
vb_item = evaluate(mod_bar, "centerSlot.content.children[2].item").toQObject()
clip_item = evaluate(mod_bar, "centerSlot.content.children[3].item").toQObject()
live_clk_item = evaluate(mod_bar, "centerSlot.content.children[4].item").toQObject()
# Item 2 & 3: Mutating config.yaml updates BOTH mounted bar widget settings (BrutClock format) AND live hotkeySpec immediately with ZERO bar reload!
orig_cfg_live = store.data[path]
live_hdr = json.loads(orig_cfg_live.splitlines()[0].removeprefix("# Yasbrutalist v1 "))
live_hdr["bars"][0].setdefault("settings", {}).setdefault("BrutClock", {})["format"] = "hh:mm AP"
# An explicitly blocked shortcut can also launch the shell replacement.
live_hdr["hotkeys"]["items"]["clipboardPlus"] = {"enabled": True, "keys": "Win+V"}
live_hdr["hotkeys"]["blocked"].append({"id": "blk-v", "enabled": True, "keys": "Win+V"})
live_hdr["hotkeys"]["items"]["launcher"] = {"enabled": True, "keys": "Win+\\"}
store.data[path] = "# Yasbrutalist v1 " + json.dumps(live_hdr, separators=(",", ":"), ensure_ascii=False) + "\n" + "\n".join(orig_cfg_live.splitlines()[1:]) + "\n"
host2.refreshSource()
QTest.qWait(100)
assert evaluate(live_clk_item, "settings.format").toString() == "hh:mm AP", "BrutClock bar widget must update immediately on Save without bar reload"
assert "clipboardPlus=win+v" in host2.property("hotkeySpec")
assert "win+v" in host2.property("blockSpec").split(";")
assert "launcher=win+backslash" in host2.property("hotkeySpec"), f"Live hotkeySpec must update immediately with OEM backslash key, got {host2.property('hotkeySpec')}"
store.data[path] = orig_cfg_live
host2.refreshSource()
QTest.qWait(80)
# Item 10: Volume showValue shows numeric level in bar
evaluate(vol_item, "settings.showValue = true")
QTest.qWait(40)
assert "%" in evaluate(vol_item, "barText").toString()
# Copied markup must never trigger image loading in a hidden color preview.
clip_item.recordText('<img src="assets/screenshots/clipboard-preview-test.png">')
clip_item.togglePopup()
QTest.qWait(100)
clip_pop = clip_item.findChild(QObject, "clipboard-popup")
assert clip_pop and clip_pop.property("visible")
assert clip_pop.findChild(QObject, "clip-pause") is None
clip_item.togglePopup()
QTest.qWait(60)
# Item 17 & 8: VolumeBrightness scroll steps + popupOpen + active open indicator on bar chip!
evaluate(vb_item, "settings.volumeStep = 5")
evaluate(vb_item, "settings.brightnessStep = 10")
evaluate(vb_item, "stepVolume(true)")
evaluate(vb_item, "stepBrightness(true)")
QTest.qWait(40)
assert "75%" in vb_item.findChild(QObject, "vb-vol-text").property("text")
assert "65%" in vb_item.findChild(QObject, "vb-bri-text").property("text")
vb_item.togglePopup()
QTest.qWait(140)
assert vb_item.property("popupOpen") is True
vb_loader = evaluate(mod_bar, "centerSlot.content.children[2]").toQObject()
active_ind = vb_loader.findChild(QObject, "widget-active-indicator")
assert active_ind is not None and active_ind.isVisible(), "Active open indicator must appear on chip while popup is open"
if os.environ.get("SHELL_PREVIEWS"):
    vb_pop_win = next((w for w in app.topLevelWindows() if w.title() == "Volume & Brightness" and w.isVisible()), None)
    if vb_pop_win:
        vb_pop_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "volume-brightness-popup.png"))
vb_item.togglePopup()
QTest.qWait(220)
assert not active_ind.isVisible()
mod_win.hide()
QTest.qWait(60)

bar.openContextMenu(QPoint(100, 10))
QTest.qWait(90)
menu_win = next(w for w in app.topLevelWindows() if w.title() == "Bar menu" and w.isVisible())
assert menu_win.height() <= 480, f"Bar context menu must be height-capped and scrollable, got {menu_win.height()}"
if os.environ.get("SHELL_PREVIEWS"):
    menu_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "bar-menu.png"))
menu_win.close()
QTest.qWait(40)

vol_w = create("widgets/Volume/Volume.qml", bar=bar)
items.append(vol_w)
vol_w.togglePopup()
QTest.qWait(100)
vol_pop = next((w for w in app.topLevelWindows() if w.title() == "Volume" and w.isVisible()), None)
assert vol_pop is not None
dev_btn = find_w(vol_pop.contentItem(), "volume-devices-btn")
assert dev_btn is not None and dev_btn.isVisible() and dev_btn.property("label") == "Devices"
if os.environ.get("SHELL_PREVIEWS"):
    vol_pop.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "volume-popup.png"))
vol_w.togglePopup()
QTest.qWait(40)
host2.openPanel()
QTest.qWait(420)
center = host2.property("center")
assert center and center.property("visible"), errors[-5:]
popup = next(window for window in app.topLevelWindows() if window.title() == "Control center")
def find_in(win_obj, obj_name):
    q = [win_obj.contentItem()]
    while q:
        cur = q.pop()
        if cur.objectName() == obj_name:
            return cur
        q.extend(cur.childItems())
    return None
assert find_in(popup, "cc-weather-card").isVisible()
# Compare against the painted surface, excluding the floating popup's shadow.
surface_item = center.property("backdropItem")
for section in ("cc-weather-card", "cc-media-card", "cc-tiles-grid", "cc-speaker-row"):
    item = find_in(popup, section)
    left = item.mapToItem(surface_item, QPointF(0, 0)).x()
    right = surface_item.width() - left - item.width()
    assert left == right == 16, (section, left, right)
# Include optional tiles in this fixture so their row drawers can be tested.
evaluate(center, 'tileOrderDraft = ["Wi-Fi","Bluetooth","Microphone","Do not disturb","Palette","Screenshot","Display","Accessibility"]')
evaluate(center, "tileSizesDraft = ({})")
QTest.qWait(60)
grid = find_in(popup, "cc-tiles-grid")
assert max(child.x() + child.width() for child in grid.childItems() if child.isVisible()) == grid.width()
assert find_in(popup, "cc-tab-audio") is None, "Control Center must remain single-view without tabs"
# Verify Control Center Now Playing card uses non-cached artwork and hides cleanly on empty stale session
cc_media_thumb = find_in(popup, "cc-media-thumb")
assert cc_media_thumb is not None and cc_media_thumb.property("cache") is False
assert cc_media_thumb.property("asynchronous") is False
cc_media_src = center.findChild(QObject, "cc-media-source")
assert cc_media_src is not None
cc_media_card = find_in(popup, "cc-media-card")
assert cc_media_card.isVisible()
cc_media_src.setProperty("playing", False)
cc_media_src.setProperty("title", "")
cc_media_src.setProperty("artist", "")
QTest.qWait(40)
assert not cc_media_card.isVisible(), "Control Center Now Playing card must hide on empty/stale session"
cc_media_src.setProperty("title", "New Fresh Song")
cc_media_src.setProperty("artist", "Fresh Artist")
cc_media_src.setProperty("playing", True)
QTest.qWait(50)
assert cc_media_card.isVisible()
if os.environ.get("SHELL_PREVIEWS"):
    assert popup.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "control-center.png"))
# Clicking Palette opens the inline Palette chooser directly underneath the Palette tile row
prev_skin = evaluate(host2, "skin.currentId").toString()
evaluate(center, 'action("Palette")')
QTest.qWait(250)
assert evaluate(center, "paletteOpen").toBool()
pal_box = find_in(popup, "cc-palette-chooser")
assert pal_box is not None and pal_box.isVisible()
pal_tile = find_in(popup, "control-Palette")
assert pal_box.mapToItem(surface_item, QPointF(0, 0)).y() > pal_tile.mapToItem(surface_item, QPointF(0, 0)).y()
if os.environ.get("SHELL_PREVIEWS"):
    popup.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "control-center-palette.png"))
# Verify inline Wi-Fi, Bluetooth, Display (Win+P), and Accessibility (Win+A) drawers open directly under their tile row
for tile_key, picker_name in [("Wi-Fi", "cc-wifi-picker"), ("Bluetooth", "cc-bt-picker"), ("Display", "cc-display-picker"), ("Accessibility", "cc-a11y-picker")]:
    evaluate(center, f'toggleExpandTile({json.dumps(tile_key)})')
    QTest.qWait(240)
    picker_item = find_in(popup, picker_name)
    assert picker_item is not None and picker_item.isVisible(), f"Control center inline {tile_key} picker must be visible"
    tile_item = find_in(popup, "control-" + tile_key)
    picker_y = picker_item.mapToItem(surface_item, QPointF(0, 0)).y()
    tile_y = tile_item.mapToItem(surface_item, QPointF(0, 0)).y()
    assert picker_y > tile_y, f"{tile_key} drawer must appear below its tile"
    if tile_key == "Bluetooth":
        mic_tile = find_in(popup, "control-Microphone")
        if mic_tile is not None:
            mic_y = mic_tile.mapToItem(surface_item, QPointF(0, 0)).y()
            assert picker_y < mic_y, f"Bluetooth drawer ({picker_y}) must appear directly under Row 0 and above Microphone ({mic_y})"
        if os.environ.get("SHELL_PREVIEWS"):
            popup.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "control-center-bt.png"))
evaluate(center, 'expandedTile = ""')
QTest.qWait(260)
assert find_in(popup, "cc-a11y-picker") is None, "Collapsed tile drawer Loader must unload after animation"
evaluate(center, 'action("Palette")')
QTest.qWait(250)
nord_btn = find_in(popup, "cc-palette-nord")
assert nord_btn is not None
nord_btn.clicked.emit()
QTest.qWait(60)
assert evaluate(host2, "skin.currentId").toString() == "nord"
evaluate(host2, f'skin.select("{prev_skin}")')
evaluate(center, 'action("Palette")')
QTest.qWait(40)
evaluate(center, 'action("Wi-Fi")')
assert evaluate(center, 'quick["Wi-Fi"][2]').toBool()
# Control Center Power button opens the full-screen Power Menu dialog (like PowerMenu widget)
pwr_btn = find_in(popup, "cc-power-btn")
assert pwr_btn is not None
pwr_btn.clicked.emit()
QTest.qWait(120)
assert not popup.isVisible(), "Control Center popup should close when opening Power Menu dialog"
pwr_overlay = next((w for w in app.topLevelWindows() if w.objectName() == "power-menu-overlay" and w.isVisible()), None)
assert pwr_overlay is not None, "Control Center power button must open full-screen PowerMenuOverlay"
assert lookup("power-lock", pwr_overlay).isVisible()
assert lookup("power-restart", pwr_overlay).isVisible()
assert lookup("power-shutdown", pwr_overlay).isVisible()
if os.environ.get("SHELL_PREVIEWS"):
    pwr_overlay.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "control-center-power.png"))
evaluate(pwr_overlay, 'dismiss("")')
QTest.qWait(260)
assert not any(w.objectName() == "power-menu-overlay" and w.isVisible() for w in app.topLevelWindows())
center.showPanel()
QTest.qWait(80)
assert popup.isVisible()
edit_btn = find_in(popup, "cc-edit-btn")
assert edit_btn is not None
edit_btn.clicked.emit()
QTest.qWait(220)
assert find_in(popup, "cc-inline-editor").isVisible()
assert find_in(popup, "cc-tiles-grid").isVisible()

def cc_point(name):
    item = lookup(name, popup)
    return item.mapToScene(QPointF(item.width()/2, item.height()/2)).toPoint()


scroll = lookup("cc-scroll", popup)
scroll.setProperty("contentY", max(0, grid.mapToScene(QPointF()).y() - 100))
QTest.qWait(50)
for size in ("compact", "standard", "wide"):
    QTest.mouseClick(popup, Qt.LeftButton, Qt.NoModifier, cc_point("cc-tile-size-Wi-Fi-" + size))
    QTest.qWait(80)
    assert evaluate(center, "tileSizesDraft['Wi-Fi']").toString() == size.title()
assert lookup("control-Wi-Fi", popup).width() == grid.width()
start = cc_point("cc-tile-drag-Bluetooth")
end = cc_point("control-Wi-Fi")
QTest.mousePress(popup, Qt.LeftButton, Qt.NoModifier, start)
QTest.mouseMove(popup, end, 20)
QTest.qWait(40)
assert lookup("cc-drag-ghost", popup).isVisible()
QTest.mouseRelease(popup, Qt.LeftButton, Qt.NoModifier, end)
QTest.qWait(80)
assert not find_in(popup, "cc-drag-ghost").isVisible()
assert evaluate(center, "tileOrderDraft[0]").toString() == "Bluetooth"
lookup("control-Bluetooth", popup).forceActiveFocus()
for arrow, index in [(Qt.Key_Right, 1), (Qt.Key_Left, 0)]:
    QTest.keyClick(popup, arrow)
    QTest.qWait(80)
    assert evaluate(center, f"tileOrderDraft[{index}]").toString() == "Bluetooth"
    assert lookup("control-Bluetooth", popup).hasActiveFocus()
if os.environ.get("SHELL_PREVIEWS"):
    popup.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "control-center-edit.png"))
find_in(popup, "cc-edit-done").clicked.emit()
QTest.qWait(220)
assert not find_in(popup, "cc-inline-editor").isVisible()
center.hide()
QTest.qWait(240)
center.showPanel()
QTest.qWait(120)
assert evaluate(center, "tileOrderDraft[0]").toString() == "Bluetooth"
assert lookup("control-Wi-Fi", popup).width() == grid.width()
center.setProperty("devices", "Speaker")
QTest.qWait(60)
evaluate(center, 'action("Screenshot")')
assert host2.cancelCapture(), "Snipping Tool must be scheduled after hiding Control Center"
assert not popup.isVisible()
# Verify custom BrutBarMenu builds configured items including custom Windows Terminal entry
bmenu = create("shell/BrutMenu/components/BrutBarMenu.qml", bar=bar, position=QPoint(40, 56), area=QRect(0, 0, 1280, 720), selfManaged=False)
QTest.qWait(90)
assert bmenu.isVisible()
bm_inner = bmenu.findChild(QObject, "bar-context-menu")
assert bm_inner is not None
assert evaluate(bm_inner, "count").toInt() >= 12
bm_texts = [evaluate(bm_inner, f"itemAt({i}).text").toString() for i in range(evaluate(bm_inner, "count").toInt())]
assert "Windows Terminal" in bm_texts, bm_texts
assert bm_texts.count("Take Screenshot") == 1, bm_texts
if os.environ.get("SHELL_PREVIEWS"):
    bmenu.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "bar-context-menu.png"))
host2.clearAllToasts()
QTest.qWait(350)
evaluate(bm_inner, f"itemAt({bm_texts.index('Take Screenshot')}).triggered()")
bmenu.close()
QTest.qWait(60)
assert context.property("screenshots") == 1
assert context2.property("screenshots") == 0
# Verify widget-specific right-click context menu shows Widget Settings + dedicated settings + Open Bar Menu
wmenu = create("shell/BrutMenu/components/BrutBarMenu.qml", bar=bar, position=QPoint(40, 56), area=QRect(0, 0, 1280, 720), selfManaged=False, targetWidget="Notifications")
QTest.qWait(90)
assert wmenu.isVisible()
assert str(wmenu.property("resolvedWidget")) == "Notifications"
wm_inner = wmenu.findChild(QObject, "bar-context-menu")
assert wm_inner is not None
wm_texts = [evaluate(wm_inner, f"itemAt({i}).text").toString() for i in range(evaluate(wm_inner, "count").toInt())]
assert "Widget Settings" in wm_texts, wm_texts
assert "Notification Settings" in wm_texts, wm_texts
assert "Bar Settings" in wm_texts, wm_texts
assert "Open Bar Menu" in wm_texts, wm_texts
if os.environ.get("SHELL_PREVIEWS"):
    wmenu.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "widget-context-menu.png"))
wmenu.close()
QTest.qWait(40)
# Regression: right-clicking a widget whose popup is open must dismiss the popup
# instead of stranding it unfocused after the context menu closes.
ctx_widget = create("widgets/Weather/Weather.qml", bar=bar)
items.append(ctx_widget)
ctx_widget.togglePopup()
QTest.qWait(240)
assert ctx_widget.property("popupOpen")
ctx_menu = create("shell/BrutMenu/components/BrutBarMenu.qml", bar=bar, position=QPoint(40, 56),
                  area=QRect(0, 0, 1280, 720), selfManaged=False, targetWidget="Weather")
QTest.qWait(240)
assert not ctx_widget.property("popupOpen"), "Right-clicking an open widget must dismiss its popup"
ctx_menu.close()
QTest.qWait(60)
assert host2.property("toastStack").property("toastCount") == 1
assert evaluate(host2, 'toastStack.toastModel.get(0).screenshotUrl').toString() == "file:///test.png"

# A fullscreen transition hides an existing screenshot alert and drops new toasts.
host2.coverAllScreens()
QTest.qWait(20)
assert host2.property("toastStack").property("toastCount") == 0
host2.pushToastRaw("GameAlert", "Hidden", "No uncovered target")
QTest.qWait(40)
assert host2.property("toastStack").property("toastCount") == 0
host2.coverScreen(False)
QTest.qWait(40)
assert not visible_toast_windows()
host2.pushToastRaw("Preview", "Visible", "Fullscreen ended")
QTest.qWait(40)
assert host2.property("toastStack").property("toastCount") == 1
toast_win_chk = next((w for w in app.topLevelWindows() if w.objectName() == "yasbrutalist-toasts" and w.isVisible()), None)
assert toast_win_chk is not None and find_in(toast_win_chk, "toast-open-0") is not None, "Toast must render Open App button"
host2.property("toastStack").activateToast(host2.property("toastStack").uidAt(0), 777, "PowerShell")
QTest.qWait(40)
assert evaluate(host2.property("toastStack"), "center.lastActivatedId").toInt() == 777, "Toast Open button must call center.activate(nativeId)"
host2.clearAllToasts()
QTest.qWait(350)
QTest.qWait(20)
# Use the host's actual slot loaders, exercising both orientations and the old visualizer ID.
for edge in ["left", "bottom"]:
    names = ["Media", "SpeakerWave" if edge == "left" else "Visualizer"]
    grouped = {"center": [{"name": name, "url": QUrl.fromLocalFile(str(root / f"widgets/{name}/{name}.qml"))} for name in names]}
    ctx = create(yasb / "BarContext.qml", theme=theme, name="bar-1", edge=edge, widgets=grouped)
    actual = create("layouts/neobrutal.qml", context=ctx, width=64 if edge == "left" else 900, height=900 if edge == "left" else 64)
    screen = QQuickWindow()
    screen.resize(900, 900)
    screen.setPosition(-950, 100)
    actual.setParentItem(screen.contentItem())
    screen.show()
    QTest.qWait(120)
    assert evaluate(actual, "shapes.chips.length").toInt() == 1
    # User-grouped widgets join cleanly without a seam dot.
    assert evaluate(actual, "shapes.dots.length").toInt() == 0
    assert evaluate(actual, "shapes.chips[0].segments.length").toInt() == 1
    if edge == "bottom":
        corners = [w for w in app.topLevelWindows() if w.title() == "Frame corner" and w.isVisible() and w.transientParent() == screen]
        assert len(corners) == 2 and all(w.width() == 32 for w in corners), [(w.x(), w.y(), w.width()) for w in corners]
        start_width = evaluate(actual, "frame.start.width").toInt()
        end_width = evaluate(actual, "frame.end.width").toInt()
        assert screen.x() < 0 and sorted(w.x() for w in corners) == [
            screen.x() + start_width, screen.x() + 900 - end_width - 32
        ], (screen.x(), start_width, end_width, [w.x() for w in corners])
        if os.environ.get("SHELL_PREVIEWS"):
            corners[0].grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "corner.png"))
            screen.grabWindow().copy(0,0,900,64).save(str(Path(os.environ["SHELL_PREVIEWS"]) / "frame.png"))
    # A missed native fullscreen event must never expose the bar or its separate corners.
    assert screen.isVisible()
    host2.coverScreen(True)
    QTest.qWait(40)
    assert not actual.isVisible() and not screen.isVisible()
    if edge == "bottom":
        assert all(not corner.isVisible() for corner in corners)
    # A late native show (e.g. an appbar notification) cannot undo suppression.
    screen.show()
    QTest.qWait(40)
    assert not screen.isVisible()
    host2.coverScreen(False)
    QTest.qWait(40)
    assert actual.isVisible() and screen.isVisible()
    # Preserve a manually hidden window across fullscreen enter / exit.
    screen.hide()
    host2.coverScreen(True)
    QTest.qWait(40)
    host2.coverScreen(False)
    QTest.qWait(40)
    assert not screen.isVisible()
    screen.show()
    QTest.qWait(40)
    wave = evaluate(actual, "centerSlot.content.children[1].item").toQObject()
    pos = wave.mapToScene(QPoint(round(wave.width()/2), round(wave.height()/2))).toPoint()
    QTest.mouseMove(screen, pos)
    QTest.qWait(120)
    assert evaluate(wave, "parent.scale").toNumber() > 1
    QTest.mousePress(screen, Qt.LeftButton, Qt.NoModifier, pos)
    QTest.qWait(120)
    assert evaluate(wave, "parent.scale").toNumber() < 1
    QTest.mouseRelease(screen, Qt.LeftButton, Qt.NoModifier, pos)
    QTest.qWait(130)
    assert evaluate(actual, "centerSlot.content.children[0].item.playerVisible").toBool()
    evaluate(wave, "settings.autoStretch = true")
    QTest.qWait(40)
    assert wave.property("span") >= 16
    assert evaluate(actual, "centerSlot.contentLength <= (subject.vertical ? subject.centerSlot.height : subject.centerSlot.width) + 1").toBool()
    evaluate(wave, "settings.autoStretch = false")
    # When Visualizer becomes idle with hideIdle=true, its Loader collapses with zero ghost chip or dot.
    vis_audio = wave.findChild(QObject, "visualizer-audio")
    vis_audio.setProperty("playing", False)
    QTest.qWait(40)
    assert not evaluate(actual, "centerSlot.content.children[1].visible").toBool()
    assert evaluate(actual, "shapes.dots.length").toInt() == 0
    vis_audio.setProperty("playing", True)
    QTest.qWait(40)
    assert evaluate(actual, "centerSlot.content.children[1].visible").toBool()
    assert evaluate(actual, "shapes.dots.length").toInt() == 0
    if edge == "left":
        actual.setWidth(24)
    else:
        actual.setHeight(24)
    QTest.qWait(120)
    assert evaluate(actual, "cross").toInt() == 24
    if os.environ.get("SHELL_PREVIEWS"):
        image = screen.grabWindow().copy(0,0,24 if edge == "left" else 900,900 if edge == "left" else 24)
        image.save(str(Path(os.environ["SHELL_PREVIEWS"]) / ("thin-" + edge + ".png")))
    screen.hide()
    QTest.qWait(70)
# Move the widget after opening its editor (pinned so focus changes don't close it). Saving the new format must keep the move.
tile = desktop_window("Desktop widget · Clock")
QTest.mouseClick(tile, Qt.RightButton, Qt.NoModifier, QPoint(30, 45))
QTest.qWait(70)
dialog = desktop_window("Edit Clock")
# Item 13: Existing desktop widget editor must NOT allow switching widget kind!
kind_picker = dialog.findChild(QObject, "editor-kind-picker")
assert kind_picker is not None and not kind_picker.isVisible(), "Existing widget editor must hide kind-switcher"
dialog.setProperty("pinned", True)
evaluate(dialog, "update('format', 'hh-mm-ss')")
# The desktop remains directly editable without the settings window.
host2.property("editor").close()
QTest.qWait(60)
assert not host2.property("editor")
tile = desktop_window("Desktop widget · Clock")
QTest.mousePress(tile, Qt.LeftButton, Qt.NoModifier, QPoint(54, 53))
QTest.mouseMove(tile, QPoint(95, 83))
QTest.mouseRelease(tile, Qt.LeftButton, Qt.NoModifier, QPoint(54, 53))
QTest.qWait(90)
assert desktop_window("Desktop widget · Clock").x() == 118
assert json.loads(store.data[path].splitlines()[0].removeprefix("# Yasbrutalist v1 "))["desktop"][0]["x"] == 118
assert not host2.property("editor")
evaluate(dialog, "commit(false)")
QTest.qWait(60)
latest = json.loads(store.data[path].splitlines()[0].removeprefix("# Yasbrutalist v1 "))
assert latest["desktop"][0]["x"] == 118 and latest["desktop"][0]["format"] == "hh-mm-ss"
# Four adjacent native surfaces on a monitor left of the primary.
store.data[path] = evaluate(host2, "frameDemo()").toString()
host2.refreshSource()
demo = yaml.safe_load(store.data[path])["bars"]
windows = []
for name, desc in demo.items():
    edge = desc["edge"]
    margin = desc.get("margin", {})
    left, top = margin.get("left", 0), margin.get("top", 0)
    w, h = 700 - left - margin.get("right",0), 480 - top - margin.get("bottom",0)
    if edge in ["left","right"]:
        w = desc["thickness"]
    else:
        h = desc["thickness"]
    ctx = create(yasb / "BarContext.qml", theme=theme, name=name, edge=edge, widgets={})
    actual = create("layouts/neobrutal.qml", context=ctx, width=w, height=h)
    screen = QQuickWindow()
    screen.setColor(Qt.transparent)
    screen.resize(w,h)
    screen.setPosition(-800 + (700-w if edge == "right" else left), 50 + (480-h if edge == "bottom" else top))
    actual.setParentItem(screen.contentItem())
    screen.show()
    windows.append((screen,actual,ctx))
QTest.qWait(250)
for i, (screen,actual,ctx) in enumerate(windows):
    rect = screen.geometry()
    assert not any(rect.intersects(other.geometry()) for other,_,_ in windows[:i])
    painted = screen.grabWindow()
    for x in [0, painted.width()-1]:
        for y in [0, painted.height()-1]:
            assert painted.pixelColor(x,y).name() == "#f2a458", (rect,x,y,painted.pixelColor(x,y))
arcs = [w for w in app.topLevelWindows() if w.title() == "Frame corner" and w.isVisible()
        and w.transientParent() in [host for host,_,_ in windows]]
assert len(arcs) == 4
for arc in arcs:
    img = arc.grabWindow()
    assert img.pixelColor(1 if arc.x() < -450 else 22, 1 if arc.y() < 250 else 22).alpha() == 255
    assert img.pixelColor(22 if arc.x() < -450 else 1, 22 if arc.y() < 250 else 1).alpha() == 0
for screen,_,_ in windows:
    screen.hide()
# Verify DesktopGrid stays strictly smaller than full monitor even while active/lingering, and collapses to 1x1 once idle!
scr_h0 = app.screens()[0].geometry().height()
all_grids = [w for w in app.topLevelWindows() if w.title() == "Desktop grid"]
assert len(all_grids) >= 1 and all(w.height() < scr_h0 for w in all_grids), [(w.width(), w.height(), scr_h0) for w in all_grids]
evaluate(host2, "dismissGrid()")
QTest.qWait(240)
idle_grids = [w for w in app.topLevelWindows() if w.title() == "Desktop grid"]
assert all(w.width() <= 1 and w.height() <= 1 for w in idle_grids), [(w.width(), w.height()) for w in idle_grids]

# Exercise the shared condition map with Qt's real relative URL resolution.
icons = create(b'''import QtQuick
import "widgets/Weather/WeatherIcons.js" as Icons
QtObject {
    function picture(condition: string): url { return Icons.picture(condition) }
}''')
for condition in ("sunnyDay", "clearNight", "cloudyDay", "cloudyNight", "foggyDay", "foggyNight",
                  "drizzleDay", "drizzleNight", "rainyDay", "rainyNight", "snowyDay", "snowyNight",
                  "thunderstormDay", "thunderstormNight"):
    assert Path(icons.picture(condition).toLocalFile()).is_file(), condition
assert icons.picture("unknown").fileName() == "sunny-day.svg"
assert icons.picture("clearNight").fileName() == "clear-night.svg"

# Reuse the editor's tile instance across kinds. Hidden views must release timers and services.
switching_tile = create("shell/BrutShell/desktop/Tiles/TileFace.qml", width=344, height=256,
                        spec={"kind": "Clock", "size": 100, "format": "HH:mm"})
tile_objects = {"Clock": "desktop-text-clock", "Weather": "desktop-weather-graph",
                "ScreenTime": "desktop-screen-time", "NetworkHistory": "desktop-network-history",
                "GitHub": "desktop-github", "Gallery": "desktop-gallery",
                "Collage": "desktop-collage", "Pomodoro": "desktop-pomo-time"}
for kind, active_object in tile_objects.items():
    switching_tile.setProperty("spec", dict(kind=kind, size=100, weatherStyle="graph", interval=0))
    QTest.qWait(35)
    loaded = [name for name in tile_objects.values() if switching_tile.findChild(QObject, name) is not None]
    assert loaded == [active_object], (kind, loaded)
    assert bool(switching_tile.findChild(QObject, "photo-timer")) == (kind in ("Gallery", "Collage"))
switching_tile.deleteLater()
QTest.qWait(30)

# Real temporary files, with an initially empty WallpaperLibrary until refresh().
def wait_for_photo(window, kind, expected):
    deadline = time.monotonic() + 5
    while time.monotonic() < deadline:
        QTest.qWait(30)
        actual = window.grabWindow().pixelColor(65, 55).name()
        if actual == expected:
            return
    raise AssertionError((kind, expected, actual, errors))


photo_windows = []
for kind in ("Gallery", "Collage"):
    window = QQuickWindow()
    window.resize(344, 256)
    spec = dict(kind=kind, size=100, folder=f'"{photo_folder}"', frameless=True, transition="none",
                interval=0, preset="custom", customBands=[1, 3, 2], customWeights=[2, 1, 1], photoLimit=5)
    face = create("shell/BrutShell/desktop/Tiles/TileFace.qml", width=344, height=256, spec=spec)
    face.setParentItem(window.contentItem())
    window.show()
    photo_windows.append((window, face, spec))
for window, face, spec in photo_windows:
    wait_for_photo(window, spec["kind"], "#38bdf8")
    assert face.property("folderCount") == 6, (face.property("mediaFolder"),face.property("scannedFolder"),errors)
    assert evaluate(face, "folderLib.refreshed").toInt() == 1
    if spec["kind"] == "Gallery":
        counter = face.findChild(QObject, "gallery-counter")
        assert counter.isVisible()
        spec["showCounter"] = False
        face.setProperty("spec", spec)
        assert not counter.isVisible()
    else:
        assert face.findChild(QObject, "collage-canvas").property("slotCount") == 5
    if os.environ.get("SHELL_PREVIEWS"):
        window.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / ("folder-" + spec["kind"].lower() + ".png")))
for window, face, spec in photo_windows:
    spec["interval"] = 2
    face.setProperty("spec", spec)
for window, face, spec in photo_windows:
    wait_for_photo(window, spec["kind"], "#f472b6")
    assert evaluate(face, "folderLib.refreshed").toInt() == 1
    face.setProperty("spec", dict(spec, interval=0, images=[(photo_folder / "0 # photo.png").as_uri()]))
    assert evaluate(face, "mediaImages.length").toInt() == 6
    if spec["kind"] == "Collage":
        face.setProperty("spec", dict(spec, interval=0, random=True))
        for _ in range(10):
            first = face.collageImageAt(0)
            face.advancePhoto(1)
            assert first != face.collageImageAt(0)
    face.setProperty("spec", dict(spec, folder=str(base / "missing")))
QTest.qWait(400)
for window, face, spec in photo_windows:
    assert not face.property("folderCount") and not face.property("scanningFolder")
    face.setProperty("spec", dict(spec, folder=photo_folder.as_uri()))
QTest.qWait(450)
for window, face, spec in photo_windows:
    assert face.property("folderCount") == 6
    window.hide()
    window.deleteLater()
QTest.qWait(30)

# Exercise the actual desktop MouseArea with sequential prev/next, then random shuffle & randomized timer.
for kind in ("Gallery","Collage"):
    seq_spec = dict(kind=kind, images=[str(p) for p in sorted(photo_folder.glob("*.png"))],
                    random=False, interval=0, transition="none",x=0,y=0,size=100,frameless=True)
    spec = dict(seq_spec, random=True)
    tile = create("shell/BrutShell/desktop/Tiles/DesktopTile.qml",modelData=dict(tile=seq_spec,index=-1))
    QTest.qWait(80)
    face = tile.findChild(QObject,"desktop-tile-face")
    assert evaluate(face, "mediaImages.length").toInt() == 6
    def first_photo():
        return face.collageImageAt(0)
    art = lookup("photo-button-art", tile)
    assert art.opacity() == 1 and art.width() == 64
    start_photo = first_photo()
    nxt_arrow = lookup("clickthrough-photo-next", tile)
    prev_arrow = lookup("clickthrough-photo-prev", tile)
    assert find_w(tile.contentItem(), "clickthrough-photo-shuffle") is None or not find_w(tile.contentItem(), "clickthrough-photo-shuffle").isVisible()
    QTest.mouseClick(tile, Qt.LeftButton, Qt.NoModifier, nxt_arrow.mapToScene(QPointF(12, 12)).toPoint())
    assert first_photo() != start_photo, (kind, "next")
    QTest.mouseClick(tile, Qt.LeftButton, Qt.NoModifier, prev_arrow.mapToScene(QPointF(12, 12)).toPoint())
    assert first_photo() == start_photo, (kind, "prev")
    if os.environ.get("SHELL_PREVIEWS"):
        tile.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / (kind + "-buttons.png")))
    # Switch to Random order: prev/next arrows become a single Shuffle button following the random rule
    tile.setProperty("spec", spec)
    QTest.qWait(40)
    assert art.opacity() == 1 and art.width() == 34
    shuffle_btn = lookup("clickthrough-photo-shuffle", tile)
    assert not find_w(tile.contentItem(), "clickthrough-photo-next").isVisible()
    assert not find_w(tile.contentItem(), "clickthrough-photo-prev").isVisible()
    before = first_photo()
    seen = {before}
    QTest.mouseClick(tile, Qt.LeftButton, Qt.NoModifier, shuffle_btn.mapToScene(QPointF(12, 12)).toPoint())
    assert first_photo() != before, (kind, "shuffle")
    seen.add(first_photo())
    if os.environ.get("SHELL_PREVIEWS"):
        tile.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / (kind + "-shuffle.png")))
    tile.setProperty("spec", dict(spec, photoButtons="hover"))
    QTest.mouseMove(tile, QPoint(40, 40))
    assert art.opacity() == 1
    QTest.mouseMove(tile, QPoint(-10, -10))
    assert art.opacity() == 0
    for i in range(4):
        before = first_photo()
        QTest.mouseClick(tile,Qt.LeftButton,Qt.NoModifier,QPoint(125,80))
        assert before != first_photo(), kind
        seen.add(first_photo())
    if kind == "Gallery":
        assert len(seen)==6, seen
    last = first_photo()
    tile.setProperty("spec",dict(spec,interval=2,minInterval=1,randomInterval=True))
    if kind == "Gallery":
        timer=face.findChild(QObject,"photo-timer")
        assert timer.property("running") and 1000 <= timer.property("interval") <= 2000
    else:
        # Multi-frame Collage with randomInterval runs independent per-image timers
        assert face.property("perImageMode") is True
        st0 = face.findChild(QObject, "slot-photo-timer-0")
        st1 = face.findChild(QObject, "slot-photo-timer-1")
        assert st0 is not None and st1 is not None and st0.property("running") and st1.property("running")
        assert 1000 <= st0.property("interval") <= 2000 and 1000 <= st1.property("interval") <= 2000
        before_s0, before_s1 = face.collageImageAt(0), face.collageImageAt(1)
        face.advanceSlot(0)
        assert face.collageImageAt(0) != before_s0 and face.collageImageAt(1) == before_s1, "Per-image random timing must advance only the firing slot"
        last = face.collageImageAt(0)
    for _ in range(50):
        QTest.qWait(50)
        if first_photo() != last:
            break
    assert first_photo() != last
    # Locked photos paint the button on the tile and receive clicks through the small companion window.
    tile.setProperty("spec", dict(spec, clickThrough=True, interval=0))
    assert not art.isVisible()
    tile.setProperty("spec", dict(spec, clickThrough=True, interactiveControls=True, interval=0))
    QTest.qWait(90)
    assert bool(tile.flags() & Qt.WindowTransparentForInput)
    zone = next(w for w in app.topLevelWindows() if w.objectName() == "desktop-interactive-zone" and w.isVisible())
    assert not (zone.flags() & Qt.WindowTransparentForInput)
    prev_img = first_photo()
    shuf = lookup("clickthrough-photo-shuffle", zone)
    assert art.isVisible() and art.width() == 34 and zone.width() == 34 and art.mapToGlobal(QPointF(0, 0)).toPoint() == zone.position()
    assert art.opacity() == 1
    tile.setProperty("spec", dict(spec, clickThrough=True, interactiveControls=True, interval=0, photoButtons="hover"))
    QTest.mouseMove(zone, QPoint(-5, -5))
    QTest.qWait(35)
    assert art.opacity() == 0
    # A locked widget passes the rest of the photo through to Windows.
    evaluate(host2, f"photoPointer({tile.x()+10}, {tile.y()+10})")
    assert art.opacity() == 1
    evaluate(host2, "photoPointer(null, null)")
    assert art.opacity() == 0
    QTest.mouseMove(zone, QPoint(17, 12))
    QTest.qWait(35)
    assert art.opacity() == 1
    tile.setProperty("spec", dict(spec, clickThrough=True, interactiveControls=True, interval=0, photoButtons="hidden"))
    assert art.opacity() == 0
    QTest.mouseClick(zone, Qt.LeftButton, Qt.NoModifier, shuf.mapToScene(QPointF(shuf.width()/2, shuf.height()/2)).toPoint())
    QTest.qWait(50)
    assert first_photo() != prev_img
    tile.hide()
    tile.deleteLater()

# Verify Desktop Weather Looks (classic / graph / forecast / minimal) and Frameless Gallery
for wstyle, w_w, w_h in [("graph", 344, 216), ("forecast", 336, 224), ("minimal", 216, 124)]:
    wf_win = QQuickWindow()
    wf_win.setColor(Qt.transparent)
    wf_win.resize(w_w, w_h)
    wf_item = create("shell/BrutShell/desktop/Tiles/TileFace.qml", width=w_w, height=w_h, spec={
        "kind": "Weather", "size": 100, "fill": "#004965" if wstyle == "graph" else "sky", "foreground": "#101010", "units": "metric", "weatherStyle": wstyle
    })
    if wstyle == "graph":
        assert wf_item.property("fgColor").name() == "#ffffff"
    wf_item.setParentItem(wf_win.contentItem())
    wf_win.show()
    QTest.qWait(90)
    look_node = wf_item.findChild(QObject, f"desktop-weather-{wstyle}")
    assert look_node is not None and look_node.isVisible(), f"Weather desktop look {wstyle} must be visible"
    if wstyle in ("graph", "forecast"):
        feels = look_node.findChild(QObject, "desktop-feels-like")
        assert feels.isVisible() and feels.property("text") == "Feels like 23°"
    if os.environ.get("SHELL_PREVIEWS") and wstyle in ("graph", "forecast"):
        wf_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / f"desktop-weather-{wstyle}.png"))
    wf_win.hide()
    wf_win.deleteLater()

for style in ("bars", "spectrum", "wave", "dots", "steps", "mirror", "ribbon", "orbit"):
    vw = QQuickWindow()
    vw.setColor(Qt.transparent)
    vw.resize(356, 152)
    vi = create("shell/BrutShell/desktop/Tiles/TileFace.qml", width=356, height=152, spec={
        "kind": "Visualizer", "size": 100, "fill": "yellow", "style": style, "barCount": 36,
        "framerate": 120, "frameless": style == "mirror"
    })
    vi.setParentItem(vw.contentItem())
    vw.show()
    QTest.qWait(70)
    graph = lookup("desktop-spectrum", vw)
    audio = graph.findChild(QObject, "visualizer-audio")
    assert audio.property("running") and audio.property("bands") == 36 and audio.property("framerate") == 120
    if style == "bars":
        evaluate(vi, "spec = Object.assign({},subject.spec,{hideIdle:true})")
        audio.setProperty("playing", False)
        assert vi.property("silent") and audio.property("running")
        audio.setProperty("playing", True)
        assert not vi.property("silent")
        evaluate(vi, "spec = Object.assign({},subject.spec,{hideIdle:false,hideNoMedia:true})")
        QTest.qWait(30)
        d_media = vi.findChild(QObject, "desktop-visualizer-media")
        assert d_media is not None
        d_media.setProperty("playing", False)
        assert vi.property("silent"), "Desktop visualizer with hideNoMedia must fade when no media session is playing"
        d_media.setProperty("playing", True)
        assert not vi.property("silent"), "Desktop visualizer with hideNoMedia must show when media is playing"
    if os.environ.get("SHELL_PREVIEWS"):
        vw.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / f"desktop-{style}.png"))
    vw.hide()
    vw.deleteLater()

# Desktop player controls and timeline sync. No external traffic during tests.
mw = QQuickWindow()
mw.setColor(Qt.transparent)
mw.resize(398,300)
music_spec = {"kind":"Music","size":100,"fill":"paper","foreground":"text","showLyrics":False}
music = create("shell/BrutShell/desktop/Tiles/TileFace.qml", width=398, height=158, spec=music_spec)
music.setParentItem(mw.contentItem())
mw.show()
QTest.qWait(80)
media_player = music.findChild(QObject, "music-session")
assert media_player is not None
evaluate(lookup("music-control-1", mw), "clicked()")
assert not media_player.property("playing")
if os.environ.get("SHELL_PREVIEWS"):
    mw.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "desktop-music.png"))
music.setHeight(300)
music.setProperty("spec", dict(music_spec,showLyrics=True))
q_ml = [mw.contentItem()]
panel = None
while q_ml:
    cur = q_ml.pop()
    if cur.objectName() == "music-lyrics":
        panel = cur
        break
    q_ml.extend(cur.childItems())
assert panel is not None
panel.setProperty("fetch", False)
evaluate(panel, r'lines = subject.parse("[00:01.00]First line\n[00:20.10]<00:20.10>Current <00:21.50>word <00:22.60>by <00:23.60>word <00:25.00>line<00:41.50>\n[00:41.50]Following line")')
assert panel.isVisible() and panel.property("current") == 1
assert evaluate(panel, "lines[1].wordSynced").toBool() is True
assert 0 < panel.property("fraction") < 1
assert evaluate(panel, "wordProgress(subject.lines[1].words[0])").toNumber() == 1.0
assert 0 < evaluate(panel, "wordProgress(subject.lines[1].words[2])").toNumber() < 1
assert evaluate(panel, "localFileNames()[0]").toString() == "Test artist - Test track.lrc"
QTest.qWait(350)
if os.environ.get("SHELL_PREVIEWS"):
    mw.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "desktop-music-lyrics.png"))
# Exercise collapse/expand and compact empty mode
collapse_btn = lookup("lyrics-collapse", mw)
evaluate(collapse_btn, "clicked()")
assert panel.property("collapsed") is True and panel.property("preferredHeight") == 30
evaluate(collapse_btn, "clicked()")
assert panel.property("collapsed") is False and panel.property("preferredHeight") == 148
evaluate(panel, "lines = []")
assert panel.property("preferredHeight") in (0, 30)
# Exercise manualOnly prompt button visibility on an uncached track without hitting network
raw_lcfg = store.data[path]
hl = raw_lcfg.splitlines()[0]
ho = json.loads(hl.removeprefix("# Yasbrutalist v1 "))
ho.setdefault("lyrics", {})["manualOnly"] = True
store.data[path] = "# Yasbrutalist v1 " + json.dumps(ho, separators=(",", ":"), ensure_ascii=False) + "\n" + "\n".join(raw_lcfg.splitlines()[1:]) + "\n"
host2.refreshSource()
media_player.setProperty("title", "Prompt test track")
QTest.qWait(30)
assert panel.property("needsPrompt") is True and panel.property("preferredHeight") == 34, (
    panel.property("needsPrompt"), panel.property("preferredHeight"), panel.property("config"), panel.property("storeEntry"), panel.property("loading"))
prompt_btn = lookup("lyrics-prompt-btn", mw)
assert prompt_btn.isVisible()
store.data[path] = raw_lcfg
host2.refreshSource()
QTest.qWait(30)
mw.hide()
mw.deleteLater()

# Check the gap between filled grid cells with and without the outer card.
grid_win = QQuickWindow()
grid_win.setColor(Qt.transparent)
grid_win.resize(344, 256)
grid_spec = {"kind": "Collage", "size": 100, "fill": "yellow", "foreground": "onFill",
             "images": [str(wp_a), str(wp_b)], "gap": 12, "preset": "grid-2x2"}
grid_face = create("shell/BrutShell/desktop/Tiles/TileFace.qml", width=344, height=256, spec=grid_spec)
grid_face.setParentItem(grid_win.contentItem())
grid_win.show()
QTest.qWait(80)
assert grid_win.grabWindow().pixelColor(170, 80).alpha() == 255
grid_face.setProperty("spec", dict(grid_spec, frameless=True))
QTest.qWait(80)
transparent_grid = grid_win.grabWindow()
assert transparent_grid.pixelColor(170, 80).alpha() == 0
assert transparent_grid.pixelColor(80, 80).alpha() == 255
grid_win.hide()
grid_win.deleteLater()

gf_win = QQuickWindow()
gf_win.setColor(Qt.transparent)
gf_win.resize(276, 236)
gf_item = create("shell/BrutShell/desktop/Tiles/TileFace.qml", width=276, height=236, spec={
    "kind": "Gallery", "size": 100, "fill": "paper", "foreground": "text",
    "images": [str(wp_a)], "fit": "cover", "frameless": True, "caption": "Frameless Shot"
})
gf_item.setParentItem(gf_win.contentItem())
gf_win.show()
QTest.qWait(100)
assert gf_item.property("isFrameless") is True
fl_cap = gf_item.findChild(QObject, "gallery-frameless-caption")
assert fl_cap is not None and fl_cap.isVisible(), "Frameless gallery should display floating caption pill when caption is set"
if os.environ.get("SHELL_PREVIEWS"):
    gf_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "desktop-gallery-frameless.png"))
gf_win.hide()
gf_win.deleteLater()
QTest.qWait(40)

# Exercise Pomodoro desktop widget layout (compact & normal heights: zero text/bar overlap + custom title)
for pomo_h in (136, 172):
    pm_win = QQuickWindow()
    pm_win.setColor(Qt.transparent)
    pm_win.resize(320, pomo_h)
    pm_item = create("shell/BrutShell/desktop/Tiles/TileFace.qml", width=320, height=pomo_h, spec={
        "kind": "Pomodoro", "size": 100, "fill": "coral", "foreground": "onFill"
    })
    pm_item.setParentItem(pm_win.contentItem())
    pm_win.show()
    QTest.qWait(70)
    pm_head = pm_item.findChild(QObject, "desktop-pomo-heading")
    pm_time = pm_item.findChild(QObject, "desktop-pomo-time")
    assert pm_head is not None and pm_head.property("text").startswith("FOCUS"), pm_head.property("text")
    assert pm_time is not None and pm_time.height() >= 22
    pm_item.setProperty("spec", {"kind": "Pomodoro", "size": 100, "fill": "coral", "foreground": "onFill", "captionFormat": "Deep Work"})
    QTest.qWait(40)
    assert pm_head.property("text") == "Deep Work", pm_head.property("text")
    if pomo_h == 172 and os.environ.get("SHELL_PREVIEWS"):
        pm_win.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "desktop-pomodoro.png"))
    pm_win.hide()
    pm_win.deleteLater()

# Exercise Komorebi & GlazeWM v3 Workspaces + Control widgets on both horizontal and vertical bars
for panel in [bar, bar2]:
    kw = create("widgets/KomorebiWorkspaces/KomorebiWorkspaces.qml", bar=panel)
    kc = create("widgets/KomorebiControl/KomorebiControl.qml", bar=panel)
    gw = create("widgets/GlazewmWorkspaces/GlazewmWorkspaces.qml", bar=panel)
    gc = create("widgets/GlazeWmControl/GlazeWmControl.qml", bar=panel)
    for w_item in (kw, kc, gw, gc):
        items.append(w_item)
        w_item.setParentItem(surface.contentItem())
    QTest.qWait(80)
    assert kw.implicitWidth() > 0 and kc.implicitWidth() > 0, (kw.implicitWidth(), kc.implicitWidth())
    assert gw.implicitWidth() > 0 and gc.implicitWidth() > 0, (gw.implicitWidth(), gc.implicitWidth())
    assert lookup("komorebi-ws-0", surface) is not None
    assert lookup("glazewm-ws-1", surface) is not None
    if panel is bar:
        assert lookup("glazewm-bar-mode-pill", surface) is not None
        # Verify per-monitor MotionWM filtering: bar on primary monitor must only show its 2 workspaces, not all 6
        evaluate(gw, "rawDirectMonitors = [{id:'mon-a',deviceName:'DISPLAY_MATCH_A',x:Qt.application.screens[0].virtualX,y:Qt.application.screens[0].virtualY,width:Qt.application.screens[0].width,height:Qt.application.screens[0].height,children:[{id:'w1',type:'workspace',name:'1',hasFocus:true,isDisplayed:true},{id:'w2',type:'workspace',name:'2',hasFocus:false,isDisplayed:false}]},{id:'mon-b',deviceName:'DISPLAY_OTHER_B',x:Qt.application.screens[0].virtualX+Qt.application.screens[0].width+100,y:0,width:1920,height:1080,children:[{id:'w3',type:'workspace',name:'1'},{id:'w4',type:'workspace',name:'2'},{id:'w5',type:'workspace',name:'3'},{id:'w6',type:'workspace',name:'4'}]}]")
        evaluate(gw, "rawDirectWorkspaces = [{id:'w1',parentId:'mon-a',name:'1',hasFocus:true,isDisplayed:true},{id:'w2',parentId:'mon-a',name:'2',hasFocus:false,isDisplayed:false},{id:'w3',parentId:'mon-b',name:'1',hasFocus:false,isDisplayed:false},{id:'w4',parentId:'mon-b',name:'2',hasFocus:false,isDisplayed:true},{id:'w5',parentId:'mon-b',name:'3',hasFocus:false,isDisplayed:false},{id:'w6',parentId:'mon-b',name:'4',hasFocus:false,isDisplayed:false}]")
        QTest.qWait(40)
        assert evaluate(gw, "directWorkspaces.length").toInt() == 2, f"Expected 2 workspaces for matched monitor, got {evaluate(gw, 'directWorkspaces.length').toInt()}"
        evaluate(gw, "settings.monitorExclusive = false")
        QTest.qWait(20)
        assert evaluate(gw, "directWorkspaces.length").toInt() == 6
        evaluate(gw, "settings.monitorExclusive = true")
        kw.switchTo(1)
        QTest.qWait(40)
        assert kw.property("activeIndex") == 1
        kc.togglePopup()
        QTest.qWait(245)
        k_pop = next(w for w in app.topLevelWindows() if w.title() == "Komorebi control" and w.isVisible())
        assert lookup("komorebi-layout-bsp", k_pop) is not None
        assert lookup("komorebi-toggle-monocle", k_pop) is not None
        if os.environ.get("SHELL_PREVIEWS"):
            k_pop.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "komorebi-control.png"))
        kc.togglePopup()
        QTest.qWait(80)

        gc.togglePopup()
        QTest.qWait(245)
        g_pop = next(w for w in app.topLevelWindows() if w.title() == "GlazeWM control" and w.isVisible())
        assert lookup("glazewm-dir-horizontal", g_pop) is not None
        assert lookup("glazewm-dir-vertical", g_pop) is not None
        assert lookup("glazewm-binding-banner", g_pop) is not None
        assert gc.property("activeDirection") == "horizontal"
        gc.setDirection("vertical")
        QTest.qWait(40)
        assert gc.property("activeDirection") == "vertical"
        if os.environ.get("SHELL_PREVIEWS"):
            g_pop.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "glazewm-control.png"))
        socket = gc.findChild(QObject, "wm-connection")
        socket.receive(json.dumps({"clientMessage":"query app-metadata","data":{"version":"motionwm-1.0"}}))
        QTest.qWait(50)
        assert g_pop.title() == "MotionWM control"
        socket.receive(json.dumps({"clientMessage":"query workspaces","data":{"workspaces":[
            {"name":"1","layout":"grid","isDisplayed":True},
            {"name":"2","layout":"scrolling","isDisplayed":True,"hasFocus":True}
        ]}}))
        gc.setProperty("motionStyle", "niri")
        QTest.qWait(60)
        assert gc.property("layoutName") == "Scrolling"
        assert socket.property("workspaceName") == "2"
        assert lookup("motionwm-layout-scrolling", g_pop).property("current")
        assert not lookup("motionwm-toggle-monocle", g_pop).isEnabled()
        gc.setProperty("motionStyle", "hyprland")
        QTest.qWait(60)
        if os.environ.get("SHELL_PREVIEWS"):
            g_pop.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "motionwm-layouts.png"))
        assert lookup("motionwm-toggle-monocle", g_pop).isEnabled()
        for key in ("equal_columns", "rows", "grid", "vertical_stack", "horizontal_stack", "right_main_vertical_stack",
                    "bottom_main_horizontal_stack", "dwindle", "scrolling"):
            button = lookup("motionwm-layout-" + key, g_pop)
            evaluate(button, "clicked()")
            assert socket.property("sent") == "command layout " + key
            socket.receive(json.dumps({"clientMessage":"command layout " + key,"success":True}))
        assert lookup("motionwm-toggle-overview", g_pop).isEnabled()
        assert lookup("motionwm-layout-next", g_pop).isEnabled()
        assert lookup("motionwm-toggle-monocle", g_pop).isVisible()
        evaluate(lookup("motionwm-layout-next", g_pop), "clicked()")
        assert socket.property("sent") == "command layout next"
        socket.receive(json.dumps({"clientMessage":"command layout next","success":True}))
        socket.receive(json.dumps({"clientMessage":"query app-metadata","data":{"version":"3.8.0"}}))
        assert g_pop.title() == "GlazeWM control"
        assert not gc.property("layoutName")
        evaluate(lookup("glazewm-exit-mode", g_pop), "clicked()")
        assert not gc.property("modeLabel")
        gc.togglePopup()
        QTest.qWait(80)

    # Exercise dedicated MotionWM workspaces & MotionWM control widgets (zero GlazeWM client overhead)
    mw = create("widgets/MotionWmWorkspaces/MotionWmWorkspaces.qml", bar=panel)
    mc = create("widgets/MotionWmControl/MotionWmControl.qml", bar=panel)
    for w_item in (mw, mc):
        items.append(w_item)
        w_item.setParentItem(surface.contentItem())
    QTest.qWait(60)
    if panel is bar:
        evaluate(mw, "rawMonitors = [{id:'mon-a',deviceName:'DISPLAY_MATCH_A',x:Qt.application.screens[0].virtualX,y:Qt.application.screens[0].virtualY,width:Qt.application.screens[0].width,height:Qt.application.screens[0].height,children:[{id:'m1',type:'workspace',name:'1',hasFocus:true,isDisplayed:true},{id:'m2',type:'workspace',name:'2'}]},{id:'mon-b',deviceName:'DISPLAY_OTHER_B',x:Qt.application.screens[0].virtualX+Qt.application.screens[0].width+100,y:0,width:1920,height:1080,children:[{id:'m3',type:'workspace',name:'1'},{id:'m4',type:'workspace',name:'2'},{id:'m5',type:'workspace',name:'3'}]}]")
        evaluate(mw, "rawWorkspaces = [{id:'m1',parentId:'mon-a',name:'1',hasFocus:true,isDisplayed:true},{id:'m2',parentId:'mon-a',name:'2'},{id:'m3',parentId:'mon-b',name:'1'},{id:'m4',parentId:'mon-b',name:'2'},{id:'m5',parentId:'mon-b',name:'3'}]")
        QTest.qWait(30)
        assert evaluate(mw, "workspacesList.length").toInt() == 2
        wm_service = evaluate(mc, "ipc").toQObject()
        wm_socket = wm_service.findChild(QObject, "motionwm-shared-socket")
        wm_service.setProperty("online", True)
        mc.togglePopup()
        QTest.qWait(220)
        m_pop = next(w for w in app.topLevelWindows() if w.title() == "MotionWM control" and w.isVisible())
        evaluate(mc, 'ipc.receive(\'{"clientMessage":"query workspaces","data":{"workspaces":[{"name":"1","layout":"scrolling","isDisplayed":true,"hasFocus":true}]}}\')')
        QTest.qWait(40)
        assert mc.property("layoutName") == "Scrolling"
        # Exercise Niri / Hyprland style switcher button in MotionWM control popup
        mc.setProperty("configOverride", "motionwm-test-config.toml")
        mc.setProperty("motionStyle", "niri")
        QTest.qWait(30)
        assert not lookup("motionwm-toggle-monocle", m_pop).isEnabled()
        evaluate(lookup("motionwm-style-hyprland", m_pop), "clicked()")
        QTest.qWait(40)
        assert mc.property("motionStyle") == "hyprland"
        assert wm_socket.property("sent") == "command wm-reload-config"
        wm_service.receive(json.dumps({"clientMessage":"command wm-reload-config","success":True}))
        QTest.qWait(30)
        assert lookup("motionwm-toggle-monocle", m_pop).isEnabled()
        if os.environ.get("SHELL_PREVIEWS"):
            m_pop.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "motionwm-control.png"))
        evaluate(lookup("motionwm-toggle-overview", m_pop), "clicked()")
        # Wait for the popup to hide and Windows focus to settle before sending toggle-overview
        assert wm_socket.property("sent") != "command toggle-overview"
        deadline = time.monotonic() + 2.0
        while time.monotonic() < deadline and wm_socket.property("sent") != "command toggle-overview":
            QTest.qWait(10)
        assert not m_pop.isVisible()
        assert wm_socket.property("sent") == "command toggle-overview"
        wm_service.receive(json.dumps({"clientMessage":"command toggle-overview","success":True}))
        QTest.qWait(240)
        assert not m_pop.isVisible()
        clients = wm_service.property("consumers")
        command_zone = create("shell/BrutShell/overlays/HotzoneTrigger.qml", modelData={"zone": {
            "id": "hz-wm", "edge": "top-left", "motionCommand": "switcher --next --scope monitor"
        }})
        assert wm_service.property("consumers") == clients + 1
        command_zone.activate(False)
        assert wm_socket.property("sent") == "command switcher --next --scope monitor"
        wm_socket.setProperty("sent", "")
        command_zone.activate(True)
        assert not wm_socket.property("sent")
        wm_service.receive(json.dumps({"clientMessage":"command switcher --next --scope monitor","success":True}))
        wm_service.setProperty("online", False)
        assert not command_zone.isVisible()
        command_zone.deleteLater()
        QTest.qWait(30)
        assert wm_service.property("consumers") == clients

    # Check that the shared strip keeps its host's settings and routes activation to that host.
    evaluate(mw, "svc.online = true; subject.rawMonitors = []; subject.rawWorkspaces = [{name:'9',hasFocus:true,isDisplayed:true}]")
    QTest.qWait(30)
    for widget, name in [(gw, "glazewm-ws-1"), (mw, "motionwm-ws-9")]:
        button = lookup(name, surface)
        for style in ("pill", "dot", "flat", "underline", "brutal"):
            evaluate(widget, f"settings.tileStyle = '{style}'")
            assert button.property("st") == style
            assert button.implicitWidth() > 0 and button.implicitHeight() > 0
            if style == "dot":
                assert (button.implicitWidth() > button.implicitHeight()) == (panel is bar)
    evaluate(gw, "settings.focusedTone = '#ff5500'")
    assert evaluate(mw, "settings.focusedTone").toString() == ""
    surface.requestActivate()
    QTest.qWait(50)
    lookup("glazewm-ws-2", surface).forceActiveFocus()
    QTest.keyClick(surface, Qt.Key_Return)
    assert evaluate(gw, "model.lastActivated").toString() == "2"

    # Exercise dedicated MotionWM Keybinds helper widget
    mkb = create("widgets/MotionWmKeybinds/MotionWmKeybinds.qml", bar=panel)
    items.append(mkb)
    mkb.setParentItem(surface.contentItem())
    QTest.qWait(40)
    assert mkb.implicitWidth() > 0
    if panel is bar:
        mkb.togglePopup()
        QTest.qWait(220)
        kb_pop = next(w for w in app.topLevelWindows() if w.title() == "MotionWM keybinds" and w.isVisible())
        evaluate(mkb, "loadKeybinds('[layout]\\nstyle = \"niri\"\\n[bindings]\\n\"Win+Alt+T\" = \"focus --workspace dev ; launch wt.exe\"\\n[niri.bindings]\\n\"Win+Z\" = \"toggle-overview\"\\n\"Win+O\" = \"unbind\"\\n[modes.panes]\\nh = \"stack --direction left\"\\n')")
        QTest.qWait(40)
        assert evaluate(mkb, "activeStyle").toString() == "niri"
        assert evaluate(mkb, "customCount").toInt() == 3, evaluate(mkb, "customCount").toInt()
        assert evaluate(mkb, "unboundKeys.length").toInt() == 1
        assert lookup("motionwm-kb-search", kb_pop) is not None
        assert lookup("motionwm-kb-cat-custom", kb_pop) is not None
        if os.environ.get("SHELL_PREVIEWS"):
            kb_pop.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "motionwm-keybinds.png"))
        evaluate(mkb, "searchQuery = 'overview'")
        QTest.qWait(30)
        assert evaluate(mkb, "filteredEntries.length").toInt() == 1
        assert evaluate(mkb, "filteredEntries[0].combo").toString() == "Win+Z"
        evaluate(mkb, "searchQuery = ''")
        mkb.togglePopup()
        QTest.qWait(60)

        # Verify WindowsDesktops auto-hide when another WM is connected + tileStyle & custom colors
        wd_test = create("widgets/WindowsDesktops/WindowsDesktops.qml", bar=panel)
        items.append(wd_test)
        wd_test.setParentItem(surface.contentItem())
        QTest.qWait(40)
        assert evaluate(wd_test, "shown").toBool()
        evaluate(wd_test, "settings.hideWhenOtherWmConnected = true")
        QTest.qWait(30)
        # Komorebi & GlazeWM mocks above are connected, so Shell.externalWmConnected is true
        assert not evaluate(wd_test, "shown").toBool(), "WindowsDesktops must hide when external WM is connected"
        evaluate(wd_test, "settings.hideWhenOtherWmConnected = false")
        QTest.qWait(30)
        assert evaluate(wd_test, "shown").toBool(), "WindowsDesktops must reappear when auto-hide is off"
        for st_name in ("pill", "flat", "dot", "underline", "brutal"):
            evaluate(wd_test, f"settings.tileStyle = '{st_name}'")
            QTest.qWait(15)
        evaluate(wd_test, "settings.focusedTone = '#FF5500'")
        QTest.qWait(15)
        assert wd_test.implicitWidth() > 0

# Verify Changelog tab shows latest version first with older-versions toggle
host2.openOnboarding(1)
QTest.qWait(140)
onb_cl = next((w for w in app.topLevelWindows() if w.objectName() == "onboarding-window" and w.isVisible()), None)
assert onb_cl is not None and onb_cl.isVisible()
assert lookup("changelog-release-0", onb_cl) is not None
assert onb_cl.findChild(QObject, "changelog-release-1") is None, "Older changelog releases should stay collapsed initially"
toggle_older = lookup("changelog-toggle-older", onb_cl)
assert toggle_older is not None
evaluate(toggle_older, "clicked()")
QTest.qWait(60)
assert lookup("changelog-release-1", onb_cl) is not None, "Clicking Show older versions should expand older releases"
onb_cl.close()
QTest.qWait(60)

# Exercise AI Usage & GitHub bar widgets, popups, settings pages (24 & 25), Custom Theme Builder, and App Sync.
for panel in [bar, bar2]:
    ai_w = create("widgets/AiUsage/AiUsage.qml", bar=panel)
    gh_w = create("widgets/GitHub/GitHub.qml", bar=panel)
    for w_item in (ai_w, gh_w):
        items.append(w_item)
        w_item.setParentItem(surface.contentItem())
    QTest.qWait(60)
    assert ai_w.implicitWidth() > 0 and gh_w.implicitWidth() > 0
    if panel is bar:
        ai_w.togglePopup()
        QTest.qWait(220)
        ai_pop = next(w for w in app.topLevelWindows() if w.title() == "AI Usage" and w.isVisible())
        assert lookup("aiusage-card-codex", ai_pop) is not None
        assert lookup("aiusage-card-claude", ai_pop) is not None
        assert lookup("aiusage-card-antigravity", ai_pop) is not None
        assert lookup("aiusage-expand-codex", ai_pop) is not None
        if os.environ.get("SHELL_PREVIEWS"):
            ai_pop.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "aiusage-popup.png"))
        ai_w.togglePopup()
        QTest.qWait(80)

        # Verify custom bar text interpolation on GitHub widget
        evaluate(gh_w, "svc.profile = ({login:'octocat',totalStars:42,publicRepos:9,followers:12})")
        evaluate(gh_w, "svc.currentStreak = 11")
        evaluate(gh_w, "svc.todayCount = 8")
        evaluate(gh_w, "settings.barFormat = '@{user} · {streak}d +{today}'")
        QTest.qWait(30)
        assert evaluate(gh_w, "formatCustomText(subject.settings.barFormat)").toString() == "@octocat · 11d +8", evaluate(gh_w, "formatCustomText(subject.settings.barFormat)").toString()
        evaluate(gh_w, "settings.barFormat = ''")

        gh_w.togglePopup()
        QTest.qWait(220)
        gh_pop = next(w for w in app.topLevelWindows() if w.title() == "GitHub" and w.isVisible())
        assert lookup("github-settings-btn", gh_pop) is not None
        if os.environ.get("SHELL_PREVIEWS"):
            gh_pop.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "github-popup.png"))
        gh_w.togglePopup()
        QTest.qWait(80)

# The most recent days fit both orientations, even for the entire cached period.
raw_cfg = store.data[path]
header, _, body = raw_cfg.partition("\n")
hdr_obj = json.loads(header.removeprefix("# Yasbrutalist v1 "))
hdr_obj["github"] = {"username": "octocat", "heatmapPalette": "github"}
store.data[path] = "# Yasbrutalist v1 " + json.dumps(hdr_obj, separators=(",", ":"), ensure_ascii=False) + "\n" + body
host2.refreshSource()
for gh_panel in (bar, bar2):
    gh = create("widgets/GitHub/GitHub.qml", bar=gh_panel)
    items.append(gh)
    gh.setParentItem(surface.contentItem())
    evaluate(gh, "svc.days = Array.from({length:112},(_,i)=>({level:i%5,count:i}))")
    strip = gh.findChild(QObject, "github-bar-heatmap")
    label = gh.findChild(QObject, "github-bar-text" if gh_panel is bar else "github-vert-text")
    assert gh.property("hasUser") and strip.isVisible() and not label.isVisible()
    for n in (14, 1, 31, 112):
        if n != 14:
            evaluate(gh, f"settings.heatmapDays = {n}")
        evaluate(strip, "forceLayout()")
        cells = [c for c in strip.childItems() if c.objectName().startswith("github-day-")]
        assert len(cells) == n and gh.property("recentCount") == sum(range(112 - n, 112))
        assert cells[-1].property("color").name() in ("#9be9a8", "#0e4429")
        assert all(c.x() + c.width() <= strip.width() and c.y() + c.height() <= strip.height() for c in cells)
        assert (strip.height() if gh_panel is bar else strip.width()) <= 24
    evaluate(gh, "settings.showMonths = true")
    evaluate(gh, "svc.days = Array.from({length:112},(_,i)=>({date:new Date(Date.UTC(2026,9,1+i)).toISOString().slice(0,10),level:i%5,count:i}))")
    QTest.qWait(40)
    assert find_w(gh, "github-month-Oct") and find_w(gh, "github-month-Jan")
    assert (strip.parentItem().height() if gh_panel is bar else strip.parentItem().width()) <= 24
    evaluate(gh, "settings.showLabel = true")
    assert label.isVisible() and label.property("text") == "+" + str(sum(range(112)))
    evaluate(gh, "svc.days = []")
store.data[path] = raw_cfg
host2.refreshSource()

# Settings pages 24 (AI Usage), 25 (GitHub), Appearance Custom Theme Builder & App Sync
host2.reopen()
QTest.qWait(120)
ed2 = host2.property("editor")
assert ed2 is not None and ed2.isVisible()
ed2.setProperty("page", 20)
QTest.qWait(100)
# Screen Time reminder dialog toggle (off by default) + live dialog preview window
assert not lookup("screen-time-reminder-dialog", ed2).property("checked")
evaluate(lookup("screen-time-reminder-dialog", ed2), "clicked()")
QTest.qWait(60)
assert lookup("screen-time-reminder-dialog", ed2).property("checked")
assert lookup("screen-time-dialog-preview", ed2).isVisible()
evaluate(lookup("screen-time-test-reminder", ed2), "clicked()")
QTest.qWait(100)
rem_dlg = next((w for w in app.topLevelWindows() if w.objectName() == "screen-time-reminder-dialog-window" and w.isVisible()), None)
assert rem_dlg is not None, "Screen Time reminder dialog window should open when tested"
evaluate(lookup("screen-time-dialog-ok", rem_dlg), "clicked()")
QTest.qWait(50)
assert not rem_dlg.isVisible()
evaluate(lookup("screen-time-reminder-dialog", ed2), "clicked()")
QTest.qWait(40)
ed2.setProperty("page", 24)
QTest.qWait(100)
assert lookup("aiusage-settings-card", ed2).isVisible()
ed2.setProperty("page", 25)
QTest.qWait(100)
assert lookup("github-settings-card", ed2).isVisible()
evaluate(lookup("github-palette-custom", ed2), "clicked()")
evaluate(lookup("github-swatch-4", ed2), "picked('#bb1166')")
assert evaluate(ed2, "draft.github.heatmapColors[4]").toString() == "#bb1166"
evaluate(lookup("github-palette-auto", ed2), "clicked()")
assert evaluate(ed2, "draft.github.heatmapPalette").toString() == "auto"
ed2.setProperty("page", 4)
QTest.qWait(100)
evaluate(lookup("create-custom-theme-btn", ed2), "clicked()")
QTest.qWait(80)
assert lookup("custom-theme-studio", ed2).isVisible()
evaluate(lookup("custom-theme-save-btn", ed2), "clicked()")
QTest.qWait(80)
assert not ed2.findChild(QObject, "custom-theme-studio").isVisible()
# Verify custom theme was saved and clean it up
skin_obj = host2.property("skin")
custom_list = skin_obj.property("customThemes").toVariant() if hasattr(skin_obj.property("customThemes"), "toVariant") else skin_obj.property("customThemes")
assert custom_list and len(custom_list) >= 1
skin_obj.deleteCustomTheme(custom_list[-1]["id"])
# Deleting the active custom theme falls back to Paper.
skin_obj.select(os.environ.get("SHELL_PALETTE", "paper"))
evaluate(lookup("appearance-subtab-4", ed2), "clicked()")
QTest.qWait(100)
assert lookup("appearance-appsync-panel", ed2).isVisible()
spice_settings = lookup("appsync-config-spicetify", ed2)
evaluate(spice_settings, "clicked()")
evaluate(lookup("export-source-spicetify", ed2), "activated(0)")
assert evaluate(ed2, "draft.themeSync.colors.spicetify.accent").toString() == "paper"
evaluate(lookup("export-color-spicetify", ed2), 'picked("#102030")')
assert evaluate(ed2, "draft.themeSync.colors.spicetify.accent").toString() == "#102030"
commands = lookup("spicetify-commands", ed2)
expected_commands = "spicetify config current_theme Yasbrutalist\nspicetify apply"
assert commands.property("text") == expected_commands
assert commands.property("readOnly")
evaluate(lookup("spicetify-copy-commands", ed2), "clicked()")
assert app.clipboard().text() == expected_commands
evaluate(spice_settings, "clicked()")
deadline = time.monotonic() + 1
while ed2.findChild(QObject, "spicetify-commands") is not None and time.monotonic() < deadline:
    QTest.qWait(10)
assert ed2.findChild(QObject, "spicetify-commands") is None
evaluate(lookup("appsync-target-spicetify", ed2), "clicked()")
assert lookup("spicetify-commands", ed2).property("text") == expected_commands
if os.environ.get("SHELL_PREVIEWS"):
    scroll = lookup("settings-scroll", ed2)
    button = lookup("spicetify-copy-commands", ed2)
    deadline = time.monotonic() + 2
    while time.monotonic() < deadline:
        QTest.qWait(20)
        scroll.setProperty("contentY", max(0, scroll.property("contentHeight") - scroll.height()))
        if button.mapToItem(scroll, QPoint(0, 0)).y() + button.height() <= scroll.height():
            break
    assert button.mapToItem(scroll, QPoint(0, 0)).y() + button.height() <= scroll.height()
    QTest.qWait(60)
    ed2.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "appearance-appsync.png"))
# Verify Recording (OBS) setup guide and masked password field in Widgets settings
ed2.setProperty("page", 1)
QTest.qWait(100)
evaluate(lookup("open-catalog", ed2), "clicked()")
QTest.qWait(80)
evaluate(lookup("catalog-add-Recording", ed2), "clicked()")
QTest.qWait(100)
assert lookup("obs-setup-guide", ed2).isVisible()
pw_field = lookup("password-Recording-password", ed2)
assert pw_field.isVisible() and evaluate(pw_field, "echoMode").toInt() == 2
evaluate(lookup("password-reveal-Recording-password", ed2), "clicked()")
QTest.qWait(40)
assert evaluate(pw_field, "echoMode").toInt() == 0
pw_field.setProperty("text", "obs-secret-123")
evaluate(pw_field, "textEdited()")
QTest.qWait(40)
assert evaluate(ed2, "bar.settings.Recording.password").toString() == "obs-secret-123"
if os.environ.get("SHELL_PREVIEWS"):
    scroll = lookup("settings-scroll", ed2)
    guide = lookup("obs-setup-guide", ed2)
    scroll.setProperty("contentY", max(0, guide.mapToItem(scroll.property("contentItem"), QPoint(0, 0)).y() - 24))
    QTest.qWait(80)
    ed2.grabWindow().save(str(Path(os.environ["SHELL_PREVIEWS"]) / "obs-settings.png"))
evaluate(lookup("password-clear-Recording-password", ed2), "clicked()")
QTest.qWait(40)
assert evaluate(ed2, "bar.settings.Recording.password").toString() == ""
ed2.setProperty("forceClose", True)
ed2.close()
QTest.qWait(60)

assert not errors, errors
print("QML smoke test passed", flush=True)
temp.cleanup()
os._exit(0)
