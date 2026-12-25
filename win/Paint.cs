// Draws every picture of one character on the graphics chip (Direct3D 11) and keeps the pictures in one file. Also: reading them back, and the voices.
using System; using System.Collections.Generic; using System.IO; using System.Linq; using System.Runtime.InteropServices; using System.Threading;

static unsafe class Lz4 { // the plain LZ4 block format
    public static byte[] Pack(byte[] s) {
        var o = new MemoryStream(); var seen = new int[1 << 14]; int i = 0, from = 0, n = s.Length; fixed (byte* p = s) {
            while (i < n - 12) { uint v = *(uint*)(p + i); int h = (int)(v * 2654435761u >> 18), r = seen[h] - 1; seen[h] = i + 1; if (r < 0 || i - r > 65535 || *(uint*)(p + r) != v) { i++; continue; }
                int m = 4; while (i + m < n - 5 && p[i + m] == p[r + m]) m++; Token(o, s, from, i - from, m - 4); o.WriteByte((byte)(i - r)); o.WriteByte((byte)(i - r >> 8)); if (m - 4 >= 15) Rest(o, m - 19); i += m; from = i; } }
        Token(o, s, from, n - from, 0); return o.ToArray();
    }
    static void Rest(MemoryStream o, int n) { while (n >= 255) { o.WriteByte(255); n -= 255; } o.WriteByte((byte)n); }
    static void Token(MemoryStream o, byte[] s, int at, int lit, int m) { o.WriteByte((byte)(Math.Min(15, lit) << 4 | Math.Min(15, m))); if (lit >= 15) Rest(o, lit - 15); o.Write(s, at, lit); }
    public static bool Unpack(byte* s, int n, byte* d, int size) {
        byte* e = s + n, t = d, end = d + size; while (s < e) { int k = *s++, l = k >> 4, m = k & 15; if (l == 15) { int b; do { b = *s++; l += b; } while (b == 255); } if (t + l > end || s + l > e) return false; for (int i = 0; i < l; i++) *t++ = *s++; if (s >= e) break;
            int off = s[0] | s[1] << 8; s += 2; if (m == 15) { int b; do { b = *s++; m += b; } while (b == 255); } m += 4; byte* r = t - off; if (off == 0 || r < d || t + m > end) return false; for (int i = 0; i < m; i++) *t++ = *r++; }
        return t == end;
    }
}

