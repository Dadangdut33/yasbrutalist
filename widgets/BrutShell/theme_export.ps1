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
        [ordered]@{ id = "vencord"; name = "Vencord (Discord)"; category = "Discord"; detected = ($customPaths.ContainsKey("vencord") -or (Test-Path -LiteralPath $vencordDir)); customPath = $customPaths.ContainsKey("vencord"); path = $vencordPath; desc = "Writes Yasbrutalist.theme.css into Vencord themes" },
        [ordered]@{ id = "equicord"; name = "Equicord (Discord)"; category = "Discord"; detected = ($customPaths.ContainsKey("equicord") -or (Test-Path -LiteralPath $equicordDir)); customPath = $customPaths.ContainsKey("equicord"); path = $equicordPath; desc = "Writes Yasbrutalist.theme.css into Equicord themes" },
        [ordered]@{ id = "vesktop"; name = "Vesktop (Discord)"; category = "Discord"; detected = ($customPaths.ContainsKey("vesktop") -or (Test-Path -LiteralPath $vesktopDir)); customPath = $customPaths.ContainsKey("vesktop"); path = $vesktopPath; desc = "Writes Yasbrutalist.theme.css into Vesktop themes" },
        [ordered]@{ id = "betterDiscord"; name = "BetterDiscord"; category = "Discord"; detected = ($customPaths.ContainsKey("betterDiscord") -or (Test-Path -LiteralPath $bdDir)); customPath = $customPaths.ContainsKey("betterDiscord"); path = $bdPath; desc = "Writes Yasbrutalist.theme.css into BetterDiscord themes" },
        [ordered]@{ id = "vscode"; name = "VS Code"; category = "Editor"; detected = ($customPaths.ContainsKey("vscode") -or (Test-Path -LiteralPath (Split-Path -Parent $vscodeSettings))); customPath = $customPaths.ContainsKey("vscode"); path = $vscodeSettings; desc = "Updates workbench.colorCustomizations in settings.json" },
        [ordered]@{ id = "cursor"; name = "Cursor"; category = "Editor"; detected = ($customPaths.ContainsKey("cursor") -or (Test-Path -LiteralPath (Split-Path -Parent $cursorSettings))); customPath = $customPaths.ContainsKey("cursor"); path = $cursorSettings; desc = "Updates workbench.colorCustomizations in Cursor settings.json" },
        [ordered]@{ id = "spicetify"; name = "Spicetify (Spotify)"; category = "Music"; detected = ($customPaths.ContainsKey("spicetify") -or (Test-Path -LiteralPath $spicetifyDir)); customPath = $customPaths.ContainsKey("spicetify"); path = $spicetifyPath; desc = "Generates Spicetify Themes/Yasbrutalist/color.ini" },
        [ordered]@{ id = "wezterm"; name = "WezTerm"; category = "Terminal"; detected = $wezInstalled; customPath = $customPaths.ContainsKey("wezterm"); path = $wezPath; desc = "Writes wezterm colors/yasbrutalist.toml" },
        [ordered]@{ id = "alacritty"; name = "Alacritty"; category = "Terminal"; detected = $alacInstalled; customPath = $customPaths.ContainsKey("alacritty"); path = $alacPath; desc = "Writes alacritty/yasbrutalist.toml import file" },
        [ordered]@{ id = "obsidian"; name = "Obsidian Snippet"; category = "Notes"; detected = $obsInstalled; customPath = $customPaths.ContainsKey("obsidian"); path = $obsPath; desc = "Writes a CSS snippet inside your Obsidian vault" },
        [ordered]@{ id = "universal"; name = "Universal CSS & JSON"; category = "Files"; detected = $true; customPath = $customPaths.ContainsKey("universal"); path = $ExportDir; desc = "Exports yasbrutalist-theme.css & .json for any app" }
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
                if ($p -and (Test-Path -LiteralPath $p)) {
                    Remove-Item -LiteralPath $p -Force
                    $ok = $true; $msg = "Removed color.ini"
                } else { $ok = $true; $msg = "Already clean" }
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
 * @version 1.0.0
 * @description Auto-exported neo-brutalist theme synced from Yasbrutalist ($name).
 */

:root, .theme-dark, .theme-light {
  --bg-overlay-app-frame: $inset;
  --background-primary: $paper;
  --background-secondary: $face;
  --background-secondary-alt: $inset;
  --background-tertiary: $inset;
  --background-floating: $face;
  --background-modifier-hover: color-mix(in srgb, $accent 18%, transparent);
  --background-modifier-selected: color-mix(in srgb, $accent 28%, transparent);
  --background-modifier-accent: $ink;
  --channeltextarea-background: $face;
  --text-normal: $text;
  --text-muted: $secondary;
  --header-primary: $text;
  --header-secondary: $secondary;
  --interactive-normal: $text;
  --interactive-hover: $accent;
  --interactive-active: $text;
  --brand-experiment: $accent;
  --brand-experiment-560: $slab;
  --status-positive-background: $green;
  --status-warning-background: $yellow;
  --status-danger-background: $coral;
}

/* Neo-brutalist crisp ink outlines */
[class*="sidebar_"], [class*="chatContent_"], [class*="panels_"], [class*="modal_"] {
  border-color: $ink !important;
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
                    "editor.background" = $paper
                    "editor.foreground" = $text
                    "sideBar.background" = $inset
                    "sideBar.foreground" = $text
                    "sideBar.border" = $ink
                    "activityBar.background" = $face
                    "activityBar.foreground" = $text
                    "activityBar.border" = $ink
                    "activityBarBadge.background" = $accent
                    "activityBarBadge.foreground" = $onFill
                    "titleBar.activeBackground" = $inset
                    "titleBar.activeForeground" = $text
                    "titleBar.border" = $ink
                    "statusBar.background" = $face
                    "statusBar.foreground" = $text
                    "statusBar.border" = $ink
                    "tab.activeBackground" = $face
                    "tab.activeForeground" = $text
                    "tab.activeBorderTop" = $slab
                    "tab.inactiveBackground" = $inset
                    "panel.background" = $inset
                    "panel.border" = $ink
                    "focusBorder" = $accent
                    "button.background" = $accent
                    "button.foreground" = $onFill
                }
                $obj | Add-Member -MemberType NoteProperty -Name "workbench.colorCustomizations" -Value ([PSCustomObject]$colors) -Force
                Write-Utf8 -Path $p -Text ($obj | ConvertTo-Json -Depth 12)
                $ok = $true; $msg = "Updated workbench.colorCustomizations"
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
                Write-Utf8 -Path $p -Text $ini
                $ok = $true; $msg = "Wrote Spicetify color.ini"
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
/* Yasbrutalist ($name) Obsidian Snippet */
.theme-dark, .theme-light {
  --background-primary: $paper;
  --background-primary-alt: $face;
  --background-secondary: $inset;
  --background-secondary-alt: $inset;
  --text-normal: $text;
  --text-muted: $secondary;
  --interactive-accent: $accent;
  --background-modifier-border: $ink;
}
"@
                Write-Utf8 -Path $p -Text $obsCss
                $ok = $true; $msg = "Wrote .obsidian/snippets/yasbrutalist.css"
            }
            "universal" {
                $css = @"
/* Yasbrutalist Theme Export: $name */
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
}
"@
                Write-Utf8 -Path (Join-Path $ExportDir "yasbrutalist-theme.css") -Text $css
                Write-Utf8 -Path (Join-Path $ExportDir "yasbrutalist-theme.json") -Text ($t | ConvertTo-Json -Depth 4)
                $ok = $true; $msg = "Wrote CSS & JSON to exports folder"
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
