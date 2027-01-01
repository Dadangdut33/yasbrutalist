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
