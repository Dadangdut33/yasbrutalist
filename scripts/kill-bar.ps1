# Stop only this session's YASB processes. YASB owns shutdown of its helpers.
[CmdletBinding(SupportsShouldProcess)]
param([ValidateRange(1, 60)][int]$GraceSeconds = 5)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$sessionId = (Get-Process -Id $PID).SessionId
$bars = @(Get-Process -Name yasb -ErrorAction SilentlyContinue |
    Where-Object { $_.SessionId -eq $sessionId })
if (!$bars.Count) {
    Write-Output 'YASB is not running.'
    return
}
if (!$PSCmdlet.ShouldProcess("YASB (PID $($bars.Id -join ', '))", 'Stop, forcing exit if necessary')) { return }

# Retain the process handles so a crash during Qt teardown is still observable after exit.
foreach ($bar in $bars) {
    if (!$bar.HasExited) { $null = $bar.Handle }
}
$cli = Get-Command yasbc.exe -ErrorAction SilentlyContinue
if ($cli) {
    $request = Start-Process -FilePath $cli.Source -ArgumentList 'stop' -WindowStyle Hidden -PassThru
    if (!$request.WaitForExit($GraceSeconds * 1000)) {
        $request.Kill()
    }
    $bars | Wait-Process -Timeout $GraceSeconds -ErrorAction SilentlyContinue
}
foreach ($bar in $bars) {
    if (!$bar.HasExited) {
        Write-Warning "Forcing YASB (PID $($bar.Id)) to exit."
        $bar.Kill()
        if (!$bar.WaitForExit(3000)) { throw "YASB (PID $($bar.Id)) did not exit." }
    } elseif ($null -ne $bar.ExitCode -and $bar.ExitCode -ne 0) {
        Write-Warning ("YASB (PID {0}) exited with code 0x{1:X8} during shutdown. Check yasb.log." -f $bar.Id, $bar.ExitCode)
    }
}
Write-Output 'YASB stopped.'
