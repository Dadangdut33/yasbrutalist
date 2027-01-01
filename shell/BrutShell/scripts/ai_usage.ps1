param(
    [string]$CachePath = "",
    [int]$RefreshMinutes = 5,
    [switch]$Force
)

$ErrorActionPreference = "SilentlyContinue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$sw = [System.Diagnostics.Stopwatch]::StartNew()
$nowUtc = [DateTimeOffset]::UtcNow
$nowLocal = [DateTimeOffset]::Now
$todayStartUtc = (New-Object DateTimeOffset($nowLocal.Year, $nowLocal.Month, $nowLocal.Day, 0, 0, 0, $nowLocal.Offset)).ToUniversalTime()
$sevenDaysAgoUtc = $todayStartUtc.AddDays(-6)

function Read-TailLines {
    param([string]$FilePath, [int]$MaxBytes = 131072)
    $list = New-Object System.Collections.Generic.List[string]
    if (-not (Test-Path -LiteralPath $FilePath)) { return $list }
    try {
        $fs = [System.IO.File]::Open($FilePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try {
            $len = $fs.Length
            if ($len -gt $MaxBytes) {
                $fs.Seek($len - $MaxBytes, [System.IO.SeekOrigin]::Begin) | Out-Null
            }
            $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8, $true)
            if ($len -gt $MaxBytes) { $null = $sr.ReadLine() } # discard partial first line
            while (-not $sr.EndOfStream) {
                $line = $sr.ReadLine()
                if ($line) { $list.Add($line) }
            }
        } finally {
            $fs.Dispose()
        }
    } catch {}
    return $list
}

function Parse-IsoUtc {
    param([string]$Text)
    if (-not $Text) { return $null }
    try {
        return [DateTimeOffset]::Parse($Text, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::AssumeUniversal)
    } catch {
        return $null
    }
}

# ==================== 1. CODEX (~/.codex) ====================
$codexDir = Join-Path $env:USERPROFILE ".codex"
$codex = [ordered]@{
    id = "codex"
    name = "Codex"
    installed = (Test-Path -LiteralPath $codexDir)
    status = "not_installed"
    planType = ""
    primaryUsedPct = -1
    primaryWindowMin = 300
    primaryResetsAt = 0
    secondaryUsedPct = -1
    secondaryWindowMin = 10080
    secondaryResetsAt = 0
    contextWindow = 0
    tokensToday = [long]0
    inputToday = [long]0
    outputToday = [long]0
    cachedToday = [long]0
    tokens7d = [long]0
    input7d = [long]0
    output7d = [long]0
    cached7d = [long]0
    sessionsToday = 0
    sessions7d = 0
    sessionsTotal = 0
    lastActiveMs = [long]0
    recentSessions = @()
    sourcePath = $codexDir
}

