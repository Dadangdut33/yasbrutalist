# Contributing to Yasbrutalist

Thanks for helping improve **Yasbrutalist**! This guide covers our branch model, folder layout, coding best practices, and testing workflow so your pull request lands smoothly.

---

## Branch & Release Model

- **`nightly` (active development):** Target all feature and bug-fix pull requests at **`nightly`**. The shell’s in-app **Nightly (Development)** update channel pulls commits directly from `nightly`.
- **`master` (stable releases):** Tracks the latest published release so `yasbc addons install https://github.com/Dadangdut33/yasbrutalist` and `yasbc addons update dadangdut33.yasbrutalist` always receive tested stable builds.
- **Versioning (`manifest.json`):** YASB 3’s `yasbc addons` checks the integer **`version`** field in `manifest.json` (not `shellVersion`) to detect updates. We keep `version` matched to the total number of releases published (`1, 2, 3, 4, 5, …`), while `shellVersion` holds the SemVer string (`0.4.1`, etc.). Maintainers bump all version files together via `.\scripts\dev.ps1 version <patch|minor|major>`.

---

## README screenshots

Screenshots live in `screenshots/` on the independent [assets branch](https://github.com/Dadangdut33/yasbrutalist/tree/assets/screenshots). This keeps source downloads and shell updates small. Keep runtime files on the code branches.

Use a separate worktree so you can edit the README and its images side by side.

```powershell
git fetch origin assets
git worktree add ../yasbrutalist-assets assets
```

Save previews in `../yasbrutalist-assets/screenshots/`. Check for private information, then commit the images there and publish them to `assets` first. For contributions from a fork, target the upstream `assets` branch with the image pull request.

Link the published image from `README.md` on `nightly` using `https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/bar-styles.png` as the pattern. Verify the image loads before submitting the README change. Keep the branches separate.

## Repository Layout

Keep clear boundaries between shell internals, real YASB widgets, layouts, and themes:

```text
shell/
  BrutShell/           Core singleton (Shell.qml), ShellData.qml, and shared JS helpers
    model/             Feature settings, validation and config generation, exported through Model.js
    components/        Views shared across features, including BarPreview and UsageSummary
    pages/             Standalone pages and feature folders such as Settings/, Widgets/ and Appearance/
    overlays/          Dashboard, Launcher, Quick Control, Onboarding, OSD, Notifications & pickers
    desktop/           DesktopGrid, DesktopTile, TileFace, DesktopEditor & on-demand *Tile.qml views
    services/          Shell-wide background services (GitHub, AI Usage, File Shelf, Screen Time, Network, Wallpapers, …)
    scripts/           PowerShell helpers, daemons, updater, backup & community fetchers (.ps1)
    native/            Standalone C# interop helpers (.cs) loaded by scripts/*.ps1
    sounds/            Bundled OSD & notification audio cues (.wav)
  BrutKit/components/  Reusable controls such as Card, Raised, BrutSwitch and MotionPopup
  BrutSkin/            Palettes, Matugen integration, custom themes, and motion timings
  BrutMenu/components/ Bar and widget context menus
widgets/               Strictly real YASB 3 bar widgets referenced in config.yaml
  <WidgetName>/
    <WidgetName>.qml   Required by YASB 3’s widget loader
layouts/               Bar geometry, island/separated/connected/frame painting, corner arcs
themes/                YASB Theme bridge (themes/neobrutal.qml)
yasbrutalist/          Python CLI, backup manager, and PyQt6 GUI manager
tests/                 Model tests, PowerShell sync/shortcut tests, Python unit tests, QML smoke suite
```

> **Important YASB 3 constraint:** Every bar widget listed in `config.yaml` (plus the hidden `BrutHotkeys` host and legacy `SpeakerWave` shim) must stay directly at `widgets/<WidgetName>/<WidgetName>.qml`. Internal shell code belongs under `shell/`.

---

## Best Practices

### Visual & UX Consistency
- Use `shell/BrutSkin/Skin` and `shell/BrutKit` components for paper/ink surfaces, bold borders, hard offset shadows, and limited accents.
- Always verify both **Paper** (light) and **Night** (dark) palettes — check text contrast (`Skin.readable`), focus rings, and keyboard activation (`activeFocusOnTab`, `Keys.onReturnPressed`, `Keys.onSpacePressed`, `Accessible.name`).
- Keep popups inside the originating monitor and test both **horizontal** and **vertical** bars.

### Where to put a component

Keep a feature’s entry view, private components and helper scripts together. For example, [Widgets](shell/BrutShell/pages/Widgets/) owns `WidgetsPage.qml`, `WidgetLivePreview.qml`, `Chip.js` and the `previews/` folder. A single-file page can stay directly in `pages/`.

When another feature needs the same component, move it into the appropriate `components/` folder above. Shared components with private helpers follow the same pattern as [UsageSummary](shell/BrutShell/components/UsageSummary/). Export general controls and menu types from their module’s `qmldir` so callers can continue importing `BrutKit` and `BrutMenu`.

Update imports, dynamic URLs and tests when moving files. Record shipped paths in [qml_moves.json](shell/BrutShell/scripts/qml_moves.json) so installers can back up obsolete copies.

### QML & YASB 3 Guidelines
- Check installed YASB 3 QML modules under `C:\Program Files\YASB\core\qml\Yasb` and service signatures in `core/qmltypes/Yasb/plugins.qmltypes` before assuming Linux Quickshell APIs exist.
- Use explicit relative imports (`import "../../shell/BrutKit"` from widgets, `import "../BrutKit"` inside `shell/`).
- Keep component inputs explicit: prefer typed `required property` inputs, read-only bindings, and signals for actions. Use `pragma ComponentBehavior: Bound` in delegates that reference outer IDs.
- Use `Loader` for expensive, mutually exclusive views so hidden tabs/views do not keep timers or service subscriptions alive. Release timers, listeners, and helper processes in `Component.onDestruction`.
- Prefer service change signals over polling. Share a single singleton/service subscription only for truly global state; keep monitor filtering and per-bar settings local to each bar instance.
- **Persistent shell data & offline resilience:** YASB’s `DataFolder` only allows callers inside `widgets/`, `themes/`, or `layouts/`. Code inside `shell/` must use `ShellData` (`shell/BrutShell/ShellData.qml`) or `FileStore.resolve()` so user data stays under `%LOCALAPPDATA%\YASB\data\<config-id>\`. Every online feature (GitHub, About community stats, Calendar ICS, Lyrics, Updater) must cache results on disk and degrade cleanly offline without blocking UI or crashing.
- Register editable settings and validation together in the relevant module under `shell/BrutShell/model/`. Expose public settings through `shell/BrutShell/Model.js`. Use Qt JavaScript libraries with `.pragma library` and relative `.import` directives. The Node tests and packaging load the same files through `model/load.cjs`. Feature modules should import each other directly to avoid cycles.
- Preserve existing `SettingsWindow.pages` indices (append new pages to the end and list each index once in `SettingsCatalog.navGroups`). Only regenerate starter `config.yaml` with `node tests/model.cjs --defaults` in a clean checkout.

### PowerShell & C# Interop
- **Keep C# out of `.ps1` files:** Place shell-level native C# helpers in `shell/BrutShell/native/*.cs` (loaded via `Add-Type -Path (Join-Path $PSScriptRoot '..\native\...')` from `shell/BrutShell/scripts/*.ps1`) and widget-specific C# helpers beside their owning `.ps1` script. Avoid inline `Add-Type -TypeDefinition` blocks.
- Use `shell/BrutShell/ProcessData.js` (`toList`, `toBase64Utf8`) when crossing the QML ↔ PowerShell JSON boundary, and include non-ASCII paths in tests.
- Always canonicalize paths with `[IO.Path]::GetFullPath(...)` before slicing relative paths so Windows 8.3 short paths (such as `RUNNER~1` on CI) never shift substrings.

### Changelog Style (for Release PRs)
- Write entries as concise user-facing announcements (“New”, “Added”, “Improved”, “Fixed”) focusing on user benefit rather than internal class or file names.
- Mention fixes only for issues that existed in a previous public release.
- For features that store activity locally, explain where data stays and how users can turn recording off.

---

## Development & Testing Checklist

Use `.\scripts\dev.ps1` to sync and test against a local Windows 11 + YASB 3 installation (it automatically backs up replaced files to `~/.config/yasb-backups` and preserves your `config.yaml`):

```powershell
.\scripts\dev.ps1 sync -WhatIf   # Preview changed files
.\scripts\dev.ps1 deploy         # Sync changes and restart YASB with health check
.\scripts\dev.ps1 status         # Check visible bar windows and pending changes
```

Before opening a pull request, run the full test suite from the repository root:

```powershell
# 1. Model, config generation, sync, and native shortcut/C# tests
node tests/model.cjs
.\tests\dev.ps1
.\tests\shortcuts.ps1

# 2. CLI, release, backup, recovery, and manager unit tests
$env:QT_QPA_PLATFORM = 'offscreen'
uv run --no-project --with PyQt6 --with pyyaml python -m unittest `
  tests/test_cli.py tests/test_release.py tests/test_manager.py `
  tests/test_backups.py tests/test_reload_guard.py `
  tests/test_fileshelf_scan.py tests/test_screen_time_icons.py `
  tests/test_repo_community.py -v
uv run --no-project --with PyQt6 --with pyyaml python -m unittest tests/test_glazewm_ipc.py -v

# 3. Offscreen QML smoke tests (Paper, Night, and dual-monitor toasts)
Remove-Item Env:QT_QPA_PLATFORM -ErrorAction SilentlyContinue
$env:SHELL_PALETTE = 'paper'
uv run --no-project --with pyside6-essentials --with pyyaml python tests/smoke.py
$env:SHELL_PALETTE = 'night'
# Simulate a Nightly upgrade that left old QML pages alongside the new ones.
uv run --no-project --with pyside6-essentials --with pyyaml python tests/smoke.py --legacy-pages
Remove-Item Env:SHELL_PALETTE -ErrorAction SilentlyContinue
uv run --no-project --with pyside6-essentials --with pyyaml python tests/smoke.py --dual-toasts
```

Check `%USERPROFILE%\.config\yasb\yasb.log` after a live deploy to confirm zero QML warnings or errors.

---

## Submitting a Pull Request

1. Fork the repository and create a branch off **`nightly`**.
2. Keep commits focused and atomic (`feat(widget): ...`, `fix(shell): ...`, `refactor(...): ...`).
3. Include tests for new settings, scripts, or regression fixes.
4. Attach before/after screenshots (Paper & Night) for UI changes.
5. Open a PR targeting **`nightly`** and describe what changed and how you verified it.
