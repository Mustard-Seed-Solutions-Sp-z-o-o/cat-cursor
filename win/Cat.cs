// The cat's body and moves for Windows: a line by line copy of src/Moves.swift and src/Mind.swift. test/compare.sh checks that both give the same numbers.
using System; using System.Collections.Generic; using System.Globalization; using System.IO; using System.Linq; using System.Text;

public struct V3 {
    public float x, y, z; public V3(float a, float b, float c) { x = a; y = b; z = c; }
    public static V3 operator +(V3 a, V3 b) { return new V3(a.x + b.x, a.y + b.y, a.z + b.z); } public static V3 operator -(V3 a, V3 b) { return new V3(a.x - b.x, a.y - b.y, a.z - b.z); } public static V3 operator *(V3 a, float k) { return new V3(a.x * k, a.y * k, a.z * k); }
    public static float Dot(V3 a, V3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; } public float Len { get { return (float)Math.Sqrt(x * x + y * y + z * z); } } public V3 Unit { get { return this * (1 / Len); } }
}
public struct M3 {
    public V3 a, b, c; public M3(V3 p, V3 q, V3 r) { a = p; b = q; c = r; } public static V3 operator *(M3 m, V3 v) { return m.a * v.x + m.b * v.y + m.c * v.z; } public static M3 operator *(M3 m, M3 n) { return new M3(m * n.a, m * n.b, m * n.c); }
}
public class Fx { public V3 at; public float size, kind, alpha, turn; public Fx(V3 p, float s, float k, float a, float t) { at = p; size = s; kind = k; alpha = a; turn = t; } }

public class Clip { public string name; public int frames, start; public double seconds; public bool loops; public double[] headings; }
public class Who { public string group, name, key, kind; public double voice; public float[] tail, coat; }
public static class Sheet {
    public static List<Clip> clips = new List<Clip>(); public static Dictionary<string, Clip> named = new Dictionary<string, Clip>(); public static List<Who> who = new List<Who>(); public static int pictures; public const double Reach = 26;
    static float[] F(string s) { return s.Split(' ').Select(x => float.Parse(x, CultureInfo.InvariantCulture)).ToArray(); }
    public static void Load(string text) {
        bool people = false; foreach (var raw in text.Split('\n')) { var l = raw.Trim(); if (l == "clips" || l == "") continue; if (l == "who") { people = true; continue; } var p = l.Split('|');
            if (!people) { var c = new Clip { name = p[0], frames = int.Parse(p[1]), seconds = double.Parse(p[2], CultureInfo.InvariantCulture), loops = p[3] == "true", headings = p[4].Split(' ').Select(x => double.Parse(x, CultureInfo.InvariantCulture)).ToArray(), start = pictures }; pictures += c.frames * c.headings.Length; clips.Add(c); named[c.name] = c; }
            else who.Add(new Who { group = p[0], name = p[1], key = p[2], voice = double.Parse(p[3], CultureInfo.InvariantCulture), kind = p[4], tail = F(p[5]), coat = F(p[6]) }); }
    }
}

public class Pose {
    public V3 pelvis = new V3(0, 21, -13), mid = new V3(0, 19.5f, -1), chest = new V3(0, 22, 11), head = new V3(0, 42, 21), at;
    public V3[] paws = { new V3(6.8f, 0, 14), new V3(-6.8f, 0, 14), new V3(7.4f, 0, -14), new V3(-7.4f, 0, -14) }; public float[] pawPitch = { 0, 0, 0, 0 };
    public float belly = 13.4f, headYaw, headPitch, headRoll, tailUp = 1.15f, tailSide, tailCurl = 0.05f, tailBend, tailWave, tailPhase, tailTip, open = 1, happy, dizzy = -1, pupil = 1, lookX, lookY, mouth, blush, earL, earR, earOut, yaw, pitch, roll, pivot; public List<Fx> fx = new List<Fx>();
    public Pose Copy() { var p = (Pose)MemberwiseClone(); p.paws = (V3[])paws.Clone(); p.pawPitch = (float[])pawPitch.Clone(); p.fx = new List<Fx>(fx); return p; }
    static float M(float a, float b, float t) { return a + (b - a) * t; } static V3 M(V3 a, V3 b, float t) { return a + (b - a) * t; }
    public static Pose Mix(Pose a, Pose b, float t) {
        var p = a.Copy(); p.belly = M(a.belly, b.belly, t); p.headYaw = M(a.headYaw, b.headYaw, t); p.headPitch = M(a.headPitch, b.headPitch, t); p.headRoll = M(a.headRoll, b.headRoll, t); p.tailUp = M(a.tailUp, b.tailUp, t); p.tailSide = M(a.tailSide, b.tailSide, t); p.tailCurl = M(a.tailCurl, b.tailCurl, t); p.tailBend = M(a.tailBend, b.tailBend, t); p.tailWave = M(a.tailWave, b.tailWave, t); p.tailPhase = M(a.tailPhase, b.tailPhase, t); p.tailTip = M(a.tailTip, b.tailTip, t);
        p.open = M(a.open, b.open, t); p.pupil = M(a.pupil, b.pupil, t); p.lookX = M(a.lookX, b.lookX, t); p.lookY = M(a.lookY, b.lookY, t); p.mouth = M(a.mouth, b.mouth, t); p.blush = M(a.blush, b.blush, t); p.earL = M(a.earL, b.earL, t); p.earR = M(a.earR, b.earR, t); p.earOut = M(a.earOut, b.earOut, t); p.pitch = M(a.pitch, b.pitch, t); p.roll = M(a.roll, b.roll, t); p.pivot = M(a.pivot, b.pivot, t);
        p.pelvis = M(a.pelvis, b.pelvis, t); p.mid = M(a.mid, b.mid, t); p.chest = M(a.chest, b.chest, t); p.head = M(a.head, b.head, t); p.at = M(a.at, b.at, t); for (int i = 0; i < 4; i++) { p.paws[i] = M(a.paws[i], b.paws[i], t); p.pawPitch[i] = M(a.pawPitch[i], b.pawPitch[i], t); }
        p.happy = t < 0.5f ? a.happy : b.happy; p.dizzy = t < 0.5f ? a.dizzy : b.dizzy; p.fx = t < 0.5f ? a.fx : b.fx; return p;
    }
}

