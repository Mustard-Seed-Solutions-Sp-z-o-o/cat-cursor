// Cat Cursor for Windows: a cat that chases a laser dot, as the mouse pointer. One file, nothing to install, no administrator rights, no network.
using System; using System.Collections.Generic; using System.Diagnostics; using System.Drawing; using System.Drawing.Drawing2D; using System.Drawing.Imaging; using System.IO; using System.Linq; using System.Reflection; using System.Runtime.InteropServices; using System.Threading; using System.Windows.Forms;
[assembly: AssemblyTitle("Cat Cursor")] [assembly: AssemblyProduct("Cat Cursor")] [assembly: AssemblyVersion("3.0.0.0")]

static class Win {
    [StructLayout(LayoutKind.Sequential)] public struct P { public int x, y; public P(int a, int b) { x = a; y = b; } } [StructLayout(LayoutKind.Sequential, Pack = 1)] public struct Blend { public byte op, flags, alpha, format; } [StructLayout(LayoutKind.Sequential)] public struct CursorInfo { public int size, flags; public IntPtr cursor; public P at; } [StructLayout(LayoutKind.Sequential)] public struct LastInput { public uint size, time; }
    [StructLayout(LayoutKind.Sequential)] public struct RawDevice { public ushort page, usage; public uint flags; public IntPtr window; } [StructLayout(LayoutKind.Sequential)] public struct Bmi { public int size, w, h; public short planes, bits; public int comp, bytes, xp, yp, used, imp; }
    [DllImport("user32")] public static extern bool UpdateLayeredWindow(IntPtr h, IntPtr screen, ref P at, ref P size, IntPtr dc, ref P from, int key, ref Blend b, int flags); [DllImport("user32")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int t, uint f); [DllImport("user32")] public static extern bool ShowWindow(IntPtr h, int how);
    [DllImport("user32")] public static extern bool GetCursorPos(out P p); [DllImport("user32")] public static extern bool GetCursorInfo(ref CursorInfo i); [DllImport("user32")] public static extern IntPtr LoadCursor(IntPtr h, IntPtr id); [DllImport("user32")] public static extern IntPtr CreateCursor(IntPtr i, int x, int y, int w, int h, byte[] and, byte[] xor); [DllImport("user32")] public static extern bool SetSystemCursor(IntPtr c, uint id); [DllImport("user32")] public static extern bool SystemParametersInfo(uint a, uint b, IntPtr c, uint d);
    [DllImport("user32")] public static extern bool RegisterHotKey(IntPtr h, int id, uint mods, uint key); [DllImport("user32")] public static extern bool RegisterRawInputDevices(RawDevice[] d, uint n, uint size); [DllImport("user32")] public static extern uint GetRawInputData(IntPtr h, uint cmd, byte[] d, ref uint size, uint head); [DllImport("user32")] public static extern bool GetLastInputInfo(ref LastInput i); [DllImport("user32")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l); [DllImport("user32")] public static extern short GetAsyncKeyState(int k); [DllImport("user32")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c); [DllImport("user32")] public static extern uint GetDpiForSystem();
    [DllImport("gdi32")] public static extern IntPtr CreateCompatibleDC(IntPtr h); [DllImport("gdi32")] public static extern IntPtr CreateDIBSection(IntPtr dc, ref Bmi b, uint u, out IntPtr bits, IntPtr s, uint o); [DllImport("gdi32")] public static extern IntPtr SelectObject(IntPtr dc, IntPtr o); [DllImport("gdi32")] public static extern bool DeleteObject(IntPtr o); [DllImport("gdi32")] public static extern bool DeleteDC(IntPtr o);
    [DllImport("kernel32", CharSet = CharSet.Unicode)] static extern IntPtr CreateWaitableTimerExW(IntPtr a, string name, uint how, uint access); [DllImport("kernel32")] static extern bool SetWaitableTimer(IntPtr h, ref long due, int every, IntPtr done, IntPtr arg, bool wake); [DllImport("kernel32")] static extern uint WaitForSingleObject(IntPtr h, uint ms);
    static readonly IntPtr fine = CreateWaitableTimerExW(IntPtr.Zero, null, 2, 0x1F0003); // Windows' fine timer: right to about half a millisecond, where Sleep can be 15 late
    public static void Nap(double seconds) { long due = -(long)(seconds * 1e7); if (due >= 0) return; if (fine == IntPtr.Zero || !SetWaitableTimer(fine, ref due, 0, IntPtr.Zero, IntPtr.Zero, false)) Thread.Sleep(Math.Max(1, (int)(seconds * 1000))); else WaitForSingleObject(fine, 1000); }
    [DllImport("dwmapi")] public static extern int DwmFlush(); [DllImport("shell32")] public static extern int SHQueryUserNotificationState(out int s); [DllImport("winmm")] public static extern uint timeBeginPeriod(uint ms); [DllImport("winmm")] public static extern uint timeEndPeriod(uint ms); [DllImport("kernel32")] public static extern bool SetProcessWorkingSetSize(IntPtr p, IntPtr a, IntPtr b);
}