if ($codex.installed) {
    $codex.status = "ready"
    $codexRecent = New-Object System.Collections.Generic.List[object]
    $sessionFiles = New-Object System.Collections.Generic.List[System.IO.FileInfo]
    foreach ($sub in @("sessions", "archived_sessions")) {
        $p = Join-Path $codexDir $sub
        if (Test-Path -LiteralPath $p) {
            try {
                $di = New-Object System.IO.DirectoryInfo($p)
                foreach ($fi in $di.EnumerateFiles("*.jsonl", [System.IO.SearchOption]::AllDirectories)) {
                    $sessionFiles.Add($fi)
                }
            } catch {}
        }
    }
    $codex.sessionsTotal = $sessionFiles.Count
    if ($sessionFiles.Count -gt 0) {
        $sorted = $sessionFiles | Sort-Object LastWriteTimeUtc -Descending
        $codex.lastActiveMs = ([DateTimeOffset]$sorted[0].LastWriteTimeUtc).ToUnixTimeMilliseconds()

        $gotLimits = $false
        $checkedForLimits = 0
        foreach ($fi in $sorted) {
            $mtime = [DateTimeOffset]$fi.LastWriteTimeUtc
            $in7d = $mtime -ge $sevenDaysAgoUtc
            if (-not $in7d -and $gotLimits) { break }
            if (-not $in7d -and $checkedForLimits -ge 5) { break }
            $checkedForLimits++

            $lines = Read-TailLines -FilePath $fi.FullName -MaxBytes 196608
            $lastTokenEvent = $null
            for ($i = $lines.Count - 1; $i -ge 0; $i--) {
                $ln = $lines[$i]
                if ($ln.IndexOf('"token_count"') -ge 0) {
                    try {
                        $obj = $ln | ConvertFrom-Json
                        if ($obj.payload -and $obj.payload.type -eq "token_count") {
                            if (-not $gotLimits -and $obj.payload.rate_limits) {
                                $rl = $obj.payload.rate_limits
                                if ($rl.plan_type) { $codex.planType = [string]$rl.plan_type }
                                if ($rl.primary -and $null -ne $rl.primary.used_percent) {
                                    $codex.primaryUsedPct = [math]::Round([double]$rl.primary.used_percent, 1)
                                    if ($rl.primary.window_minutes) { $codex.primaryWindowMin = [int]$rl.primary.window_minutes }
                                    if ($rl.primary.resets_at) { $codex.primaryResetsAt = [long]$rl.primary.resets_at }
                                    $gotLimits = $true
                                }
                                if ($rl.secondary -and $null -ne $rl.secondary.used_percent) {
                                    $codex.secondaryUsedPct = [math]::Round([double]$rl.secondary.used_percent, 1)
                                    if ($rl.secondary.window_minutes) { $codex.secondaryWindowMin = [int]$rl.secondary.window_minutes }
                                    if ($rl.secondary.resets_at) { $codex.secondaryResetsAt = [long]$rl.secondary.resets_at }
                                }
                            }
                            if (-not $lastTokenEvent -and $obj.payload.info -and $obj.payload.info.total_token_usage) {
                                $lastTokenEvent = $obj.payload.info
                            }
                            if ($gotLimits -and $lastTokenEvent) { break }
                        }
                    } catch {}
                }
            }

            if ($in7d) {
                $codex.sessions7d++
                $isToday = $mtime -ge $todayStartUtc
                if ($isToday) { $codex.sessionsToday++ }
                if ($lastTokenEvent) {
                    if ($codex.contextWindow -eq 0 -and $lastTokenEvent.model_context_window) {
                        $codex.contextWindow = [long]$lastTokenEvent.model_context_window
                    }
                    $u = $lastTokenEvent.total_token_usage
                    $tot = [long]($u.total_tokens)
                    $inT = [long]($u.input_tokens)
                    $outT = [long]($u.output_tokens)
                    $cacT = [long]($u.cached_input_tokens)
                    $codex.tokens7d += $tot
                    $codex.input7d += $inT
                    $codex.output7d += $outT
                    $codex.cached7d += $cacT
                    if ($isToday) {
                        $codex.tokensToday += $tot
                        $codex.inputToday += $inT
                        $codex.outputToday += $outT
                        $codex.cachedToday += $cacT
                    }
                    if ($codexRecent.Count -lt 5) {
                        $baseName = [System.IO.Path]::GetFileNameWithoutExtension($fi.Name)
                        if ($baseName.Length -gt 28) { $baseName = $baseName.Substring(0, 28) }
                        $codexRecent.Add([ordered]@{
                            name = $baseName
                            tokens = $tot
                            timeMs = $mtime.ToUnixTimeMilliseconds()
                        })
                    }
                }
            }
        }
        $codex.recentSessions = @($codexRecent.ToArray())
        if ($codex.sessions7d -gt 0 -or $gotLimits) { $codex.status = "active" }
    }
}

# ==================== 2. CLAUDE CODE (~/.claude) ====================
$claudeDir = Join-Path $env:USERPROFILE ".claude"
$claude = [ordered]@{
    id = "claude"
    name = "Claude"
    installed = (Test-Path -LiteralPath $claudeDir)
    status = "not_installed"
    model = ""
    tokensToday = [long]0
    inputToday = [long]0
    outputToday = [long]0
    cachedToday = [long]0
    tokens7d = [long]0
    input7d = [long]0
    output7d = [long]0
    cached7d = [long]0
    messagesToday = 0
    messages7d = 0
    sessionsToday = 0
    sessions7d = 0
    sessionsTotal = 0
    lastActiveMs = [long]0
    recentSessions = @()
    sourcePath = $claudeDir
}