static unsafe class Gpu {
    [DllImport("d3d11.dll")] static extern int D3D11CreateDevice(IntPtr adapter, int type, IntPtr sw, uint flags, IntPtr levels, uint n, uint sdk, out IntPtr dev, out int level, out IntPtr ctx);
    [StructLayout(LayoutKind.Sequential)] struct Desc { public uint bytes, usage, bind, cpu, misc, stride; } [StructLayout(LayoutKind.Sequential)] struct Box { public uint l, t, f, r, b, k; } [StructLayout(LayoutKind.Sequential)] struct Mapped { public byte* data; public uint row, depth; }
    delegate int MakeBuffer(IntPtr t, ref Desc d, IntPtr init, out IntPtr b); delegate int MakeView(IntPtr t, IntPtr r, IntPtr d, out IntPtr v); delegate int MakeShader(IntPtr t, byte[] c, IntPtr n, IntPtr l, out IntPtr s); delegate int MapIt(IntPtr t, IntPtr r, uint sub, uint how, uint flags, out Mapped m); delegate void UnmapIt(IntPtr t, IntPtr r, uint sub);
    delegate void Go(IntPtr t, uint x, uint y, uint z); delegate void CopyPart(IntPtr t, IntPtr d, uint ds, uint x, uint y, uint z, IntPtr s, uint ss, ref Box b); delegate void Update(IntPtr t, IntPtr d, uint s, IntPtr box, float[] v, uint row, uint depth); delegate void Views(IntPtr t, uint at, uint n, IntPtr[] v, IntPtr c); delegate void Shader(IntPtr t, IntPtr s, IntPtr c, uint n); delegate void Consts(IntPtr t, uint at, uint n, IntPtr[] b); delegate int Why(IntPtr t);
    static T Fn<T>(IntPtr o, int slot) { return (T)(object)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(Marshal.ReadIntPtr(o), slot * IntPtr.Size), typeof(T)); }
    static void Must(int hr, string what) { if (hr < 0) throw new Exception(what + " 0x" + hr.ToString("x8")); }

    public static void Everything(Who who, float px, string to, byte[] shader) {
        IntPtr dev, ctx, cs; int level; if (D3D11CreateDevice(IntPtr.Zero, 1, IntPtr.Zero, 0, IntPtr.Zero, 0, 7, out dev, out level, out ctx) < 0 || level < 0xb000) Must(D3D11CreateDevice(IntPtr.Zero, 5, IntPtr.Zero, 0, IntPtr.Zero, 0, 7, out dev, out level, out ctx), "no graphics device");
        var makeBuffer = Fn<MakeBuffer>(dev, 3); var makeView = Fn<MakeView>(dev, 8); var update = Fn<Update>(ctx, 48); var go = Fn<Go>(ctx, 41); var copy = Fn<CopyPart>(ctx, 46); var map = Fn<MapIt>(ctx, 14); var unmap = Fn<UnmapIt>(ctx, 15); Must(Fn<MakeShader>(dev, 18)(dev, shader, (IntPtr)shader.Length, IntPtr.Zero, out cs), "shader");
        var all = new Moves.Built[Sheet.pictures]; for (int i = 0; i < all.Length; i++) all[i] = Moves.Picture(i, who, px); uint most = (uint)all.Max(b => b.w * b.h) * 4; const int deep = 6;
        var c = new Desc { bytes = 56 * 16, bind = 4 }; IntPtr cat, coat; Must(makeBuffer(dev, ref c, IntPtr.Zero, out cat), "buffer"); c.bytes = (uint)who.coat.Length * 4; Must(makeBuffer(dev, ref c, IntPtr.Zero, out coat), "buffer"); update(ctx, coat, 0, IntPtr.Zero, who.coat, 0, 0);
        var o = new Desc { bytes = most, bind = 0x80, misc = 0x40, stride = 4 }; IntPtr pix, view; Must(makeBuffer(dev, ref o, IntPtr.Zero, out pix), "buffer"); Must(makeView(dev, pix, IntPtr.Zero, out view), "view"); var back = new IntPtr[deep]; for (int i = 0; i < deep; i++) { var r = new Desc { bytes = most, usage = 3, cpu = 0x20000, misc = 0, stride = 0 }; Must(makeBuffer(dev, ref r, IntPtr.Zero, out back[i]), "buffer"); }
        Fn<Shader>(ctx, 69)(ctx, cs, IntPtr.Zero, 0); Fn<Consts>(ctx, 71)(ctx, 0, 2, new[] { cat, coat }); Fn<Views>(ctx, 68)(ctx, 0, 1, new[] { view }, IntPtr.Zero);
        var done = new KeyValuePair<int[], byte[]>[all.Length]; int left = all.Length, told = -1; Exception bad = null; var end = new ManualResetEvent(false); var gate = new Semaphore(24, 24);
        for (int i = 0; i < all.Length + deep; i++) {
            if (i >= deep) { int n = i - deep; var b = all[n]; Mapped m; Must(map(ctx, back[n % deep], 0, 1, 0, out m), "read back 0x" + Fn<Why>(dev, 38)(dev).ToString("x")); var d = new uint[b.w * b.h]; fixed (uint* q = d) for (int k = 0; k < d.Length; k++) q[k] = ((uint*)m.data)[k]; unmap(ctx, back[n % deep], 0);
                gate.WaitOne(); if (bad != null) throw bad; ThreadPool.QueueUserWorkItem(z => { try { done[n] = Pack(d, b, n); } catch (Exception x) { bad = x; } gate.Release(); if (Interlocked.Decrement(ref left) == 0) end.Set(); }); int pc = n * 100 / all.Length; if (pc > told) { told = pc; Console.WriteLine(pc + "%"); Console.Out.Flush(); } }
            if (i < all.Length) { var b = all[i]; update(ctx, cat, 0, IntPtr.Zero, b.v, 0, 0); go(ctx, (uint)(b.w + 7) / 8, (uint)(b.h + 7) / 8, 1); var box = new Box { r = (uint)(b.w * b.h * 4), b = 1, k = 1 }; copy(ctx, back[i % deep], 0, 0, 0, 0, pix, 0, ref box); }
        }
        end.WaitOne(); if (bad != null) throw bad; string part = to + "." + System.Diagnostics.Process.GetCurrentProcess().Id; using (var f = new BinaryWriter(File.Create(part))) { f.Write(all.Length); f.Write(px); int at = 0; foreach (var d in done) { f.Write(at); f.Write(d.Value.Length); foreach (int v in d.Key) f.Write(v); at += d.Value.Length; } foreach (var d in done) f.Write(d.Value); }
        if (File.Exists(to)) File.Delete(to); File.Move(part, to); Console.WriteLine("done " + all.Length + " pictures");
    }
    /// Cut to size, at most 256 colours, squeezed. The colours are stored first, one byte a pixel after that.
    static KeyValuePair<int[], byte[]> Pack(uint[] q, Moves.Built s, int id) {
        int x0 = s.w, x1 = -1, y0 = s.h, y1 = -1; for (int y = 0; y < s.h; y++) for (int x = 0; x < s.w; x++) if (q[y * s.w + x] >> 24 > 2) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; y1 = y; }
        if (x1 < 0) throw new Exception("picture " + id + " is empty"); if (x0 == 0 || y0 == 0 || x1 == s.w - 1 || y1 == s.h - 1) throw new Exception("picture " + id + " touches the edge");
        int w = x1 - x0 + 1, h = y1 - y0 + 1; var px = new uint[w * h]; for (int y = 0; y < h; y++) Buffer.BlockCopy(q, ((y + y0) * s.w + x0) * 4, px, y * w * 4, w * 4);
        var seen = new Dictionary<uint, int>(); foreach (uint c in px) { int n; seen.TryGetValue(c, out n); seen[c] = n + 1; } var order = seen.OrderByDescending(p => p.Value).ThenBy(p => p.Key).Select(p => p.Key).ToArray(); var pal = new uint[256]; var name = new Dictionary<uint, byte>(order.Length); int limit = order.Length <= 256 ? 0 : 90;
        while (true) { int n = 0; bool fits = true; name.Clear(); foreach (uint c in order) { int best = int.MaxValue, at = 0; for (int k = 0; k < n; k++) { uint p = pal[k]; int a = (int)(p & 255) - (int)(c & 255), b = (int)(p >> 8 & 255) - (int)(c >> 8 & 255), d = (int)(p >> 16 & 255) - (int)(c >> 16 & 255), e = (int)(p >> 24) - (int)(c >> 24), g = a * a + b * b + d * d + e * e; if (g < best) { best = g; at = k; if (g <= limit / 3) break; } }
                if (best > limit || n == 0) { if (n == 256) { fits = false; break; } at = n; pal[n++] = c; } name[c] = (byte)at; }
            if (fits) { for (int k = n; k < 256; k++) pal[k] = 0; break; } limit = limit * 3 / 2 + 1; }
        var o = new byte[1024 + px.Length]; Buffer.BlockCopy(pal, 0, o, 0, 1024); for (int i = 0; i < px.Length; i++) o[1024 + i] = name[px[i]]; return new KeyValuePair<int[], byte[]>(new[] { s.left + x0, s.top + y0, w, h }, Lz4.Pack(o));
    }
}

