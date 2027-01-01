using System;
using System.Runtime.InteropServices;
using System.Threading;
using Microsoft.Win32.SafeHandles;

public static class ConsentWatch {
    [StructLayout(LayoutKind.Sequential)]
    struct PROCESS_BASIC_INFORMATION {
        public IntPtr Reserved1;
        public IntPtr PebBaseAddress;
        public IntPtr Reserved2_0;
        public IntPtr Reserved2_1;
        public IntPtr UniqueProcessId;
        public IntPtr InheritedFromUniqueProcessId;
    }

    [DllImport("advapi32.dll")]
    public static extern int RegNotifyChangeKeyValue(SafeRegistryHandle key, bool subtree,
        int flags, SafeWaitHandle signal, bool async);

    [DllImport("ntdll.dll")]
    static extern int NtQueryInformationProcess(IntPtr processHandle, int processInformationClass,
        ref PROCESS_BASIC_INFORMATION processInformation, int processInformationLength, out int returnLength);

    [DllImport("kernel32.dll")]
    static extern IntPtr GetCurrentProcess();

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern IntPtr OpenProcess(uint desiredAccess, bool inheritHandle, uint processId);

    [DllImport("kernel32.dll")]
    static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);

    [DllImport("kernel32.dll")]
    static extern bool CloseHandle(IntPtr handle);

    static int started;

    public static int GetParentPid() {
        var pbi = new PROCESS_BASIC_INFORMATION();
        int len;
        if (NtQueryInformationProcess(GetCurrentProcess(), 0, ref pbi, Marshal.SizeOf(typeof(PROCESS_BASIC_INFORMATION)), out len) != 0)
            return 0;
        long ppid = pbi.InheritedFromUniqueProcessId.ToInt64();
        return ppid > 0 && ppid <= int.MaxValue ? (int)ppid : 0;
    }

    // Exit immediately if the parent host (e.g. yasb.exe) terminates so restarts never leak orphan watchers.
    public static void StartParentWatch() {
        if (Interlocked.Exchange(ref started, 1) != 0) return;
        int ppid = GetParentPid();
        if (ppid <= 0) return;
        IntPtr handle = OpenProcess(0x00100000u, false, (uint)ppid); // SYNCHRONIZE
        if (handle == IntPtr.Zero) return;
        var watcher = new Thread(() => {
            try {
                if (WaitForSingleObject(handle, 0xFFFFFFFFu) == 0u) Environment.Exit(0);
            } finally {
                CloseHandle(handle);
            }
        }) { IsBackground = true };
        watcher.Start();
    }
}
