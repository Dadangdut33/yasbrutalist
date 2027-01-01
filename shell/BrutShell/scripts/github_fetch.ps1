param(
    [ValidateSet("fetch", "checkAuth")]
    [string]$Action = "fetch",
    [string]$Username = "",
    [string]$TokenFile = "",
    [switch]$UseGhCli,
    [string]$CachePath = "",
    [switch]$Force
)

$ErrorActionPreference = "SilentlyContinue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Resolve-Token {
    param([string]$File, [bool]$AllowGh)
    if ($File -and (Test-Path -LiteralPath $File)) {
        try {
            $t = (Get-Content -LiteralPath $File -Raw -Encoding UTF8).Trim()
            if ($t) { return @{ token = $t; source = "token" } }
        } catch {}
    }
    if ($AllowGh) {
        $gh = Get-Command gh.exe -ErrorAction SilentlyContinue
        if ($gh) {
            try {
                $psi = New-Object System.Diagnostics.ProcessStartInfo
                $psi.FileName = $gh.Source
                $psi.Arguments = "auth token"
                $psi.RedirectStandardOutput = $true
                $psi.RedirectStandardError = $true
                $psi.UseShellExecute = $false
                $psi.CreateNoWindow = $true
                $p = [System.Diagnostics.Process]::Start($psi)
                if ($p.WaitForExit(2500) -and $p.ExitCode -eq 0) {
                    $tok = $p.StandardOutput.ReadToEnd().Trim()
                    if ($tok) { return @{ token = $tok; source = "gh" } }
                } else {
                    try { $p.Kill() } catch {}
                }
            } catch {}
        }
    }
    return @{ token = ""; source = "public" }
}

if ($Action -eq "checkAuth") {
    $hasFile = $false
    if ($TokenFile -and (Test-Path -LiteralPath $TokenFile)) {
        try { $hasFile = ((Get-Content -LiteralPath $TokenFile -Raw -Encoding UTF8).Trim().Length -gt 0) } catch {}
    }
    $ghFound = [bool](Get-Command gh.exe -ErrorAction SilentlyContinue)
    $ghAuthed = $false
    if ($ghFound) {
        $res = Resolve-Token -File "" -AllowGh $true
        $ghAuthed = ($res.source -eq "gh")
    }
    $out = [ordered]@{
        ok = $true
        hasTokenFile = $hasFile
        ghInstalled = $ghFound
        ghAuthenticated = $ghAuthed
    }
    [Console]::Out.WriteLine(($out | ConvertTo-Json -Compress))
    exit 0
}

$Username = $Username.Trim().TrimStart("@")
if (-not $Username) {
    $err = [ordered]@{ ok = $false; error = "No GitHub username configured." }
    [Console]::Out.WriteLine(($err | ConvertTo-Json -Compress))
    exit 0
}

$auth = Resolve-Token -File $TokenFile -AllowGh ([bool]$UseGhCli)
$token = $auth.token
$authSource = $auth.source

$headers = @{
    "User-Agent" = "Yasbrutalist-Shell/1.0"
    "Accept" = "application/vnd.github+json"
}
if ($token) {
    $headers["Authorization"] = "Bearer $token"
}

function Invoke-GhJson {
    param([string]$Url, [string]$Method = "GET", [string]$Body = "")
    try {
        $params = @{
            Uri = $Url
            Method = $Method
            Headers = $headers
            TimeoutSec = 10
            UseBasicParsing = $true
        }
        if ($Body) {
            $params["Body"] = $Body
            $params["ContentType"] = "application/json"
        }
        $resp = Invoke-WebRequest @params
        if ($resp.Content) { return ($resp.Content | ConvertFrom-Json) }
    } catch {}
    return $null
}

# 1. Profile (fast offline exit: if both profile and public contributions fail, bail out before chaining more timeouts)
$profileObj = Invoke-GhJson -Url ("https://api.github.com/users/" + [Uri]::EscapeDataString($Username))
if (-not $profileObj) {
    $offlineCheck = $null
    try {
        $offlineCheck = Invoke-WebRequest -Uri ("https://github.com/users/" + [Uri]::EscapeDataString($Username) + "/contributions") -Headers @{ "User-Agent" = "Yasbrutalist-Shell/1.0" } -TimeoutSec 6 -UseBasicParsing
    } catch {}
    if (-not $offlineCheck) {
        $offlineResult = [ordered]@{
            ok = $false
            offline = $true
            error = "Offline — could not reach GitHub for @$Username."
            fetchedAt = 0
            username = $Username
        }
        [Console]::Out.WriteLine(($offlineResult | ConvertTo-Json -Depth 3 -Compress))
        exit 0
    }
}
$profile = [ordered]@{
    login = $Username
    name = $Username
    avatarUrl = ""
    bio = ""
    followers = 0
    publicRepos = 0
    totalStars = 0
    url = "https://github.com/" + $Username
}
if ($profileObj -and $profileObj.login) {
    $profile.login = [string]$profileObj.login
    $profile.name = if ($profileObj.name) { [string]$profileObj.name } else { [string]$profileObj.login }
    $profile.avatarUrl = [string]$profileObj.avatar_url
    $profile.bio = [string]$profileObj.bio
    $profile.followers = [int]$profileObj.followers
    $profile.publicRepos = [int]$profileObj.public_repos
    $profile.url = [string]$profileObj.html_url
}

