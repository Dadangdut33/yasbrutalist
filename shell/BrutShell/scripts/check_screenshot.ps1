# YASB 3 queues screenshot() and returns void. Verify a new, complete PNG before notifying.
param([string]$Bar, [long]$Since)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$folder = Join-Path $HOME 'Pictures\YASB_Screenshots'
$prefix = "yasb_bar_${Bar}_"
$deadline = [DateTime]::UtcNow.AddSeconds(4)
do {
    if (Test-Path -LiteralPath $folder) {
        $files = Get-ChildItem -LiteralPath $folder -File -Filter 'yasb_bar_*.png'
        foreach ($file in $files) {
            if (!$file.Name.StartsWith($prefix) -or $file.Name.Substring($prefix.Length) -notmatch '^\d{8}_\d{6}\.png$') { continue }
            if ([DateTimeOffset]::new($file.LastWriteTimeUtc).ToUnixTimeMilliseconds() -lt $Since -or $file.Length -lt 20) { continue }
            try {
                $stream = $file.OpenRead()
                try {
                    $null = $stream.Seek(-8, [IO.SeekOrigin]::End)
                    $tail = New-Object byte[] 4
                    if ($stream.Read($tail,0,4) -eq 4 -and [Text.Encoding]::ASCII.GetString($tail) -eq 'IEND') {
                        @{ name = $file.Name; url = ([Uri]$file.FullName).AbsoluteUri } | ConvertTo-Json -Compress
                        return
                    }
                } finally { $stream.Dispose() }
            } catch [IO.IOException] { continue }
        }
    }
    Start-Sleep -Milliseconds 100
} while ([DateTime]::UtcNow -lt $deadline)
'{}'
