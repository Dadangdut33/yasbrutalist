using System;
using System.Runtime.InteropServices;
[StructLayout(LayoutKind.Sequential)] public struct YbWallRect { public int Left, Top, Right, Bottom; }
[ComImport, Guid("B92B56A9-8B55-4E14-9A89-0199BBB6F93B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IYbDesktopWallpaper {
    void SetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitorID, [MarshalAs(UnmanagedType.LPWStr)] string wallpaper);
    [return: MarshalAs(UnmanagedType.LPWStr)] string GetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitorID);
    [return: MarshalAs(UnmanagedType.LPWStr)] string GetMonitorDevicePathAt(uint monitorIndex);
    uint GetMonitorDevicePathCount();
    YbWallRect GetMonitorRECT([MarshalAs(UnmanagedType.LPWStr)] string monitorID);
}
[ComImport, Guid("C2CF3110-460E-4fc1-B9D0-8A1C0C9CC4BD")] public class YbDesktopWallpaperClass {}
public static class YbMonitorWallpaper {
    public static string Get(int monitorIndex, int targetX, int targetY) {
        var desktop = (IYbDesktopWallpaper)new YbDesktopWallpaperClass();
        uint count = desktop.GetMonitorDevicePathCount();
        if (count == 0) return "";
        if (targetX != int.MaxValue && targetY != int.MaxValue) {
            for (uint i = 0; i < count; i++) {
                string id = desktop.GetMonitorDevicePathAt(i);
                YbWallRect r = desktop.GetMonitorRECT(id);
                if (r.Left == targetX && r.Top == targetY) return desktop.GetWallpaper(id);
            }
        }
        if (monitorIndex >= 0 && monitorIndex < (int)count) {
            string id = desktop.GetMonitorDevicePathAt((uint)monitorIndex);
            return desktop.GetWallpaper(id);
        }
        for (uint i = 0; i < count; i++) {
            string id = desktop.GetMonitorDevicePathAt(i);
            YbWallRect r = desktop.GetMonitorRECT(id);
            if (r.Left == 0 && r.Top == 0) return desktop.GetWallpaper(id);
        }
        return desktop.GetWallpaper(desktop.GetMonitorDevicePathAt(0));
    }
}