public static class Moves {
    const float pi = (float)Math.PI, tau = pi * 2; static V3 V(float x, float y, float z) { return new V3(x, y, z); }
    static float sin(float x) { return (float)Math.Sin(x); } static float cos(float x) { return (float)Math.Cos(x); } static float pow(float a, float b) { return (float)Math.Pow(a, b); } static float max(float a, float b) { return Math.Max(a, b); }
    static float ease(float a, float b, float x) { float t = Math.Min(1, Math.Max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); } static float bump(float a, float b, float x) { float t = Math.Min(1, Math.Max(0, (x - a) / (b - a))); return pow(sin(t * pi), 2); } static float blend(float a, float b, float t) { return a + (b - a) * t; }
    static M3 turnY(float a) { return new M3(V(cos(a), 0, -sin(a)), V(0, 1, 0), V(sin(a), 0, cos(a))); } static M3 turnX(float a) { return new M3(V(1, 0, 0), V(0, cos(a), sin(a)), V(0, -sin(a), cos(a))); } static M3 turnZ(float a) { return new M3(V(cos(a), sin(a), 0), V(-sin(a), cos(a), 0), V(0, 0, 1)); }
    public class Built { public float[] v = new float[56 * 4]; public int left, top, w, h; }
    static void Set(float[] v, int i, float a, float b, float c, float d) { v[i * 4] = a; v[i * 4 + 1] = b; v[i * 4 + 2] = c; v[i * 4 + 3] = d; }

