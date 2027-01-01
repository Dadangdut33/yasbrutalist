param(
    [ValidateSet("detect", "export", "revert")]
    [string]$Action = "detect",
    [string]$ThemeBase64 = "",
    [string]$Targets = "",
    [switch]$SetTerminalDefault,
    [string]$ObsidianVault = "",
    [string]$CustomPathsBase64 = "",
    [string]$ExportDir = ""
)

$ErrorActionPreference = "SilentlyContinue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$customPaths = @{}
if ($CustomPathsBase64) {
    try {
        $rawMap = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($CustomPathsBase64))
        $parsedMap = $rawMap | ConvertFrom-Json
        if ($parsedMap) {
            foreach ($prop in $parsedMap.PSObject.Properties) {
                $val = [string]$prop.Value
                if ($val -and $val.Trim()) { $customPaths[$prop.Name] = $val.Trim() }
            }
        }
    } catch {}
}
if ($ObsidianVault -and -not $customPaths.ContainsKey("obsidian")) {
    $customPaths["obsidian"] = $ObsidianVault.Trim()
}

if (-not $ExportDir) {
    $ExportDir = if ($customPaths.ContainsKey("universal")) { $customPaths["universal"] } else { Join-Path $env:LOCALAPPDATA "Yasbrutalist\exports" }
}

function Resolve-AppExportPath {
    param([string]$AppId, [string]$DefaultPath, [string]$DefaultFileName, [bool]$IsFolderTarget = $false)
    if ($customPaths.ContainsKey($AppId) -and $customPaths[$AppId]) {
        $cp = $customPaths[$AppId]
        if ($IsFolderTarget) { return $cp }
        if ($AppId -eq "obsidian") {
            if ($cp.ToLower().EndsWith(".css")) { return $cp }
            return (Join-Path $cp ".obsidian\snippets\yasbrutalist.css")
        }
        if ($DefaultFileName -and -not [System.IO.Path]::HasExtension($cp)) {
            return (Join-Path $cp $DefaultFileName)
        }
        return $cp
    }
    return $DefaultPath
}

function Find-TerminalSettings {
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA "Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"),
        (Join-Path $env:LOCALAPPDATA "Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json"),
        (Join-Path $env:LOCALAPPDATA "Microsoft\Windows Terminal\settings.json")
    )
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath $c) { return $c }
    }
    return ""
}

function Get-TargetsInfo {
    $wtAuto = Find-TerminalSettings
    $wt = Resolve-AppExportPath "windowsTerminal" $wtAuto "settings.json"
    $vencordDir = Join-Path $env:APPDATA "Vencord"
    $vencordPath = Resolve-AppExportPath "vencord" (Join-Path $vencordDir "themes\Yasbrutalist.theme.css") "Yasbrutalist.theme.css"
    $equicordDir = Join-Path $env:APPDATA "Equicord"
    $equicordPath = Resolve-AppExportPath "equicord" (Join-Path $equicordDir "themes\Yasbrutalist.theme.css") "Yasbrutalist.theme.css"
    $vesktopDir = Join-Path $env:APPDATA "vesktop"
    $vesktopPath = Resolve-AppExportPath "vesktop" (Join-Path $vesktopDir "themes\Yasbrutalist.theme.css") "Yasbrutalist.theme.css"
    $bdDir = Join-Path $env:APPDATA "BetterDiscord"
    $bdPath = Resolve-AppExportPath "betterDiscord" (Join-Path $bdDir "themes\Yasbrutalist.theme.css") "Yasbrutalist.theme.css"
    $vscodeSettings = Resolve-AppExportPath "vscode" (Join-Path $env:APPDATA "Code\User\settings.json") "settings.json"
    $cursorSettings = Resolve-AppExportPath "cursor" (Join-Path $env:APPDATA "Cursor\User\settings.json") "settings.json"
    $spicetifyDir = Join-Path $env:APPDATA "spicetify"
    $spicetifyPath = Resolve-AppExportPath "spicetify" (Join-Path $spicetifyDir "Themes\Yasbrutalist\color.ini") "color.ini"
    $wezDir = Join-Path $env:USERPROFILE ".config\wezterm"
    $wezPath = Resolve-AppExportPath "wezterm" (Join-Path $wezDir "colors\yasbrutalist.toml") "yasbrutalist.toml"
    $wezInstalled = $customPaths.ContainsKey("wezterm") -or (Test-Path -LiteralPath $wezDir) -or (Test-Path -LiteralPath (Join-Path $env:USERPROFILE ".wezterm.lua")) -or [bool](Get-Command wezterm.exe -ErrorAction SilentlyContinue)
    $alacDir = Join-Path $env:APPDATA "alacritty"
    $alacPath = Resolve-AppExportPath "alacritty" (Join-Path $alacDir "yasbrutalist.toml") "yasbrutalist.toml"
    $alacInstalled = $customPaths.ContainsKey("alacritty") -or (Test-Path -LiteralPath $alacDir) -or [bool](Get-Command alacritty.exe -ErrorAction SilentlyContinue)
    $obsPath = Resolve-AppExportPath "obsidian" "" "yasbrutalist.css"
    $obsInstalled = ($obsPath -ne "" -and (Test-Path -LiteralPath (Split-Path -Parent (Split-Path -Parent $obsPath))))

    return @(
        [ordered]@{ id = "windowsTerminal"; name = "Windows Terminal"; category = "Terminal"; detected = ($wt -ne "" -and (Test-Path -LiteralPath $wt)); customPath = $customPaths.ContainsKey("windowsTerminal"); path = $wt; desc = "Adds 'Yasbrutalist' color scheme to settings.json" },
        [ordered]@{ id = "vencord"; name = "Vencord (Discord)"; category = "Discord"; detected = ($customPaths.ContainsKey("vencord") -or (Test-Path -LiteralPath $vencordDir)); customPath = $customPaths.ContainsKey("vencord"); path = $vencordPath; desc = "Full neo-brutalist Discord theme (borders, shadows & palette)" },
        [ordered]@{ id = "equicord"; name = "Equicord (Discord)"; category = "Discord"; detected = ($customPaths.ContainsKey("equicord") -or (Test-Path -LiteralPath $equicordDir)); customPath = $customPaths.ContainsKey("equicord"); path = $equicordPath; desc = "Full neo-brutalist Discord theme (borders, shadows & palette)" },
        [ordered]@{ id = "vesktop"; name = "Vesktop (Discord)"; category = "Discord"; detected = ($customPaths.ContainsKey("vesktop") -or (Test-Path -LiteralPath $vesktopDir)); customPath = $customPaths.ContainsKey("vesktop"); path = $vesktopPath; desc = "Full neo-brutalist Discord theme (borders, shadows & palette)" },
        [ordered]@{ id = "betterDiscord"; name = "BetterDiscord"; category = "Discord"; detected = ($customPaths.ContainsKey("betterDiscord") -or (Test-Path -LiteralPath $bdDir)); customPath = $customPaths.ContainsKey("betterDiscord"); path = $bdPath; desc = "Full neo-brutalist Discord theme (borders, shadows & palette)" },
        [ordered]@{ id = "vscode"; name = "VS Code"; category = "Editor"; detected = ($customPaths.ContainsKey("vscode") -or (Test-Path -LiteralPath (Split-Path -Parent $vscodeSettings))); customPath = $customPaths.ContainsKey("vscode"); path = $vscodeSettings; desc = "Neo-brutalist ink borders, accents & workbench colors" },
        [ordered]@{ id = "cursor"; name = "Cursor"; category = "Editor"; detected = ($customPaths.ContainsKey("cursor") -or (Test-Path -LiteralPath (Split-Path -Parent $cursorSettings))); customPath = $customPaths.ContainsKey("cursor"); path = $cursorSettings; desc = "Neo-brutalist ink borders, accents & workbench colors" },
        [ordered]@{ id = "spicetify"; name = "Spicetify (Spotify)"; category = "Music"; detected = ($customPaths.ContainsKey("spicetify") -or (Test-Path -LiteralPath $spicetifyDir)); customPath = $customPaths.ContainsKey("spicetify"); path = $spicetifyPath; desc = "Neo-brutalist Spotify theme (color.ini + user.css)" },
        [ordered]@{ id = "wezterm"; name = "WezTerm"; category = "Terminal"; detected = $wezInstalled; customPath = $customPaths.ContainsKey("wezterm"); path = $wezPath; desc = "Writes wezterm colors/yasbrutalist.toml" },
        [ordered]@{ id = "alacritty"; name = "Alacritty"; category = "Terminal"; detected = $alacInstalled; customPath = $customPaths.ContainsKey("alacritty"); path = $alacPath; desc = "Writes alacritty/yasbrutalist.toml import file" },
        [ordered]@{ id = "obsidian"; name = "Obsidian Snippet"; category = "Notes"; detected = $obsInstalled; customPath = $customPaths.ContainsKey("obsidian"); path = $obsPath; desc = "Full neo-brutalist Obsidian CSS snippet (cards, callouts & tabs)" },
        [ordered]@{ id = "universal"; name = "Universal CSS & JSON"; category = "Files"; detected = $true; customPath = $customPaths.ContainsKey("universal"); path = $ExportDir; desc = "Exports neo-brutalist CSS tokens, classes & JSON palette" }
    )
}

