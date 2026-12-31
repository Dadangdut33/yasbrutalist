param(
    [ValidateSet("fetch", "search")]
    [string]$Mode = "fetch",
    [string]$Title = "",
    [string]$Artist = "",
    [string]$Album = "",
    [double]$Duration = 0,
    [string]$Providers = "lrclib,netease,petitlyrics,kugou",
    [switch]$Fallback,
    [switch]$AllowPlain,
    [switch]$CachedOnly,
    [string]$Version = "1.0"
)

$ErrorActionPreference = "SilentlyContinue"
$ProgressPreference = "SilentlyContinue"
[Console]::OutputEncoding = [Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Emit([hashtable]$obj) {
    ConvertTo-Json -InputObject $obj -Depth 8 -Compress
}

function Clean-Query([string]$text) {
    if (-not $text) { return "" }
    $s = $text.Trim()
    $s = $s -replace '\s*\((?:feat\.?|ft\.?|with|official\s+(?:music\s+)?(?:video|audio|lyric\s*video|mv|visualizer)|remaster(?:ed)?(?:\s+\d{4})?|lyrics?|hd|4k|audio|video|explicit|clean|radio\s+edit)[^)]*\)', ''
    $s = $s -replace '\s*\[(?:feat\.?|ft\.?|official\s+(?:music\s+)?(?:video|audio|lyric\s*video|mv|visualizer)|remaster(?:ed)?(?:\s+\d{4})?|lyrics?|hd|4k|audio|video|explicit|clean|mv)[^\]]*\]', ''
    $s = $s -replace '\s+(?:feat\.?|ft\.?)\s+.+$', ''
    $s = $s -replace '\s+-\s+(?:Topic|VEVO)$', ''
    $s = $s -replace '\s{2,}', ' '
    return $s.Trim()
}

function Clean-Artist([string]$text) {
    if (-not $text) { return "" }
    $s = ($text -replace '\s*-\s*Topic$', '') -replace '\s+VEVO$', ''
    $s = $s -replace '\s*(?:feat\.?|ft\.?)\s+.+$', ''
    return $s.Trim()
}

function Norm-Text([string]$text) {
    if (-not $text) { return "" }
    $s = (Clean-Query $text).ToLowerInvariant()
    $s = $s -replace '[\p{P}\p{S}\s]+', ''
    return $s
}

function Get-ProviderLabel([string]$id) {
    switch ($id) {
        "lrclib" { "LRCLIB" }
        "netease" { "NetEase" }
        "petitlyrics" { "PetitLyrics" }
        "kugou" { "Kugou" }
        default { $id }
    }
}

function Invoke-HttpText([string]$Url, [string]$Method = "GET", [string]$Body = "", [hashtable]$Headers = @{}, [int]$TimeoutMs = 5500) {
    try {
        $req = [Net.HttpWebRequest]::Create($Url)
        $req.Method = $Method
        $req.Timeout = $TimeoutMs
        $req.ReadWriteTimeout = $TimeoutMs
        $req.AutomaticDecompression = [Net.DecompressionMethods]::GZip -bor [Net.DecompressionMethods]::Deflate
        $req.UserAgent = "Yasbrutalist $Version (https://github.com/Dadangdut33/yasbrutalist)"
        foreach ($k in $Headers.Keys) {
            if ($k -ieq "User-Agent") { $req.UserAgent = [string]$Headers[$k] }
            elseif ($k -ieq "Referer") { $req.Referer = [string]$Headers[$k] }
            elseif ($k -ieq "Content-Type") { $req.ContentType = [string]$Headers[$k] }
            else { $req.Headers[$k] = [string]$Headers[$k] }
        }
        if ($Method -eq "POST" -and $Body) {
            if (-not $req.ContentType) { $req.ContentType = "application/x-www-form-urlencoded; charset=utf-8" }
            $bytes = [Text.Encoding]::UTF8.GetBytes($Body)
            $req.ContentLength = $bytes.Length
            $rs = $req.GetRequestStream()
            $rs.Write($bytes, 0, $bytes.Length)
            $rs.Close()
        }
        $resp = $req.GetResponse()
        try {
            $stream = $resp.GetResponseStream()
            $sr = New-Object IO.StreamReader($stream, [Text.Encoding]::UTF8)
            return $sr.ReadToEnd()
        } finally {
            $resp.Close()
        }
    } catch {
        return $null
    }
}

function Get-CreditRegex() {
    return '^\s*(?:\[\d+:\d+(?:\.\d+)?\]\s*)*(?:<\d+:\d+(?:\.\d+)?>\s*)*(?:作词|作詞|作曲|编曲|編曲|制作人?|製作人?|混音|母带|母帶|录音|錄音|监制|監製|出品|发行|發行|词|曲|统筹|統籌|企划|企劃|策划|策劃|和声|和聲|吉他|贝斯|貝斯|鼓|键盘|鍵盤|弦乐|弦樂|OP|SP|Lyrics?\s*(?:by)?|Lyricist|Composed?\s*(?:by)?|Composer|Arranged?\s*(?:by)?|Arranger|Produced?\s*(?:by)?|Producer|Mixed\s*(?:by)?|Mixing|Mastered\s*(?:by)?|Mastering|Written\s*(?:by)?|Recorded\s*(?:by)?|Vocals?|Guitar|Bass|Drums?|Vocal\s*Direction|Sound\s*Director)\s*[:：]'
}

function Sanitize-Lrc([string]$raw, [switch]$StripCredits) {
    if (-not $raw) { return "" }
    $raw = $raw.TrimStart([char]0xFEFF)
    $creditRx = Get-CreditRegex
    $metaTagRx = '^\s*\[(?:id|ar|ti|al|by|hash|sign|qq|total|kana|lang|re|ve|la|length|offset):[^\]]*\]\s*$'
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($line in ($raw -split '\r?\n')) {
        $trimmed = $line.Trim()
        if (-not $trimmed) { continue }
        if ($trimmed -match $metaTagRx) { continue }
        if ($StripCredits -and ($trimmed -match $creditRx)) { continue }
        $out.Add($line)
    }
    return ($out -join "`n").Trim()
}

function Has-SyncedTimestamps([string]$text) {
    return [bool]($text -and ($text -match '\[\d+:\d+(?:\.\d+)?\]'))
}

function Has-WordTimestamps([string]$text) {
    return [bool]($text -and ($text -match '<\d+:\d+(?:\.\d+)?>'))
}

function Format-LrcTime([int]$ms) {
    if ($ms -lt 0) { $ms = 0 }
    $mins = [Math]::Floor($ms / 60000)
    $secs = [Math]::Floor(($ms % 60000) / 1000)
    $cs = [Math]::Floor(($ms % 1000) / 10)
    return ("[{0:00}:{1:00}.{2:00}]" -f [int]$mins, [int]$secs, [int]$cs)
}

function Format-WordTime([int]$ms) {
    if ($ms -lt 0) { $ms = 0 }
    $mins = [Math]::Floor($ms / 60000)
    $secs = [Math]::Floor(($ms % 60000) / 1000)
    $cs = [Math]::Floor(($ms % 1000) / 10)
    return ("<{0:00}:{1:00}.{2:00}>" -f [int]$mins, [int]$secs, [int]$cs)
}

# Convert LRCLIB v2 YAML lyricsfile into standard Enhanced LRC ([mm:ss.xx]<mm:ss.xx>word...).
function Parse-LrcLibLyricsFile([string]$yamlText) {
    if (-not $yamlText -or $yamlText -notmatch '(?m)^lines:') { return "" }
    $inLines = $false
    $inWords = $false
    $lineStart = -1
    $lineEnd = -1
    $words = New-Object System.Collections.Generic.List[string]
    $pendingWord = $null
    $out = New-Object System.Collections.Generic.List[string]

    function Flush-LrcLibLine() {
        if ($script:pendingWord -and $script:pendingWord.start -ge 0 -and $script:pendingWord.text -ne '') {
            $script:words.Add((Format-WordTime $script:pendingWord.start) + $script:pendingWord.text)
            $script:pendingWord = $null
        }
        if ($script:lineStart -ge 0 -and $script:words.Count -gt 0) {
            $endSuffix = if ($script:lineEnd -gt $script:lineStart) { (Format-WordTime $script:lineEnd) } else { "" }
            $script:out.Add((Format-LrcTime $script:lineStart) + ($script:words -join '') + $endSuffix)
        }
        $script:words.Clear()
        $script:lineStart = -1
        $script:lineEnd = -1
    }

    function Unquote-Yaml([string]$val) {
        $v = $val.Trim()
        if ($v.Length -ge 2 -and $v.StartsWith("'") -and $v.EndsWith("'")) {
            return $v.Substring(1, $v.Length - 2).Replace("''", "'")
        }
        if ($v.Length -ge 2 -and $v.StartsWith('"') -and $v.EndsWith('"')) {
            return $v.Substring(1, $v.Length - 2).Replace('\"', '"').Replace('\\', '\')
        }
        return $v
    }

    $script:words = $words
    $script:pendingWord = $pendingWord
    $script:lineStart = $lineStart
    $script:lineEnd = $lineEnd
    $script:out = $out

    foreach ($raw in ($yamlText -split '\r?\n')) {
        if (-not $inLines) {
            if ($raw -match '^lines:\s*$') { $inLines = $true }
            continue
        }
        if ($raw -match '^[^\s-]') { break }
        if ($raw -match '^- ') {
            Flush-LrcLibLine
            $inWords = $false
            continue
        }
        if (-not $inWords) {
            if ($raw -match '^\s+start_ms:\s*(\d+)') { $script:lineStart = [int]$Matches[1] }
            elseif ($raw -match '^\s+end_ms:\s*(\d+)') { $script:lineEnd = [int]$Matches[1] }
            elseif ($raw -match '^\s+words:\s*$') { $inWords = $true }
        } else {
            if ($raw -match '^\s+- text:(.*)$') {
                if ($script:pendingWord -and $script:pendingWord.start -ge 0 -and $script:pendingWord.text -ne '') {
                    $script:words.Add((Format-WordTime $script:pendingWord.start) + $script:pendingWord.text)
                }
                $script:pendingWord = @{ text = (Unquote-Yaml $Matches[1]); start = -1 }
            } elseif ($script:pendingWord -and $raw -match '^\s+start_ms:\s*(\d+)') {
                $script:pendingWord.start = [int]$Matches[1]
            } elseif ($script:pendingWord -and $raw -match '^\s+end_ms:\s*(\d+)') {
                # Ignore per-word end inside Enhanced LRC stream; next word start or line end bounds it cleanly.
            } elseif ($raw -match '^\s{2}[a-z_]+:') {
                Flush-LrcLibLine
                $inWords = $false
                if ($raw -match '^\s+start_ms:\s*(\d+)') { $script:lineStart = [int]$Matches[1] }
                elseif ($raw -match '^\s+end_ms:\s*(\d+)') { $script:lineEnd = [int]$Matches[1] }
            }
        }
    }
    Flush-LrcLibLine
    return ($out -join "`n").Trim()
}

# Convert NetEase verbatim YRC (`[lineStart,lineDur](wordStart,wordDur,0)word`) into Enhanced LRC.
function Parse-NetEaseYrc([string]$yrcText) {
    if (-not $yrcText) { return "" }
    $creditRx = Get-CreditRegex
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($line in ($yrcText -split '\r?\n')) {
        $t = $line.Trim()
        if (-not $t -or $t.StartsWith("{")) { continue }
        if ($t -notmatch '^\[(\d+),(\d+)\](.+)$') { continue }
        $lineStart = [int]$Matches[1]
        $lineDur = [int]$Matches[2]
        $rest = $Matches[3]
        $tokens = [regex]::Matches($rest, '\((\d+),(\d+),\d+\)([^(]*)')
        if ($tokens.Count -eq 0) { continue }
        $sb = New-Object Text.StringBuilder
        $plainCheck = New-Object Text.StringBuilder
        [void]$sb.Append((Format-LrcTime $lineStart))
        $lastEnd = $lineStart + $lineDur
        foreach ($m in $tokens) {
            $ws = [int]$m.Groups[1].Value
            $wd = [int]$m.Groups[2].Value
            $wText = $m.Groups[3].Value
            if ($ws + $wd -gt $lastEnd) { $lastEnd = $ws + $wd }
            [void]$plainCheck.Append($wText)
            if ($wText -ne "") {
                [void]$sb.Append((Format-WordTime $ws))
                [void]$sb.Append($wText)
            }
        }
        $plain = $plainCheck.ToString().Trim()
        if (-not $plain -or ($plain -match $creditRx)) { continue }
        [void]$sb.Append((Format-WordTime $lastEnd))
        $out.Add($sb.ToString())
    }
    return ($out -join "`n").Trim()
}

function Score-Match([string]$candTitle, [string]$candArtist, [double]$candDur, [string]$wantTitle, [string]$wantArtist, [double]$wantDur, [bool]$hasSynced) {
    $score = 0.0
    $ct = Norm-Text $candTitle
    $wt = Norm-Text $wantTitle
    if ($wt -and $ct) {
        if ($ct -eq $wt) { $score += 55 }
        elseif ($ct.Contains($wt) -or $wt.Contains($ct)) { $score += 34 }
        else { $score -= 25 }
    }
    $ca = Norm-Text $candArtist
    $wa = Norm-Text $wantArtist
    if ($wa -and $ca) {
        if ($ca -eq $wa) { $score += 32 }
        elseif ($ca.Contains($wa) -or $wa.Contains($ca)) { $score += 20 }
        else { $score -= 10 }
    }
    if ($wantDur -gt 0 -and $candDur -gt 0) {
        $diff = [Math]::Abs($candDur - $wantDur)
        if ($diff -le 2) { $score += 28 }
        elseif ($diff -le 5) { $score += 20 }
        elseif ($diff -le 12) { $score += 8 }
        elseif ($diff -le 25) { $score -= 15 }
        else { $score -= 45 }
    }
    if ($hasSynced) { $score += 18 }
    return $score
}

function Parse-PetitWsy([string]$xmlText) {
    if (-not $xmlText -or -not $xmlText.TrimStart().StartsWith("<")) { return "" }
    try {
        [xml]$doc = $xmlText
        $lines = $doc.SelectNodes("//line")
        if (-not $lines -or $lines.Count -eq 0) { return "" }
        $out = New-Object System.Collections.Generic.List[string]
        foreach ($ln in $lines) {
            $lsNode = $ln.SelectSingleNode("linestring")
            $text = if ($lsNode) { [string]$lsNode.InnerText } else { "" }
            $wordNodes = $ln.SelectNodes("word")
            if (-not $wordNodes -or $wordNodes.Count -eq 0) { continue }
            $firstMs = -1
            $sb = New-Object Text.StringBuilder
            foreach ($wn in $wordNodes) {
                $st = $wn.SelectSingleNode("starttime")
                $ws = $wn.SelectSingleNode("wordstring")
                $ms = 0
                if (-not $st -or -not [int]::TryParse([string]$st.InnerText, [ref]$ms)) { continue }
                if ($firstMs -lt 0) { $firstMs = $ms }
                if ($ws -and $ws.InnerText) {
                    [void]$sb.Append((Format-WordTime $ms))
                    [void]$sb.Append([string]$ws.InnerText)
                }
            }
            if ($firstMs -ge 0 -and $sb.Length -gt 0) {
                $out.Add((Format-LrcTime $firstMs) + $sb.ToString())
            } elseif ($firstMs -ge 0 -and $text.Trim()) {
                $out.Add((Format-LrcTime $firstMs) + $text.Trim())
            }
        }
        return ($out -join "`n").Trim()
    } catch {
        return ""
    }
}

function Make-Candidate([string]$provider, [string]$id, [string]$title, [string]$artist, [string]$album, [double]$dur, [string]$synced, [string]$plain, [bool]$instrumental = $false) {
    $sClean = if ($synced) { Sanitize-Lrc $synced -StripCredits:($provider -in @("netease", "kugou")) } else { "" }
    if ($sClean -and -not (Has-SyncedTimestamps $sClean)) {
        if (-not $plain) { $plain = $sClean }
        $sClean = ""
    }
    $pClean = if ($plain) { Sanitize-Lrc $plain -StripCredits:($provider -in @("netease", "kugou")) } else { "" }
    return @{
        provider = $provider
        providerLabel = Get-ProviderLabel $provider
        id = "$provider`:$id"
        title = [string]$title
        artist = [string]$artist
        album = [string]$album
        duration = [Math]::Round([double]$dur)
        hasSynced = [bool]$sClean
        hasWordSync = [bool](Has-WordTimestamps $sClean)
        hasPlain = [bool]$pClean
        syncedLyrics = $sClean
        plainLyrics = $pClean
        instrumental = [bool]$instrumental
    }
}

function Upgrade-LrcLibItem($item, [hashtable]$headers) {
    $synced = [string]$item.syncedLyrics
    if ($item.hasWordSync -and $item.id) {
        $lf = [string]$item.lyricsfile
        if (-not $lf) {
            $detailRaw = Invoke-HttpText "https://lrclib.net/api/get/$($item.id)" "GET" "" $headers 4500
            if ($detailRaw) {
                try { $lf = [string]((ConvertFrom-Json $detailRaw).lyricsfile) } catch {}
            }
        }
        if ($lf) {
            $enh = Parse-LrcLibLyricsFile $lf
            if ($enh) { $synced = $enh }
        }
    }
    return Make-Candidate "lrclib" "$($item.id)" "$($item.trackName)" "$($item.artistName)" "$($item.albumName)" ([double]($item.duration)) $synced "$($item.plainLyrics)" ([bool]$item.instrumental)
}

function Query-LrcLib([string]$t, [string]$a, [string]$al, [double]$d, [bool]$cachedOnly, [bool]$isSearch) {
    $results = New-Object System.Collections.Generic.List[hashtable]
    $headers = @{ "X-User-Agent" = "Yasbrutalist $Version (https://github.com/Dadangdut33/yasbrutalist)" }
    if (-not $isSearch -and $t -and $a) {
        # Prefer LRCLIB v2 search when not cached-only so we can grab exact word-synced lyricsfile records immediately.
        if (-not $cachedOnly) {
            $vq = "track_name=" + [Uri]::EscapeDataString((Clean-Query $t)) + "&artist_name=" + [Uri]::EscapeDataString((Clean-Artist $a))
            $vraw = Invoke-HttpText "https://lrclib.net/api/v2/search?$vq" "GET" "" $headers 5000
            if ($vraw) {
                try {
                    $vp = ConvertFrom-Json $vraw
                    $varr = if ($vp -is [Array]) { $vp } else { @($vp) }
                    $vbest = @()
                    foreach ($it in $varr) {
                        if (-not $it -or -not $it.hasWordSync) { continue }
                        $sc = Score-Match "$($it.trackName)" "$($it.artistName)" ([double]($it.duration)) $t $a $d $true
                        $vbest += [pscustomobject]@{ item = $it; score = $sc }
                    }
                    $pick = $vbest | Sort-Object score -Descending | Select-Object -First 1
                    if ($pick -and $pick.score -ge 45) {
                        $cand = Upgrade-LrcLibItem $pick.item $headers
                        if ($cand.hasWordSync) {
                            $results.Add($cand)
                            return $results
                        }
                    }
                } catch {}
            }
        }
        $method = if ($cachedOnly) { "get-cached" } else { "get" }
        $q = "track_name=" + [Uri]::EscapeDataString($t) + "&artist_name=" + [Uri]::EscapeDataString($a)
        if ($al) { $q += "&album_name=" + [Uri]::EscapeDataString($al) }
        if ($d -gt 0) { $q += "&duration=" + [int][Math]::Round($d) }
        $raw = Invoke-HttpText "https://lrclib.net/api/$method`?$q" "GET" "" $headers 5000
        if ($raw) {
            try {
                $item = ConvertFrom-Json $raw
                if ($item -and ($item.syncedLyrics -or $item.plainLyrics -or $item.instrumental)) {
                    $results.Add((Upgrade-LrcLibItem $item $headers))
                    return $results
                }
            } catch {}
        }
        if ($cachedOnly) { return $results }
    }
    $ct = Clean-Query $t
    $ca = Clean-Artist $a
    $sq = if ($ct -and $ca) {
        "track_name=" + [Uri]::EscapeDataString($ct) + "&artist_name=" + [Uri]::EscapeDataString($ca)
    } elseif ($ct) {
        "q=" + [Uri]::EscapeDataString($ct)
    } elseif ($ca) {
        "q=" + [Uri]::EscapeDataString($ca)
    } else { return $results }
    $rawS = Invoke-HttpText "https://lrclib.net/api/search?$sq" "GET" "" $headers 8000
    if (-not $rawS -and $ct -and $ca) {
        $rawS = Invoke-HttpText ("https://lrclib.net/api/search?q=" + [Uri]::EscapeDataString("$ct $ca")) "GET" "" $headers 8000
    }
    if (-not $rawS) { return $results }
    try {
        $parsedS = ConvertFrom-Json $rawS
        $arr = if ($parsedS -is [Array]) { $parsedS } else { @($parsedS) }
        $scored = @()
        foreach ($item in $arr) {
            if (-not $item -or (-not $item.syncedLyrics -and -not $item.plainLyrics -and -not $item.instrumental)) { continue }
            $sc = Score-Match "$($item.trackName)" "$($item.artistName)" ([double]($item.duration)) $t $a $d ([bool]$item.syncedLyrics)
            $scored += [pscustomobject]@{ item = $item; score = $sc }
        }
        $limit = if ($isSearch) { 6 } else { 1 }
        foreach ($row in ($scored | Sort-Object score -Descending | Select-Object -First $limit)) {
            if (-not $isSearch -and $row.score -lt 15) { continue }
            $results.Add((Upgrade-LrcLibItem $row.item $headers))
        }
    } catch {}
    return $results
}

function Query-NetEase([string]$t, [string]$a, [double]$d, [bool]$isSearch) {
    $results = New-Object System.Collections.Generic.List[hashtable]
    $qText = ((Clean-Query $t) + " " + (Clean-Artist $a)).Trim()
    if (-not $qText) { return $results }
    $headers = @{
        "User-Agent" = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"
        "Referer" = "https://music.163.com/"
    }
    $raw = Invoke-HttpText ("https://music.163.com/api/search/get?s=" + [Uri]::EscapeDataString($qText) + "&type=1&limit=8") "GET" "" $headers 5500
    if (-not $raw) { return $results }
    try {
        $data = ConvertFrom-Json $raw
        $songs = @($data.result.songs)
        if (-not $songs.Count) { return $results }
        $scored = @()
        foreach ($song in $songs) {
            if (-not $song -or -not $song.id) { continue }
            $artistName = if ($song.artists -and $song.artists.Count -gt 0) { [string]$song.artists[0].name } else { "" }
            $durSec = if ($song.duration) { [double]$song.duration / 1000.0 } else { 0 }
            $sc = Score-Match "$($song.name)" $artistName $durSec $t $a $d $true
            $scored += [pscustomobject]@{ song = $song; artist = $artistName; dur = $durSec; score = $sc }
        }
        $limit = if ($isSearch) { 4 } else { 3 }
        $bestLineSync = $null
        foreach ($row in ($scored | Sort-Object score -Descending | Select-Object -First $limit)) {
            if (-not $isSearch -and $row.score -lt 15) { continue }
            $lraw = Invoke-HttpText ("https://music.163.com/api/song/lyric?id=$($row.song.id)&lv=-1&tv=-1&rv=-1&yv=-1") "GET" "" $headers 5000
            if (-not $lraw) { continue }
            $ldata = ConvertFrom-Json $lraw
            $yrcEnh = if ($ldata.yrc -and $ldata.yrc.lyric) { Parse-NetEaseYrc ([string]$ldata.yrc.lyric) } else { "" }
            $lrcText = if ($yrcEnh) { $yrcEnh } else { [string]($ldata.lrc.lyric) }
            if (-not $lrcText) { continue }
            $isSynced = Has-SyncedTimestamps $lrcText
            $albumName = if ($row.song.album) { [string]$row.song.album.name } else { "" }
            $cand = Make-Candidate "netease" "$($row.song.id)" "$($row.song.name)" $row.artist $albumName $row.dur $(if ($isSynced) { $lrcText } else { "" }) $(if (-not $isSynced) { $lrcText } else { "" }) $false
            if ($ldata.romalrc.lyric) { $cand.romanizedLyrics = [string]$ldata.romalrc.lyric }
            if ($cand.hasSynced -or $cand.hasPlain) {
                if ($isSearch) {
                    $results.Add($cand)
                } elseif ($cand.hasWordSync) {
                    $results.Clear()
                    $results.Add($cand)
                    break
                } elseif (-not $bestLineSync) {
                    $bestLineSync = $cand
                }
            }
        }
        if (-not $isSearch -and -not $results.Count -and $bestLineSync) {
            $results.Add($bestLineSync)
        }
    } catch {}
    return $results
}

function Query-PetitLyrics([string]$t, [string]$a, [double]$d, [bool]$isSearch) {
    $results = New-Object System.Collections.Generic.List[hashtable]
    $ct = Clean-Query $t
    $ca = Clean-Artist $a
    if (-not $ct -and -not $ca) { return $results }
    $bodyBase = "key_title=" + [Uri]::EscapeDataString($ct) + "&key_artist=" + [Uri]::EscapeDataString($ca) + "&sdkVer=1.3.4&userId=0&clientAppId=p1110417&maxCount=" + $(if ($isSearch) { 5 } else { 3 }) + "&terminalType=10&encType=1"
    $headers = @{ "Content-Type" = "application/x-www-form-urlencoded; charset=utf-8" }
    $xmlSynced = Invoke-HttpText "https://p1.petitlyrics.com/api/GetPetitLyricsData.php" "POST" ($bodyBase + "&lyricsType=3") $headers 5500
    $seen = @{}
    if ($xmlSynced) {
        try {
            [xml]$doc = $xmlSynced
            foreach ($s in @($doc.response.songs.song)) {
                if (-not $s -or -not $s.lyricsData) { continue }
                $decoded = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String([string]$s.lyricsData))
                $lrc = Parse-PetitWsy $decoded
                if ($lrc) {
                    $seen["$($s.lyricsId)"] = $true
                    $results.Add((Make-Candidate "petitlyrics" "$($s.lyricsId)" "$($s.title)" "$($s.artist)" "$($s.album)" 0 $lrc "" $false))
                    if (-not $isSearch) { return $results }
                }
            }
        } catch {}
    }
    $xmlPlain = Invoke-HttpText "https://p1.petitlyrics.com/api/GetPetitLyricsData.php" "POST" ($bodyBase + "&lyricsType=1") $headers 5500
    if ($xmlPlain) {
        try {
            [xml]$doc = $xmlPlain
            $scored = @()
            foreach ($s in @($doc.response.songs.song)) {
                if (-not $s -or -not $s.lyricsData -or $seen["$($s.lyricsId)"]) { continue }
                $sc = Score-Match "$($s.title)" "$($s.artist)" 0 $t $a $d $false
                $scored += [pscustomobject]@{ song = $s; score = $sc }
            }
            $limit = if ($isSearch) { 4 } else { 1 }
            foreach ($row in ($scored | Sort-Object score -Descending | Select-Object -First $limit)) {
                if (-not $isSearch -and $row.score -lt 10) { continue }
                $s = $row.song
                $plain = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String([string]$s.lyricsData))
                if ($plain.Trim()) {
                    $results.Add((Make-Candidate "petitlyrics" "$($s.lyricsId)" "$($s.title)" "$($s.artist)" "$($s.album)" 0 "" $plain $false))
                }
            }
        } catch {}
    }
    return $results
}

