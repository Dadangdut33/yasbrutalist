param(
    [string]$Uri = "ws://localhost:6123",
    [string]$Command = "",
    [switch]$QueryState,
    [switch]$QueryAfter,
    [int]$TimeoutMs = 2500
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

function Emit-Result([hashtable]$Obj) {
    $json = $Obj | ConvertTo-Json -Compress -Depth 8
    [Console]::Out.WriteLine($json)
}

$trimmedUri = if ($null -eq $Uri) { "" } else { $Uri.Trim() }
if (-not ($trimmedUri -match '^wss?://[^\s]+$')) {
    Emit-Result @{ ok = $false; connected = $false; error = "Invalid GlazeWM WebSocket URI (expected ws:// or wss://)." }
    exit 0
}

try {
    $parsedUri = [System.Uri]::new($trimmedUri)
} catch {
    Emit-Result @{ ok = $false; connected = $false; error = "Malformed WebSocket URI: $($_.Exception.Message)" }
    exit 0
}

function Send-WsText([System.Net.WebSockets.ClientWebSocket]$Ws, [string]$Text, [int]$Ms) {
    $cts = [System.Threading.CancellationTokenSource]::new($Ms)
    try {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($Text)
        $seg = [System.ArraySegment[byte]]::new($bytes, 0, $bytes.Length)
        $Ws.SendAsync($seg, [System.Net.WebSockets.WebSocketMessageType]::Text, $true, $cts.Token).GetAwaiter().GetResult() | Out-Null

        $msBuf = [System.IO.MemoryStream]::new()
        $chunk = New-Object byte[] 8192
        try {
            while ($true) {
                $rSeg = [System.ArraySegment[byte]]::new($chunk, 0, $chunk.Length)
                $res = $Ws.ReceiveAsync($rSeg, $cts.Token).GetAwaiter().GetResult()
                if ($res.MessageType -eq [System.Net.WebSockets.WebSocketMessageType]::Close) {
                    return $null
                }
                if ($res.Count -gt 0) {
                    $msBuf.Write($chunk, 0, $res.Count)
                }
                if ($res.EndOfMessage) { break }
            }
            $raw = [System.Text.Encoding]::UTF8.GetString($msBuf.ToArray())
            if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
            return ($raw | ConvertFrom-Json)
        } finally {
            $msBuf.Dispose()
        }
    } finally {
        $cts.Dispose()
    }
}

function Read-WmState([System.Net.WebSockets.ClientWebSocket]$Ws, [int]$Ms) {
    $state = @{
        paused = $false
        direction = ""
        bindingModes = @()
        focusedTitle = ""
        focusedProcess = ""
        focusedType = ""
        focusedState = ""
        workspaceCount = -1
    }

    try {
        $rPaused = Send-WsText $Ws "query paused" $Ms
        if ($rPaused -and $rPaused.success -ne $false) {
            $d = $rPaused.data
            if ($d -is [bool]) { $state.paused = $d }
            elseif ($null -ne $d.isPaused) { $state.paused = [bool]$d.isPaused }
            elseif ($null -ne $d.paused) { $state.paused = [bool]$d.paused }
        }
    } catch {}

    try {
        $rDir = Send-WsText $Ws "query tiling-direction" $Ms
        if ($rDir -and $rDir.success -ne $false -and $null -ne $rDir.data) {
            $d = $rDir.data
            if ($d -is [string]) { $state.direction = $d.ToLowerInvariant() }
            elseif ($null -ne $d.tilingDirection) { $state.direction = ([string]$d.tilingDirection).ToLowerInvariant() }
            elseif ($null -ne $d.tiling_direction) { $state.direction = ([string]$d.tiling_direction).ToLowerInvariant() }
        }
    } catch {}

    try {
        $rModes = Send-WsText $Ws "query binding-modes" $Ms
        if ($rModes -and $rModes.success -ne $false -and $null -ne $rModes.data) {
            $modes = if ($null -ne $rModes.data.bindingModes) { $rModes.data.bindingModes } elseif ($null -ne $rModes.data.binding_modes) { $rModes.data.binding_modes } else { @() }
            $list = @()
            foreach ($m in $modes) {
                if ($null -eq $m) { continue }
                $n = if ($m.name) { [string]$m.name } else { "" }
                $dn = if ($m.displayName) { [string]$m.displayName } elseif ($m.display_name) { [string]$m.display_name } else { $n }
                if ($n -or $dn) { $list += @{ name = $n; displayName = $dn } }
            }
            $state.bindingModes = $list
        }
    } catch {}

    try {
        $rFoc = Send-WsText $Ws "query focused" $Ms
        if ($rFoc -and $rFoc.success -ne $false -and $null -ne $rFoc.data) {
            $f = if ($null -ne $rFoc.data.focused) { $rFoc.data.focused } else { $rFoc.data }
            if ($f) {
                if ($f.title) { $state.focusedTitle = [string]$f.title }
                if ($f.processName) { $state.focusedProcess = [string]$f.processName }
                elseif ($f.process_name) { $state.focusedProcess = [string]$f.process_name }
                if ($f.type) { $state.focusedType = [string]$f.type }
                if ($f.state -and $f.state.type) { $state.focusedState = [string]$f.state.type }
            }
        }
    } catch {}

    return $state
}

$ws = [System.Net.WebSockets.ClientWebSocket]::new()
try {
    $connectCts = [System.Threading.CancellationTokenSource]::new($TimeoutMs)
    try {
        $ws.ConnectAsync($parsedUri, $connectCts.Token).GetAwaiter().GetResult() | Out-Null
    } finally {
        $connectCts.Dispose()
    }

    $result = @{
        ok = $true
        connected = $true
        uri = $trimmedUri
        error = ""
    }

    if (-not [string]::IsNullOrWhiteSpace($Command)) {
        $rawCmd = $Command.Trim()
        $wire = if ($rawCmd -match '^(c|command|query|sub)\s+') { $rawCmd } else { "c " + $rawCmd }
        $cmdResp = Send-WsText $ws $wire $TimeoutMs
        $result.command = $rawCmd
        if ($null -ne $cmdResp) {
            if ($cmdResp.success -eq $false) {
                $result.ok = $false
                $result.error = if ($cmdResp.error) { [string]$cmdResp.error } else { "Command rejected by GlazeWM IPC server." }
            }
            if ($null -ne $cmdResp.data) {
                $result.data = $cmdResp.data
            }
        }
    }

    if ($QueryState -or $QueryAfter -or [string]::IsNullOrWhiteSpace($Command)) {
        $st = Read-WmState $ws $TimeoutMs
        foreach ($k in $st.Keys) {
            $result[$k] = $st[$k]
        }
    }

    try {
        if ($ws.State -eq [System.Net.WebSockets.WebSocketState]::Open) {
            $closeCts = [System.Threading.CancellationTokenSource]::new(400)
            try {
                $ws.CloseAsync([System.Net.WebSockets.WebSocketCloseStatus]::NormalClosure, "done", $closeCts.Token).GetAwaiter().GetResult() | Out-Null
            } finally {
                $closeCts.Dispose()
            }
        }
    } catch {}

    Emit-Result $result
} catch {
    Emit-Result @{
        ok = $false
        connected = $false
        uri = $trimmedUri
        error = $_.Exception.Message
    }
} finally {
    $ws.Dispose()
}
