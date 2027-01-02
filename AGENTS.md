# Yasbrutalist

## README images

- Store screenshots and documentation previews in `screenshots/` on the independent `assets` branch. Keep them out of `nightly`, `master` and install bundles. Push images before linking them from the README using `https://raw.githubusercontent.com/Dadangdut33/yasbrutalist/assets/screenshots/<filename>`. Verify the links. Never merge the assets branch into a code branch.

## Changelog

- Write release notes as announcements. Lead with the feature name or what changed (“New”, “Added”, “Improved”, “Fixed”) and describe the benefit in the same bullet. Avoid a list of instructions.
- Group related widgets together. Give major additions their own headings and keep fixes in a separate section. For features that record activity, explain where data stays and how users can opt out.

- Keep bullets short and focus on what users can do. Summarize a feature once and leave out lists of controls, file naming options and minor layout changes.
- Use everyday terms such as “automatic language detection”. Leave implementation details and class names out.
- Mention fixes only for problems present in a previous public release. Omit bugs introduced and resolved during the current development cycle.
- Include interface polish separately only when it makes a meaningful difference on its own.

## Shell development

- Active development happens on the `nightly` branch (the shell’s Nightly/Development update channel pulls commits from `nightly`), while `master` tracks stable releases for `yasbc addons`.
- YASB 3’s `yasbc addons` checks the integer `version` field in `manifest.json` (not `shellVersion`) to detect updates from GitHub. Increment `manifest.json`’s `version` by 1 per release so it matches the total number of releases published (`1, 2, 3, ...`), while `shellVersion` holds the SemVer string.
- Work in the root shell and preserve existing attribution. Treat temporary reference material as out of scope. Ignore its folders and contents unless the user explicitly asks to use them as a reference. Omit temporary reference details from project documentation and reports.
- Target Windows YASB 3, Qt Quick and the installed Yasb modules. Check the actual BarBase, WidgetSlot, service types and widget Settings before assuming a Linux Quickshell API exists.
- Keep internal shell modules under top-level `shell/` (`shell/BrutShell`, `shell/BrutKit`, `shell/BrutSkin`, `shell/BrutMenu`) and reserve `widgets/<WidgetName>/<WidgetName>.qml` strictly for real YASB bar widgets referenced in `config.yaml` (plus the hidden `BrutHotkeys` host and legacy `SpeakerWave` shim). Inside `shell/BrutShell/`, keep only the core singleton (`Shell.qml`), `ShellData.qml`, `qmldir`, and shared JS modules at root, organizing everything else into `model/`, `components/`, `pages/`, `overlays/`, `desktop/`, `services/`, `scripts/`, `native/`, and `sounds/`. Keep `shell/` registered alongside `widgets/`, `layouts/`, and `themes/` in packaging, sync, and updater scripts.
- Use `shell/BrutSkin/Skin` and `shell/BrutKit` for paper, ink, hard offset shadows, bold type and limited bright accents. Check Paper and Night. Keep labels legible, controls keyboard accessible and popups inside the originating screen.
- Keep geometry and painting in `layouts/`, policy and persistence in `shell/BrutShell`, and service interactions in each widget under `widgets/`. Scope overrides by bar ID and widget name. Share only intentionally global state. Register new editable settings in the relevant module under `shell/BrutShell/model/` and test the generated config. Regenerate `config.yaml` with `node tests/model.cjs --defaults` only in a clean development checkout.
- Prioritize focused, reusable modules. Keep feature defaults, normalization and validation together. Extract shared behavior when callers need the same logic. Keep `shell/BrutShell/Model.js` limited to public aliases, import dependencies directly between feature modules and preserve saved keys and the public model API.
- Keep C# interop out of PowerShell scripts: place shell-level C# helpers in `shell/BrutShell/native/*.cs` (loaded from `shell/BrutShell/scripts/*.ps1` via `..\native\...`) and widget-specific C# helpers beside their `.ps1` script, loading them with `Add-Type -Path (Join-Path $PSScriptRoot ...)`. Avoid inline `Add-Type -TypeDefinition` blocks.
- Keep online features offline-resilient: cache responses locally via `ShellData` / `DataFolder`, bail out quickly when offline, preserve stale cached data on network errors, and avoid unguarded `Image` or `Process` failures.
- Run node tests/model.cjs. Exercise the QML smoke test per README. Check horizontal and vertical bars, all four styles, negative monitor coordinates, missing displays, reloads and a disabled dock. Avoid duplicate global actions across windows.
- In development mode, agents may install shell changes, override live YASB settings, and restart/reload YASB automatically to update the running bar without requesting additional permission. Back up changed files first and preserve unrelated settings. Outside development mode, get user authorization before changing a live installation.

## QML and Quickshell practices

- Check the installed YASB QML sources under `core/qml/Yasb` and the service signatures in `core/qmltypes/Yasb/plugins.qmltypes`. Use explicit relative imports for project code. Linux Quickshell examples need YASB equivalents for windows, screens and services.
- Keep the public widget path, `bar`, `settings` and saved option names stable. Keep widget-specific helpers beside their public widget.
- Organize QML by ownership. When a page, overlay or other feature has private helpers, give it a named folder containing the entry view, its private QML and local JS. For example, keep `WidgetsPage.qml`, `WidgetCatalog.qml` and `previews/` together in `shell/BrutShell/pages/Widgets/`. A standalone view can stay in its parent folder.
- Put components used across features in the owning module’s `components/` folder. Use `shell/BrutKit/components/` for general controls, `shell/BrutMenu/components/` for menus and `shell/BrutShell/components/` for shell-specific views. Keep a shared component’s private helpers with it, as in `components/UsageSummary/`. Export public controls through the module’s `qmldir` so existing imports keep working.
- When moving shipped shell files, update relative imports, dynamic URLs, tests and `shell/BrutShell/scripts/qml_moves.json` so upgrades can back up and retire the old paths.
- Keep a component's inputs explicit. Prefer typed `required property` inputs, read-only derived bindings and signals for actions. Use `pragma ComponentBehavior: Bound` for delegates that depend on outer IDs and declare the model roles they read. Avoid reaching through a chain of parents to find state.
- Give each dimension one owner. Use implicit sizes and `Layout.*` for layout children. Anchor internal artwork within those children. Check focus, accessible names and keyboard activation when extracting controls.
- Load expensive, mutually exclusive views with `Loader`. Setting `visible: false` leaves bindings, timers and service subscriptions alive. Keep state that must survive a view change in its owner. Test switching away and back, including teardown.
- Prefer service change signals to polling. Share one subscription only when the underlying state is global. Keep monitor filtering, selection and user settings local to the relevant instance. Release listeners, timers and helper clients on teardown.
- Keep Settings page numbers stable for existing shortcuts. Append a page entry in `SettingsWindow.pages` and include its index once in `SettingsCatalog.navGroups`. Check sidebar navigation and search with the new page.
- Use `ProcessData.js` for Qt list conversion and UTF-8 Base64 arguments to PowerShell. Include a non-ASCII path in tests that cross this boundary.
- For refactors, capture a baseline, test the affected behavior and compare equivalent previews. Check both palettes for QML warnings, exercise reloads and verify new files reach the staged install. For asynchronous tests, wait for the expected state with a timeout. Measure performance claims with a repeatable workload.

See [Qt Quick best practices](https://doc.qt.io/qt-6/qtquick-bestpractices.html), [Loader lifetime and sizing](https://doc.qt.io/qt-6/qml-qtquick-loader.html) and [Quickshell imports](https://quickshell.org/docs/guide/introduction/).