    public static Built Build(Pose p, Who who, float heading, float px, int samples) {
        var o = new Built(); var v = o.v; float[] tail = who.tail, k = who.coat; float scarf = k[23 * 4], hat = k[23 * 4 + 3], tails = k[24 * 4 + 3], earLong = k[16 * 4], spikes = k[22 * 4 + 3];
        M3 R = turnY(heading + p.yaw) * turnX(p.pitch) * turnZ(p.roll), whole = turnY(heading + p.yaw); V3 up = V(0, p.pivot, 0); Func<V3, V3> W = q => R * (q - up) + up + whole * p.at;
        Action<int, V3, float> put = (i, q, r) => { var w = W(q); Set(v, i, w.x, w.y, w.z, r); }; Action<int, V3> dir = (i, q) => { var w = R * q; Set(v, i, w.x, w.y, w.z, 0); };
        put(2, p.pelvis, 13.2f); put(3, p.mid, p.belly); put(4, p.chest, 12.6f); put(5, p.chest + (p.head - p.chest) * 0.62f - V(0, 2, 0), 10.5f);
        V3 along = (p.chest - p.pelvis + V(0, 0, 1e-3f)).Unit, back = V(0, 1, 0) - along * along.y; if (back.Len < 0.35f) back = V(0, 0, -1) - along * -along.z; dir(6, back.Unit);
        for (int i = 0; i < 4; i++) {
            bool front = i < 2; float s = i % 2 == 0 ? 1 : -1, l1 = front ? 9 : 10, l2 = front ? 9 : 9.5f; V3 hip = front ? p.chest + V(s * 6.2f, -3.5f, 1) : p.pelvis + V(s * 6.8f, -3, 0), foot = p.paws[i] + V(0, 4.3f, -2);
            V3 d = foot - hip, u = (d + V(0, -1e-3f, 0)).Unit; float len = Math.Max(1, Math.Min(d.Len, l1 + l2 - 0.1f)), kk = (l1 * l1 - l2 * l2 + len * len) / (2 * len), h = (float)Math.Sqrt(Math.Max(0, l1 * l1 - kk * kk));
            V3 bend = V(s * 0.25f, 0, front ? -1 : 1); bend = bend - u * V3.Dot(bend, u); V3 knee = hip + u * kk + (bend + V(0, 1e-3f, 0)).Unit * h;
            put(7 + i, hip, front ? 6.6f : 8.2f); put(11 + i, knee, front ? 5.6f : 6.6f); put(15 + i, foot, 4.7f); float q = p.pawPitch[i]; dir(19 + i, V(s * 0.08f, -sin(q), cos(q)));
        }
        { V3 t = p.pelvis + V(0, 5.5f, -8.5f); float a = Math.Max(p.tailUp, tail[5]), b = p.tailSide * (tail[5] > 0 ? 0.25f : 1), bend = p.tailBend * (tail[5] > 0 ? 0.2f : 1), seg = 5.1f * tail[0];
          for (int i = 0; i < 10; i++) { float f = i / 9f; V3 w = W(t); float fat = f < 0.6f ? blend(tail[1], tail[2], ease(0, 0.6f, f)) : blend(tail[2], tail[3], ease(0.6f, 1, f)); w.y = max(w.y, fat - 0.2f); Set(v, 23 + i, w.x, w.y, w.z, fat);
            float wave = p.tailWave * sin(p.tailPhase - f * 3.4f) * f, u = a + p.tailTip * f * f; t += V(sin(b + wave) * cos(u), sin(u), -cos(b + wave) * cos(u)) * seg; a += p.tailCurl + tail[4]; b += bend; } }
        M3 H = R * turnY(p.headYaw) * turnX(p.headPitch) * turnZ(p.headRoll); V3 hc = W(p.head); Set(v, 33, hc.x, hc.y, hc.z, 0); Set(v, 34, H.a.x, H.a.y, H.a.z, 0); Set(v, 35, H.b.x, H.b.y, H.b.z, 0); Set(v, 36, H.c.x, H.c.y, H.c.z, 0);
        Set(v, 37, p.earL, p.earR, p.earOut, p.earOut); Set(v, 38, p.open, p.happy, p.dizzy, p.pupil); Set(v, 39, p.lookX, p.lookY, p.mouth, p.blush);
        float tilt = 24 * pi / 180, S = sin(tilt), K = cos(tilt), lx = 1e9f, ly = 1e9f, hx = -1e9f, hy = -1e9f; Action<float, float, float> see = (x, y, r) => { lx = Math.Min(lx, x - r); ly = Math.Min(ly, y - r); hx = Math.Max(hx, x + r); hy = Math.Max(hy, y + r); };
        for (int i = 2; i < 33; i++) { if (i == 6 || i >= 19 && i < 23) continue; float x = v[i * 4], y = v[i * 4 + 1], z = v[i * 4 + 2], r = v[i * 4 + 3]; see(x, y * K - z * S, r + 10 + (spikes > 0 || scarf > 0 ? 8 : 0) + (tails > 1 && i > 24 ? 42 : 0)); see(x, 0 * K - z * S, r + 13); }
        see(hc.x, hc.y * K - hc.z * S, Math.Max(hat > 0 ? 50 : 42, 26 + 18 * earLong));
        for (int i = 0; i < p.fx.Count && i < 8; i++) { var f = p.fx[i]; var g = whole * f.at; float x = g.x, y = g.y * K - g.z * S; Set(v, 40 + i, x, y, f.size, f.alpha > 0.02f ? f.kind : 0); Set(v, 48 + i, f.alpha, f.turn, 0, 0); if (f.alpha > 0.02f) see(x, y, f.size * 1.6f + 2); }
        o.left = (int)Math.Floor(lx * px); o.top = (int)Math.Floor(-hy * px); o.w = (int)Math.Ceiling(hx * px) - o.left; o.h = (int)Math.Ceiling(-ly * px) - o.top; Set(v, 0, S, K, px, samples); Set(v, 1, o.left / px, -o.top / px, o.w, o.h); return o;
    }

    static readonly Pose stand = new Pose(), sitting = MakeSit(), loafing = MakeLoaf(), curled = MakeCurl();
    static Pose MakeSit() { var p = new Pose(); p.pelvis = V(0, 13.2f, -7); p.mid = V(0, 18, -2.5f); p.chest = V(0, 25.5f, 3.5f); p.head = V(0, 46, 9); p.belly = 14.2f; p.paws = new[] { V(5.2f, 0, 13), V(-5.2f, 0, 13), V(12.5f, 0, 7), V(-12.5f, 0, 7) }; p.tailUp = -0.25f; p.tailSide = 0.55f; p.tailCurl = 0.02f; p.tailBend = 0.24f; return p; }
    static Pose MakeLoaf() { var p = new Pose(); p.pelvis = V(0, 12.4f, -12); p.mid = V(0, 12.6f, -2); p.chest = V(0, 13.6f, 7); p.head = V(0, 31, 15); p.belly = 13.8f; p.paws = new[] { V(5, 0.4f, 14), V(-5, 0.4f, 14), V(11, 0, -4), V(-11, 0, -4) }; p.tailUp = -0.3f; p.tailSide = 0.7f; p.tailBend = 0.27f; p.open = 0.55f; p.headPitch = 0.05f; return p; }
    static Pose MakeCurl() { var p = new Pose(); p.pelvis = V(11, 11.4f, -4); p.mid = V(1, 12, -12); p.chest = V(-10, 11.6f, -3); p.head = V(-6, 16.5f, 9); p.belly = 13; p.paws = new[] { V(-1, 0, 14), V(-13, 0, 12), V(12, 0, 9), V(5, 0, 7) }; p.headPitch = 0.22f; p.headRoll = 0.24f; p.headYaw = 0.12f; p.tailUp = -0.4f; p.tailSide = 1.75f; p.tailBend = 0.26f; p.open = 0; p.earOut = 0.1f; return p; }

