using System;
using System.Text;
using System.Threading;
using System.Diagnostics;
using System.Runtime.InteropServices;

// Native Everything 1.4 & 1.5a IPC (WM_COPYDATA) — event-driven on search commands only.
public static partial class YbBackdropDaemon {
    [StructLayout(LayoutKind.Sequential)]
    private struct COPYDATASTRUCT { public IntPtr dwData; public int cbData; public IntPtr lpData; }

    [StructLayout(LayoutKind.Sequential)]
    private struct EV_WNDCLASSEX {
        public uint cbSize, style; public EvWndProc lpfnWndProc; public int cbClsExtra, cbWndExtra;
        public IntPtr hInstance, hIcon, hCursor, hbrBackground;
        [MarshalAs(UnmanagedType.LPWStr)] public string lpszMenuName;
        [MarshalAs(UnmanagedType.LPWStr)] public string lpszClassName;
        public IntPtr hIconSm;
    }

    private delegate IntPtr EvWndProc(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    private struct EV_MSG { public IntPtr hwnd; public uint message; public IntPtr wParam, lParam; public uint time; public int x, y; }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr SendMessageW(IntPtr h, uint msg, IntPtr w, ref COPYDATASTRUCT cds);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern ushort RegisterClassExW(ref EV_WNDCLASSEX wc);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr CreateWindowExW(uint ex, string cls, string name, uint st, int x, int y, int w, int h, IntPtr p, IntPtr m, IntPtr i, IntPtr lp);
    [DllImport("user32.dll")] private static extern bool DestroyWindow(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr DefWindowProcW(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern bool PeekMessageW(out EV_MSG msg, IntPtr h, uint min, uint max, uint rm);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr DispatchMessageW(ref EV_MSG msg);

    private static IntPtr _evHwnd = IntPtr.Zero;
    private static EvWndProc _evProc;
    private static string _evItemsJson = "[]";
    private static int _evTotal = 0;
    private static int _evMaxWant = 40;
    private static bool _evGotReply = false;

    private static string ReadNullUtf16(byte[] b, int off) {
        if (off < 0 || off >= b.Length) return "";
        int e = off;
        while (e + 1 < b.Length && (b[e] != 0 || b[e + 1] != 0)) e += 2;
        return Encoding.Unicode.GetString(b, off, e - off);
    }

    private static IntPtr EvReplyProc(IntPtr hwnd, uint msg, IntPtr wp, IntPtr lp) {
        if (msg == 0x004A) { // WM_COPYDATA
            var cds = (COPYDATASTRUCT)Marshal.PtrToStructure(lp, typeof(COPYDATASTRUCT));
            if (cds.dwData == (IntPtr)1 && cds.cbData >= 28) {
                byte[] buf = new byte[cds.cbData];
                Marshal.Copy(cds.lpData, buf, 0, cds.cbData);
                _evTotal = BitConverter.ToInt32(buf, 8);
                int numItems = BitConverter.ToInt32(buf, 20);
                var sb = new StringBuilder("[");
                int written = 0;
                for (int i = 0; i < numItems && written < _evMaxWant; ++i) {
                    int off = 28 + i * 12;
                    if (off + 12 > buf.Length) break;
                    int fl = BitConverter.ToInt32(buf, off);
                    string fn = ReadNullUtf16(buf, BitConverter.ToInt32(buf, off + 4));
                    string pt = ReadNullUtf16(buf, BitConverter.ToInt32(buf, off + 8));
                    if (string.IsNullOrEmpty(fn)) continue;
                    if (!string.IsNullOrEmpty(pt) && pt.IndexOf("$Recycle.Bin", StringComparison.OrdinalIgnoreCase) >= 0) continue;
                    string full = string.IsNullOrEmpty(pt) ? fn : (pt.TrimEnd('\\') + "\\" + fn);
                    if (written > 0) sb.Append(",");
                    sb.Append("{\"name\":\"").Append(JsonEsc(fn))
                      .Append("\",\"dir\":\"").Append(JsonEsc(pt))
                      .Append("\",\"path\":\"").Append(JsonEsc(full))
                      .Append("\",\"isDir\":").Append(((fl & 1) != 0) ? "true" : "false").Append("}");
                    written++;
                }
                sb.Append("]");
                _evItemsJson = sb.ToString();
                _evGotReply = true;
                return (IntPtr)1;
            }
        }
        return DefWindowProcW(hwnd, msg, wp, lp);
    }

    private static void EnsureEvWindow() {
        if (_evHwnd != IntPtr.Zero) return;
        _evProc = new EvWndProc(EvReplyProc);
        string cls = "YbEvIpc_" + Process.GetCurrentProcess().Id;
        var wc = new EV_WNDCLASSEX { cbSize = (uint)Marshal.SizeOf(typeof(EV_WNDCLASSEX)), lpfnWndProc = _evProc, lpszClassName = cls };
        RegisterClassExW(ref wc);
        _evHwnd = CreateWindowExW(0, cls, "", 0, 0, 0, 0, 0, (IntPtr)(-3), IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
    }

    public static string EverythingSearchJson(string seq, string query, int maxResults) {
        IntPtr ev = FindWindowW("EVERYTHING_TASKBAR_NOTIFICATION", null);
        string inst = "1.4";
        if (ev == IntPtr.Zero) {
            ev = FindWindowW("EVERYTHING_TASKBAR_NOTIFICATION_(1.5a)", null);
            inst = "1.5a";
        }
        if (ev == IntPtr.Zero) {
            return "{\"action\":\"everythingSearch\",\"seq\":\"" + JsonEsc(seq) + "\",\"connected\":false,\"state\":\"offline\",\"instance\":\"\",\"version\":\"\",\"dbLoaded\":false,\"total\":0,\"ms\":0,\"items\":[]}";
        }
        UIntPtr maj, min, rev, bld, loaded;
        IntPtr okVer = SendMessageTimeoutW(ev, 0x400, (UIntPtr)0, IntPtr.Zero, 2, 400, out maj);
        if (okVer == IntPtr.Zero || maj.ToUInt64() == 0) {
            return "{\"action\":\"everythingSearch\",\"seq\":\"" + JsonEsc(seq) + "\",\"connected\":false,\"state\":\"unresponsive\",\"instance\":\"" + inst + "\",\"version\":\"\",\"dbLoaded\":false,\"total\":0,\"ms\":0,\"items\":[]}";
        }
        SendMessageTimeoutW(ev, 0x400, (UIntPtr)1, IntPtr.Zero, 2, 300, out min);
        SendMessageTimeoutW(ev, 0x400, (UIntPtr)2, IntPtr.Zero, 2, 300, out rev);
        SendMessageTimeoutW(ev, 0x400, (UIntPtr)3, IntPtr.Zero, 2, 300, out bld);
        SendMessageTimeoutW(ev, 0x400, (UIntPtr)401, IntPtr.Zero, 2, 300, out loaded);
        string ver = maj + "." + min + "." + rev + "." + bld;
        bool dbLoaded = loaded.ToUInt64() != 0;
        string state = inst == "1.5a" ? "connected_15a" : "connected";

        string cleanQ = (query ?? "").Trim();
        if (string.IsNullOrEmpty(cleanQ)) {
            return "{\"action\":\"everythingSearch\",\"seq\":\"" + JsonEsc(seq) + "\",\"connected\":true,\"state\":\"" + state + "\",\"instance\":\"" + inst + "\",\"version\":\"" + ver + "\",\"dbLoaded\":" + (dbLoaded ? "true" : "false") + ",\"total\":0,\"ms\":0,\"items\":[]}";
        }

        EnsureEvWindow();
        if (_evHwnd == IntPtr.Zero) {
            return "{\"action\":\"everythingSearch\",\"seq\":\"" + JsonEsc(seq) + "\",\"connected\":true,\"state\":\"" + state + "\",\"instance\":\"" + inst + "\",\"version\":\"" + ver + "\",\"dbLoaded\":" + (dbLoaded ? "true" : "false") + ",\"total\":0,\"ms\":0,\"items\":[]}";
        }
        _evMaxWant = Math.Max(1, Math.Min(80, maxResults > 0 ? maxResults : 40));
        int askCount = Math.Min(120, _evMaxWant + 25); // extra headroom to filter $Recycle.Bin cleanly
        int flags = (cleanQ.Contains("\\") || cleanQ.Contains(" ")) ? 4 : 0; // EVERYTHING_IPC_MATCHPATH
        byte[] qb = Encoding.Unicode.GetBytes(cleanQ + "\0");
        byte[] pay = new byte[20 + qb.Length];
        BitConverter.GetBytes((int)_evHwnd.ToInt64()).CopyTo(pay, 0);
        BitConverter.GetBytes(1).CopyTo(pay, 4);
        BitConverter.GetBytes(flags).CopyTo(pay, 8);
        BitConverter.GetBytes(0).CopyTo(pay, 12);
        BitConverter.GetBytes(askCount).CopyTo(pay, 16);
        Buffer.BlockCopy(qb, 0, pay, 20, qb.Length);
        IntPtr ptr = Marshal.AllocHGlobal(pay.Length);
        var sw = Stopwatch.StartNew();
        try {
            Marshal.Copy(pay, 0, ptr, pay.Length);
            var cds = new COPYDATASTRUCT { dwData = (IntPtr)2, cbData = pay.Length, lpData = ptr };
            _evItemsJson = "[]"; _evTotal = 0; _evGotReply = false;
            SendMessageW(ev, 0x004A, _evHwnd, ref cds);
            EV_MSG m;
            while (!_evGotReply && sw.ElapsedMilliseconds < 900) {
                while (PeekMessageW(out m, _evHwnd, 0, 0, 1)) DispatchMessageW(ref m);
                if (!_evGotReply) Thread.Sleep(2);
            }
        } finally {
            Marshal.FreeHGlobal(ptr);
        }
        return "{\"action\":\"everythingSearch\",\"seq\":\"" + JsonEsc(seq) + "\",\"connected\":true,\"state\":\"" + state + "\",\"instance\":\"" + inst + "\",\"version\":\"" + ver + "\",\"dbLoaded\":" + (dbLoaded ? "true" : "false") + ",\"total\":" + _evTotal + ",\"ms\":" + sw.ElapsedMilliseconds + ",\"items\":" + _evItemsJson + "}";
    }
}
