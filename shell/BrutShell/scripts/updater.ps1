param(
    [ValidateSet('inspect', 'check', 'update', 'backup', 'restore', 'rollback', 'readSettings', 'migrate', 'reload')][string]$Action = 'inspect',
    [ValidateSet('release', 'nightly', 'main')][string]$Channel = 'release',
    [string]$Repo = 'Dadangdut33/yasbrutalist',
    [string]$Revision = '',
    [string]$TargetDir = '',
    [switch]$IncludeConfig,
    [string]$StarterBase64 = '',
    [switch]$SkipInventory,
    [switch]$StreamProgress
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

function Write-StepProgress([int]$Percent, [string]$Step, [string]$Detail = '') {
    if (!$StreamProgress) { return }
    $p = [Math]::Max(0, [Math]::Min(100, $Percent))
    $line = ConvertTo-Json -Compress -InputObject ([ordered]@{
        progress = $true
        percent  = $p
        step     = $Step
        detail   = $Detail
    })
    [Console]::Out.WriteLine($line)
    [Console]::Out.Flush()
}

$progressCallback = if ($StreamProgress) {
    { param([int]$pct, [string]$step, [string]$detail) Write-StepProgress $pct $step $detail }
} else { $null }

function Download-WithProgress([string]$Uri, [string]$OutFile, [int]$PctStart = 15, [int]$PctEnd = 55) {
    if (!$StreamProgress) {
        Invoke-WebRequest -Uri $Uri -Headers @{ 'User-Agent' = 'Yasbrutalist-Updater/1.0' } -OutFile $OutFile -TimeoutSec 30 -UseBasicParsing
        return
    }
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
    $req = [System.Net.HttpWebRequest]::Create($Uri)
    $req.UserAgent = 'Yasbrutalist-Updater/1.0'
    $req.Timeout = 30000
    $req.ReadWriteTimeout = 30000
    $req.AllowAutoRedirect = $true
    $resp = $req.GetResponse()
    try {
        $total = $resp.ContentLength
        $inStream = $resp.GetResponseStream()
        $outStream = [IO.File]::Create($OutFile)
        try {
            $buf = New-Object byte[] 65536
            [long]$done = 0
            $lastPct = -1
            $sw = [Diagnostics.Stopwatch]::StartNew()
            Write-StepProgress $PctStart 'Downloading update package…' 'Connecting to GitHub…'
            while (($read = $inStream.Read($buf, 0, $buf.Length)) -gt 0) {
                $outStream.Write($buf, 0, $read)
                $done += $read
                $doneMb = [Math]::Round($done / 1MB, 2)
                if ($total -gt 0) {
                    $totalMb = [Math]::Round($total / 1MB, 2)
                    $pct = [int][Math]::Round($PctStart + ($PctEnd - $PctStart) * [Math]::Min(1.0, ($done / [double]$total)))
                    if ($pct -ne $lastPct -or $sw.ElapsedMilliseconds -ge 250) {
                        $lastPct = $pct
                        $sw.Restart()
                        Write-StepProgress $pct 'Downloading update package…' ("{0:0.00} / {1:0.00} MB" -f $doneMb, $totalMb)
                    }
                } elseif ($sw.ElapsedMilliseconds -ge 250) {
                    $sw.Restart()
                    $estPct = [Math]::Min($PctEnd - 2, $PctStart + [int]([Math]::Min(35, $done / 150000)))
                    Write-StepProgress $estPct 'Downloading update package…' ("{0:0.00} MB downloaded" -f $doneMb)
                }
            }
            Write-StepProgress $PctEnd 'Download complete' ("{0:0.00} MB downloaded" -f ([Math]::Round($done / 1MB, 2)))
        } finally {
            $outStream.Dispose()
            $inStream.Dispose()
        }
    } finally {
        $resp.Dispose()
    }
}

function Resolve-TargetDir {
    if ($TargetDir) { return [IO.Path]::GetFullPath((Resolve-Path -LiteralPath $TargetDir -ErrorAction Stop).Path).TrimEnd('\', '/') }
    try {
        $yasbc = Get-Command yasbc -ErrorAction SilentlyContinue
        if ($yasbc) {
            $out = (& $yasbc.Source -c 2>$null | Out-String).Trim()
            if ($out -and (Test-Path -LiteralPath $out)) { return [IO.Path]::GetFullPath($out).TrimEnd('\', '/') }
        }
    } catch {}
    $here = Resolve-Path (Join-Path $PSScriptRoot '..\..\..')
    return [IO.Path]::GetFullPath($here.Path).TrimEnd('\', '/')
}

function Get-BackupRoot([string]$DestRoot) {
    if ($DestRoot) {
        $parent = Split-Path -Parent $DestRoot
        if ($parent) { return (Join-Path $parent 'yasb-backups') }
    }
    return (Join-Path $env:USERPROFILE '.config\yasb-backups')
}

. (Join-Path $PSScriptRoot 'backup_store.ps1')

. (Join-Path $PSScriptRoot 'payload_io.ps1')

function Start-TransferWorker($Snapshot, [string]$Mode) {
    $worker = Join-Path $snapshot.path 'addon_transfer.ps1'
    [IO.File]::Copy((Join-Path $PSScriptRoot 'addon_transfer.ps1'), $worker)
    [IO.File]::Copy((Join-Path $PSScriptRoot 'snapshot_io.ps1'), (Join-Path $snapshot.path 'snapshot_io.ps1'))
    Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -WorkingDirectory $snapshot.path -ArgumentList @(
        '-NoProfile','-NonInteractive','-ExecutionPolicy','Bypass','-File',('"' + $worker + '"'),
        '-Mode',$Mode,'-LauncherPid',$PID)
    return @{ok=$true; pending=$true; message="Backup saved as $($snapshot.name). YASB will restart. Check Backups for the result."}
}

$dest = Resolve-TargetDir
$backupRootPath = Get-BackupRoot $dest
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
    Write-StepProgress 10 'Inspecting installation…' 'Reading manifest and install metadata'
    $source = 'Manual / Local'
    if ($manifest.source) { $source = 'yasbc addons' }
    $installedAt = ''
    $commit = ''
    if ($meta -and $meta.source) {
        $source = [string]$meta.source
        if ($meta.installedAt) { $installedAt = [string]$meta.installedAt }
        if ($meta.commit) { $commit = [string]$meta.commit }
    } elseif (Test-Path -LiteralPath (Join-Path $dest '.git')) {
        $source = 'Git checkout'
    }
    $starter = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($StarterBase64))
    $allBackups = @(if (!$SkipInventory) { Get-BackupInventory $dest $starter -OnProgress:$progressCallback })
    Write-StepProgress 100 'Inspection complete' ''
    $available = @($allBackups | Where-Object { !$_.issue -and $_.fileCount -gt 0 })
    $publicBackups = @($allBackups | ForEach-Object {
        [ordered]@{
            name      = $_.name
            kind      = $_.kind
            shell     = $_.shell
            date      = $_.date
            fileCount = $_.fileCount
            hasConfig = $_.hasConfig
            isZip     = $_.isZip
            hasSettings = $_.hasSettings
            starter = $_.starter
            barCount = $_.barCount
            hasShell = $_.hasShell
            issue = $_.issue
        }
    })
    ConvertTo-Json -Compress -Depth 6 -InputObject ([ordered]@{
        ok             = $true
        shellVersion   = $shellVersion
        packageVersion = $pkgVersion
        installDir     = $dest
        backupDir      = $backupRootPath
        source         = $source
        installedAt    = $installedAt
        commit         = $commit
        channel        = [string]$meta.channel
        backupCount    = $allBackups.Count
        latestBackup   = if ($available.Count) { $available[0].name } else { '' }
        backups        = @($publicBackups)
        nativeInstall   = [bool]$manifest.source
        hasYasbc       = [bool](Get-Command yasbc -ErrorAction SilentlyContinue)
    })
    exit 0
}

if ($Action -eq 'backup') {
    try {
        $res = New-FullBackup -DestRoot $dest -Tag 'manual' -OnProgress:$progressCallback -PctStart 10 -PctEnd 95
        Write-StepProgress 100 'Backup saved' "$($res.fileCount) files saved"
        ConvertTo-Json -Compress -InputObject @{
            ok         = $true
            backupName = $res.name
            backupDir  = $res.path
            fileCount  = $res.fileCount
            message    = "Saved backup $($res.name) ($($res.fileCount) files) to $backupRootPath."
        }
    } catch {
        ConvertTo-Json -Compress -InputObject @{ ok = $false; error = "Backup failed: $($_.Exception.Message)" }
    }
    exit 0
}

if ($Action -eq 'reload') {
    Write-StepProgress 50 'Reloading YASB…' 'Sending reload command to yasbc'
    $yasbc = Get-Command yasbc -ErrorAction SilentlyContinue
    if (-not $yasbc) {
        ConvertTo-Json -Compress -InputObject @{ ok = $false; error = 'yasbc was not found on PATH.' }
        exit 0
    }
    & $yasbc.Source reload 2>&1 | Out-Null
    Write-StepProgress 100 'Reload requested' ''
    ConvertTo-Json -Compress -InputObject @{ ok = ($LASTEXITCODE -eq 0); message = 'Reload requested.' }
    exit 0
}

if ($Action -eq 'check') {
    Write-StepProgress 20 'Checking GitHub for updates…' "Querying $Repo ($Channel)"
    $headers = @{
        'User-Agent'    = 'Yasbrutalist-Updater/1.0'
        'Accept'        = 'application/vnd.github+json'
        'Cache-Control' = 'no-cache'
    }
    try {
        if ($Channel -eq 'release') {
            $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers $headers -TimeoutSec 12
            Write-StepProgress 85 'Reading release details…' ([string]$rel.tag_name)
            if (!$rel.tag_name) { throw 'No stable version was returned.' }
            # The release body includes installation instructions after the notes.
            $notes = (([string]$rel.body -split '(?m)^(?:\*\*Full Changelog\*\*|## Install |## Downloads)', 2)[0]).Trim()
            $result = @{ ok = $true; revision = [string]$rel.tag_name; notes = $notes }
        } else {
            $head = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/commits/nightly" -Headers $headers -TimeoutSec 12
            Write-StepProgress 70 'Reading latest nightly commit…' ''
            $sha = [string]($head.sha | Select-Object -First 1)
            if ($sha -notmatch '^[a-f0-9]{40}$') { throw 'No nightly build was returned.' }
            $compareStatus = ''
            $aheadBy = 0
            $installedSha = if ($meta -and $meta.commit) { [string]$meta.commit } else { '' }
            if ($installedSha -match '^[a-f0-9]{40}$') {
                if ($installedSha -eq $sha) {
                    $compareStatus = 'identical'
                } else {
                    Write-StepProgress 85 'Comparing with installed commit…' ''
                    try {
                        $cmp = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/compare/$installedSha...$sha" -Headers $headers -TimeoutSec 10
                        $compareStatus = [string]$cmp.status
                        if ($null -ne $cmp.ahead_by) { $aheadBy = [int]$cmp.ahead_by }
                    } catch {
                        # Installed commit may not exist on GitHub yet (e.g. local build) or rate limited.
                        $compareStatus = ''
                    }
                }
            }
            $result = @{
                ok            = $true
                revision      = $sha
                compareStatus = $compareStatus
                aheadBy       = $aheadBy
            }
        }
        Write-StepProgress 100 'Check complete' ''
    } catch {
        $message = if ($Channel -eq 'release' -and $_.Exception.Response.StatusCode -eq 404) {
            'No stable release is available from this repository. You can check Nightly separately.'
        } else { 'Could not check GitHub. Try again later.' }
        $result = @{ ok = $false; error = $message }
    }
    ConvertTo-Json -Compress -InputObject $result
    exit 0
}

if ($Action -in @('rollback','restore','readSettings')) {
    try {
        Write-StepProgress 5 'Locating backup snapshot…' $Revision
        $entry = Get-BackupInventory $dest | Where-Object { (!$Revision -and !$_.issue) -or $_.name -eq $Revision } | Select-Object -First 1
        if (!$entry) { throw 'Backup not found. Refresh and try again.' }
        if ($entry.issue) { throw $entry.issue }
        if ($Action -eq 'readSettings') {
            Write-StepProgress 45 'Verifying saved settings…' $entry.name
            $raw = Read-BackupSettings $entry
            if (!$raw.StartsWith('# Yasbrutalist v1 ')) { throw 'This backup has no Yasbrutalist settings.' }
            Write-StepProgress 100 'Settings loaded' $entry.name
            $result = @{ok=$true; configText=$raw; backupName=$entry.name}
        } else {
            $result = Restore-Snapshot $entry $dest -WithConfig:$IncludeConfig -OnProgress:$progressCallback
        }
        ConvertTo-Json -Compress -InputObject $result
    } catch {
        ConvertTo-Json -Compress -InputObject @{ok=$false; error="Restore failed. $($_.Exception.Message)"}
    }
    exit 0
}

# Run outside the active config. The native addon installer can stop this QML host
# and replace every script in it, including the updater itself.
# Stable updates prioritize yasbc whenever yasbc manages this active config folder
# (including when switching back from a Nightly ZIP install whose manifest has no source).
$useNativeTransfer = $Action -eq 'migrate'
$nativeCli = $null
if (!$useNativeTransfer -and $Action -eq 'update' -and $Channel -eq 'release' -and !$TargetDir -and $Repo -eq 'Dadangdut33/yasbrutalist' -and $manifest.id -eq 'dadangdut33.yasbrutalist') {
    $nativeCli = Get-Command yasbc.exe -CommandType Application -ErrorAction SilentlyContinue
    if ($nativeCli) {
        try {
            $activeDir = (& $nativeCli.Source -c 2>$null | Out-String).Trim()
            if ($activeDir -and (Get-CanonicalPath $activeDir) -eq $dest) {
                $useNativeTransfer = $true
            }
        } catch {}
    }
}
if ($useNativeTransfer) {
    try {
        Write-StepProgress 10 'Verifying YASB installation…' 'Checking yasbc and install path'
        $cli = if ($nativeCli) { $nativeCli } else { Get-Command yasbc.exe -CommandType Application -ErrorAction Stop }
        if ($TargetDir -or $manifest.id -ne 'dadangdut33.yasbrutalist' -or
            (Get-CanonicalPath ((& $cli.Source -c | Out-String).Trim())) -ne $dest) { throw 'Select the active Yasbrutalist installation.' }
        if ($Action -eq 'migrate' -and $manifest.source) { throw 'This installation already uses yasbc.' }
        if ($Repo -ne "Dadangdut33/yasbrutalist") { throw "Unknown addon repository." }
        if ($manifest.source -and $manifest.source.TrimEnd('/') -ne "https://github.com/$Repo") {
            throw 'The installed addon source does not match this repository.'
        }
        $transferMode = if ($Action -eq 'migrate' -or !$manifest.source) { 'migrate' } else { 'update' }
        $snapshot = New-FullBackup $dest "pre-$transferMode" -OnProgress:$progressCallback -PctStart 18 -PctEnd 88
        if ($transferMode -eq 'update') {
            $request = @{
                revision = $Revision
                starter = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($StarterBase64))
            }
            [IO.File]::WriteAllText((Join-Path $snapshot.path 'update-request.json'), ($request | ConvertTo-Json -Compress))
        }
        Write-StepProgress 95 'Launching installer worker…' 'YASB will restart to apply the update'
        $result = Start-TransferWorker $snapshot $transferMode
        Write-StepProgress 100 'Ready to restart YASB' ''
    } catch { $result = @{ok=$false; error=$_.Exception.Message} }
    ConvertTo-Json -Compress -InputObject $result
    exit 0
}

if ($Action -eq 'update') {
    Write-StepProgress 8 'Preparing download…' "Resolving $Revision on GitHub"
    $headers = @{ 'User-Agent' = 'Yasbrutalist-Updater/1.0' }
    $downloadUrl = ''
    $sourceLabel = 'In-app updater'
    $commitRef = ''
    if ($Channel -eq 'release') {
        try {
            $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers $headers -TimeoutSec 12
            if (!$Revision -or $rel.tag_name -ne $Revision) { throw 'Release changed.' }
            $zip = @($rel.assets | Where-Object { $_.name -eq 'yasbrutalist.zip' } | Select-Object -First 1)
            if ($zip.Count -gt 0) {
                $downloadUrl = [string]$zip[0].browser_download_url
                $sourceLabel = "In-app updater ($($rel.tag_name))"
            } elseif ($rel.zipball_url) {
                $downloadUrl = [string]$rel.zipball_url
                $sourceLabel = "In-app updater ($($rel.tag_name))"
            }
        } catch {}
    }
    if (-not $downloadUrl -and ($Channel -eq 'nightly' -or $Channel -eq 'main')) {
        if ($Revision -match '^[a-f0-9]{40}$') {
            $commitRef = $Revision
            $downloadUrl = "https://github.com/$Repo/archive/$commitRef.zip"
            $sourceLabel = "Nightly ($($commitRef.Substring(0,7)))"
        }
    }
    if (-not $downloadUrl) {
        ConvertTo-Json -Compress -InputObject @{
            ok    = $false
            error = 'The checked build is unavailable or changed. Check for updates again.'
        }
        exit 0
    }
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('yb-update-' + [guid]::NewGuid().ToString('N'))
    $zipFile = Join-Path $tmp 'package.zip'
    $extDir = Join-Path $tmp 'extract'
    try {
        New-Item -ItemType Directory -Force -Path $extDir | Out-Null
        Download-WithProgress $downloadUrl $zipFile 15 55
        # Extract entry-by-entry so we stream extraction progress and remain compatible with both PS 5.1 and PS 7.
        Write-StepProgress 56 'Extracting update archive…' ''
        if ($StreamProgress) {
            $zipArch = [IO.Compression.ZipFile]::OpenRead($zipFile)
            try {
                $entries = @($zipArch.Entries | Where-Object { $_.Name })
                $zt = $entries.Count
                $zi = 0
                foreach ($member in $entries) {
                    $zi++
                    Assert-SnapshotPath $extDir $member.FullName
                    $outPath = Join-Path $extDir $member.FullName
                    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($outPath))
                    [IO.Compression.ZipFileExtensions]::ExtractToFile($member, $outPath, $true)
                    if ($zi -eq 1 -or $zi -eq $zt -or ($zi % 25) -eq 0) {
                        $pct = if ($zt -gt 0) { [int][Math]::Round(56 + 14.0 * $zi / $zt) } else { 70 }
                        Write-StepProgress $pct 'Extracting update archive…' "Extracted $zi of $zt files"
                    }
                }
            } finally { $zipArch.Dispose() }
        } else {
            [IO.Compression.ZipFile]::ExtractToDirectory($zipFile, $extDir)
        }
        Write-StepProgress 72 'Verifying downloaded package…' 'Checking shell manifest and core files'
        $payloadRoot = $extDir
        if (-not (Test-Path -LiteralPath (Join-Path $payloadRoot 'manifest.json'))) {
            $sub = @(Get-ChildItem -LiteralPath $extDir -Directory | Select-Object -First 1)
            if ($sub.Count -gt 0 -and (Test-Path -LiteralPath (Join-Path $sub[0].FullName 'manifest.json'))) {
                $payloadRoot = $sub[0].FullName
            }
        }
        foreach ($file in 'manifest.json', 'layouts\neobrutal.qml', 'themes\neobrutal.qml', 'shell\BrutShell\Shell.qml') {
            if (!(Test-Path -LiteralPath (Join-Path $payloadRoot $file) -PathType Leaf)) {
                throw "Downloaded shell is missing $file."
            }
        }
        $newManifest = Get-Content -LiteralPath (Join-Path $payloadRoot 'manifest.json') -Raw | ConvertFrom-Json
        if ($newManifest.id -ne 'dadangdut33.yasbrutalist' -or !$newManifest.shellVersion -or
            ($Channel -eq 'release' -and "v$($newManifest.shellVersion)" -ne $Revision)) {
            throw 'Downloaded archive does not match the requested shell and version.'
        }
        $newVer = if ($newManifest.shellVersion) { [string]$newManifest.shellVersion } else { $shellVersion }
        $metaObj = @{
            source      = $sourceLabel
            channel     = $Channel
            version     = $newVer
            installedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
            repo        = $Repo
            commit      = $commitRef
        }
        if (!$TargetDir) {
            # YASB watches the active tree. Finish staging outside it before
            # closing the app so it cannot load a mix of old and new QML.
            if ($Repo -ne 'Dadangdut33/yasbrutalist' -or $manifest.id -ne 'dadangdut33.yasbrutalist' -or
                !(Get-Command yasbc.exe -CommandType Application -ErrorAction SilentlyContinue) -or
                (Get-CanonicalPath ((& yasbc -c | Out-String).Trim())) -ne $dest) {
                throw 'Could not verify the active YASB installation.'
            }
            $snapshot = New-FullBackup $dest 'pre-zip' -OnProgress:$progressCallback -PctStart 74 -PctEnd 88
            $stage = Join-Path $snapshot.path 'payload'
            try {
                $null = Copy-ShellPayload $payloadRoot $stage 'stage' -FullBackup -OnProgress:$progressCallback -PctStart 88 -PctEnd 97
                [IO.File]::Copy((Join-Path $PSScriptRoot 'payload_io.ps1'), (Join-Path $snapshot.path 'payload_io.ps1'))
                [IO.File]::WriteAllText((Join-Path $snapshot.path 'update-request.json'), ($metaObj | ConvertTo-Json -Compress))
                Write-StepProgress 98 'Launching update finisher…' 'YASB will restart briefly to swap files'
                $result = Start-TransferWorker $snapshot 'zip'
                Write-StepProgress 100 'Ready to restart YASB' ''
            } catch {
                Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
                throw
            }
            ConvertTo-Json -Compress -InputObject $result
            return
        }
        $res = Copy-ShellPayload -SourceRoot $payloadRoot -DestRoot $dest -BackupTag 'inapp' -OnProgress:$progressCallback -PctStart 74 -PctEnd 96
        Write-StepProgress 98 'Finalizing installation…' ''
        if ($res.backupDir -and (Test-Path -LiteralPath $metaPath)) {
            Copy-Item -LiteralPath $metaPath -Destination $res.backupDir
        }
        Set-Content -LiteralPath $metaPath -Value (ConvertTo-Json -InputObject $metaObj -Depth 4) -Encoding UTF8
        $msg = if ($res.copied -eq 0) {
            "Already up to date (v$newVer). Your config.yaml is unchanged."
        } else {
            "Updated $($res.copied) file(s) to v$newVer. Your config.yaml was preserved. Click Reload YASB to load changes."
        }
        Write-StepProgress 100 'Update complete' ''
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