function Query-Kugou([string]$t, [string]$a, [double]$d, [bool]$isSearch) {
    $results = New-Object System.Collections.Generic.List[hashtable]
    $qText = ((Clean-Query $t) + " " + (Clean-Artist $a)).Trim()
    if (-not $qText) { return $results }
    $raw = Invoke-HttpText ("https://mobileservice.kugou.com/api/v3/search/song?keyword=" + [Uri]::EscapeDataString($qText) + "&page=1&pagesize=8&format=json") "GET" "" @{} 5500
    if (-not $raw) { return $results }
    try {
        $data = ConvertFrom-Json $raw
        $songs = @($data.data.info)
        if (-not $songs.Count) { return $results }
        $scored = @()
        foreach ($song in $songs) {
            if (-not $song -or -not $song.hash) { continue }
            $durSec = [double]($song.duration)
            $sc = Score-Match "$($song.songname)" "$($song.singername)" $durSec $t $a $d $true
            $scored += [pscustomobject]@{ song = $song; dur = $durSec; score = $sc }
        }
        $limit = if ($isSearch) { 4 } else { 2 }
        foreach ($row in ($scored | Sort-Object score -Descending | Select-Object -First $limit)) {
            if (-not $isSearch -and $row.score -lt 10) { continue }
            $durMs = [int][Math]::Round($(if ($d -gt 0) { $d * 1000 } else { $row.dur * 1000 }))
            $kUrl = "https://krcs.kugou.com/search?ver=1&man=yes&client=mobi&keyword=" + [Uri]::EscapeDataString($qText) + "&duration=$durMs&hash=$($row.song.hash)"
            $kraw = Invoke-HttpText $kUrl "GET" "" @{} 5000
            if (-not $kraw) { continue }
            $kdata = ConvertFrom-Json $kraw
            $cands = @($kdata.candidates)
            if (-not $cands.Count) { continue }
            $bestCand = $cands | Sort-Object {
                if ($durMs -gt 0 -and $_.duration) { [Math]::Abs([double]$_.duration - $durMs) } else { 0 }
            } | Select-Object -First 1
            if (-not $bestCand -or -not $bestCand.id -or -not $bestCand.accesskey) { continue }
            $dlUrl = "https://lyrics.kugou.com/download?ver=1&client=pc&id=$($bestCand.id)&accesskey=$($bestCand.accesskey)&fmt=lrc&charset=utf8"
            $dlRaw = Invoke-HttpText $dlUrl "GET" "" @{} 5000
            if (-not $dlRaw) { continue }
            $dl = ConvertFrom-Json $dlRaw
            if (-not $dl -or -not $dl.content) { continue }
            $lrc = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String([string]$dl.content))
            $cand = Make-Candidate "kugou" "$($bestCand.id)" "$($row.song.songname)" "$($row.song.singername)" "$($row.song.album_name)" $row.dur $lrc "" $false
            if ($cand.hasSynced -or $cand.hasPlain) {
                $results.Add($cand)
                if (-not $isSearch -and $cand.hasSynced) { break }
            }
        }
    } catch {}
    return $results
}

