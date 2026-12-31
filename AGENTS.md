# Yasbrutalist

## Changelog

- Write release notes as announcements. Lead with the feature name or what changed (“New”, “Added”, “Improved”, “Fixed”) and describe the benefit in the same bullet. Avoid a list of instructions.
- Group related widgets together. Give major additions their own headings and keep fixes in a separate section. For features that record activity, explain where data stays and how users can opt out.

- Keep bullets short and focus on what users can do. Summarize a feature once and leave out lists of controls, file naming options and minor layout changes.
- Use everyday terms such as “automatic language detection”. Leave implementation details and class names out.
- Mention fixes only for problems present in a previous public release. Omit bugs introduced and resolved during the current development cycle.
- Include interface polish separately only when it makes a meaningful difference on its own.

## Shell development

- Work in the root shell and preserve existing attribution. Treat temporary reference material as out of scope. Ignore its folders and contents unless the user explicitly asks to use them as a reference. Omit temporary reference details from project documentation and reports.
- Target Windows YASB 3, Qt Quick and the installed Yasb modules. Check the actual BarBase, WidgetSlot, service types and widget Settings before assuming a Linux Quickshell API exists.
- Use BrutSkin/Skin and BrutKit for paper, ink, hard offset shadows, bold type and limited bright accents. Check Paper and Night. Keep labels legible, controls keyboard accessible and popups inside the originating screen.
- Keep geometry and painting in layouts, policy and persistence in BrutShell, and service interactions in each widget. Scope overrides by bar ID and widget name. Share only intentionally global state. Register new editable settings in Model.js and test the generated config. Regenerate config.yaml with node tests/model.cjs --defaults only in a clean development checkout.
- Run node tests/model.cjs. Exercise the QML smoke test per README. Check horizontal and vertical bars, all four styles, negative monitor coordinates, missing displays, reloads and a disabled dock. Avoid duplicate global actions across windows.
- In development mode, agents may install shell changes, override live YASB settings, and restart/reload YASB automatically to update the running bar without requesting additional permission. Back up changed files first and preserve unrelated settings. Outside development mode, get user authorization before changing a live installation.
- Get user authorization before changing Explorer or hiding the Windows taskbar. Keep local logs, backups and generated user state out of commits.
- Keep the development version at 1.0 and package version at 1 until the user explicitly requests a version change.
