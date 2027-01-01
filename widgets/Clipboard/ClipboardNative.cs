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