$providerList = @($Providers -split ',' | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ -in @("lrclib", "netease", "petitlyrics", "kugou") })
if (-not $providerList.Count) { $providerList = @("lrclib") }
if (-not $Fallback.IsPresent -and -not $CachedOnly.IsPresent) {
    $providerList = @($providerList[0])
}
if ($CachedOnly.IsPresent) {
    $providerList = @("lrclib")
}

if ($Mode -eq "search") {
    $all = New-Object System.Collections.Generic.List[hashtable]
    foreach ($pid_ in $providerList) {
        $batch = switch ($pid_) {
            "lrclib" { Query-LrcLib $Title $Artist $Album $Duration $CachedOnly.IsPresent $true }
            "netease" { Query-NetEase $Title $Artist $Duration $true }
            "petitlyrics" { Query-PetitLyrics $Title $Artist $Duration $true }
            "kugou" { Query-Kugou $Title $Artist $Duration $true }
        }
        foreach ($item in $batch) {
            if ($item) { $all.Add($item) }
        }
    }
    Emit @{ ok = $true; candidates = @($all.ToArray()) }
    exit 0
}

# Mode == fetch
$plainFallback = $null
foreach ($pid_ in $providerList) {
    $batch = switch ($pid_) {
        "lrclib" { Query-LrcLib $Title $Artist $Album $Duration $CachedOnly.IsPresent $false }
        "netease" { Query-NetEase $Title $Artist $Duration $false }
        "petitlyrics" { Query-PetitLyrics $Title $Artist $Duration $false }
        "kugou" { Query-Kugou $Title $Artist $Duration $false }
    }
    foreach ($cand in $batch) {
        if (-not $cand) { continue }
        if ($cand.hasSynced) {
            Emit @{ ok = $true; status = "found"; entry = $cand }
            exit 0
        }
        if ($cand.instrumental -and -not $plainFallback) {
            $plainFallback = @{ status = "instrumental"; entry = $cand }
        } elseif ($cand.hasPlain -and $AllowPlain.IsPresent -and -not $plainFallback) {
            $plainFallback = @{ status = "found"; entry = $cand }
        }
    }
}

if ($plainFallback) {
    Emit @{ ok = $true; status = $plainFallback.status; entry = $plainFallback.entry }
    exit 0
}

Emit @{ ok = $true; status = "empty"; entry = $null }
