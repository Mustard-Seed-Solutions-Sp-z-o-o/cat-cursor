# Compiles cat.hlsl with the compiler that is part of Windows and writes cat.cso
param($in, $out)
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Fx {
  [DllImport("d3dcompiler_47.dll")] static extern int D3DCompile(byte[] src, IntPtr n, string name, IntPtr def, IntPtr inc, string entry, string target, uint f1, uint f2, out IntPtr code, out IntPtr err);
  delegate IntPtr Ptr(IntPtr t); delegate IntPtr Size(IntPtr t);
  static byte[] Read(IntPtr b) { IntPtr v = Marshal.ReadIntPtr(b); var p = (Ptr)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(v, 3 * IntPtr.Size), typeof(Ptr)); var s = (Size)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(v, 4 * IntPtr.Size), typeof(Size)); var d = new byte[(int)s(b)]; Marshal.Copy(p(b), d, 0, d.Length); return d; }
  public static string Go(string i, string o) { var s = System.IO.File.ReadAllBytes(i); IntPtr c, e; int r = D3DCompile(s, (IntPtr)s.Length, "cat.hlsl", IntPtr.Zero, IntPtr.Zero, "paint", "cs_5_0", 1u << 15, 0, out c, out e); string t = e == IntPtr.Zero ? "" : System.Text.Encoding.ASCII.GetString(Read(e)); if (r == 0) { var d = Read(c); System.IO.File.WriteAllBytes(o, d); t += "ok " + d.Length; } else t += "FAILED " + r.ToString("x"); return t; } }
"@
$w = [Diagnostics.Stopwatch]::StartNew(); [Fx]::Go($in, $out); "{0:n1} s" -f $w.Elapsed.TotalSeconds
