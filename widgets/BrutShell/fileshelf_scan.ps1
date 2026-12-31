param(
    [Parameter(Mandatory = $true)][string]$ConfigBase64
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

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

function Get-FileKind {
    param([string]$Ext)
    switch ($Ext) {
        { $_ -in '.png','.jpg','.jpeg','.webp','.gif','.bmp','.avif','.svg','.ico','.jfif','.heic' } { return 'image' }
        { $_ -in '.mp4','.mkv','.webm','.mov','.avi','.wmv','.m4v','.flv' } { return 'video' }
        { $_ -in '.mp3','.wav','.flac','.ogg','.m4a','.aac','.opus','.wma' } { return 'audio' }
        { $_ -in '.zip','.7z','.rar','.tar','.gz','.bz2','.xz','.tgz' } { return 'archive' }
        { $_ -in '.pdf','.doc','.docx','.xls','.xlsx','.ppt','.pptx','.txt','.md','.csv','.rtf','.odt','.epub' } { return 'doc' }
        { $_ -in '.js','.ts','.tsx','.jsx','.py','.qml','.json','.yaml','.yml','.ps1','.cs','.cpp','.c','.h','.rs','.go','.html','.css','.sql','.xml','.sh' } { return 'code' }
        default { return 'other' }
    }
}

try {
    $json = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($ConfigBase64))
    $cfg = $json | ConvertFrom-Json
} catch {
    ConvertTo-Json -Compress -InputObject @{ ok = $false; error = 'Invalid scan configuration.'; categories = @(); items = @() }
    exit 0
}

$maxPerCat = if ($cfg.maxPerCategory -and [int]$cfg.maxPerCategory -ge 10) { [Math]::Min(200, [int]$cfg.maxPerCategory) } else { 60 }
$maxDepth  = if ($cfg.maxDepth -and [int]$cfg.maxDepth -ge 1) { [Math]::Min(5, [int]$cfg.maxDepth) } else { 3 }
$showHidden = [bool]$cfg.showHidden
$epoch = [DateTime]::new(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
$skipExts = @('.crdownload', '.part', '.tmp', '.opdownload')
$skipNames = @('desktop.ini', 'thumbs.db', '.ds_store')

$catSummaries = New-Object System.Collections.Generic.List[object]
$allItems = New-Object System.Collections.Generic.List[object]

foreach ($cat in @($cfg.categories)) {
    if (-not $cat) { continue }
    $cid = [string]$cat.id
    $cname = [string]$cat.name
    $cicon = if ($cat.icon) { [string]$cat.icon } else { [string][char]0xe8b7 }
    $ctone = if ($cat.tone) { [string]$cat.tone } else { 'sky' }
    $rootPath = Resolve-ShelfPath -RawPath $cat.path -CategoryId $cid
    $exists = [System.IO.Directory]::Exists($rootPath)
    $catFiles = New-Object System.Collections.Generic.List[object]
    $tagCounts = @{}

    if ($exists) {
        $queue = New-Object 'System.Collections.Generic.Queue[object]'
        $queue.Enqueue(@{ dir = $rootPath; rel = ''; depth = 0 })
        $visitedDirs = 0
        $maxDirs = 240
        while ($queue.Count -gt 0 -and $visitedDirs -lt $maxDirs) {
            $node = $queue.Dequeue()
            $visitedDirs++
            $curDir = $node.dir
            $rel = $node.rel
            $depth = $node.depth
            try {
                foreach ($filePath in [System.IO.Directory]::EnumerateFiles($curDir)) {
                    try {
                        $fi = [System.IO.FileInfo]::new($filePath)
                        if (-not $showHidden -and (([int]$fi.Attributes -band 6) -ne 0)) {
                            continue
                        }
                        $lowerName = $fi.Name.ToLowerInvariant()
                        if ($skipNames -contains $lowerName) { continue }
                        $ext = $fi.Extension.ToLowerInvariant()
                        if ($skipExts -contains $ext) { continue }
                        $mtimeMs = [long]([Math]::Floor(($fi.LastWriteTimeUtc - $epoch).TotalMilliseconds))
                        $topTag = if ($rel) { ($rel -split '/')[0] } else { '' }
                        $catFiles.Add([PSCustomObject]@{
                            categoryId   = $cid
                            categoryName = $cname
                            categoryTone = $ctone
                            categoryIcon = $cicon
                            name         = $fi.Name
                            ext          = $ext
                            kind         = (Get-FileKind $ext)
                            path         = $fi.FullName
                            dir          = $fi.DirectoryName
                            tag          = $rel
                            topTag       = $topTag
                            size         = [long]$fi.Length
                            mtime        = $mtimeMs
                        })
                    } catch {}
                }
            } catch {}

            if ($depth -lt $maxDepth) {
                try {
                    foreach ($subDir in [System.IO.Directory]::EnumerateDirectories($curDir)) {
                        try {
                            $di = [System.IO.DirectoryInfo]::new($subDir)
                            if (([int]$di.Attributes -band 1024) -ne 0) { continue }
                            if (-not $showHidden -and (([int]$di.Attributes -band 6) -ne 0)) { continue }
                            if ($di.Name.StartsWith('.')) { continue }
                            $nextRel = if ($rel) { "$rel/$($di.Name)" } else { $di.Name }
                            $queue.Enqueue(@{ dir = $di.FullName; rel = $nextRel; depth = $depth + 1 })
                        } catch {}
                    }
                } catch {}
            }
        }
    }

    $sorted = @($catFiles.ToArray() | Sort-Object -Property mtime -Descending | Select-Object -First $maxPerCat)
    foreach ($item in $sorted) {
        $tKey = if ($item.tag) { $item.tag } else { '' }
        if ($tKey) {
            if ($tagCounts.ContainsKey($tKey)) { $tagCounts[$tKey]++ } else { $tagCounts[$tKey] = 1 }
        }
        $allItems.Add($item)
    }

    $tagsOut = @($tagCounts.GetEnumerator() | Sort-Object -Property Value -Descending | ForEach-Object {
        @{ name = [string]$_.Key; count = [int]$_.Value }
    })

    $catSummaries.Add([PSCustomObject]@{
        id           = $cid
        name         = $cname
        path         = $rootPath
        icon         = $cicon
        tone         = $ctone
        exists       = $exists
        count        = $sorted.Count
        tags         = $tagsOut
    })
}

$globalItems = @($allItems.ToArray() | Sort-Object -Property mtime -Descending)
$nowMs = [long]([Math]::Floor(([DateTime]::UtcNow - $epoch).TotalMilliseconds))

ConvertTo-Json -Depth 6 -Compress -InputObject @{
    ok         = $true
    scannedAt  = $nowMs
    categories = $catSummaries.ToArray()
    items      = $globalItems
}