if ($Action -eq "detect") {
    $out = [ordered]@{
        ok = $true
        exportDir = $ExportDir
        apps = @(Get-TargetsInfo)
    }
    [Console]::Out.WriteLine(($out | ConvertTo-Json -Depth 5 -Compress))
    exit 0
}

function Strip-JsonComments {
    param([string]$Raw)
    # Remove /* ... */ and // comments safely outside strings, plus trailing commas before } or ]
    $noBlock = [regex]::Replace($Raw, '/\*[\s\S]*?\*/', '')
    $lines = $noBlock -split "`r?`n"
    $cleanLines = foreach ($ln in $lines) {
        $inStr = $false; $esc = $false; $cut = -1
        for ($i = 0; $i -lt $ln.Length; $i++) {
            $ch = $ln[$i]
            if ($esc) { $esc = $false; continue }
            if ($ch -eq '\' -and $inStr) { $esc = $true; continue }
            if ($ch -eq '"') { $inStr = -not $inStr; continue }
            if (-not $inStr -and $ch -eq '/' -and ($i + 1) -lt $ln.Length -and $ln[$i + 1] -eq '/') {
                $cut = $i; break
            }
        }
        if ($cut -ge 0) { $ln.Substring(0, $cut) } else { $ln }
    }
    $joined = ($cleanLines -join "`n")
    return [regex]::Replace($joined, ',(\s*[\}\]])', '$1')
}

function Backup-Once {
    param([string]$Path)
    if (Test-Path -LiteralPath $Path) {
        $bak = $Path + ".yasbrutalist.bak"
        if (-not (Test-Path -LiteralPath $bak)) {
            Copy-Item -LiteralPath $Path -Destination $bak -Force
        }
    }
}

function Write-Utf8 {
    param([string]$Path, [string]$Text)
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Text, (New-Object System.Text.UTF8Encoding($false)))
}

function Hex-Clean {
    param([string]$Val, [string]$Fallback)
    if ($Val -and $Val -match '^#[0-9a-fA-F]{6}$') { return $Val.ToUpper() }
    return $Fallback
}

