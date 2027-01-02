# Yasbrutalist architecture

YASB 3 reads `config.yaml` and creates a Qt Quick window for each bar on each matching display. The [Python manager](yasbrutalist/gui.py) and [CLI](yasbrutalist/cli.py) install the files and manage backups. You can close the manager while YASB runs.

| Where to make a change | What the code owns |
| --- | --- |
| [Model.js](shell/BrutShell/Model.js) | Public exports for the [feature modules](shell/BrutShell/model). Each feature owns its settings, defaults and checks. `Validation.js` orders the checks and `Config.js` reads and generates YAML. |
| [neobrutal.qml](layouts/neobrutal.qml) | Bar geometry, widget slots and per-bar overrides |
| [Skin](shell/BrutSkin/Skin.qml) and [BrutKit](shell/BrutKit) | Colors, type and shared controls |
| `widgets/<name>/<name>.qml` | A widget’s service bindings, appearance and interactions |
| [Shell.qml](shell/BrutShell/Shell.qml) | Shared windows, keyboard shortcuts, Windows helpers and saving settings |
| `shell/BrutShell/{pages,overlays,desktop,services,scripts,native}/` | Settings pages, overlay windows, desktop widget tiles, background services, PowerShell scripts and C# interop helpers |

## Settings and windows

[Shell.qml](shell/BrutShell/Shell.qml) keeps a verified settings copy in YASB’s application data folder via [ShellData](shell/BrutShell/ShellData.qml). A fresh starter config leaves that copy intact. [Backups](shell/BrutShell/pages/BackupsPage.qml) imports layouts through the same parser and save checks as the editor. File restores use [backup_store.ps1](shell/BrutShell/scripts/backup_store.ps1) to check paths and available checksums before taking a safety snapshot. Native installs can replace the updater itself, so [addon_transfer.ps1](shell/BrutShell/scripts/addon_transfer.ps1) runs from the snapshot directory.

The shell uses `YbShellDaemon.CoveredScreens()` for fullscreen visibility. Generated bars disable YASB’s separate fullscreen rule so Windows and ShareX capture overlays leave the underlying display state unchanged. Older layouts keep their previous behavior until the next settings save.

On a display change, YASB may time out waiting for the previous process. [The recovery helper](shell/BrutShell/scripts/reload_guard.ps1) waits for that process to exit, then checks the latest log entries for this specific timeout. It tries one start if the session has no running bar. You can disable it under **Diagnostics → Recover after a display change**.

The first line of `config.yaml` stores the editor’s JSON state in a comment. The YAML below it describes the windows YASB creates. A frame shows why the two differ. One top bar in the editor can produce four windows per monitor because `Model.surfaces()` fills the three unused edges with borders.

### QML ownership

A feature folder contains the entry view and its private helpers. [Appearance](shell/BrutShell/pages/Appearance/) owns the color export editor and Spicetify instructions. [Onboarding](shell/BrutShell/overlays/Onboarding/) owns its illustrations and restore prompt. Older updaters check the original [restore banner path](shell/BrutShell/overlays/RestoreBanner.qml) before offering timed recovery, so it forwards to the new component.

Views shared by multiple features live in [BrutShell/components](shell/BrutShell/components/). [BrutKit](shell/BrutKit/qmldir) and [BrutMenu](shell/BrutMenu/qmldir) expose their reusable controls through directory imports.

[SettingsWindow](shell/BrutShell/pages/Settings/SettingsWindow.qml) keeps the title, icon, accent, search terms and view for each page together in `pages`. Shortcuts address pages by index. [SettingsCatalog](shell/BrutShell/pages/Settings/SettingsCatalog.qml) controls the sidebar order separately and builds the search index from those pages and the widget catalog.

The settings window edits a draft. On Apply, `Shell.save()` checks for changes on disk, validates the draft, backs up the previous file and writes `Model.render(draft)`. Editing only the generated YAML can leave the header out of sync. If `Model.parse()` rejects a file, compare both parts with `config.yaml.bak`.

A widget’s settings belong to its bar. For example, `settings.Media.popupWidth` on the top bar has no effect on the left bar. The layout’s `applyOptions()` finds the bar by ID and writes its overrides to the loaded widgets.

Popup placement starts at the triggering widget. `Shell.placePopup()` maps its position to global coordinates and leaves room for neighboring bars. A monitor to the left of the primary display has a negative origin. Clamping the popup’s x coordinate to zero would put it on the wrong screen.