    static Pose Walk(float t) {
        var p = stand.Copy(); float L = 34, duty = 0.6f; float[] os = { 0.25f, 0.75f, 0, 0.5f };
        for (int i = 0; i < 4; i++) { float u = (t + os[i]) % 1, half = L * duty / 2; if (u < duty) p.paws[i].z += half - u * L; else { float k = (u - duty) / (1 - duty); p.paws[i].z += -half + 2 * half * ease(0, 1, k); p.paws[i].y = 5.2f * sin(k * pi); p.pawPitch[i] = -0.5f * sin(k * tau); } }
        float b = cos(t * tau * 2); p.pelvis.y += 0.7f * b; p.chest.y -= 0.7f * b; p.mid.x = 0.9f * sin(t * tau); p.pelvis.x = 1.1f * sin(t * tau); p.chest.x = -0.8f * sin(t * tau); p.head.y -= 0.9f * cos(t * tau * 2 + 0.6f); p.head.z += 0.6f * b; p.headRoll = 0.03f * sin(t * tau);
        p.tailUp = 1.2f; p.tailCurl = 0.04f; p.tailWave = 0.35f; p.tailPhase = t * tau; p.tailTip = 0.3f; return p;
    }
    static Pose Gallop(float t) {
        var p = stand.Copy(); float duty = 0.3f, half = 15; float[] os = { 0.50f, 0.58f, 0.0f, 0.08f };
        for (int i = 0; i < 4; i++) { float u = (t + 1 - os[i]) % 1; if (u < duty) p.paws[i].z += half - 2 * half * u / duty; else { float k = (u - duty) / (1 - duty); p.paws[i].z += -half + 2 * half * ease(0.05f, 0.95f, k); p.paws[i].y = 9 * pow(sin(k * pi), 0.8f); p.pawPitch[i] = -0.9f * sin(k * tau); } if (float.IsNaN(p.paws[i].y)) p.paws[i].y = 0; }
        float g = sin((t - 0.02f) * tau), air = max(0, sin((t - 0.32f) * tau * 2));
        p.pelvis.z += 3.2f * g; p.chest.z += 1.5f - 1.8f * g; p.pelvis.y += 1.6f * cos(t * tau); p.chest.y += -1.6f * cos(t * tau) - 0.5f; p.mid.y += 1.8f * max(0, g); p.at.y = 3.2f * air;
        p.head = V(0, 38.5f - 1.5f * cos(t * tau + 0.5f), 25 - 1.2f * g); p.headPitch = 0.06f + 0.05f * sin(t * tau); p.earL = 0.45f; p.earR = 0.45f; p.pupil = 1.12f;
        p.tailUp = 0.55f + 0.2f * sin(t * tau); p.tailCurl = 0.03f; p.tailWave = 0.18f; p.tailPhase = t * tau; p.tailTip = 0.35f * cos(t * tau); return p;
    }
    static Pose Sit(float t) { var p = sitting.Copy(); float b = sin(t * tau * 2); p.chest.y += 0.35f * b; p.head.y += 0.5f * b; p.mid.y += 0.2f * b; p.open = 1 - bump(0.30f, 0.38f, t); p.earR = 0.8f * bump(0.62f, 0.70f, t); p.headRoll = 0.07f * bump(0.55f, 0.95f, t); p.tailTip = 0.75f * bump(0.08f, 0.26f, t) + 0.55f * bump(0.72f, 0.9f, t); p.lookX = 0.5f * bump(0.42f, 0.62f, t); return p; }
    static Pose Wash(float t) {
        var p = sitting.Copy(); float up = ease(0, 0.12f, t) * (1 - ease(0.9f, 1, t)), rub = ease(0.45f, 0.55f, t) * (1 - ease(0.88f, 0.94f, t)), lick = sin(t * tau * 6) * (1 - rub), wipe = sin(t * tau * 5) * rub;
        p.paws[0] = V(5.2f, 0, 13) * (1 - up) + V(3.6f + 7 * rub, 31 + 5 * rub + 1.4f * lick - 5 * wipe, 23.5f - 1.5f * rub) * up; p.pawPitch[0] = 0.5f * up; p.headPitch = 0.26f * up + 0.05f * lick * up; p.headRoll = -0.16f * rub; p.headYaw = 0.10f * up; p.open = up > 0.5f ? 0 : 1; p.mouth = 0.22f * up * (1 - rub); return p;
    }
    static Pose Loaf(float t) { var p = loafing.Copy(); float b = sin(t * tau); p.mid.y += 0.35f * b; p.chest.y += 0.3f * b; p.head.y += 0.45f * b; p.open = 0.55f * (1 - bump(0.4f, 0.7f, t)); p.earL = 0.7f * bump(0.76f, 0.9f, t); return p; }
    static Pose Snooze(float t) { var p = curled.Copy(); float b = sin(t * tau); p.belly += 0.35f * b; p.mid.y += 0.5f * b; p.chest.y += 0.25f * b; p.head.y += 0.25f * b; for (int i = 0; i < 2; i++) { float u = (t + i * 0.5f) % 1; p.fx.Add(new Fx(V(4 + 9 * u + 2 * sin(u * 6), 36 + 24 * u, 10), 2.2f + 2.2f * u, 3, sin(u * pi), 0.2f * sin(u * 5))); } return p; }
    static Pose WakeUp(float t) {
        var s = stand.Copy(); s.chest = V(0, 13.5f, 11); s.mid = V(0, 18, -1); s.pelvis = V(0, 25, -13); s.head = V(0, 28, 22); s.headPitch = -0.12f; s.paws[0] = V(7, 0, 27); s.paws[1] = V(-7, 0, 27); s.tailUp = 1.35f; s.tailCurl = -0.06f; s.open = 0; s.mouth = 0.95f; s.earL = 0.5f; s.earR = 0.5f;
        return t < 0.5f ? Pose.Mix(sitting, s, ease(0, 0.42f, t)) : Pose.Mix(s, sitting, ease(0.62f, 1, t));
    }
    static Pose Bat(float t, int side) {
        var p = sitting.Copy(); float up = ease(0, 0.28f, t) * (1 - ease(0.34f, 0.52f, t)), hit = ease(0.34f, 0.52f, t) * (1 - ease(0.72f, 1, t)), s = side == 0 ? 1 : -1; V3 rest = p.paws[side];
        p.paws[side] = rest * (1 - up - hit) + V(s * 15, 29, 21) * up + V(s * 0.5f, 0.3f, 24) * hit; p.pawPitch[side] = -0.9f * up + 0.12f * hit; p.chest.z += 2.4f * hit; p.chest.y -= 1.2f * hit; p.head.z += 3.4f * hit; p.head.y -= 2.4f * hit; p.headPitch = 0.12f * up + 0.22f * hit; p.headRoll = -s * 0.10f * up; p.lookY = -0.7f; p.pupil = 1.15f; p.earL = -0.15f; p.earR = -0.15f; p.tailTip = 0.9f * up; return p;
    }
    static Pose Pounce(float t) {
        var c = stand.Copy(); c.pelvis = V(0, 19, -15); c.mid = V(0, 15, -4); c.chest = V(0, 14, 7); c.head = V(0, 30, 15); c.paws[0].z = 11; c.paws[1].z = 11; c.pupil = 1.2f; c.lookY = -0.5f; c.tailUp = 0.7f; c.pelvis.x = 1.8f * sin(t * tau * 7); c.earL = 0.15f; c.earR = 0.15f;
        var j = stand.Copy(); j.at = V(0, 9, 0); j.pelvis.z = -15; j.head = V(0, 43, 23); j.paws = new[] { V(5, 9, 24), V(-5, 9, 24), V(7, -1, -21), V(-7, -1, -21) }; j.pawPitch = new[] { -0.5f, -0.5f, 1, 1 }; j.pupil = 1.2f; j.tailUp = 0.5f;
        var d = stand.Copy(); d.chest = V(0, 14.5f, 10); d.mid = V(0, 18.5f, -2); d.pelvis = V(0, 22, -13); d.head = V(0, 29.5f, 21); d.headPitch = 0.28f; d.paws[0] = V(3.4f, 0, 23); d.paws[1] = V(-3.4f, 0, 23); d.lookY = -0.8f; d.pupil = 1.15f; d.tailUp = 1.1f;
        if (t < 0.36f) return Pose.Mix(sitting, c, ease(0, 0.14f, t)); if (t < 0.52f) return Pose.Mix(c, j, ease(0.36f, 0.48f, t)); if (t < 0.8f) return Pose.Mix(j, d, ease(0.52f, 0.62f, t)); return Pose.Mix(d, sitting, ease(0.8f, 1, t));
    }
    static Pose Knead(float t) { var p = Pose.Mix(sitting, stand, 0.55f); float a = sin(t * tau); p.pelvis = V(0, 16, -10); p.mid = V(0, 17, -3); p.chest = V(1.2f * a, 20, 7); p.head = V(1.4f * a, 38.5f, 15.5f); p.headPitch = 0.16f; p.headRoll = 0.05f * a; p.happy = 1; p.paws = new[] { V(5.8f, 6.5f * max(0, a), 20 + 2 * a), V(-5.8f, 6.5f * max(0, -a), 20 - 2 * a), V(10.5f, 0, 0), V(-10.5f, 0, 0) }; p.tailUp = 0.9f; p.tailSide = 0.2f; p.tailBend = 0.05f; p.tailWave = 0.3f; p.tailPhase = t * tau; return p; }
    static Pose Hold(float t) { var p = loafing.Copy(); float a = sin(t * tau); p.pelvis = V(1.2f * a, 14.5f, -16); p.mid = V(0, 13, -5); p.chest = V(0, 13, 6); p.head = V(0, 29.5f, 15); p.headPitch = 0.1f; p.paws = new[] { V(3.2f, 0, 22), V(-3.2f, 0, 22), V(10, 0, -21 - 2 * a), V(-10, 0, -21 + 2 * a) }; p.open = 1; p.pupil = 1.25f; p.lookY = -0.6f; p.earL = 0.5f; p.earR = 0.5f; p.tailUp = 0.5f; p.tailSide = 0; p.tailBend = 0; p.tailWave = 0.5f; p.tailPhase = t * tau; return p; }
    static Pose Meow(float t, float loud) { var p = sitting.Copy(); float o = ease(0.05f, 0.3f, t) * (1 - ease(0.66f, 0.95f, t)); p.mouth = loud * o; p.headPitch = -0.20f * o * loud; p.head.y += 1.2f * o; p.open = 1 - o * (loud > 0.7f ? 1 : 0.35f); p.earL = 0.3f * o * loud; p.earR = p.earL; p.tailTip = 0.6f * o; return p; }
    static Pose Purr(float t) { var p = sitting.Copy(); float a = sin(t * tau); p.happy = 1; p.blush = 1; p.headRoll = 0.12f * a; p.head.x = 1.3f * a; p.chest.x = 0.6f * a; p.tailTip = 0.5f + 0.5f * a; float[] ss = { -1, 1, 0.2f }; for (int i = 0; i < 3; i++) { float u = (t + i / 3f) % 1; p.fx.Add(new Fx(V(ss[i] * 17 + 2 * sin(u * 7), 60 + 20 * u, 8), 3.6f, 1, bump(-0.1f, 1.05f, u), 0.2f * sin(u * 7 + i))); } return p; }
    static Pose Dizzy(float t) {
        var p = sitting.Copy(); float a = t * tau * 2, o = 1 - ease(0.86f, 1, t); p.dizzy = t < 0.93f ? (t * tau * 3) % tau : -1; p.head.x = 3 * sin(a) * o; p.head.z += 2 * cos(a) * o; p.headRoll = 0.24f * sin(a + 0.5f) * o; p.headPitch = 0.08f * cos(a) * o; p.chest.x = 1.6f * sin(a - 0.4f) * o; p.mouth = 0.18f * o; p.earOut = 0.3f * o;
        for (int i = 0; i < 4; i++) { float b = a * 0.75f + i * tau / 4; p.fx.Add(new Fx(V(17 * cos(b), 68 + 1.5f * sin(b * 2), 9 + 17 * sin(b)), 3.4f + 0.8f * sin(b), 2, o, b)); } return p;
    }
    static Pose RollOver(float t, float side) {
        var b = loafing.Copy(); b.roll = side * pi * 0.66f; b.pivot = 13; b.chest = V(0, 13, 8); b.mid = V(0, 12.4f, -2); b.pelvis = V(0, 13, -12); b.head = V(0, 18, 25); b.headPitch = 0; b.headRoll = -side * pi * 0.52f; b.headYaw = side * 0.35f; float w = sin(t * tau * 3); b.paws = new[] { V(7 + w, -9, 13), V(-7 + w, -9, 13), V(8 - w, -9, -12), V(-8 - w, -9, -12) }; b.pawPitch = new[] { 0.9f, 0.9f, 0.9f, 0.9f }; b.pelvis.x = 2.2f * w; b.chest.x = -1.6f * w; b.happy = 1; b.tailUp = -0.1f; b.tailBend = 0.1f; b.tailSide = 0.4f * w; b.blush = 1;
        return t < 0.5f ? Pose.Mix(loafing, b, ease(0, 0.26f, t)) : Pose.Mix(b, loafing, ease(0.76f, 1, t));
    }
    static Pose Dance(float t) {
        var p = new Pose(); float a = sin(t * tau), b = Math.Abs(cos(t * tau)); p.pelvis = V(2.2f * a, 15 + 1.2f * b, -2); p.mid = V(1.2f * a, 22 + b, -0.5f); p.chest = V(-0.6f * a, 30 + b, 0.5f); p.head = V(-1.8f * a, 50.5f + 1.4f * b, 4); p.headRoll = 0.14f * a; p.belly = 14;
        p.paws = new[] { V(16, 27 + 8 * a, 11), V(-16, 27 - 8 * a, 11), V(7.5f, 2.6f * max(0, a), 4), V(-7.5f, 2.6f * max(0, -a), 4) }; p.pawPitch = new[] { -0.9f, -0.9f, 0, 0 }; p.happy = b > 0.5f ? 1 : 0; p.mouth = 0.25f; p.tailUp = 0.2f; p.tailCurl = 0.12f; p.tailWave = 0.7f; p.tailPhase = t * tau; return p;
    }
    static Pose Chase(float t) { var p = Gallop((t * 5) % 1); p.at.y *= 0.5f; p.yaw = -t * tau * 2; p.pelvis.x += 6; p.mid.x -= 1; p.chest.x += 3; p.head.x = 12; p.head.z -= 4; p.headYaw = 0.75f; p.tailUp = 0.25f; p.tailSide = 0.9f; p.tailBend = 0.17f; p.earL = 0; p.earR = 0; return p; }