$targetList = @($Targets -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$infoMap = @{}
foreach ($item in (Get-TargetsInfo)) { $infoMap[$item.id] = $item }

$results = New-Object System.Collections.Generic.List[object]

if ($Action -eq "revert") {
    foreach ($tid in $targetList) {
        $info = $infoMap[$tid]
        if (-not $info) { continue }
        $p = [string]$info.path
        $ok = $false; $msg = ""
        try {
            if ($tid -in @("vencord", "equicord", "vesktop", "betterDiscord", "wezterm", "alacritty", "obsidian")) {
                if ($p -and (Test-Path -LiteralPath $p)) {
                    Remove-Item -LiteralPath $p -Force
                    $ok = $true; $msg = "Removed theme file"
                } else {
                    $ok = $true; $msg = "Already clean"
                }
            } elseif ($tid -eq "spicetify") {
                $removed = @()
                if ($p -and (Test-Path -LiteralPath $p)) {
                    Remove-Item -LiteralPath $p -Force
                    $removed += "color.ini"
                }
                if ($p) {
                    $ucss = Join-Path (Split-Path -Parent $p) "user.css"
                    if (Test-Path -LiteralPath $ucss) {
                        Remove-Item -LiteralPath $ucss -Force
                        $removed += "user.css"
                    }
                }
                $ok = $true; $msg = if ($removed.Count -gt 0) { "Removed " + ($removed -join " & ") } else { "Already clean" }
            } elseif ($tid -eq "windowsTerminal") {
                if ($p -and (Test-Path -LiteralPath $p)) {
                    $obj = (Strip-JsonComments (Get-Content -LiteralPath $p -Raw -Encoding UTF8)) | ConvertFrom-Json
                    if ($obj.schemes) {
                        $obj.schemes = @($obj.schemes | Where-Object { $_.name -ne "Yasbrutalist" })
                    }
                    if ($obj.profiles -and $obj.profiles.defaults -and $obj.profiles.defaults.colorScheme -eq "Yasbrutalist") {
                        $obj.profiles.defaults.PSObject.Properties.Remove("colorScheme")
                    }
                    Write-Utf8 -Path $p -Text ($obj | ConvertTo-Json -Depth 12)
                    $ok = $true; $msg = "Removed Yasbrutalist scheme"
                } else { $ok = $true; $msg = "Not found" }
            } elseif ($tid -in @("vscode", "cursor")) {
                if ($p -and (Test-Path -LiteralPath $p)) {
                    $obj = (Strip-JsonComments (Get-Content -LiteralPath $p -Raw -Encoding UTF8)) | ConvertFrom-Json
                    if ($obj.PSObject.Properties["workbench.colorCustomizations"]) {
                        $obj.PSObject.Properties.Remove("workbench.colorCustomizations")
                        Write-Utf8 -Path $p -Text ($obj | ConvertTo-Json -Depth 12)
                    }
                    $ok = $true; $msg = "Cleared workbench.colorCustomizations"
                } else { $ok = $true; $msg = "Not found" }
            } elseif ($tid -eq "universal") {
                foreach ($f in @("yasbrutalist-theme.css", "yasbrutalist-theme.json")) {
                    $fp = Join-Path $ExportDir $f
                    if (Test-Path -LiteralPath $fp) { Remove-Item -LiteralPath $fp -Force }
                }
                $ok = $true; $msg = "Removed exported files"
            }
        } catch {
            $ok = $false; $msg = $_.Exception.Message
        }
        $results.Add([ordered]@{ id = $tid; ok = $ok; message = $msg })
    }
    $out = [ordered]@{ ok = $true; action = "revert"; results = @($results.ToArray()) }
    [Console]::Out.WriteLine(($out | ConvertTo-Json -Depth 5 -Compress))
    exit 0
}

# ==================== EXPORT ACTION ====================
if (-not $ThemeBase64) {
    [Console]::Out.WriteLine('{"ok":false,"error":"Missing ThemeBase64 payload."}')
    exit 0
}

$themeJson = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($ThemeBase64))
$t = $themeJson | ConvertFrom-Json

$name = if ($t.name) { [string]$t.name } else { "Yasbrutalist" }
$paper = Hex-Clean $t.paper "#F8EEE2"
$face = Hex-Clean $t.face "#FFFAF3"
$inset = Hex-Clean $t.inset "#EEDFCF"
$ink = Hex-Clean $t.ink "#15110E"
$text = Hex-Clean $t.text "#15110E"
$secondary = Hex-Clean $t.secondary "#453D36"
$onFill = Hex-Clean $t.onFill "#15110E"
$accent = Hex-Clean $t.accent "#8FBBFF"
$slab = Hex-Clean $t.slab "#FF7A45"
$yellow = Hex-Clean $t.yellow "#FFD24A"
$green = Hex-Clean $t.green "#B4EA9F"
$pink = Hex-Clean $t.pink "#FFB7CD"
$purple = Hex-Clean $t.purple "#CDBBFF"
$coral = Hex-Clean $t.coral "#FF9D8C"
$sky = Hex-Clean $t.sky "#7DD3FC"
$teal = Hex-Clean $t.teal "#5EEAD4"
$orange = Hex-Clean $t.orange "#FFA94D"

$discordCss = @"
/**
 * @name Yasbrutalist ($name)
 * @author Yasbrutalist Theme Sync
 * @version 2.0.0
 * @description Full Neo-Brutalist Discord theme synced from Yasbrutalist ($name) — thick ink outlines, hard offset shadows, bold accents & tactile controls.
 */

