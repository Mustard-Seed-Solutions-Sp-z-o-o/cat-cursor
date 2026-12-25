// The cat: a soft body made of distance fields, ray-marched into small pictures with an ink outline.
// Space: x right, y up, z towards the viewer. The camera looks down at an angle, without perspective.
#include <metal_stdlib>
using namespace metal;

struct Cat {
  float4 cam;                    // sin and cos of the camera angle, pixels per unit, samples per pixel side
  float4 frame;                  // left, top (units), width, height (pixels)
  float4 pelvis, mid, chest, neck, back;
  float4 hip[4], knee[4], ankle[4], toe[4];      // front left, front right, hind left, hind right
  float4 tail[10];
  float4 head, hx, hy, hz;       // centre and axes
  float4 ears;                   // how far each ear folds back; z, w: how far it turns out
  float4 eyes;                   // open 0..1, happy 0..1, dizzy angle (< 0: no), pupil size
  float4 look;                   // x, y, mouth open 0..1, blush
  float4 fx[8], fx2[8];          // x, y, size, kind (1 heart, 2 star, 3 z) | alpha, turn
};
struct Coat {
  float4 fur, light, dark, white, ear, nose, eyeL, eyeR, ink, patchA, patchB;
  float4 marks;                  // stripes, spots, patches, points
  float4 whites;                 // muzzle, blaze, bib, paws (0..1 of the leg)
  float4 face;                   // mask, crown, two halves, cheeks
  float4 ends;                   // tail rings, tail tip, fluff, tail fluff
  float4 more;                   // belly (negative: dark), back shade, dark ears, seed
  // other animals
  float4 ears;                   // length, width, round, bend
  float4 set;                    // ear root x, y, lean, inside showing
  float4 snout;                  // forward, width, drop, nose (0 painted, 1 button, 2 pig, 3 koala)
  float4 skull;                  // width, height, depth, cheeks
  float4 traits;                 // eye size, eye gap, whiskers, mouth (0 cat, 1 grin, 2 front teeth, 3 plain smile)
  float4 marks2;                 // eye patches, brow spots, heart face, dark legs
  float4 marks3;                 // shoulder band, boots, horns, spikes
  float4 gear;                   // scarf, headband, waistcoat, hat
  float4 gearA, gearB;           // their colours; gearA.w: tails side by side, gearB.w: raccoon mask
};

static float hash(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
static float noise(float2 p) { float2 i = floor(p), f = fract(p); f = f * f * (3 - 2 * f); return mix(mix(hash(i), hash(i + float2(1, 0)), f.x), mix(hash(i + float2(0, 1)), hash(i + 1), f.x), f.y); }
static float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }
static float limb(float3 p, float4 a, float4 b) { float3 pa = p - a.xyz, ba = b.xyz - a.xyz; float h = saturate(dot(pa, ba) / max(dot(ba, ba), 1e-4)); return length(pa - ba * h) - mix(a.w, b.w, h); }
static float egg(float3 p, float3 r) { float a = length(p / r), b = length(p / (r * r)); return a * (a - 1) / max(b, 1e-5); }

static float3 toHead(constant Cat& c, float3 p) { float3 q = p - c.head.xyz; return float3(dot(q, c.hx.xyz), dot(q, c.hy.xyz), dot(q, c.hz.xyz)); }
constant float3 SKULL = float3(22, 17.0, 17.5);

static float3 toEar(constant Cat& c, constant Coat& k, float3 q, float side) { // ear space: y from the root to the tip, z the open side
  float fold = side > 0 ? c.ears.x : c.ears.y, out = side > 0 ? c.ears.z : c.ears.w; q.x *= side;
  q -= float3(k.set.x, k.set.y, -1.0); float t = k.set.z + out, s = sin(t), cs = cos(t); q.xy = float2(cs * q.x - s * q.y, s * q.x + cs * q.y);
  { float w = 0.55, sw = sin(w), cw = cos(w); q.xz = float2(cw * q.x - sw * q.z, sw * q.x + cw * q.z); }      // each ear looks a little to its own side
  float b = (fold + k.ears.w) * 1.1, sb = sin(b), cb = cos(b); q.yz = float2(cb * q.y - sb * q.z, sb * q.y + cb * q.z); return q;
}
static float earShape(constant Coat& k, float3 e) {
  float L = k.ears.x, W = k.ears.y;
  if (k.ears.z > 0.5) { float3 d = float3(e.x, e.y - 6.5 * L, e.z / 0.42) , in = float3(e.x, e.y - 6.8 * L, (e.z - 3.6) / 0.5); return max((length(d) - 9.0 * W) * 0.55, -(length(in) - 6.6 * W) * 0.55); }
  float h = saturate(e.y / (16.0 * L)), w = L > 1.7 ? mix(6.2, 2.4, h) * (1 + 0.45 * sin(h * M_PI_F)) * W : mix(9.4, 1.2, pow(h, 0.95)) * W; float3 d = float3(e.x, e.y - h * 16.0 * L, e.z / 0.5); float o = (length(d) - w) * 0.62;
  float3 in = float3(e.x, e.y - h * 13.0 * L - 0.8, (e.z - 3.8 * W) / 0.62); return max(o, -(length(in) - (L > 1.7 ? w * 0.72 : mix(7.0, 0.6, h) * W)) * 0.62);
}

