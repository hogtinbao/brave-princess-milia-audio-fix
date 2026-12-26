param([int]$Samples = 1, [int]$IntervalMs = 1000)

# 诊断：列出所有活动输出设备、每台设备上的音频会话（pid / 进程名 / state / 峰值）。
# 用法：powershell -ExecutionPolicy Bypass -File meter.ps1 [-Samples 3] [-IntervalMs 1000]

Add-Type -Language CSharp @"
using System;
using System.Runtime.InteropServices;

public static class AudioMeter {
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumeratorComObject { }

    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceEnumerator {
        int EnumAudioEndpoints(int dataFlow, int stateMask, out IMMDeviceCollection ppDevices);
        int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice ppDevice);
    }
    [ComImport, Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceCollection {
        int GetCount(out int pcDevices);
        int Item(int nDevice, out IMMDevice ppDevice);
    }
    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDevice {
        int Activate(ref Guid iid, int dwClsCtx, IntPtr pActivationParams, [MarshalAs(UnmanagedType.IUnknown)] out object ppInterface);
        int OpenPropertyStore(int stgmAccess, out IPropertyStore ppProperties);
        int GetId([MarshalAs(UnmanagedType.LPWStr)] out string ppstrId);
        int GetState(out int pdwState);
    }
    [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPropertyStore {
        int GetCount(out int cProps);
        int GetAt(int iProp, out PROPERTYKEY pkey);
        int GetValue(ref PROPERTYKEY key, out PROPVARIANT pv);
        int SetValue(ref PROPERTYKEY key, ref PROPVARIANT pv);
        int Commit();
    }
    [StructLayout(LayoutKind.Sequential, Pack = 4)]
    struct PROPERTYKEY { public Guid fmtid; public int pid; }
    [StructLayout(LayoutKind.Explicit)]
    struct PROPVARIANT { [FieldOffset(0)] public short vt; [FieldOffset(8)] public IntPtr ptr; }

    [ComImport, Guid("77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioSessionManager2 {
        int NotImpl1(); int NotImpl2();
        int GetSessionEnumerator(out IAudioSessionEnumerator SessionEnum);
    }
    [ComImport, Guid("E2F5BB11-0570-40CA-ACDD-3AA01277DEE8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioSessionEnumerator {
        int GetCount(out int SessionCount);
        int GetSession(int SessionCount, [MarshalAs(UnmanagedType.IUnknown)] out object Session);
    }
    [ComImport, Guid("bfb7ff88-7239-4fc9-8fa2-07c950be9c6d"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioSessionControl2 {
        int GetState(out int pRetVal);
        int GetDisplayName([MarshalAs(UnmanagedType.LPWStr)] out string pRetVal);
        int SetDisplayName([MarshalAs(UnmanagedType.LPWStr)] string Value, ref Guid EventContext);
        int GetIconPath([MarshalAs(UnmanagedType.LPWStr)] out string pRetVal);
        int SetIconPath([MarshalAs(UnmanagedType.LPWStr)] string Value, ref Guid EventContext);
        int GetGroupingParam(out Guid pRetVal);
        int SetGroupingParam(Guid Override, ref Guid EventContext);
        int RegisterAudioSessionNotification(IntPtr NewNotifications);
        int UnregisterAudioSessionNotification(IntPtr NewNotifications);
        int GetSessionIdentifier([MarshalAs(UnmanagedType.LPWStr)] out string pRetVal);
        int GetSessionInstanceIdentifier([MarshalAs(UnmanagedType.LPWStr)] out string pRetVal);
        int GetProcessId(out uint pRetVal);
        int IsSystemSoundsSession();
        int SetDuckingPreference(bool optOut);
    }
    [ComImport, Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioMeterInformation { int GetPeakValue(out float pfPeak); }

    static string GetString(IPropertyStore ps, string fmtid, int pid) {
        var k = new PROPERTYKEY(); k.fmtid = new Guid(fmtid); k.pid = pid;
        PROPVARIANT v; ps.GetValue(ref k, out v);
        return (v.vt == 31 && v.ptr != IntPtr.Zero) ? Marshal.PtrToStringAuto(v.ptr) : "";
    }

    public static string Dump() {
        var sb = new System.Text.StringBuilder();
        var en = (IMMDeviceEnumerator)(new MMDeviceEnumeratorComObject());
        IMMDevice def;
        string defId = "";
        if (en.GetDefaultAudioEndpoint(0, 0, out def) == 0) def.GetId(out defId);

        IMMDeviceCollection coll;
        en.EnumAudioEndpoints(0, 1, out coll);
        int n = 0; coll.GetCount(out n);
        for (int i = 0; i < n; i++) {
            IMMDevice d; coll.Item(i, out d);
            string id; d.GetId(out id);
            string label = "";
            IPropertyStore ps;
            if (d.OpenPropertyStore(0, out ps) == 0) {
                string dev = GetString(ps, "026e516e-b814-414b-83cd-856d4cc74266", 2);
                string friendly = GetString(ps, "a45c254e-df1c-4efd-8020-67d146a850e0", 14);
                label = " | " + friendly + (dev.Length > 0 ? " (" + dev + ")" : "");
            }
            sb.AppendLine("DEVICE " + id + (id == defId ? "  [DEFAULT]" : "") + label);
            object o;
            Guid iidSm = typeof(IAudioSessionManager2).GUID;
            if (d.Activate(ref iidSm, 23, IntPtr.Zero, out o) != 0) continue;
            var sm = (IAudioSessionManager2)o;
            IAudioSessionEnumerator se;
            if (sm.GetSessionEnumerator(out se) != 0) continue;
            int c; se.GetCount(out c);
            for (int j = 0; j < c; j++) {
                object ctl; se.GetSession(j, out ctl);
                var ctl2 = (IAudioSessionControl2)ctl;
                uint pid; ctl2.GetProcessId(out pid);
                int state; ctl2.GetState(out state);
                float peak = 0f;
                try { var meter = (IAudioMeterInformation)ctl; meter.GetPeakValue(out peak); } catch {}
                string pname = "";
                try { pname = System.Diagnostics.Process.GetProcessById((int)pid).ProcessName; } catch {}
                sb.AppendLine(string.Format("  SESSION pid={0} name={1} state={2} peak={3:0.0000}", pid, pname, state, peak));
            }
        }
        return sb.ToString();
    }
}
"@

for ($s = 0; $s -lt $Samples; $s++) {
    Write-Output ("--- sample " + ($s + 1) + " " + (Get-Date -Format HH:mm:ss) + " ---")
    Write-Output ([AudioMeter]::Dump())
    if ($s -lt ($Samples - 1)) { Start-Sleep -Milliseconds $IntervalMs }
}
