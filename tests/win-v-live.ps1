# Interactive Windows integration check. Only sends Win+V to the specified foreground process.
# Observes panel visibility without opening clipboard data.
[CmdletBinding(DefaultParameterSetName='Target')]
param(
    [Parameter(Mandatory,ParameterSetName='Target')][ValidateRange(1,2147483647)][int]$TargetId,
    [Parameter(Mandatory,ParameterSetName='Fixture')][switch]$FullscreenTestWindow
)
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

public static class WinVTest {
    [DllImport("user32.dll")] static extern uint SendInput(uint count, byte[] data, int size);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr w, out int pid);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int key);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr w);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetWindowTextW(IntPtr w, StringBuilder text, int length);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr w, int attr, out int value, int size);
    delegate bool WindowCallback(IntPtr w, IntPtr unused);
    [DllImport("user32.dll")] static extern bool EnumWindows(WindowCallback cb, IntPtr arg);

    static int Owner(IntPtr w) {
        int pid;
        GetWindowThreadProcessId(w, out pid);
        return pid;
    }
    static int Panel(IntPtr w) {
        int cloaked;
        if (!IsWindowVisible(w) || (DwmGetWindowAttribute(w,14,out cloaked,4)==0 && cloaked!=0)) return 0;
        try {
            using (var proc = Process.GetProcessById(Owner(w))) {
                if (proc.ProcessName.Equals("TextInputHost",StringComparison.OrdinalIgnoreCase)) return 2;
                if (!proc.ProcessName.Equals("yasb",StringComparison.OrdinalIgnoreCase)) return 0;
                var title = new StringBuilder(64);
                GetWindowTextW(w,title,64);
                return title.ToString()=="Clipboard+ Workspace" ? 1 : 0;
            }
        } catch (ArgumentException) { return 0; }
    }
    static int Panels() {
        int result = 0;
        EnumWindows(delegate(IntPtr w,IntPtr unused){ result |= Panel(w); return true; },IntPtr.Zero);
        return result;
    }
    static bool Send(bool escape) {
        int size = IntPtr.Size == 8 ? 40 : 28;
        int offset = IntPtr.Size == 8 ? 8 : 4;
        int[] keys = escape ? new int[]{27,27} : new int[]{91,86,86,91};
        var data = new byte[size * keys.Length];
        for(int i=0;i<keys.Length;i++) {
            data[i*size] = 1;
            data[i*size+offset] = (byte)keys[i];
            data[i*size+offset+4] = (byte)((keys[i]==91 ? 1 : 0) | (i>=keys.Length/2 ? 2 : 0));
        }
        return SendInput((uint)keys.Length,data,size)==keys.Length;
    }
    public static int Run(int target) {
        var clock = Stopwatch.StartNew();
        while (true) {
            if (clock.ElapsedMilliseconds > 45000) return 10;
            Thread.Sleep(250);
            if (Owner(GetForegroundWindow()) != target) continue;
            Thread.Sleep(400);
            if (Owner(GetForegroundWindow()) != target) continue;
            if (Panels()!=0) return 11;
            bool held = false;
            foreach(int key in new int[]{16,17,18,91,92,86})
                if ((GetAsyncKeyState(key)&0x8000)!=0) held = true;
            if (held) continue;
            if (Owner(GetForegroundWindow()) == target) break;
        }
        if (!Send(false)) return 13;
        clock.Restart();
        int seen = 0;
        while(clock.ElapsedMilliseconds < 2800) {
            seen |= Panels();
            Thread.Sleep(35);
        }
        if (Panel(GetForegroundWindow()) != 0) Send(true);
        return seen==1 ? 0 : (seen==2 ? 2 : (seen==3 ? 3 : 4));
    }
}
'@
if ($FullscreenTestWindow) {
    Add-Type -AssemblyName System.Windows.Forms
    $window = New-Object System.Windows.Forms.Form
    $window.Text = "Yasbrutalist Win+V test"
    $window.FormBorderStyle = 'None'
    $window.StartPosition = 'Manual'
    $window.Bounds = [Windows.Forms.Screen]::PrimaryScreen.Bounds
    $window.BackColor = [Drawing.Color]::FromArgb(32,32,36)
    $label = New-Object System.Windows.Forms.Label
    $label.Text = "Testing Win+V in fullscreen"
    $label.Dock = 'Fill'
    $label.ForeColor = [Drawing.Color]::White
    $label.TextAlign = 'MiddleCenter'
    $window.Controls.Add($label)
    try {
        $window.Show()
        $window.Activate()
        $window.Refresh()
        [Windows.Forms.Application]::DoEvents()
        $result = [WinVTest]::Run($PID)
    } finally {
        $window.Dispose()
    }
} else {
    $result = [WinVTest]::Run($TargetId)
}
Write-Output "Win+V result $result (0 Clipboard+ only, 2 Windows, 3 both, 4 no visible panel, 10 no focus, 11 already open, 13 input blocked)"
exit $result
