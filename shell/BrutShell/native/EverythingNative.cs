using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;

public static class EverythingDiag {
    [StructLayout(LayoutKind.Sequential)] public struct COPYDATASTRUCT { public IntPtr dwData; public int cbData; public IntPtr lpData; }
    [StructLayout(LayoutKind.Sequential)] public struct WNDCLASSEX {
        public uint cbSize, style; public WndProc lpfnWndProc; public int cbClsExtra, cbWndExtra;
        public IntPtr hInstance, hIcon, hCursor, hbrBackground;
        [MarshalAs(UnmanagedType.LPWStr)] public string lpszMenuName;
        [MarshalAs(UnmanagedType.LPWStr)] public string lpszClassName;
        public IntPtr hIconSm;
    }
    public delegate IntPtr WndProc(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);
    [StructLayout(LayoutKind.Sequential)] public struct MSG { public IntPtr hwnd; public uint message; public IntPtr wParam, lParam; public uint time; public int x, y; }

    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindowW(string cls, string title);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr SendMessageTimeoutW(IntPtr handle, uint msg, UIntPtr w, IntPtr l, uint flags, uint timeout, out UIntPtr result);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr SendMessageW(IntPtr h, uint msg, IntPtr w, ref COPYDATASTRUCT cds);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern ushort RegisterClassExW(ref WNDCLASSEX wc);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr CreateWindowExW(uint ex, string cls, string name, uint st, int x, int y, int w, int h, IntPtr p, IntPtr m, IntPtr i, IntPtr lp);
    [DllImport("user32.dll")] public static extern bool DestroyWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr DefWindowProcW(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern bool PeekMessageW(out MSG msg, IntPtr h, uint min, uint max, uint rm);
    [DllImport("user32.dll")] public static extern IntPtr DispatchMessageW(ref MSG msg);

    private static List<string> _samples = new List<string>();
    private static int _total = 0;
    private static bool _gotReply = false;
    private static WndProc _proc;

    private static string ReadW(byte[] b, int off) {
        if (off < 0 || off >= b.Length) return "";
        int e = off;
        while (e + 1 < b.Length && (b[e] != 0 || b[e + 1] != 0)) e += 2;
        return Encoding.Unicode.GetString(b, off, e - off);
    }

    private static IntPtr Proc(IntPtr hwnd, uint msg, IntPtr wp, IntPtr lp) {
        if (msg == 0x004A) {
            var cds = (COPYDATASTRUCT)Marshal.PtrToStructure(lp, typeof(COPYDATASTRUCT));
            if (cds.dwData == (IntPtr)1 && cds.cbData >= 28) {
                byte[] buf = new byte[cds.cbData];
                Marshal.Copy(cds.lpData, buf, 0, cds.cbData);
                _total = BitConverter.ToInt32(buf, 8);
                int numItems = BitConverter.ToInt32(buf, 20);
                for (int i = 0; i < Math.Min(numItems, 5); ++i) {
                    int off = 28 + i * 12;
                    if (off + 12 > buf.Length) break;
                    string fn = ReadW(buf, BitConverter.ToInt32(buf, off + 4));
                    string pt = ReadW(buf, BitConverter.ToInt32(buf, off + 8));
                    _samples.Add(string.IsNullOrEmpty(pt) ? fn : (pt.TrimEnd('\\') + "\\" + fn));
                }
                _gotReply = true;
                return (IntPtr)1;
            }
        }
        return DefWindowProcW(hwnd, msg, wp, lp);
    }

    public static bool ProbeWindow(string cls, out string version, out bool dbLoaded, out bool responded) {
        version = ""; dbLoaded = false; responded = false;
        IntPtr hwnd = FindWindowW(cls, null);
        if (hwnd == IntPtr.Zero) return false;
        UIntPtr maj, min, rev, bld, loaded;
        IntPtr ok = SendMessageTimeoutW(hwnd, 0x400, (UIntPtr)0, IntPtr.Zero, 2, 700, out maj);
        if (ok == IntPtr.Zero || maj.ToUInt64() == 0) return true; // window exists but unresponsive
        responded = true;
        SendMessageTimeoutW(hwnd, 0x400, (UIntPtr)1, IntPtr.Zero, 2, 500, out min);
        SendMessageTimeoutW(hwnd, 0x400, (UIntPtr)2, IntPtr.Zero, 2, 500, out rev);
        SendMessageTimeoutW(hwnd, 0x400, (UIntPtr)3, IntPtr.Zero, 2, 500, out bld);
        SendMessageTimeoutW(hwnd, 0x400, (UIntPtr)401, IntPtr.Zero, 2, 500, out loaded);
        version = maj + "." + min + "." + rev + "." + bld;
        dbLoaded = loaded.ToUInt64() != 0;
        return true;
    }

    public static bool TestQuery(string cls, string query, out int totalHits, out long ms, out string[] sample) {
        totalHits = 0; ms = 0; sample = new string[0];
        IntPtr ev = FindWindowW(cls, null);
        if (ev == IntPtr.Zero) return false;
        _proc = new WndProc(Proc);
        string wcName = "YbEvDiag_" + Guid.NewGuid().ToString("N");
        var wc = new WNDCLASSEX { cbSize = (uint)Marshal.SizeOf(typeof(WNDCLASSEX)), lpfnWndProc = _proc, lpszClassName = wcName };
        RegisterClassExW(ref wc);
        IntPtr me = CreateWindowExW(0, wcName, "", 0, 0, 0, 0, 0, (IntPtr)(-3), IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
        if (me == IntPtr.Zero) return false;
        int flags = (query.Contains("\\") || query.Contains(" ")) ? 4 : 0; // MATCHPATH
        byte[] qb = Encoding.Unicode.GetBytes(query + "\0");
        byte[] pay = new byte[20 + qb.Length];
        BitConverter.GetBytes((int)me.ToInt64()).CopyTo(pay, 0);
        BitConverter.GetBytes(1).CopyTo(pay, 4);
        BitConverter.GetBytes(flags).CopyTo(pay, 8);
        BitConverter.GetBytes(0).CopyTo(pay, 12);
        BitConverter.GetBytes(5).CopyTo(pay, 16);
        Buffer.BlockCopy(qb, 0, pay, 20, qb.Length);
        IntPtr ptr = Marshal.AllocHGlobal(pay.Length);
        var sw = Stopwatch.StartNew();
        try {
            Marshal.Copy(pay, 0, ptr, pay.Length);
            var cds = new COPYDATASTRUCT { dwData = (IntPtr)2, cbData = pay.Length, lpData = ptr };
            _samples.Clear(); _total = 0; _gotReply = false;
            SendMessageW(ev, 0x004A, me, ref cds);
            MSG m;
            while (!_gotReply && sw.ElapsedMilliseconds < 1200) {
                while (PeekMessageW(out m, me, 0, 0, 1)) DispatchMessageW(ref m);
                System.Threading.Thread.Sleep(2);
            }
        } finally {
            Marshal.FreeHGlobal(ptr);
            DestroyWindow(me);
        }
        ms = sw.ElapsedMilliseconds;
        totalHits = _total;
        sample = _samples.ToArray();
        return _gotReply;
    }
}
