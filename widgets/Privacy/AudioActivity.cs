using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Threading;

namespace Yasbrutalist.Privacy
{
    // Core Audio capture sessions. All COM enumeration and registration runs on
    // one MTA thread. Callbacks only wake that thread, never reenter Core Audio.
    [ComVisible(true), ClassInterface(ClassInterfaceType.None)]
    public sealed class AudioActivity : ISessionEvents, INewSession, IDeviceEvents
    {
        readonly AutoResetEvent changed = new AutoResetEvent(true);
        readonly List<IManager> managers = new List<IManager>();
        readonly List<ISession> sessions = new List<ISession>();
        int rebuild = 1;
        public volatile string[] Active = new string[0];
        public volatile bool Available;
        public readonly ManualResetEvent Ready = new ManualResetEvent(false);

        public void Start()
        {
            var worker = new Thread(Watch) { IsBackground = true };
            worker.SetApartmentState(ApartmentState.MTA);
            worker.Start();
        }

        void Watch()
        {
            IDevices devices = null;
            for (;;)
            {
                if (!changed.WaitOne(60000)) Interlocked.Exchange(ref rebuild, 1);
                try
                {
                    if (devices == null)
                    {
                        devices = (IDevices)Activator.CreateInstance(Type.GetTypeFromCLSID(
                            new Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")));
                        devices.Register(this);
                    }
                    if (Interlocked.Exchange(ref rebuild, 0) != 0) Subscribe(devices);
                    var names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                    foreach (var session in sessions)
                    {
                        int state, pid;
                        try {
                            session.State(out state);
                            if (state != 1) continue; // AudioSessionStateActive
                            session.ProcessId(out pid);
                            names.Add(PrivacyMonitor.App(pid));
                        } catch (COMException) { }
                    }
                    Active = new List<string>(names).ToArray();
                    Available = true;
                }
                catch (Exception)
                {
                    Available = false;
                    Active = new string[0];
                    Interlocked.Exchange(ref rebuild, 1);
                    if (devices != null) {
                        try { devices.Unregister(this); } catch (COMException) { }
                        Marshal.ReleaseComObject(devices);
                        devices = null;
                    }
                }
                Ready.Set();
                PrivacyMonitor.Changed.Set();
            }
        }

        void Subscribe(IDevices devices)
        {
            foreach (var session in sessions) {
                try { session.Unregister(this); } catch (COMException) { }
                Marshal.ReleaseComObject(session);
            }
            sessions.Clear();
            foreach (var manager in managers) {
                try { manager.Unregister(this); } catch (COMException) { }
                Marshal.ReleaseComObject(manager);
            }
            managers.Clear();

            ICollection endpoints;
            devices.Endpoints(1, 1, out endpoints); // eCapture, DEVICE_STATE_ACTIVE
            try {
                int count;
                endpoints.Count(out count);
                for (int i = 0; i < count; i++) {
                    IDevice device = null;
                    ISessions list = null;
                    try {
                        endpoints.Item(i, out device);
                        Guid iid = typeof(IManager).GUID;
                        IManager manager;
                        device.Activate(ref iid, 23, IntPtr.Zero, out manager);
                        managers.Add(manager);
                        manager.Register(this);
                        manager.Enumerate(out list);
                        int total;
                        list.Count(out total);
                        for (int j = 0; j < total; j++) {
                            ISession session;
                            list.Item(j, out session);
                            sessions.Add(session);
                            session.Register(this);
                        }
                    } catch (COMException) {
                        // A disconnected endpoint must not hide other microphones.
                    } finally {
                        if (list != null) Marshal.ReleaseComObject(list);
                        if (device != null) Marshal.ReleaseComObject(device);
                    }
                }
                if (count > 0 && managers.Count == 0) throw new COMException();
            } finally { Marshal.ReleaseComObject(endpoints); }
        }

        void Refresh() { Interlocked.Exchange(ref rebuild, 1); changed.Set(); }
        public void Created(IntPtr session) { Refresh(); }
        public void StateChanged(int state) { changed.Set(); }
        public void Disconnected(int reason) { Refresh(); }
        public void DeviceState(IntPtr id, uint state) { Refresh(); }
        public void Added(IntPtr id) { Refresh(); }
        public void Removed(IntPtr id) { Refresh(); }
        public void DefaultChanged(int flow, int role, IntPtr id) { if (flow == 1) Refresh(); }
        public void PropertyChanged(IntPtr id, PropertyKey key) { }
        public void NameChanged(IntPtr name, IntPtr context) { }
        public void IconChanged(IntPtr path, IntPtr context) { }
        public void VolumeChanged(float volume, int muted, IntPtr context) { }
        public void ChannelChanged(uint count, IntPtr volumes, uint channel, IntPtr context) { }
        public void GroupChanged(IntPtr group, IntPtr context) { }
    }

    // mmdeviceapi.h and audiopolicy.h, in native vtable order.
    [StructLayout(LayoutKind.Sequential)]
    public struct PropertyKey { public Guid format; public uint id; }

    [ComVisible(true), Guid("7991EEC9-7E89-4D85-8390-6C703CEC60C0"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IDeviceEvents {
        void DeviceState(IntPtr id, uint state);
        void Added(IntPtr id);
        void Removed(IntPtr id);
        void DefaultChanged(int flow, int role, IntPtr id);
        void PropertyChanged(IntPtr id, PropertyKey key);
    }
    [ComVisible(true), Guid("641DD20B-4D41-49CC-ABA3-174B9477BB08"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface INewSession { void Created(IntPtr session); }

    [ComVisible(true), Guid("24918ACC-64B3-37C1-8CA9-74A66E9957A8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface ISessionEvents {
        void NameChanged(IntPtr name, IntPtr context);
        void IconChanged(IntPtr path, IntPtr context);
        void VolumeChanged(float volume, int muted, IntPtr context);
        void ChannelChanged(uint count, IntPtr volumes, uint channel, IntPtr context);
        void GroupChanged(IntPtr group, IntPtr context);
        void StateChanged(int state);
        void Disconnected(int reason);
    }
    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IDevices {
        void Endpoints(int flow, uint state, out ICollection result);
        void SkipDefault(); void SkipDevice();
        void Register(IDeviceEvents callback);
        void Unregister(IDeviceEvents callback);
    }
    [ComImport, Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface ICollection { void Count(out int count); void Item(int index, out IDevice device); }
    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IDevice { void Activate(ref Guid iid, uint context, IntPtr param, out IManager manager); }
    [ComImport, Guid("77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IManager {
        void SkipControl(); void SkipVolume();
        void Enumerate(out ISessions result);
        void Register(INewSession callback);
        void Unregister(INewSession callback);
    }
    [ComImport, Guid("E2F5BB11-0570-40CA-ACDD-3AA01277DEE8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface ISessions { void Count(out int count); void Item(int index, out ISession session); }
    [ComImport, Guid("bfb7ff88-7239-4fc9-8fa2-07c950be9c6d"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface ISession {
        void State(out int state);
        void SkipName(); void SkipSetName(); void SkipIcon(); void SkipSetIcon();
        void SkipGroup(); void SkipSetGroup();
        void Register(ISessionEvents callback);
        void Unregister(ISessionEvents callback);
        void SkipId(); void SkipInstanceId();
        void ProcessId(out int pid);
    }
}
