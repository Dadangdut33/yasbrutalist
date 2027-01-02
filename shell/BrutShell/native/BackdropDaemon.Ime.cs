using System;
using System.IO;
using System.Text;
using System.Runtime.InteropServices;

// Opt-in CJK IME language and conversion-mode watcher/switcher (active only when
// a KeyboardInput widget requests watching).
public static partial class YbBackdropDaemon {
    [StructLayout(LayoutKind.Sequential)]
    public struct GUITHREADINFO {
        public int cbSize;
        public int flags;
        public IntPtr hwndActive, hwndFocus, hwndCapture, hwndMenuOwner, hwndMoveSize, hwndCaret;
        public RECT rcCaret;
    }

    [DllImport("user32.dll")]
    private static extern bool IsWindow(IntPtr hwnd);

    [DllImport("user32.dll")]
    private static extern bool GetGUIThreadInfo(uint idThread, ref GUITHREADINFO lpgui);

    [DllImport("user32.dll")]
    private static extern IntPtr GetKeyboardLayout(uint idThread);

    [DllImport("imm32.dll")]
    private static extern IntPtr ImmGetDefaultIMEWnd(IntPtr hwnd);

    private static bool watchIme = false;
    private static IntPtr lastImeTarget = IntPtr.Zero;

    private static bool IsShellProcess(IntPtr hwnd) {
        if (hwnd == IntPtr.Zero) return true;
        var titleBuf = new StringBuilder(256);
        GetWindowTextW(hwnd, titleBuf, titleBuf.Capacity);
        if (IsShellOverlay(titleBuf.ToString())) return true;
        uint pid = 0;
        GetWindowThreadProcessId(hwnd, out pid);
        if (pid == 0) return true;
        string exe = ResolveExePath(pid);
        string stem = string.IsNullOrEmpty(exe) ? "" : Path.GetFileNameWithoutExtension(exe).ToLowerInvariant();
        return stem == "yasb" || stem == "shellexperiencehost" || stem == "textinputhost"
            || stem == "searchhost" || stem == "startmenuexperiencehost" || stem == "lockapp";
    }

    private static IntPtr ResolveImeTarget(IntPtr explicitTarget) {
        if (explicitTarget != IntPtr.Zero && IsWindow(explicitTarget) && !IsShellProcess(explicitTarget)) return explicitTarget;
        IntPtr fg = GetForegroundWindow();
        if (fg != IntPtr.Zero && !IsShellProcess(fg)) {
            lastImeTarget = fg;
            return fg;
        }
        if (lastImeTarget != IntPtr.Zero && IsWindow(lastImeTarget)) return lastImeTarget;
        return fg;
    }

    private static IntPtr ResolveImeFocusWindow(IntPtr target, out uint tid) {
        uint pid = 0;
        tid = GetWindowThreadProcessId(target, out pid);
        IntPtr focusHwnd = target;
        // UWP / WinUI apps run inside ApplicationFrameHost; resolve the hosted child window
        // so GetKeyboardLayout reads the real app thread instead of a stale frame host thread.
        if (pid != 0) {
            string exe = ResolveExePath(pid);
            string stem = string.IsNullOrEmpty(exe) ? "" : Path.GetFileNameWithoutExtension(exe);
            if (stem.Equals("ApplicationFrameHost", StringComparison.OrdinalIgnoreCase)) {
                IntPtr childHwnd = IntPtr.Zero;
                uint childTid = 0;
                EnumChildWindows(target, delegate(IntPtr ch, IntPtr unused) {
                    uint cp = 0;
                    uint ct = GetWindowThreadProcessId(ch, out cp);
                    if (cp != 0 && cp != pid && ct != 0) {
                        childHwnd = ch;
                        childTid = ct;
                        return false;
                    }
                    return true;
                }, IntPtr.Zero);
                if (childHwnd != IntPtr.Zero && childTid != 0) {
                    focusHwnd = childHwnd;
                    tid = childTid;
                }
            }
        }
        var gti = new GUITHREADINFO { cbSize = Marshal.SizeOf(typeof(GUITHREADINFO)) };
        if (tid != 0 && GetGUIThreadInfo(tid, ref gti) && gti.hwndFocus != IntPtr.Zero) {
            focusHwnd = gti.hwndFocus;
            uint fpid = 0;
            uint ftid = GetWindowThreadProcessId(focusHwnd, out fpid);
            if (ftid != 0) tid = ftid;
        }
        return focusHwnd;
    }

    private static string QueryImeJson(IntPtr explicitTarget) {
        try {
            IntPtr target = ResolveImeTarget(explicitTarget);
            if (target == IntPtr.Zero) {
                return "{\"type\":\"ime\",\"langId\":0,\"primary\":0,\"supported\":false,\"open\":false,\"conv\":0,\"hwnd\":0}";
            }
            uint tid = 0;
            IntPtr focusHwnd = ResolveImeFocusWindow(target, out tid);
            IntPtr hkl = GetKeyboardLayout(tid);
            int langId = (int)((long)hkl & 0xFFFF);
            int primary = langId & 0x3FF;
            bool supported = (primary == 0x11 || primary == 0x04 || primary == 0x12);
            bool isOpen = false;
            int conv = 0;
            if (supported) {
                IntPtr imeWnd = ImmGetDefaultIMEWnd(focusHwnd);
                if (imeWnd == IntPtr.Zero) imeWnd = ImmGetDefaultIMEWnd(target);
                if (imeWnd != IntPtr.Zero) {
                    UIntPtr openRes, convRes;
                    if (SendMessageTimeoutW(imeWnd, 0x0283, (UIntPtr)0x0005, IntPtr.Zero, 2, 180, out openRes) != IntPtr.Zero)
                        isOpen = openRes != UIntPtr.Zero;
                    if (SendMessageTimeoutW(imeWnd, 0x0283, (UIntPtr)0x0001, IntPtr.Zero, 2, 180, out convRes) != IntPtr.Zero)
                        conv = (int)(ulong)convRes;
                }
            }
            return "{\"type\":\"ime\",\"langId\":" + langId + ",\"primary\":" + primary
                + ",\"supported\":" + (supported ? "true" : "false")
                + ",\"open\":" + (isOpen ? "true" : "false")
                + ",\"conv\":" + conv + ",\"hwnd\":" + ((long)target) + "}";
        } catch {
            return "{\"type\":\"ime\",\"langId\":0,\"primary\":0,\"supported\":false,\"open\":false,\"conv\":0,\"hwnd\":0}";
        }
    }

    private static string SetImeModeJson(IntPtr explicitTarget, bool open, int conv) {
        try {
            IntPtr target = ResolveImeTarget(explicitTarget);
            if (target != IntPtr.Zero) {
                uint tid = 0;
                IntPtr focusHwnd = ResolveImeFocusWindow(target, out tid);
                IntPtr imeWnd = ImmGetDefaultIMEWnd(focusHwnd);
                if (imeWnd == IntPtr.Zero) imeWnd = ImmGetDefaultIMEWnd(target);
                if (imeWnd != IntPtr.Zero) {
                    UIntPtr tmp;
                    SendMessageTimeoutW(imeWnd, 0x0283, (UIntPtr)0x0006, (IntPtr)(open ? 1 : 0), 2, 220, out tmp);
                    if (conv >= 0) {
                        SendMessageTimeoutW(imeWnd, 0x0283, (UIntPtr)0x0002, (IntPtr)conv, 2, 220, out tmp);
                    }
                }
            }
        } catch {}
        return QueryImeJson(explicitTarget);
    }
}
