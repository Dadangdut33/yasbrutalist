<div align="center">

# Yasbrutalist

**A modular neo-brutalist desktop shell for [YASB 3](https://github.com/amnweb/yasb) on Windows 11.**

Build a different bar for each monitor, put widgets on your wallpaper, and configure everything in Shell Settings.

[**Latest release**](https://github.com/Dadangdut33/yasbrutalist/releases/latest) · [Download ZIP](https://github.com/Dadangdut33/yasbrutalist/releases/latest/download/yasbrutalist.zip) · [Installation guide](#install) · [Architecture](ARCHITECTURE.md)

[![YASB 3](https://img.shields.io/badge/YASB-3.0-FFD24A?style=for-the-badge&labelColor=15110E)](https://docs.yasb.dev/preview/configuration)
[![Windows 11](https://img.shields.io/badge/Windows-11-8FBBFF?style=for-the-badge&labelColor=15110E)](#install)
[![Release](https://img.shields.io/github/v/release/Dadangdut33/yasbrutalist?style=for-the-badge&color=B4EA9F&labelColor=15110E)](https://github.com/Dadangdut33/yasbrutalist/releases)
[![Ko-fi](https://img.shields.io/badge/Support-Ko--fi-FF9D8C?style=for-the-badge&labelColor=15110E)](https://ko-fi.com/dadangdut33)

<br />

<img src="assets/screenshots/top-bar-hero.png" alt="Yasbrutalist Neo-Brutalist Top Bar" width="96%" />

<br />
<br />

<img src="assets/screenshots/settings-paper.png" alt="Yasbrutalist Shell Settings — Paper theme" width="88%" />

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
  <img src="assets/screenshots/desktop-full.png" alt="Yasbrutalist Full Desktop — Top bar, desktop widgets, dashboard and dock" width="96%" /><br />
  <sub><b>Full Desktop</b> — Modular top bar, desktop widgets (Clock, Pomodoro, Weather Graph, Music + Synced Lyrics, Audio Visualizer, Polaroid Collage), Dashboard &amp; Dock</sub>
</p>

<table>
  <tr>
    <td width="50%" align="center">
      <img src="assets/screenshots/dashboard.png" alt="Dashboard Overview" /><br />
      <sub><b>Dashboard</b> — Rearrangeable tabs (Overview, Media, Performance, Weather, Screen time, Network &amp; Files) + auto-collapsing quick shortcuts</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/screen-time.png" alt="Screen Time & App Activity" /><br />
      <sub><b>Screen Time</b> — Daily limits, 7/30-day trends, per-app usage breakdown &amp; daily app timers</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="assets/screenshots/file-shelf.png" alt="File Shelf Grouped View" /><br />
      <sub><b>File Shelf</b> — Watched folders (Downloads, Screenshots &amp; custom) with auto subfolder tags, Recent &amp; Grouped views</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/launcher-files.png" alt="App & Everything 1.5a File Launcher" /><br />
      <sub><b>Launcher &amp; Everything Search</b> — Instant apps, Everything 1.4/1.5a files (<code>/</code>), windows (<code>w</code>), settings (<code>@</code>), commands (<code>&gt;</code>) &amp; calc (<code>=</code>)</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="assets/screenshots/system-monitor-studio.png" alt="System Monitor Multi-GPU & Icon Studio" /><br />
      <sub><b>System Monitor Studio</b> — Custom metric icons &amp; independent per-GPU labels, styles and colors</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/matugen-studio.png" alt="Matugen Wallpaper Palette Studio" /><br />
      <sub><b>Matugen Palette Studio</b> — Live wallpaper color extraction with Smart mode, schemes &amp; copyable palette swatches</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="assets/screenshots/network-history.png" alt="Network Usage History" /><br />
      <sub><b>Network History</b> — Adapter totals, hourly/daily/monthly charts, peak speeds &amp; configurable or unlimited retention</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/gallery-canvas.png" alt="Gallery Canvas Editor" /><br />
      <sub><b>Gallery Canvas Editor</b> — Freeform overlapping &amp; rotatable photo frames with layer ordering and per-image random timing</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="assets/screenshots/clipboard-plus.png" alt="Clipboard+ Workspace" /><br />
      <sub><b>Clipboard+</b> — Categorized history, pinned sidebar, ToDo, sticky notes &amp; emoji picker</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/bar-menu-studio.png" alt="Bar Menu Studio" /><br />
      <sub><b>Bar Menu Studio</b> — Live clickable builder with custom commands &amp; URLs</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="assets/screenshots/dashboard-perf.png" alt="Dashboard Multi-Drive Performance" /><br />
      <sub><b>Performance</b> — Customizable metrics &amp; multi-drive storage</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/windhawk-styler.png" alt="Windhawk Windows 11 Taskbar Styler" /><br />
      <sub><b>Dock &amp; Windhawk Styler</b> — Built-in dock or native Win11 taskbar theme generator</sub>
    </td>
  </tr>
</table>

<p align="center">
  <img src="assets/screenshots/control-center.png" alt="Control Center" width="31%" />
  <img src="assets/screenshots/weather.png" alt="Weather Hourly Graph" width="31%" />
  <img src="assets/screenshots/toasts.png" alt="Notification Toasts" width="31%" />
</p>

<details>
<summary><b>Bar widgets and window managers</b></summary>
<br />
<table>
  <tr>
    <td width="33%" align="center" valign="top">
      <img src="assets/screenshots/keyboard-input.png" alt="Keyboard input popup" /><br />
      <sub><b>Keyboard input</b> — Switch the active window’s keyboard layout.</sub>
    </td>
    <td width="33%" align="center" valign="top">
      <img src="assets/screenshots/privacy.png" alt="Privacy popup" /><br />
      <sub><b>Privacy</b> — See which apps use the microphone, camera or screen.</sub>
    </td>
    <td width="33%" align="center" valign="top">
      <img src="assets/screenshots/pomodoro.png" alt="Pomodoro popup" /><br />
      <sub><b>Pomodoro</b> — Start a focus session or take a timed break.</sub>
    </td>
  </tr>
  <tr>
    <td width="33%" align="center" valign="top">
      <img src="assets/screenshots/calendar.png" alt="Calendar popup" /><br />
      <sub><b>Calendar</b> — Select a day to see events or add a reminder.</sub>
    </td>
    <td width="33%" align="center" valign="top">
      <img src="assets/screenshots/komorebi.png" alt="Komorebi popup" /><br />
      <sub><b>Komorebi</b> — Change the workspace layout and manage tiling.</sub>
    </td>
    <td width="33%" align="center" valign="top">
      <img src="assets/screenshots/glazewm.png" alt="GlazeWM v3 popup" /><br />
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
      <img src="assets/screenshots/screen-time-timer.png" alt="Set App Timer Wheel Picker" /><br />
      <sub><b>Daily App Timers</b> — Scrollable hour &amp; minute wheel picker with midnight reset</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/settings-night.png" alt="Bar Widgets in Night theme" /><br />
      <sub><b>Bar Widgets</b> — Drag-and-drop sections, grouping &amp; per-bar colors</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="assets/screenshots/launcher.png" alt="Launcher Apps View" /><br />
      <sub><b>Launcher</b> — Instant in-memory app search &amp; customizable quick footer</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/weather-detailed.png" alt="Detailed Weather Forecast" /><br />
      <sub><b>Detailed Forecast</b> — Atmospheric grid &amp; collapsible 7-day breakdown</sub>
    </td>
  </tr>
</table>
</details>

---

## What's Inside

- Customizable **Bars & Frames** with multi-monitor targeting and corner priority ordering.
- 35+ **Modular Widgets** with independent settings and colors, including **Komorebi** and **GlazeWM v3** workspaces & control popups, System monitor (custom icons & individual per-GPU labels, styles and colors), Battery, clickable Lock keys, Recording, Calendar, Reminders and File shelf.
- **App & Everything File Launcher** with in-memory app indexing, direct **Everything 1.4 & 1.5a** IPC integration, live connection diagnostics and automatic disk fallback.
- Turn on **Appearance → Colorful bar widgets** to use accents from the current palette. Individual color overrides still take priority.
- Open **Network traffic → History** or **Settings → Network** for adapter usage, transfer totals and peak speeds. The shell saves hourly totals and peaks while YASB runs. You can also limit recording to when the traffic widget is configured. The oldest records expire after 30 days or when the file reaches 256 KiB, or you can choose **Unlimited** retention. You can change both limits, check disk usage, pause recording or clear the file here.
- Add **Screen time** to any bar or open **Settings → Screen time** for a daily limit, active session, 7-day or 30-day history, optional per-app foreground usage breakdown and daily app timers. Windows lock and inactivity pause the timer. Screen time and network history are on by default (with optional **Unlimited** history). Choose either in **Welcome** or change them later on their settings pages.
- Add **File shelf** to a bar or open **Dashboard → Files** to browse recent files by folder and tag. Under **Settings → File shelf**, set separate limits for each folder’s total, files per subfolder and scan depth. Choose **No limit** for any of the three.
- Add **Keyboard input** under **Settings → Bar widgets** to switch the active window’s layout. Use **Language settings** in the popup to install more layouts in Windows.
- Customizable bar right-click menus.
- Built-in **Dock** or optional **Windhawk Windows 11 Taskbar Styler** integration.
- Choose **Settings → Desktop widgets → Dashboard** for a persistent dashboard. Pick its starting tab, drag the top grip to move it, and right-click to edit. Each dashboard has its own selected tab. Enable **Settings → Dashboard → Compact popup tabs** to expand only the active label in the popup.
- Ten **Desktop Widgets** with drag, resize, click-through lock (with optional clickable controls for Music, Pomodoro, Gallery and Collage) and snap grid. Music includes playback controls and optional lyrics. The visualizer can fade out when audio stops. Choose **Gallery → Draw canvas** to arrange up to 36 frames. Rotate each photo inside its frame and change **Frame index** to move it through the stack. Frame 1 is at the back. **Use layout** returns to the widget editor, where you can save or discard the changes.
- In **Gallery** and **Collage**, click a photo to change it even with **Auto change** off. **Random order** shuffles the photos. Use the **Auto change** slider (from **Off** up to **24h**) and choose **Fixed** or **Random per image** so each photo frame changes on its own randomized timer.
- Choose and rearrange dashboard tabs under **Settings → Dashboard** (or drag tabs directly inside the Dashboard popup), including **Screen time**, **Network** and **Files**, plus up to 8 quick shortcuts that automatically collapse into compact icon buttons when 4 or more are added. The Control Center and Dashboard can also open from hotzones, keyboard shortcuts or clicking the Clock widget.
- Clipboard integration with **Clipboard+** workspace, categorized history, pinned sidebar, ToDo list, sticky notes canvas, and searchable emoji chooser.
- On-screen display (OSD) and animated notification toasts. Choose slide, fade, zoom or instant popups under **Appearance → Motion**.
- Dynamic **Themes, Wallpapers & Triggers** with live wallpaper theming, transitions, and automated wallpaper rotation.

### Optional integrations

| Widget | How to use it |
| --- | --- |
| Komorebi workspaces & control | Add **Komorebi workspaces** and **Komorebi control** from **Settings → Bar widgets**. Uses YASB’s live `KomorebiWorkspacesModel` for per-monitor workspaces, optional app icons and layer badges, plus a visual 9-layout picker, Monocle/Tiling/Flip/Retile controls, Start/Stop/Reload (`--whkd`, `--masir`, `--bar`), and an optional `whkdrc` hotkeys viewer. |
| [MotionWM](https://github.com/braces157/MotionWM) | Add **MotionWM workspaces** and **MotionWM control** to the bar. In MotionWM’s `[bar_compat]` section, add the full path to `yasb.exe` to `trusted_clients` and restart MotionWM. The control shows the [focused layout](https://github.com/braces157/MotionWM/blob/main/docs/tiling-profiles.md). Open it to change layouts or toggle [Overview](https://github.com/braces157/MotionWM/blob/main/docs/workspace-controls.md#see-all-workspaces), which needs animations and the hybrid renderer. GlazeWM control also shows Overview when connected to MotionWM. If needed, set the widgets’ IPC address to `ws://127.0.0.1:6123`. |
| GlazeWM v3 workspaces & control | Add **GlazeWM workspaces** and **GlazeWM control** from **Settings → Bar widgets**. Connects to GlazeWM v3 or any GlazeWM v3-compatible WebSocket IPC server (default `ws://localhost:6123`, configurable per bar in **IPC WebSocket URI**). Shows workspaces, live Horizontal/Vertical split orientation and active binding mode pills, with a popup for split switching, workspace jumps, Float/Fullscreen/Minimize/Force Tiling, Pause/Resume, Reload Config and Redraw. |
| Calendar & Reminders | Add a one-time or repeating event and choose when to be reminded. **Settings → Calendar** lets you edit local events and subscribe to a local `.ics` file or an HTTPS or Webcal subscription. Subscriptions are read-only and refresh every 30 minutes. |
| Recording | Enable the WebSocket server in OBS Studio. The widget connects to localhost on port 4455 by default. Set the `OBS_PASSWORD` environment variable before starting YASB if authentication is enabled. |
| Privacy | Shows live Windows microphone and camera sessions, plus reported location and screen sharing activity. A five-second badge marks images copied by ShareX or Snipping Tool and new images in standard screenshot folders or File Shelf’s Screenshots folder. Tools that bypass these sources may be missed. |
| Music & Media player | Enable lyrics per bar, desktop tile or dashboard. **Settings → Lyrics** sets the preferred player, lyrics source and providers. Leave both app fields empty to follow Windows playback. The music note in the player overrides those choices for the session. The clock beside a synced line adjusts timing for that song. Online lookup sends track metadata to the enabled providers. Local LRC files also work offline. Reopen search to compare the last results for a track. The eight most recent searches stay in memory until the shell restarts. |

Under **Settings → Hotzones**, assign a MotionWM command to an edge, corner or free zone. Each visit runs it once, even if you click after hovering. Hotzones work without a bar widget and stay inactive while disconnected. Jump to window and app switching need a build newer than the MotionWM 0.2.7 release.

---

## Install

Start with **Windows 11** and [YASB 3](https://github.com/amnweb/yasb/releases).

### Install with `yasbc addons` (Recommended)

Install directly from this GitHub repository using YASB 3’s built-in addon manager (backs up automatically to `~/.config/yasb-backups`):

```powershell
# First install (or replace current config)
yasbc addons install https://github.com/Dadangdut33/yasbrutalist --force

# Update an installed copy
yasbc addons update dadangdut33.yasbrutalist
```

Choose an alternative method below if you prefer the GUI Manager or CLI. Replace `v0.3.0` with the tag from the [latest release](https://github.com/Dadangdut33/yasbrutalist/releases/latest) or [any other release](https://github.com/Dadangdut33/yasbrutalist/releases).

### GUI Manager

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

### Manager and CLI commands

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

For the latest stable version, open **Shell Settings → Updates → Stable releases**, check GitHub, review the changes and install. Choose **Reload YASB now** when ready.

To switch versions with **uvx** or **pipx**, use the same install command above with the desired tag and replace `install` with `update`. The updater backs up replaced files and keeps `config.yaml`.

```powershell
uvx --from "git+https://github.com/Dadangdut33/yasbrutalist.git@v0.1.0" yasbrutalist update --reload
```

## Uninstall

To switch back to your old shell, restore its snapshot in **Backups** first. Uninstall the manager from Windows Settings, or delete the portable folder. Your YASB configuration and backups are kept.

## Development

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

> `widgets/BrutShell/Model.js` owns editable settings and generates `config.yaml`. Keep the first `# Yasbrutalist v1 ...` header comment paired with the generated bars.

---

### Publishing a release / Version bump

Run `.\scripts\dev.ps1 version` to see the current version. If it already matches the release, skip the bump.

```powershell
.\scripts\dev.ps1 version patch -WhatIf    # Preview the next patch
.\scripts\dev.ps1 version patch            # Or use minor, major, or an exact version
```

The helper updates the shell manifest, Python package and changelog together. It keeps the YASB format version at `1`. Each new entry starts with commit subjects since the previous tag, or an empty list if that tag is unavailable. Edit the new entry in `changelog.json` to describe what users can do. Keep the earlier entries for the in-app release history.

Preview the GitHub release body in `dist/RELEASE_NOTES.md` with `python scripts/release.py notes`. Run the tests above, commit your changes and push the release commit. Then tag that commit.

```powershell
git tag -a v0.1.0 -m "Yasbrutalist v0.1.0"
git push origin v0.1.0
```

The [release workflow](.github/workflows/release.yml) checks the tag against the manifest, runs the tests, and generates installation instructions and a changelog for that exact version. It tests the portable manager and installer, then publishes the setup EXE, portable ZIP, shell ZIPs, wheel, source distribution and checksums to GitHub Releases. A manual run on a branch produces downloadable artifacts without publishing a release.

---

## Credits & Support

- Based on **[amnweb's Neobrutal](https://github.com/amnweb/yasb-addons/tree/main/configs/amnweb/neobrutal/1)** config for YASB 3.
- Calendar parsing and event storage adapted from [amnweb.agenda](https://github.com/amnweb/yasb-addons) under the [MIT license](widgets/Agenda/LICENSE).
- Inspired by **[Dux Shell (DMS)](https://github.com/duxlabs-dev/dux-shell)**
