<div align="center">

# Yasbrutalist

**A modular neo-brutalist desktop shell for [YASB 3](https://github.com/amnweb/yasb) on Windows 11.**

Build a different bar for each monitor, put widgets on your wallpaper, and configure everything in Shell Settings.

[**Latest release**](https://github.com/Dadangdut33/yasbrutalist/releases/latest) · [Download ZIP](https://github.com/Dadangdut33/yasbrutalist/releases/latest/download/yasbrutalist.zip) · [Installation guide](#install) · [Architecture](ARCHITECTURE.md) · [Contributing](CONTRIBUTING.md)

[![YASB 3](https://img.shields.io/badge/YASB-3.0-FFD24A?style=for-the-badge&labelColor=15110E)](https://docs.yasb.dev/preview/configuration)
[![Windows 11](https://img.shields.io/badge/Windows-11-8FBBFF?style=for-the-badge&labelColor=15110E)](#install)
[![Release](https://img.shields.io/github/v/release/Dadangdut33/yasbrutalist?style=for-the-badge&color=B4EA9F&labelColor=15110E)](https://github.com/Dadangdut33/yasbrutalist/releases)
[![Ko-fi](https://img.shields.io/badge/Support-Ko--fi-FF9D8C?style=for-the-badge&labelColor=15110E)](https://ko-fi.com/dadangdut33)

<br />

<img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/top-bar-hero.png" alt="Yasbrutalist Neo-Brutalist Top Bar" width="96%" />

<br />
<br />

<img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/settings-paper.png" alt="Yasbrutalist Shell Settings — Paper theme" width="88%" />

</div>

---

## Quick Jump

- [Showcase](#showcase) — screenshots of the desktop, dashboard, settings, and widgets
- [What's Inside](#whats-inside) — overview of features and [optional integrations](#optional-integrations)
- [Install](#install) — `yasbc addons`, GUI Manager, `uvx` / `pipx`, CLI, and manual ZIP
- [Update](#update-existing-installation) & [Uninstall](#uninstall) — updating, backups, and restoring your previous shell
- [Development](#development) — dev helpers, tests, and packaging
- [Credits & Support](#credits--support) — attribution and links

---

## Showcase

<p align="center">
  <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/desktop-full.png" alt="Yasbrutalist Full Desktop — Top bar, desktop widgets, dashboard and dock" width="96%" /><br />
  <sub><b>Full Desktop</b> — Modular top bar, desktop widgets (Clock, Pomodoro, Weather Graph, Music + Synced Lyrics, Audio Visualizer, Polaroid Collage), Dashboard &amp; Dock</sub>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/bar-styles.png" alt="The same widgets in Island groups, Separated chips, a Connected strip and a desktop Frame" width="96%" /><br />
  <sub><b>Bar styles</b> — Choose Island, Separated, Connected or Frame for each bar.</sub>
</p>

<table>
  <tr>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/dashboard.png" alt="Dashboard Overview" /><br />
      <sub><b>Dashboard</b> — Rearrangeable tabs (Overview, Media, Performance, Weather, Screen time, Network &amp; Files) + auto-collapsing quick shortcuts</sub>
    </td>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/screen-time.png" alt="Screen Time & App Activity" /><br />
      <sub><b>Screen Time</b> — Daily limits, 7/30-day trends, per-app usage breakdown &amp; daily app timers</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/file-shelf.png" alt="File Shelf Grouped View" /><br />
      <sub><b>File Shelf</b> — Watched folders (Downloads, Screenshots &amp; custom) with auto subfolder tags, Recent &amp; Grouped views</sub>
    </td>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/launcher-files.png" alt="App & Everything 1.5a File Launcher" /><br />
      <sub><b>Launcher &amp; Everything Search</b> — Instant apps, Everything 1.4/1.5a files (<code>/</code>), windows (<code>w</code>), settings (<code>@</code>), commands (<code>&gt;</code>) &amp; calc (<code>=</code>)</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/system-monitor-studio.png" alt="System Monitor Multi-GPU & Icon Studio" /><br />
      <sub><b>System Monitor Studio</b> — Custom metric icons &amp; independent per-GPU labels, styles and colors</sub>
    </td>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/matugen-studio.png" alt="Matugen Wallpaper Palette Studio" /><br />
      <sub><b>Matugen Palette Studio</b> — Live wallpaper color extraction with Smart mode, schemes &amp; copyable palette swatches</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/network-history.png" alt="Network Usage History" /><br />
      <sub><b>Network History</b> — Adapter totals, hourly/daily/monthly charts, peak speeds &amp; configurable or unlimited retention</sub>
    </td>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/gallery-canvas.png" alt="Gallery Canvas Editor" /><br />
      <sub><b>Gallery Canvas Editor</b> — Freeform overlapping &amp; rotatable photo frames with layer ordering and per-image random timing</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/clipboard-plus.png" alt="Clipboard+ Workspace" /><br />
      <sub><b>Clipboard+</b> — Categorized history, pinned sidebar, ToDo, sticky notes &amp; emoji picker</sub>
    </td>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/bar-menu-studio.png" alt="Bar Menu Studio" /><br />
      <sub><b>Bar Menu Studio</b> — Live clickable builder with custom commands &amp; URLs</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/dashboard-perf.png" alt="Dashboard Multi-Drive Performance" /><br />
      <sub><b>Performance</b> — Customizable metrics &amp; multi-drive storage</sub>
    </td>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/windhawk-styler.png" alt="Windhawk Windows 11 Taskbar Styler" /><br />
      <sub><b>Dock &amp; Windhawk Styler</b> — Built-in dock or native Win11 taskbar theme generator</sub>
    </td>
  </tr>
</table>

<p align="center">
  <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/control-center.png" alt="Control Center" width="31%" />
  <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/weather.png" alt="Weather Hourly Graph" width="31%" />
  <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/toasts.png" alt="Notification Toasts" width="31%" />
</p>

<details>
<summary><b>Bar widgets and window managers</b></summary>
<br />
<table>
  <tr>
    <td width="33%" align="center" valign="top">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/keyboard-input.png" alt="Keyboard input popup" /><br />
      <sub><b>Keyboard input</b> — Switch the active window’s keyboard layout.</sub>
    </td>
    <td width="33%" align="center" valign="top">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/privacy.png" alt="Privacy popup" /><br />
      <sub><b>Privacy</b> — See which apps use the microphone, camera or screen.</sub>
    </td>
    <td width="33%" align="center" valign="top">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/pomodoro.png" alt="Pomodoro popup" /><br />
      <sub><b>Pomodoro</b> — Start a focus session or take a timed break.</sub>
    </td>
  </tr>
  <tr>
    <td width="33%" align="center" valign="top">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/calendar.png" alt="Calendar popup" /><br />
      <sub><b>Calendar</b> — Select a day to see events or add a reminder.</sub>
    </td>
    <td width="33%" align="center" valign="top">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/komorebi.png" alt="Komorebi popup" /><br />
      <sub><b>Komorebi</b> — Change the workspace layout and manage tiling.</sub>
    </td>
    <td width="33%" align="center" valign="top">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/glazewm.png" alt="GlazeWM v3 popup" /><br />
      <sub><b>GlazeWM v3</b> — Switch workspaces and control the focused window.</sub>
    </td>
  </tr>
</table>
</details>

<details>
<summary><b>More previews</b> — App timers, bar customization, launcher and forecast</summary>
<br />
<table>
  <tr>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/screen-time-timer.png" alt="Set App Timer Wheel Picker" /><br />
      <sub><b>Daily App Timers</b> — Scrollable hour &amp; minute wheel picker with midnight reset</sub>
    </td>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/settings-night.png" alt="Bar Widgets in Night theme" /><br />
      <sub><b>Bar Widgets</b> — Drag-and-drop sections, grouping &amp; per-bar colors</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/launcher.png" alt="Launcher Apps View" /><br />
      <sub><b>Launcher</b> — Instant in-memory app search &amp; customizable quick footer</sub>
    </td>
    <td width="50%" align="center">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/weather-detailed.png" alt="Detailed Weather Forecast" /><br />
      <sub><b>Detailed Forecast</b> — Atmospheric grid &amp; collapsible 7-day breakdown</sub>
    </td>
  </tr>
</table>
</details>

---

## What's Inside

- Customizable **Bars & Frames** with multi-monitor targeting, customizeable shapes, and more.
- 35+ **Modular Widgets** with independent settings and colors, including dedicated **MotionWM**, **Komorebi** and **GlazeWM v3** workspaces & control popups, and more.
- **Built in Launcher** with in-memory app indexing, and optional direct **Everything 1.4 & 1.5a** IPC integration
- Screen time & Network Traffic tracker
- Built-in **Dock** or optional **Windhawk Windows 11 Taskbar Styler** integration.
- **Settings → Control center** brings the bar panel and Quick Control together. Share custom commands and choose whether Screenshot opens Snipping Tool, saves a bar image, or runs a command. Each panel keeps its own layout.
- **Appearance → Themes** sets the light and dark palettes for the Theme toggle. The Palette tile offers direct access to all themes.
- **OSD** positions can be set separately for volume, brightness, media, Do Not Disturb and lock keys. Choose an event under **Settings → OSD → Placement & Style**, then pick a spot on the monitor.
- Dynamic **Themes, Wallpapers & Triggers** with live wallpaper theming, transitions, and automated wallpaper rotation. Under **Appearance → Motion**, preview theme transitions, set their duration or pick a random effect per display from your selection. The wallpaper chooser presents 48 results per page. Use Page Up and Page Down to browse, or search the whole library.
- **Shell Layer** keeps a small preview of each display’s last wallpaper on your PC. It shows the preview on startup while the original loads. Turn this off under **Wallpapers → Cache startup previews**.
- **Matugen** updates colors in the background by default. For synchronized transitions, enable **Wait for Matugen** in **Appearance → Matugen** or during Workspace setup. The wallpaper can wait up to three seconds. Matugen settings also show palette cache usage and let you change the limit or clear the cache. Use **Generate now** after replacing an image at the same path.

### Hardware readings and processes

**Settings → External Integrations → System monitor** lets you check live readings, select a local sensor provider or turn WMI readings off. Automatic tries LibreHardwareMonitor first and falls back to OpenHardwareMonitor. Apply changes to use the selection across all bars.

In **Settings → Bar widgets**, open **System monitor**, **CPU**, **GPU**, **Memory** or **Storage** and enable temperature or power for the device you want. These readings sit alongside usage on the bar and are off by default. **Value only** hides both the icon and the heading on an individual meter. The maximum sets the scale for graphs and rings. The numeric label still shows the actual reading.

- GPU readings come from YASB for each selected adapter.
- CPU package, RAM and storage readings require a running LibreHardwareMonitor or OpenHardwareMonitor instance that publishes WMI sensors. For multiple memory modules or drives the highest available reading is shown. Missing readings show **N/A**. The shell does not install drivers.
- Open **System monitor → Processes** to sort, group or search the live list. CPU usage appears after two samples. Select a group to see the individual processes. Ending a task requires confirmation and can discard unsaved work. Process samples stay in memory on your PC and are cleared when you leave the tab or close the popup.

---

## External Integrations Highlight

<table>
  <tr>
    <td width="42%" align="center" valign="middle">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/motionwm.png" alt="MotionWM control popup with 10-layout picker and Overview" /><br />
      <sub><b>MotionWM Control</b> — Live layout picker &amp; Overview</sub>
    </td>
    <td width="58%" valign="top">
      <h3><a href="https://github.com/braces157/MotionWM">MotionWM</a> support</h3>
      <ul>
        <li><b>Workspaces &amp; live layout icon</b> — Per-monitor workspaces and a bar icon that reflects your focused tiling profile in real time.</li>
        <li><b>Visual 10-layout picker, style switcher &amp; Overview</b> — Switch between Columns, Rows, Grid, Stacks, Dwindle, Scrolling and Monocle, toggle between <b>Niri</b> and <b>Hyprland</b> style modes in one click, or open workspace <b>Overview</b> straight from the popup.</li>
        <li><b>Searchable keybinds cheat sheet</b> — Add <b>MotionWM keybinds</b> to read shortcuts directly from your <code>config.toml</code>.</li>
        <li><b>Optional Hotzone actions</b> — Under <b>Settings → Hotzones → Integrations</b>, bind any screen edge, corner or free zone to Overview, layout cycling, floating/fullscreen or window switching. Stays completely out of the way if MotionWM isn’t installed.</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="42%" align="center" valign="middle">
      <img src="https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/komorebi.png" alt="Komorebi control popup with 9-layout picker and tiling controls" /><br />
      <sub><b>Komorebi Control</b> — 9-layout picker, daemon controls &amp; <code>whkdrc</code> viewer</sub>
    </td>
    <td width="58%" valign="top">
      <h3><a href="https://github.com/LGUG2Z/komorebi">Komorebi</a> support</h3>
      <ul>
        <li><b>Per-monitor workspaces &amp; live layout icon</b> — Backed by YASB’s native <code>KomorebiWorkspacesModel</code> with optional window app icons, scroll switching, float-override badges, and a live bar icon (middle-click toggles Monocle).</li>
        <li><b>Visual 9-layout picker &amp; window actions</b> — Switch between BSP, V-Stack, R-Main, H-Stack, Ultrawide, Columns, Rows, Grid and Scroll, or trigger Monocle, Tiling, Flip H/V and Retile from the popup.</li>
        <li><b>Daemon controls &amp; <code>whkdrc</code> keybinds</b> — Start, stop, reload or pause Komorebi (with <code>--whkd</code>, <code>--masir</code>, <code>--bar</code> options) and browse your configured <code>whkdrc</code> hotkeys inline.</li>
      </ul>
    </td>
  </tr>
</table>

### All optional integrations

| Integration | How to use it |
| --- | --- |
| [MotionWM](https://github.com/braces157/MotionWM) | Add **MotionWM workspaces**, **MotionWM control** and **MotionWM keybinds** from **Settings → Bar widgets**. In MotionWM’s `[bar_compat]` section, add the full path to `yasb.exe` to `trusted_clients` and restart MotionWM. The control shows the [focused layout](https://github.com/braces157/MotionWM/blob/main/docs/tiling-profiles.md) and lets you switch between Niri and Hyprland style modes. |
| [Komorebi](https://github.com/LGUG2Z/komorebi) | Add **Komorebi workspaces** and **Komorebi control** from **Settings → Bar widgets**. Uses YASB’s native `KomorebiWorkspacesModel` and `komorebic` commands for per-monitor workspaces, 9-layout switching, daemon start/stop/reload, and a collapsible `whkdrc` hotkeys viewer. |
| GlazeWM v3 workspaces & control | Add **GlazeWM workspaces** and **GlazeWM control** from **Settings → Bar widgets**. Connects to GlazeWM v3 or any GlazeWM v3-compatible WebSocket IPC server (default `ws://localhost:6123`, configurable per bar in **IPC WebSocket URI**). |
| Calendar & Reminders | Add a one-time or repeating event and choose when to be reminded. **Settings → Calendar** lets you edit local events and subscribe to a local `.ics` file or an HTTPS or Webcal subscription. |
| OBS Recording | Enable the WebSocket server in OBS Studio. The widget connects to localhost on port 4455 by default. Set the `OBS_PASSWORD` environment variable before starting YASB if authentication is enabled. |
| Lyrics Integration | Enable lyrics per bar, desktop tile or dashboard. Searches for lyrics using the enabled providers in settings. |

### Customize App Sync colors

In **Settings → Appearance → App Sync**, open an app’s **Settings** and choose an export variable. Select a palette color to follow theme changes, or click the swatch to pin a fixed color. For example, mapping Spicetify’s `accent` to `pink` changes its buttons and selected rows while leaving other apps unchanged. **Reset** restores the selected variable. **Reset all** clears overrides for that app. Export immediately to try the draft and apply your shell settings to keep it for future exports.

### Apply the Spotify theme with Spicetify

In **Settings → Appearance → App Sync**, select **Spicetify (Spotify)** and export the theme. Then run both commands in PowerShell.

```powershell
spicetify config current_theme Yasbrutalist
spicetify apply
```

---

## Install

Start with **Windows 11** and [YASB 3](https://github.com/amnweb/yasb/releases).

### Install with `yasbc addons` (Recommended)

**Already using Yasbrutalist?** Open **Shell Settings → Backups → Migrate to yasbc**. The migration backs up your installation, installs the published addon, restores your applied settings and restarts YASB. Local edits to the shell code stay in the backup.

For a fresh install, use YASB 3’s [addon manager](https://docs.yasb.dev/preview/addons). It replaces the active config folder and saves a ZIP in `~/.config/yasb-backups`.

```powershell
# First install (or replace current config)
yasbc addons install https://github.com/Dadangdut33/yasbrutalist

# Update an installed copy
yasbc addons update dadangdut33.yasbrutalist
```

Choose an alternative method below if you prefer the GUI Manager or CLI. Replace `v0.3.0` with the tag from the [latest release](https://github.com/Dadangdut33/yasbrutalist/releases/latest) or [any other release](https://github.com/Dadangdut33/yasbrutalist/releases).

### Install with Yasbrutalist GUI manager

From [GitHub Releases](https://github.com/Dadangdut33/yasbrutalist/releases).

| Download | What it is |
| --- | --- |
| `yasbrutalist-vX.Y.Z-setup.exe` | Installer for your Windows account. |
| `yasbrutalist-vX.Y.Z-portable.zip` | Portable version, can be extracted anywhere. |

This GUI manager is a simple wrapper around the CLI commands. It can install, update, backup and restore the shell, and open the Shell Settings.

### Install with uvx

Run the installer once with [uv](https://docs.astral.sh/uv/) and Git.

```powershell
uvx --from "git+https://github.com/Dadangdut33/yasbrutalist.git@v0.1.0" yasbrutalist install --reload
```

### Install with pipx

Run the installer once with [pipx](https://pipx.pypa.io/) and Git.

```powershell
pipx run --spec "git+https://github.com/Dadangdut33/yasbrutalist.git@v0.1.0" yasbrutalist install --reload
```

### GUI Manager and CLI commands

The release also include a prebuilt `yasbrutalist.exe` beside the GUI..

If you prefer to not use a prebuilt executable, install the `gui` extra or run the GUI from a checkout with `uv run --no-project --with PyQt6 --with PyYAML python -m yasbrutalist gui`.

```powershell
yasbrutalist gui                   # Open or focus the manager
yasbrutalist status                # Local installation and backup status
yasbrutalist diagnose --json       # Machine-readable health and file report
yasbrutalist apply --dry-run       # Preview the bundled shell
yasbrutalist check                 # Compare installed files and GitHub versions
yasbrutalist update --latest       # Download and verify a newer stable shell
yasbrutalist self-update           # Update the Windows manager or get a portable copy
yasbrutalist backup
yasbrutalist backups
yasbrutalist restore --latest
yasbrutalist start
yasbrutalist reload
yasbrutalist stop                  # Request a clean shutdown
yasbrutalist restart               # Wait for exit and verify bar startup
yasbrutalist kill                  # Confirm forced exit if YASB is stuck
```

### Manual ZIP install

1. Open the [latest release](https://github.com/Dadangdut33/yasbrutalist/releases/latest) or [choose a version](https://github.com/Dadangdut33/yasbrutalist/releases). Download `yasbrutalist.zip` and `SHA256SUMS.txt` from that same release.
2. (OPTIONAL), Compare `Get-FileHash .\yasbrutalist.zip -Algorithm SHA256` with the checksum for `yasbrutalist.zip`. Extract the ZIP outside your YASB folder.
3. **First install** — Copy the extracted contents into the yasb config folder and start YASB.
4. **Existing Yasbrutalist install** — Replace the existing files with the extracted contents.

We also provide a PowerShell helper script to update the shell and reload YASB. Run it with `-WhatIf` first to preview the changes.

```powershell
.\Update-Shell.ps1 -WhatIf
.\Update-Shell.ps1 -Reload
```

---

## Update Existing Installation

### Using yasbc addons

**Shell Settings → Updates** shows release notes before installing. For stable addon installs, confirming here also answers the yasbc prompt. The updater backs up the config, restarts YASB and checks the installed version.

Nightly downloads the selected commit from the nightly branch. Stable installations without a registered addon use the release ZIP. Both ZIP paths stage the files and make a backup before stopping YASB. The updater then copies the shell files, keeps your config.yaml and starts YASB again. Check **Settings → Backups** for the result.

### Recover your settings

Open **Shell Settings → Backups**. Applying changes saves a separate copy at `%LOCALAPPDATA%\YASB\data\dadangdut33.yasbrutalist\BrutShell\settings.yaml`. If an update replaces your layout with the starter config, the changelog window offers to restore that copy automatically after 30 seconds. Choose **Restore now** to skip the wait or **Cancel restore** to keep the starter layout. You can still choose **Restore saved settings** in Backups later.

If you installed before this copy existed, find the ZIP or folder from before the change and choose **Settings only**. The newest snapshot may already contain the starter layout. **Files only** keeps your current settings. **Full restore** also restores the snapshot’s configuration. Both file restores take a safety backup first and leave extra files in place.

### In App / Shell Settings

For the latest stable version, open **Shell Settings → Updates → Stable releases**, check GitHub, review the changes and install.

### GUI Manager

If you installed with the GUI manager, open it and click **Check for updates**. If a newer version is available, click **Update**.

### Yasbrutalist CLI

If you installed with the CLI, run `yasbrutalist check` to see if a newer version is available. If so, run `yasbrutalist update --latest --reload`.

### Uvx / Pipx

To switch versions with **uvx** or **pipx**, use the same install command above with the desired tag and replace `install` with `update`. The updater backs up replaced files and keeps `config.yaml`.

```powershell
uvx --from "git+https://github.com/Dadangdut33/yasbrutalist.git@v0.1.0" yasbrutalist update --reload
```

## Uninstall

To switch back to your old shell, restore its snapshot in **Backups** first. Uninstall the manager from Windows Settings, or delete the portable folder. Your YASB configuration and backups are kept.

## Development

Planning a pull request? Start with the [contributing guide](CONTRIBUTING.md) for our `nightly` / `master` branch workflow, folder layout, QML/PowerShell best practices, and testing checklist.

The [architecture guide](ARCHITECTURE.md) follows a settings change from the editor to the bar, explains [how Clipboard+ stores history](ARCHITECTURE.md#how-clipboard-works) and [when shortcuts need UAC](ARCHITECTURE.md#how-shortcuts-and-uac-work), and shows [where to add a widget](ARCHITECTURE.md#adding-a-widget).

### Development Setup

From the repository root, use the PowerShell helper to work with the active YASB installation.

```powershell
.\scripts\dev.ps1 status          # Show running processes and pending changes
.\scripts\dev.ps1 sync -WhatIf    # Preview the files to copy
.\scripts\dev.ps1 sync            # Copy changed shell files, keeping your config.yaml
.\scripts\dev.ps1 kill            # Request shutdown, then force exit if needed
.\scripts\dev.ps1 restart         # Wait for exit, start YASB and check bar responsiveness
.\scripts\dev.ps1 restart -Hard   # Allow only 2 seconds for graceful shutdown
.\scripts\dev.ps1 deploy          # Sync and restart in one step
```

If the bars disappear, run `status` to check the visible window count and UI response. Frame edges count as windows. Use `restart` to start a fresh process and wait up to 45 seconds for responsive bars. If it times out, check `yasb.log` in the folder printed by `status`.

Sync uses `yasbc -c` to locate the active folder. Every run compares SHA-256 hashes for the widgets, layouts, themes, manifest, changelog and funding file, even when the version stays the same. It lists new and modified files and saves replaced files in `yasb-backups` beside the destination folder. For the default installation, that is `%USERPROFILE%\.config\yasb-backups`.

Use `sync -Destination <folder>` to stage a copy. A fresh folder gets the starter config. **`sync -IncludeConfig` replaces an existing Yasbrutalist config with the checkout's config.yaml**, including your bar and desktop settings.

Run tests from the repository root on Windows with YASB 3 installed:

```powershell
# Model & config generator tests
node tests/model.cjs
.\tests\dev.ps1
.\tests\shortcuts.ps1

# CLI install / replace / update / rollback tests
uv run --no-project --with PyQt6 --with PyYAML python -m unittest tests/test_cli.py tests/test_release.py tests/test_manager.py -v

# Offscreen QML smoke test (Paper; set $env:SHELL_PALETTE = "night" for Night)
uv run --no-project --with pyside6-essentials --with pyyaml python tests/smoke.py

# Check wallpaper timing, palette reuse and timeout handling
uv run --no-project --with pyside6-essentials --with pyyaml python tests/smoke.py --matugen-sync

# Check fullscreen notification delivery across two virtual displays
uv run --no-project --with pyside6-essentials --with pyyaml python tests/smoke.py --dual-toasts
```

### Package & Release

Stage or package locally:

```powershell
.\Update-Shell.ps1 -Destination "$env:TEMP\yasbrutalist-stage"   # Stage a copy
.\Update-Shell.ps1 -Package                                      # Build dist/yasbrutalist.zip
.\scripts\build-manager.ps1                                     # Requires uv and Inno Setup 6.3+ on Windows x64
python tests/windows_bundle.py                                   # Check the portable package in a temporary folder
```

> The [settings modules](shell/BrutShell/model) share one [public API](shell/BrutShell/Model.js) for editing settings and generating `config.yaml`. Keep the first `# Yasbrutalist v1 ...` header comment paired with the generated bars.

---

### Publishing a release / Version bump

Run `.\scripts\dev.ps1 version` to see the current version. If it already matches the release, skip the bump.

```powershell
.\scripts\dev.ps1 version patch -WhatIf    # Preview the next patch
.\scripts\dev.ps1 version patch            # Or use minor, major, or an exact version
```

The helper updates the shell manifest, Python package and changelog together. It increments `manifest.json`’s integer `version` field (matching total published releases, which `yasbc addons` uses to detect updates) alongside `shellVersion`. Active development happens on the `nightly` branch (used by the shell’s **Nightly (Dev)** update channel), while `master` tracks stable releases. Each new entry starts with commit subjects since the previous tag, or an empty list if that tag is unavailable. Edit the new entry in `changelog.json` to describe what users can do. Keep the earlier entries for the in-app release history.

Preview the GitHub release body in `dist/RELEASE_NOTES.md` with `python scripts/release.py notes`. Run the tests above, commit your changes and push the release commit. Then tag that commit.

```powershell
git tag -a v0.1.0 -m "Yasbrutalist v0.1.0"
git push origin v0.1.0
```

The [release workflow](.github/workflows/release.yml) checks the tag against the manifest, runs the tests, and generates installation instructions and a changelog for that exact version. It tests the portable manager and installer, then publishes the setup EXE, portable ZIP, shell ZIPs, wheel, source distribution and checksums to GitHub Releases. A manual run on a branch produces downloadable artifacts without publishing a release.

---

## Credits & Support

- Based on **[amnweb's Neobrutal](https://github.com/amnweb/yasb-addons/tree/main/configs/amnweb/neobrutal/1)** config for YASB 3.
- Many early code reference taken from **[yasbelestia](https://github.com/AshbornXS/yasbelestia)** config for YASB 3.
- Calendar parsing and event storage adapted from [amnweb.agenda](https://github.com/amnweb/yasb-addons) under the [MIT license](widgets/Agenda/LICENSE).
- Inspired by **[Dux Shell (DMS)](https://github.com/duxlabs-dev/dux-shell)**