    public static Pose At(string clip, double at, double heading) {
        float t = (float)at; switch (clip) {
            case "walk": return Walk(t); case "run": return Gallop(t); case "sit": return Sit(t); case "down": return Pose.Mix(stand, sitting, ease(0, 1, t)); case "wash": return Wash(t); case "lie": return Pose.Mix(sitting, loafing, ease(0, 1, t)); case "loaf": return Loaf(t); case "curl": return Pose.Mix(loafing, curled, ease(0, 1, t)); case "sleep": return Snooze(t); case "wake": return WakeUp(t);
            case "batL": return Bat(t, 0); case "batR": return Bat(t, 1); case "pounce": return Pounce(t); case "knead": return Knead(t); case "hold": return Hold(t); case "meow": return Meow(t, 1); case "mew": return Meow(t, 0.4f); case "purr": return Purr(t); case "dizzy": return Dizzy(t); case "roll": return RollOver(t, heading < 0 ? 1 : -1); case "dance": return Dance(t); case "chase": return Chase(t); }
        throw new Exception(clip);
    }
    /// Picture number n of the sheet, ready for the painter.
    public static Built Picture(int n, Who who, float px) { foreach (var c in Sheet.clips) { int k = n - c.start; if (k < 0 || k >= c.frames * c.headings.Length) continue; double h = c.headings[k / c.frames]; int f = k % c.frames; return Build(At(c.name, c.loops ? f / (double)c.frames : f / (double)(c.frames - 1), h), who, (float)h, px, 3); } throw new Exception("picture " + n); }
}

