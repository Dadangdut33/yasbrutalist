# QProcess passes the entire user-entered command as one URI-escaped argument.
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)][string]$CommandText)
$ErrorActionPreference = 'Stop'
$line = [Environment]::ExpandEnvironmentVariables([Uri]::UnescapeDataString($CommandText).Trim())
if (Test-Path -LiteralPath $line -PathType Leaf -ErrorAction SilentlyContinue) {
    $file = $line
    $arguments = ''
} elseif ($line -match '^(?:"([^"]+)"|(\S+))(?:\s+(.*))?$') {
    $file = if ($Matches[1]) { $Matches[1] } else { $Matches[2] }
    $arguments = $Matches[3]
} else {
    throw 'Expected an application, file or quoted executable path.'
}
if ($file -like '*.ps1') {
    $arguments = "-NoProfile -File ""$file"" $arguments"
    $file = 'powershell.exe'
}
$start = [Diagnostics.ProcessStartInfo]::new()
$start.FileName = $file
$start.Arguments = [string]$arguments
$start.UseShellExecute = $true
if ($PSCmdlet.ShouldProcess("$file $arguments", 'Launch')) {
    $process = [Diagnostics.Process]::Start($start)
    if ($process) { $process.Dispose() }
}