static float torso(constant Cat& c, float3 p) { return smin(smin(limb(p, c.pelvis, c.mid), limb(p, c.mid, c.chest), 4), limb(p, c.chest, c.neck), 6); }
static float leg(constant Cat& c, float3 p, int i) {
  float d = smin(limb(p, c.hip[i], c.knee[i]), limb(p, c.knee[i], c.ankle[i]), 2.5); float3 f = normalize(c.toe[i].xyz), a = c.ankle[i].xyz;
  float4 heel = float4(a + f * -0.2, 4.5), tip = float4(a + f * 4.2, 4.6); return smin(d, limb(p, heel, tip), 2.0);
}
static float3 spin(float3 p, float3 o, float3 ax, float a) { p -= o; float s = sin(a), k = cos(a); return o + p * k + cross(ax, p) * s + ax * dot(ax, p) * (1 - k); }
// several tails side by side: the point is turned back to the nearest one
static float3 fanned(constant Cat& c, constant Coat& k, float3 p) { if (k.gearA.w < 2) return p; float3 o = c.tail[0].xyz, ax = normalize(c.chest.xyz - c.pelvis.xyz + float3(0, 0, 1e-3)), t = normalize(c.tail[7].xyz - o), sd = cross(ax, c.back.xyz); sd = normalize(sd - t * dot(sd, t) + 1e-4); float n = (k.gearA.w - 1) * 0.5, a = atan2(dot(p - o, sd), max(0.1, dot(p - o, t))); return spin(p, o, cross(t, sd), -clamp(round(a / 0.3), -n, n) * 0.3); }
static float tailShape(constant Cat& c, constant Coat& k, float3 p) { p = fanned(c, k, p); float d = 1e3; for (int i = 0; i < 9; i++) d = min(d, limb(p, c.tail[i], c.tail[i + 1])); return d; }
static float headShape(constant Cat& c, constant Coat& k, float3 q) {
  float d = egg(q, SKULL * k.skull.xyz); float3 m = float3(abs(q.x), q.y, q.z);
  if (k.skull.w > 0) d = smin(d, egg(m - float3(12.8 * k.skull.x, -6.0, 3.2), float3(11, 9.0, 10.5) * k.skull.w), 5);                 // cheeks
  d = smin(d, egg(m - float3(3.6 * k.snout.y, -7.6 - k.snout.z, 14.6 + k.snout.x * 0.6), float3(5.4 * k.snout.y, 4.6, 5.2 + k.snout.x)), 2.2 + k.snout.x * 0.4);               // muzzle
  d = smin(d, egg(q - float3(0, -11.2 - k.snout.z * 0.6 - c.look.z * 2.2, 11.8 + k.snout.x * 0.5), float3(5, 3.6, 5 + k.snout.x * 0.5)), 2.5);    // chin
  return d;
}
static float fuzz(constant Coat& k, float3 p, float amount) { if (amount <= 0) return 0; float a = noise(float2(p.x * 0.42 + p.z * 0.30, p.y * 0.36 - p.z * 0.16) + 7); return min(amount, 1.1) * (abs(a - 0.5) * 2.6 - 0.65) + max(0.0, amount - 1.1) * 0.7; }      // soft tufts, only for the outline

// Things that keep their own edge. 9 nose, 10 horns and spikes, 11 scarf, 12 hat, 13 feather, 14 watch
static float noseZ(constant Coat& k) { return 14.6 + k.snout.x * 1.6 + 4.6; }
static float2 things(constant Cat& c, constant Coat& k, float3 p, float3 q) {
  float2 r = float2(1e3, 9); int kind = int(k.snout.w);
  if (kind > 0) { float3 n = q - float3(0, -5.0 - k.snout.z, noseZ(k)); float d = kind == 1 ? egg(n, float3(3.1, 2.3, 2.2)) : kind == 4 ? length(n + float3(0, 0, 0.8)) - 3.6 : kind == 2 ? egg(n - float3(0, -0.8, -0.4), float3(5.6, 4.3, 3.0)) : egg(n - float3(0, 1.2, -0.6), float3(3.5, 5.0, 2.8)); r.x = d; }
  if (k.marks3.z == 1) { float3 m = float3(abs(q.x), q.y, q.z); float d = min(limb(m, float4(6.5, 13, 1, 3.0), float4(8.5, 20, -1.5, 2.0)), limb(m, float4(8.5, 20, -1.5, 2.0), float4(8.2, 25, -5.5, 0.7))); if (d < r.x) r = float2(d, 10); }
  if (k.marks3.w > 0) { float d = 1e3; float3 b = c.back.xyz; const float3 at[4] = { c.pelvis.xyz, c.mid.xyz, (c.mid.xyz + c.chest.xyz) * 0.5, c.chest.xyz }; for (int i = 0; i < 4; i++) d = min(d, limb(p, float4(at[i] + b * 12, 2.8), float4(at[i] + b * 18.5 - normalize(c.chest.xyz - c.pelvis.xyz) * 2.5, 0.5)));
    for (int i = 1; i < 8; i += 2) { float3 t = normalize(c.tail[i + 1].xyz - c.tail[i].xyz), u = normalize(b - t * dot(b, t) + 1e-3); d = min(d, limb(p, float4(c.tail[i].xyz + u * c.tail[i].w * 0.8, 1.9), float4(c.tail[i].xyz + u * (c.tail[i].w + 4.2), 0.4))); }
    d = min(d, limb(q, float4(0, 16.5, 2, 2.4), float4(0, 23, -1.5, 0.5))); d = min(d, limb(q, float4(0, 13, -11, 2.4), float4(0, 18.5, -16.5, 0.5))); if (d < r.x) r = float2(d, 10); }
  if (k.gear.x > 0) { float3 up = normalize(c.head.xyz - c.chest.xyz), o = mix(c.chest.xyz, c.head.xyz, 0.34), v = p - o; float a = dot(v, up); float d = max(length(float2(length(v - up * a) - 11.2, a * 0.8)) - 3.6, -1e3); float3 f = normalize(cross(cross(up, c.hz.xyz), up)), s = cross(up, f), g = o + f * 13.2 + s * 4.5;
    d = smin(d, limb(p, float4(g, 2.6), float4(g - up * 9 + s * 2.5 + f * 1.5, 3.1)), 1.2); if (d < r.x) r = float2(d, 11); }
  if (k.marks3.z > 1) { float3 m = float3(abs(q.x), q.y, q.z); float d = min(limb(m, float4(12, 10, -3, 2.1), float4(17, 20, -4, 1.8)), limb(m, float4(17, 20, -4, 1.8), float4(16, 30, -5, 1.1))); d = smin(d, min(limb(m, float4(15.4, 17, -4, 1.7), float4(22, 20.5, -2, 1.0)), limb(m, float4(17, 23, -4.3, 1.5), float4(22.5, 28.5, -3, 0.9))), 1.0); if (d < r.x) r = float2(d, 10); }
  if (k.gear.w > 1.5) { float3 h = q - float3(0, 14.2, -1.5); h.yz = float2(0.97 * h.y - 0.22 * h.z, 0.22 * h.y + 0.97 * h.z); float d = length(float2(length(h.xz) - 9.8, h.y)) - 3.0; if (d < r.x) r = float2(d, 13);
    float e = smin(smin(limb(h, float4(0, 0, 0, 9.6), float4(1, 9, -1, 6.6)), limb(h, float4(1, 9, -1, 6.6), float4(7, 14.5, -2, 4.4)), 2.0), limb(h, float4(7, 14.5, -2, 4.4), float4(14.5, 11.5, -2, 2.8)), 2.0); if (e < r.x) r = float2(e, 12); float b = length(h - float3(17, 8.5, -2)) - 4.0; if (b < r.x) r = float2(b, 13); }
  else if (k.gear.w > 0) { float3 h = q - float3(0, 14.2, -2.5); h.yz = float2(0.97 * h.y - 0.24 * h.z, 0.24 * h.y + 0.97 * h.z); float d = smin(length(float2(max(0.0, length(h.xz * float2(1, 1.1)) - 17.5), h.y)) - 1.3, max(egg(h - float3(0, 2, -0.5), float3(11, 10, 10.5)), -h.y), 1.5); if (d < r.x) r = float2(d, 12);
    float3 v = h - float3(9.5, 3.5, -2); float t = saturate(v.y / 15), w = 3.0 * sin(M_PI_F * (0.12 + 0.86 * t)); float e = (length(float3(v.x - 6 * t * t, v.y - t * 15, (v.z + 9 * t * t) * 1.0)) - w) * 0.7; if (e < r.x) r = float2(e, 13); }
  if (k.gear.z > 0) { float3 f = c.chest.xyz - c.pelvis.xyz; f.y = 0; f = normalize(f + float3(0, 0, 1e-3)); float3 s = float3(f.z, 0, -f.x), v = p - (c.chest.xyz + f * 12.4 + s * 5.5 - float3(0, 4.5, 0)); float d = egg(float3(dot(v, s), v.y, dot(v, f)), float3(3.1, 3.1, 1.5)); if (d < r.x) r = float2(d, 14); }
  return r;
}

