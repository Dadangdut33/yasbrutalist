# Exercise the developer sync against an isolated destination and backup root.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$dev = Join-Path $PSScriptRoot '..\scripts\dev.ps1'
$root = Join-Path ([IO.Path]::GetTempPath()) ('yasbrutalist-test-' + [guid]::NewGuid().ToString('N'))
$target = Join-Path $root 'config'
$config = Join-Path $target 'config.yaml'
$model = Join-Path $target 'shell\BrutShell\Model.js'
$backupRoot = Join-Path $root 'yasb-backups'
try {
    & $dev sync -Destination $target -WhatIf 6>$null | Out-Null
    if (Test-Path -LiteralPath $target) { throw 'Dry run wrote files' }
    & $dev sync -Destination $target | Out-Null
    # Resolve every model import from the staged tree, without the checkout.
    $loader = Join-Path $target 'shell\BrutShell\model\load.cjs'
    & node -e "const m=require(process.argv[1]); if(!m.parse(require('fs').readFileSync(process.argv[2],'utf8'))) process.exit(1)" $loader $config
    if ($LASTEXITCODE -ne 0) { throw 'Staged model could not parse the starter layout' }
    if (!(Test-Path -LiteralPath (Join-Path $target 'shell\BrutShell\scripts\discord.css'))) {
        throw 'Missing Discord theme rules in staged shell'
    }
    foreach ($view in @('shell\BrutShell\components\DesktopQuickAdd.qml', 'shell\BrutShell\desktop\Tiles\UsageTile.qml', 'widgets\GitHub\ContributionCalendar.qml', 'widgets\GitHub\MonthLabels.qml', 'widgets\Media\PlaybackSourcePicker.qml', 'widgets\Media\PlaybackApps.qml')) {
        if (!(Test-Path -LiteralPath (Join-Path $target $view))) { throw "Missing staged view $view" }
    }
    $original = (Get-FileHash -LiteralPath $config).Hash
    Add-Content -LiteralPath $config -Value '# local change'
    $custom = (Get-FileHash -LiteralPath $config).Hash
    $old = 'shell\BrutKit\Raised.qml'
    $oldDaemon = 'shell\BrutShell\scripts\backdrop_daemon.ps1'
    $local = Join-Path $target 'widgets\UserCustom\Local.qml'
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $local) | Out-Null
    Set-Content -LiteralPath (Join-Path $target $old) -Value 'old control'
    Set-Content -LiteralPath (Join-Path $target $oldDaemon) -Value 'old daemon'
    Set-Content -LiteralPath $local -Value 'custom'
    & $dev sync -Destination $target -WhatIf 6>$null | Out-Null
    if (!(Test-Path -LiteralPath (Join-Path $target $old)) -or !(Test-Path -LiteralPath (Join-Path $target $oldDaemon))) { throw 'Dry run removed old shell files' }
    # Keep version, length and timestamp unchanged so only the contents differ.
    $timestamp = [IO.File]::GetLastWriteTimeUtc($model)
    $bytes = [IO.File]::ReadAllBytes($model)
    $bytes[0] = $bytes[0] -bxor 1
    [IO.File]::WriteAllBytes($model, $bytes)
    [IO.File]::SetLastWriteTimeUtc($model, $timestamp)
    $oldHash = (Get-FileHash -LiteralPath $model).Hash
    $report = & $dev sync -Destination $target
    if (!($report -match '1 modified, 0 new') -or $report -notcontains '  [modified] shell\BrutShell\Model.js') {
        throw "Same-version edit was not detected. $report"
    }
    if ((Get-FileHash -LiteralPath $config).Hash -ne $custom) { throw 'Overwrote live config' }
    $backup = Get-ChildItem -LiteralPath $backupRoot -Directory
    if ((Test-Path -LiteralPath (Join-Path $target $old)) -or
        (Test-Path -LiteralPath (Join-Path $target $oldDaemon)) -or
        !(Test-Path -LiteralPath (Join-Path $target 'shell\BrutKit\components\Raised.qml')) -or
        !(Test-Path -LiteralPath (Join-Path $target 'shell\BrutShell\scripts\shell_daemon.ps1')) -or
        (Get-Content -LiteralPath (Join-Path $backup.FullName $old)) -ne 'old control' -or
        (Get-Content -LiteralPath (Join-Path $backup.FullName $oldDaemon)) -ne 'old daemon' -or
        (Get-Content -LiteralPath $local) -ne 'custom') { throw 'Shell clean-sync failed' }
    if ((Get-FileHash -LiteralPath "$($backup.FullName)\shell\BrutShell\Model.js").Hash -ne $oldHash) {
        throw 'Missing original shell file in backup'
    }
    $report = & $dev sync -Destination $target
    if (!($report -match '^SHA-256 check: ([1-9]\d*) files, \1 identical, 0 modified, 0 new') -or
        !($report -match '^Skipped config.yaml')) { throw "Unexpected sync report. $report" }
    & $dev sync -Destination $target -IncludeConfig | Out-Null
    if ((Get-FileHash -LiteralPath $config).Hash -ne $original) { throw 'Config copy failed' }
    $saved = Get-ChildItem -LiteralPath $backupRoot -Recurse -Filter config.yaml
    if ((Get-FileHash -LiteralPath $saved.FullName).Hash -ne $custom) { throw 'Config backup failed' }
    Write-Output 'Developer sync tests passed'
} finally {
    if ((Test-Path -LiteralPath $root) -and (Split-Path -Leaf $root) -match '^yasbrutalist-test-[0-9a-f]{32}$') {
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
