<div align="center">

# Yasbrutalist

**A modular neo-brutalist desktop shell for [YASB 3](https://github.com/amnweb/yasb) on Windows 11.**

Hard ink outlines, offset slab shadows, multi-bar layouts, interactive desktop widgets, Control Center, Dashboard, Clipboard+, custom OSD & notification toasts, wallpapers, Matugen palettes, and an integrated settings app.

[![YASB 3](https://img.shields.io/badge/YASB-3.0-FFD24A?style=for-the-badge&labelColor=15110E)](https://docs.yasb.dev/preview/configuration)
[![Windows 11](https://img.shields.io/badge/Windows-11-8FBBFF?style=for-the-badge&labelColor=15110E)](#install)
[![Release](https://img.shields.io/github/v/release/Dadangdut33/yasbrutalist?style=for-the-badge&color=B4EA9F&labelColor=15110E)](https://github.com/Dadangdut33/yasbrutalist/releases)
[![Ko-fi](https://img.shields.io/badge/Support-Ko--fi-FF9D8C?style=for-the-badge&labelColor=15110E)](https://ko-fi.com/dadangdut33)

<br />

<img src="assets/screenshots/settings-paper.png" alt="Yasbrutalist Shell Settings — Paper theme" width="88%" />

</div>

---

## Showcase

<table>
  <tr>
    <td width="50%" align="center">
      <img src="assets/screenshots/dashboard.png" alt="Dashboard Overview" /><br />
      <sub><b>Dashboard</b> — Overview, Media, Performance & Weather</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/dashboard-perf.png" alt="Dashboard Multi-Drive Performance" /><br />
      <sub><b>Performance</b> — Customizable metrics & multi-drive storage</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="assets/screenshots/clipboard-plus.png" alt="Clipboard+ Workspace" /><br />
      <sub><b>Clipboard+</b> — Categorized history, pinned sidebar, ToDo, sticky notes & emoji picker</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/launcher.png" alt="App & Everything Launcher" /><br />
      <sub><b>Launcher</b> — Apps, Everything files (<code>/</code>), windows (<code>w</code>), settings (<code>@</code>), calc (<code>=</code>)</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="assets/screenshots/bar-menu-studio.png" alt="Bar Menu Studio" /><br />
      <sub><b>Bar Menu Studio</b> — Live clickable builder with custom commands & URLs</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/windhawk-styler.png" alt="Windhawk Windows 11 Taskbar Styler" /><br />
      <sub><b>Dock & Windhawk Styler</b> — Built-in dock or native Win11 taskbar theme generator</sub>
    </td>
  </tr>
</table>

<p align="center">
  <img src="assets/screenshots/control-center.png" alt="Control Center" width="31%" />
  <img src="assets/screenshots/weather.png" alt="Weather Hourly Graph" width="31%" />
  <img src="assets/screenshots/toasts.png" alt="Notification Toasts" width="31%" />
</p>

<details>
<summary><b>More previews</b> — Dark Bar Widgets & Collapsible 7-Day Weather</summary>
<br />
<table>
  <tr>
    <td width="62%" align="center">
      <img src="assets/screenshots/settings-night.png" alt="Bar Widgets in Night theme" /><br />
      <sub><b>Bar Widgets</b> — Drag-and-drop sections, grouping & per-bar colors</sub>
    </td>
    <td width="38%" align="center">
      <img src="assets/screenshots/weather-detailed.png" alt="Detailed Weather Forecast" /><br />
      <sub><b>Detailed Forecast</b> — Atmospheric grid & collapsible 7-day breakdown</sub>
    </td>
  </tr>
</table>
</details>

---

## What's Inside

| Area | Highlights |
| --- | --- |
| **Bars & Frames** | Multiple bars on any edge (`top`, `bottom`, `left`, `right`), multi-monitor targeting (`**`, `primary`, or per display), corner priority ordering, **Island / Separated / Connected / Frame** styles with joined inward corners, 24–128 px thickness, custom spacing, padding & border colors. |
| **30+ Modular Widgets** | Per-bar independent settings & colors: **Workspaces**, **Active Window**, **Media**, **Audio Visualizer** (eight styles, adjustable band count and auto stretch), **System Monitor** (CPU, RAM, multi-GPU, VRAM, multi-drive + live Processes tab), **Weather** (draggable hourly temp curve + collapsible 7-day forecast), **Clock**, **Volume + Brightness**, **Privacy Indicator**, **Network Traffic**, **Pomodoro**, **Power Plan**, **Recycle Bin**, **Clipboard / Clipboard+**, **Notes**, **Tasks**, **Wallpaper Chooser**, **Control Center**, **Dashboard**, **Launcher**, **Divider**. |
| **Bar Menu Studio** | Live 2-column customizer for the bar right-click menu — toggle built-ins, reorder, rename labels/icons, add section headers/dividers, or add custom commands, apps, URLs and `ms-settings:` shortcuts. |
| **Dock or Windhawk** | Use the built-in neo-brutalist **Dock** (launcher button, per-icon magnification, live DWM window previews with `CPU · RAM · GPU` stats, optional native taskbar hiding) — **or** keep Windows 11's native taskbar and copy our generated **Windhawk Windows 11 Taskbar Styler** JSON (`Floating`, `Pill`, `Full Strip`, `Acrylic`, optional Tray/Widgets/Search). |
| **Desktop Widgets** | Direct on-desktop drag, resize, right-click edit, click-through lock, and auto-showing snap grid (`1×1` to `160 px`) for **Clock**, **Date**, **Note**, **Weather**, **Audio Visualizer**, **Pomodoro**, **Gallery**, and **Collage Book** (6 layouts including Scrapbook Polaroids, folder slideshows & transitions). |
| **Control Center & Dashboard** | Single-view **Control Center** with Power drawer, inline tile reordering/resizing (`S/M/W`), audio device switching, palette chooser, weather & media. Edge-aware **Dashboard** with customizable quick buttons, Overview, Media, customizable multi-drive Performance, and Weather tabs. |
| **Clipboard+** | Full-screen workspace with categorized history (images, colors, links, code, files, text), compact sidebar pinned cards, ToDo list, freeform sticky-notes canvas, searchable **Emoji Chooser**, DWM blur/acrylic/mica backdrop, and configurable keyboard `Tab` flow. |
| **OSD & Notification Toasts** | Custom **OSD** (Pill, Card, Vertical Bar) for Volume, Brightness, Media, DND, and Caps/Num/Scroll Lock & Insert (with off-state icons), per-event audio feedback toggles, and connected animated **Notification Toasts** with DWM backdrop, fullscreen game suppression, and an **Open** app button. |
| **Themes, Wallpapers & Triggers** | 15 built-in palettes (Paper, Night, Catppuccin, Nord, Gruvbox, Tokyo Night, Rosé Pine, Bauhaus, Cyber & more), live **Matugen** wallpaper theming, automated per-monitor wallpaper rotation with transitions, **Hotzones** (edge/corner/free drag), **Global Hotkeys** (`Alt+Space`, `Win+\`, instant apply), and **Diagnostics**. |

---

## Install

Requires **Windows 11** and **[YASB 3.0](https://docs.yasb.dev/preview/configuration)** installed.

### Recommended: `uvx` or `pipx`

Automatically locates your active YASB config (`yasbc -c`), backs up any existing shell to `%LOCALAPPDATA%\Yasbrutalist\backups`, and installs Yasbrutalist:

```powershell
# One-off run with uvx
uvx --from git+https://github.com/Dadangdut33/yasbrutalist yasbrutalist install --replace --reload

# Or install the CLI permanently with pipx
pipx install git+https://github.com/Dadangdut33/yasbrutalist
yasbrutalist install --replace --reload
```

### CLI Commands

```powershell
yasbrutalist check               # Compare installed shell, package & latest GitHub release
yasbrutalist update --reload     # Sync shell updates while preserving your config.yaml
yasbrutalist status              # Show active YASB directory and saved backups
yasbrutalist backup              # Snapshot the current YASB config folder
yasbrutalist restore --latest    # Roll back to the most recent backup
```

### Manual ZIP Install

1. Back up your current `%USERPROFILE%\.config\yasb` folder somewhere outside it.
2. Download `yasbrutalist.zip` from [GitHub Releases](https://github.com/Dadangdut33/yasbrutalist/releases) and extract it **outside** `.config\yasb`.
3. For a fresh install, copy the extracted shell files into `%USERPROFILE%\.config\yasb` and start YASB.
4. To update an existing Yasbrutalist install while keeping your `config.yaml`:

```powershell
.\Update-Shell.ps1 -WhatIf
.\Update-Shell.ps1 -Reload
```

In **Shell Settings → Updates**, choose **Stable releases** or **Development**, then check GitHub. The check only reads version information. Review the release or commit, confirm the install, then choose **Reload YASB now**. The updater preserves `config.yaml` and backs up files it replaces.

---

## Quick Tips

- **Open Shell Settings:** Right-click any gap on the bar → **Shell Settings**, or click the **Theme picker** icon.
- **Record a Windows shortcut** in **Hotkeys** by clicking the shortcut field, selecting **+ Win**, then pressing the remaining keys. For example, select **+ Win** and press **Shift+Y** for **Win+Shift+Y**. Windows still reserves certain shortcuts, including **Win+L**. You can block **Win+V** under **Block Default Windows Shortcuts** and still assign it to **Clipboard+**.
- **Desktop widgets** have a **Keep editor open** switch for editing while you click elsewhere. In **Collage**, enable **Transparent background** to show wallpaper between photos.
- **Next wallpaper** changes the display selected in Hotkeys. It uses that monitor’s animation and duration by default. Repeated presses during an animation queue one more change. Turn off **Use profile effects** in Wallpapers for a direct Windows change.
- **Fullscreen apps and games** hide bars, frame corners, and hotzones on the affected display. Under **OSD & Toasts → Notification Toasts**, **Hide toasts on fullscreen displays** keeps notifications on the other selected monitors. This is on by default.
- **Launcher** opens in Apps. Set the file search backend, check the Everything connection, or remember the last tab in **Shell Settings → Launcher**. Edit the Launcher and Dashboard quick buttons on their respective settings pages. Custom apps from Hotkeys can be pinned too.
- **Visualizer** follows your default Windows audio output. Set the width or choose **Auto stretch** in Bar widgets. **Match display** requests the current screen refresh rate up to 240 fps. Lower smoothing follows beats faster.
- **Capture one bar** by right-clicking a gap on it and choosing **This bar → Take Screenshot**. The popup confirms the PNG in `%USERPROFILE%\Pictures\YASB_Screenshots`. Choose **Open** to view it. If the action is missing, add it from the **Bar Menu** catalog in Shell Settings.
- **Hide original Windows OSD** routes the unmodified volume and mute keys through YASB while an audio device is available. Volume changes in two-point steps. Devices that bypass those keys or another app that already owns them can still trigger a brief Windows flyout.
- **Edit desktop widgets directly:** Drag to move (the alignment grid auto-appears), drag the bottom-right corner to resize, right-click or double-click to edit.
- **Optional tools:** Install [Matugen](https://github.com/InioX/matugen) (`cargo install matugen`) for dynamic wallpaper themes, [Everything](https://www.voidtools.com/) for instant Launcher file search, or [Windhawk](https://windhawk.net/mods/windows-11-taskbar-styler) for styled native Windows 11 taskbar mode. Check **Shell Settings → Diagnostics** to see what's installed and where every file lives.
- **Rollback:** Your previous `config.yaml` is saved as `config.yaml.bak` on every Apply, and backups of replaced shell files are stored under `%LOCALAPPDATA%\Yasbrutalist\backups`.

---

## Development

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

Sync uses `yasbc -c` to locate the active folder. Every run compares SHA-256 hashes for the widgets, layouts, themes, manifest, changelog and funding file, even when the version stays the same. It lists new and modified files and backs up replaced files under `%LOCALAPPDATA%\Yasbrutalist\backups`.

Use `sync -Destination <folder>` to stage a copy. A fresh folder gets the starter config. **`sync -IncludeConfig` replaces an existing Yasbrutalist config with the checkout's config.yaml**, including your bar and desktop settings.

Run tests from the repository root on Windows with YASB 3 installed:

```powershell
# Model & config generator tests
node tests/model.cjs
.\tests\dev.ps1
.\tests\shortcuts.ps1

# CLI install / replace / update / rollback tests
python -m unittest tests/test_cli.py -v

# Offscreen QML smoke test (Paper; set $env:SHELL_PALETTE = "night" for Night)
uv run --no-project --with pyside6-essentials --with pyyaml python tests/smoke.py

# Check fullscreen notification delivery across two virtual displays
uv run --no-project --with pyside6-essentials --with pyyaml python tests/smoke.py --dual-toasts
```

Stage or package locally:

```powershell
.\Update-Shell.ps1 -Destination "$env:TEMP\yasbrutalist-stage"   # Stage a copy
.\Update-Shell.ps1 -Package                                      # Build dist/yasbrutalist.zip
```

> `widgets/BrutShell/Model.js` owns editable settings and generates `config.yaml`. Keep the first `# Yasbrutalist v1 ...` header comment paired with the generated bars.

---

## Credits & Support

- Based on **[amnweb's Neobrutal](https://github.com/amnweb/yasb)** config for YASB 3.
- Inspired by **[Dux Shell (DMS)](https://github.com/duxlabs-dev/dux-shell)** and **[Windhawk Windows 11 Taskbar Styler](https://windhawk.net/mods/windows-11-taskbar-styler)**.
- Built by **[Dadangdut33](https://github.com/Dadangdut33)** — support development on [Ko-fi](https://ko-fi.com/dadangdut33) or [PayPal](https://paypal.me/dadangdut33).
