param(
    [Parameter(Mandatory = $true)][string]$Title,
    [ValidateSet('none', 'blur', 'acrylic', 'mica', 'mica_alt')][string]$Mode = 'none',
    [int]$Dark = 0,
    [int]$Alpha = -1,
    [switch]$Square
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class YbDwmBackdrop {
    [StructLayout(LayoutKind.Sequential)]
    public struct MARGINS { public int cxLeftWidth, cxRightWidth, cyTopHeight, cyBottomHeight; }

    [StructLayout(LayoutKind.Sequential)]
    public struct AccentPolicy {
        public int AccentState;
        public int AccentFlags;
        public uint GradientColor;
        public int AnimationId;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct WindowCompositionAttributeData {
        public int Attribute;
        public IntPtr Data;
        public int SizeOfData;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr FindWindowW(string lpClassName, string lpWindowName);

    [DllImport("user32.dll")]
    public static extern int SetWindowCompositionAttribute(IntPtr hwnd, ref WindowCompositionAttributeData data);

    [DllImport("user32.dll", EntryPoint = "GetWindowLongW")]
    public static extern int GetWindowLong(IntPtr hwnd, int index);

    [DllImport("dwmapi.dll")]
    public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int val, int size);

    [DllImport("dwmapi.dll")]
    public static extern int DwmExtendFrameIntoClientArea(IntPtr hwnd, ref MARGINS margins);

    private static bool SetAccent(IntPtr hwnd, int state, int flags, uint abgr) {
        var accent = new AccentPolicy {
            AccentState = state,
            AccentFlags = flags,
            GradientColor = abgr,
            AnimationId = 0
        };
        int size = Marshal.SizeOf(accent);
        IntPtr ptr = Marshal.AllocHGlobal(size);
        try {
            Marshal.StructureToPtr(accent, ptr, false);
            var data = new WindowCompositionAttributeData {
                Attribute = 19, // WCA_ACCENT_POLICY
                Data = ptr,
                SizeOfData = size
            };
            return SetWindowCompositionAttribute(hwnd, ref data) != 0;
        } finally {
            Marshal.FreeHGlobal(ptr);
        }
    }

    public static bool Apply(string title, string mode, int dark, int alphaOverride, bool squareCorners) {
        IntPtr hwnd = FindWindowW(null, title);
        if (hwnd == IntPtr.Zero) return false;

        int d = dark != 0 ? 1 : 0;
        DwmSetWindowAttribute(hwnd, 20, ref d, 4); // DWMWA_USE_IMMERSIVE_DARK_MODE

        const int GWL_STYLE = -16;
        const int WS_CAPTION = 0x00C00000;
        bool isFrameless = (GetWindowLong(hwnd, GWL_STYLE) & WS_CAPTION) == 0;

        if (mode == "none") {
            SetAccent(hwnd, 0, 0, 0); // ACCENT_DISABLED
            int noneType = 1; // DWMSBT_NONE
            DwmSetWindowAttribute(hwnd, 38, ref noneType, 4);
            if (!isFrameless) {
                MARGINS zero = new MARGINS { cxLeftWidth = 0, cxRightWidth = 0, cyTopHeight = 0, cyBottomHeight = 0 };
                DwmExtendFrameIntoClientArea(hwnd, ref zero);
            }
            return true;
        }

        // Compute ABGR tint color (0xAABBGGRR) for ACCENT_ENABLE_ACRYLICBLURBEHIND (4).
        // NOTE: On Windows 11 24H2/26H2, NEVER call DwmExtendFrameIntoClientArea(-1) or
        // ACCENT_ENABLE_BLURBEHIND (3) on frameless transparent Qt windows — they turn solid black on redraw/re-show.
        // ACCENT_ENABLE_ACRYLICBLURBEHIND (4) with non-zero alpha renders real frosted blur cleanly every time.
        uint r = dark != 0 ? 20u : 244u;
        uint g = dark != 0 ? 20u : 241u;
        uint b = dark != 0 ? 26u : 234u;
        if (mode == "blur") {
            r = dark != 0 ? 18u : 248u;
            g = dark != 0 ? 18u : 246u;
            b = dark != 0 ? 22u : 242u;
        } else if (mode == "mica_alt") {
            r = dark != 0 ? 30u : 235u;
            g = dark != 0 ? 26u : 231u;
            b = dark != 0 ? 38u : 242u;
        } else if (mode == "mica") {
            r = dark != 0 ? 24u : 242u;
            g = dark != 0 ? 24u : 239u;
            b = dark != 0 ? 30u : 236u;
        }

        uint defaultAlpha = (mode == "blur") ? 28u
            : (mode == "acrylic") ? (dark != 0 ? 115u : 92u)
            : (mode == "mica_alt") ? (dark != 0 ? 165u : 145u)
            : (dark != 0 ? 140u : 120u);
        uint alpha = alphaOverride >= 0 ? (uint)Math.Max(20, Math.Min(230, alphaOverride)) : defaultAlpha;
        uint abgr = (alpha << 24) | (b << 16) | (g << 8) | r;

        if (isFrameless) {
            int cornerPref = squareCorners ? 1 : 2; // DWMWCP_DONOTROUND when connected flush
            DwmSetWindowAttribute(hwnd, 33, ref cornerPref, 4);
            int noneType = 1;
            DwmSetWindowAttribute(hwnd, 38, ref noneType, 4);
            return SetAccent(hwnd, 4, 2, abgr); // ACCENT_ENABLE_ACRYLICBLURBEHIND
        }

        // Standard framed window (e.g. non-frameless dialogs)
        MARGINS full = new MARGINS { cxLeftWidth = -1, cxRightWidth = -1, cyTopHeight = -1, cyBottomHeight = -1 };
        DwmExtendFrameIntoClientArea(hwnd, ref full);
        int corner = 2; // DWMWCP_ROUND
        DwmSetWindowAttribute(hwnd, 33, ref corner, 4);
        if (mode == "blur" || mode == "acrylic") {
            int noneType = 1;
            DwmSetWindowAttribute(hwnd, 38, ref noneType, 4);
            return SetAccent(hwnd, 4, 2, abgr);
        }
        SetAccent(hwnd, 0, 0, 0);
        int backdropType = (mode == "mica_alt") ? 4 : 2;
        int hr = DwmSetWindowAttribute(hwnd, 38, ref backdropType, 4);
        if (hr != 0) return SetAccent(hwnd, 4, 2, abgr);
        return true;
    }
}
"@

$applied = $false
try {
    $applied = [YbDwmBackdrop]::Apply($Title, $Mode, $Dark, $Alpha, $Square.IsPresent)
} catch {}

ConvertTo-Json -Compress -InputObject @{
    ok      = $true
    applied = [bool]$applied
    mode    = $Mode
}
