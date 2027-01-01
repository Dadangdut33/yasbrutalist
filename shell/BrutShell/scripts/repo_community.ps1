param(
    [string]$Repo = 'Dadangdut33/yasbrutalist',
    [string]$CachePath = '',
    [string]$TokenPath = '',
    [int]$MaxAgeMinutes = 360,
    [switch]$Force,
    [string]$ApiBase = 'https://api.github.com'
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

$nowMs = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
$cachedObj = $null
if ($CachePath -and (Test-Path -LiteralPath $CachePath -PathType Leaf)) {
    try {
        $rawCache = [System.IO.File]::ReadAllText($CachePath, [System.Text.Encoding]::UTF8)
        if ($rawCache -and $rawCache.Trim()) {
            $parsed = $rawCache | ConvertFrom-Json
            if ($parsed -and $parsed.ok -and ([string]$parsed.repo).ToLowerInvariant() -eq $Repo.ToLowerInvariant()) {
                $cachedObj = $parsed
            }
        }
    } catch {}
}

$token = ''
if ($TokenPath -and (Test-Path -LiteralPath $TokenPath -PathType Leaf)) {
    try { $token = ([System.IO.File]::ReadAllText($TokenPath, [System.Text.Encoding]::UTF8)).Trim() } catch {}
}
if (-not $token -and $ApiBase -eq 'https://api.github.com') {
    try {
        $gh = Get-Command gh -ErrorAction SilentlyContinue
        if ($gh) {
            $tokOut = (& $gh.Source auth token 2>$null | Out-String).Trim()
            if ($LASTEXITCODE -eq 0 -and $tokOut) { $token = $tokOut }
        }
    } catch {}
}

if (-not $Force -and $cachedObj -and $cachedObj.fetchedAt) {
    $ageMs = $nowMs - [long]$cachedObj.fetchedAt
    # Re-fetch if cache lacked stargazers due to auth and user now has a token.
    $needsAuthRefresh = ([bool]$cachedObj.stargazersAuthRequired) -and ($token.Length -gt 0)
    if (-not $needsAuthRefresh -and $ageMs -ge 0 -and $ageMs -lt ([long]$MaxAgeMinutes * 60000L)) {
        $out = [ordered]@{
            ok                     = $true
            cached                 = $true
            offline                = $false
            error                  = ''
            repo                   = [string]$cachedObj.repo
            fetchedAt              = [long]$cachedObj.fetchedAt
            starCount              = [int]$cachedObj.starCount
            forkCount              = [int]$cachedObj.forkCount
            contributors           = @($cachedObj.contributors)
            stargazers             = @($cachedObj.stargazers)
            stargazersAuthRequired = [bool]$cachedObj.stargazersAuthRequired
        }
        [Console]::Out.WriteLine(($out | ConvertTo-Json -Depth 5 -Compress))
        exit 0
    }
}

$headers = @{
    'User-Agent'           = 'Yasbrutalist-Shell/1.0'
    'Accept'               = 'application/vnd.github+json'
    'X-GitHub-Api-Version' = '2022-11-28'
}
if ($token) {
    $headers['Authorization'] = "Bearer $token"
}

function Invoke-RepoJson([string]$Url) {
    try {
        $resp = Invoke-WebRequest -Uri $Url -Headers $headers -TimeoutSec 8 -UseBasicParsing
        if ($resp.Content) {
            return @{ ok = $true; status = [int]$resp.StatusCode; data = ($resp.Content | ConvertFrom-Json) }
        }
        return @{ ok = $true; status = [int]$resp.StatusCode; data = $null }
    } catch {
        $code = 0
        try {
            if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {
                $code = [int]$_.Exception.Response.StatusCode
            }
        } catch {}
        return @{ ok = $false; status = $code; data = $null }
    }
}

$api = $ApiBase.TrimEnd('/')
$repoRes = Invoke-RepoJson "$api/repos/$Repo"
$repoInfo = $repoRes.data
# Never replace a useful snapshot with an empty list after a partial failure.
if ($repoRes.ok -and $repoInfo.full_name) {
    $contribRes = Invoke-RepoJson "$api/repos/$Repo/contributors?per_page=30"
}
if (-not $repoInfo.full_name -or -not $contribRes.ok -or $contribRes.status -eq 202) {
    if ($cachedObj) {
        $fallback = [ordered]@{
            ok                     = $true
            cached                 = $true
            offline                = $true
            error                  = 'Offline — showing cached contributors and stars.'
            repo                   = [string]$cachedObj.repo
            fetchedAt              = [long]$cachedObj.fetchedAt
            starCount              = [int]$cachedObj.starCount
            forkCount              = [int]$cachedObj.forkCount
            contributors           = @($cachedObj.contributors)
            stargazers             = @($cachedObj.stargazers)
            stargazersAuthRequired = [bool]$cachedObj.stargazersAuthRequired
        }
        [Console]::Out.WriteLine(($fallback | ConvertTo-Json -Depth 5 -Compress))
        exit 0
    }
    $offlineOut = [ordered]@{
        ok                     = $false
        cached                 = $false
        offline                = $true
        error                  = 'Offline — connect to the internet to load contributors and stargazers.'
        repo                   = $Repo
        fetchedAt              = 0
        starCount              = 0
        forkCount              = 0
        contributors           = @()
        stargazers             = @()
        stargazersAuthRequired = $false
    }
    [Console]::Out.WriteLine(($offlineOut | ConvertTo-Json -Depth 5 -Compress))
    exit 0
}

$starCount = [int]$repoInfo.stargazers_count
$forkCount = [int]$repoInfo.forks_count

$contributors = New-Object System.Collections.Generic.List[object]
if ($contribRes.data) {
    foreach ($c in @($contribRes.data)) {
        if (-not $c -or -not $c.login) { continue }
        $login = [string]$c.login
        if ($login.EndsWith('[bot]')) { continue }
        $av = [string]$c.avatar_url
        if ($av -and $av -notmatch '[?&]s=') { $av = $av + $(if ($av.Contains('?')) { '&s=64' } else { '?s=64' }) }
        $contributors.Add([ordered]@{
            login         = $login
            avatarUrl     = $av
            contributions = [int]$c.contributions
            url           = if ($c.html_url) { [string]$c.html_url } else { "https://github.com/$login" }
        })
    }
}

$stargazers = New-Object System.Collections.Generic.List[object]
$stargazersAuthRequired = $false
$starPage = if ($starCount -gt 30) { [int][math]::Ceiling($starCount / 30.0) } else { 1 }
$starRes = Invoke-RepoJson "$api/repos/$Repo/stargazers?per_page=30&page=$starPage"
if (-not $starRes.ok -and ($starRes.status -eq 401 -or $starRes.status -eq 403)) {
    $stargazersAuthRequired = $true
} elseif ($starRes.ok -and $starRes.data) {
    $starItems = @($starRes.data)
    [Array]::Reverse($starItems)
    foreach ($s in $starItems) {
        if (-not $s -or -not $s.login) { continue }
        $login = [string]$s.login
        $av = [string]$s.avatar_url
        if ($av -and $av -notmatch '[?&]s=') { $av = $av + $(if ($av.Contains('?')) { '&s=56' } else { '?s=56' }) }
        $stargazers.Add([ordered]@{
            login     = $login
            avatarUrl = $av
            url       = if ($s.html_url) { [string]$s.html_url } else { "https://github.com/$login" }
        })
    }
}

$result = [ordered]@{
    ok                     = $true
    cached                 = $false
    offline                = $false
    error                  = ''
    repo                   = $Repo
    fetchedAt              = $nowMs
    starCount              = $starCount
    forkCount              = $forkCount
    contributors           = @($contributors.ToArray())
    stargazers             = @($stargazers.ToArray())
    stargazersAuthRequired = $stargazersAuthRequired
}

$json = $result | ConvertTo-Json -Depth 5 -Compress
if ($CachePath) {
    try {
        $dir = Split-Path -Parent $CachePath
        if ($dir -and -not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
        [System.IO.File]::WriteAllText($CachePath, $json, [System.Text.Encoding]::UTF8)
    } catch {}
}

[Console]::Out.WriteLine($json)