[DashboardPanel](shell/BrutShell/components/DashboardPanel.qml) renders the same tabs and controls inside [DashboardDrawer](shell/BrutShell/overlays/DashboardDrawer.qml) and the desktop widget. The drawer handles popup placement, backdrop and dismissal. A desktop dashboard keeps its size when switching tabs and scrolls long pages. Each instance tracks its own selected tab. Tab order and shortcuts are shared.

For desktop widgets, [DesktopTile](shell/BrutShell/desktop/Tiles/DesktopTile.qml) owns the window and selective click-through companion controls. [TileFace](shell/BrutShell/desktop/Tiles/TileFace.qml) draws the same frame in that window and in the editor. It loads the [selected view](shell/BrutShell/desktop/Tiles) on demand. For example, [PhotoTile](shell/BrutShell/desktop/Tiles/PhotoTile.qml) owns the folder scan and timers for a gallery or collage. Changing the photo keeps that view alive. Switching to a clock releases it. `Model.mergeWidget()` preserves independent changes, such as a drag that happens while the caption editor is open.

## Resident Windows helper (`shell_daemon`)

Each separate PowerShell + C# process on Windows costs ~30–50 MB of RAM and ~400–800 ms of cold-start compile time. To stay lightweight and keep UI dispatch under 1 ms, [Shell.qml](shell/BrutShell/Shell.qml) runs a single resident helper process via [shell_daemon.ps1](shell/BrutShell/scripts/shell_daemon.ps1) instead of spawning one daemon per feature.

Its C# implementation is split into focused `partial class YbShellDaemon` modules compiled together into one assembly:

| Module | Responsibilities | Runtime profile |
| --- | --- | --- |
| [ShellDaemon.cs](shell/BrutShell/native/ShellDaemon.cs) | `FileSystemWatcher` + `AutoResetEvent` main loop, flat JSON parser, command dispatch, background STA path opener (`openPath` / `revealPath`) | Sleeps in kernel wait (`WaitOne(160)`); wakes in `<1 ms` on queued `sdq_*.json` files |
| [ShellDaemon.Window.cs](shell/BrutShell/native/ShellDaemon.Window.cs) | DWM Blur/Acrylic/Mica/Mica Alt backdrop and rounded region masking (`ApplyNow`), per-monitor fullscreen scan (`CoveredScreens`, `IsShellOverlay`, `IsCaptureOverlay`) | Backdrop is event-driven on command; fullscreen scan runs every 160 ms with early monitor exit and only emits on change |
| [ShellDaemon.Activity.cs](shell/BrutShell/native/ShellDaemon.Activity.cs) | Screen time idle/foreground sampling (`IdleMilliseconds`, `ForegroundApp`) and physical cursor sampling for locked hover-reveal photos (`CheckPhotoHover`) | Both are opt-in and inactive when disabled; Screen time polls every 5 s with cached PE metadata; photo hover emits only when the cursor moves |
| [ShellDaemon.Ime.cs](shell/BrutShell/native/ShellDaemon.Ime.cs) | CJK IME language and conversion-mode query/switch (`QueryImeJson`, `SetImeModeJson`), including `ApplicationFrameHost` UWP child resolution | Opt-in only while a `KeyboardInput` widget is mounted (350 ms, emits only on change) |
| [ShellDaemon.Everything.cs](shell/BrutShell/native/ShellDaemon.Everything.cs) | Native Everything 1.4 & 1.5a `WM_COPYDATA` search IPC (`EverythingSearchJson`) | Strictly event-driven on search commands; zero subprocess spawn |
| [ShellDaemon.Input.cs](shell/BrutShell/native/ShellDaemon.Input.cs) | Fast Clipboard+ Unicode copy/paste (`SetClipboardUnicode`, `PasteToTarget`), lock-key `SendInput` toggling, preloaded in-memory `.wav` UI sounds (`PreloadSounds`, `PlayWav`) | Strictly event-driven; `.wav` files are pinned once in RAM with a 55 ms scroll-tick debounce |
| [ShellDaemon.Wallpaper.cs](shell/BrutShell/native/ShellDaemon.Wallpaper.cs) | Optional Shell Wallpaper Layer desktop parenting behind `SHELLDLL_DefView` on both Windows 10/11 ≤23H2 (`WorkerW`) and Windows 11 24H2+/26H2 (`Progman` RaisedDesktop), Explorer-restart re-attachment, current system wallpaper lookup and optional Windows accent updates | Checks the desktop stacking order every 160 ms while layer windows are registered |

## Privacy indicator

[Privacy.qml](widgets/Privacy/Privacy.qml) shows active microphone, camera, screen-capture/screen-share, and location access across all mounted bars via a single shared watcher hosted by [Shell.qml](shell/BrutShell/Shell.qml).

