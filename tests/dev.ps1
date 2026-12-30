# Exercise the developer sync against an isolated destination and backup root.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$dev = Join-Path $PSScriptRoot '..\scripts\dev.ps1'
$root = Join-Path ([IO.Path]::GetTempPath()) ('yasbrutalist-test-' + [guid]::NewGuid().ToString('N'))
$target = Join-Path $root 'config'
$config = Join-Path $target 'config.yaml'
$model = Join-Path $target 'widgets\BrutShell\Model.js'
$previous = $env:LOCALAPPDATA
try {
    $env:LOCALAPPDATA = $root
    & $dev sync -Destination $target -WhatIf 6>$null | Out-Null
    if (Test-Path -LiteralPath $target) { throw 'Dry run wrote files' }
    & $dev sync -Destination $target | Out-Null
    $original = (Get-FileHash -LiteralPath $config).Hash
    Add-Content -LiteralPath $config -Value '# local change'
    $custom = (Get-FileHash -LiteralPath $config).Hash
    # Keep version, length and timestamp unchanged so only the contents differ.
    $timestamp = [IO.File]::GetLastWriteTimeUtc($model)
    $bytes = [IO.File]::ReadAllBytes($model)
    $bytes[0] = $bytes[0] -bxor 1
    [IO.File]::WriteAllBytes($model, $bytes)
    [IO.File]::SetLastWriteTimeUtc($model, $timestamp)
    $oldHash = (Get-FileHash -LiteralPath $model).Hash
    $report = & $dev sync -Destination $target
    if (!($report -match '1 modified, 0 new') -or $report -notcontains '  [modified] widgets\BrutShell\Model.js') {
        throw "Same-version edit was not detected. $report"
    }
    if ((Get-FileHash -LiteralPath $config).Hash -ne $custom) { throw 'Overwrote live config' }
    $backup = Get-ChildItem -LiteralPath "$root\Yasbrutalist\backups" -Directory
    if ((Get-FileHash -LiteralPath "$($backup.FullName)\widgets\BrutShell\Model.js").Hash -ne $oldHash) {
        throw 'Missing original shell file in backup'
    }
    $report = & $dev sync -Destination $target
    if (!($report -match '^SHA-256 check: ([1-9]\d*) files, \1 identical, 0 modified, 0 new') -or
        !($report -match '^Skipped config.yaml')) { throw "Unexpected sync report. $report" }
    & $dev sync -Destination $target -IncludeConfig | Out-Null
    if ((Get-FileHash -LiteralPath $config).Hash -ne $original) { throw 'Config copy failed' }
    $saved = Get-ChildItem -LiteralPath "$root\Yasbrutalist\backups" -Recurse -Filter config.yaml
    if ((Get-FileHash -LiteralPath $saved.FullName).Hash -ne $custom) { throw 'Config backup failed' }
    Write-Output 'Developer sync tests passed'
} finally {
    $env:LOCALAPPDATA = $previous
    if ((Test-Path -LiteralPath $root) -and (Split-Path -Leaf $root) -match '^yasbrutalist-test-[0-9a-f]{32}$') {
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