/// The finished pictures of one character. The file stays on disk; one picture at a time is unpacked.
unsafe class Sprites : IDisposable {
    readonly System.IO.MemoryMappedFiles.MemoryMappedFile file; readonly System.IO.MemoryMappedFiles.MemoryMappedViewAccessor view; byte* all; readonly byte[] raw; public readonly int count, w, h; public readonly float px; readonly int* index; readonly byte* blobs;
    public Sprites(string path) {
        file = System.IO.MemoryMappedFiles.MemoryMappedFile.CreateFromFile(new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read | FileShare.Delete), null, 0, System.IO.MemoryMappedFiles.MemoryMappedFileAccess.Read, null, HandleInheritability.None, false); view = file.CreateViewAccessor(0, 0, System.IO.MemoryMappedFiles.MemoryMappedFileAccess.Read); view.SafeMemoryMappedViewHandle.AcquirePointer(ref all);
        count = *(int*)all; px = *(float*)(all + 4); index = (int*)(all + 8); blobs = all + 8 + count * 24; for (int i = 0; i < count; i++) { w = Math.Max(w, index[i * 6 + 4]); h = Math.Max(h, index[i * 6 + 5]); } raw = new byte[1024 + w * h];
    }
    /// Unpacks picture n into `to` (rows of `stride` pixels) and says where it sits.
    public int[] Draw(int n, uint* to, int stride) {
        int* e = index + n * 6; int pw = e[4], ph = e[5]; fixed (byte* r = raw) { if (!Lz4.Unpack(blobs + e[0], e[1], r, 1024 + pw * ph)) for (int i = 0; i < 1024; i++) r[i] = 0; uint* pal = (uint*)r; byte* s = r + 1024; if (to != null) for (int y = 0; y < ph; y++) { uint* d = to + y * stride; for (int x = 0; x < pw; x++) d[x] = pal[*s++]; } } return new[] { e[2], e[3], pw, ph };
    }
    public void Dispose() { view.SafeMemoryMappedViewHandle.ReleasePointer(); view.Dispose(); file.Dispose(); }
}

