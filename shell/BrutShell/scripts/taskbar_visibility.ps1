param(
    [ValidateSet("hide", "show", "status", "keepHidden")]
    [string]$Action = "status",
    [int]$PollMs = 1200
)

$ErrorActionPreference = 'SilentlyContinue'

Add-Type -Path (Join-Path $PSScriptRoot '..\native\TaskbarVisibility.cs') -ErrorAction SilentlyContinue

function Emit-Status([string]$act, $trays) {
    $visibleCount = 0
    foreach ($h in $trays) {
        if ([BrutTaskbarWin32]::IsWindowVisible($h)) { $visibleCount++ }
    }
    [pscustomobject]@{
        ok = $true
        action = $act
        count = $trays.Count
        visibleCount = $visibleCount
        visible = ($visibleCount -gt 0)
    } | ConvertTo-Json -Compress
}

if ($Action -eq "keepHidden") {
    $delay = [Math]::Max(400, [Math]::Min(5000, $PollMs))
    $trays = [BrutTaskbarWin32]::GetAllTrayWindows()
    [BrutTaskbarWin32]::HideAll($trays)
    Emit-Status "keepHidden" $trays
    [Console]::Out.Flush()
    while ($true) {
        Start-Sleep -Milliseconds $delay
        $trays = [BrutTaskbarWin32]::GetAllTrayWindows()
        $rehid = $false
        foreach ($h in $trays) {
            if ([BrutTaskbarWin32]::IsWindowVisible($h)) {
                $rehid = $true
                break
            }
        }
        if ($rehid) {
            [BrutTaskbarWin32]::HideAll($trays)
        }
    }
    exit 0
}

$trays = [BrutTaskbarWin32]::GetAllTrayWindows()
if ($Action -eq "hide") {
    [BrutTaskbarWin32]::HideAll($trays)
} elseif ($Action -eq "show") {
    [BrutTaskbarWin32]::ShowAll($trays)
}

Emit-Status $Action $trays
