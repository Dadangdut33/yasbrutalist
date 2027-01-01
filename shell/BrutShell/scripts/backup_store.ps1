# Supports native addon ZIPs, manager snapshots and incremental developer syncs.
Add-Type -AssemblyName System.IO.Compression.FileSystem

. (Join-Path $PSScriptRoot 'snapshot_io.ps1')

function Get-SnapshotTime($Item, $Meta) {
    if ($Item.Name -match '^(\d{8}-\d{6}-\d{3})-' ) {
        try { return [datetime]::ParseExact($Matches[1], 'yyyyMMdd-HHmmss-fff', $null) } catch {}
    }
    if ($Item.Name -match '^backup_.+_(\d{4}-\d{2}-\d{2}_\d{6})(?:\.zip)?$') {
        try { return [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd_HHmmss', $null) } catch {}
    }
    if ($Meta.timestamp) { try { return [datetime]$Meta.timestamp } catch {} }
    return $Item.LastWriteTime
}

function Get-SnapshotRoot([string]$Folder) {
    if ((Test-Path -LiteralPath (Join-Path $Folder 'backup-meta.json')) -and (Test-Path -LiteralPath (Join-Path $Folder 'files') -PathType Container)) { return Join-Path $Folder 'files' }
    if (!(Test-Path -LiteralPath (Join-Path $Folder 'config.yaml'))) {
        $children = @(Get-ChildItem -LiteralPath $Folder -Directory)
        if ($children.Count -eq 1 -and (Test-Path -LiteralPath (Join-Path $children[0].FullName 'config.yaml'))) {
            return $children[0].FullName
        }
    }
    return $Folder
}

function Read-BackupSettings($Entry) {
    if (!$Entry.hasConfig) { throw 'No config.yaml found in this snapshot.' }
    if (!$Entry.isZip) {
        $path = Join-Path $Entry.filesRoot 'config.yaml'
        Assert-SnapshotPath $Entry.filesRoot 'config.yaml'
        if ($Entry.meta.hashes -and $Entry.meta.hashes.'config.yaml' -ne (Get-SnapshotHash $path)) {
            throw 'Invalid settings checksum.'
        }
        return [IO.File]::ReadAllText($path)
    }
    $zip = [IO.Compression.ZipFile]::OpenRead($Entry.path)
    try {
        $file = $zip.GetEntry($Entry.configMember)
        if (!$file -or $file.Length -gt 16MB) { throw 'Invalid configuration in archive.' }
        $reader = [IO.StreamReader]::new($file.Open())
        try { return $reader.ReadToEnd() } finally { $reader.Dispose() }
    } finally { $zip.Dispose() }
}

function Get-BackupInventory([string]$DestRoot, [string]$Starter = '') {
    $root = Get-BackupRoot $DestRoot
    if (!(Test-Path -LiteralPath $root)) { return }
    $items = foreach ($item in Get-ChildItem -LiteralPath $root -Force) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        if (!$item.PSIsContainer -and $item.Extension -ne '.zip') { continue }
        $meta = $null
        $kind = if ($item.Name -like 'backup_*') { 'yasb-addon' }
                elseif ($item.Name -match '^\d{8}-\d{6}-\d{3}-(.+)$') { $Matches[1] }
                else { 'backup' }
        $entry = [pscustomobject]@{
            name=$item.Name; path=$item.FullName; filesRoot=''; kind=$kind; shell='Yasbrutalist'
            date=''; sortTicks=0; fileCount=0; starter=$false; barCount=0; hasConfig=$false; hasSettings=$false; hasShell=$false
            isZip=!$item.PSIsContainer; configMember=''; issue=''; meta=$null
        }
        try {
            if ($entry.isZip) {
                $zip = [IO.Compression.ZipFile]::OpenRead($item.FullName)
                try {
                    $members = @($zip.Entries | Where-Object { $_.Name })
                    $entry.fileCount = $members.Count
                    $config = $zip.GetEntry('config.yaml')
                    if (!$config) { $config = $members | Where-Object { $_.FullName -match '^[^/\\]+[/\\]config\.yaml$' } | Select-Object -First 1 }
                    if ($config) { $entry.configMember = $config.FullName; $entry.hasConfig = $true }
                    $entry.hasShell = [bool]($members | Where-Object { $_.FullName -match '(^|/)(shell/|widgets/|themes/|layouts/|manifest\.json$)' } | Select-Object -First 1)
                } finally { $zip.Dispose() }
            } else {
                $metaPath = Join-Path $item.FullName 'backup-meta.json'
                if (Test-Path -LiteralPath $metaPath) {
                    $meta = [IO.File]::ReadAllText($metaPath) | ConvertFrom-Json
                    $entry.meta = $meta
                    if ($meta.kind) { $entry.kind = [string]$meta.kind }
                    if ($meta.previousShell) { $entry.shell = [string]$meta.previousShell }
                }
                $dir = Get-SnapshotRoot $item.FullName
                if ($dir -ne $item.FullName) { Assert-SnapshotPath $item.FullName (Split-Path $dir -Leaf) }
                $entry.filesRoot = $dir
                $entry.hasConfig = [IO.File]::Exists((Join-Path $dir 'config.yaml'))
                $entry.fileCount = if ($meta.fileCount) { $meta.fileCount } else { @([IO.Directory]::GetFiles($dir,'*','AllDirectories')).Count }
                $entry.hasShell = [bool](@('shell','widgets','themes','layouts','manifest.json','styles.css') | Where-Object { Test-Path -LiteralPath (Join-Path $dir $_) })
            }
            if ($entry.hasConfig) {
                $raw = Read-BackupSettings $entry
                $entry.hasSettings = $raw.StartsWith('# Yasbrutalist v1 ')
                if ($entry.hasSettings) {
                    $entry.starter = $raw.Replace("`r","").Trim() -ceq $Starter
                    try {
                        $layout = $raw.Split("`n", 2)[0].Substring('# Yasbrutalist v1 '.Length) | ConvertFrom-Json
                        $entry.barCount = $layout.bars.Count
                    } catch { $entry.hasSettings = $false }
                }
            }
            if (!$entry.fileCount) { throw 'Empty snapshot.' }
        } catch { $entry.issue = 'Cannot read this snapshot. ' + $_.Exception.Message }
        $time = Get-SnapshotTime $item $meta
        $entry.sortTicks = $time.Ticks
        $entry.date = $time.ToString('yyyy-MM-dd HH:mm:ss')
        $entry
    }
    $items | Sort-Object -Property sortTicks, name -Descending
}

function New-FullBackup([string]$DestRoot, [string]$Tag) {
    $DestRoot = Get-CanonicalPath $DestRoot
    $backupRoot = Get-BackupRoot $DestRoot
    $folderName = (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + $Tag
    $folder = Join-Path $backupRoot $folderName
    $filesDir = Join-Path $folder 'files'
    New-Item -ItemType Directory -Force -Path $filesDir | Out-Null
    $skipNames = @('yasb.log', '.env', '__pycache__', '.git', '.DS_Store', 'Thumbs.db')
    $copied = @()
    $hashes = @{}
    foreach ($f in @(Get-ChildItem -LiteralPath $DestRoot -Recurse -File -Force)) {
        $rel = $f.FullName.Substring($DestRoot.Length).TrimStart('\', '/')
        if ($f.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        $parts = $rel -split '[\\/]'
        $skip = $false
        foreach ($p in $parts) { if ($skipNames -contains $p) { $skip = $true; break } }
        if ($skip -or $rel.EndsWith('.log') -or $rel.EndsWith('.lock') -or $rel.EndsWith('.tmp')) { continue }
        $dst = Join-Path $filesDir $rel
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
        Copy-Item -LiteralPath $f.FullName -Destination $dst -Force
        $key = $rel.Replace('\', '/')
        $hashes[$key] = (Get-SnapshotHash $dst)
        if ($hashes[$key] -ne (Get-SnapshotHash $f.FullName)) { throw "Backup verification failed for $key." }
        $copied += $key
    }
    $metaObj = [ordered]@{
        kind          = $Tag
        timestamp     = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
        target        = $DestRoot
        previousShell = 'Yasbrutalist'
        fileCount     = $copied.Count
        files         = $copied
        hashes        = $hashes
    }
    Set-Content -LiteralPath (Join-Path $folder 'backup-meta.json') -Value (ConvertTo-Json -InputObject $metaObj -Depth 4) -Encoding UTF8
    return @{ name = $folderName; path = $folder; fileCount = $copied.Count }
}

function Restore-Snapshot($Entry, [string]$DestRoot, [switch]$WithConfig) {
    $DestRoot = Get-CanonicalPath $DestRoot
    $tmp = $null
    $written = [Collections.Generic.List[string]]::new()
    try {
        if ($WithConfig -and !$Entry.hasConfig) { throw 'This snapshot does not contain config.yaml.' }
        $sourceRoot = $Entry.filesRoot
        if ($Entry.isZip) {
            $tmp = Join-Path ([IO.Path]::GetTempPath()) ('yasb-restore-' + [guid]::NewGuid().ToString('N'))
            [void][IO.Directory]::CreateDirectory($tmp)
            $zip = [IO.Compression.ZipFile]::OpenRead($Entry.path)
            try {
                foreach ($member in $zip.Entries) {
                    if (!$member.Name) { continue }
                    Assert-SnapshotPath $tmp $member.FullName
                    $out = Join-Path $tmp $member.FullName
                    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($out))
                    [IO.Compression.ZipFileExtensions]::ExtractToFile($member, $out, $false)
                }
            } finally { $zip.Dispose() }
            $sourceRoot = Get-SnapshotRoot $tmp
        }
        $sourceRoot = Get-CanonicalPath $sourceRoot
        $files = @(Get-ChildItem -LiteralPath $sourceRoot -Recurse -File -Force)
        if ($Entry.meta.files -and $files.Count -ne $Entry.meta.files.Count) { throw 'Snapshot is incomplete.' }
        $plan = foreach ($file in $files) {
            $rel = $file.FullName.Substring($sourceRoot.Length).TrimStart('\', '/').Replace('\', '/')
            if ($Entry.meta.files -and $rel -notin $Entry.meta.files) { throw "Unexpected file in snapshot: $rel" }
            if ($rel -in @('backup-meta.json','yasb.log','.env') -or $rel -match '^\.git/' -or $rel -match '\.(log|lock|tmp)$') { continue }
            if (!$WithConfig -and $rel -in @('config.yaml','config.yaml.bak')) { continue }
            Assert-SnapshotPath $sourceRoot $rel
            Assert-SnapshotPath $DestRoot $rel
            $dst = Join-Path $DestRoot $rel
            if ([IO.Directory]::Exists($dst)) { throw "A directory blocks $rel." }
            $hash = (Get-SnapshotHash $file.FullName)
            if ($Entry.meta.hashes -and $Entry.meta.hashes.$rel -ne $hash) { throw "Invalid checksum for $rel." }
            if ([IO.File]::Exists($dst) -and (Get-SnapshotHash $dst) -eq $hash) { continue }
            [pscustomobject]@{rel=$rel; from=$file.FullName; to=$dst; hash=$hash; last=($rel -eq 'config.yaml')}
        }
        $plan = @($plan | Sort-Object last,rel)
        if (!$plan.Count) { return @{ok=$true; restoredFiles=0; message='The selected files already match your installation.'} }
        $safety = New-FullBackup $DestRoot 'pre-restore'
        foreach ($op in $plan) {
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($op.to))
            $written.Add($op.rel)
            [IO.File]::Copy($op.from,$op.to,$true)
            if ((Get-SnapshotHash $op.to) -ne $op.hash) { throw "Could not verify $($op.rel)." }
        }
        return @{ok=$true; restoredFiles=$plan.Count; backupName=$Entry.name; safetyBackup=$safety.name
            configRestored=[bool]$WithConfig; message="Restored $($plan.Count) files. Safety backup saved as $($safety.name). Reload YASB to apply."}
    } catch {
        $cause = $_.Exception.Message
        if ($written.Count) {
            $incomplete = $false
            foreach ($rel in $written) {
                $before = Join-Path $safety.path "files\$rel"
                $target = Join-Path $DestRoot $rel
                try {
                    if ([IO.File]::Exists($before)) { [IO.File]::Copy($before,$target,$true) }
                    else { [IO.File]::Delete($target) }
                } catch { $incomplete = $true }
            }
            if ($incomplete) { throw "$cause Rollback incomplete. Safety backup: $($safety.path)" }
        }
        throw $cause
    } finally {
        if ($tmp -and (Test-Path -LiteralPath $tmp)) { Remove-Item -LiteralPath $tmp -Recurse -Force }
    }
}