// 0 torso, 1..4 legs, 5 tail, 6 head, 7 left ear, 8 right ear
static float2 nearest(constant Cat& c, constant Coat& k, float3 p) {
  float3 q = toHead(c, p); float2 r = float2(torso(c, p), 0);
  for (int i = 0; i < 4; i++) { float d = leg(c, p, i); if (d < r.x) r = float2(d, 1 + i); }
  float t = tailShape(c, k, p); if (t < r.x) r = float2(t, 5); float h = headShape(c, k, q); if (h < r.x) r = float2(h, 6);
  for (int s = 0; s < 2; s++) { float e = earShape(k, toEar(c, k, q, s ? -1 : 1)); if (e < r.x) r = float2(e, 7 + s); } float2 g = things(c, k, p, q); return g.x < r.x ? g : r;
}
static float shape(constant Cat& c, constant Coat& k, float3 p, float fur = 1) {
  float b = torso(c, p); for (int i = 0; i < 4; i++) b = smin(b, leg(c, p, i), i < 2 ? 3.0 : 4.0);
  b = smin(b, tailShape(c, k, p) - fuzz(k, p, k.ends.w * fur), 2.0); float3 q = toHead(c, p); float g = things(c, k, p, q).x, far = length(q) - 36 - max(max(0.0, k.ears.x - 1) * 18, k.gear.w > 0 || k.marks3.z > 1 ? 9.0 : 0.0); if (far > 8) return min(min(b, g), far);
  float f = fuzz(k, p, k.ends.z * fur), h = headShape(c, k, q) - f * (1 - 0.9 * smoothstep(4.0, 9.0, q.z)); h = smin(h, min(earShape(k, toEar(c, k, q, 1)), earShape(k, toEar(c, k, q, -1))), 1.6); return min(smin(b - f, h, 1.6), g);
}
static float3 normalAt(constant Cat& c, constant Coat& k, float3 p) { const float e = 0.2; const float2 s = float2(1, -1); return normalize(s.xyy * shape(c, k, p + s.xyy * e, 0.25) + s.yyx * shape(c, k, p + s.yyx * e, 0.25) + s.yxy * shape(c, k, p + s.yxy * e, 0.25) + s.xxx * shape(c, k, p + s.xxx * e, 0.25)); }

static void lay(thread float3& col, float3 on, float a) { col = mix(col, on, saturate(a)); }
static float in(float d, float e) { return 1 - smoothstep(-e, e, d); }
static float oval(float2 p, float2 c, float2 r) { return (length((p - c) / r) - 1) * min(r.x, r.y); }
// a stripe that is widest in the middle of `along` and ends in points
static float dash(float across, float along, float half_, float wide) { float t = saturate(1 - along * along / (half_ * half_)); return in(abs(across) - wide * sqrt(t), 0.35) * step(0.001, t); }

