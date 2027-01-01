# Staged beside backup-meta.json, never inside the directory yasbc replaces.
param([ValidateSet('migrate','update')][string]$Mode, [int]$LauncherPid)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'snapshot_io.ps1')

function Get-RunningBar {
    $session = [Diagnostics.Process]::GetCurrentProcess().SessionId
    Get-Process -Name yasb -ErrorAction SilentlyContinue | Where-Object SessionId -eq $session
}

function Stop-RunningBar {
    $bars = @(Get-RunningBar)
    if (!$bars.Count) { return }
    foreach ($bar in $bars) {
        if (!$bar.HasExited) { $null = $bar.Handle }
    }
    & yasbc stop | Out-Null
    foreach ($bar in $bars) {
        if (!$bar.HasExited -and !$bar.WaitForExit(25000)) { throw 'YASB did not finish closing.' }
    }
    if (Get-RunningBar) { throw 'Another YASB session started.' }
}

function Invoke-AddonTransfer([string]$Snapshot, [string]$Operation) {
    $meta = [IO.File]::ReadAllText((Join-Path $Snapshot 'backup-meta.json')) | ConvertFrom-Json
    $dest = Get-CanonicalPath ((& yasbc -c | Out-String).Trim())
    if (!$dest -or $dest -ne (Get-CanonicalPath $meta.target) -or $meta.kind -ne "pre-$Operation") { throw 'Installation path or snapshot changed.' }
    $files = Join-Path $Snapshot 'files'
    $saved = Join-Path $files 'config.yaml'
    $current = Join-Path $dest 'config.yaml'
    $hash = $meta.hashes.'config.yaml'
    if (!$hash -or $hash -ne (Get-SnapshotHash $saved) -or
        $hash -ne (Get-SnapshotHash $current) -or
        ![IO.File]::ReadAllText($saved).StartsWith('# Yasbrutalist v1 ')) {
        throw 'Settings changed or could not be verified. Try again.'
    }
    $installStarted = $false
    try {
        Stop-RunningBar
        if ($hash -ne (Get-SnapshotHash $current)) { throw 'Settings changed while YASB was closing.' }
        $installStarted = $true
        if ($Operation -eq 'migrate') {
            & yasbc addons install 'https://github.com/Dadangdut33/yasbrutalist' --force | Out-Null
        } else {
            & yasbc addons update dadangdut33.yasbrutalist | Out-Null
        }
        if ($LASTEXITCODE -ne 0) { throw "yasbc returned $LASTEXITCODE." }
        $installed = [IO.File]::ReadAllText((Join-Path $dest 'manifest.json')) | ConvertFrom-Json
        if ($installed.id -ne 'dadangdut33.yasbrutalist' -or !$installed.source) { throw 'Could not verify the installed addon.' }
    } catch {
        # A failed unpack may have left no working shell to start. Restore the
        # verified snapshot, leaving unrelated files and the backup untouched.
        if ($installStarted) {
            Stop-RunningBar
            foreach ($key in $meta.files) {
                Assert-SnapshotPath $files $key
                Assert-SnapshotPath $dest $key
                $source = Join-Path $files $key
                $target = Join-Path $dest $key
                if ((Get-SnapshotHash $source) -ne $meta.hashes.$key) { throw "Invalid safety copy of $key." }
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
                [IO.File]::Copy($source, $target, $true)
                if ((Get-SnapshotHash $target) -ne $meta.hashes.$key) { throw "Could not recover $key." }
            }
        }
        throw
    } finally {
        if ($installStarted) {
            # Some versions of yasbc restart the bar even when it was stopped.
            try { Stop-RunningBar } finally {
                foreach ($name in @('config.yaml','config.yaml.bak')) {
                    $src = Join-Path $files $name
                    if (!(Test-Path -LiteralPath $src)) { continue }
                    Assert-SnapshotPath $dest $name
                    $target = Join-Path $dest $name
                    [void][IO.Directory]::CreateDirectory($dest)
                    [IO.File]::Copy($src,$target,$true)
                    if ((Get-SnapshotHash $target) -ne $meta.hashes.$name) { throw "Could not verify $name." }
                }
            }
        }
    }
}

if ($MyInvocation.InvocationName -eq '.') { return }
$folder = Join-Path $env:LOCALAPPDATA 'YASB\data\dadangdut33.yasbrutalist\BrutShell'
[void][IO.Directory]::CreateDirectory($folder)
$report = Join-Path $folder 'addon-transfer.json'
$mutex = [Threading.Mutex]::new($false, 'Local\YasbrutalistAddonTransfer')
if (!$mutex.WaitOne(0)) { exit 1 }
try {
    $launcher = Get-Process -Id $LauncherPid -ErrorAction SilentlyContinue
    if ($launcher -and !$launcher.WaitForExit(15000)) { throw 'Updater did not finish preparing the backup.' }
    Invoke-AddonTransfer $PSScriptRoot $Mode
    $result = @{ok=$true; message='Installed with yasbc and verified your settings.'}
} catch {
    $result = @{ok=$false; message="Addon transfer failed. $($_.Exception.Message)"}
} finally {
    $result.message += " Backup: $(Split-Path $PSScriptRoot -Leaf)"
    [IO.File]::WriteAllText($report, ($result | ConvertTo-Json -Compress))
    $mutex.ReleaseMutex()
    $mutex.Dispose()
    if (!(Get-RunningBar)) { & yasbc start --silent | Out-Null }
}
