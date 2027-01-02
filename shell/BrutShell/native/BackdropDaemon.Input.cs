using System;
using System.IO;
using System.Text;
using System.Threading;
using System.Diagnostics;
using System.Collections.Generic;
using System.Runtime.InteropServices;

// Fast Clipboard+ Unicode copy/paste, lock-key SendInput toggling, and preloaded
// in-memory UI audio playback — event-driven on command only.
public static partial class YbBackdropDaemon {
    [DllImport("winmm.dll", CharSet = CharSet.Unicode)]
    public static extern bool PlaySoundW(string pszSound, IntPtr hmod, uint fdwSound);

    [DllImport("winmm.dll", EntryPoint = "PlaySoundW")]
    public static extern bool PlaySoundMem(IntPtr pszSound, IntPtr hmod, uint fdwSound);

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetWindowTextW(IntPtr hwnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll")]
    public static extern uint GetClipboardSequenceNumber();

    [DllImport("user32.dll")]
    static extern bool OpenClipboard(IntPtr hWndNewOwner);

    [DllImport("user32.dll")]
    static extern bool CloseClipboard();

    [DllImport("user32.dll")]
    static extern bool EmptyClipboard();

    [DllImport("user32.dll")]
    static extern IntPtr SetClipboardData(uint uFormat, IntPtr hMem);

    [DllImport("kernel32.dll")]
    static extern IntPtr GlobalAlloc(uint uFlags, UIntPtr dwBytes);

    [DllImport("kernel32.dll")]
    static extern IntPtr GlobalLock(IntPtr hMem);

    [DllImport("kernel32.dll")]
    static extern bool GlobalUnlock(IntPtr hMem);

    [DllImport("kernel32.dll")]
    static extern IntPtr GlobalFree(IntPtr hMem);

    [DllImport("user32.dll")]
    static extern short GetAsyncKeyState(int key);

    [DllImport("user32.dll")]
    static extern uint SendInput(uint count, INPUT[] input, int size);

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

    static void ToggleLockKey(int vk) {
        if (vk == 0x14 || vk == 0x90 || vk == 0x91 || vk == 0x2D) {
            var keys = new[] { Key((ushort)vk, false), Key((ushort)vk, true) };
            SendInput(2, keys, Marshal.SizeOf(typeof(INPUT)));
        }
    }

    static bool SetClipboardUnicode(string text, out uint seq) {
        seq = GetClipboardSequenceNumber();
        bool opened = false;
        for (int i = 0; i < 8; i++) {
            if (OpenClipboard(IntPtr.Zero)) { opened = true; break; }
            Thread.Sleep(8);
        }
        if (!opened) return false;
        try {
            if (!EmptyClipboard()) return false;
            char[] chars = (text ?? "").ToCharArray();
            int byteCount = (chars.Length + 1) * 2;
            IntPtr hMem = GlobalAlloc(0x0002u, (UIntPtr)byteCount); // GMEM_MOVEABLE
            if (hMem == IntPtr.Zero) return false;
            IntPtr ptr = GlobalLock(hMem);
            if (ptr == IntPtr.Zero) { GlobalFree(hMem); return false; }
            try {
                Marshal.Copy(chars, 0, ptr, chars.Length);
                Marshal.WriteInt16(ptr, chars.Length * 2, 0);
            } finally {
                GlobalUnlock(hMem);
            }
            if (SetClipboardData(13u, hMem) == IntPtr.Zero) { // CF_UNICODETEXT
                GlobalFree(hMem);
                return false;
            }
        } finally {
            CloseClipboard();
        }
        // Closing publishes synthesized formats and can advance the sequence.
        seq = GetClipboardSequenceNumber();
        return true;
    }

    static bool PasteToTarget(long target, uint sequence, int delayMs) {
        if (target <= 0) return false;
        if (delayMs > 0) Thread.Sleep(Math.Min(1500, delayMs));
        var keys = new [] { Key(17, false), Key(86, false), Key(86, true), Key(17, true) };
        var titleBuf = new StringBuilder(64);
        for (int i = 0; i < 40; i++) {
            if (GetClipboardSequenceNumber() != sequence) return false;
            IntPtr fg = GetForegroundWindow();
            long fgId = fg.ToInt64();
            if (fgId == target) {
                if (GetAsyncKeyState(13) >= 0 && GetAsyncKeyState(16) >= 0 && GetAsyncKeyState(17) >= 0 && GetAsyncKeyState(18) >= 0 &&
                    GetAsyncKeyState(91) >= 0 && GetAsyncKeyState(92) >= 0 && GetAsyncKeyState(86) >= 0) {
                    return SendInput(4, keys, Marshal.SizeOf(typeof(INPUT))) == 4;
                }
            } else if (fgId != 0) {
                titleBuf.Length = 0;
                GetWindowTextW(fg, titleBuf, titleBuf.Capacity);
                if (titleBuf.ToString() != "Clipboard+ Workspace" && i >= 6) return false;
            }
            Thread.Sleep(15);
        }
        return false;
    }

    private static readonly Dictionary<string, IntPtr> _wavMem = new Dictionary<string, IntPtr>(StringComparer.OrdinalIgnoreCase);
    private static readonly List<GCHandle> _wavPins = new List<GCHandle>();
    private static long _lastTickMs = 0;

    public static void PreloadSounds(string soundsDir) {
        try {
            if (string.IsNullOrEmpty(soundsDir) || !Directory.Exists(soundsDir)) return;
            foreach (string wav in Directory.GetFiles(soundsDir, "*.wav")) {
                CacheWav(wav);
            }
        } catch {}
    }

    private static IntPtr CacheWav(string path) {
        string norm = Path.GetFullPath(path);
        IntPtr ptr;
        if (_wavMem.TryGetValue(norm, out ptr)) return ptr;
        if (!File.Exists(norm)) return IntPtr.Zero;
        byte[] data = File.ReadAllBytes(norm);
        if (data == null || data.Length < 44) return IntPtr.Zero;
        GCHandle handle = GCHandle.Alloc(data, GCHandleType.Pinned);
        _wavPins.Add(handle);
        ptr = handle.AddrOfPinnedObject();
        _wavMem[norm] = ptr;
        return ptr;
    }

    public static bool PlayWav(string path, bool noStop) {
        if (string.IsNullOrEmpty(path)) return false;
        try {
            long now = (Stopwatch.GetTimestamp() * 1000L) / Stopwatch.Frequency;
            // Tight 55 ms debounce for continuous volume/brightness ticks keeps rapid scrolling snappy
            // and immediate (zero 180 ms SND_NOSTOP lockouts or PowerShell runspace stalls).
            if (noStop && (now - _lastTickMs) < 55) return true;
            IntPtr ptr = CacheWav(path);
            if (ptr == IntPtr.Zero) return false;
            // SND_MEMORY (0x4) | SND_ASYNC (0x1) | SND_NODEFAULT (0x2)
            bool ok = PlaySoundMem(ptr, IntPtr.Zero, 0x00000007u);
            if (ok) _lastTickMs = now;
            return ok;
        } catch {
            return PlaySoundW(path, IntPtr.Zero, 0x00020003u);
        }
    }
}