/// What the cat does: see src/Mind.swift.
public class Mind {
    public double x, y, size = 1, w = 1e5, h = 1e5; public int picture; public string name = "sit"; public Action<string> voice, hum;
    double dx, dy, dotAt = -9, heading = -Math.PI / 4, phase, laps, speed, stillX, stillY, was, idle, next = 7, tapped = -9, kneadUntil, turnX, going; Clip clip = Sheet.named["sit"]; bool drowsy, running, up, held, other; List<KeyValuePair<string, double>> queue = new List<KeyValuePair<string, double>>(); List<double> turns = new List<double>(); Random dice = new Random();
    const double flat = 0.55; static readonly double[] rest = { -Math.PI / 4, Math.PI / 4 }; const double Reach = Sheet.Reach;
    static double Hypot(double a, double b) { return Math.Sqrt(a * a + b * b); } static double Bend(double d) { return Math.Atan2(Math.Sin(d), Math.Cos(d)); } static double Round(double v) { return Math.Round(v, MidpointRounding.AwayFromZero); }
    double Near(double a) { return Math.Abs(Math.Sin(a)) < 0.12 ? (heading < 0 ? rest[0] : rest[1]) : Math.Sin(a) < 0 ? rest[0] : rest[1]; }
    double GoalX { get { return Math.Min(w, Math.Max(0, dx - Math.Sin(heading) * Reach * size)); } } double GoalY { get { return Math.Min(h + 30, Math.Max(0, dy - Math.Cos(heading) * Reach * size * 0.407)); } }
    public void Wake(double px, double py, double now) { dx = px; dy = py; x = dx - Math.Sin(heading) * Reach * size; y = dy - Math.Cos(heading) * Reach * size * 0.407; stillX = px; stillY = py; was = now; idle = 0; Begin("sit", 0); }
    void Begin(string n, double l) { clip = Sheet.named[n]; name = n; phase = 0; laps = l; if (hum != null) hum(n == "purr" || n == "knead" ? "purr" : n == "sleep" ? "snore" : ""); }
    void Begin(string n) { Begin(n, 0); } void Say(string n) { if (voice != null) voice(n); } void Then(string n, double l) { queue.Add(new KeyValuePair<string, double>(n, l)); }
    public void Dot(double px, double py, double now) {
        dx = px; dy = py; dotAt = now; double d = px - turnX;
        if (going == 0 || d * going > 0) { if (Math.Abs(d) > 60 || going != 0) { going = d == 0 ? going : (d > 0 ? 1 : -1); turnX = px; } }
        else if (Math.Abs(d) > 60) { going = -going; turnX = px; turns.Add(now); turns.RemoveAll(t => now - t > 1); if (turns.Count >= 5 && name != "dizzy" && !held) { turns.Clear(); queue.Clear(); up = false; Begin("dizzy"); Say("mew"); } }
    }
    public void Press(int button, double now) {
        idle = 0; next = 7; queue.Clear(); if (name == "dizzy") return; up = false; if (button == 2) { Begin("pounce"); Say("pat"); return; }
        other = button == 0 && now - tapped < 0.45 ? !other : false; tapped = now; Begin((button == 1) != other ? "batL" : "batR"); Say("pat");
    }
    public void Grab() { held = true; up = false; queue.Clear(); Begin("hold"); } public void Drop(double now) { if (held) { held = false; idle = 0; next = 7; Begin("sit"); Say("mew"); } }
    public void Scroll(double now) { if (held || name == "dizzy") return; kneadUntil = now + 0.55; idle = 0; if (name != "knead" && !up) { queue.Clear(); Begin("knead"); } }
    public void Call(bool loud) { if (held || name == "dizzy") return; idle = 0; up = false; Begin(loud ? "meow" : "mew"); Say(loud ? "meow" : "mew"); }
    public void Play(string trick) {
        idle = 0; next = 7; up = false; queue.Clear(); switch (trick) {
            case "meow": Call(true); break; case "purr": Begin("purr", 4); break; case "dance": Begin("dance", 6); break; case "roll": Begin("lie"); Then("roll", 1); Then("loaf", 1); break; case "sleep": Begin("lie"); Then("curl", 1); Then("sleep", 1e9); break;
            case "stretch": Begin("wake"); Say("mew"); break; case "chase": Begin("chase"); break; case "wash": Begin("wash"); break; case "pounce": Begin("pounce"); Say("pat"); break; }
    }
    void After() { if (queue.Count > 0) { var q = queue[0]; queue.RemoveAt(0); Begin(q.Key, q.Value); return; } if (name == "lie") Begin("loaf", 1e9); else if (name == "curl") Begin("sleep", 1e9); else if (name == "down" && drowsy) { drowsy = false; Begin("wake"); } else Begin("sit", 1e9); }
    void Bored() {
        if (name == "sit") { if (idle > 24) { Begin("lie"); next = 50; } else { string n = new[] { "wash", "sit", "mew", "wash", "roll" }[dice.Next(5)]; if (n == "roll") { Begin("lie"); Then("roll", 1); Then("loaf", 1); next = idle + 12; } else { if (n != "sit") Begin(n); next = Math.Min(24.5, idle + 6 + 4 * dice.NextDouble()); } } }
        else if (name == "loaf") { Begin("curl"); next = 1e9; }
    }
    /// One step. Seconds until the next one is needed (0: right away, below 0: never).
    public double Step(double now, out bool gliding) {
        double dt = Math.Min(0.1, Math.Max(0.001, now - was)); was = now; idle += dt; double far = Hypot(dx - stillX, dy - stillY), hop = 9 + 6 * size; bool stuck = name == "dizzy" || name.StartsWith("bat") || name == "pounce" || name == "meow" || name == "mew" || name == "knead" || held;
        if (far > hop) { idle = 0; next = 7; if (!up && !stuck) { if (name == "sleep" || name == "curl") drowsy = true; queue.Clear(); up = true; if (hum != null) hum(""); } }
        if (up) { double vx = dx - x, vy = (dy - y) / flat, d = Hypot(vx, vy), a = d > Reach * size * 1.15 ? Math.Atan2(vx, vy) : Near(heading); if (now - dotAt > 0.10 && Hypot(GoalX - x, GoalY - y) < 3 * size) a = Near(heading); double b = Bend(a - heading), most = 16 * dt; heading = Bend(heading + Math.Max(-most, Math.Min(most, b * (1 - Math.Exp(-dt / 0.055))))); }
        else if (held) { double vx = dx - x; if (Math.Abs(vx) > Reach * size * 1.2 || vx * heading < 0 && Math.Abs(vx) > 14 * size) heading = vx < 0 ? rest[0] : rest[1]; }
        double ox = x, oy = y; if ((up || stuck) && (far > 0.01 || Hypot(GoalX - x, GoalY - y) > 0.3)) Follow(dt, stuck ? 0.05 : 0.115);
        double went = Hypot(x - ox, (y - oy) / flat); speed += (went / dt - speed) * (1 - Math.Exp(-dt / 0.07)); double off = Hypot(GoalX - x, GoalY - y); bool moving = went > 0.05 || off > 0.6; if (stuck) { stillX = dx; stillY = dy; }
        if (up) {
            double v = speed / size; running = running ? v > 95 : v > 130; string n = running ? "run" : "walk"; if (n != name) { clip = Sheet.named[n]; name = n; }
            phase += dt * (running ? Math.Min(4.6, Math.Max(2.1, v / 100)) : Math.Min(3.4, Math.Max(v / 34, Math.Abs(Bend(Near(heading) - heading)) > 0.03 ? 1.3 : 0.5))); phase -= Math.Floor(phase);
            if (!moving && now - dotAt > 0.12 && Math.Abs(Bend(Near(heading) - heading)) < 0.09) { heading = Near(heading); up = false; stillX = dx; stillY = dy; idle = 0; speed = 0; Begin("down"); }
        } else {
            phase += dt / clip.seconds; if (name == "knead" && now > kneadUntil) Begin("sit", 1e9); else if (name == "hold" && !held) Begin("sit", 1e9);
            if (clip.loops) { if (phase >= 1) { laps -= 1; phase -= Math.Floor(phase); if (name != "hold" && name != "knead" && name != "sit" && laps <= 0) After(); } } else if (phase >= 1) { double left = phase - 1; After(); phase = Math.Min(0.5, left * 0.2); }
            if (idle > next && queue.Count == 0 && (name == "sit" || name == "loaf")) Bored();
        }
        int k = clip.headings.Length, i = k == 24 || k == 8 ? (int)(Round(heading / (2 * Math.PI / k)) + k * 4) % k : k == 2 ? (heading < 0 ? 0 : 1) : 0, f = clip.loops ? Math.Min(clip.frames - 1, (int)(phase * clip.frames)) : Math.Min(clip.frames - 1, (int)Round(phase * (clip.frames - 1))); picture = clip.start + i * clip.frames + f;
        gliding = up || moving; if (up || moving && stuck || now - dotAt < 0.25) return 0; gliding = false; if (name == "sleep" && idle > 150) return -1;
        double one = clip.seconds / (clip.loops ? clip.frames : clip.frames - 1), at = phase * clip.seconds, to = clip.loops ? (f + 1) * one : (f + 0.5) * one; return Math.Max(0.012, to - at + 0.001);
    }
    void Follow(double dt, double lag) { double gx = GoalX, gy = GoalY, e = Math.Exp(-dt / lag); x = gx + (x - gx) * e; y = gy + (y - gy) * e; double d = Hypot(x - gx, y - gy), most = 55 + 25 * size, last = 34 * size * dt; if (d <= last) { x = gx; y = gy; } else { double to = Math.Min(most, d - last) / d; x = gx + (x - gx) * to; y = gy + (y - gy) * to; } }
}