static float3 paintBody(constant Cat& c, constant Coat& k, float3 p, int part) {
  float3 col = k.fur.rgb; const float seed = k.more.w;
  if (part == 0) {
    float3 a = c.pelvis.xyz, b = c.mid.xyz, d = c.chest.xyz; float h1 = saturate(dot(p - a, b - a) / dot(b - a, b - a)), h2 = saturate(dot(p - b, d - b) / dot(d - b, d - b));
    float3 p1 = a + (b - a) * h1, p2 = b + (d - b) * h2; bool one = distance(p, p1) < distance(p, p2); float s = one ? h1 * 0.5 : 0.5 + h2 * 0.5; float3 ax = normalize(one ? b - a : d - b);
    if (s <= 0) s = dot(p - a, normalize(b - a)) / 26; if (s >= 1) s = 1 + dot(p - d, normalize(d - b)) / 26;
    float3 r = p - (one ? p1 : p2); r -= ax * dot(r, ax); r = normalize(r + 1e-4); float3 bk = normalize(c.back.xyz - ax * dot(c.back.xyz, ax)); float ang = acos(clamp(dot(r, bk), -1.0, 1.0)), sd = dot(r, cross(bk, ax)); float side = sd < 0 ? -1 : 1;
    float2 u = float2(s * 27, ang * side * 13); float wob = noise(u * 0.16 + seed) - 0.5;
    lay(col, k.dark.rgb, k.more.y * (1 - smoothstep(0.3, 1.5, ang + wob * 0.5)));
    lay(col, k.light.rgb, 0.55 * k.face.w * smoothstep(1.0, 1.9, ang + wob));
    lay(col, k.more.x < 0 ? k.dark.rgb : k.light.rgb, abs(k.more.x) * smoothstep(1.75, 2.35, ang + wob * 0.6));
    if (k.marks.x > 0) { float x = u.x / 5.6 + wob * 0.7 + 0.16 * sin(ang * 2.2), f = fract(x) - 0.5, w = 0.27 * (1 - smoothstep(0.9, 2.25, ang)) * (0.8 + 0.4 * hash(float2(floor(x), seed + side))); lay(col, k.dark.rgb, k.marks.x * in(abs(f) - w, 0.07) * step(0.02, w)); lay(col, k.dark.rgb, k.marks.x * 0.8 * in(ang * 13 - 1.6, 0.6)); }
    if (k.marks.y > 0) { float2 g = u / float2(6.4, 6.0); g.x += 0.5 * fmod(floor(g.y) + 40, 2.0); float2 id = floor(g), f = fract(g) - 0.5 + (float2(hash(id + seed), hash(id + 9.1 + seed)) - 0.5) * 0.3; float q = length(f * float2(1, 1.15)) + (noise(u * 0.7) - 0.5) * 0.12; float keep = 1 - smoothstep(1.7, 2.2, ang); lay(col, k.dark.rgb, keep * in(q - 0.38, 0.05)); lay(col, k.patchA.rgb, keep * in(q - 0.19, 0.05)); }
    if (k.marks.z > 0) { const float4 spots[5] = { float4(3, 15, 11, 0), float4(23, -14, 10, 1), float4(20, 24, 8.5, 1), float4(-3, -17, 9, 1), float4(11, -3, 5.5, 0) }; for (int i = 0; i < 5; i++) { float2 v = u - spots[i].xy * float2(1, seed > 5 ? -1 : 1); float a2 = atan2(v.y, v.x); lay(col, spots[i].w > 0 ? k.patchB.rgb : k.patchA.rgb, in(length(v) - spots[i].z * (1 + 0.14 * sin(a2 * 3 + i) + 0.08 * sin(a2 * 5 + seed)), 0.4)); } }
    if (k.marks.w > 0) lay(col, k.dark.rgb, 0.22 * (1 - smoothstep(0.4, 1.6, ang)));
    if (k.marks3.x > 0) lay(col, k.dark.rgb, in(abs(s - 0.93) - 0.2 + wob * 0.04, 0.02));
    if (k.whites.z > 0) { float2 v = float2((s - 1.12) / 0.62, (M_PI_F - ang) / (1.25 * k.whites.z)); lay(col, k.white.rgb, in((length(v) - 1) * 8 + wob * 3, 0.5)); }
    if (k.whites.w > 0 && k.whites.z > 0) lay(col, k.white.rgb, in((2.5 - ang) * 9 + wob * 4, 0.6));
    if (k.gear.z > 0) { float open = in((2.72 - ang) * 13, 0.3), on = in(0.18 - s, 0.012) * (1 - open); float2 g = abs(fract(u / 3.4) - 0.5); lay(col, k.gearA.rgb, on); lay(col, k.gearA.rgb * 0.62, on * max(in(g.x - 0.07, 0.05), in(g.y - 0.07, 0.05)) * 0.7); lay(col, k.gearA.rgb * 0.45, max(in(abs(s - 0.18) - 0.012, 0.01) * (1 - open), in(abs(2.72 - ang) * 13 - 0.45, 0.25) * step(0.18, s))); lay(col, k.gearB.rgb, step(0.3, s) * in(length(float2((fract(s * 5) - 0.5) * 5.4, (ang - 2.60) * 13)) - 0.75, 0.25)); }
  } else if (part <= 4) {
    int i = part - 1; float3 a = c.hip[i].xyz, b = c.knee[i].xyz, d = c.ankle[i].xyz; float l1 = distance(a, b), l2 = distance(b, d), h1 = saturate(dot(p - a, b - a) / max(l1 * l1, 1e-3)), h2 = saturate(dot(p - b, d - b) / max(l2 * l2, 1e-3));
    bool one = distance(p, a + (b - a) * h1) < distance(p, b + (d - b) * h2); float s = one ? 0.55 * h1 : 0.55 + 0.45 * h2; if (distance(p, d) < 6.5 && h2 > 0.8) s = 1;
    lay(col, k.dark.rgb, k.more.y * 0.45 * (1 - smoothstep(0.0, 0.5, s))); lay(col, k.light.rgb, k.more.x * 0.8 * smoothstep(0.35, 0.8, s));
    if (k.marks.x > 0) { float f = fract(s * 4.2 + 0.69) - 0.5; lay(col, k.dark.rgb, k.marks.x * in(abs(f) - 0.17, 0.09) * step(s, 0.9) * smoothstep(0.34, 0.42, s)); }
    if (k.marks.y > 0) { float an = atan2(p.x - d.x, p.z - d.z); float2 g = float2(s * 6, an * 1.3), f = fract(g) - 0.5; lay(col, k.dark.rgb, in(length(f) - 0.3, 0.07) * step(s, 0.92)); }
    if (k.marks.z > 0) lay(col, i == 0 ? k.patchA.rgb : k.patchB.rgb, (i == 0 || i == 3) ? in(abs(s - (i == 0 ? 0.62 : 0.3)) - (i == 0 ? 0.13 : 0.3), 0.03) : 0.0);
    if (k.marks.w > 0) lay(col, k.dark.rgb, k.marks.w * smoothstep(0.45, 0.85, s));
    if (k.marks2.w > 0) lay(col, k.dark.rgb, in((1 - k.marks2.w) - s + (noise(float2(p.x + p.z, i) * 0.8) - 0.5) * 0.08, 0.02));
    if (k.marks3.y > 0) { lay(col, k.gearB.rgb, in(0.66 - s, 0.01)); lay(col, k.gearB.rgb * 0.6, in(abs(s - 0.70) - 0.035, 0.01)); }
    if (k.whites.w > 0) lay(col, k.white.rgb, in((1 - k.whites.w) - s + (noise(float2(p.x + p.z, i) * 0.8) - 0.5) * 0.08, 0.02));
  } else {
    p = fanned(c, k, p); float best = 1e3, s = 0; for (int i = 0; i < 9; i++) { float3 a = c.tail[i].xyz, ba = c.tail[i + 1].xyz - a; float h = saturate(dot(p - a, ba) / dot(ba, ba)), d = distance(p, a + ba * h); if (d < best) { best = d; s = (i + h) / 9; } }
    if (k.marks.w > 0) lay(col, k.dark.rgb, smoothstep(0.0, 0.22, s)); if (distance(c.tail[0].xyz, c.tail[9].xyz) > 9) lay(col, k.light.rgb, max(0.0, k.more.x) * 0.4);
    if (k.marks.z > 0) lay(col, k.patchB.rgb, 1);
    float j = (noise(float2(p.x + p.z, p.y) * 0.9) - 0.5) * 0.35; if (k.ends.x > 0) { if (k.ends.x > 1) lay(col, k.light.rgb, 0.9); float f = fract(s * 5.6 + j * 0.5) - 0.5; lay(col, k.marks.z > 0 ? k.patchA.rgb : k.dark.rgb, in(abs(f) - 0.22, 0.05)); }
    if (k.ends.y != 0) lay(col, k.ends.y > 0.94 ? k.nose.rgb : k.ends.y > 0 ? k.dark.rgb : k.white.rgb, smoothstep(1 - abs(k.ends.y) - 0.06, 1 - abs(k.ends.y) + 0.06, s + j * 0.2));
  }
  return col;
}