/// When to move the cat: with the screen's own refresh, or by our own clock when Windows refreshes fewer than about 22 times a second (no monitor plugged in, some remote screens). Looks every five seconds whether the screen is back.
sealed class Pace {
    const double Slow = 0.045; readonly Func<double> now; readonly Func<int> flush; readonly Action<double> nap; readonly Action<Action> aside; double next, look; int late; volatile bool own; public bool Own { get { return own; } }
    public Pace(Func<double> now, Func<int> flush, Action<double> nap, Action<Action> aside) { this.now = now; this.flush = flush; this.nap = nap; this.aside = aside; }
    /// Waits for the next refresh or beat; true when a step is due.
    public bool Wait(double beat) {
        double a = now();
        if (own) { if (a > look) { look = a + 5; aside(Look); } if (next < a - beat) next = a; nap(next - a); next += beat; return true; }
        if (flush() != 0 || now() - a < 0.0005) nap(0.008); double n = now();
        if (n - a < Slow) late = 0; else if (++late == 3) { late = 0; own = true; look = n + 5; }
        if (n < next - 0.004) return false; next = Math.Max(next + beat, n); return true;
    }
    void Look() { int good = 0; for (int i = 0; i < 5; i++) { double a = now(); if (flush() == 0 && now() - a < Slow) good++; } if (good > 3) own = false; }
    /// Made-up screens: steps a second and the longest wait between two steps, second by second where the screen changes.
    public static string Test() {
        var o = new System.Text.StringBuilder(); Action<string, double, Func<double, double>> run = (name, beat, hz) => { double t = 100, last = 100; Func<int> screen = () => { double h = hz(t - 100); if (h == 0) return -1; t = (Math.Floor(t * h + 1e-6) + 1) / h; return 0; };
            var q = new Pace(() => t, screen, s => { if (s > 0) t += s + 0.0003; }, f => { double keep = t; f(); t = keep; }); foreach (int part in new[] { 0, 1, 2 }) { int n = 0; double end = 100 + (part + 1) * 10, gap = 0, from = end - 9; while (t < end) if (q.Wait(beat)) { if (t > from) { n++; gap = Math.Max(gap, t - last); } last = t; } o.AppendFormat(System.Globalization.CultureInfo.InvariantCulture, "{0,-22} {1:0.0} steps a second, longest wait {2:0.0} ms, own clock {3}\n", part == 0 ? name : "", n / 9.0, gap * 1000, q.own); } };
        run("60 Hz", 1 / 60.0, t => 60); run("144 Hz", 1 / 60.0, t => 144); run("30 Hz", 1 / 60.0, t => 30); run("13 Hz", 1 / 60.0, t => 12.8); run("60 Hz, light", 1 / 30.0, t => 60); run("13 Hz, light", 1 / 30.0, t => 12.8); run("no answer", 1 / 60.0, t => 0); run("60, 13, 60 Hz", 1 / 60.0, t => t < 10 || t > 20 ? 60 : 12.8); return o.ToString();
    }
}

/// A see-through picture on top of everything that the mouse goes through.
unsafe class Pane : NativeWindow {
    IntPtr dc, bitmap, old; public uint* bits; public int w, h; Win.P at = new Win.P(int.MinValue, 0); bool shown;
    public Pane() { CreateHandle(new CreateParams { Caption = "Cat Cursor", Style = unchecked((int)0x80000000), ExStyle = 0x80000 | 0x20 | 0x80 | 0x8 | 0x08000000, X = 0, Y = 0, Width = 1, Height = 1 }); }
    public void Size(int width, int height) { if (width <= w && height <= h) return; Free(); w = width; h = height; var b = new Win.Bmi { size = 40, w = w, h = -h, planes = 1, bits = 32 }; IntPtr p; dc = Win.CreateCompatibleDC(IntPtr.Zero); bitmap = Win.CreateDIBSection(dc, ref b, 0, out p, IntPtr.Zero, 0); if (bitmap == IntPtr.Zero) throw new Exception("no picture memory"); old = Win.SelectObject(dc, bitmap); bits = (uint*)p; }
    void Free() { if (dc == IntPtr.Zero) return; Win.SelectObject(dc, old); Win.DeleteObject(bitmap); Win.DeleteDC(dc); dc = IntPtr.Zero; }
    public void Show(int x, int y, int pw, int ph) { var a = new Win.P(x, y); var s = new Win.P(pw, ph); var z = new Win.P(0, 0); var b = new Win.Blend { alpha = 255, format = 1 }; Win.UpdateLayeredWindow(Handle, IntPtr.Zero, ref a, ref s, dc, ref z, 0, ref b, 2); at = a; Visible(true); }
    public void Move(int x, int y) { if (x == at.x && y == at.y) return; at = new Win.P(x, y); Win.SetWindowPos(Handle, IntPtr.Zero, x, y, 0, 0, 0x1 | 0x4 | 0x10 | 0x400 | 0x8); }
    public void Visible(bool on) { if (on == shown) return; shown = on; Win.ShowWindow(Handle, on ? 4 : 0); if (on) Top(); } public bool Shown { get { return shown; } } public Win.P At { get { return at; } }
    public void Top() { Win.SetWindowPos(Handle, new IntPtr(-1), 0, 0, 0, 0, 0x1 | 0x2 | 0x10 | 0x400); }
}

[ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class Speakers { }
[Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IDevices { int a(); [PreserveSig] int GetDefaultAudioEndpoint(int flow, int role, out IDevice d); }
[Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IDevice { [PreserveSig] int Activate(ref Guid id, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); }
[Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IVolume { int a(); int b(); int c(); int d(); int e(); int f(); [PreserveSig] int GetMasterVolumeLevelScalar(out float v); int g(); int h(); int i(); int j(); int k(); [PreserveSig] int GetMute(out bool m); }

class App : NativeWindow {
    static readonly string Home = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), Args("--home") ?? "CatCursor"), Me = Assembly.GetExecutingAssembly().Location;
    static string Args(string n) { var a = Environment.GetCommandLineArgs(); int i = Array.IndexOf(a, n); return i > 0 && i + 1 < a.Length ? a[i + 1] : null; } static bool Has(string n) { return Environment.GetCommandLineArgs().Contains(n); }
    static byte[] Res(string n) { using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream(n)) { var d = new byte[s.Length]; s.Read(d, 0, d.Length); return d; } }
    static readonly Stopwatch watch = Stopwatch.StartNew(); static double Now { get { return watch.Elapsed.TotalSeconds + 100; } }

    readonly Dictionary<string, string> set = new Dictionary<string, string> { { "on", "1" }, { "coat", "black" }, { "scale", "0.7" }, { "sound", "0" }, { "real", "1" }, { "typing", "1" }, { "laser", "1" }, { "mode", "smooth" } };
    bool Is(string k) { return set[k] == "1"; } string File_ { get { return Path.Combine(Home, "settings.txt"); } } void Keep(string k, string v) { set[k] = v; try { Directory.CreateDirectory(Home); File.WriteAllLines(File_, set.Select(p => p.Key + "=" + p.Value)); } catch (IOException) { } }
    Mind cat; Pane body, dot; Sprites sprites; Process painter; NotifyIcon tray; string wanted = "", humming = ""; double scale, unit; bool light, away, faded, plain = true, blank, busy, posted, menuOpen, down, dragging, muted, dotOnTop; Who who; int picture = -1, steps; double volume = -1;
    Win.P last = new Win.P(int.MinValue, 0), downAt; int lastMouse; double lastMove, stepped, looked, fromX, fromY, floorX, floorY; double offX, offY; Rectangle area; readonly System.Windows.Forms.Timer clock = new System.Windows.Forms.Timer(), check = new System.Windows.Forms.Timer(); readonly ManualResetEvent run = new ManualResetEvent(false); System.Media.SoundPlayer player; double crySince = -9;
    readonly bool driven = Has("--drive"), still = Has("--still"); double born = Now; IVolume speaker; bool On { get { return Is("on"); } } bool Live { get { return On && !away && sprites != null; } }

    App() {
        CreateHandle(new CreateParams { Caption = "Cat Cursor control" }); foreach (var l in File.Exists(File_) ? File.ReadAllLines(File_) : new string[0]) { int i = l.IndexOf('='); if (i > 0 && set.ContainsKey(l.Substring(0, i))) set[l.Substring(0, i)] = l.Substring(i + 1); }
        cat = new Mind(); Settings(); body = new Pane(); dot = new Pane(); Laser(); MakeTray(); area = SystemInformation.VirtualScreen; cat.w = area.Width; cat.h = area.Height; var p = Spot; cat.Wake(p.x - area.X, p.y - area.Y, Now);
        cat.voice = n => { if (Is("sound")) Say(n); }; cat.hum = n => { humming = n; if (Is("sound")) Hum(); };
        var d = new[] { new Win.RawDevice { page = 1, usage = 2, flags = 0x100, window = Handle } }; Win.RegisterRawInputDevices(d, 1, (uint)Marshal.SizeOf(d[0])); if (!driven) Win.RegisterHotKey(Handle, 1, 0x4000 | 1 | 2 | 4, 'C');
        clock.Tick += (s, e) => { clock.Stop(); Step(); }; check.Interval = 250; check.Tick += (s, e) => Check(); check.Start(); new Thread(Beat) { IsBackground = true, Priority = ThreadPriority.AboveNormal }.Start();
        Microsoft.Win32.SystemEvents.SessionSwitch += (s, e) => { if (e.Reason == Microsoft.Win32.SessionSwitchReason.SessionLock || e.Reason == Microsoft.Win32.SessionSwitchReason.ConsoleDisconnect) { away = true; Apply(); } else if (e.Reason == Microsoft.Win32.SessionSwitchReason.SessionUnlock || e.Reason == Microsoft.Win32.SessionSwitchReason.ConsoleConnect || e.Reason == Microsoft.Win32.SessionSwitchReason.RemoteConnect) { away = false; Apply(); } };
        Microsoft.Win32.SystemEvents.DisplaySettingsChanged += (s, e) => { area = SystemInformation.VirtualScreen; cat.w = area.Width; cat.h = area.Height; Awake(); }; Application.ApplicationExit += (s, e) => Leave(); Dress(); Apply();
    }
    void Settings() { scale = double.Parse(set["scale"], System.Globalization.CultureInfo.InvariantCulture); unit = scale * 1.35 * Win.GetDpiForSystem() / 96; light = set["mode"] == "light"; who = Sheet.who.FirstOrDefault(w => w.key == set["coat"]) ?? Sheet.who[0]; cat.size = unit; }
    void Leave() { Arrow(true); if (painter != null) try { painter.Kill(); } catch (InvalidOperationException) { } tray.Visible = false; }

    // ---- the pictures: drawn once per character and size, by a second copy of this program, and kept in AppData
    static string closet; static string Closet { get { if (closet == null) { ulong h = 14695981039346656037; foreach (byte b in File.ReadAllBytes(Me)) h = (h ^ b) * 1099511628211; string all = Path.Combine(Home, "pictures"); closet = Path.Combine(all, h.ToString("x")); if (Directory.Exists(all)) foreach (var d in Directory.GetDirectories(all)) if (d != closet) try { Directory.Delete(d, true); } catch (IOException) { } Directory.CreateDirectory(closet); } return closet; } }
    void Dress() {
        string px = unit.ToString("0.000", System.Globalization.CultureInfo.InvariantCulture), name = who.key + "-" + px, file = Path.Combine(Closet, name + ".cat"); wanted = name; if (painter != null) { try { painter.Kill(); } catch (InvalidOperationException) { } painter = null; } Tell(null);
        if (File.Exists(file)) { var was = sprites; sprites = new Sprites(file); body.Size(sprites.w, sprites.h); picture = -1; if (was != null) was.Dispose(); else Apply(); Awake(); return; }
        var p = new Process(); p.StartInfo = new ProcessStartInfo(Me, "--paint " + who.key + " " + px + " \"" + file + "\"") { UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true }; p.EnableRaisingEvents = true; Tell("0%"); painter = p; if (sprites == null) tray.ShowBalloonTip(5000, "Cat Cursor", "Drawing " + who.name + ". This takes up to a minute, only the first time. The arrow turns into the cat when it is ready.", ToolTipIcon.Info);
        p.OutputDataReceived += (s, e) => { if (e.Data != null && e.Data.EndsWith("%")) Later(() => { if (wanted == name && painter != null) Tell(e.Data); }); }; p.Exited += (s, e) => { int code = p.ExitCode; Later(() => { if (wanted != name) return; painter = null; Tell(null); if (code == 0 && File.Exists(file)) Dress(); else { tray.Text = "Cat Cursor could not draw this one. Choose another."; tray.ShowBalloonTip(4000, "Cat Cursor", tray.Text, ToolTipIcon.Warning); } }); };
        p.Start(); p.BeginOutputReadLine();
    }
    readonly Queue<Action> later = new Queue<Action>(); void Later(Action a) { lock (later) later.Enqueue(a); Win.PostMessage(Handle, 0x8002, IntPtr.Zero, IntPtr.Zero); }
    void Tell(string t) { if (tray != null) tray.Text = t == null ? "Cat Cursor" : "Cat Cursor: drawing " + who.name + ", " + t; }

    // ---- the beat: while something moves, with the screen's refresh or our own clock (at most 60 a second, 30 when light); otherwise a slow timer
    readonly Pace pace = new Pace(() => Now, Win.DwmFlush, Win.Nap, f => ThreadPool.QueueUserWorkItem(_ => f())); double gap; bool flowing; // gap: the longest wait between two steps since the last line in the log
    void Beat() { while (true) { run.WaitOne(); if (pace.Wait(light ? 1 / 30.0 : 1 / 60.0) && !posted) { posted = true; Win.PostMessage(Handle, 0x8001, IntPtr.Zero, IntPtr.Zero); } } }
    void Awake() { if (!Live || faded || busy) return; busy = true; clock.Stop(); run.Set(); }
    void Calm(double next) { busy = flowing = false; run.Reset(); clock.Stop(); if (next > 0) { clock.Interval = Math.Max(10, (int)(next * 1000)); clock.Start(); } }
    void Tick() { posted = false; if (!busy) return; Moved(Spot); double t = Now - stepped, period = light ? 1 / 15.0 : 1 / 60.0, beat = light ? 1 / 30.0 : 1 / 60.0; if (t > period - 0.007) { if (flowing) gap = Math.Max(gap, t); flowing = true; Step(); } else Put(Math.Min(1, (t + beat) / period)); }
    Win.P Spot { get { Win.P p; if (!driven && !still) { Win.GetCursorPos(out p); return p; } var s = Screen.PrimaryScreen.Bounds; if (still) return new Win.P(s.X + s.Width / 2, s.Y + s.Height / 2);
        double t = Now - born, n = Math.Floor(t / 1.1), u = Math.Min(1, (t / 1.1 - n) * 1.35), e = u * u * (3 - 2 * u); Func<double, double> X = k => s.X + s.Width * (0.5 + 0.38 * Math.Sin(k * 2.4)), Y = k => s.Y + s.Height * (0.5 + 0.34 * Math.Cos(k * 1.7)); return new Win.P((int)(X(n) + (X(n + 1) - X(n)) * e), (int)(Y(n) + (Y(n + 1) - Y(n)) * e)); } }
    unsafe void Step() {
        if (!Live || faded) { Calm(-1); return; } double now = Now; stepped = now; steps++; bool glide; double next = cat.Step(now, out glide);
        if (Math.Abs(cat.x - floorX) + Math.Abs(cat.y - floorY) > 280) { fromX = cat.x; fromY = cat.y; } else { fromX = floorX; fromY = floorY; } floorX = cat.x; floorY = cat.y; double f = glide && light ? 0.5 : 1;
        if (cat.picture != picture) { picture = cat.picture; var r = sprites.Draw(picture, body.bits, body.w); double k = unit / sprites.px; offX = r[0] * k; offY = r[1] * k; if (!body.Shown) dotOnTop = false; body.Show(X(f), Y(f), r[2], r[3]); } else Put(f); if (!body.Shown) body.Visible(true); if (body.Shown && dot.Shown && !dotOnTop) { dot.Top(); dotOnTop = true; } Shape();
        if (menuOpen || next == 0) Awake(); else Calm(next);
    }
    int X(double f) { return (int)Math.Round(area.X + fromX + (floorX - fromX) * f + offX); } int Y(double f) { return (int)Math.Round(area.Y + fromY + (floorY - fromY) * f + offY); } void Put(double f) { body.Move(X(f), Y(f)); }

    // ---- the hand. Raw mouse messages need no permission and no hook, and cost nothing while the mouse rests
    protected override void WndProc(ref Message m) {
        if (m.Msg == 0x8001) { Tick(); return; } if (m.Msg == 0x8002) { while (true) { Action a; lock (later) { if (later.Count == 0) return; a = later.Dequeue(); } a(); } } if (m.Msg == 0x312) { Toggle(); return; }
        if (m.Msg == 0xFF) { lastMouse = Environment.TickCount; uint n = 64; var d = new byte[64]; int head = 8 + 2 * IntPtr.Size; if (!driven && Win.GetRawInputData(m.LParam, 0x10000003, d, ref n, (uint)head) != uint.MaxValue && Live) { int b = BitConverter.ToUInt16(d, head + 4); var p = Spot; if (p.x != last.x || p.y != last.y) Moved(p); if ((b & 1) != 0) { down = true; downAt = p; Press(0, p); } if ((b & 4) != 0) Press(1, p); if ((b & 16) != 0) Press(2, p); if ((b & 2) != 0) { down = false; if (dragging) { dragging = false; cat.Drop(Now); Awake(); } } if ((b & 0xC00) != 0) { Unfade(); cat.Scroll(Now); Awake(); } } }
        base.WndProc(ref m);
    }
    void Press(int b, Win.P p) { Unfade(); lastMove = Now; cat.Dot(p.x - area.X, p.y - area.Y, Now); cat.Press(b, Now); Awake(); }
    void Moved(Win.P p) { if (!Live || p.x == last.x && p.y == last.y) return; if (down && !dragging && Math.Abs(p.x - downAt.x) + Math.Abs(p.y - downAt.y) > 14) { dragging = true; cat.Grab(); } last = p; lastMove = Now; Unfade(); Aim(); cat.Dot(p.x - area.X, p.y - area.Y, Now); Awake(); }

    // ---- the laser dot
    void Aim() { bool on = Live && !faded && Is("laser") && (plain || !Is("real")); if (on) dot.Move(last.x - dot.w / 2, last.y - dot.h / 2); if (on != dot.Shown) dotOnTop = false; dot.Visible(on); }
    unsafe void Laser() {
        int n = (int)(26 * Win.GetDpiForSystem() / 96.0) | 1; dot.Size(n, n); using (var b = new Bitmap(n, n, n * 4, PixelFormat.Format32bppPArgb, (IntPtr)dot.bits)) using (var g = Graphics.FromImage(b)) { g.SmoothingMode = SmoothingMode.AntiAlias; g.PixelOffsetMode = PixelOffsetMode.HighQuality; float k = n / 26f; using (var path = new GraphicsPath()) { path.AddEllipse(0, 0, n, n); using (var glow = new PathGradientBrush(path)) { glow.InterpolationColors = new ColorBlend { Positions = new[] { 0f, 0.5f, 0.75f, 1f }, Colors = new[] { Color.FromArgb(0, 255, 13, 26), Color.FromArgb(71, 255, 13, 26), Color.FromArgb(191, 255, 13, 26), Color.FromArgb(191, 255, 13, 26) } }; g.FillEllipse(glow, 0, 0, n, n); } }
            using (var red = new SolidBrush(Color.FromArgb(245, 5, 20))) g.FillEllipse(red, 9.2f * k, 9.2f * k, 7.6f * k, 7.6f * k); using (var hot = new SolidBrush(Color.FromArgb(255, 237, 230))) g.FillEllipse(hot, 11.3f * k, 11.3f * k, 3.4f * k, 3.4f * k); } dot.Show(-1000, -1000, n, n); dot.Visible(false);
    }
    // ---- the arrow: an empty picture takes the place of arrow and hand. A small guard puts them back if this program dies
    static readonly uint[] arrows = { 32512, 32649, 32650 }, others = { 32513, 32642, 32643, 32644, 32645, 32646, 32515 }; Process guard;
    void Arrow(bool show) { if (driven || still || show != blank) return; if (show) { Win.SystemParametersInfo(0x57, 0, IntPtr.Zero, 0); blank = false; } else { Guard(); foreach (uint id in Is("real") ? arrows : arrows.Concat(others)) { var and = new byte[128]; for (int i = 0; i < 128; i++) and[i] = 255; Win.SetSystemCursor(Win.CreateCursor(IntPtr.Zero, 0, 0, 32, 32, and, new byte[128]), id); } blank = true; } }
    void Guard() { if (guard != null && !guard.HasExited) return; try { string g = Path.Combine(Home, "CatGuard.exe"); Directory.CreateDirectory(Home); if (!File.Exists(g) || new FileInfo(g).Length != new FileInfo(Me).Length || File.GetLastWriteTimeUtc(g) != File.GetLastWriteTimeUtc(Me)) File.Copy(Me, g, true); guard = Process.Start(new ProcessStartInfo(g, "--guard " + Process.GetCurrentProcess().Id) { UseShellExecute = false, CreateNoWindow = true }); } catch (Exception) { guard = Process.Start(new ProcessStartInfo(Me, "--guard " + Process.GetCurrentProcess().Id) { UseShellExecute = false }); } }
    readonly IntPtr arrow = Win.LoadCursor(IntPtr.Zero, (IntPtr)32512), hand = Win.LoadCursor(IntPtr.Zero, (IntPtr)32649);
    void Shape() { var i = new Win.CursorInfo { size = Marshal.SizeOf(typeof(Win.CursorInfo)) }; if (driven || still || !Win.GetCursorInfo(ref i)) return; bool p = i.cursor == arrow || i.cursor == hand || i.cursor == IntPtr.Zero; if (p != plain) { plain = p; Aim(); } }

    // ---- four times a second
    void Check() {
        if (!Live) return; Moved(Spot); Shape(); if (busy && Now - stepped > 0.5) { posted = false; Step(); } Volume(); double rest = Now - lastMove; if (still || driven) return;
        if (!faded && rest > 0.4 && Is("typing")) { var i = new Win.LastInput { size = 8 }; Win.GetLastInputInfo(ref i); int age = Environment.TickCount - (int)i.time; if (age < Math.Min(rest, 1) * 1000 && (int)i.time - lastMouse > 40) Fade(); }
        if (!faded && rest > 3 && (looked < lastMove || Now - looked > 5)) { looked = Now; body.Top(); dot.Top(); int s; if (Win.SHQueryUserNotificationState(out s) == 0 && (s == 2 || s == 3 || s == 4)) Fade(); }
    }
    void Fade() { faded = true; Calm(-1); body.Visible(false); Hush(); Aim(); } void Unfade() { if (faded) { faded = false; Aim(); Awake(); } }
    void Volume() { try { if (speaker == null) { IDevice d; object o; var id = typeof(IVolume).GUID; if (((IDevices)new Speakers()).GetDefaultAudioEndpoint(0, 1, out d) != 0 || d.Activate(ref id, 23, IntPtr.Zero, out o) != 0) return; speaker = (IVolume)o; } float v; bool q; if (speaker.GetMasterVolumeLevelScalar(out v) != 0 || speaker.GetMute(out q) != 0) { speaker = null; return; } if (volume >= 0 && (Math.Abs(v - volume) > 0.001 || q != muted)) { bool loud = q == muted ? v > volume : !q; Unfade(); cat.Call(loud); Awake(); } volume = v; muted = q; } catch (Exception) { speaker = null; } }

    // ---- sounds: one at a time
    void Say(string n) { double gap = n == "meow" ? 0.7 : n == "mew" ? 0.35 : 0.04; if (Now - crySince < gap) return; crySince = Now; Play(n == "pat" ? Voice.Wav(Voice.Pat(), 0.4) : Voice.Wav(Voice.Cry(who.kind, n == "meow", who.voice), 0.6), false); } void Hum() { if (humming == "") { if (Now - crySince > 1) Hush(); return; } Play(Voice.Wav(Voice.Purr(who.voice, humming == "snore"), humming == "snore" ? 0.15 : 0.4), true); }
    void Play(byte[] w, bool loop) { Hush(); player = new System.Media.SoundPlayer(new MemoryStream(w)); player.Load(); if (loop) player.PlayLooping(); else player.Play(); } void Hush() { if (player != null) { player.Stop(); player.Dispose(); player = null; } }

    // ---- the menu
    void MakeTray() {
        tray = new NotifyIcon { Text = "Cat Cursor", Visible = true, Icon = new Icon(new MemoryStream(Res("cat.ico")), SystemInformation.SmallIconSize) }; var m = new ContextMenuStrip(); tray.ContextMenuStrip = m; m.Opening += (s, e) => { Fill(m); e.Cancel = false; menuOpen = true; Awake(); }; m.Closed += (s, e) => menuOpen = false; tray.MouseClick += (s, e) => { if (e.Button == MouseButtons.Left) Toggle(); }; Fill(m);
    }
    static Bitmap faces; static readonly string[] group = { "Cats", "Sticker cats", "Animals", "Storybook" };
    void Fill(ContextMenuStrip m) {
        m.Items.Clear(); if (faces == null) faces = new Bitmap(new MemoryStream(Res("menu-cats.png"))); Func<ToolStripItemCollection, string, bool, Action, ToolStripMenuItem> add = (to, t, on, go) => { var i = new ToolStripMenuItem(t) { Checked = on }; if (go != null) i.Click += (s, e) => go(); to.Add(i); return i; }; Action line = () => m.Items.Add(new ToolStripSeparator());
        add(m.Items, "Cat cursor", On, Toggle).ShortcutKeyDisplayString = "Ctrl+Alt+Shift+C"; line(); int n = 0;
        foreach (var g in group) { var sub = add(m.Items, g, who.group == g, null); var drop = (ToolStripDropDownMenu)sub.DropDown; drop.ImageScalingSize = new Size(38, 32); foreach (var w in Sheet.who.Where(x => x.group == g)) { var c = w; var i = add(sub.DropDownItems, w.name, false, () => { Keep("coat", c.key); Settings(); Dress(); }); i.Image = faces.Clone(new Rectangle(0, 64 * n++, 75, 64), PixelFormat.Format32bppArgb); if (w == who) i.Font = new Font(i.Font, FontStyle.Bold); } }
        line(); foreach (var z in new[] { "Small|0.45", "Medium|0.7", "Large|1.16" }) { var p = z.Split('|'); add(m.Items, p[0], set["scale"] == p[1], () => { Keep("scale", p[1]); Settings(); Dress(); }); } line(); foreach (var z in new[] { "Smooth (full performance)|smooth", "Light (least power)|light" }) { var p = z.Split('|'); add(m.Items, p[0], set["mode"] == p[1], () => { Keep("mode", p[1]); Settings(); Awake(); }); } line();
        foreach (var z in new[] { "Laser dot|laser", "Sound|sound", "Show text and resize pointers|real", "Hide while typing|typing" }) { var p = z.Split('|'); add(m.Items, p[0], Is(p[1]), () => { Arrow(true); Keep(p[1], Is(p[1]) ? "0" : "1"); if (!Is("sound")) Hush(); else Hum(); Apply(); }); }
        var tricks = add(m.Items, "Tricks", false, null); foreach (var z in new[] { "Speak|meow", "Purr|purr", "Dance|dance", "Roll over|roll", "Stretch|stretch", "Wash|wash", "Pounce|pounce", "Chase its tail|chase", "Sleep|sleep" }) { var p = z.Split('|'); add(tricks.DropDownItems, p[0], false, () => { Unfade(); cat.Play(p[1]); Awake(); }); } line();
        using (var k = Microsoft.Win32.Registry.CurrentUser.OpenSubKey(Run)) { bool at = k != null && k.GetValue("CatCursor") != null; add(m.Items, "Open at login", at, () => { using (var r = Microsoft.Win32.Registry.CurrentUser.CreateSubKey(Run)) if (at) r.DeleteValue("CatCursor", false); else r.SetValue("CatCursor", "\"" + Me + "\""); }); } add(m.Items, "Quit Cat Cursor", false, Application.Exit);
    }
    const string Run = @"Software\Microsoft\Windows\CurrentVersion\Run"; void Toggle() { Keep("on", On ? "0" : "1"); Apply(); }
    void Apply() { if (Live) { faded = false; last = new Win.P(int.MinValue, 0); lastMove = Now; Arrow(false); Moved(Spot); Aim(); Awake(); } else { Arrow(true); body.Visible(false); Hush(); Aim(); Calm(-1); } if (tray != null && painter == null) tray.Text = On ? "Cat Cursor" : "Cat Cursor (off)"; }
    public string State { get { return string.Format(System.Globalization.CultureInfo.InvariantCulture, "who {0} on {1} live {2} faded {3} plain {4} blank {5} busy {6} clip {7} picture {8} steps {9} cat {10:0},{11:0} dot {12},{13} shown {14}/{15} dragging {16} own clock {17} longest wait {18:0.0} ms", who.key, On, Live, faded, plain, blank, busy, cat.name, picture, steps, cat.x + area.X, cat.y + area.Y, last.x, last.y, body.Shown, dot.Shown, dragging, pace.Own, gap * 1000); } }

    [STAThread] static int Main(string[] a) {
        Sheet.Load(System.Text.Encoding.UTF8.GetString(Res("who.txt"))); var inv = System.Globalization.CultureInfo.InvariantCulture;
        if (a.Length > 3 && a[0] == "--paint") { try { Process.GetCurrentProcess().PriorityClass = ProcessPriorityClass.BelowNormal; Gpu.Everything(Sheet.who.First(w => w.key == a[1]), float.Parse(a[2], inv), a[3], Res("cat.cso")); return 0; } catch (Exception e) { Console.WriteLine("FAILED " + e.Message); return 1; } }
        if (a.Length > 1 && a[0] == "--guard") { try { Process.GetProcessById(int.Parse(a[1])).WaitForExit(); } catch (ArgumentException) { } Win.SystemParametersInfo(0x57, 0, IntPtr.Zero, 0); return 0; }
        if (a.Length > 3 && a[0] == "--poses") { using (var f = new BinaryWriter(File.Create(a[3]))) for (int i = 0; i < Sheet.pictures; i++) { var b = Moves.Picture(i, Sheet.who.First(w => w.key == a[1]), float.Parse(a[2], inv)); foreach (float v in b.v) f.Write(v); f.Write(b.left); f.Write(b.top); f.Write(b.w); f.Write(b.h); } return 0; }
        if (a.Length > 1 && a[0] == "--pace") { File.WriteAllText(a[1], Pace.Test()); return 0; }
        if (a.Length > 1 && a[0] == "--trace") { File.WriteAllText(a[1], Trace()); return 0; }
        bool first; using (var one = new Mutex(true, "CatCursor" + (Args("--home") ?? ""), out first)) {
            if (!first) return 0; Win.SetProcessDpiAwarenessContext(new IntPtr(-4)); Win.timeBeginPeriod(1); Application.EnableVisualStyles(); if (!Has("--drive") && !Has("--still")) Win.SystemParametersInfo(0x57, 0, IntPtr.Zero, 0); var app = new App(); string log = Args("--log");
            if (log != null) { var t = new System.Windows.Forms.Timer { Interval = 200 }; t.Tick += (s, e) => { try { File.AppendAllText(log, Now.ToString("0.000", inv) + " " + app.State + "\n"); app.gap = 0; string cmd = log + ".do"; if (File.Exists(cmd)) { var c = File.ReadAllText(cmd).Trim(); File.Delete(cmd); if (c == "quit") Application.Exit(); else if (c == "toggle") app.Toggle(); else if (c == "menu") { app.Fill(app.tray.ContextMenuStrip); app.tray.ContextMenuStrip.Show(300, 60); } else if (c.StartsWith("open ")) ((ToolStripMenuItem)app.tray.ContextMenuStrip.Items.Cast<ToolStripItem>().First(i => i.Text == c.Substring(5))).ShowDropDown(); else if (c == "close") app.tray.ContextMenuStrip.Close(); else if (c.StartsWith("mode ")) { app.Keep("mode", c.Substring(5)); app.Settings(); app.Awake(); } else if (c.StartsWith("coat ")) { app.Keep("coat", c.Substring(5)); app.Settings(); app.Dress(); } else { app.Unfade(); app.cat.Play(c); app.Awake(); } } } catch (IOException) { } }; t.Start(); }
            Application.Run(); return 0; }
    }
    /// The same made-up afternoon as `mindtest trace`: must give the same numbers.
    static string Trace() { var o = new System.Text.StringBuilder(); var m = new Mind { size = 0.945 }; double now = 100; m.Wake(800, 500, now); for (int i = 0; i < 2400; i++) { now += 1 / 60.0; double t = i / 60.0; if (t < 12 || t > 20 && t < 26) m.Dot(800 + 500 * Math.Sin(t * 1.3) * Math.Min(1, t), 500 + 260 * Math.Sin(t * 2.1), now); if (i == 780) m.Press(0, now); if (i == 795) m.Press(0, now); if (i == 850) m.Press(1, now); if (i == 900) m.Press(2, now); if (i == 1000) m.Grab(); if (i == 1060) m.Drop(now); if (i > 1080 && i < 1120) m.Scroll(now); if (i == 1700) m.Call(true); if (i == 1800) m.Play("sleep"); if (i == 2100) m.Play("dance"); bool g; double n = m.Step(now, out g); o.Append(string.Format(System.Globalization.CultureInfo.InvariantCulture, "{0} {1} {2:0.000} {3:0.000} {4:0.000} {5}\n", m.name, m.picture, m.x, m.y, n, g ? 1 : 0)); } return o.ToString(); }
}