if ($claude.installed) {
    $claude.status = "ready"
    $claudeRecent = New-Object System.Collections.Generic.List[object]
    $claudeFiles = New-Object System.Collections.Generic.List[System.IO.FileInfo]
    foreach ($sub in @("projects", "sessions")) {
        $p = Join-Path $claudeDir $sub
        if (Test-Path -LiteralPath $p) {
            try {
                $di = New-Object System.IO.DirectoryInfo($p)
                foreach ($fi in $di.EnumerateFiles("*.jsonl", [System.IO.SearchOption]::AllDirectories)) {
                    $claudeFiles.Add($fi)
                }
            } catch {}
        }
    }
    $claude.sessionsTotal = $claudeFiles.Count
    if ($claudeFiles.Count -gt 0) {
        $sorted = $claudeFiles | Sort-Object LastWriteTimeUtc -Descending
        $claude.lastActiveMs = ([DateTimeOffset]$sorted[0].LastWriteTimeUtc).ToUnixTimeMilliseconds()
        foreach ($fi in $sorted) {
            $mtime = [DateTimeOffset]$fi.LastWriteTimeUtc
            if ($mtime -lt $sevenDaysAgoUtc) { break }
            $claude.sessions7d++
            $isFileToday = $mtime -ge $todayStartUtc
            if ($isFileToday) { $claude.sessionsToday++ }
            $fileTok = [long]0

            try {
                $fs = [System.IO.File]::Open($fi.FullName, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
                try {
                    $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8, $true)
                    while (-not $sr.EndOfStream) {
                        $ln = $sr.ReadLine()
                        if (-not $ln -or $ln.IndexOf('"usage"') -lt 0) { continue }
                        try {
                            $obj = $ln | ConvertFrom-Json
                            $msg = if ($obj.message) { $obj.message } else { $obj }
                            $u = $msg.usage
                            if (-not $u) { continue }
                            $ts = Parse-IsoUtc ([string]$obj.timestamp)
                            if ($ts -and $ts -lt $sevenDaysAgoUtc) { continue }
                            $inTok = [long]($u.input_tokens)
                            $outTok = [long]($u.output_tokens)
                            $cacheRead = [long]($u.cache_read_input_tokens)
                            $cacheCreate = [long]($u.cache_creation_input_tokens)
                            $tot = $inTok + $outTok + $cacheRead + $cacheCreate
                            $fileTok += $tot
                            $claude.tokens7d += $tot
                            $claude.input7d += $inTok
                            $claude.output7d += $outTok
                            $claude.cached7d += ($cacheRead + $cacheCreate)
                            $claude.messages7d++
                            $entryToday = if ($ts) { $ts -ge $todayStartUtc } else { $isFileToday }
                            if ($entryToday) {
                                $claude.tokensToday += $tot
                                $claude.inputToday += $inTok
                                $claude.outputToday += $outTok
                                $claude.cachedToday += ($cacheRead + $cacheCreate)
                                $claude.messagesToday++
                            }
                            if (-not $claude.model -and $msg.model) {
                                $claude.model = [string]$msg.model
                            }
                        } catch {}
                    }
                } finally {
                    $fs.Dispose()
                }
            } catch {}
            if ($claudeRecent.Count -lt 5) {
                $bn = [System.IO.Path]::GetFileNameWithoutExtension($fi.Name)
                if ($bn.Length -gt 24) { $bn = $bn.Substring(0, 24) }
                $claudeRecent.Add([ordered]@{ name = $bn; tokens = $fileTok; timeMs = $mtime.ToUnixTimeMilliseconds() })
            }
        }
        $claude.recentSessions = @($claudeRecent.ToArray())
        if ($claude.sessions7d -gt 0 -or $claude.tokens7d -gt 0) { $claude.status = "active" }
    }

    # Optional stats-cache.json enrichment (when present in Claude Code)
    $statsCache = Join-Path $claudeDir "stats-cache.json"
    if (Test-Path -LiteralPath $statsCache) {
        try {
            $sc = Get-Content -LiteralPath $statsCache -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($claude.tokens7d -eq 0 -and $sc.dailyModelTokens) {
                $todayKey = $nowLocal.ToString("yyyy-MM-dd")
                $minKey = $nowLocal.AddDays(-6).ToString("yyyy-MM-dd")
                foreach ($d in $sc.dailyModelTokens) {
                    if ($d.date -ge $minKey -and $d.tokensByModel) {
                        foreach ($prop in $d.tokensByModel.PSObject.Properties) {
                            $v = [long]$prop.Value
                            $claude.tokens7d += $v
                            if ($d.date -eq $todayKey) { $claude.tokensToday += $v }
                            if (-not $claude.model) { $claude.model = [string]$prop.Name }
                        }
                    }
                }
                if ($claude.tokens7d -gt 0) { $claude.status = "active" }
            }
        } catch {}
    }
}

