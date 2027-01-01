# Lightweight streaming global cursor position monitor for hover-opened hotzone drawers.
# Started ONLY while an unpinned drawer/dashboard is visible and killed immediately on close or pin.
$ErrorActionPreference = 'SilentlyContinue'

Add-Type -Path (Join-Path $PSScriptRoot '..\native\CursorWatch.cs') -ErrorAction SilentlyContinue

try { [BrutCursorWatch]::SetProcessDpiAwarenessContext([IntPtr](-4)) | Out-Null } catch {}

# Auto-stop after 45 seconds as a safety net if the parent ever fails to kill us.
$deadline = [DateTime]::UtcNow.AddSeconds(45)
while ([DateTime]::UtcNow -lt $deadline) {
    $sample = [BrutCursorWatch]::Sample()
    if ($sample) {
        [Console]::Out.WriteLine($sample)
        [Console]::Out.Flush()
    }
    Start-Sleep -Milliseconds 80
}