static float3 paintHead(constant Cat& c, constant Coat& k, float3 q, int part, float px) {
  float3 col = k.fur.rgb; const float3 ink0 = k.ink.rgb; const float e = 0.55; float2 f = q.xy; float ax = abs(f.x), front = smoothstep(-2, 3, q.z), wob = noise(q.xy * 0.35 + k.more.w) - 0.5;
  if (part >= 7) { float side = part == 7 ? 1 : -1; float3 a = toEar(c, k, q, side); float L = k.ears.x, W = k.ears.y; float2 iv = k.ears.z > 0.5 ? float2(a.x, a.y - 6.8 * L) / (5.9 * W) : L > 1.7 ? float2(a.x / (4.6 * W), (a.y - 8.2 * L) / (8.6 * L)) : float2(a.x / (5.8 * W), (a.y - 5.4 * L) / (9.0 * L)); float inner = k.set.w * in(length(iv) * 5 - 5 + wob, 0.8) * smoothstep(0.2, 0.9, a.z);
    if (k.more.z > 0) lay(col, k.dark.rgb, k.more.z); if (k.marks.z > 0) lay(col, side > 0 ? k.patchA.rgb : k.patchB.rgb, 1); if (k.face.z > 0) lay(col, side > 0 ? k.patchA.rgb : k.patchB.rgb, k.face.z); if (k.marks.y > 0 || k.ends.x > 1) lay(col, k.dark.rgb, smoothstep(11, 14, a.y / L)); lay(col, k.ear.rgb, inner * 0.92); return col; }
  // coat
  if (k.face.z > 0) lay(col, mix(k.patchB.rgb, k.patchA.rgb, smoothstep(-1.5, 1.5, f.x + wob * 5)), k.face.z);
  lay(col, k.light.rgb, k.face.w * 0.85 * front * in(oval(float2(ax, f.y), float2(9.5, -3.5), float2(8, 8)) + wob * 2, 2.5));
  if (k.marks.w > 0) lay(col, k.dark.rgb, 0.94 * front * in(oval(f, float2(0, -3.5), float2(14, 12)) + wob * 2, 3.2));
  if (k.marks.z > 0) { lay(col, k.patchA.rgb, in(oval(float2(f.x, f.y), float2(13, 9), float2(12, 13)) + wob * 3, e)); lay(col, k.patchB.rgb, in(oval(float2(f.x, f.y), float2(-13, 10), float2(11, 11)) + wob * 3, e)); }
  if (k.face.y > 0) { lay(col, k.dark.rgb, k.face.y * smoothstep(3.5, 8.5, f.y + max(0.0, -q.z) * 0.5 + wob * 5)); }
  if (k.face.x > 0) { float m = min(oval(float2(ax, f.y), float2(10.2, 2.5), float2(8.6, 10.5)), 9.5 - f.y - max(0.0, -q.z) * 0.6); if (k.face.x > 1) { lay(col, k.patchA.rgb, smoothstep(-6, -3, f.y + wob * 3)); m = oval(float2(ax, f.y), float2(10.5, 2.8), float2(8.2, 11)); } lay(col, k.dark.rgb, in(m + wob * 2.4, e) * (k.face.x > 1 ? 1 : max(front, step(9.5, f.y)))); }
  if (k.marks.x > 0) {
    float3 n = normalize(q / SKULL); float top = f.y; float lines = 0; lines = max(lines, dash(f.x + wob, n.y - 0.78, 0.36, 1.25)); lines = max(lines, dash(ax - 5.2 - (top - 9) * 0.28 + wob, n.y - 0.76, 0.27, 1.15)); lines *= smoothstep(-14, -8, q.z);
    lines = max(lines, dash(f.y - 1.5 - (ax - 16) * 0.22, ax - 18.5, 4.4, 0.95)); lines = max(lines, dash(f.y + 3.4 - (ax - 16) * 0.05, ax - 18.8, 4.6, 0.95));
    for (int i = 0; i < 3; i++) lines = max(lines, step(q.z, -3.0) * dash(f.y - 8 + i * 6 + abs(f.x) * 0.12, ax * 0.1, 1.25, 1.2)); lay(col, k.dark.rgb, lines * k.marks.x);
  }
  if (k.marks.y > 0) { float2 g = float2(q.x * 0.2, atan2(q.y, q.z) * 3.0), id = floor(g), v = fract(g) - 0.5 + (float2(hash(id), hash(id + 3.3)) - 0.5) * 0.3; lay(col, k.dark.rgb, in(length(v) - 0.24, 0.06) * smoothstep(3.5, 5.5, f.y + max(0.0, -q.z) + max(0.0, ax - 14))); }
  if (k.gearB.w > 0) { lay(col, k.white.rgb, front * in(oval(float2(ax, f.y), float2(9.5, 3.5), float2(10.5, 6.5)) + wob * 1.5, e)); lay(col, k.dark.rgb, front * in(min(oval(float2(ax - f.y * 0.15, f.y + ax * 0.22), float2(10.5, 0.4), float2(9.5, 6.4)), max(ax - 2.4, abs(f.y - 3) - 9)) + wob * 1.5, e)); }
  if (k.marks2.x > 0) { float2 v = float2(ax - 10.2, f.y + 1.6); v = float2(0.85 * v.x + 0.52 * v.y, -0.52 * v.x + 0.85 * v.y); lay(col, k.dark.rgb, front * in(oval(v, 0, float2(7.4, 9.4)) + wob, e)); }
  if (k.marks2.y > 0) lay(col, k.white.rgb, k.marks2.y * front * in(oval(float2(ax, f.y), float2(7.4, 9.6), float2(3.2, 2.3)) + wob * 0.8, 0.8));
  if (k.marks2.y < 0) { float2 v = float2(ax - 14.5, f.y - 4.5); v = float2(0.8 * v.x + 0.6 * v.y, -0.6 * v.x + 0.8 * v.y); lay(col, k.dark.rgb, front * max(max(in(oval(v, 0, float2(4.8, 1.3)), 0.4), in(oval(float2(ax, f.y), float2(2.6, 11), float2(1.1, 3.0)), 0.4)), in(oval(float2(ax, f.y), float2(16.5, -5.5), float2(3.6, 0.9)), 0.4))); }
  if (k.snout.w > 3.5) lay(col, float3(1, 0.25, 0.2), 0.45 * front * in(oval(f, float2(0, -5), float2(5, 4)), 4.0));
  if (k.marks2.z > 0) { float m = min(oval(float2(ax, f.y), float2(7.6, 0.2), float2(8.8, 9.0)), oval(f, float2(0, -8), float2(11.5, 7.5))); lay(col, k.patchA.rgb, front * in(m + wob * 0.8, e)); }
  if (k.whites.y > 0) lay(col, k.white.rgb, front * in(max(ax - k.whites.y * (1.2 + 2.8 * smoothstep(13, -4, f.y)), f.y - 12.5) + wob * 1.6, e));
  if (k.whites.x > 0) { float m = min(oval(float2(ax, f.y), float2(4.2, -8.4), float2(6.6 * k.whites.x, 5.4 * k.whites.x)), oval(f, float2(0, -14), float2(13 * k.whites.x, 5.5))); lay(col, k.white.rgb, front * in(m + wob * 1.8, e)); }
  if (k.gear.y > 0) { float b = abs(f.y - 9.6 - max(0.0, -q.z) * 0.12); lay(col, ink0, in(b - 2.0, 0.3)); lay(col, k.gearB.rgb, in(b - 1.35, 0.3)); lay(col, float3(1, 0.96, 0.7), 0.7 * in(abs(f.y - 10.1 - max(0.0, -q.z) * 0.12) - 0.3, 0.25)); lay(col, ink0, in(length(float2(ax - 2.4, f.y - 10.4)) - 2.9, 0.3) * front); lay(col, k.gearB.rgb, in(abs(length(float2(ax - 2.4, f.y - 10.4)) - 1.6) - 0.75, 0.3) * front); }
  if (c.look.w > 0) lay(col, float3(1, 0.45, 0.45), c.look.w * 0.5 * front * in(oval(float2(ax, f.y), float2(14, -6), float2(3.6, 2.2)), 1.4));
  if (q.z < 0) return col;
  // face
  const float3 ink = k.ink.rgb; float line = max(0.55, 0.62 / px);
  for (int s = 0; s < 2; s++) {
    float side = s ? -1 : 1; float2 v = float2(f.x - side * 9.3 * k.traits.y - c.look.x * 0.5, f.y + 0.6 - c.look.y * 0.4) / k.traits.x; const float2 R = float2(6.1, 6.7); float3 iris = (s ? k.eyeR : k.eyeL).rgb;
    if (c.eyes.z >= 0) { float r = length(v), a = atan2(v.y, v.x * side) - c.eyes.z, sp = fract(r / 2.15 - a / (2 * M_PI_F)) - 0.5; lay(col, float3(1, 0.99, 0.95), in(r - 5.6, 0.35)); lay(col, ink, in(abs(sp) * 2.15 - 0.5, 0.25) * in(r - 5.2, 0.3)); lay(col, ink, in(abs(r - 5.6) - 0.5, 0.3)); continue; }
    if (c.eyes.y > 0.5) { float y = v.y - 1.8 + v.x * v.x * 0.13; lay(col, ink, in(abs(y) * 0.8 - line * 1.15, 0.3) * in(abs(v.x) - 4.7, 0.4)); continue; }
    if (c.eyes.x < 0.14) { float y = v.y + 2.2 - v.x * v.x * 0.1; lay(col, ink, in(abs(y) * 0.85 - line * 1.1, 0.3) * in(abs(v.x) - 4.8, 0.4)); continue; }
    float o = c.eyes.x, lid = mix(-0.9, 1.25, o) * R.y - 0.12 * v.x * side * (1 - o) * 3, ball = oval(v, 0, R), cut = v.y - lid; float eye = in(max(ball, cut), 0.35);
    lay(col, ink, in(max(ball - 0.55, cut - 0.8), 0.35));                                                                      // dark rim
    lay(col, mix(iris * 0.62, iris * 1.06, smoothstep(5, -5, v.y)), eye * in(ball + 0.75, 0.3));
    float2 pv = v - c.look.xy * 1.1; float P = c.eyes.w; lay(col, float3(0.035, 0.03, 0.04), eye * in(oval(pv, 0, float2(4.2, 5.0) * P), 0.3));
    lay(col, float3(1), eye * in(length(v - float2(-1.9, 2.6)) - 1.9, 0.3)); lay(col, float3(1), eye * 0.85 * in(length(v - float2(2.1, -2.6)) - 0.95, 0.3));
  }
  float2 n = f - float2(0, -5.1); float tri = max(abs(n.x) * 0.86 + n.y * -0.0 - 2.35 + max(0.0, -n.y) * 1.15, n.y - 1.25); float M = c.look.z;
  if (M > 0.05) { float m = oval(f, float2(0, -9.4 - M * 2.6), float2(2.2 + M * 2.3, 0.8 + M * 4.2)); lay(col, ink, in(m - 0.6, 0.3)); lay(col, float3(0.62, 0.12, 0.16), in(m, 0.3)); lay(col, float3(0.97, 0.52, 0.54), in(max(m + 0.2, oval(f, float2(0, -13.2 - M * 3.2), float2(3.4, 3.6))), 0.35)); }
  int mouth = int(k.traits.w); f.y += k.snout.z;
  if (mouth == 1) { float a = -7.4 + ax * ax * 0.040, b = -12.6 + ax * ax * 0.083, m = max(max(f.y - a, b - f.y) * 0.85, ax - 11.4); lay(col, ink, in(m - 0.75, 0.3)); lay(col, float3(1, 0.99, 0.93), in(m, 0.3)); lay(col, ink, 0.85 * in(m, 0.3) * max(in(abs(fract(f.x / 2.5 + 0.5) - 0.5) * 2.5 - 0.16, 0.16), in(abs(f.y - (a + b) * 0.5) - 0.16, 0.16))); }
  if (mouth == 2) { float m = max(abs(ax - 1.15) - 1.05, abs(f.y + 10.7) - 1.5); lay(col, ink, in(m - 0.45, 0.25)); lay(col, float3(1, 0.99, 0.95), in(m, 0.25)); }
  if (mouth == 3) lay(col, ink, in(abs(length(float2(f.x, f.y + 5.2)) - 5.0) - line * 0.8, 0.25) * step(f.y, -8.0));
  if (mouth == 0 || mouth == 2) lay(col, ink, in(abs(f.x) - line * 0.75, 0.25) * in(abs(f.y + 7.5) - 1.0, 0.25)); if (mouth == 0 || mouth == 2) { float2 a = float2(ax - 2.3, f.y + 8.2); lay(col, ink, in(abs(length(a) - 2.3) - line * 0.75, 0.25) * step(a.y, 0.1)); }
  if (k.snout.w < 0.5) { lay(col, k.nose.rgb * 0.45, in(tri - 0.35, 0.3)); lay(col, k.nose.rgb, in(tri + 0.1, 0.3)); } if (k.snout.w < 0.5) lay(col, float3(1), 0.55 * in(length(n - float2(-0.8, 0.5)) - 0.5, 0.3));
  return col;
}

