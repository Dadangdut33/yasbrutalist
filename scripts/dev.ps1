# Run .\scripts\dev.ps1 status, sync, kill, restart, deploy, or version from the checkout.
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Position = 0)]
    [ValidateSet('status', 'kill', 'restart', 'sync', 'deploy', 'version')]
    [string]$Action = 'status',
    [Parameter(Position = 1)]
    [string]$Version,
    [switch]$Hard,
    [switch]$IncludeConfig,
    [switch]$Force,
    [string]$Destination
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

if ($Destination -and $Action -notin 'status','sync') {
    throw 'Use -Destination with status or sync. Deploy always targets the active YASB directory.'
}
if ($Version -and $Action -ne 'version') {
    throw 'The version argument is only valid with the version action.'
}
switch ($Action) {
    'version' {
        $arguments = @("$PSScriptRoot\release.py", 'version')
        if ($Version) {
            $arguments += $Version
            if (!$PSCmdlet.ShouldProcess('Shell, CLI and changelog', "Set version ($Version)")) {
                if (!$WhatIfPreference) { return }
                $arguments += '--dry-run'
            }
        }
        & python @arguments
        if ($LASTEXITCODE) { throw 'Version helper failed.' }
    }
    'kill' { & "$PSScriptRoot\kill-bar.ps1" }
    'restart' { & "$PSScriptRoot\restart-bar.ps1" -Hard:$Hard }
    'status' {
        . "$PSScriptRoot\bar-health.ps1"
        $bars = @(Get-YasbSessionProcess)
        if (!$bars.Count) { Write-Output 'YASB stopped.' }
        foreach ($bar in $bars) {
            $probe = [Yasbrutalist.BarProbe]::new($bar.Id)
            $health = if (!$probe.Total) { 'no bars' }
                elseif ($probe.Responding) { 'responding' } else { 'waiting for UI response' }
            Write-Output "YASB PID $($bar.Id), $($probe.Visible) of $($probe.Total) bar windows visible, $health."
        }
        & "$PSScriptRoot\sync-dev.ps1" -Destination $Destination -IncludeConfig:$IncludeConfig -WhatIf
    }
    'sync' {
        & "$PSScriptRoot\sync-dev.ps1" -Destination $Destination -IncludeConfig:$IncludeConfig -Force:$Force
    }
    'deploy' {
        if (!$PSCmdlet.ShouldProcess('Live YASB', 'Sync and restart')) { return }
        & "$PSScriptRoot\sync-dev.ps1" -IncludeConfig:$IncludeConfig -Force:$Force -Confirm:$false
        & "$PSScriptRoot\restart-bar.ps1" -Hard:$Hard -Confirm:$false
    }
}
