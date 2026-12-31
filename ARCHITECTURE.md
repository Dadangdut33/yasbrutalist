# How Yasbrutalist works

**YASB 3 runs the shell.** It reads [config.yaml](config.yaml), creates bar windows, loads Qt Quick components and provides services such as `NowPlaying` and `NotificationCenter`.

```mermaid
flowchart TD
    Manager["Python CLI / PyQt6 manager"] -->|installs files| Config["Active YASB config folder"]
    Config -->|config.yaml| Host["YASB 3"]
    Host -->|one window per matching surface and screen| Layout["layouts/neobrutal.qml"]
    Layout --> Slots["Widget slots and per-bar settings"]
    Slots --> Native["YASB services"]
    Layout --> Shell["BrutShell / Shell.qml"]
    Shell --> Windows["Settings, desktop tiles and overlays"]
    Shell -->|Process| Helpers["Windows helpers"]
    Shell -->|validate and render| Config
```

## How a setting reaches a bar

Take the **Media player popup width**. Two bars can display the same song with different popup widths. Follow the value through four files.

1. [Model.js](widgets/BrutShell/Model.js) lists the allowed widths in `options.Media.popupWidth` and the label and units in `optionMeta`. The editor uses the first choice as the default.
2. [WidgetsPage.qml](widgets/BrutShell/WidgetsPage.qml) calls `setWidgetOption` for the selected bar. The value lives under that bar’s `settings.Media.popupWidth`. [SettingsWindow.qml](widgets/BrutShell/SettingsWindow.qml) holds an editable `draft` and the original file contents, `baseline`.
3. [Shell.qml](widgets/BrutShell/Shell.qml) saves through `Shell.save(draft, baseline)`. It rereads the file, rejects conflicting edits, validates the draft against the attached screens and renders the result. Before changing the file, it writes the previous contents to `config.yaml.bak`.
4. [layouts/neobrutal.qml](layouts/neobrutal.qml) finds the bar by ID. `applyOptions()` walks the loaded widgets and applies the matching overrides to each widget’s own `settings` object. [Media.qml](widgets/Media/Media.qml) reads that width when sizing its popup.

## How Clipboard+ works

There are three separate operations here. **Capturing** creates a history entry, **opening** shows a view of the history, and **copying** puts an entry back on the Windows clipboard. Opening a workspace does not itself paste into the foreground app.

```mermaid
sequenceDiagram
    participant W as Clipboard or Clipboard+ widget
    participant S as ClipboardStore
    participant B as clipboard_bridge.ps1
    participant C as Windows clipboard
    W->>S: claimPoller(owner)
    loop Every 1.6 s while capture is enabled and unpaused
        S->>B: capture with last sequence number
        B->>C: GetClipboardSequenceNumber()
        alt No change
            B-->>S: Unchanged
        else New content
            B->>C: Read image, file list or text
            B-->>S: JSON with sequence and content or image path
            S->>S: Classify, deduplicate, trim and save
        end
    end
```

- **One history across bars.** The [compact widget](widgets/Clipboard/Clipboard.qml) and [Clipboard+ button](widgets/ClipboardPlus/ClipboardPlus.qml) claim a poller in the [ClipboardStore singleton](widgets/Clipboard/ClipboardStore.qml). Only one owner drives the timer. `pollWindowsClipboard()` also skips a tick if the previous process is still running. With only a shortcut and no mounted clipboard widget, opening the workspace requests a scan, but there is no continuous timer owner.
- **What gets saved.** The [PowerShell bridge](widgets/Clipboard/clipboard_bridge.ps1) runs in an STA process for Windows Forms clipboard access. It checks the sequence number before loading the heavier capture code. Images become PNG files, file drops become lists of paths, and `classifyText()` recognizes text such as links, colors and code. `recordRich()` reuses an existing ID and pin when it recognizes a duplicate. `_trim()` handles pinned entries separately from age and count limits on ordinary history.
- **What gets copied.** [ClipboardPlusOverlay.qml](widgets/ClipboardPlus/ClipboardPlusOverlay.qml) uses a Qt text control for immediate text copying. For history entries, `ClipboardStore.copyEntry()` writes a payload and asks the bridge to restore the Windows format. A file drop contains references to the original files. Moving or deleting them can make the entry unusable.
- **Why a note keeps keyboard focus.** The overlay’s `canvasNotes.sync()` adds and removes note IDs in a `ListModel`. Existing editors stay mounted when a note saves. Replacing the entire delegate model on every keystroke would discard the focused control. [NotesStore](widgets/Notes/NotesStore.qml) and [TasksStore](widgets/Tasks/TasksStore.qml) also serve the standalone panels.