The watcher runs [privacy_status.ps1](widgets/Privacy/privacy_status.ps1) with three focused C# helpers beside it:

- [ConsentWatch.cs](widgets/Privacy/ConsentWatch.cs) registers `RegNotifyChangeKeyValue` on both `HKCU` and `HKLM` `CapabilityAccessManager\ConsentStore` trees (covering packaged UWP/MSIX and `NonPackaged` desktop apps) and runs `StartParentWatch()` so the watcher exits automatically if YASB restarts.
- [AudioActivity.cs](widgets/Privacy/AudioActivity.cs) monitors live Windows Core Audio (WASAPI) capture sessions so apps that bypass or lag behind `ConsentStore` writes still appear immediately.
- [PrivacyMonitor.cs](widgets/Privacy/PrivacyMonitor.cs) tracks live camera activity, active screen-sharing windows/capture borders, and optional screenshot-folder captures (`FileSystemWatcher`).

All event sources signal a shared `WaitHandle.WaitAny` loop with zero busy-polling and only emit JSON snapshots when the active set changes.

## Overlays, hotzones, OSD and Quick Control

- **Launcher** ([LauncherOverlay.qml](shell/BrutShell/overlays/LauncherOverlay.qml)) supports two presentation modes: **Anchored popup** (default when opened from the Launcher widget, Taskbar button, or a hotzone) and **Centered overlay** (always used for global keybinds). File search queries Everything natively via `shell_daemon`.
- **Quick Control** ([QuickDeckOverlay.qml](shell/BrutShell/overlays/QuickDeckOverlay.qml)) provides a keybind-openable centered control deck with master volume, microphone, and brightness sliders (supporting mouse-wheel scrolling with configurable `quickControl.scrollStep`), an inline output device switcher, per-app volume mixer, Now Playing strip, and customizable quick action tiles.
- **Hotzones & Drawers** ([HotzoneTrigger.qml](shell/BrutShell/overlays/HotzoneTrigger.qml), [QuickOverlayDrawer.qml](shell/BrutShell/overlays/QuickOverlayDrawer.qml)) mount thin edge/corner hover/click triggers per screen that open contextual drawers (Control Center, Volume/Brightness sliders, Notes, Tasks, Launcher, Wallpaper Chooser) with per-popup settings.
- **OSD & Toasts** ([OsdOverlay.qml](shell/BrutShell/overlays/OsdOverlay.qml), [NotificationToastStack.qml](shell/BrutShell/overlays/NotificationToastStack.qml)) support per-function overrides (Volume, Brightness, Media, Do Not Disturb, Lock keys), explicit X/Y edge margins with optional visible-bar margin accumulation (releasing space when bars hide or apps go fullscreen), and automatic visual suppression during hotzone slider adjustments while preserving shared audio feedback.
- **Power Menu** ([PowerMenuOverlay.qml](shell/BrutShell/overlays/PowerMenuOverlay.qml)) renders the fullscreen action/confirmation overlay shared by the bar widget, Control Center, and hotkeys.

## How Clipboard+ works

Both clipboard widgets share [ClipboardStore](widgets/Clipboard/ClipboardStore.qml). One mounted widget owns the capture timer. Opening Clipboard+ also requests a scan, so the shortcut works without a clipboard button on the bar.

The [clipboard bridge](widgets/Clipboard/clipboard_bridge.ps1) checks the Windows clipboard sequence number before reading the contents. The store deduplicates entries and saves text, file paths and references to cached PNGs. A copied file still has to exist at its original path.

[Clipboard+](widgets/ClipboardPlus/ClipboardPlusOverlay.qml) creates a fresh window each time it opens. The shell remembers the foreground window handle first. Once Windows activates the workspace, it focuses history or the starting area selected in Settings.

Clicking a card or pressing Enter closes the workspace by default. For plain text, the resident helper restores the clipboard and sends Ctrl+V via `PasteToTarget` only if the original window has focus and the clipboard sequence still matches. If another app took focus, the item stays on the clipboard for manual paste. Copy-only mode keeps the workspace open.

**Backups and privacy.** Clipboard history, cached images and the last copy payload live in YASB’s local data folder, outside the config backup. Clearing the history list leaves the image cache and payload on disk. Leave those files out of bug reports.

## How shortcuts and UAC work

