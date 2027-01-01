# Run from an extracted release or checkout. Never mirror or delete a live folder.
[CmdletBinding(SupportsShouldProcess, DefaultParameterSetName='Sync')]
param(
    [Parameter(ParameterSetName='Sync')][string]$Destination,
    [Parameter(ParameterSetName='Sync')][switch]$IncludeConfig,
    [Parameter(ParameterSetName='Sync')][switch]$Force,
    [Parameter(ParameterSetName='Sync')][switch]$Reload,
    [Parameter(ParameterSetName='Package', Mandatory)][switch]$Package
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$source = $PSScriptRoot
$version = (Get-Content -LiteralPath (Join-Path $source 'manifest.json') -Raw | ConvertFrom-Json).shellVersion
$components = @('shell','widgets','layouts','themes','manifest.json','changelog.json','.github/FUNDING.yml')

if ($Package) {
    $out = Join-Path $source 'dist'
    $archive = Join-Path $out 'yasbrutalist.zip'
    if ($PSCmdlet.ShouldProcess($archive, "Package Yasbrutalist $version")) {
        $defaults = Join-Path $source 'config.yaml'
        $original = Get-Content -LiteralPath $defaults -Raw
        # Only distribute the checked-in starter config. Personal notes can live in the header.
        $generated = & node -e "const m=require(process.argv[1]);process.stdout.write(m.render(m.defaults()))" (Join-Path $source 'shell/BrutShell/model/load.cjs')
        if ($LASTEXITCODE -ne 0 -or ($generated -join "`n").Trim() -cne $original.Replace("`r","").Trim()) {
            throw 'Packaging needs Node and an unchanged starter config.yaml.'
        }
        New-Item -ItemType Directory -Path $out -Force | Out-Null
        $stage = Join-Path ([IO.Path]::GetTempPath()) ('yb-pkg-' + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $stage -Force | Out-Null
        try {
            foreach ($item in ($components + @('README.md','Update-Shell.ps1','config.yaml'))) {
                $srcPath = Join-Path $source $item
                if (!(Test-Path -LiteralPath $srcPath)) { continue }
                $dstPath = Join-Path $stage $item
                New-Item -ItemType Directory -Path (Split-Path -Parent $dstPath) -Force | Out-Null
                Copy-Item -LiteralPath $srcPath -Destination $dstPath -Recurse -Force
            }
            $stageItems = @(Get-ChildItem -LiteralPath $stage -Force | ForEach-Object { $_.FullName })
            Compress-Archive -LiteralPath $stageItems -DestinationPath $archive -Force
        } finally {
            Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
        }
        Write-Output "Packaged v$version at $archive"
    }
    return
}

if (!$Destination -or $Reload) {
    $live = (& yasbc -c | Select-Object -Last 1)
    if ($LASTEXITCODE -ne 0 -or !$live) { throw 'Cannot locate the YASB config. Use -Destination.' }
    $live = [IO.Path]::GetFullPath($live.Trim())
    if (!$Destination) { $Destination = $live }
}
$target = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination).TrimEnd('\')
if ($target -eq $source -or $target.StartsWith("$source\", [StringComparison]::OrdinalIgnoreCase) -or
    $source.StartsWith("$target\", [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Use separate source and destination directories.'
}
if ($Reload -and $target -ne $live) { throw '-Reload requires the active YASB directory.' }
$config = Join-Path $target 'config.yaml'
$installed = Test-Path -LiteralPath $config
if ($installed -and !(Select-String -LiteralPath $config -Pattern '^# Yasbrutalist v1 ' -Quiet)) {
    throw 'This is not a Yasbrutalist config. Choose a clean destination or restore the managed config.'
}

$files = foreach ($component in $components) {
    Get-ChildItem -LiteralPath (Join-Path $source $component) -Recurse -File -Force
}
if (!$installed -or $IncludeConfig) { $files = @($files) + (Get-Item -LiteralPath (Join-Path $source 'config.yaml')) }
function Get-ShellFileHash([string]$Path) {
    # Windows PowerShell 5.1's Get-FileHash uses ForEach-Object internally,
    # which skips path resolution under -WhatIf. Only suppress it for this read.
    $WhatIfPreference = $false
    $ConfirmPreference = 'None'
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}
$newCount = 0
$modifiedCount = 0
$changes = @(foreach ($file in $files) {
    $relative = $file.FullName.Substring($source.Length + 1)
    $dest = Join-Path $target $relative
    $exists = Test-Path -LiteralPath $dest -PathType Leaf
    $hash = Get-ShellFileHash $file.FullName
    if (!$exists) {
        $newCount++
        $status = 'new'
    } elseif ((Get-ShellFileHash $dest) -ne $hash) {
        $modifiedCount++
        $status = 'modified'
    } else {
        if (!$Force) { continue }
        $status = 'forced'
    }
    [pscustomobject]@{ From=$file.FullName; To=$dest; Relative=$relative; Exists=$exists; Hash=$hash; Status=$status }
})
$matched = $files.Count - $newCount - $modifiedCount
Write-Output "Target: $target"
Write-Output "SHA-256 check: $($files.Count) files, $matched identical, $modifiedCount modified, $newCount new."
if ($installed -and !$IncludeConfig) { Write-Output 'Skipped config.yaml to preserve your settings.' }
. (Join-Path $source 'shell\BrutShell\scripts\snapshot_io.ps1')
$relocated = @(Get-RelocatedShellFiles $source $target)
if (!$changes.Count -and !$relocated.Count) { return }
foreach ($relative in $relocated) { Write-Output "  [moved] $relative" }
foreach ($change in $changes) { Write-Output "  [$($change.Status)] $($change.Relative)" }
if (!$PSCmdlet.ShouldProcess($target, "Sync $($changes.Count + $relocated.Count) files for v$version")) { return }

$backupRoot = Join-Path (Split-Path -Parent $target) 'yasb-backups'
$backup = Join-Path $backupRoot ((Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-sync')
if ($relocated.Count -or $changes.Exists -contains $true) {
    Write-Output "Backup at $backup"
    foreach ($change in $changes) {
        if (!$change.Exists) { continue }
        $copy = Join-Path $backup $change.Relative
        New-Item -ItemType Directory -Path (Split-Path -Parent $copy) -Force | Out-Null
        Copy-Item -LiteralPath $change.To -Destination $copy
    }
}
$metadata = Join-Path $target '.yasbrutalist-install.json'
if (Test-Path -LiteralPath $metadata -PathType Leaf) {
    New-Item -ItemType Directory -Path $backup -Force | Out-Null
    Copy-Item -LiteralPath $metadata -Destination $backup
}
$orderedChanges = $changes | Sort-Object @{ Expression = {
    $r = $_.Relative.Replace('\', '/').ToLowerInvariant()
    if ($r.StartsWith('shell/brutskin/')) { 0 }
    elseif ($r.StartsWith('shell/brutkit/')) { 1 }
    elseif ($r.StartsWith('shell/brutshell/') -or $r.StartsWith('shell/brutmenu/')) { 2 }
    elseif ($r.StartsWith('themes/')) { 3 }
    elseif ($r.StartsWith('widgets/')) { 4 }
    elseif ($r.StartsWith('layouts/')) { 5 }
    else { 6 }
}}, Relative
foreach ($change in $orderedChanges) {
    New-Item -ItemType Directory -Path (Split-Path -Parent $change.To) -Force | Out-Null
    [IO.File]::Copy($change.From, $change.To, $change.Exists)
    if ((Get-ShellFileHash $change.To) -ne $change.Hash) { throw "Copy failed for $($change.Relative)" }
}
foreach ($relative in $relocated) {
    Remove-RelocatedShellFile $target $relative $backup
}
# Prune legacy shell module folders from pre-shell/ installs after backing them up.
foreach ($legacyMod in @('BrutShell', 'BrutKit', 'BrutSkin', 'BrutMenu')) {
    $legacyDir = Join-Path $target "widgets\$legacyMod"
    if (Test-Path -LiteralPath $legacyDir -PathType Container) {
        $legacyDst = Join-Path $backup "widgets\$legacyMod"
        New-Item -ItemType Directory -Path (Split-Path -Parent $legacyDst) -Force | Out-Null
        Copy-Item -LiteralPath $legacyDir -Destination $legacyDst -Recurse -Force
        Remove-Item -LiteralPath $legacyDir -Recurse -Force
    }
}
# Prune stale flat files in shell/BrutShell/ that moved into pages/, overlays/, desktop/, services/, scripts/.
$bsLive = Join-Path $target 'shell\BrutShell'
if (Test-Path -LiteralPath $bsLive -PathType Container) {
    $keepRoot = @('qmldir', 'Shell.qml', 'ShellData.qml', 'Model.js', 'ProcessData.js', 'Release.js', 'Activity.js', 'NetworkLog.js')
    foreach ($staleFile in @(Get-ChildItem -LiteralPath $bsLive -File -Force)) {
        if ($keepRoot -contains $staleFile.Name) { continue }
        $staleDst = Join-Path $backup "shell\BrutShell\$($staleFile.Name)"
        New-Item -ItemType Directory -Path (Split-Path -Parent $staleDst) -Force | Out-Null
        Copy-Item -LiteralPath $staleFile.FullName -Destination $staleDst -Force
        Remove-Item -LiteralPath $staleFile.FullName -Force
    }
    $legacySettings = Join-Path $bsLive 'settings'
    if (Test-Path -LiteralPath $legacySettings -PathType Container) {
        $staleDst = Join-Path $backup 'shell\BrutShell\settings'
        New-Item -ItemType Directory -Path (Split-Path -Parent $staleDst) -Force | Out-Null
        Copy-Item -LiteralPath $legacySettings -Destination $staleDst -Recurse -Force
        Remove-Item -LiteralPath $legacySettings -Recurse -Force
    }
}
$srcKind = if (Test-Path -LiteralPath (Join-Path $source '.git')) { 'Local checkout (Update-Shell.ps1)' } else { 'Release ZIP (Update-Shell.ps1)' }
$installMeta = @{ source = $srcKind; version = $version; installedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') }
Set-Content -LiteralPath $metadata -Value (ConvertTo-Json -InputObject $installMeta -Compress) -Encoding UTF8
Write-Output "Installed v$version at $target"
if ($Reload -and (Get-Process -Name yasb -ErrorAction SilentlyContinue)) {
    & yasbc reload
    if ($LASTEXITCODE -ne 0) { throw 'Files copied. YASB reload failed.' }
}