:root, .theme-dark, .theme-light, .visual-refresh {
  /* Yasbrutalist Palette Tokens */
  --yb-paper: $paper;
  --yb-face: $face;
  --yb-inset: $inset;
  --yb-ink: $ink;
  --yb-text: $text;
  --yb-secondary: $secondary;
  --yb-on-fill: $onFill;
  --yb-accent: $accent;
  --yb-slab: $slab;
  --yb-yellow: $yellow;
  --yb-green: $green;
  --yb-pink: $pink;
  --yb-purple: $purple;
  --yb-coral: $coral;
  --yb-sky: $sky;
  --yb-teal: $teal;
  --yb-orange: $orange;

  /* Neo-Brutalist Geometry */
  --yb-border: 2px solid var(--yb-ink);
  --yb-border-thick: 2.5px solid var(--yb-ink);
  --yb-shadow-sm: 2px 2px 0 var(--yb-ink);
  --yb-shadow: 3px 3px 0 var(--yb-ink);
  --yb-shadow-lg: 5px 5px 0 var(--yb-ink);
  --yb-radius-sm: 8px;
  --yb-radius: 10px;
  --yb-radius-lg: 14px;

  /* Discord Core & Visual Refresh Surface Tokens */
  --bg-overlay-app-frame: var(--yb-inset);
  --bg-base-primary: var(--yb-paper);
  --bg-base-secondary: var(--yb-face);
  --bg-base-tertiary: var(--yb-inset);
  --bg-surface-raised: var(--yb-face);
  --bg-surface-overlay: var(--yb-paper);
  --background-base-lowest: var(--yb-inset);
  --background-base-lower: var(--yb-paper);
  --background-base-low: var(--yb-paper);
  --background-surface-high: var(--yb-face);
  --background-surface-higher: var(--yb-face);
  --background-surface-highest: var(--yb-face);
  --background-primary: var(--yb-paper);
  --background-secondary: var(--yb-face);
  --background-secondary-alt: var(--yb-inset);
  --background-tertiary: var(--yb-inset);
  --background-floating: var(--yb-face);
  --chat-background-default: var(--yb-paper);
  --home-background: var(--yb-paper);
  --channeltextarea-background: var(--yb-face);
  --input-background: var(--yb-face);
  --background-modifier-hover: color-mix(in srgb, var(--yb-accent) 18%, transparent);
  --background-modifier-active: color-mix(in srgb, var(--yb-accent) 30%, transparent);
  --background-modifier-selected: color-mix(in srgb, var(--yb-accent) 26%, transparent);
  --background-modifier-accent: var(--yb-ink);
  --border-subtle: var(--yb-ink);
  --border-normal: var(--yb-ink);
  --border-strong: var(--yb-ink);
  --text-default: var(--yb-text);
  --text-normal: var(--yb-text);
  --text-muted: var(--yb-secondary);
  --text-link: var(--yb-accent);
  --header-primary: var(--yb-text);
  --header-secondary: var(--yb-secondary);
  --channels-default: var(--yb-secondary);
  --channel-icon: var(--yb-secondary);
  --interactive-normal: var(--yb-text);
  --interactive-hover: var(--yb-text);
  --interactive-active: var(--yb-text);
  --brand-500: var(--yb-accent);
  --brand-560: var(--yb-slab);
  --brand-experiment: var(--yb-accent);
  --brand-experiment-560: var(--yb-slab);
  --status-positive-background: var(--yb-green);
  --status-warning-background: var(--yb-yellow);
  --status-danger-background: var(--yb-coral);
  --mention-background: color-mix(in srgb, var(--yb-yellow) 28%, transparent);
  --mention-foreground: var(--yb-text);
}

/* ==================== LAYOUT SHELL: FLOATING NEO-BRUTALIST PANELS ==================== */
[class*="appMount_"], body {
  background: var(--yb-inset) !important;
}

/* Server Rail */
nav[class*="guilds_"] {
  background: var(--yb-inset) !important;
  border-right: var(--yb-border) !important;
}

/* Server Icons: bold square-rounded tiles with hard offset shadow */
[class*="wrapper_"] > [class*="childWrapper_"],
[class*="circleIconButton_"],
[class*="listItem_"] [class*="blobContainer_"] {
  border-radius: var(--yb-radius) !important;
  border: var(--yb-border) !important;
  box-shadow: var(--yb-shadow-sm) !important;
  transition: transform 90ms ease, box-shadow 90ms ease !important;
}
[class*="listItem_"] [class*="blobContainer_"]:hover,
[class*="circleIconButton_"]:hover {
  transform: translate(-1px, -1px) !important;
  box-shadow: var(--yb-shadow) !important;
}
[class*="pill_"] span {
  background: var(--yb-slab) !important;
  border: 1.5px solid var(--yb-ink) !important;
  border-radius: 0 6px 6px 0 !important;
}

/* Channel Sidebar & User Control Card */
[class*="sidebar_"], [class*="sidebarList_"] {
  background: var(--yb-face) !important;
  border-right: var(--yb-border) !important;
}
section[class*="panels_"] {
  background: var(--yb-face) !important;
  border: var(--yb-border) !important;
  border-radius: var(--yb-radius) !important;
  box-shadow: var(--yb-shadow) !important;
  margin: 8px !important;
  overflow: hidden !important;
}

/* Top Channel Header & Search Bar */
section[class*="title_"][class*="themed_"],
header[class*="header_"] {
  background: var(--yb-face) !important;
  border-bottom: var(--yb-border) !important;
  box-shadow: none !important;
}
[class*="searchBar_"] {
  background: var(--yb-paper) !important;
  border: var(--yb-border) !important;
  border-radius: var(--yb-radius-sm) !important;
  box-shadow: var(--yb-shadow-sm) !important;
}

/* Active & Hovered Channels / DMs */
[class*="modeSelected_"] [class*="link_"],
[class*="interactiveSelected_"] {
  background: var(--yb-accent) !important;
  color: var(--yb-on-fill) !important;
  border: var(--yb-border) !important;
  border-radius: var(--yb-radius-sm) !important;
  box-shadow: var(--yb-shadow-sm) !important;
  font-weight: 700 !important;
}
[class*="modeSelected_"] [class*="link_"] *,
[class*="interactiveSelected_"] * {
  color: var(--yb-on-fill) !important;
}
[class*="link_"]:hover,
[class*="channel_"] a:hover {
  border-radius: var(--yb-radius-sm) !important;
}

/* Unread Badge Pills */
[class*="numberBadge_"], [class*="textBadge_"] {
  background: var(--yb-coral) !important;
  color: var(--yb-on-fill) !important;
  border: 1.5px solid var(--yb-ink) !important;
  font-weight: 800 !important;
}
[class*="unread_"] {
  background: var(--yb-slab) !important;
  border: 1.5px solid var(--yb-ink) !important;
}

/* ==================== CHAT COMPOSER, EMBEDS, REACTIONS & CODE ==================== */
[class*="chat_"], [class*="chatContent_"] {
  background: var(--yb-paper) !important;
}
[class*="membersWrap_"], [class*="members_"] {
  background: var(--yb-face) !important;
  border-left: var(--yb-border) !important;
}

/* Floating Raised Message Composer */
[class*="channelTextArea_"] [class*="scrollableContainer_"] {
  background: var(--yb-face) !important;
  border: var(--yb-border) !important;
  border-radius: var(--yb-radius) !important;
  box-shadow: var(--yb-shadow) !important;
}
[class*="channelTextArea_"] [class*="scrollableContainer_"]:focus-within {
  box-shadow: 4px 4px 0 var(--yb-slab) !important;
}

