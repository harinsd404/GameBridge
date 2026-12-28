using System;
using System.Runtime.InteropServices;
class GraphicsTest {
  [DllImport("d3d11.dll", ExactSpelling=true)]
  static extern int D3D11CreateDevice(IntPtr adapter, uint driver, IntPtr software,
      uint flags, IntPtr levels, uint count, uint version,
      out IntPtr device, out uint level, out IntPtr context);
  static int Main() {
    IntPtr device, context;
    uint level;
    int hr = D3D11CreateDevice(IntPtr.Zero, 1, IntPtr.Zero, 0, IntPtr.Zero, 0, 7, out device, out level, out context);
    Console.WriteLine("D3D11CreateDevice ({0}-bit) HRESULT 0x{1:X8}, feature level 0x{2:X4}", IntPtr.Size*8, hr, level);
    if (hr < 0 || context == IntPtr.Zero || device == IntPtr.Zero) return 1;
    Marshal.Release(context);
    Marshal.Release(device);
    return level >= 0xb000 ? 0 : 2;
  }
}
