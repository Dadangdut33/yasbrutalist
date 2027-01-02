param(
    [string]$ConfigBase64 = '',
    [string]$CachePath = '',
    [switch]$HaveCached,
    [switch]$Force,
    [switch]$ClearCache
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$sw = [Diagnostics.Stopwatch]::StartNew()

function Get-CacheBytes([string]$DataFile, [string]$MetaFile) {
    [long]$total = 0
    foreach ($p in @($DataFile, $MetaFile)) {
        if ($p -and [System.IO.File]::Exists($p)) {
            try { $total += [System.IO.FileInfo]::new($p).Length } catch {}
        }
    }
    return $total
}

if ($ClearCache) {
    $cf = if ($CachePath) { $CachePath.Trim() } else { '' }
    $mf = if ($cf) { "$cf.meta" } else { '' }
    foreach ($p in @($cf, $mf, "$cf.tmp", "$mf.tmp")) {
        if ($p -and [System.IO.File]::Exists($p)) {
            try { [System.IO.File]::Delete($p) } catch {}
        }
    }
    [Console]::Out.WriteLine((ConvertTo-Json -Compress -InputObject ([ordered]@{
        ok         = $true
        cleared    = $true
        cacheBytes = 0
    })))
    exit 0
}

function Resolve-ShelfPath {
    param([string]$RawPath, [string]$CategoryId)
    $p = [string]$RawPath
    if (-not $p -or $p.Trim() -eq '') {
        if ($CategoryId -eq 'screenshots') {
            $p = Join-Path ([Environment]::GetFolderPath('MyPictures')) 'Screenshots'
        } elseif ($CategoryId -eq 'pictures') {
            $p = [Environment]::GetFolderPath('MyPictures')
        } elseif ($CategoryId -eq 'documents') {
            $p = [Environment]::GetFolderPath('MyDocuments')
        } elseif ($CategoryId -eq 'desktop') {
            $p = [Environment]::GetFolderPath('Desktop')
        } elseif ($CategoryId -eq 'videos') {
            $p = [Environment]::GetFolderPath('MyVideos')
        } else {
            $p = Join-Path $env:USERPROFILE 'Downloads'
        }
    } else {
        $p = [Environment]::ExpandEnvironmentVariables($p.Trim())
        if ($p.StartsWith('~/') -or $p.StartsWith('~\')) {
            $p = Join-Path $env:USERPROFILE $p.Substring(2)
        }
    }
    try { return [System.IO.Path]::GetFullPath($p) } catch { return $p }
}

$imgSet = [System.Collections.Generic.HashSet[string]]::new([string[]]@('.png','.jpg','.jpeg','.webp','.gif','.bmp','.avif','.svg','.ico','.jfif','.heic'), [System.StringComparer]::OrdinalIgnoreCase)
$vidSet = [System.Collections.Generic.HashSet[string]]::new([string[]]@('.mp4','.mkv','.webm','.mov','.avi','.wmv','.m4v','.flv'), [System.StringComparer]::OrdinalIgnoreCase)
$audSet = [System.Collections.Generic.HashSet[string]]::new([string[]]@('.mp3','.wav','.flac','.ogg','.m4a','.aac','.opus','.wma'), [System.StringComparer]::OrdinalIgnoreCase)
$arcSet = [System.Collections.Generic.HashSet[string]]::new([string[]]@('.zip','.7z','.rar','.tar','.gz','.bz2','.xz','.tgz'), [System.StringComparer]::OrdinalIgnoreCase)
$docSet = [System.Collections.Generic.HashSet[string]]::new([string[]]@('.pdf','.doc','.docx','.xls','.xlsx','.ppt','.pptx','.txt','.md','.csv','.rtf','.odt','.epub'), [System.StringComparer]::OrdinalIgnoreCase)
$codSet = [System.Collections.Generic.HashSet[string]]::new([string[]]@('.js','.ts','.tsx','.jsx','.py','.qml','.json','.yaml','.yml','.ps1','.cs','.cpp','.c','.h','.rs','.go','.html','.css','.sql','.xml','.sh'), [System.StringComparer]::OrdinalIgnoreCase)
$skipExts = [System.Collections.Generic.HashSet[string]]::new([string[]]@('.crdownload','.part','.tmp','.opdownload'), [System.StringComparer]::OrdinalIgnoreCase)
$skipNames = [System.Collections.Generic.HashSet[string]]::new([string[]]@('desktop.ini','thumbs.db','.ds_store'), [System.StringComparer]::OrdinalIgnoreCase)
$skipDirs = [System.Collections.Generic.HashSet[string]]::new([string[]]@('node_modules','.git','__pycache__','.venv','venv','$recycle.bin','system volume information','.vs','.idea','.cargo','.nuget'), [System.StringComparer]::OrdinalIgnoreCase)

function Get-FileKind([string]$Ext) {
    if ([string]::IsNullOrEmpty($Ext)) { return 'other' }
    if ($imgSet.Contains($Ext)) { return 'image' }
    if ($vidSet.Contains($Ext)) { return 'video' }
    if ($audSet.Contains($Ext)) { return 'audio' }
    if ($arcSet.Contains($Ext)) { return 'archive' }
    if ($docSet.Contains($Ext)) { return 'doc' }
    if ($codSet.Contains($Ext)) { return 'code' }
    return 'other'
}

try {
    $json = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($ConfigBase64))
    $cfg = $json | ConvertFrom-Json
} catch {
    [Console]::Out.WriteLine((ConvertTo-Json -Compress -InputObject @{ ok = $false; error = 'Invalid scan configuration.'; categories = @(); items = @() }))
    exit 0
}

$epoch = [DateTime]::new(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
$epochTicks = $epoch.Ticks
$nowMs = [long]([Math]::Floor(([DateTime]::UtcNow - $epoch).TotalMilliseconds))
$cacheFile = if ($CachePath) { $CachePath.Trim() } else { '' }
$metaFile = if ($cacheFile) { "$cacheFile.meta" } else { '' }

# Ultra-fast metadata-only directory-mtime cache check (reads only tiny .meta file)
if (-not $Force -and $cacheFile -and [System.IO.File]::Exists($metaFile) -and [System.IO.File]::Exists($cacheFile)) {
    try {
        $rawMeta = [System.IO.File]::ReadAllText($metaFile, [Text.Encoding]::UTF8)
        if ($rawMeta) {
            $meta = $rawMeta | ConvertFrom-Json
            $ageMs = $nowMs - [long]($meta.scannedAt)
            if ($meta.configSig -eq $json -and $ageMs -ge 0 -and $ageMs -lt 900000 -and $null -ne $meta.dirMtimes) {
                $stillValid = $true
                foreach ($prop in $meta.dirMtimes.PSObject.Properties) {
                    $dPath = [string]$prop.Name
                    $expectedTicks = [string]$prop.Value
                    if ($expectedTicks -eq '-1') {
                        if ([System.IO.Directory]::Exists($dPath)) { $stillValid = $false; break }
                    } else {
                        if (-not [System.IO.Directory]::Exists($dPath)) { $stillValid = $false; break }
                        $actualTicks = [System.IO.Directory]::GetLastWriteTimeUtc($dPath).Ticks.ToString()
                        if ($actualTicks -ne $expectedTicks) { $stillValid = $false; break }
                    }
                }
                if ($stillValid) {
                    $sw.Stop()
                    if ($HaveCached) {
                        [Console]::Out.WriteLine((ConvertTo-Json -Compress -InputObject ([ordered]@{
                            ok         = $true
                            cached     = $true
                            unchanged  = $true
                            scanMs     = [int]$sw.ElapsedMilliseconds
                            scannedAt  = [long]$meta.scannedAt
                            cacheBytes = (Get-CacheBytes $cacheFile $metaFile)
                        })))
                    } else {
                        # Stream cached snapshot JSON directly without re-parsing/re-serializing
                        $cachedJson = [System.IO.File]::ReadAllText($cacheFile, [Text.Encoding]::UTF8).Trim()
                        if ($cachedJson.StartsWith('{')) {
                            [Console]::Out.WriteLine($cachedJson)
                            exit 0
                        }
                    }
                    exit 0
                }
            }
        }
    } catch {}
}

$catSummaries = New-Object System.Collections.Generic.List[object]
$globalKeys = New-Object System.Collections.Generic.List[long]
$globalVals = New-Object System.Collections.Generic.List[object]
$dirMtimes = [ordered]@{}

foreach ($cat in @($cfg.categories)) {
    if (-not $cat) { continue }
    $limits = if ($cat.options) { $cat.options } else { $cfg }
    # Zero explicitly requests no limit. Missing fields retain the original defaults.
    $maxPerSubfolder = [Math]::Max(0, [Math]::Min(1000, [int]$limits.maxPerSubfolder))
    $maxPerCat = if ($limits.maxPerCategory -eq 0) { 0 } elseif ( [int]$limits.maxPerCategory -ge 10) { [Math]::Min(1000, [int]$limits.maxPerCategory) } else { 60 }
    $maxDepth  = if ($limits.maxDepth -eq 0) { 0 } elseif ( [int]$limits.maxDepth -ge 1) { [Math]::Min(15, [int]$limits.maxDepth) } else { 3 }
    $showHidden = [bool]$limits.showHidden
    $cid = [string]$cat.id
    $cname = [string]$cat.name
    $cicon = if ($cat.icon) { [string]$cat.icon } else { [string][char]0xe8b7 }
    $ctone = if ($cat.tone) { [string]$cat.tone } else { 'sky' }
    $rootPath = Resolve-ShelfPath -RawPath $cat.path -CategoryId $cid
    $exists = [System.IO.Directory]::Exists($rootPath)
    $keysList = New-Object System.Collections.Generic.List[long]
    $valsList = New-Object System.Collections.Generic.List[object]
    $tagCounts = @{}

    if ($exists) {
        $queue = New-Object 'System.Collections.Generic.Queue[object]'
        $queue.Enqueue([object[]]@([System.IO.DirectoryInfo]::new($rootPath), '', 0))
        while ($queue.Count -gt 0) {
            $node = $queue.Dequeue()
            $curDi = [System.IO.DirectoryInfo]$node[0]
            $rel = [string]$node[1]
            $depth = [int]$node[2]
            $dirMtimes[$curDi.FullName] = [System.IO.Directory]::GetLastWriteTimeUtc($curDi.FullName).Ticks.ToString()

            try {
                foreach ($fi in $curDi.EnumerateFiles()) {
                    if (-not $showHidden -and (([int]$fi.Attributes -band 6) -ne 0)) { continue }
                    if ($skipNames.Contains($fi.Name)) { continue }
                    $ext = $fi.Extension
                    if ($ext -and $skipExts.Contains($ext)) { continue }
                    $ticks = $fi.LastWriteTimeUtc.Ticks
                    # Negate ticks so native CLR ascending Array.Sort orders newest first with zero PS callbacks
                    $keysList.Add(-$ticks)
                    $valsList.Add([object[]]@($ticks, $fi, $rel))
                }
            } catch {}

            if (!$maxDepth -or $depth -lt $maxDepth) {
                try {
                    foreach ($subDi in $curDi.EnumerateDirectories()) {
                        if (([int]$subDi.Attributes -band 1024) -ne 0) { continue }
                        if (-not $showHidden -and (([int]$subDi.Attributes -band 6) -ne 0)) { continue }
                        $dName = $subDi.Name
                        if ($dName.StartsWith('.') -or $skipDirs.Contains($dName)) { continue }
                        $nextRel = if ($rel) { "$rel/$dName" } else { $dName }
                        $queue.Enqueue([object[]]@($subDi, $nextRel, ($depth + 1)))
                    }
                } catch {}
            }
        }
    } else {
        $dirMtimes[$rootPath] = '-1'
    }

    $count = $keysList.Count
    $take = 0
    if ($count -gt 0) {
        $kArr = $keysList.ToArray()
        $vArr = $valsList.ToArray()
        if ($count -gt 1) {
            # Explicit array types prevent PowerShell from sorting a converted copy of the values.
            [System.Array]::Sort([Array]$kArr, [Array]$vArr, 0, $count)
        }
        for ($i = 0; $i -lt $count; $i++) {
            if ($maxPerCat -and $take -ge $maxPerCat) { break }
            $entry = $vArr[$i]
            $ticks = [long]$entry[0]
            $fi = [System.IO.FileInfo]$entry[1]
            $rel = [string]$entry[2]
            # Select newest files per relative path before counting against the folder total.
            if ($rel -and $maxPerSubfolder -and $tagCounts[$rel] -ge $maxPerSubfolder) { continue }
            $take++
            $extLower = $fi.Extension.ToLowerInvariant()
            $mtimeMs = [long]([Math]::Floor(($ticks - $epochTicks) / 10000.0))
            $topTag = if ($rel) { ($rel -split '/')[0] } else { '' }
            if ($rel) {
                if ($tagCounts.ContainsKey($rel)) { $tagCounts[$rel]++ } else { $tagCounts[$rel] = 1 }
            }
            $globalKeys.Add(-$mtimeMs)
            $globalVals.Add([ordered]@{
                categoryId   = $cid
                categoryName = $cname
                categoryTone = $ctone
                categoryIcon = $cicon
                name         = $fi.Name
                ext          = $extLower
                kind         = (Get-FileKind $extLower)
                path         = $fi.FullName
                dir          = $fi.DirectoryName
                tag          = $rel
                topTag       = $topTag
                size         = [long]$fi.Length
                mtime        = $mtimeMs
            })
        }
    }

    $tagsOut = @($tagCounts.GetEnumerator() | Sort-Object -Property Value -Descending | ForEach-Object {
        @{ name = [string]$_.Key; count = [int]$_.Value }
    })

    $catSummaries.Add([ordered]@{
        id     = $cid
        name   = $cname
        path   = $rootPath
        icon   = $cicon
        tone   = $ctone
        exists = $exists
        count  = $take
        tags   = $tagsOut
    })
}

$gCount = $globalKeys.Count
$globalArr = @()
if ($gCount -gt 0) {
    $gkArr = $globalKeys.ToArray()
    $gvArr = $globalVals.ToArray()
    if ($gCount -gt 1) {
        [System.Array]::Sort([Array]$gkArr, [Array]$gvArr, 0, $gCount)
    }
    $globalArr = $gvArr
}

$sw.Stop()
$scannedAt = [long]([Math]::Floor(([DateTime]::UtcNow - $epoch).TotalMilliseconds))
$cacheBytes = [long]0
$resultObj = [ordered]@{
    ok         = $true
    cached     = $false
    scanMs     = [int]$sw.ElapsedMilliseconds
    scannedAt  = $scannedAt
    cacheBytes = 0
    configSig  = $json
    categories = $catSummaries.ToArray()
    items      = $globalArr
}

# Persist snapshot + tiny metadata file atomically for instant startup hydration & mtime checks
if ($cacheFile) {
    try {
        $parent = [System.IO.Path]::GetDirectoryName($cacheFile)
        if ($parent -and -not [System.IO.Directory]::Exists($parent)) {
            [System.IO.Directory]::CreateDirectory($parent) | Out-Null
        }
        $utf8 = [Text.UTF8Encoding]::new($false)
        $cacheObj = [ordered]@{
            ok         = $true
            cached     = $true
            scanMs     = 0
            scannedAt  = $scannedAt
            configSig  = $json
            categories = $resultObj.categories
            items      = $resultObj.items
        }
        $tmpData = "$cacheFile.tmp"
        [System.IO.File]::WriteAllText($tmpData, (ConvertTo-Json -Depth 6 -Compress -InputObject $cacheObj), $utf8)
        if ([System.IO.File]::Exists($cacheFile)) { [System.IO.File]::Delete($cacheFile) }
        [System.IO.File]::Move($tmpData, $cacheFile)

        $metaObj = [ordered]@{
            scannedAt = $scannedAt
            configSig = $json
            dirMtimes = $dirMtimes
        }
        $tmpMeta = "$metaFile.tmp"
        [System.IO.File]::WriteAllText($tmpMeta, (ConvertTo-Json -Depth 4 -Compress -InputObject $metaObj), $utf8)
        if ([System.IO.File]::Exists($metaFile)) { [System.IO.File]::Delete($metaFile) }
        [System.IO.File]::Move($tmpMeta, $metaFile)
        $cacheBytes = Get-CacheBytes $cacheFile $metaFile
    } catch {}
}

$resultObj.cacheBytes = $cacheBytes
$serialized = ConvertTo-Json -Depth 6 -Compress -InputObject $resultObj
[Console]::Out.WriteLine($serialized)
