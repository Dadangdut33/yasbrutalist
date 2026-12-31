# Yasbrutalist architecture

YASB 3 reads `config.yaml` and creates a Qt Quick window for each bar on each matching display. The [Python manager](yasbrutalist/gui.py) and [CLI](yasbrutalist/cli.py) install the files and manage backups. You can close the manager while YASB runs.

| Where to make a change | What the code owns |
| --- | --- |
| [Model.js](widgets/BrutShell/Model.js) | Settings, validation and the translation from the editor’s layout to YASB windows |
| [neobrutal.qml](layouts/neobrutal.qml) | Bar geometry, widget slots and per-bar overrides |
| [Skin](widgets/BrutSkin/Skin.qml) and [BrutKit](widgets/BrutKit) | Colors, type and shared controls |
| `widgets/<name>/<name>.qml` | A widget’s service bindings, appearance and interactions |
| [Shell.qml](widgets/BrutShell/Shell.qml) | Shared windows, keyboard shortcuts, Windows helpers and saving settings |

## Settings and windows

The first line of `config.yaml` stores the editor’s JSON state in a comment. The YAML below it describes the windows YASB creates. A frame shows why the two differ. One top bar in the editor can produce four windows per monitor because `Model.surfaces()` fills the three unused edges with borders.

[SettingsWindow](widgets/BrutShell/SettingsWindow.qml) edits a draft. On Apply, `Shell.save()` checks for changes on disk, validates the draft, backs up the previous file and writes `Model.render(draft)`. Editing only the generated YAML can leave the header out of sync. If `Model.parse()` rejects a file, compare both parts with `config.yaml.bak`.

A widget’s settings belong to its bar. For example, `settings.Media.popupWidth` on the top bar has no effect on the left bar. The layout’s `applyOptions()` finds the bar by ID and writes its overrides to the loaded widgets.

Popup placement starts at the triggering widget. `Shell.placePopup()` maps its position to global coordinates and leaves room for neighboring bars. A monitor to the left of the primary display has a negative origin. Clamping the popup’s x coordinate to zero would put it on the wrong screen.

[DashboardPanel](widgets/BrutShell/DashboardPanel.qml) renders the same tabs and controls inside [DashboardDrawer](widgets/BrutShell/DashboardDrawer.qml) and the desktop widget. The drawer handles popup placement, backdrop and dismissal. A desktop dashboard keeps its size when switching tabs and scrolls long pages. Each instance tracks its own selected tab. Tab order and shortcuts are shared.

For desktop widgets, [DesktopTile](widgets/BrutShell/DesktopTile.qml) owns the window. [TileFace](widgets/BrutShell/TileFace.qml) draws the same content in that window and in the editor. `Model.mergeWidget()` preserves independent changes, such as a drag that happens while the caption editor is open.

## How Clipboard+ works

Both clipboard widgets share [ClipboardStore](widgets/Clipboard/ClipboardStore.qml). One mounted widget owns the capture timer. Opening Clipboard+ also requests a scan, so the shortcut works without a clipboard button on the bar.

The [clipboard bridge](widgets/Clipboard/clipboard_bridge.ps1) checks the Windows clipboard sequence number before reading the contents. The store deduplicates entries and saves text, file paths and references to cached PNGs. A copied file still has to exist at its original path.

[Clipboard+](widgets/ClipboardPlus/ClipboardPlusOverlay.qml) creates a fresh window each time it opens. The shell remembers the foreground window handle first. Once Windows activates the workspace, it focuses history or the starting area selected in Settings.

Clicking a card or pressing Enter closes the workspace by default. The bridge restores the clipboard format and sends Ctrl+V only if the original window has focus and the clipboard sequence still matches. If another app took focus, the item stays on the clipboard for manual paste. Copy-only mode keeps the workspace open.

**Backups and privacy.** Clipboard history, cached images and the last copy payload live in YASB’s local data folder, outside the config backup. Clearing the history list leaves the image cache and payload on disk. Leave those files out of bug reports.

## How shortcuts and UAC work

The first bar hosts [BrutHotkeys](widgets/BrutHotkeys/BrutHotkeys.qml). The shell runs one [shortcut listener](widgets/BrutShell/hotkey_daemon.ps1) across all monitors. It uses `RegisterHotKey` where possible and a keyboard hook for blocked or reserved combinations.

