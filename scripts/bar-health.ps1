# Inspect YASB 3's own top-level bar windows, including decorative frame edges.
# Process.Responding can report true when a background app has no main window.
if (-not ('Yasbrutalist.BarProbe' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;

namespace Yasbrutalist {
    public class BarProbe {
        delegate bool Callback(IntPtr window, IntPtr data);
        [DllImport("user32.dll")] static extern bool EnumWindows(Callback callback, IntPtr data);
        [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr window, out uint pid);
        [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr window);
        [DllImport("user32.dll", CharSet=CharSet.Unicode)]
        static extern int GetWindowText(IntPtr window, StringBuilder text, int size);
        [DllImport("user32.dll")] static extern IntPtr SendMessageTimeout(
            IntPtr window, uint message, IntPtr w, IntPtr l, uint flags, uint timeout, out IntPtr result);

        public int Total { get; private set; }
        public int Visible { get; private set; }
        public bool Responding { get; private set; }

        public BarProbe(int processId) {
            IntPtr first = IntPtr.Zero;
            EnumWindows(delegate(IntPtr window, IntPtr data) {
                uint pid;
                GetWindowThreadProcessId(window, out pid);
                if (pid == processId) {
                    var title = new StringBuilder(64);
                    GetWindowText(window, title, title.Capacity);
                    if (title.ToString() == "YasbBar") {
                        if (Total == 0) first = window;
                        Total++;
                        if (IsWindowVisible(window)) Visible++;
                    }
                }
                return true;
            }, IntPtr.Zero);
            // WM_NULL probes the shared Qt UI thread without changing bar state.
            IntPtr result;
            Responding = Total > 0 && SendMessageTimeout(first, 0, IntPtr.Zero, IntPtr.Zero,
                2, 500, out result) != IntPtr.Zero;
        }
    }
}
'@
}
function Get-YasbSessionProcess {
    $sessionId = (Get-Process -Id $PID).SessionId
    Get-Process -Name yasb -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sessionId }
}
