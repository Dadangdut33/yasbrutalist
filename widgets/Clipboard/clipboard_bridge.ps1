param(
    [ValidateSet("capture", "copy", "open", "cleanup")]
    [string]$Action = "capture",
    [long]$LastSeq = -1,
    [long]$PasteTo = 0,
    [int]$PasteDelayMs = 50,
    [string]$ImageDir = "",
    [string]$PayloadFile = "",
    [string]$Target = "",
    [int]$MaxImageMb = 10
)

$ErrorActionPreference = "SilentlyContinue"
$ProgressPreference = "SilentlyContinue"

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class YbClipNative {
    [DllImport("user32.dll")]
    public static extern uint GetClipboardSequenceNumber();
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int key);
    [DllImport("user32.dll")] static extern uint SendInput(uint count, INPUT[] input, int size);

    // INPUT's union must also accommodate a native MOUSEINPUT on both x86 and x64.
    [StructLayout(LayoutKind.Sequential)]
    struct INPUT {
        public uint type;
        public Keyboard keyboard;
        public uint pad1, pad2;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct Keyboard {
        public ushort key, scan;
        public uint flags, time;
        public UIntPtr extra;
    }
    static INPUT Key(ushort key, bool up) {
        return new INPUT { type = 1, keyboard = new Keyboard { key = key, flags = up ? 2u : 0u } };
    }
    public static bool Paste(long target, uint sequence, int delayMs) {
        if (target <= 0) return false;
        if (delayMs > 0) System.Threading.Thread.Sleep(Math.Min(1500, delayMs));
        var keys = new [] { Key(17,false), Key(86,false), Key(86,true), Key(17,true) };
        for (int i = 0; i < 40; i++) {
            if (GetClipboardSequenceNumber() != sequence) return false;
            if (GetForegroundWindow().ToInt64() != target) {
                if (i >= 6) return false;
                System.Threading.Thread.Sleep(15);
                continue;
            }
            if (GetAsyncKeyState(13) >= 0 && GetAsyncKeyState(16) >= 0 && GetAsyncKeyState(17) >= 0 && GetAsyncKeyState(18) >= 0 &&
                GetAsyncKeyState(91) >= 0 && GetAsyncKeyState(92) >= 0 && GetAsyncKeyState(86) >= 0)
                return SendInput(4, keys, Marshal.SizeOf(typeof(INPUT))) == 4;
            System.Threading.Thread.Sleep(15);
        }
        return false;
    }
    public static bool Paste(long target, uint sequence) {
        return Paste(target, sequence, 0);
    }
}
"@ -ErrorAction SilentlyContinue

function Emit([hashtable]$obj) {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    $obj | ConvertTo-Json -Depth 5 -Compress
}

function Clean-Path([string]$p) {
    if (-not $p) { return "" }
    $c = $p -replace "^file:///", ""
    $c = [System.Uri]::UnescapeDataString($c) -replace "/", "\"
    return $c
}

if ($Action -eq "open") {
    $t = Clean-Path $Target
    if (-not $t) { Emit @{ ok = $false; error = "Empty target" }; exit 0 }
    if ($t -match "^(https?|ftp|mailto):") {
        Start-Process $t
        Emit @{ ok = $true; opened = $t }
    } elseif (Test-Path -LiteralPath $t) {
        if ((Get-Item -LiteralPath $t).PSIsContainer) {
            Start-Process explorer.exe -ArgumentList "`"$t`""
        } else {
            Start-Process explorer.exe -ArgumentList "/select,`"$t`""
        }
        Emit @{ ok = $true; opened = $t }
    } else {
        Emit @{ ok = $false; error = "Not found" }
    }
    exit 0
}

if ($Action -eq "cleanup") {
    $dir = Clean-Path $ImageDir
    if ($dir -and (Test-Path -LiteralPath $dir)) {
        $keep = @{}
        if ($PayloadFile -and (Test-Path -LiteralPath (Clean-Path $PayloadFile))) {
            try {
                $arr = Get-Content -LiteralPath (Clean-Path $PayloadFile) -Raw -Encoding UTF8 | ConvertFrom-Json
                foreach ($k in $arr) { if ($k) { $keep[([string]$k).ToLowerInvariant()] = $true } }
            } catch {}
        }
        $removed = 0
        Get-ChildItem -LiteralPath $dir -Filter "clip-*.png" -File -ErrorAction SilentlyContinue | ForEach-Object {
            if (-not $keep.ContainsKey($_.FullName.ToLowerInvariant())) {
                Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
                $removed++
            }
        }
        Emit @{ ok = $true; removed = $removed }
    } else {
        Emit @{ ok = $true; removed = 0 }
    }
    exit 0
}

# Fast sequence-number short-circuit for polling: avoids loading WinForms/Drawing unless clipboard actually changed!
if ($Action -eq "capture") {
    $seq = [long][YbClipNative]::GetClipboardSequenceNumber()
    if ($LastSeq -ge 0 -and $seq -eq $LastSeq) {
        Emit @{ ok = $true; changed = $false; seq = $seq }
        exit 0
    }
}

Add-Type -AssemblyName System.Windows.Forms
if ($Action -eq "capture" -or ($Action -eq "copy" -and $PayloadFile)) {
    Add-Type -AssemblyName System.Drawing
}