# ==================== 3. ANTIGRAVITY (~/.gemini/antigravity & Orca agy-sessions) ====================
$agyHome = Join-Path $env:USERPROFILE ".gemini\antigravity"
$orcaAgy = Join-Path $env:APPDATA "orca\agy-sessions"
$agyInstalled = (Test-Path -LiteralPath $agyHome) -or (Test-Path -LiteralPath $orcaAgy)

$antigravity = [ordered]@{
    id = "antigravity"
    name = "Antigravity"
    installed = $agyInstalled
    status = if ($agyInstalled) { "ready" } else { "not_installed" }
    turnsToday = 0
    turns7d = 0
    toolCallsToday = 0
    toolCalls7d = 0
    conversationsToday = 0
    conversations7d = 0
    conversationsTotal = 0
    lastActiveMs = [long]0
    recentChats = @()
    sourcePath = if (Test-Path -LiteralPath $agyHome) { $agyHome } else { $orcaAgy }
}

if ($agyInstalled) {
    $agyRecent = New-Object System.Collections.Generic.List[object]
    $brainDirs = New-Object System.Collections.Generic.List[string]
    $homeBrain = Join-Path $agyHome "brain"
    if (Test-Path -LiteralPath $homeBrain) { $brainDirs.Add($homeBrain) }
    if (Test-Path -LiteralPath $orcaAgy) {
        try {
            $odi = New-Object System.IO.DirectoryInfo($orcaAgy)
            foreach ($sess in $odi.EnumerateDirectories()) {
                $b = Join-Path $sess.FullName "brain"
                if (Test-Path -LiteralPath $b) { $brainDirs.Add($b) }
            }
        } catch {}
    }

    $seenConv = New-Object System.Collections.Generic.HashSet[string]
    $maxMtimeMs = [long]0

    foreach ($bDir in $brainDirs) {
        try {
            $bdi = New-Object System.IO.DirectoryInfo($bDir)
            foreach ($cdir in $bdi.EnumerateDirectories()) {
                $cid = $cdir.Name
                if (-not $seenConv.Add($cid)) { continue }
                $antigravity.conversationsTotal++

                $tlog = Join-Path $cdir.FullName ".system_generated\logs\transcript_full.jsonl"
                $hasLog = Test-Path -LiteralPath $tlog
                $mtimeUtc = if ($hasLog) { [DateTimeOffset](Get-Item -LiteralPath $tlog).LastWriteTimeUtc } else { [DateTimeOffset]$cdir.LastWriteTimeUtc }
                $ms = $mtimeUtc.ToUnixTimeMilliseconds()
                if ($ms -gt $maxMtimeMs) { $maxMtimeMs = $ms }

                if ($mtimeUtc -lt $sevenDaysAgoUtc) { continue }
                $antigravity.conversations7d++
                $convToday = $mtimeUtc -ge $todayStartUtc
                if ($convToday) { $antigravity.conversationsToday++ }

                $convTurns = 0
                $convTools = 0
                if ($hasLog) {
                    try {
                        $fs = [System.IO.File]::Open($tlog, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
                        try {
                            $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8, $true)
                            $todayIsoPrefix = $todayStartUtc.ToString("yyyy-MM-dd")
                            while (-not $sr.EndOfStream) {
                                $ln = $sr.ReadLine()
                                if (-not $ln) { continue }
                                if ($ln.IndexOf('"PLANNER_RESPONSE"') -lt 0) { continue }
                                $isStepToday = $false
                                $isStep7d = $true
                                $m = [regex]::Match($ln, '"created_at"\s*:\s*"([^"]+)"')
                                if ($m.Success) {
                                    $ts = Parse-IsoUtc $m.Groups[1].Value
                                    if ($ts) {
                                        if ($ts -lt $sevenDaysAgoUtc) { $isStep7d = $false }
                                        elseif ($ts -ge $todayStartUtc) { $isStepToday = $true }
                                    }
                                } elseif ($convToday) {
                                    $isStepToday = $true
                                }
                                if ($isStep7d) {
                                    $antigravity.turns7d++
                                    $convTurns++
                                    $tcCount = 0
                                    $tcIdx = $ln.IndexOf('"tool_calls":[')
                                    if ($tcIdx -ge 0) {
                                        $tcSub = $ln.Substring($tcIdx)
                                        $tcCount = ([regex]::Matches($tcSub, '"name"\s*:\s*"')).Count
                                    }
                                    $antigravity.toolCalls7d += $tcCount
                                    $convTools += $tcCount
                                    if ($isStepToday) {
                                        $antigravity.turnsToday++
                                        $antigravity.toolCallsToday += $tcCount
                                    }
                                }
                            }
                        } finally {
                            $fs.Dispose()
                        }
                    } catch {}
                }
                $agyRecent.Add([ordered]@{
                    id = if ($cid.Length -gt 12) { $cid.Substring(0, 12) } else { $cid }
                    turns = $convTurns
                    toolCalls = $convTools
                    timeMs = $ms
                })
            }
        } catch {}
    }

    # Also count native ~/.gemini/antigravity/conversations/*.pb files if not already in brain/
    $convPbDir = Join-Path $agyHome "conversations"
    if (Test-Path -LiteralPath $convPbDir) {
        try {
            $cdi = New-Object System.IO.DirectoryInfo($convPbDir)
            foreach ($fi in $cdi.EnumerateFiles()) {
                $base = [System.IO.Path]::GetFileNameWithoutExtension($fi.Name)
                if ($seenConv.Add($base)) {
                    $antigravity.conversationsTotal++
                    $mtimeUtc = [DateTimeOffset]$fi.LastWriteTimeUtc
                    $ms = $mtimeUtc.ToUnixTimeMilliseconds()
                    if ($ms -gt $maxMtimeMs) { $maxMtimeMs = $ms }
                    if ($mtimeUtc -ge $sevenDaysAgoUtc) {
                        $antigravity.conversations7d++
                        if ($mtimeUtc -ge $todayStartUtc) { $antigravity.conversationsToday++ }
                    }
                }
            }
        } catch {}
    }

    $antigravity.lastActiveMs = $maxMtimeMs
    $antigravity.recentChats = @($agyRecent | Sort-Object timeMs -Descending | Select-Object -First 5)
    if ($antigravity.conversations7d -gt 0 -or $antigravity.turns7d -gt 0) {
        $antigravity.status = "active"
    }
}

$sw.Stop()

$result = [ordered]@{
    ok = $true
    checkedAt = $nowUtc.ToUnixTimeMilliseconds()
    scanMs = [int]$sw.ElapsedMilliseconds
    codex = $codex
    claude = $claude
    antigravity = $antigravity
    totals = [ordered]@{
        tokensToday = $codex.tokensToday + $claude.tokensToday
        tokens7d = $codex.tokens7d + $claude.tokens7d
        sessionsToday = $codex.sessionsToday + $claude.sessionsToday + $antigravity.conversationsToday
        sessions7d = $codex.sessions7d + $claude.sessions7d + $antigravity.conversations7d
        turnsToday = $antigravity.turnsToday
        turns7d = $antigravity.turns7d
    }
}

$json = $result | ConvertTo-Json -Depth 6 -Compress

if ($CachePath) {
    try {
        $cDir = Split-Path -Parent $CachePath
        if ($cDir -and -not (Test-Path -LiteralPath $cDir)) {
            New-Item -ItemType Directory -Path $cDir -Force | Out-Null
        }
        [System.IO.File]::WriteAllText($CachePath, $json, [System.Text.Encoding]::UTF8)
    } catch {}
}

[Console]::Out.WriteLine($json)
