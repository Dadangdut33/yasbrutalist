using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class ConsentWatch {
    [DllImport("advapi32.dll")]
    public static extern int RegNotifyChangeKeyValue(SafeRegistryHandle key, bool subtree,
        int flags, SafeWaitHandle signal, bool async);
}
