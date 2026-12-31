param([switch]$Watch, [string]$ScreenshotFolder = '')
$ErrorActionPreference = 'Stop'
try {
    Add-Type -Path @((Join-Path $PSScriptRoot 'AudioActivity.cs'), (Join-Path $PSScriptRoot 'PrivacyMonitor.cs')) -ReferencedAssemblies System.Windows.Forms,System,System.Core
    [Yasbrutalist.Privacy.PrivacyMonitor]::Start([bool]$Watch, $ScreenshotFolder)
    $native = [Yasbrutalist.Privacy.PrivacyMonitor]
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    $native = $null
}
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$keyPath = 'Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore'

function Get-ActivePrivacyApps([string]$capability) {
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($hive in @([Microsoft.Win32.Registry]::CurrentUser, [Microsoft.Win32.Registry]::LocalMachine)) {
        foreach ($tail in @('', '\NonPackaged')) {
            $root = $null
            try {
                $root = $hive.OpenSubKey("$keyPath\$capability$tail")
                if (!$root) { continue }
                foreach ($name in $root.GetSubKeyNames()) {
                    if ($name -eq 'NonPackaged') { continue }
                    $app = $null
                    try {
                        # Literal registry names can include brackets and other wildcard characters.
                        $app = $root.OpenSubKey($name)
                        if (!$app) { continue }
                        $start = [long]$app.GetValue('LastUsedTimeStart',0)
                        $stop = [long]$app.GetValue('LastUsedTimeStop',0)
                        if ($start -le 0 -or $stop -ge $start) { continue }
                        $label = if ($name.Contains('#')) {
                            [IO.Path]::GetFileNameWithoutExtension(($name -split '#')[-1])
                        } else { (($name -split '_')[0] -split '\.')[-1] }
                        if ($label -and $seen.Add($label)) { $label }
                    } catch { continue } finally { if ($app) { $app.Dispose() } }
                }
            } catch { continue } finally { if ($root) { $root.Dispose() } }
        }
    }
}

function Send-PrivacySnapshot {
    $script:recent = if ($native) { $native::Screenshot } else { '' }
    $shareApps = if ($native -and $native::ScreenShare.Active.Length -gt 0) { [string[]]@($native::ScreenShare.Active) } else { @() }
    $regCapture = @(@(Get-ActivePrivacyApps 'graphicsCaptureProgrammatic') + @(Get-ActivePrivacyApps 'graphicsCaptureWithoutBorder') | Select-Object -Unique)
    $allCapture = @($regCapture + $shareApps | Where-Object { $_ } | Sort-Object -Unique)
    if ($native -and $native::ScreenShare.HasCaptureBorder -and $allCapture.Count -eq 0) {
        $allCapture = @('Screen capture')
    }
    $snapshot = [ordered]@{
        audioLive = [bool]($native -and $native::Audio.Available)
        cameraLive = [bool]($native -and $native::Camera.Available)
        screenshot = $script:recent
        ok = $true
        mic = @(Get-ActivePrivacyApps 'microphone')
        cam = @(Get-ActivePrivacyApps 'webcam')
        loc = @(Get-ActivePrivacyApps 'location')
        screenshare = @($shareApps)
        capture = @($allCapture)
    }
    if ($native) {
        $snapshot.mic = @($snapshot.mic + $native::Audio.Active | Sort-Object -Unique)
        $snapshot.cam = @($snapshot.cam + $native::Camera.Active | Sort-Object -Unique)
    }
    $line = ConvertTo-Json -InputObject $snapshot -Compress
    if ($line -ne $script:last) {
        $script:last = $line
        [Console]::WriteLine($line)
        [Console]::Out.Flush()
    }
}

if (!$Watch) { Send-PrivacySnapshot; exit }
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class ConsentWatch {
    [DllImport("advapi32.dll")]
    public static extern int RegNotifyChangeKeyValue(SafeRegistryHandle key, bool subtree,
        int flags, SafeWaitHandle signal, bool async);
}
'@
$roots = @([Microsoft.Win32.Registry]::CurrentUser, [Microsoft.Win32.Registry]::LocalMachine)
$signals = @([Threading.AutoResetEvent]::new($false), [Threading.AutoResetEvent]::new($false))
if ($native) { $signals += $native::Changed }
$handles = @($null, $null)
try {
    do {
        for ($i=0; $i -lt $roots.Count; $i++) {
            if ($handles[$i]) { continue }
            try {
                $handles[$i] = $roots[$i].OpenSubKey($keyPath)
                if ($handles[$i] -and [ConsentWatch]::RegNotifyChangeKeyValue(
                    $handles[$i].Handle, $true, 5, $signals[$i].SafeWaitHandle, $true) -ne 0) {
                    $handles[$i].Dispose()
                    $handles[$i] = $null
                }
            } catch { $handles[$i] = $null }
        }
        Send-PrivacySnapshot
        # Recover missed writes after suspend without adding duplicate registry watches.
        $timeout = if ($script:recent) { 5100 } else { 30000 }
        $changed = [Threading.WaitHandle]::WaitAny([Threading.WaitHandle[]]$signals, $timeout)
        if ($changed -lt $roots.Count) {
            $handles[$changed].Dispose()
            $handles[$changed] = $null
            Start-Sleep -Milliseconds 100
        }
    } while ($true)
} finally {
    foreach ($handle in $handles) { if ($handle) { $handle.Dispose() } }
    foreach ($signal in $signals) { $signal.Dispose() }
}
