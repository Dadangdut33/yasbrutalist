# Staged beside backup-meta.json, never inside the directory yasbc replaces.
param([ValidateSet('migrate','update','zip')][string]$Mode, [int]$LauncherPid)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'snapshot_io.ps1')

function Get-RunningBar {
    $session = [Diagnostics.Process]::GetCurrentProcess().SessionId
    Get-Process -Name yasb -ErrorAction SilentlyContinue | Where-Object SessionId -eq $session
}

function Stop-InstallHelpers([string]$InstallDir) {
    if (!$InstallDir) { return }
    $session = [Diagnostics.Process]::GetCurrentProcess().SessionId
    $prefix = ((Get-CanonicalPath $InstallDir).Replace('\', '/').TrimEnd('/') + '/').ToLowerInvariant()
    $targets = @()
    try {
        $procs = Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" -ErrorAction SilentlyContinue
        foreach ($p in $procs) {
            if (!$p -or [int]$p.ProcessId -eq $PID) { continue }
            $cmd = [string]$p.CommandLine
            if (!$cmd) { continue }
            if ($cmd.Replace('\', '/').ToLowerInvariant().Contains($prefix)) {
                $live = Get-Process -Id ([int]$p.ProcessId) -ErrorAction SilentlyContinue
                if ($live -and $live.SessionId -eq $session) { $targets += $live }
            }
        }
    } catch {}
    foreach ($proc in $targets) {
        try {
            if (!$proc.HasExited) {
                $null = $proc.Handle
                Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
            }
        } catch {}
    }
    foreach ($proc in $targets) {
        try {
            if (!$proc.HasExited) { [void]$proc.WaitForExit(5000) }
        } catch {}
    }
    if ($targets.Count) { Start-Sleep -Milliseconds 250 }
}

function Stop-RunningBar([string]$InstallDir = '') {
    $bars = @(Get-RunningBar)
    if ($bars.Count) {
        foreach ($bar in $bars) {
            if (!$bar.HasExited) { $null = $bar.Handle }
        }
        & yasbc stop | Out-Null
        foreach ($bar in $bars) {
            if (!$bar.HasExited -and !$bar.WaitForExit(25000)) { throw 'YASB did not finish closing.' }
        }
        if (Get-RunningBar) { throw 'Another YASB session started.' }
    }
    if ($InstallDir) { Stop-InstallHelpers $InstallDir }
}

# The app has confirmed this exact addon. Send one answer, then EOF.
function Invoke-ConfirmedAddon([string]$Operation) {
    $cli = Get-Command yasbc.exe -CommandType Application -ErrorAction Stop
    $arguments = if ($Operation -eq 'migrate') {
        'addons install https://github.com/Dadangdut33/yasbrutalist --force'
    } else {
        'addons update dadangdut33.yasbrutalist'
    }
    Invoke-InstallerProcess $cli.Source $arguments
}

function Invoke-InstallerProcess([string]$Executable, [string]$Arguments, [int]$TimeoutMs = 120000) {
    $proc = [Diagnostics.Process]::new()
    $proc.StartInfo = [Diagnostics.ProcessStartInfo]::new($Executable, $Arguments)
    $proc.StartInfo.UseShellExecute = $false
    $proc.StartInfo.CreateNoWindow = $true
    $proc.StartInfo.RedirectStandardInput = $true
    $proc.StartInfo.RedirectStandardOutput = $true
    $proc.StartInfo.RedirectStandardError = $true
    $prevIn = $null
    try {
        # On UTF-8 hosts (code page 65001), .NET Framework's default InputEncoding emits a UTF-8 BOM
        # on StandardInput, causing prompts to read "\uFEFFy" instead of "y".
        try {
            $prevIn = [Console]::InputEncoding
            [Console]::InputEncoding = [Text.UTF8Encoding]::new($false)
        } catch {}
        try {
            if (!$proc.Start()) { throw 'Could not start yasbc.' }
        } finally {
            if ($null -ne $prevIn) { try { [Console]::InputEncoding = $prevIn } catch {} }
        }
        $stdout = $proc.StandardOutput.ReadToEndAsync()
        $stderr = $proc.StandardError.ReadToEndAsync()
        try {
            $proc.StandardInput.WriteLine('y')
            $proc.StandardInput.Close()
        } catch [IO.IOException] {
            # A CLI that exits before asking still needs its exit code checked.
        }
        if (!$proc.WaitForExit($TimeoutMs)) {
            $proc.Kill()
            [void]$proc.WaitForExit(5000)
            throw 'yasbc timed out while installing the addon.'
        }
        if ($proc.ExitCode -ne 0) {
            $detail = ''
            foreach ($stream in $stderr, $stdout) {
                if ($stream.Wait(1000)) { $detail = $stream.Result.Trim() }
                if ($detail) { break }
            }
            if ($detail.Length -gt 480) { $detail = $detail.Substring($detail.Length - 480) }
            throw "yasbc returned $($proc.ExitCode). $detail"
        }
    } finally { $proc.Dispose() }
}

function Read-NormalizedConfig([string]$Path) {
    return [IO.File]::ReadAllText($Path).Replace([string][char]13,'').Trim()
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
    $manifestPath = Join-Path $dest 'manifest.json'
    $requestPath = Join-Path $Snapshot 'update-request.json'
    $request = if (Test-Path -LiteralPath $requestPath) { [IO.File]::ReadAllText($requestPath) | ConvertFrom-Json }
    $repo = 'https://github.com/Dadangdut33/yasbrutalist'
    $installStarted = $false
    $deferSettings = $false
    try {
        Stop-RunningBar $dest
        if ($hash -ne (Get-SnapshotHash $current)) { throw 'Settings changed while YASB was closing.' }
        if ($Operation -eq 'update') {
            $before = [IO.File]::ReadAllText($manifestPath) | ConvertFrom-Json
            if ($before.id -ne 'dadangdut33.yasbrutalist' -or ([string]$before.source).TrimEnd('/') -ne $repo) {
                throw 'The installed addon source changed.'
            }
        }
        $installStarted = $true
        if ($Operation -eq 'zip') {
            . (Join-Path $Snapshot 'payload_io.ps1')
            $stage = Join-Path $Snapshot 'payload'
            $payloadManifest = [IO.File]::ReadAllText((Join-Path $stage 'manifest.json')) | ConvertFrom-Json
            if ($payloadManifest.id -ne 'dadangdut33.yasbrutalist' -or $payloadManifest.shellVersion -ne $request.version) {
                throw 'Staged package changed.'
            }
            $null = Copy-ShellPayload $stage $dest 'inapp' -FullBackup
            if ((Get-SnapshotHash $manifestPath) -ne (Get-SnapshotHash (Join-Path $stage 'manifest.json')) -or
                (Get-SnapshotHash $current) -ne $hash) { throw 'Could not verify the updated shell.' }
            [IO.File]::WriteAllText((Join-Path $dest '.yasbrutalist-install.json'), ($request | ConvertTo-Json -Compress))
            return
        }
        Invoke-ConfirmedAddon $Operation
        $installed = [IO.File]::ReadAllText($manifestPath) | ConvertFrom-Json
        if ($installed.id -ne 'dadangdut33.yasbrutalist' -or ([string]$installed.source).TrimEnd('/') -ne $repo) {
            throw 'Could not verify the installed addon.'
        }
        if ($Operation -eq 'update') {
            if ([int]$installed.version -le [int]$before.version -or
                ($request.revision -and "v$($installed.shellVersion)" -ne $request.revision)) {
                throw "yasbc did not install the selected release. Found v$($installed.shellVersion)."
            }
            # Only defer recovery with a verified external copy and a known starter layout.
            $external = Join-Path $env:LOCALAPPDATA 'YASB\data\dadangdut33.yasbrutalist\BrutShell\settings.yaml'
            if ($request.starter -and (Test-Path -LiteralPath $external -PathType Leaf) -and
                (Test-Path -LiteralPath (Join-Path $dest 'shell\BrutShell\overlays\Onboarding\RestoreBanner.qml')) -and
                (Test-Path -LiteralPath $current -PathType Leaf)) {
                $original = Read-NormalizedConfig $saved
                $deferSettings = $original -cne $request.starter -and
                    (Read-NormalizedConfig $external) -ceq $original -and
                    (Read-NormalizedConfig $current) -ceq $request.starter
            }
        }
    } catch {
        # A failed unpack may have left no working shell to start. Restore the
        # verified snapshot, leaving unrelated files and the backup untouched.
        if ($installStarted) {
            Stop-RunningBar $dest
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
        if ($installStarted -and $Operation -ne 'zip') {
            # Some versions of yasbc restart the bar even when it was stopped.
            try { Stop-RunningBar $dest } finally {
                foreach ($name in @('config.yaml','config.yaml.bak')) {
                    if ($deferSettings -and $name -eq 'config.yaml') { continue }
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
    $message = if ($Mode -eq 'zip') { 'Updated the shell and preserved your settings.' }
        else { 'Installed with yasbc and verified your settings.' }
    $result = @{ok=$true; message=$message}
} catch {
    $result = @{ok=$false; message="Addon transfer failed. $($_.Exception.Message)"}
} finally {
    if ($Mode -eq 'zip') {
        Remove-Item -LiteralPath (Join-Path $PSScriptRoot 'payload') -Recurse -Force -ErrorAction SilentlyContinue
    }
    $result.message += " Backup: $(Split-Path $PSScriptRoot -Leaf)"
    $result.attempt = Split-Path $PSScriptRoot -Leaf
    try { [IO.File]::WriteAllText($report, ($result | ConvertTo-Json -Compress)) } catch {}
    $mutex.ReleaseMutex()
    $mutex.Dispose()
    if (!(Get-RunningBar)) { & yasbc start --silent | Out-Null }
}