With Win+V bound to Clipboard+, the listener sends an action ID and screen coordinates to the shell. The shell finds the monitor and calls `openClipboardPlus()`, the same entry point the bar button uses.

An administrator app can prevent the listener from intercepting a shortcut. The [review card](widgets/BrutShell/ShortcutAdminCard.qml) lets the user request elevation or ignore further prompts for the session. Windows handles consent.

The [elevated helper](widgets/BrutShell/win_v_admin.ps1) receives key codes and the listener’s process ID. It signals key presses through named Windows events. The normal process still runs custom commands and handles clipboard data. Approving UAC therefore doesn’t grant permission to paste into an elevated app.

If Windows accepts the prompt but the card still says it’s waiting, check the helper’s `Active` event. The card waits for hook installation. Replacing the listener ends the helper session.

## Screen time and network history

[Shell.qml](widgets/BrutShell/Shell.qml) owns one recorder of each kind across all bars. On first run, recording waits for the Welcome window to close. Each switch controls future collection. Clearing saved totals is a separate action.

When screen time is enabled, the [Windows helper](widgets/BrutShell/backdrop_daemon.ps1) checks the current session, elapsed time since the last input, and (when **Track per-app usage** is enabled) the foreground process executable every five seconds. [ScreenTimeLog.qml](widgets/BrutShell/ScreenTimeLog.qml) counts consecutive active samples and skips gaps after sleep. It writes hourly durations, optional per-day app totals and daily app timers to `screen-time.json`. No window titles or input content enter that file.

[NetworkHistory.qml](widgets/BrutShell/NetworkHistory.qml) reads YASB’s session counters. It discards the first reading after an adapter change or a reset, then adds differences to the current hour. `network-history.json` holds byte totals and peak rates (supporting both bounded and unlimited retention). The active adapter view reads YASB’s own history separately.

[FileShelfService.qml](widgets/BrutShell/FileShelfService.qml) scans configured folders recursively via [fileshelf_scan.ps1](widgets/BrutShell/fileshelf_scan.ps1), automatically tagging files by their relative subfolder path for both the bar widget and the Dashboard **Files** tab.

## Tiling window manager integration

[KomorebiWorkspaces](widgets/KomorebiWorkspaces/KomorebiWorkspaces.qml) and [KomorebiControl](widgets/KomorebiControl/KomorebiControl.qml) bind YASB’s native `KomorebiWorkspacesModel` per display and invoke `komorebic` for layout changes, monocle/tiling toggles and daemon lifecycle actions.

[GlazewmWorkspaces](widgets/GlazewmWorkspaces/GlazewmWorkspaces.qml) and [GlazeWmControl](widgets/GlazeWmControl/GlazeWmControl.qml) bind YASB’s native `GlazewmWorkspaceList`, `GlazewmTiling` and `GlazewmBindingModes` services to a configurable WebSocket URI (`ws://localhost:6123` by default), supporting GlazeWM v3 and GlazeWM v3-compatible IPC servers. On-demand window and server commands (`toggle-floating`, `toggle-fullscreen`, `toggle-minimized`, `set-tiling`, `wm-toggle-pause`, `wm-reload-config`, `wm-redraw`) and live paused/focused state queries execute via [glazewm_ipc.ps1](widgets/BrutShell/glazewm_ipc.ps1) over `.NET ClientWebSocket` without requiring `glazewm.exe`.

## Adding a widget

1. Follow [Battery.qml](widgets/Battery/Battery.qml) for a bar widget. Bind the YASB service there and expose options through `settings`. [StatusChip](widgets/BrutKit/StatusChip.qml) handles the label and popup.
2. Register the widget in `Model.options`, even if its value is `{}`. [WidgetsPage](widgets/BrutShell/WidgetsPage.qml) builds the catalog from those keys. Add the label, description and option names in `labels`, `widgetMeta` and `optionMeta`.
3. Give reusable content its own component. For example, [ForecastPanel](widgets/Weather/ForecastPanel.qml) takes a forecast from either the bar or the dashboard. Each caller controls its own window and placement.
4. Run the [development tests](README.md#development). Check two bars with different settings, both orientations and both palettes. The smoke tests simulate YASB services. Native focus, clipboard delivery and UAC need a Windows session.