/* Message Hover Action Toolbar */
[class*="message_"] [class*="wrapper_"][class*="isHeader_"],
[class*="buttonsInner_"] {
  background: var(--yb-face) !important;
  border: var(--yb-border) !important;
  border-radius: var(--yb-radius-sm) !important;
  box-shadow: var(--yb-shadow-sm) !important;
}

/* Message Embeds & Attachments */
[class*="embedFull_"] {
  background: var(--yb-face) !important;
  border: var(--yb-border) !important;
  border-left-width: 6px !important;
  border-radius: var(--yb-radius) !important;
  box-shadow: var(--yb-shadow) !important;
}
[class*="attachment_"], [class*="fileWrapper_"] {
  background: var(--yb-face) !important;
  border: var(--yb-border) !important;
  border-radius: var(--yb-radius) !important;
  box-shadow: var(--yb-shadow-sm) !important;
}

/* Code Blocks & Inline Code */
[class*="markup_"] pre {
  border-radius: var(--yb-radius-sm) !important;
}
[class*="markup_"] code {
  background: var(--yb-inset) !important;
  border: 1.5px solid var(--yb-ink) !important;
  border-radius: 6px !important;
}
[class*="markup_"] pre > code {
  border: var(--yb-border) !important;
  box-shadow: var(--yb-shadow-sm) !important;
  padding: 10px 12px !important;
}

/* Reactions */
[class*="reaction_"] {
  background: var(--yb-face) !important;
  border: 1.5px solid var(--yb-ink) !important;
  border-radius: var(--yb-radius-sm) !important;
  box-shadow: 1.5px 1.5px 0 var(--yb-ink) !important;
}
[class*="reaction_"][class*="reactionMe_"] {
  background: var(--yb-yellow) !important;
  border-color: var(--yb-ink) !important;
}
[class*="reaction_"][class*="reactionMe_"] [class*="reactionCount_"] {
  color: var(--yb-on-fill) !important;
  font-weight: 800 !important;
}

/* New Messages / Date Dividers */
[class*="divider_"][class*="isUnread_"] {
  border-color: var(--yb-coral) !important;
}
[class*="unreadPill_"] {
  background: var(--yb-coral) !important;
  color: var(--yb-on-fill) !important;
  border: 1.5px solid var(--yb-ink) !important;
  font-weight: 800 !important;
}

/* ==================== BUTTONS, INPUTS, MODALS & POPOUTS ==================== */
button[class*="lookFilled_"],
[class*="button_"][class*="filled_"] {
  border: var(--yb-border) !important;
  border-radius: var(--yb-radius-sm) !important;
  box-shadow: var(--yb-shadow-sm) !important;
  font-weight: 700 !important;
  transition: transform 80ms ease, box-shadow 80ms ease !important;
}
button[class*="lookFilled_"]:active,
[class*="button_"][class*="filled_"]:active {
  transform: translate(2px, 2px) !important;
  box-shadow: 0 0 0 var(--yb-ink) !important;
}
button[class*="lookFilled_"][class*="colorBrand_"] {
  background: var(--yb-accent) !important;
  color: var(--yb-on-fill) !important;
}
button[class*="lookFilled_"][class*="colorGreen_"] {
  background: var(--yb-green) !important;
  color: var(--yb-on-fill) !important;
}
button[class*="lookFilled_"][class*="colorRed_"] {
  background: var(--yb-coral) !important;
  color: var(--yb-on-fill) !important;
}
button[class*="lookFilled_"][class*="colorPrimary_"] {
  background: var(--yb-face) !important;
  color: var(--yb-text) !important;
}

input[class*="inputDefault_"], textarea[class*="inputDefault_"] {
  background: var(--yb-face) !important;
  border: var(--yb-border) !important;
  border-radius: var(--yb-radius-sm) !important;
  box-shadow: var(--yb-shadow-sm) !important;
}

/* Modals, Popouts, Context Menus & Tooltips */
[class*="root_"][class*="modal_"],
[class*="userPopoutOuter_"],
[class*="userProfileOuter_"],
[class*="menu_"],
[class*="popout_"][class*="container_"],
[class*="contentWrapper_"] {
  background: var(--yb-paper) !important;
  border: var(--yb-border-thick) !important;
  border-radius: var(--yb-radius-lg) !important;
  box-shadow: var(--yb-shadow-lg) !important;
}
[class*="tooltip_"] {
  background: var(--yb-yellow) !important;
  color: var(--yb-on-fill) !important;
  border: var(--yb-border) !important;
  border-radius: var(--yb-radius-sm) !important;
  box-shadow: var(--yb-shadow-sm) !important;
  font-weight: 700 !important;
}
[class*="tooltipPointer_"] {
  border-top-color: var(--yb-ink) !important;
}

/* Custom Neo-Brutalist Scrollbars */
::-webkit-scrollbar-thumb {
  background-color: var(--yb-face) !important;
  border: 2px solid var(--yb-ink) !important;
  border-radius: 6px !important;
}
::-webkit-scrollbar-thumb:hover {
  background-color: var(--yb-accent) !important;
}
"@

