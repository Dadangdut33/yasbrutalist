# Windows PowerShell launched by a newer PowerShell host may not resolve Get-FileHash.
function Get-CanonicalPath([string]$Path) {
    if (!$Path) { return '' }
    return [IO.Path]::GetFullPath($Path).TrimEnd('\', '/')
}

function Get-SnapshotHash([string]$Path) {
    $hash = [Security.Cryptography.SHA256]::Create()
    try {
        $stream = [IO.File]::OpenRead($Path)
        try { return [BitConverter]::ToString($hash.ComputeHash($stream)).Replace('-', '') }
        finally { $stream.Dispose() }
    } finally { $hash.Dispose() }
}

function Assert-SnapshotPath([string]$Root, [string]$Relative) {
    if ([IO.Path]::IsPathRooted($Relative) -or $Relative.Contains(':')) { throw 'Invalid backup path.' }
    if ([IO.Directory]::Exists($Root) -and ([IO.File]::GetAttributes($Root) -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'A snapshot folder is a link.'
    }
    $path = $Root
    foreach ($part in ($Relative -split '[\\/]')) {
        if (!$part -or $part -in @('.', '..') -or $part.EndsWith('.') -or $part.EndsWith(' ')) { throw 'Unsafe backup path.' }
        $path = Join-Path $path $part
        if ((Test-Path -LiteralPath $path) -and ((Get-Item -Force -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw 'A backup path contains a link.'
        }
    }
}

# Only retire known shell files when their replacements ship in this payload.
function Get-RelocatedShellFiles([string]$SourceRoot, [string]$DestRoot) {
    $map = Join-Path $SourceRoot 'shell\BrutShell\scripts\qml_moves.json'
    if (Test-Path -LiteralPath $map -PathType Leaf) {
        foreach ($group in (Get-Content -LiteralPath $map -Raw | ConvertFrom-Json)) {
            foreach ($dir in @($group.source, $group.destination)) {
                if ($dir -notmatch '^Brut(Kit|Menu|Shell)(/[a-zA-Z0-9_-]+)*$') { throw 'Invalid shell folder.' }
            }
            foreach ($name in $group.files) {
                if ($name -notmatch '^[a-zA-Z0-9_-]+\.(qml|js)$') { throw 'Invalid shell filename.' }
                $old = "shell/$($group.source)/$name"
                $new = "shell/$($group.destination)/$name"
                if ((Test-Path -LiteralPath (Join-Path $DestRoot $old) -PathType Leaf) -and
                    !(Test-Path -LiteralPath (Join-Path $SourceRoot $old)) -and
                    (Test-Path -LiteralPath (Join-Path $SourceRoot $new) -PathType Leaf)) {
                    Assert-SnapshotPath $DestRoot $old
                    $old
                }
            }
        }
    }
    $renames = Join-Path $SourceRoot 'shell\BrutShell\scripts\shell_renames.json'
    if (Test-Path -LiteralPath $renames -PathType Leaf) {
        $relRx = '^Brut(Kit|Menu|Shell)(/[a-zA-Z0-9_-]+)*/[a-zA-Z0-9_-]+(\.[a-zA-Z0-9_-]+)*\.(qml|js|ps1|cs)$'
        foreach ($item in (Get-Content -LiteralPath $renames -Raw | ConvertFrom-Json)) {
            if ($item.from -notmatch $relRx -or $item.to -notmatch $relRx) { throw 'Invalid shell rename path.' }
            $old = "shell/$($item.from)"
            $new = "shell/$($item.to)"
            if ((Test-Path -LiteralPath (Join-Path $DestRoot $old) -PathType Leaf) -and
                !(Test-Path -LiteralPath (Join-Path $SourceRoot $old)) -and
                (Test-Path -LiteralPath (Join-Path $SourceRoot $new) -PathType Leaf)) {
                Assert-SnapshotPath $DestRoot $old
                $old
            }
        }
    }
}

function Remove-RelocatedShellFile([string]$DestRoot, [string]$Relative, [string]$BackupDir) {
    $old = Join-Path $DestRoot $Relative
    if ($BackupDir) {
        $copy = Join-Path $BackupDir $Relative
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $copy) | Out-Null
        Copy-Item -LiteralPath $old -Destination $copy -ErrorAction Stop
    }
    Remove-Item -LiteralPath $old -Force -ErrorAction Stop
}
