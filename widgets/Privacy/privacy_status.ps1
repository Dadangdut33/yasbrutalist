param([switch]$Watch)
$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

function Get-ActivePrivacyApps([string]$capability) {
    $apps = [System.Collections.Generic.List[string]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $roots = @(
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$capability",
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$capability\NonPackaged"
    )
    foreach ($root in $roots) {
        if (-not (Test-Path $root)) { continue }
        Get-ChildItem -Path $root -ErrorAction SilentlyContinue | ForEach-Object {
            if ($_.PSChildName -eq 'NonPackaged') { return }
            $props = Get-ItemProperty -Path $_.PSPath -ErrorAction SilentlyContinue
            if (-not $props) { return }
            $start = 0L; $stop = 0L
            try { $start = [int64]$props.LastUsedTimeStart } catch {}
            try { $stop = [int64]$props.LastUsedTimeStop } catch {}
            if ($start -gt 0 -and $stop -eq 0) {
                $raw = $_.PSChildName
                $friendly = $raw
                if ($raw -like '*#*') {
                    $leaf = ($raw -split '#')[-1]
                    $friendly = [System.IO.Path]::GetFileNameWithoutExtension($leaf)
                } elseif ($raw -like '*_*') {
                    $friendly = ($raw -split '_')[0]
                    $dot = $friendly.LastIndexOf('.')
                    if ($dot -ge 0 -and $dot -lt $friendly.Length - 1) {
                        $friendly = $friendly.Substring($dot + 1)
                    }
                }
                if ($friendly -and $seen.Add($friendly)) {
                    $apps.Add($friendly)
                }
            }
        }
    }
    return @($apps)
}

function Send-PrivacySnapshot {
    $snapshot = [ordered]@{
        ok = $true
        mic = @(Get-ActivePrivacyApps 'microphone')
        cam = @(Get-ActivePrivacyApps 'webcam')
        loc = @(Get-ActivePrivacyApps 'location')
        capture = @(@(Get-ActivePrivacyApps 'graphicsCaptureProgrammatic') + @(Get-ActivePrivacyApps 'graphicsCaptureWithoutBorder') | Select-Object -Unique)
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
$root = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore')
$signal = [Threading.AutoResetEvent]::new($false)
try {
    do {
        # Arm before scanning so writes during a scan trigger a fresh snapshot.
        $armed = $root -and ([ConsentWatch]::RegNotifyChangeKeyValue($root.Handle, $true, 5, $signal.SafeWaitHandle, $true) -eq 0)
        Send-PrivacySnapshot
        if ($armed) {
            $null = $signal.WaitOne()
            Start-Sleep -Milliseconds 180
        } else {
            # Fallback for accounts without registry notifications.
            Start-Sleep -Seconds 60
        }
    } while ($true)
} finally {
    $signal.Dispose()
    if ($root) { $root.Dispose() }
}