### Where local data lives

Run `yasbc -c` to find the active configuration folder. YASB’s `DataFolder` resolves a separate location under `%LOCALAPPDATA%\YASB\data` for the component that declares it. Each store uses `FileStore` to read and write its files.

| Data | Owner and files |
| --- | --- |
| Bar definitions, desktop positions and shortcut commands | [Shell](widgets/BrutShell/Shell.qml) in `config.yaml` |
| Clipboard history, recent emoji and image files | [ClipboardStore](widgets/Clipboard/ClipboardStore.qml) in `clipboard.json`, `clipboard-copy-payload.json` and `images/` |
| Notes, tasks and focus sessions | [NotesStore](widgets/Notes/NotesStore.qml), [TasksStore](widgets/Tasks/TasksStore.qml) and [PomodoroStore](widgets/Pomodoro/PomodoroStore.qml) in their respective JSON files |
| Calendar events, subscriptions and feed cache | [AgendaStore](widgets/Agenda/AgendaStore.qml) in `events.json`, `calendars.json` and `cache/` |
| Palette selection and generated colors | [Skin](widgets/BrutSkin/Skin.qml) in `theme.json` and `matugen.json` |
| Config backups made by the manager and sync scripts | `%LOCALAPPDATA%\Yasbrutalist\backups` by default |

A config backup covers the config folder. It does **not** include the separate YASB data folders. Clipboard history can contain copied secrets, images and filenames. `clearAll()` clears the history list and saves it. It does not delete the separate image cache or last copy payload. Keep these files out of bug reports.

## How shortcuts and UAC work

Suppose you bind **Win+V** to Clipboard+ and block the Windows shortcut. The same binding has to work from a regular app and from a game running as administrator. Thats why we have a UAC helper process.

### From a key press to a window

1. `Model.render()` inserts the zero-size [BrutHotkeys](widgets/BrutHotkeys/BrutHotkeys.qml) widget on the first real bar. [Shell.qml](widgets/BrutShell/Shell.qml) owns the shortcut process. `syncHotkeys()` compares the active bindings, block list, display selection and prompt preference before restarting the listener.
2. [hotkey_daemon.ps1](widgets/BrutShell/hotkey_daemon.ps1) compiles a small C# listener with `Add-Type`. It tries `RegisterHotKey` for ordinary bindings. A low-level keyboard hook handles explicitly blocked combinations and bindings Windows would not register. A blocked combination can be consumed without launching any action.
3. The listener emits a line of JSON with an action ID and, when available, a screen point. `Shell.hotkeyDaemon.onReceived` maps that point to a Qt screen. `triggerAction("clipboardPlus", screenName)` calls `openClipboardPlus()`. Clicking the bar button enters the same function with the bar’s screen name.
4. `openClipboardPlus()` toggles the workspace and `openWorkspace()` selects the matching display, refreshes the history and requests focus. Custom app shortcuts follow `runCustomCommand()` instead, which handles URLs or invokes [launch.ps1](widgets/BrutShell/launch.ps1).

### When the elevated helper is needed

Only configured actions that need interception and have a modifier are included in the helper’s numeric key list. The normal listener checks foreground changes after a short delay and can also request help for a specific intercepted action. This is why the prompt can appear when an administrator window gains focus.

```mermaid
sequenceDiagram
    participant D as Normal shortcut daemon
    participant S as Shell and QML prompt
    participant W as Windows UAC
    participant H as Elevated listener
    D->>S: needsAdmin
    S->>S: Review shortcut or foreground app
    S->>W: User continues, request runas
    alt Cancelled
        W-->>S: Launcher reports cancelled
    else Approved
        W->>H: Start listener with owner PID and key codes
        H-->>D: Active event after hook installation
        D-->>S: clipboardAdmin true
        H-->>D: Pressed event for a configured code
        D->>S: Dispatch the corresponding action
    end
```

The [automatic window](widgets/BrutShell/ShortcutAdminWindow.qml) and [Settings prompt](widgets/BrutShell/ClipboardAdminPrompt.qml) share [ShortcutAdminCard.qml](widgets/BrutShell/ShortcutAdminCard.qml). **Ignore for this session** suppresses further offers. Closing the automatic prompt can also suppress repeats for that process. The QML card is the review and status UI. Windows owns the actual consent dialog.