# 2. Repos (for stars + updated repos list)
$reposList = New-Object System.Collections.Generic.List[object]
$reposRaw = Invoke-GhJson -Url ("https://api.github.com/users/" + [Uri]::EscapeDataString($Username) + "/repos?sort=updated&per_page=10")
if ($reposRaw) {
    $stars = 0
    foreach ($r in @($reposRaw)) {
        $st = [int]$r.stargazers_count
        $stars += $st
        if ($reposList.Count -lt 8) {
            $reposList.Add([ordered]@{
                name = [string]$r.name
                fullName = [string]$r.full_name
                stars = $st
                forks = [int]$r.forks_count
                language = [string]$r.language
                url = [string]$r.html_url
                updatedAt = [string]$r.pushed_at
            })
        }
    }
    $profile.totalStars = $stars
}

# 3. Contribution calendar (GraphQL if authenticated, public HTML scrape otherwise)
$allDays = New-Object System.Collections.Generic.List[object]
$totalYear = 0
$usedGraphql = $false

if ($token) {
    $gqlQuery = @{
        query = 'query($login:String!){ user(login:$login){ contributionsCollection{ contributionCalendar{ totalContributions weeks{ contributionDays{ date contributionCount contributionLevel } } } } } }'
        variables = @{ login = $Username }
    } | ConvertTo-Json -Depth 4 -Compress
    $gql = Invoke-GhJson -Url "https://api.github.com/graphql" -Method "POST" -Body $gqlQuery
    if ($gql -and $gql.data -and $gql.data.user -and $gql.data.user.contributionsCollection) {
        $cal = $gql.data.user.contributionsCollection.contributionCalendar
        $totalYear = [int]$cal.totalContributions
        $lvlMap = @{ "NONE" = 0; "FIRST_QUARTILE" = 1; "SECOND_QUARTILE" = 2; "THIRD_QUARTILE" = 3; "FOURTH_QUARTILE" = 4 }
        foreach ($w in @($cal.weeks)) {
            foreach ($d in @($w.contributionDays)) {
                $lv = if ($lvlMap.ContainsKey([string]$d.contributionLevel)) { $lvlMap[[string]$d.contributionLevel] } else { 0 }
                $allDays.Add([ordered]@{
                    date = [string]$d.date
                    count = [int]$d.contributionCount
                    level = $lv
                })
            }
        }
        $usedGraphql = ($allDays.Count -gt 0)
    }
}