foreach ($tid in $targetList) {
    $info = $infoMap[$tid]
    if (-not $info) { continue }
    $p = [string]$info.path
    $ok = $false; $msg = ""
    try {
        switch ($tid) {
            "windowsTerminal" {
                if (-not $p -or -not (Test-Path -LiteralPath $p)) { throw "Windows Terminal settings.json not found" }
                Backup-Once $p
                $raw = Get-Content -LiteralPath $p -Raw -Encoding UTF8
                $obj = (Strip-JsonComments $raw) | ConvertFrom-Json
                $scheme = [ordered]@{
                    name = "Yasbrutalist"
                    background = $paper
                    foreground = $text
                    cursorColor = $slab
                    selectionBackground = $accent
                    black = $ink
                    red = $coral
                    green = $green
                    yellow = $yellow
                    blue = $accent
                    purple = $purple
                    cyan = $teal
                    white = $text
                    brightBlack = $secondary
                    brightRed = $orange
                    brightGreen = $green
                    brightYellow = $yellow
                    brightBlue = $sky
                    brightPurple = $pink
                    brightCyan = $teal
                    brightWhite = $face
                }
                $existing = @()
                if ($obj.schemes) { $existing = @($obj.schemes | Where-Object { $_.name -ne "Yasbrutalist" }) }
                $existing += [PSCustomObject]$scheme
                $obj | Add-Member -MemberType NoteProperty -Name "schemes" -Value $existing -Force
                if ($SetTerminalDefault) {
                    if (-not $obj.profiles) { $obj | Add-Member -MemberType NoteProperty -Name "profiles" -Value ([PSCustomObject]@{}) -Force }
                    if (-not $obj.profiles.defaults) { $obj.profiles | Add-Member -MemberType NoteProperty -Name "defaults" -Value ([PSCustomObject]@{}) -Force }
                    $obj.profiles.defaults | Add-Member -MemberType NoteProperty -Name "colorScheme" -Value "Yasbrutalist" -Force
                }
                Write-Utf8 -Path $p -Text ($obj | ConvertTo-Json -Depth 12)
                $ok = $true; $msg = if ($SetTerminalDefault) { "Applied 'Yasbrutalist' scheme as default" } else { "Exported 'Yasbrutalist' color scheme" }
            }
            { $_ -in @("vencord", "equicord", "vesktop", "betterDiscord") } {
                Write-Utf8 -Path $p -Text $discordCss
                $ok = $true; $msg = "Wrote Yasbrutalist.theme.css"
            }
            { $_ -in @("vscode", "cursor") } {
                if (-not $p) { throw "Settings path unavailable" }
                $obj = if (Test-Path -LiteralPath $p) {
                    Backup-Once $p
                    (Strip-JsonComments (Get-Content -LiteralPath $p -Raw -Encoding UTF8)) | ConvertFrom-Json
                } else {
                    [PSCustomObject]@{}
                }
                $colors = [ordered]@{
                    "contrastBorder" = $ink
                    "contrastActiveBorder" = $slab
                    "focusBorder" = $slab
                    "widget.border" = $ink
                    "widget.shadow" = $ink
                    "scrollbar.shadow" = $ink
                    "editor.background" = $paper
                    "editor.foreground" = $text
                    "editorLineNumber.foreground" = $secondary
                    "editorLineNumber.activeForeground" = $text
                    "editorCursor.foreground" = $slab
                    "editor.selectionHighlightBorder" = $ink
                    "editorGroup.border" = $ink
                    "editorGroupHeader.tabsBackground" = $inset
                    "editorGroupHeader.tabsBorder" = $ink
                    "editorWidget.background" = $face
                    "editorWidget.border" = $ink
                    "sideBar.background" = $inset
                    "sideBar.foreground" = $text
                    "sideBar.border" = $ink
                    "sideBarSectionHeader.background" = $face
                    "sideBarSectionHeader.foreground" = $text
                    "sideBarSectionHeader.border" = $ink
                    "activityBar.background" = $face
                    "activityBar.foreground" = $text
                    "activityBar.activeBorder" = $slab
                    "activityBar.border" = $ink
                    "activityBarBadge.background" = $slab
                    "activityBarBadge.foreground" = $onFill
                    "titleBar.activeBackground" = $inset
                    "titleBar.activeForeground" = $text
                    "titleBar.inactiveBackground" = $inset
                    "titleBar.border" = $ink
                    "statusBar.background" = $face
                    "statusBar.foreground" = $text
                    "statusBar.border" = $ink
                    "statusBarItem.remoteBackground" = $teal
                    "statusBarItem.remoteForeground" = $onFill
                    "tab.activeBackground" = $yellow
                    "tab.activeForeground" = $onFill
                    "tab.activeBorder" = $ink
                    "tab.activeBorderTop" = $slab
                    "tab.inactiveBackground" = $face
                    "tab.inactiveForeground" = $secondary
                    "tab.border" = $ink
                    "panel.background" = $inset
                    "panel.border" = $ink
                    "panelTitle.activeBorder" = $slab
                    "panelTitle.activeForeground" = $text
                    "button.background" = $accent
                    "button.foreground" = $onFill
                    "button.hoverBackground" = $slab
                    "button.border" = $ink
                    "button.secondaryBackground" = $face
                    "button.secondaryForeground" = $text
                    "badge.background" = $yellow
                    "badge.foreground" = $onFill
                    "input.background" = $face
                    "input.foreground" = $text
                    "input.border" = $ink
                    "dropdown.background" = $face
                    "dropdown.foreground" = $text
                    "dropdown.border" = $ink
                    "checkbox.background" = $face
                    "checkbox.foreground" = $text
                    "checkbox.border" = $ink
                    "list.activeSelectionBackground" = $accent
                    "list.activeSelectionForeground" = $onFill
                    "menu.background" = $face
                    "menu.foreground" = $text
                    "menu.border" = $ink
                    "menu.selectionBackground" = $yellow
                    "menu.selectionForeground" = $onFill
                    "notifications.background" = $face
                    "notifications.foreground" = $text
                    "notifications.border" = $ink
                    "quickInput.background" = $paper
                    "quickInput.foreground" = $text
                }
                $obj | Add-Member -MemberType NoteProperty -Name "workbench.colorCustomizations" -Value ([PSCustomObject]$colors) -Force
                Write-Utf8 -Path $p -Text ($obj | ConvertTo-Json -Depth 12)
                $ok = $true; $msg = "Updated neo-brutalist workbench.colorCustomizations"
            }
            "spicetify" {
                $strip = { param($h) $h.TrimStart('#') }
                $ini = @"
[Yasbrutalist]
text               = $(& $strip $text)
subtext            = $(& $strip $secondary)
main               = $(& $strip $paper)
sidebar            = $(& $strip $inset)
player             = $(& $strip $face)
card               = $(& $strip $face)
shadow             = $(& $strip $ink)
selected-row       = $(& $strip $accent)
button             = $(& $strip $accent)
button-active      = $(& $strip $slab)
button-disabled    = $(& $strip $secondary)
tab-active         = $(& $strip $yellow)
notification       = $(& $strip $green)
notification-error = $(& $strip $coral)
misc               = $(& $strip $ink)
"@
                $spicetifyCss = @"
/* Yasbrutalist ($name) — Neo-Brutalist Spicetify Theme */
:root {
  --yb-paper: $paper;
  --yb-face: $face;
  --yb-inset: $inset;
  --yb-ink: $ink;
  --yb-text: $text;
  --yb-secondary: $secondary;
  --yb-on-fill: $onFill;
  --yb-accent: $accent;
  --yb-slab: $slab;
  --yb-yellow: $yellow;
  --yb-green: $green;
  --yb-coral: $coral;
  --yb-border: 2px solid var(--yb-ink);
  --yb-shadow: 3px 3px 0 var(--yb-ink);
  --yb-shadow-sm: 2px 2px 0 var(--yb-ink);
  --yb-radius: 10px;
}

.Root__main-view,
.main-yourLibraryX-libraryContainer,
.Root__right-sidebar aside {
  border: var(--yb-border) !important;
  border-radius: var(--yb-radius) !important;
  box-shadow: var(--yb-shadow) !important;
}

.Root__now-playing-bar footer,
.main-nowPlayingBar-container {
  background: var(--yb-face) !important;
  border: var(--yb-border) !important;
  border-radius: var(--yb-radius) !important;
  box-shadow: var(--yb-shadow) !important;
}

.main-card-card {
  background: var(--yb-face) !important;
  border: var(--yb-border) !important;
  border-radius: var(--yb-radius) !important;
  box-shadow: var(--yb-shadow) !important;
  transition: transform 90ms ease, box-shadow 90ms ease !important;
}
.main-card-card:hover {
  transform: translate(-2px, -2px) !important;
  box-shadow: 5px 5px 0 var(--yb-ink) !important;
}

[data-testid="play-button"] > span,
.main-playButton-PlayButton button,
button[class*="Button-buttonPrimary"] {
  background: var(--yb-yellow) !important;
  color: var(--yb-on-fill) !important;
  border: var(--yb-border) !important;
  box-shadow: var(--yb-shadow-sm) !important;
}

input[data-testid="search-input"],
.x-searchInput-searchInputInput {
  background: var(--yb-face) !important;
  color: var(--yb-text) !important;
  border: var(--yb-border) !important;
  border-radius: var(--yb-radius) !important;
  box-shadow: var(--yb-shadow-sm) !important;
}

.main-contextMenu-menu,
.GenericModal__overlay .GenericModal {
  background: var(--yb-paper) !important;
  border: 2.5px solid var(--yb-ink) !important;
  border-radius: 12px !important;
  box-shadow: 5px 5px 0 var(--yb-ink) !important;
}

.progress-bar__bg {
  background: var(--yb-inset) !important;
  border: 1.5px solid var(--yb-ink) !important;
  height: 8px !important;
  border-radius: 6px !important;
}
.progress-bar__fg {
  background: var(--yb-slab) !important;
  border-radius: 4px !important;
}
"@
                Write-Utf8 -Path $p -Text $ini
                $userCssPath = Join-Path (Split-Path -Parent $p) "user.css"
                Write-Utf8 -Path $userCssPath -Text $spicetifyCss
                $ok = $true; $msg = "Wrote neo-brutalist color.ini & user.css"
            }
            "wezterm" {
                $toml = @"
# Yasbrutalist ($name) for WezTerm
[colors]
foreground = "$text"
background = "$paper"
cursor_bg = "$slab"
cursor_fg = "$onFill"
cursor_border = "$ink"
selection_bg = "$accent"
selection_fg = "$onFill"
ansi = ["$ink", "$coral", "$green", "$yellow", "$accent", "$purple", "$teal", "$text"]
brights = ["$secondary", "$orange", "$green", "$yellow", "$sky", "$pink", "$teal", "$face"]
"@
                Write-Utf8 -Path $p -Text $toml
                $ok = $true; $msg = "Wrote colors/yasbrutalist.toml"
            }
            "alacritty" {
                $toml = @"
# Yasbrutalist ($name) for Alacritty
[colors.primary]
background = "$paper"
foreground = "$text"

[colors.normal]
black = "$ink"
red = "$coral"
green = "$green"
yellow = "$yellow"
blue = "$accent"
magenta = "$purple"
cyan = "$teal"
white = "$text"

[colors.bright]
black = "$secondary"
red = "$orange"
green = "$green"
yellow = "$yellow"
blue = "$sky"
magenta = "$pink"
cyan = "$teal"
white = "$face"
"@
                Write-Utf8 -Path $p -Text $toml
                $ok = $true; $msg = "Wrote alacritty/yasbrutalist.toml"
            }
            "obsidian" {
                if (-not $p) {
                    throw "Set your Obsidian vault folder in Obsidian's settings first"
                }
                $obsCss = @"
/* Yasbrutalist ($name) — Full Neo-Brutalist Obsidian Snippet */
.theme-dark, .theme-light {
  --yb-paper: $paper;
  --yb-face: $face;
  --yb-inset: $inset;
  --yb-ink: $ink;
  --yb-text: $text;
  --yb-secondary: $secondary;
  --yb-on-fill: $onFill;
  --yb-accent: $accent;
  --yb-slab: $slab;
  --yb-yellow: $yellow;
  --yb-green: $green;
  --yb-coral: $coral;
  --yb-teal: $teal;

  --background-primary: var(--yb-paper);
  --background-primary-alt: var(--yb-face);
  --background-secondary: var(--yb-inset);
  --background-secondary-alt: var(--yb-inset);
  --text-normal: var(--yb-text);
  --text-muted: var(--yb-secondary);
  --interactive-accent: var(--yb-accent);
  --interactive-accent-hover: var(--yb-slab);
  --text-on-accent: var(--yb-on-fill);
  --background-modifier-border: var(--yb-ink);
  --divider-color: var(--yb-ink);
  --divider-width: 2px;
  --tab-outline-color: var(--yb-ink);
  --radius-s: 6px;
  --radius-m: 10px;
  --radius-l: 12px;
}

/* Bold active tabs */
.workspace-tab-header.is-active {
  background: var(--yb-yellow) !important;
  color: var(--yb-on-fill) !important;
  border: 2px solid var(--yb-ink) !important;
  box-shadow: 2px 2px 0 var(--yb-ink) !important;
  font-weight: 700 !important;
}
.workspace-tab-header.is-active .workspace-tab-header-inner-title,
.workspace-tab-header.is-active .workspace-tab-header-inner-icon {
  color: var(--yb-on-fill) !important;
}

/* Callouts & Blockquotes */
.callout {
  background: var(--yb-face) !important;
  border: 2px solid var(--yb-ink) !important;
  border-radius: 10px !important;
  box-shadow: 3px 3px 0 var(--yb-ink) !important;
}
.markdown-rendered blockquote {
  background: var(--yb-face);
  border: 2px solid var(--yb-ink);
  border-left: 6px solid var(--yb-slab);
  border-radius: 8px;
  box-shadow: 3px 3px 0 var(--yb-ink);
  padding: 10px 14px;
}

/* Code Blocks & Tags */
.markdown-rendered pre {
  background: var(--yb-inset) !important;
  border: 2px solid var(--yb-ink) !important;
  border-radius: 8px !important;
  box-shadow: 3px 3px 0 var(--yb-ink) !important;
}
a.tag, .cm-hashtag {
  background: var(--yb-face);
  color: var(--yb-text);
  border: 1.5px solid var(--yb-ink);
  border-radius: 6px;
  box-shadow: 1.5px 1.5px 0 var(--yb-ink);
  padding: 1px 6px;
  font-weight: 600;
}

/* Buttons, Inputs, Checkboxes, Modals & Menus */
button, button.mod-cta {
  border: 2px solid var(--yb-ink) !important;
  border-radius: 8px !important;
  box-shadow: 2px 2px 0 var(--yb-ink) !important;
  font-weight: 700 !important;
}
button.mod-cta {
  background: var(--yb-accent) !important;
  color: var(--yb-on-fill) !important;
}
button:active {
  transform: translate(1.5px, 1.5px);
  box-shadow: 0 0 0 var(--yb-ink) !important;
}
input[type="text"], input[type="search"], textarea, select {
  background: var(--yb-face) !important;
  border: 2px solid var(--yb-ink) !important;
  border-radius: 8px !important;
  box-shadow: 2px 2px 0 var(--yb-ink) !important;
}
input[type="checkbox"] {
  border: 2px solid var(--yb-ink) !important;
  border-radius: 4px !important;
}
input[type="checkbox"]:checked {
  background-color: var(--yb-green) !important;
  border-color: var(--yb-ink) !important;
}
.modal, .menu, .popover, .prompt {
  background: var(--yb-paper) !important;
  border: 2.5px solid var(--yb-ink) !important;
  border-radius: 12px !important;
  box-shadow: 5px 5px 0 var(--yb-ink) !important;
}
"@
                Write-Utf8 -Path $p -Text $obsCss
                $ok = $true; $msg = "Wrote neo-brutalist .obsidian/snippets/yasbrutalist.css"
            }
            "universal" {
                $css = @"
/* Yasbrutalist Neo-Brutalist Theme Export: $name */
:root {
  --yb-paper: $paper;
  --yb-face: $face;
  --yb-inset: $inset;
  --yb-ink: $ink;
  --yb-text: $text;
  --yb-secondary: $secondary;
  --yb-on-fill: $onFill;
  --yb-accent: $accent;
  --yb-slab: $slab;
  --yb-yellow: $yellow;
  --yb-green: $green;
  --yb-pink: $pink;
  --yb-purple: $purple;
  --yb-coral: $coral;
  --yb-sky: $sky;
  --yb-teal: $teal;
  --yb-orange: $orange;
  --yb-border: 2px solid var(--yb-ink);
  --yb-shadow-sm: 2px 2px 0 var(--yb-ink);
  --yb-shadow: 3px 3px 0 var(--yb-ink);
  --yb-shadow-lg: 5px 5px 0 var(--yb-ink);
  --yb-radius: 10px;
}

.yb-card {
  background: var(--yb-face);
  color: var(--yb-text);
  border: var(--yb-border);
  border-radius: var(--yb-radius);
  box-shadow: var(--yb-shadow);
}

.yb-btn {
  background: var(--yb-face);
  color: var(--yb-text);
  border: var(--yb-border);
  border-radius: 8px;
  box-shadow: var(--yb-shadow-sm);
  font-weight: 700;
  cursor: pointer;
}
.yb-btn:active {
  transform: translate(2px, 2px);
  box-shadow: 0 0 0 var(--yb-ink);
}
.yb-btn-accent {
  background: var(--yb-accent);
  color: var(--yb-on-fill);
}
.yb-badge {
  background: var(--yb-yellow);
  color: var(--yb-on-fill);
  border: 1.5px solid var(--yb-ink);
  border-radius: 6px;
  font-weight: 800;
}
.yb-input {
  background: var(--yb-face);
  color: var(--yb-text);
  border: var(--yb-border);
  border-radius: 8px;
  box-shadow: var(--yb-shadow-sm);
}
"@
                Write-Utf8 -Path (Join-Path $ExportDir "yasbrutalist-theme.css") -Text $css
                Write-Utf8 -Path (Join-Path $ExportDir "yasbrutalist-theme.json") -Text ($t | ConvertTo-Json -Depth 4)
                $ok = $true; $msg = "Wrote neo-brutalist CSS & JSON to exports folder"
            }
        }
    } catch {
        $ok = $false; $msg = $_.Exception.Message
    }
    $results.Add([ordered]@{ id = $tid; ok = $ok; message = $msg; path = $p })
}

$out = [ordered]@{
    ok = $true
    action = "export"
    theme = $name
    exportDir = $ExportDir
    results = @($results.ToArray())
}
[Console]::Out.WriteLine(($out | ConvertTo-Json -Depth 5 -Compress))