[win_v_admin.ps1](widgets/BrutShell/win_v_admin.ps1) starts a separate PowerShell listener through `runas`. The listener opens named Windows events scoped to the daemon’s PID. It receives shortcut codes and signals presses. The mapping to actions, custom commands and clipboard data stays in the normal process. The `WinV` and `clipboardAdmin` names remain from the original Clipboard+ implementation.

**Approval and readiness are separate.** The launcher can report `approved` before the hook is active. The card waits for the normal daemon’s confirmation, distinguishes cancellation from failure or timeout, and counts down for five seconds after success or cancellation. The listener exits when its owner exits or signals stop. A reload or binding change that replaces the daemon can require a new UAC approval.

## Windows and displays

### How a frame wraps two monitors

A bar in the editor can produce several windows. `Model.surfaces()` starts with the configured bars and adds the optional dock as an island with a centered Taskbar widget. For each frame, it fills unoccupied edges on the same screen target with decorative borders. The earlier surface in the list owns a shared corner. The other surface leaves space for it.

For example, start with one top frame on `**` (all displays) and the dock disabled. The model generates four surfaces. On two matching displays, YASB creates eight windows. This is why the window count in `dev.ps1 status` can exceed the number of bars in Settings.

[The layout](layouts/neobrutal.qml) arranges widget slots and paints the island, separated, connected and frame styles. [The theme](themes/neobrutal.qml), [Skin](widgets/BrutSkin/Skin.qml) and [BrutKit](widgets/BrutKit) supply the palette, typography and shared controls.

### How a popup finds its screen

`Shell.placePopup()` maps the triggering widget to global coordinates, checks the bar edge and accounts for `Model.safeInsets()`. A monitor to the left of the primary can have a negative `virtualX`. Clamping every window to zero would move a popup to the wrong monitor.

[MotionPopup](widgets/BrutKit/MotionPopup.qml) wraps YASB’s `BackdropPopup`. It animates an inner layer using [Motion](widgets/BrutSkin/Motion.qml), keeping the window and its anchor stationary during a slide, fade or zoom. Larger panels such as the [dashboard](widgets/BrutShell/DashboardDrawer.qml) have their own windows and receive the opening context from the caller.

### How desktop photos and wallpaper change

`Shell.qml` creates a tile or hotzone for each matching Qt screen. `primary` selects the first screen, `**` selects all screens and a named target waits for a matching display. [DesktopTile](widgets/BrutShell/DesktopTile.qml) handles moving and resizing. Both the live window and the [editor](widgets/BrutShell/DesktopEditor.qml) use [TileFace](widgets/BrutShell/TileFace.qml) to draw the content.

**Gallery and Collage** use YASB’s `WallpaperLibrary` as a folder scanner. After a short delay to let the folder field settle, the component explicitly calls `refresh()`. It combines the results with manually selected files and deduplicates paths. `photoLimit` controls how many photos `Model.collageRects()` lays out at once. Rotation uses the full collection and runs only with at least two images and a positive `interval`. A populated folder with Auto change off is a static widget.

**Changing the Windows wallpaper** goes through [WallpaperEngine](widgets/BrutShell/WallpaperEngine.qml). Repeated shortcut presses replace pending choices for the same display while the current transition finishes. `startNext()` looks up the display again before applying the image, so unplugging a monitor cannot redirect its queued image to another screen. Windows can acknowledge the new path before the compositor presents the final frame. The engine leaves time for that frame before advancing the queue and scheduling optional Matugen palette generation.

## Windows services

[Shell.qml](widgets/BrutShell/Shell.qml) starts shared services in stages. It prepares the taskbar, on-screen display and toast stack first, then the backdrop and shortcut listeners, then calendar reminders, lock keys and native flyout suppression. `teardown()` stops timers and child processes and hides overlays during shutdown. A service started by every bar would otherwise repeat work on each monitor.