if ($Action -eq "copy") {
    $ErrorActionPreference = "Stop"
    $pf = Clean-Path $PayloadFile
    if (-not $pf -or -not (Test-Path -LiteralPath $pf)) {
        Emit @{ ok = $false; error = "Missing payload file" }
        exit 0
    }
    try {
        $payload = Get-Content -LiteralPath $pf -Raw -Encoding UTF8 | ConvertFrom-Json
        $kind = [string]$payload.type
        if ($kind -eq "image" -and $payload.imagePath -and (Test-Path -LiteralPath $payload.imagePath)) {
            $bytes = [System.IO.File]::ReadAllBytes($payload.imagePath)
            $ms = New-Object System.IO.MemoryStream(,$bytes)
            $img = [System.Drawing.Image]::FromStream($ms)
            [System.Windows.Forms.Clipboard]::SetImage($img)
            $img.Dispose()
            $ms.Dispose()
        } elseif ($kind -eq "files" -and $payload.files -and $payload.files.Count -gt 0) {
            $col = New-Object System.Collections.Specialized.StringCollection
            foreach ($f in $payload.files) {
                if ($f -and (Test-Path -LiteralPath $f)) { [void]$col.Add([string]$f) }
            }
            if ($col.Count -gt 0) {
                [System.Windows.Forms.Clipboard]::SetFileDropList($col)
            } else { throw "Files no longer available" }
        } elseif ($kind -notin @("image","files") -and $payload.text) {
            [System.Windows.Forms.Clipboard]::SetText([string]$payload.text)
        } else { throw "Missing clipboard content" }
        $newSeq = [long][YbClipNative]::GetClipboardSequenceNumber()
        $pasted = [YbClipNative]::Paste($PasteTo, $newSeq, $PasteDelayMs)
        Emit @{ ok = $true; seq = $newSeq; pasted = $pasted }
    } catch {
        Emit @{ ok = $false; error = $_.Exception.Message }
    }
    exit 0
}

# Action == capture (clipboard sequence changed!)
$seqNow = [long][YbClipNative]::GetClipboardSequenceNumber()
$imgDir = Clean-Path $ImageDir
if (-not $imgDir) {
    $imgDir = Join-Path ([System.IO.Path]::GetTempPath()) "yasbrutalist-clipboard"
}

try {
    if ([System.Windows.Forms.Clipboard]::ContainsImage()) {
        $img = [System.Windows.Forms.Clipboard]::GetImage()
        if ($null -ne $img) {
            if (-not (Test-Path -LiteralPath $imgDir)) {
                New-Item -ItemType Directory -Path $imgDir -Force | Out-Null
            }
            $ms = New-Object System.IO.MemoryStream
            $img.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
            $bytes = $ms.ToArray()
            $w = $img.Width
            $h = $img.Height
            $img.Dispose()
            $ms.Dispose()

            $maxBytes = [long][Math]::Max(1, [Math]::Min(100, $MaxImageMb)) * 1048576
            if ($bytes.Length -gt $maxBytes) {
                Emit @{ ok = $true; changed = $false; seq = $seqNow; skipped = "image_too_large" }
                exit 0
            }

            $sha = [System.Security.Cryptography.SHA256]::Create()
            $hashBytes = $sha.ComputeHash($bytes)
            $hashHex = ([BitConverter]::ToString($hashBytes) -replace "-", "").ToLowerInvariant().Substring(0, 16)
            $sha.Dispose()

            $filePath = Join-Path $imgDir ("clip-" + $hashHex + ".png")
            if (-not (Test-Path -LiteralPath $filePath)) {
                [System.IO.File]::WriteAllBytes($filePath, $bytes)
            }
            $kb = [math]::Round($bytes.Length / 1024, 1)
            Emit @{
                ok          = $true
                changed     = $true
                seq         = $seqNow
                type        = "image"
                text        = "Image ${w}x${h} (${kb} KB)"
                imagePath   = $filePath
                imageWidth  = $w
                imageHeight = $h
                sizeBytes   = $bytes.Length
                hash        = $hashHex
            }
            exit 0
        }
    }

    if ([System.Windows.Forms.Clipboard]::ContainsFileDropList()) {
        $list = [System.Windows.Forms.Clipboard]::GetFileDropList()
        if ($null -ne $list -and $list.Count -gt 0) {
            $files = @()
            foreach ($f in $list) { $files += [string]$f }
            $names = ($files | Select-Object -First 3 | ForEach-Object { Split-Path -Leaf $_ }) -join ", "
            if ($files.Count -gt 3) { $names += " +" + ($files.Count - 3) + " more" }
            Emit @{
                ok      = $true
                changed = $true
                seq     = $seqNow
                type    = "files"
                files   = $files
                text    = "$($files.Count) file" + $(if ($files.Count -eq 1) { "" } else { "s" }) + ": $names"
            }
            exit 0
        }
    }

    if ([System.Windows.Forms.Clipboard]::ContainsText()) {
        $txt = [System.Windows.Forms.Clipboard]::GetText()
        if ($txt -and $txt.Trim().Length -gt 0 -and $txt.Length -le 100000) {
            Emit @{
                ok      = $true
                changed = $true
                seq     = $seqNow
                type    = "text"
                text    = $txt
            }
            exit 0
        }
    }
} catch {
    Emit @{ ok = $false; changed = $false; seq = $seqNow; error = $_.Exception.Message }
    exit 0
}

Emit @{ ok = $true; changed = $false; seq = $seqNow }
