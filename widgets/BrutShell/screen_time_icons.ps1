# Return icons in request order. No app is started and no icon files are written.
param([Parameter(Mandatory)][string]$PathsBase64)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$paths = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($PathsBase64)) | ConvertFrom-Json
$icons = foreach ($path in $paths) {
    $icon = $bitmap = $stream = $null
    try {
        if ($path -notmatch '^[a-z]:[\\/][^:]*\.exe$' -or ![IO.File]::Exists($path)) {
            ''
            continue
        }
        $icon = [Drawing.Icon]::ExtractAssociatedIcon($path)
        $bitmap = $icon.ToBitmap()
        $stream = [IO.MemoryStream]::new()
        $bitmap.Save($stream, [Drawing.Imaging.ImageFormat]::Png)
        'data:image/png;base64,' + [Convert]::ToBase64String($stream.ToArray())
    } catch {
        ''
    } finally {
        if ($stream) { $stream.Dispose() }
        if ($bitmap) { $bitmap.Dispose() }
        if ($icon) { $icon.Dispose() }
    }
}
ConvertTo-Json -InputObject @{ icons = @($icons) } -Compress
