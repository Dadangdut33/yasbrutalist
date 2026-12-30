param(
    [ValidateSet("hide", "show", "status", "keepHidden")]
    [string]$Action = "status",
    [int]$PollMs = 1200
)

$ErrorActionPreference = 'SilentlyContinue'

Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public static class BrutTaskbarWin32 {
    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetClassName(IntPtr hWnd, StringBuilder lpClassName, int nMaxCount);

    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

    [DllImport("user32.dll")]
    public static extern bool EnableWindow(IntPtr hWnd, bool bEnable);

    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr hWnd);

    public const uint SWP_NOSIZE = 0x0001;
    public const uint SWP_NOMOVE = 0x0002;
    public const uint SWP_NOZORDER = 0x0004;
    public const uint SWP_NOACTIVATE = 0x0010;
    public const uint SWP_SHOWWINDOW = 0x0040;
    public const uint SWP_HIDEWINDOW = 0x0080;

    public static List<IntPtr> GetAllTrayWindows() {
        var list = new List<IntPtr>();
        var sb = new StringBuilder(64);
        EnumWindows((hWnd, lParam) => {
            sb.Clear();
            int len = GetClassName(hWnd, sb, sb.Capacity);
            if (len > 0) {
                string cls = sb.ToString();
                if (cls == "Shell_TrayWnd" || cls == "Shell_SecondaryTrayWnd") {
                    list.Add(hWnd);
                }
            }
            return true;
        }, IntPtr.Zero);
        return list;
    }

    public static void HideAll(List<IntPtr> trays) {
        uint flags = SWP_NOSIZE | SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_HIDEWINDOW;
        foreach (var h in trays) {
            ShowWindow(h, 0);
            SetWindowPos(h, IntPtr.Zero, 0, 0, 0, 0, flags);
            EnableWindow(h, false);
        }
    }

    public static void ShowAll(List<IntPtr> trays) {
        // Re-assert HWND_TOPMOST (-1) when restoring trays so auto-hide hover triggers never stay demoted behind normal windows.
        IntPtr HWND_TOPMOST = new IntPtr(-1);
        uint flags = SWP_NOSIZE | SWP_NOMOVE | SWP_NOACTIVATE | SWP_SHOWWINDOW;
        foreach (var h in trays) {
            EnableWindow(h, true);
            ShowWindow(h, 5);
            SetWindowPos(h, HWND_TOPMOST, 0, 0, 0, 0, flags);
        }
    }
}
"@ -ErrorAction SilentlyContinue

function Emit-Status([string]$act, $trays) {
    $visibleCount = 0
    foreach ($h in $trays) {
        if ([BrutTaskbarWin32]::IsWindowVisible($h)) { $visibleCount++ }
    }
    [pscustomobject]@{
        ok = $true
        action = $act
        count = $trays.Count
        visibleCount = $visibleCount
        visible = ($visibleCount -gt 0)
    } | ConvertTo-Json -Compress
}

if ($Action -eq "keepHidden") {
    $delay = [Math]::Max(400, [Math]::Min(5000, $PollMs))
    $trays = [BrutTaskbarWin32]::GetAllTrayWindows()
    [BrutTaskbarWin32]::HideAll($trays)
    Emit-Status "keepHidden" $trays
    [Console]::Out.Flush()
    while ($true) {
        Start-Sleep -Milliseconds $delay
        $trays = [BrutTaskbarWin32]::GetAllTrayWindows()
        $rehid = $false
        foreach ($h in $trays) {
            if ([BrutTaskbarWin32]::IsWindowVisible($h)) {
                $rehid = $true
                break
            }
        }
        if ($rehid) {
            [BrutTaskbarWin32]::HideAll($trays)
        }
    }
    exit 0
}

$trays = [BrutTaskbarWin32]::GetAllTrayWindows()
if ($Action -eq "hide") {
    [BrutTaskbarWin32]::HideAll($trays)
} elseif ($Action -eq "show") {
    [BrutTaskbarWin32]::ShowAll($trays)
}

Emit-Status $Action $trays
