param(
    [string]$Repo = 'Dadangdut33/yasbrutalist',
    [string]$CachePath = '',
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

function Write-CachedCommunity([bool]$Offline) {
    $out = [ordered]@{
        ok           = $true
        cached       = $true
        offline      = $Offline
        error        = if ($Offline) { 'Offline. Showing cached contributors and stars.' } else { '' }
        repo         = [string]$cachedObj.repo
        fetchedAt    = [long]$cachedObj.fetchedAt
        starCount    = [int]$cachedObj.starCount
        forkCount    = [int]$cachedObj.forkCount
        contributors = @($cachedObj.contributors)
    }
    [Console]::Out.WriteLine(($out | ConvertTo-Json -Depth 5 -Compress))
}

if (-not $Force -and $cachedObj -and $cachedObj.fetchedAt) {
    $ageMs = $nowMs - [long]$cachedObj.fetchedAt
    if ($ageMs -ge 0 -and $ageMs -lt ([long]$MaxAgeMinutes * 60000L)) {
        Write-CachedCommunity $false
        exit 0
    }
}

$headers = @{
    'User-Agent'           = 'Yasbrutalist-Shell/1.0'
    'Accept'               = 'application/vnd.github+json'
    'X-GitHub-Api-Version' = '2022-11-28'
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
        Write-CachedCommunity $true
        exit 0
    }
    $offlineOut = [ordered]@{
        ok           = $false
        cached       = $false
        offline      = $true
        error        = 'Connect to the internet to load contributors and stars.'
        repo         = $Repo
        fetchedAt    = 0
        starCount    = 0
        forkCount    = 0
        contributors = @()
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

$result = [ordered]@{
    ok           = $true
    cached       = $false
    offline      = $false
    error        = ''
    repo         = $Repo
    fetchedAt    = $nowMs
    starCount    = $starCount
    forkCount    = $forkCount
    contributors = @($contributors.ToArray())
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
