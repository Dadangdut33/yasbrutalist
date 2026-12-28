param(
    [ValidateSet('inspect', 'check', 'update', 'rollback', 'reload')][string]$Action = 'inspect',
    [ValidateSet('release', 'main')][string]$Channel = 'release',
    [string]$Repo = 'Dadangdut33/yasbrutalist',
    [string]$TargetDir = ''
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

function Resolve-TargetDir {
    if ($TargetDir -and (Test-Path -LiteralPath $TargetDir)) { return (Resolve-Path -LiteralPath $TargetDir).Path }
    try {
        $yasbc = Get-Command yasbc -ErrorAction SilentlyContinue
        if ($yasbc) {
            $out = (& $yasbc.Source -c 2>$null | Out-String).Trim()
            if ($out -and (Test-Path -LiteralPath $out)) { return $out }
        }
    } catch {}
    $here = Resolve-Path (Join-Path $PSScriptRoot '..\..')
    return $here.Path
}

function Get-BackupRoot {
    $local = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { Join-Path $env:USERPROFILE 'AppData\Local' }
    return (Join-Path $local 'Yasbrutalist\backups')
}

function Get-Backups {
    $root = Get-BackupRoot
    if (-not (Test-Path -LiteralPath $root)) { return @() }
    return @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue |
        Sort-Object -Property LastWriteTimeUtc, Name -Descending)
}