| Feature | How it works |
| --- | --- |
| Fullscreen apps | [backdrop_daemon.ps1](widgets/BrutShell/backdrop_daemon.ps1) compares window bounds with monitors and reports covered screen origins. It excludes shell overlays such as Clipboard+. `Shell.syncBarVisibility()` tracks the bars it hides. The [toast stack](widgets/BrutShell/NotificationToastStack.qml) separately checks `hideOnFullscreen` for each screen. |
| Volume feedback | The backdrop daemon watches for command files and caches WAV data for repeat playback. [native_suppress.ps1](widgets/BrutShell/native_suppress.ps1) handles hiding Windows flyouts independently of the shell’s own overlay. |
| Privacy and recording | [privacy_status.ps1](widgets/Privacy/privacy_status.ps1) listens for registry changes in Windows ConsentStore. If it cannot register for changes, it falls back to checking once a minute. Apps that leave no usage record can go undetected. The [Recording widget](widgets/Recording/Recording.qml) gets recording state directly from OBS through YASB’s `ObsStudio` integration. |
| Music | [Spectrum](widgets/Visualizer/Spectrum.qml) draws the bands from `AudioLevels` on a Canvas. Optional [lyrics lookup](widgets/Media/LyricsPanel.qml) sends track metadata to LRCLIB when enabled. |
| Calendars and reminders | [AgendaStore](widgets/Agenda/AgendaStore.qml) combines local events with cached calendar feeds parsed by [agenda.js](widgets/Agenda/agenda.js). One shared timer checks reminders every 30 seconds, so adding another clock does not duplicate alerts. |

## Manager and releases

Choose the entry point based on which files you want to change.

| Goal | Path through the code |
| --- | --- |
| Try changes from a checkout | [dev.ps1](scripts/dev.ps1) calls [sync-dev.ps1](scripts/sync-dev.ps1) and [Update-Shell.ps1](Update-Shell.ps1). Sync compares file hashes even at the same version, backs up replaced files and preserves an existing `config.yaml` by default. |
| Update from Shell Settings | [Updates.qml](widgets/BrutShell/Updates.qml) calls [updater.ps1](widgets/BrutShell/updater.ps1) for the selected channel. This path works without the Python manager. |
| Apply or update the shell from the manager | `apply` uses the bundled shell. `update --latest` fetches a stable release. [updates.py](yasbrutalist/updates.py) checks the download against the published checksums and validates the package. |
| Update the manager itself | `self-update` uses the Windows installer for an installed copy or prepares a new portable copy. |

The [PyQt6 GUI](yasbrutalist/gui.py) uses `QLockFile` to keep one window open and `QLocalServer` to let a second launch activate it. A worker thread calls [cli.main()](yasbrutalist/cli.py) so the buttons and terminal commands share the same implementation. [manager.py](yasbrutalist/manager.py) handles installation checks and diagnostics. [control.ps1](yasbrutalist/control.ps1) handles YASB process control.

The [release workflow](.github/workflows/release.yml) builds the shell archive, Python package and Windows manager. [build-manager.ps1](scripts/build-manager.ps1) uses [PyInstaller](installer/manager.spec) to bundle the app and [Inno Setup](installer/manager.iss) to package the installer. [release.py](scripts/release.py) uses [changelog.json](changelog.json) for the release notes.

## Adding a widget

[Battery](widgets/Battery/Battery.qml) is a small example to follow. Its `BatteryMonitor` supplies the charge level. The widget decides when to show a low battery warning, and [StatusChip](widgets/BrutKit/StatusChip.qml) handles the bar face and popup.

1. Create `widgets/Example/Example.qml`. Accept the host’s `bar` through a shared component or a required `BarBase` property. Keep the service binding in the widget and expose editable values on its `settings` object.
2. Register the name, label, description and choices in [Model.js](widgets/BrutShell/Model.js). Check `labels`, `widgetMeta`, `options` and `optionMeta` together. The catalog in [WidgetsPage](widgets/BrutShell/WidgetsPage.qml) enumerates the keys of `Model.options`, so include an empty object there even for a widget without editable settings. Match the QML defaults to the editor defaults.
3. Add the widget to two bars and change an option on only one. Check the saved header, reload and verify that the other instance kept its own value.
4. For a desktop widget, start with `desktopKinds` and `newTile()`. Add its controls to the desktop editor and its rendering to `TileFace.qml` so the preview and live tile agree.

Use the [development commands](README.md#development) to run [model tests](tests/model.cjs) for config round trips and [offscreen smoke tests](tests/smoke.py) for Paper and Night. Check both orientations, all four bar styles and a missing target display. The smoke host simulates YASB services. Windows shortcut interception and UAC still need a Windows session to verify end to end.