The first bar hosts [BrutHotkeys](widgets/BrutHotkeys/BrutHotkeys.qml). The shell runs one [shortcut listener](shell/BrutShell/scripts/hotkey_daemon.ps1) across all monitors. [HotkeyDaemon.cs](shell/BrutShell/native/HotkeyDaemon.cs) uses `RegisterHotKey` where possible and runs its `WH_KEYBOARD_LL` hook on a dedicated `AboveNormal` message-pump thread for blocked or reserved combinations.

With Win+V bound to Clipboard+, the listener sends an action ID and screen coordinates to the shell. The shell finds the monitor and calls `openClipboardPlus()`, the same entry point the bar button uses.

An administrator app can prevent the listener from intercepting a shortcut. The [review card](shell/BrutShell/components/ShortcutAdminCard.qml) lets the user request elevation or ignore further prompts for the session. Windows handles consent.

The [elevated helper](shell/BrutShell/scripts/win_v_admin.ps1) receives key codes and the listener’s process ID. It signals key presses through named Windows events. The normal process still runs custom commands and handles clipboard data. Approving UAC therefore doesn’t grant permission to paste into an elevated app.

If Windows accepts the prompt but the card still says it’s waiting, check the helper’s `Active` event. The card waits for hook installation. Replacing the listener ends the helper session.

## Screen time, network history and File Shelf

[Shell.qml](shell/BrutShell/Shell.qml) owns one recorder of each kind across all bars. On first run, recording waits for the Welcome window to close. Each switch controls future collection. Clearing saved totals is a separate action.

When screen time is enabled, [ShellDaemon.Activity.cs](shell/BrutShell/native/ShellDaemon.Activity.cs) checks the current session, elapsed time since the last input, and (when **Track per-app usage** is enabled) the foreground process every five seconds. If `OpenProcess` is denied by a protected or anti-cheat process, it falls back to the OS process table (`ResolveProcessName`) and then a sanitized window title so the app is still tracked without requiring elevated handles. [ScreenTimeLog.qml](shell/BrutShell/services/ScreenTimeLog.qml) counts consecutive active samples, skips gaps after sleep, and writes hourly durations, optional per-day app totals and daily app timers to `screen-time.json`. [ScreenTimeIcons.qml](shell/BrutShell/services/ScreenTimeIcons.qml) extracts and caches app icons lazily via [screen_time_icons.ps1](shell/BrutShell/scripts/screen_time_icons.ps1), while [UsageSummary.qml](shell/BrutShell/components/UsageSummary/UsageSummary.qml) renders the shared chart and scrollable app list (with a **Show all** toggle beyond the top 15 apps).

[NetworkHistory.qml](shell/BrutShell/services/NetworkHistory.qml) reads YASB’s session counters. It discards the first reading after an adapter change or a reset, then adds differences to the current hour. `network-history.json` holds byte totals and peak rates (supporting both bounded and unlimited retention). The active adapter view reads YASB’s own history separately.

[FileShelfService.qml](shell/BrutShell/services/FileShelfService.qml) scans configured folders recursively via [fileshelf_scan.ps1](shell/BrutShell/scripts/fileshelf_scan.ps1), tagging files by relative subfolder path for both the bar widget and the Dashboard **Files** tab, and persisting the chosen view per category and bar.

## Wallpapers, Matugen and app theme sync

- [WallpaperEngine.qml](shell/BrutShell/services/WallpaperEngine.qml) manages per-monitor and shared wallpaper libraries, slideshow intervals, transitions, and the [WallpaperPickerOverlay](shell/BrutShell/overlays/WallpaperPickerOverlay.qml).
- [StartupPreview.qml](shell/BrutShell/overlays/WallpaperLayer/StartupPreview.qml) saves a small local JPEG of the settled wallpaper item per display slot when `wallpaper.cachePreview` is on (default). Startup checks the display, file path, fit and screen size before using it. The window stays hidden until the preview or full image is ready. Capture runs after the transition and excludes icons and application windows.
- In Shell Layer mode, **Sync Windows accent color** keeps the saved `syncWindows` setting. The daemon samples a thumbnail locally and updates the current user's Windows accent after a transition. The native wallpaper stays unchanged, so Task View and Mica can still show the previous Windows wallpaper. Turning off sync stops future accent updates and leaves the last color in place.
- [MatugenService.qml](shell/BrutShell/services/Matugen/MatugenService.qml) runs [matugen.ps1](shell/BrutShell/scripts/matugen.ps1) and [MatugenWallpaper.cs](shell/BrutShell/native/MatugenWallpaper.cs) to derive dynamic neo-brutalist color palettes from the active wallpaper and push them into [Skin](shell/BrutSkin/Skin.qml).
- [PaletteSync.qml](shell/BrutShell/services/Matugen/PaletteSync.qml) prepares colors alongside the Shell Layer image. By default, wallpaper changes proceed independently and the theme updates when its colors are ready. With `matugen.syncTransitions` enabled, Shell Layer waits for the palette and theme snapshot, while Windows Native starts the theme when YASB accepts the wallpaper request. After three seconds a late palette only populates the cache.
- [PaletteCache.qml](shell/BrutShell/services/Matugen/PaletteCache.qml) stores up to 100 palettes by default in the local shell data folder, keyed by Windows path, scheme and mode. Usage order determines eviction. A limit of zero clears and disables the cache.
- [ThemeSyncService.qml](shell/BrutShell/services/ThemeSyncService.qml) exports matching themes for Discord ([discord.css](shell/BrutShell/scripts/discord.css)), Spicetify, VS Code, and Windows Terminal via [theme_export.ps1](shell/BrutShell/scripts/theme_export.ps1).

