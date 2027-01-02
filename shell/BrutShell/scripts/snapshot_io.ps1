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

# Clean-sync internal shell/ files: back up and retire any file in DestRoot\shell
# that is no longer shipped in SourceRoot\shell (keeps config.yaml and custom widgets untouched).
function Get-RelocatedShellFiles([string]$SourceRoot, [string]$DestRoot) {
    $srcShell = Join-Path $SourceRoot 'shell'
    $dstShell = Join-Path $DestRoot 'shell'
    if (!(Test-Path -LiteralPath (Join-Path $srcShell 'BrutShell\Shell.qml') -PathType Leaf)) { return }
    if (!(Test-Path -LiteralPath $dstShell -PathType Container)) { return }
    Assert-SnapshotPath $DestRoot 'shell'
    $rootNorm = (Get-CanonicalPath $DestRoot).TrimEnd('\', '/')
    $stack = New-Object System.Collections.Generic.Stack[string]
    $stack.Push($dstShell)
    $obsolete = New-Object System.Collections.Generic.List[string]
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        foreach ($item in @(Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue)) {
            $rel = $item.FullName.Substring($rootNorm.Length).TrimStart('\', '/').Replace('\', '/')
            Assert-SnapshotPath $DestRoot $rel
            if ($item.PSIsContainer) {
                $stack.Push($item.FullName)
            } elseif (!(Test-Path -LiteralPath (Join-Path $SourceRoot $rel) -PathType Leaf)) {
                $obsolete.Add($rel)
            }
        }
    }
    $obsolete | Sort-Object
}

function Remove-RelocatedShellFile([string]$DestRoot, [string]$Relative, [string]$BackupDir) {
    $old = Join-Path $DestRoot $Relative
    if ($BackupDir) {
        $copy = Join-Path $BackupDir $Relative
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $copy) | Out-Null
        Copy-Item -LiteralPath $old -Destination $copy -ErrorAction Stop
    }
    Remove-Item -LiteralPath $old -Force -ErrorAction Stop
    $shellRoot = (Get-CanonicalPath (Join-Path $DestRoot 'shell')).TrimEnd('\', '/')
    $parent = Split-Path -Parent $old
    while ($parent -and (Get-CanonicalPath $parent).TrimEnd('\', '/').StartsWith($shellRoot + '\', [StringComparison]::OrdinalIgnoreCase)) {
        if (@(Get-ChildItem -LiteralPath $parent -Force -ErrorAction SilentlyContinue).Count -gt 0) { break }
        Remove-Item -LiteralPath $parent -Force -ErrorAction SilentlyContinue
        $parent = Split-Path -Parent $parent
    }
}
