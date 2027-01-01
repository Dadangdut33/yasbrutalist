using System;
using System.Runtime.InteropServices;
public static class BrutHwndPid {
    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
}