## Hardware sensors, Media/Lyrics and offline-resilient services

- [HardwareSensors.qml](shell/BrutShell/services/HardwareSensors.qml) shares one sensor polling loop ([hardware_sensors.ps1](shell/BrutShell/scripts/hardware_sensors.ps1)) across the Performance, CPU, GPU, Memory, and Disk widgets, with child sensors inheriting their parent widget’s display style unless overridden.
- [Media](widgets/Media/Media.qml) and [Lyrics](widgets/Lyrics/Lyrics.qml) share ordered playback-source priority lists (supporting **Priority** fallback chains, **Enforce** locking, session-only overrides, and **Follow media player** for Lyrics), plus draggable progress seeking in the bar popup and Dashboard.
- [GitHubService.qml](shell/BrutShell/services/GitHubService.qml) and [AiUsageService.qml](shell/BrutShell/services/AiUsageService.qml) cache fetched data locally via `ShellData`, bail out cleanly when offline, and preserve stale cached data on network errors.

## Tiling window manager integration

[KomorebiWorkspaces](widgets/KomorebiWorkspaces/KomorebiWorkspaces.qml) and [KomorebiControl](widgets/KomorebiControl/KomorebiControl.qml) bind YASB’s native `KomorebiWorkspacesModel` per display and invoke `komorebic` for layout changes, monocle/tiling toggles and daemon lifecycle actions.

[GlazewmWorkspaces](widgets/GlazewmWorkspaces/GlazewmWorkspaces.qml) and [GlazeWmControl](widgets/GlazeWmControl/GlazeWmControl.qml) bind YASB’s native `GlazewmWorkspaceList`, `GlazewmTiling` and `GlazewmBindingModes` services to a configurable WebSocket URI (`ws://localhost:6123` by default), supporting GlazeWM v3 and GlazeWM v3-compatible IPC servers. The [control connection](widgets/GlazeWmControl/WmConnection.qml) runs inside YASB so MotionWM can verify the executable against its trusted clients. It reads the server version to select the controls and sends commands over the same socket.

[MotionWM workspaces](widgets/MotionWMWorkspaces/MotionWMWorkspaces.qml) and [MotionWM control](widgets/MotionWMControl/MotionWMControl.qml) share [one connection](shell/BrutShell/services/MotionWmService.qml) across bars. Each bar matches the monitor snapshot to its own screen. [WorkspaceMap](shell/BrutKit/components/Workspaces/WorkspaceMap.js) also handles this for the GlazeWM fallback connection. [WorkspaceStrip](shell/BrutKit/components/Workspaces/WorkspaceStrip.qml) draws the tiles and emits activation and scrolling requests. Each widget sends those requests to its own window manager.

## Adding a widget

1. Follow [Battery.qml](widgets/Battery/Battery.qml) for a bar widget. Bind the YASB service there and expose options through `settings`. [StatusChip](shell/BrutKit/components/StatusChip.qml) handles the label and popup.
2. Register the widget in `Model.options`, even if its value is `{}`. [WidgetsPage](shell/BrutShell/pages/Widgets/WidgetsPage.qml) builds the catalog from those keys. Add the label, description and option names in `labels`, `widgetMeta` and `optionMeta`.
3. Give reusable content its own component. For example, [ForecastPanel](widgets/Weather/ForecastPanel.qml) takes a forecast from either the bar or the dashboard. Each caller controls its own window and placement.
4. Run the [development tests](README.md#development). Check two bars with different settings, both orientations and both palettes. The smoke tests simulate YASB services. Native focus, clipboard delivery and UAC need a Windows session.