static float3 paintThing(constant Cat& c, constant Coat& k, float3 p, float3 q, int part) {
  if (part == 9) { float3 n = q - float3(0, -5.0 - k.snout.z, noseZ(k)); float3 col = k.nose.rgb; if (k.snout.w > 1.5 && k.snout.w < 2.5) lay(col, k.nose.rgb * 0.45, in(oval(float2(abs(n.x), n.y), float2(1.9, -0.8), float2(0.95, 1.5)), 0.3)); else lay(col, float3(1), 0.75 * in(oval(n.xy, float2(-0.9, k.snout.w > 2.5 ? 3.6 : 0.9), float2(1.1, 0.6)), 0.35)); return col; }
  if (part == 10) return k.gearB.rgb;
  if (part == 11) { float3 col = k.gearA.rgb; float s = noise(p.xy * 0.4); lay(col, k.gearA.rgb * 0.75, 0.5 * smoothstep(0.5, 0.8, s)); return col; }
  if (part == 12 && k.gear.w > 1.5) return k.gearA.rgb;
  if (part == 12) { float3 col = k.gearA.rgb; float3 h = q - float3(0, 14.2, -2.5); h.y = 0.97 * h.y - 0.24 * h.z; lay(col, k.gearB.rgb, in(abs(h.y - 3.4) - 1.4, 0.3)); return col; }
  if (part == 13) return float3(1, 0.98, 0.93) * (0.9 + 0.1 * noise(q.xy));
  float3 f = c.chest.xyz - c.pelvis.xyz; f.y = 0; f = normalize(f + float3(0, 0, 1e-3)); float3 s = float3(f.z, 0, -f.x), v = p - (c.chest.xyz + f * 12.4 + s * 5.5 - float3(0, 4.5, 0)); float2 w = float2(dot(v, s), v.y); float3 col = k.gearB.rgb; lay(col, float3(1, 0.99, 0.94), in(length(w) - 2.1, 0.25)); lay(col, k.ink.rgb, max(in(max(abs(w.x) - 0.25, abs(w.y - 0.7) - 0.8), 0.2), in(max(abs(w.x - 0.6) - 0.7, abs(w.y) - 0.25), 0.2))); return col;
}