/// Everyone's voice, made from nothing but arithmetic: a copy of src/Voice.swift.
static class Voice {
    const double Rate = 32000; static readonly Random dice = new Random(); static double Any() { return dice.NextDouble() * 2 - 1; } static double[] L(params double[] v) { return v; }
    public static byte[] Wav(double[] s, double level) { double top = Math.Max(1e-6, s.Max(v => Math.Abs(v))); var m = new MemoryStream(); var f = new BinaryWriter(m); Action<string> t = x => f.Write(System.Text.Encoding.ASCII.GetBytes(x)); t("RIFF"); f.Write(36 + s.Length * 2); t("WAVEfmt "); f.Write(16); f.Write((short)1); f.Write((short)1); f.Write((int)Rate); f.Write((int)Rate * 2); f.Write((short)2); f.Write((short)16); t("data"); f.Write(s.Length * 2); foreach (double v in s) f.Write((short)(v / top * 26000 * level)); return m.ToArray(); }
    static double Along(double[] p, double t) { int i = 0, n = p.Length / 2; while (i < n - 2 && t > p[i * 2 + 2]) i++; double u = Math.Min(1, Math.Max(0, (t - p[i * 2]) / (p[i * 2 + 2] - p[i * 2]))), e = u * u * (3 - 2 * u); return p[i * 2 + 1] + (p[i * 2 + 3] - p[i * 2 + 1]) * e; }
    class Bell { double a, b; public double Ring(double x, double f, double w) { double r = Math.Exp(-Math.PI * w / Rate), c = 2 * r * Math.Cos(2 * Math.PI * f / Rate), y = (1 - r) * x + c * a - r * r * b; b = a; a = y; return y; } }
    static double[] Throat(double secs, double pitch, double[] tone, double[] f1, double[] f2, double breath = 0.05, double rough = 0, double[] swell = null, double start = 0.07, double stop = 0.22) {
        swell = swell ?? L(0, 0.15, 0.14, 0.4, 0.4, 1, 0.75, 0.75, 1, 0.12); int n = (int)(secs * Rate); var o = new double[n]; double ph = 0, soft = 0, air = 0, grit = 0; Bell one = new Bell(), two = new Bell(), three = new Bell();
        for (int i = 0; i < n; i++) { double t = i / (double)n, s = i / Rate, f = Along(tone, t) * pitch * (1 + 0.012 * Math.Sin(2 * Math.PI * 6.5 * s) * t); ph += f / Rate; ph -= Math.Floor(ph); double g = ph < 0.62 ? Math.Pow(Math.Sin(Math.PI * ph / 0.62), 2) * (1 - 0.3 * ph) : 0; air += (Any() - air) * 0.5; grit += (Any() - grit) * 0.02; double x = (g - soft) * (1 + rough * grit * 8); soft += (g - soft) * 0.3;
            double m = Along(swell, t); o[i] = (one.Ring(x + air * breath * 0.6, Along(f1, t), 130) + two.Ring(x + air * breath, Along(f2, t), 190) * 0.75 * m + three.Ring(x + air * breath * 1.2, 3700, 320) * 0.35 * m) * Math.Min(1, t / start) * Math.Min(1, (1 - t) / stop) * (0.45 + 0.55 * m); }
        double top = Math.Max(1e-6, o.Max(v => Math.Abs(v))); return o.Select(v => v / top).ToArray();
    }
    static double[] Times(double[] w, int n, double gap) { var o = new List<double>(); for (int i = 0; i < n; i++) { if (i > 0) o.AddRange(new double[(int)(gap * Rate)]); o.AddRange(w); } return o.ToArray(); }
    public static double[] Cry(string kind, bool loud, double p) {
        p *= 0.94 + 0.12 * dice.NextDouble(); var quick = L(0, 0.6, 0.25, 1, 1, 0.2); switch (kind) {
            case "bark": return Times(Throat(0.15, p, L(0, 330, 0.3, 520, 1, 260), L(0, 600, 0.3, 950, 1, 500), L(0, 1200, 0.3, 1500, 1, 1000), 0.3, 0.5, quick, 0.05, 0.4), loud ? 2 : 1, 0.09);
            case "yip": return Times(Throat(0.11, p, L(0, 620, 0.35, 1050, 1, 560), L(0, 700, 0.35, 1100, 1, 700), L(0, 1900, 0.35, 2500, 1, 1700), 0.15, 0, quick, 0.06, 0.4), loud ? 3 : 1, 0.06);
            case "squeak": return Times(Throat(0.08, p, L(0, 1500, 0.4, 2300, 1, 1700), L(0, 1600, 0.4, 2300, 1, 1700), L(0, 3000, 1, 3200), 0.03, 0, quick, 0.1, 0.4), loud ? 3 : 1, 0.05);
            case "growl": return Throat(loud ? 0.75 : 0.35, p, L(0, 105, 0.35, 150, 1, 90), L(0, 350, 0.35, 620, 1, 330), L(0, 900, 0.35, 1100, 1, 700), 0.25, 1.4);
            case "roar": return Throat(loud ? 0.8 : 0.35, p, L(0, 190, 0.3, 330, 1, 130), L(0, 400, 0.3, 900, 1, 400), L(0, 1100, 0.3, 1700, 1, 800), 0.4, 1.8);
            case "oink": return Times(Throat(0.17, p, L(0, 130, 0.4, 210, 1, 120), L(0, 420, 0.4, 700, 1, 380), L(0, 1300, 0.4, 1750, 1, 1200), 0.7, 2.2, null, 0.08), loud ? 2 : 1, 0.08);
            case "chatter": var s = new List<double>(); for (int i = 0; i < (loud ? 5 : 2); i++) { s.AddRange(Throat(0.1, p, L(0, 420 + i * 50, 0.6, 820 + i * 60, 1, 640), L(0, 400, 0.6, 1000, 1, 700), L(0, 900, 0.6, 1700, 1, 1200), 0.12, 0, quick, 0.08, 0.3)); s.AddRange(new double[(int)(0.035 * Rate)]); } return s.ToArray();
            case "bells": var b = new double[(int)((loud ? 1.3 : 0.7) * Rate)]; for (int h = 0; h < (loud ? 7 : 3); h++) { int at = (int)((h * 0.11 + 0.02 * dice.NextDouble()) * Rate); double f = p * (2050 + 250 * dice.NextDouble()); foreach (var q in new[] { L(1, 1), L(1.51, 0.6), L(2.03, 0.45), L(2.74, 0.3) }) for (int i = at; i < b.Length; i++) { double t = (i - at) / Rate; b[i] += q[1] * Math.Sin(2 * Math.PI * f * q[0] * t) * Math.Exp(-t * (7 + 4 * q[0])); } } return b;
            default: return loud ? Throat(0.72, p, L(0, 470, 0.14, 640, 0.42, 720, 0.75, 600, 1, 430), L(0, 330, 0.16, 480, 0.42, 1050, 0.72, 900, 1, 420), L(0, 1500, 0.16, 2500, 0.45, 1800, 0.75, 1250, 1, 850)) : Throat(0.3, p, L(0, 620, 0.35, 860, 1, 700), L(0, 350, 0.4, 720, 1, 420), L(0, 1700, 0.4, 2500, 1, 1600)); }
    }
    public static double[] Purr(double pitch, bool snore) {
        double secs = snore ? 4 : 2.4, low = 0, lower = 0, beats = Math.Round(secs * 25 * pitch); int n = (int)(secs * Rate); var o = new double[n]; Bell body = new Bell(), chest = new Bell();
        for (int i = 0; i < n + 8000; i++) { double t = (i % n) / (double)n; bool inn = t < 0.46; double u = inn ? t / 0.46 : (t - 0.46) / 0.54, air = Math.Pow(Math.Max(0, Math.Sin(Math.PI * u)), 0.7), knock = snore ? 0.5 : Math.Exp(-(t * beats % 1) * 7) * 2.2; low += (Any() - low) * (snore ? 0.10 : 0.16); lower += (low - lower) * 0.3; double x = lower * air * knock * (inn ? 1 : 0.8), y = body.Ring(x, inn ? 210 : 170, 120) + chest.Ring(x, inn ? 480 : 390, 260) * 0.6 + x * 0.15; o[i % n] = y; } return o;
    }
    public static double[] Pat() { int n = (int)(0.13 * Rate); var o = new double[n]; double ph = 0, low = 0; for (int i = 0; i < n; i++) { double t = i / Rate; ph += (150 * Math.Exp(-t * 26) + 58) / Rate; low += (Any() - low) * 0.25; o[i] = Math.Sin(2 * Math.PI * ph) * Math.Exp(-t * 34) + low * 0.9 * Math.Exp(-t * 95); } return o; }
}