if (-not $usedGraphql) {
    try {
        $htmlResp = Invoke-WebRequest -Uri ("https://github.com/users/" + [Uri]::EscapeDataString($Username) + "/contributions") -Headers @{ "User-Agent" = "Yasbrutalist-Shell/1.0" } -TimeoutSec 10 -UseBasicParsing
        $html = [string]$htmlResp.Content
        if ($html) {
            # Parse total contributions heading (e.g. "1,234 contributions in the last year")
            $totMatch = [regex]::Match($html, '([\d,]+)\s+contributions?\s+in\s+the\s+last\s+year', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
            if ($totMatch.Success) {
                $totalYear = [int]($totMatch.Groups[1].Value -replace ',', '')
            }

            # Map tooltip text by "for" id -> count
            $tipCounts = @{}
            foreach ($tm in [regex]::Matches($html, '<tool-tip[^>]*for="([^"]+)"[^>]*>([^<]+)</tool-tip>')) {
                $idKey = $tm.Groups[1].Value
                $txt = $tm.Groups[2].Value.Trim()
                $cm = [regex]::Match($txt, '^(\d+)\s+contribution')
                if ($cm.Success) { $tipCounts[$idKey] = [int]$cm.Groups[1].Value }
                else { $tipCounts[$idKey] = 0 }
            }

            $dayMap = @{}
            foreach ($m in [regex]::Matches($html, '<td\b[^>]*data-date="(\d{4}-\d{2}-\d{2})"[^>]*>')) {
                $tag = $m.Value
                $dt = $m.Groups[1].Value
                $lvMatch = [regex]::Match($tag, 'data-level="(\d+)"')
                $idMatch = [regex]::Match($tag, 'id="([^"]+)"')
                $lv = if ($lvMatch.Success) { [int]$lvMatch.Groups[1].Value } else { 0 }
                $cnt = 0
                if ($idMatch.Success -and $tipCounts.ContainsKey($idMatch.Groups[1].Value)) {
                    $cnt = $tipCounts[$idMatch.Groups[1].Value]
                } elseif ($lv -gt 0) {
                    $cnt = $lv
                }
                $dayMap[$dt] = [ordered]@{ date = $dt; count = $cnt; level = $lv }
            }
            foreach ($k in ($dayMap.Keys | Sort-Object)) {
                $allDays.Add($dayMap[$k])
            }
            if ($totalYear -eq 0 -and $allDays.Count -gt 0) {
                foreach ($d in $allDays) { $totalYear += [int]$d.count }
            }
        }
    } catch {}
}

# Compute streaks, today count, 7d count, and last 112 days (16 weeks)
$todayStr = (Get-Date).ToString("yyyy-MM-dd")
# Ignore trailing blank dates in an incomplete calendar week.
while ($allDays.Count -gt 0 -and $allDays[$allDays.Count - 1].date -gt $todayStr) {
    $allDays.RemoveAt($allDays.Count - 1)
}
$todayCount = 0
$weekCount = 0
$currentStreak = 0
$longestStreak = 0

if ($allDays.Count -gt 0) {
    $run = 0
    for ($i = 0; $i -lt $allDays.Count; $i++) {
        $d = $allDays[$i]
        $active = ($d.count -gt 0 -or $d.level -gt 0)
        if ($active) {
            $run++
            if ($run -gt $longestStreak) { $longestStreak = $run }
        } else {
            $run = 0
        }
        if ($d.date -eq $todayStr) { $todayCount = [int]$d.count }
    }

    # Current streak: walk backward from last day <= today (allow today=0 if yesterday>0)
    $endIdx = $allDays.Count - 1
    if ($endIdx -ge 0 -and $allDays[$endIdx].date -eq $todayStr -and $allDays[$endIdx].count -eq 0 -and $allDays[$endIdx].level -eq 0) {
        $endIdx--
    }
    while ($endIdx -ge 0 -and ($allDays[$endIdx].count -gt 0 -or $allDays[$endIdx].level -gt 0)) {
        $currentStreak++
        $endIdx--
    }

    # Last 7 days sum
    $start7 = [math]::Max(0, $allDays.Count - 7)
    for ($i = $start7; $i -lt $allDays.Count; $i++) {
        $weekCount += [int]$allDays[$i].count
    }
}

$sliceStart = [math]::Max(0, $allDays.Count - 112)
$daysOut = New-Object System.Collections.Generic.List[object]
for ($i = $sliceStart; $i -lt $allDays.Count; $i++) {
    $daysOut.Add($allDays[$i])
}
$recent7 = New-Object System.Collections.Generic.List[object]
$r7Start = [math]::Max(0, $allDays.Count - 7)
for ($i = $r7Start; $i -lt $allDays.Count; $i++) {
    $recent7.Add([ordered]@{ date = $allDays[$i].date; count = $allDays[$i].count; level = $allDays[$i].level })
}

# 4. Recent public events
$activityList = New-Object System.Collections.Generic.List[object]
$eventsRaw = Invoke-GhJson -Url ("https://api.github.com/users/" + [Uri]::EscapeDataString($Username) + "/events/public?per_page=15")
if ($eventsRaw) {
    foreach ($ev in @($eventsRaw)) {
        if ($activityList.Count -ge 10) { break }
        $repoName = [string]$ev.repo.name
        $type = [string]$ev.type
        $summary = ""
        $url = "https://github.com/" + $repoName
        switch ($type) {
            "PushEvent" {
                $n = if ($ev.payload.size) { [int]$ev.payload.size } elseif ($ev.payload.commits) { @($ev.payload.commits).Count } else { 1 }
                $branch = ([string]$ev.payload.ref) -replace '^refs/heads/', ''
                $summary = "Pushed $n commit" + ($(if ($n -ne 1) { "s" } else { "" })) + ($(if ($branch) { " to $branch" } else { "" }))
            }
            "PullRequestEvent" {
                $act = [string]$ev.payload.action
                $title = [string]$ev.payload.pull_request.title
                $summary = "PR ${act}: $title"
                if ($ev.payload.pull_request.html_url) { $url = [string]$ev.payload.pull_request.html_url }
            }
            "IssuesEvent" {
                $act = [string]$ev.payload.action
                $title = [string]$ev.payload.issue.title
                $summary = "Issue ${act}: $title"
                if ($ev.payload.issue.html_url) { $url = [string]$ev.payload.issue.html_url }
            }
            "IssueCommentEvent" {
                $title = [string]$ev.payload.issue.title
                $summary = "Commented on $title"
                if ($ev.payload.comment.html_url) { $url = [string]$ev.payload.comment.html_url }
            }
            "CreateEvent" {
                $summary = "Created " + [string]$ev.payload.ref_type + " " + [string]$ev.payload.ref
            }
            "ReleaseEvent" {
                $summary = "Released " + [string]$ev.payload.release.tag_name
                if ($ev.payload.release.html_url) { $url = [string]$ev.payload.release.html_url }
            }
            "WatchEvent" { $summary = "Starred repository" }
            "ForkEvent" { $summary = "Forked repository" }
            default { $summary = ($type -replace 'Event$', '') }
        }
        $activityList.Add([ordered]@{
            type = $type
            repo = $repoName
            summary = $summary.Trim()
            url = $url
            createdAt = [string]$ev.created_at
        })
    }
}

# 5. Authenticated extras: Notifications & Open PRs
$notifList = New-Object System.Collections.Generic.List[object]
$prList = New-Object System.Collections.Generic.List[object]
if ($token) {
    $notifsRaw = Invoke-GhJson -Url "https://api.github.com/notifications?per_page=15"
    if ($notifsRaw) {
        foreach ($n in @($notifsRaw)) {
            $repo = [string]$n.repository.full_name
            $subjUrl = [string]$n.subject.url
            $webUrl = "https://github.com/notifications"
            if ($subjUrl -match 'github\.com/repos/([^/]+/[^/]+)/(pulls|issues)/(\d+)') {
                $kindSeg = if ($Matches[2] -eq "pulls") { "pull" } else { "issues" }
                $webUrl = "https://github.com/" + $Matches[1] + "/" + $kindSeg + "/" + $Matches[3]
            } elseif ($repo) {
                $webUrl = "https://github.com/" + $repo
            }
            $notifList.Add([ordered]@{
                title = [string]$n.subject.title
                repo = $repo
                type = [string]$n.subject.type
                reason = [string]$n.reason
                url = $webUrl
                updatedAt = [string]$n.updated_at
            })
        }
    }

    $prsRaw = Invoke-GhJson -Url ("https://api.github.com/search/issues?q=" + [Uri]::EscapeDataString("is:open is:pr author:$Username") + "&per_page=10")
    if ($prsRaw -and $prsRaw.items) {
        foreach ($pr in @($prsRaw.items)) {
            $repoName = ([string]$pr.repository_url) -replace '^https://api\.github\.com/repos/', ''
            $prList.Add([ordered]@{
                title = [string]$pr.title
                repo = $repoName
                number = [int]$pr.number
                url = [string]$pr.html_url
                updatedAt = [string]$pr.updated_at
            })
        }
    }
}

$ok = ($allDays.Count -gt 0 -or $profileObj -ne $null)
$result = [ordered]@{
    ok = $ok
    error = if ($ok) { "" } else { "Could not reach GitHub for @$Username." }
    fetchedAt = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    username = $Username
    authenticated = [bool]$token
    authSource = $authSource
    profile = $profile
    totalYear = $totalYear
    todayCount = $todayCount
    weekCount = $weekCount
    currentStreak = $currentStreak
    longestStreak = $longestStreak
    days = @($daysOut.ToArray())
    recent7 = @($recent7.ToArray())
    repos = @($reposList.ToArray())
    activity = @($activityList.ToArray())
    notifications = @($notifList.ToArray())
    unreadCount = $notifList.Count
    pullRequests = @($prList.ToArray())
}

$json = $result | ConvertTo-Json -Depth 6 -Compress

if ($ok -and $CachePath) {
    try {
        $cDir = Split-Path -Parent $CachePath
        if ($cDir -and -not (Test-Path -LiteralPath $cDir)) {
            New-Item -ItemType Directory -Path $cDir -Force | Out-Null
        }
        [System.IO.File]::WriteAllText($CachePath, $json, [System.Text.Encoding]::UTF8)
    } catch {}
}

[Console]::Out.WriteLine($json)