static float segment(float2 p, float2 a, float2 b, thread float& h) { float2 pa = p - a, ba = b - a; h = saturate(dot(pa, ba) / max(dot(ba, ba), 1e-4)); return length(pa - ba * h); }
static float heart(float2 p) { p.x = abs(p.x); p.y += 0.55; if (p.x + p.y > 1) return length(p - float2(0.25, 0.75)) - 0.35355; return sqrt(min(dot(p - float2(0, 1), p - float2(0, 1)), dot(p - 0.5 * max(p.x + p.y, 0.0), p - 0.5 * max(p.x + p.y, 0.0)))) * sign(p.x - p.y); }
static float star(float2 p) { float a = atan2(p.x, p.y), r = length(p), b = fract(a / (2 * M_PI_F) * 5 + 0.5) - 0.5; return r - mix(1.0, 0.48, smoothstep(0.0, 0.5, abs(b))); }
static void over(thread float4& d, float3 c, float a) { a = saturate(a); d = float4(c * a + d.rgb * (1 - a), a + d.a * (1 - a)); }

static float4 look(constant Cat& c, constant Coat& k, float2 uv) {
  const float S = c.cam.x, K = c.cam.y, px = c.cam.z; const float3 U = float3(0, K, -S), C = float3(0, S, K); float w = 100, near = 1e3; bool hit = false; float3 p = 0;
  for (int i = 0; i < 90; i++) { p = float3(uv.x, 0, 0) + U * uv.y + C * w; float d = shape(c, k, p); near = min(near, d); if (d < 0.035) { hit = true; break; } w -= d * 0.86; if (w < -90) break; }
  float4 o = 0; const float edge = 0.5 / px; float bold = (1.2 + 0.7 * noise(uv * 0.21 + 3)) * max(1.0, 1.1 / px);
  if (hit) {
    float3 n = normalAt(c, k, p); float2 id = nearest(c, k, p); int part = int(id.y); float3 col = part >= 9 ? paintThing(c, k, p, toHead(c, p), part) : part >= 6 ? paintHead(c, k, toHead(c, p), part, px) : paintBody(c, k, p, part);
    float2 fp = part >= 6 ? toHead(c, p).xy : float2(p.x - p.z * 0.6, p.y); float fur = noise(fp * float2(1.5, 0.55)) - 0.5; col *= 1 + 0.10 * fur;
    const float3 L = normalize(float3(-0.45, 0.8, 0.55)); float dif = dot(n, L) * 0.5 + 0.5, occ = saturate(0.35 + shape(c, k, p + n * 5, 0) / 7.5); float lit = smoothstep(0.30, 0.52, dif * mix(0.72, 1.0, occ));
    float3 shade = col * float3(0.66, 0.60, 0.70) + float3(0.02, 0.015, 0.035); col = mix(shade, col, lit); col += (1 - col) * 0.10 * smoothstep(0.86, 1.0, dif); col *= mix(0.80, 1.0, smoothstep(0.0, 0.55, occ));
    float rim = dot(n, C); lay(col, k.ink.rgb, 0.9 * (1 - smoothstep(0.10, 0.30, rim))); o = float4(col, 1);
  } else {
    if (S > 0.01) { float3 g = float3(uv.x, 0, -uv.y / S); float d = shape(c, k, g + float3(-1.5, 4, 1)); o = float4(0, 0, 0, 0.24 * (1 - smoothstep(-2.0, 7.5, d))); }
    float gap = 1.15; over(o, float3(1, 0.985, 0.95), 0.72 * in(near - bold - gap, max(edge, 0.35))); over(o, k.ink.rgb, in(near - bold, edge));
  }
  // whiskers: thin tapering lines, behind the head when they should be
  float cheek = 0; if (k.traits.z > 0) for (int s = 0; s < 2; s++) for (int i = 0; i < 3; i++) {
    float side = s ? -1 : 1, y = -7.2 - i * 1.7; float3 a = float3(side * 7.6, y, 15.2), b = float3(side * (24.5 - i * 0.8), y + 3.2 - i * 3.4 + c.look.z * 2, 12.5), wa = c.head.xyz + c.hx.xyz * a.x + c.hy.xyz * a.y + c.hz.xyz * a.z, wb = c.head.xyz + c.hx.xyz * b.x + c.hy.xyz * b.y + c.hz.xyz * b.z;
    float h, d = segment(uv, float2(wa.x, dot(wa, U)), float2(wb.x, dot(wb, U)), h), deep = mix(dot(wa, C), dot(wb, C), h) + 1.5; if (!hit || deep > dot(p, C)) cheek = max(cheek, in(d - mix(0.42, 0.18, h) * max(1.0, 1.3 / px), max(edge, 0.12)));
  }
  over(o, k.eyeL.w > 0 ? float3(0.93) : k.ink.rgb, cheek * 0.85);
  for (int i = 0; i < 8; i++) if (c.fx[i].w > 0) {
    float2 v = uv - c.fx[i].xy; float t = c.fx2[i].y, cs = cos(t), sn = sin(t), z = c.fx[i].z; v = float2(cs * v.x + sn * v.y, -sn * v.x + cs * v.y) / z; float d; float3 col; int kind = int(c.fx[i].w); if (kind == 1) { d = heart(v); col = float3(0.96, 0.27, 0.36); } else if (kind == 2) { d = star(v); col = float3(1, 0.80, 0.22); } else { float h; d = min(segment(v, float2(-0.6, 0.7), float2(0.6, 0.7), h), min(segment(v, float2(0.6, 0.7), float2(-0.6, -0.7), h), segment(v, float2(-0.6, -0.7), float2(0.6, -0.7), h))) - 0.2; col = float3(0.35, 0.42, 0.62); }
    d *= z; over(o, float3(1, 0.985, 0.95), c.fx2[i].x * in(d - 0.9, edge)); over(o, col, c.fx2[i].x * in(d, edge));
  }
  return o;
}

kernel void paint(constant Cat& c [[buffer(0)]], constant Coat& k [[buffer(1)]], device uchar4* out [[buffer(2)]], uint2 g [[thread_position_in_grid]]) {
  int n = int(c.cam.w); float4 sum = 0; for (int j = 0; j < n; j++) for (int i = 0; i < n; i++) sum += look(c, k, float2(c.frame.x + (g.x + (i + 0.5) / n) / c.cam.z, c.frame.y - (g.y + (j + 0.5) / n) / c.cam.z));
  sum /= n * n; float4 o = saturate(sum); out[g.y * uint(c.frame.z) + g.x] = uchar4(uint4(round(float4(o.b, o.g, o.r, o.a) * 255)));
}