function Copy-ShellPayload {
    param([string]$SourceRoot, [string]$DestRoot, [string]$BackupTag)
    $entries = @('widgets', 'layouts', 'themes', 'manifest.json', 'changelog.json', '.github/FUNDING.yml')
    $backupDir = Join-Path (Get-BackupRoot) ((Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + $BackupTag)
    $backedUp = 0
    $copied = 0
    foreach ($entry in $entries) {
        $src = Join-Path $SourceRoot $entry
        if (-not (Test-Path -LiteralPath $src)) { continue }
        if (Test-Path -LiteralPath $src -PathType Container) {
            Get-ChildItem -LiteralPath $src -Recurse -File | Sort-Object @{ Expression = {
                $r = $_.FullName.Substring($SourceRoot.Length).TrimStart('\', '/').Replace('\', '/').ToLowerInvariant()
                if ($r.StartsWith('widgets/brutskin/')) { 0 }
                elseif ($r.StartsWith('widgets/brutkit/')) { 1 }
                elseif ($r.StartsWith('widgets/brutshell/')) { 2 }
                elseif ($r.StartsWith('themes/')) { 3 }
                elseif ($r.StartsWith('widgets/')) { 4 }
                elseif ($r.StartsWith('layouts/')) { 5 }
                else { 6 }
            }}, FullName | ForEach-Object {
                $rel = $_.FullName.Substring($SourceRoot.Length).TrimStart('\', '/')
                $dst = Join-Path $DestRoot $rel
                if (Test-Path -LiteralPath $dst) {
                    $same = $false
                    try {
                        $same = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash
                    } catch {}
                    if ($same) { return }
                    $bDst = Join-Path $backupDir $rel
                    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $bDst) | Out-Null
                    Copy-Item -LiteralPath $dst -Destination $bDst -Force
                    $backedUp++
                }
                New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
                Copy-Item -LiteralPath $_.FullName -Destination $dst -Force
                $copied++
            }
        } else {
            $dst = Join-Path $DestRoot $entry
            $same = $false
            if (Test-Path -LiteralPath $dst) {
                try {
                    $same = (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash
                } catch {}
            }
            if (-not $same) {
                if (Test-Path -LiteralPath $dst) {
                    $bDst = Join-Path $backupDir $entry
                    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $bDst) | Out-Null
                    Copy-Item -LiteralPath $dst -Destination $bDst -Force
                    $backedUp++
                }
                New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
                Copy-Item -LiteralPath $src -Destination $dst -Force
                $copied++
            }
        }
    }
    return @{ copied = $copied; backedUp = $backedUp; backupDir = if ($backedUp -gt 0) { $backupDir } else { '' } }
}

$dest = Resolve-TargetDir
$manifestPath = Join-Path $dest 'manifest.json'
$metaPath = Join-Path $dest '.yasbrutalist-install.json'
$manifest = $null
if (Test-Path -LiteralPath $manifestPath) {
    try { $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json } catch {}
}
$meta = $null
if (Test-Path -LiteralPath $metaPath) {
    try { $meta = Get-Content -LiteralPath $metaPath -Raw | ConvertFrom-Json } catch {}
}

$shellVersion = if ($manifest -and $manifest.shellVersion) { [string]$manifest.shellVersion } else { 'unknown' }
$pkgVersion = if ($manifest -and $null -ne $manifest.version) { [int]$manifest.version } else { 0 }

if ($Action -eq 'inspect') {
    $source = 'Manual / Local'
    $installedAt = ''
    $commit = ''
    if ($meta -and $meta.source) {
        $source = [string]$meta.source
        if ($meta.installedAt) { $installedAt = [string]$meta.installedAt }
        if ($meta.commit) { $commit = [string]$meta.commit }
    } elseif (Test-Path -LiteralPath (Join-Path $dest '.git')) {
        $source = 'Git checkout'
    }
    $backups = Get-Backups
    ConvertTo-Json -Compress -InputObject @{
        ok             = $true
        shellVersion   = $shellVersion
        packageVersion = $pkgVersion
        installDir     = $dest
        source         = $source
        installedAt    = $installedAt
        commit         = $commit
        backupCount    = $backups.Count
        latestBackup   = if ($backups.Count -gt 0) { $backups[0].Name } else { '' }
        hasUvx         = [bool](Get-Command uvx -ErrorAction SilentlyContinue)
        hasPipx        = [bool](Get-Command pipx -ErrorAction SilentlyContinue)
        hasYasbc       = [bool](Get-Command yasbc -ErrorAction SilentlyContinue)
    }
    exit 0
}

if ($Action -eq 'reload') {
    $yasbc = Get-Command yasbc -ErrorAction SilentlyContinue
    if (-not $yasbc) {
        ConvertTo-Json -Compress -InputObject @{ ok = $false; error = 'yasbc was not found on PATH.' }
        exit 0
    }
    & $yasbc.Source reload 2>&1 | Out-Null
    ConvertTo-Json -Compress -InputObject @{ ok = $true; message = 'Reloaded YASB.' }
    exit 0
}

if ($Action -eq 'check') {
    $headers = @{ 'User-Agent' = 'Yasbrutalist-Updater/1.0'; 'Accept' = 'application/vnd.github+json' }
    $relTag = ''
    $relUrl = ''
    $relAsset = ''
    $hasRelease = $false
    try {
        $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers $headers -TimeoutSec 10
        if ($rel -and $rel.tag_name) {
            $hasRelease = $true
            $relTag = [string]$rel.tag_name
            $relUrl = [string]$rel.html_url
            $zip = @($rel.assets | Where-Object { $_.name -like '*.zip' } | Select-Object -First 1)
            if ($zip.Count -gt 0) { $relAsset = [string]$zip[0].browser_download_url }
        }
    } catch {}
    $mainSha = ''
    $mainDate = ''
    try {
        $br = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/commits/main" -Headers $headers -TimeoutSec 10
        if ($br -and $br.sha) {
            $mainSha = ([string]$br.sha).Substring(0, 7)
            if ($br.commit -and $br.commit.committer -and $br.commit.committer.date) {
                $mainDate = [string]$br.commit.committer.date
            }
        }
    } catch {}
    $msg = if ($hasRelease) {
        "Latest release: $relTag (installed v$shellVersion)."
    } elseif ($mainSha) {
        "No public stable release yet. Latest main commit: $mainSha (installed v$shellVersion)."
    } else {
        "Could not reach GitHub releases (repository may be private or offline)."
    }
    ConvertTo-Json -Compress -InputObject @{
        ok            = $true
        installed     = $shellVersion
        hasRelease    = $hasRelease
        latestRelease = $relTag
        releaseUrl    = $relUrl
        releaseAsset  = $relAsset
        mainCommit    = $mainSha
        mainDate      = $mainDate
        message       = $msg
    }
    exit 0
}

if ($Action -eq 'rollback') {
    $backups = Get-Backups
    if ($backups.Count -eq 0) {
        ConvertTo-Json -Compress -InputObject @{ ok = $false; error = 'No backups found under %LOCALAPPDATA%\Yasbrutalist\backups.' }
        exit 0
    }
    $latest = $backups[0]
    $safetyDir = Join-Path (Get-BackupRoot) ((Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-pre-rollback')
    $restored = 0
    Get-ChildItem -LiteralPath $latest.FullName -Recurse -File | ForEach-Object {
        $rel = $_.FullName.Substring($latest.FullName.Length).TrimStart('\', '/')
        $dst = Join-Path $dest $rel
        if (Test-Path -LiteralPath $dst) {
            $sDst = Join-Path $safetyDir $rel
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $sDst) | Out-Null
            Copy-Item -LiteralPath $dst -Destination $sDst -Force
        }
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
        Copy-Item -LiteralPath $_.FullName -Destination $dst -Force
        $restored++
    }
    ConvertTo-Json -Compress -InputObject @{
        ok            = $true
        restoredFiles = $restored
        backupName    = $latest.Name
        message       = "Restored $restored file(s) from $($latest.Name). Click Reload YASB to apply."
    }
    exit 0
}

if ($Action -eq 'update') {
    $headers = @{ 'User-Agent' = 'Yasbrutalist-Updater/1.0' }
    $downloadUrl = ''
    $sourceLabel = 'In-app updater'
    $commitRef = ''
    if ($Channel -eq 'release') {
        try {
            $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers $headers -TimeoutSec 12
            $zip = @($rel.assets | Where-Object { $_.name -like '*.zip' } | Select-Object -First 1)
            if ($zip.Count -gt 0) {
                $downloadUrl = [string]$zip[0].browser_download_url
                $sourceLabel = "In-app updater ($($rel.tag_name))"
            } elseif ($rel.zipball_url) {
                $downloadUrl = [string]$rel.zipball_url
                $sourceLabel = "In-app updater ($($rel.tag_name))"
            }
        } catch {}
    }
    if (-not $downloadUrl -and $Channel -eq 'main') {
        $downloadUrl = "https://github.com/$Repo/archive/refs/heads/main.zip"
        $sourceLabel = 'In-app updater (main)'
    }
    if (-not $downloadUrl) {
        ConvertTo-Json -Compress -InputObject @{
            ok    = $false
            error = 'No downloadable stable release was found on GitHub. Try the Development (main) channel or use uvx/pipx.'
        }
        exit 0
    }
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('yb-update-' + [guid]::NewGuid().ToString('N'))
    $zipFile = Join-Path $tmp 'package.zip'
    $extDir = Join-Path $tmp 'extract'
    try {
        New-Item -ItemType Directory -Force -Path $extDir | Out-Null
        Invoke-WebRequest -Uri $downloadUrl -Headers $headers -OutFile $zipFile -TimeoutSec 30 -UseBasicParsing
        Expand-Archive -LiteralPath $zipFile -DestinationPath $extDir -Force
        $payloadRoot = $extDir
        if (-not (Test-Path -LiteralPath (Join-Path $payloadRoot 'manifest.json'))) {
            $sub = @(Get-ChildItem -LiteralPath $extDir -Directory | Select-Object -First 1)
            if ($sub.Count -gt 0 -and (Test-Path -LiteralPath (Join-Path $sub[0].FullName 'manifest.json'))) {
                $payloadRoot = $sub[0].FullName
            }
        }
        if (-not (Test-Path -LiteralPath (Join-Path $payloadRoot 'layouts\neobrutal.qml'))) {
            throw 'Downloaded archive does not contain a valid Yasbrutalist shell.'
        }
        $res = Copy-ShellPayload -SourceRoot $payloadRoot -DestRoot $dest -BackupTag 'inapp'
        $newManifest = Get-Content -LiteralPath (Join-Path $payloadRoot 'manifest.json') -Raw | ConvertFrom-Json
        $newVer = if ($newManifest.shellVersion) { [string]$newManifest.shellVersion } else { $shellVersion }
        $metaObj = @{
            source      = $sourceLabel
            channel     = $Channel
            version     = $newVer
            installedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
            repo        = $Repo
            commit      = $commitRef
        }
        Set-Content -LiteralPath $metaPath -Value (ConvertTo-Json -InputObject $metaObj -Depth 4) -Encoding UTF8
        $msg = if ($res.copied -eq 0) {
            "Already up to date (v$newVer). Your config.yaml is unchanged."
        } else {
            "Updated $($res.copied) file(s) to v$newVer. Your config.yaml was preserved. Click Reload YASB to load changes."
        }
        ConvertTo-Json -Compress -InputObject @{
            ok           = $true
            updatedFiles = $res.copied
            backedUp     = $res.backedUp
            backupDir    = $res.backupDir
            version      = $newVer
            source       = $sourceLabel
            message      = $msg
        }
    } catch {
        ConvertTo-Json -Compress -InputObject @{
            ok    = $false
            error = "Update failed: $($_.Exception.Message)"
        }
    } finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
    exit 0
}
