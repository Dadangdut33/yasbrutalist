<div align="center">

# Yasbrutalist

**A modular neo-brutalist desktop shell for [YASB 3](https://github.com/amnweb/yasb) on Windows 11.**

Build a different bar for each monitor, put widgets on your wallpaper, and configure everything in Shell Settings.

[**Latest release**](https://github.com/Dadangdut33/yasbrutalist/releases/latest) · [Download ZIP](https://github.com/Dadangdut33/yasbrutalist/releases/latest/download/yasbrutalist.zip) · [Installation guide](#install)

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

- Customizable **Bars & Frames** with multi-monitor targeting and corner priority ordering.
- 30+ **Modular Widgets** with independent settings and colors.
- Customizable bar right-click menus.
- Built-in **Dock** or optional **Windhawk Windows 11 Taskbar Styler** integration.
- Direct on-desktop **Widgets** with drag, resize, right-click edit, click-through lock, and snap grid.
- **Control Center** and  **Dashboard** with hotzones and global hotkeys / keybind support.
- Clipboard integration with **Clipboard+** workspace, categorized history, pinned sidebar, ToDo list, sticky notes canvas, and searchable emoji chooser.
- On screen display (OSD) and animated notification toasts.
- Dynamic **Themes, Wallpapers & Triggers** with live wallpaper theming, transitions, and automated wallpaper rotation.

---

## Install

Start with **Windows 11** and [YASB 3](https://github.com/amnweb/yasb/releases).

After you have installed YASB 3, you can install Yasbrutalist in one of three ways: **uvx**, **pipx**, or **manual ZIP**.

[**Latest stable release**](https://github.com/Dadangdut33/yasbrutalist/releases/latest)

### Install with uvx or pipx

These commands use Git and either [uv](https://docs.astral.sh/uv/) or [pipx](https://pipx.pypa.io/). Choose **one** way to set `$tag`, then run the install command in the same PowerShell window.

**Latest stable version**

```powershell
$tag = (Invoke-RestMethod 'https://api.github.com/repos/Dadangdut33/yasbrutalist/releases/latest').tag_name
```

**Specific version** — Copy the exact tag from [All versions](https://github.com/Dadangdut33/yasbrutalist/releases), including the leading `v`.

```powershell
$tag = Read-Host 'Release tag (vX.Y.Z)'
```

**First install** — The installer asks before replacing an existing shell and backs it up under `%LOCALAPPDATA%\Yasbrutalist\backups`. Choose one of these methods.

```powershell
# Run once with uvx
uvx --from "git+https://github.com/Dadangdut33/yasbrutalist.git@$tag" yasbrutalist install --reload

# Or keep the CLI installed with pipx
pipx install "git+https://github.com/Dadangdut33/yasbrutalist.git@$tag"
yasbrutalist install --reload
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

To switch to a particular tag, set `$tag` above and run the following command. This also works when moving from a development build labeled `1.0` to a `0.x` release. The updater backs up replaced files and keeps `config.yaml`.

```powershell
uvx --from "git+https://github.com/Dadangdut33/yasbrutalist.git@$tag" yasbrutalist update --reload
```

## Uninstall

Just remove the Yasbrutalist files from your YASB config folder.

## Development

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

Sync uses `yasbc -c` to locate the active folder. Every run compares SHA-256 hashes for the widgets, layouts, themes, manifest, changelog and funding file, even when the version stays the same. It lists new and modified files and backs up replaced files under `%LOCALAPPDATA%\Yasbrutalist\backups`.

Use `sync -Destination <folder>` to stage a copy. A fresh folder gets the starter config. **`sync -IncludeConfig` replaces an existing Yasbrutalist config with the checkout's config.yaml**, including your bar and desktop settings.

Run tests from the repository root on Windows with YASB 3 installed:

```powershell
# Model & config generator tests
node tests/model.cjs
.\tests\dev.ps1
.\tests\shortcuts.ps1

# CLI install / replace / update / rollback tests
python -m unittest tests/test_cli.py tests/test_release.py -v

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
```

> `widgets/BrutShell/Model.js` owns editable settings and generates `config.yaml`. Keep the first `# Yasbrutalist v1 ...` header comment paired with the generated bars.

---

## Publishing a release / Version bump

Run `.\scripts\dev.ps1 version` to see the current version. If it already matches the release, skip the bump.

```powershell
.\scripts\dev.ps1 version patch -WhatIf    # Preview the next patch
.\scripts\dev.ps1 version patch            # Or use minor, major, or an exact version
```

The helper updates the shell manifest, Python package and changelog together. It keeps the YASB format version at `1`. Each new entry starts with commit subjects since the previous tag, or an empty list if that tag is unavailable. Edit the new entry in `changelog.json` to describe what users can do. Keep the earlier entries for the in-app release history.

Preview the GitHub release body in `dist/RELEASE_NOTES.md` with `python scripts/release.py notes`. Run the tests above, commit your changes and push the release commit. Then tag that commit.

```powershell
$tag = "v$(.\scripts\dev.ps1 version)"
git tag -a $tag -m "Yasbrutalist $tag"
git push origin $tag
```

The [release workflow](.github/workflows/release.yml) checks the tag against the manifest, runs the tests, and generates installation instructions and a changelog for that exact version. It publishes the ZIPs, wheel, source distribution and checksums to GitHub Releases.

---

## Credits & Support

- Based on **[amnweb's Neobrutal](https://github.com/amnweb/yasb-addons/tree/main/configs/amnweb/neobrutal/1)** config for YASB 3.
- Inspired by **[Dux Shell (DMS)](https://github.com/duxlabs-dev/dux-shell)**
