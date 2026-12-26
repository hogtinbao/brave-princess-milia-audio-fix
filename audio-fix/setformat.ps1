# 修复老引擎在 USB DAC 上无声：把默认输出设备（耳机端点）的默认格式降到 48000 Hz / 24-bit
#
#   powershell -ExecutionPolicy Bypass -File setformat.ps1                 # 48000 Hz / 24-bit（推荐）
#   powershell -ExecutionPolicy Bypass -File setformat.ps1 -Bits 16        # 48000 Hz / 16-bit（最保守）
#   powershell -ExecutionPolicy Bypass -File setformat.ps1 -Rate 384000 -Bits 32   # 还原成改前的设置
#   powershell -ExecutionPolicy Bypass -File setformat.ps1 -Show           # 查看当前默认输出设备的默认格式
#
# 作用：修改“当前默认输出设备”的 Windows 默认格式（等价于 声音设置 → 该设备 → 属性 → 高级 →
# 默认格式），然后重启该音频端点让设置生效。不会改设备选择、不会装常驻程序。
param(
    [int]$Rate = 48000,
    [int]$Bits = 24,
    [switch]$Show
)

$ErrorActionPreference = 'Stop'

Add-Type -Language CSharp @"
using System;
using System.Runtime.InteropServices;

public static class EndpointFormat {
    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceEnumerator {
        int EnumAudioEndpoints(int dataFlow, int stateMask, out IntPtr devices);
        int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice device);
        int GetDevice([MarshalAs(UnmanagedType.LPWStr)] string id, out IMMDevice device);
        int RegisterEndpointNotificationCallback(IntPtr client);
        int UnregisterEndpointNotificationCallback(IntPtr client);
    }
    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDevice {
        int Activate(ref Guid iid, int clsCtx, IntPtr activationParams, [MarshalAs(UnmanagedType.IUnknown)] out object iface);
        int OpenPropertyStore(int access, out IntPtr store);
        int GetId([MarshalAs(UnmanagedType.LPWStr)] out string id);
        int GetState(out int state);
    }
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumeratorComObject { }

    [ComImport, Guid("870af99c-171d-4f9e-af0d-e63df40c2bc9")] class CPolicyConfigClient { }
    [ComImport, Guid("f8679f50-850a-41cf-9c72-430f290290c8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPolicyConfig {
        int GetMixFormat([MarshalAs(UnmanagedType.LPWStr)] string id, out IntPtr fmt);
        int GetDeviceFormat([MarshalAs(UnmanagedType.LPWStr)] string id, int def, out IntPtr fmt);
        int ResetDeviceFormat([MarshalAs(UnmanagedType.LPWStr)] string id);
        int SetDeviceFormat([MarshalAs(UnmanagedType.LPWStr)] string id, IntPtr end, IntPtr mix);
        int GetProcessingPeriod([MarshalAs(UnmanagedType.LPWStr)] string id, int def, out long a, out long b);
        int SetProcessingPeriod([MarshalAs(UnmanagedType.LPWStr)] string id, ref long p);
        int GetShareMode([MarshalAs(UnmanagedType.LPWStr)] string id, out int mode);
        int SetShareMode([MarshalAs(UnmanagedType.LPWStr)] string id, ref int mode);
        int GetPropertyValue([MarshalAs(UnmanagedType.LPWStr)] string id, IntPtr key, IntPtr val);
        int SetPropertyValue([MarshalAs(UnmanagedType.LPWStr)] string id, IntPtr key, IntPtr val);
        int SetDefaultEndpoint([MarshalAs(UnmanagedType.LPWStr)] string id, int role);
        int SetEndpointVisibility([MarshalAs(UnmanagedType.LPWStr)] string id, int visible);
    }

    [StructLayout(LayoutKind.Sequential, Pack = 1)]
    struct WAVEFORMATEXTENSIBLE {
        public ushort wFormatTag, nChannels;
        public uint nSamplesPerSec, nAvgBytesPerSec;
        public ushort nBlockAlign, wBitsPerSample, cbSize, wValidBitsPerSample;
        public uint dwChannelMask;
        public Guid SubFormat;
    }

    public static string DefaultRenderId() {
        var en = (IMMDeviceEnumerator)(new MMDeviceEnumeratorComObject());
        IMMDevice d;
        int hr = en.GetDefaultAudioEndpoint(0, 0, out d);
        if (hr != 0) return null;
        string id; d.GetId(out id);
        return id;
    }

    public static string GetDefaultFormat(string id) {
        var pc = (IPolicyConfig)(new CPolicyConfigClient());
        IntPtr p;
        int hr = pc.GetDeviceFormat(id, 0, out p);
        if (hr != 0 || p == IntPtr.Zero) return "hr=0x" + hr.ToString("X8");
        var wf = (WAVEFORMATEXTENSIBLE)Marshal.PtrToStructure(p, typeof(WAVEFORMATEXTENSIBLE));
        return wf.nSamplesPerSec + " Hz / " + wf.wBitsPerSample + "-bit / " + wf.nChannels + "ch";
    }

    public static int SetDefaultFormat(string id, int rate, int bits) {
        var pc = (IPolicyConfig)(new CPolicyConfigClient());
        var wf = new WAVEFORMATEXTENSIBLE();
        wf.wFormatTag = 0xFFFE;
        wf.nChannels = 2;
        wf.nSamplesPerSec = (uint)rate;
        wf.wBitsPerSample = (ushort)bits;
        wf.wValidBitsPerSample = (ushort)bits;
        wf.nBlockAlign = (ushort)(2 * bits / 8);
        wf.nAvgBytesPerSec = (uint)(rate * 2 * bits / 8);
        wf.cbSize = 22;
        wf.dwChannelMask = 3;
        wf.SubFormat = new Guid("00000001-0000-0010-8000-00aa00389b71");
        int size = Marshal.SizeOf(typeof(WAVEFORMATEXTENSIBLE));
        IntPtr p = Marshal.AllocHGlobal(size);
        try {
            Marshal.StructureToPtr(wf, p, false);
            return pc.SetDeviceFormat(id, p, p);
        } finally { Marshal.FreeHGlobal(p); }
    }
}
"@

$id = [EndpointFormat]::DefaultRenderId()
if (-not $id) { Write-Output '没有找到默认输出设备'; exit 1 }
Write-Output ("默认输出设备: " + $id)
$cur = [EndpointFormat]::GetDefaultFormat($id)
Write-Output ("当前默认格式: " + $cur)

if ($Show) { return }

if ($cur -eq ($Rate.ToString() + ' Hz / ' + $Bits.ToString() + '-bit / 2ch')) {
    Write-Output '已经是目标格式，无需修改。'
    return
}

$hr = [EndpointFormat]::SetDefaultFormat($id, $Rate, $Bits)
Write-Output ("SetDeviceFormat({0} Hz / {1}-bit) hr=0x{2:X8}" -f $Rate, $Bits, $hr)
if ($hr -ne 0) { Write-Output '修改失败。'; exit 2 }
Start-Sleep -Milliseconds 1500
Write-Output ("修改后默认格式: " + [EndpointFormat]::GetDefaultFormat($id))
