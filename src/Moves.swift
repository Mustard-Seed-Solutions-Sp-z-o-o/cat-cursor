// How the cat holds itself: a pose is a handful of points and angles; each clip is a function from 0..1 to a pose.
import Foundation
import simd
typealias V3 = SIMD3<Float>
typealias V4 = SIMD4<Float>
let tau = Float.pi * 2
func V(_ x: Float, _ y: Float, _ z: Float) -> V3 { V3(x, y, z) }
func ease(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }
func bump(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = min(1, max(0, (x - a) / (b - a))); return pow(sin(t * .pi), 2) }        // 0, up to 1 in the middle, 0
func blend(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }

struct Fx { var at: V3, size: Float, kind: Float, alpha: Float, turn: Float }
struct Pose {
    var pelvis = V(0, 21, -13), mid = V(0, 19.5, -1), chest = V(0, 22, 11), head = V(0, 42, 21), belly: Float = 13.4
    var headYaw: Float = 0, headPitch: Float = 0, headRoll: Float = 0
    var paws = [V(6.8, 0, 14), V(-6.8, 0, 14), V(7.4, 0, -14), V(-7.4, 0, -14)], pawPitch: [Float] = [0, 0, 0, 0]
    var tailUp: Float = 1.15, tailSide: Float = 0, tailCurl: Float = 0.05, tailBend: Float = 0, tailWave: Float = 0, tailPhase: Float = 0, tailTip: Float = 0
    var open: Float = 1, happy: Float = 0, dizzy: Float = -1, pupil: Float = 1, lookX: Float = 0, lookY: Float = 0, mouth: Float = 0, blush: Float = 0
    var earL: Float = 0, earR: Float = 0, earOut: Float = 0
    var at = V(0, 0, 0), yaw: Float = 0, pitch: Float = 0, roll: Float = 0, pivot: Float = 0, fx: [Fx] = []

    static func mix(_ a: Pose, _ b: Pose, _ t: Float) -> Pose {
        var p = a; func m(_ k: WritableKeyPath<Pose, Float>) { p[keyPath: k] = blend(a[keyPath: k], b[keyPath: k], t) }; func v(_ k: WritableKeyPath<Pose, V3>) { p[keyPath: k] = a[keyPath: k] + (b[keyPath: k] - a[keyPath: k]) * t }
        for k in [\Pose.belly, \.headYaw, \.headPitch, \.headRoll, \.tailUp, \.tailSide, \.tailCurl, \.tailBend, \.tailWave, \.tailPhase, \.tailTip, \.open, \.pupil, \.lookX, \.lookY, \.mouth, \.blush, \.earL, \.earR, \.earOut, \.pitch, \.roll, \.pivot] { m(k) }
        for k in [\Pose.pelvis, \.mid, \.chest, \.head, \.at] { v(k) }; for i in 0..<4 { p.paws[i] = a.paws[i] + (b.paws[i] - a.paws[i]) * t; p.pawPitch[i] = blend(a.pawPitch[i], b.pawPitch[i], t) }
        p.happy = t < 0.5 ? a.happy : b.happy; p.dizzy = t < 0.5 ? a.dizzy : b.dizzy; p.fx = t < 0.5 ? a.fx : b.fx; return p
    }
}

/// What the shader gets: the same layout as `Cat` in cat.metal.
struct CatData { var v = [V4](repeating: V4(0, 0, 0, 0), count: 2 + 5 + 16 + 10 + 4 + 3 + 16) }
func turnY(_ a: Float) -> simd_float3x3 { simd_float3x3(V(cos(a), 0, -sin(a)), V(0, 1, 0), V(sin(a), 0, cos(a))) }
func turnX(_ a: Float) -> simd_float3x3 { simd_float3x3(V(1, 0, 0), V(0, cos(a), sin(a)), V(0, -sin(a), cos(a))) }      // positive: looks down
func turnZ(_ a: Float) -> simd_float3x3 { simd_float3x3(V(cos(a), sin(a), 0), V(-sin(a), cos(a), 0), V(0, 0, 1)) }
let TILT: Float = 24 * .pi / 180                                                    // the camera looks down this much

/// The tail of each kind of animal: how long, how thick at the root, in the middle and at the end, and how much it curls by itself.
struct Tail { var long: Float = 1, root: Float = 3.9, middle: Float = 5.2, end: Float = 4.4, curl: Float = 0, lift: Float = -9 }
func build(_ p: Pose, _ coat: Coat, _ tail: Tail, heading: Float, px: Float, samples: Int) -> (CatData, left: Int, top: Int, w: Int, h: Int) {
    var c = CatData(); let R = turnY(heading + p.yaw) * turnX(p.pitch) * turnZ(p.roll), up = V(0, p.pivot, 0), whole = turnY(heading + p.yaw)
    func W(_ q: V3) -> V3 { R * (q - up) + up + whole * p.at }
    func put(_ i: Int, _ q: V3, _ r: Float) { let w = W(q); c.v[i] = V4(w.x, w.y, w.z, r) }
    func dir(_ i: Int, _ q: V3, _ r: Float = 0) { let w = R * q; c.v[i] = V4(w.x, w.y, w.z, r) }
    put(2, p.pelvis, 13.2); put(3, p.mid, p.belly); put(4, p.chest, 12.6); put(5, p.chest + (p.head - p.chest) * 0.62 - V(0, 2, 0), 10.5)
    let along = simd_normalize(p.chest - p.pelvis + V(0, 0, 1e-3)); var back = V(0, 1, 0) - along * along.y; if simd_length(back) < 0.35 { back = V(0, 0, -1) - along * -along.z }; dir(6, simd_normalize(back))
    for i in 0..<4 { // two bones per leg; elbows point back, knees point forward
        let front = i < 2, s: Float = i % 2 == 0 ? 1 : -1, hip = (front ? p.chest + V(s * 6.2, -3.5, 1) : p.pelvis + V(s * 6.8, -3, 0)), foot = p.paws[i] + V(0, 4.3, -2), l1: Float = front ? 9 : 10, l2: Float = front ? 9 : 9.5
        let d = foot - hip, len = max(1, min(simd_length(d), l1 + l2 - 0.1)), u = simd_normalize(d + V(0, -1e-3, 0)), k = (l1 * l1 - l2 * l2 + len * len) / (2 * len), h = sqrt(max(0, l1 * l1 - k * k))
        var bend = V(s * 0.25, 0, front ? -1 : 1); bend -= u * simd_dot(bend, u); let knee = hip + u * k + simd_normalize(bend + V(0, 1e-3, 0)) * h
        put(7 + i, hip, front ? 6.6 : 8.2); put(11 + i, knee, front ? 5.6 : 6.6); put(15 + i, foot, 4.7); let q = p.pawPitch[i]; dir(19 + i, V(s * 0.08, -sin(q), cos(q)))
    }
    var t = p.pelvis + V(0, 5.5, -8.5), a = max(p.tailUp, tail.lift), b = p.tailSide * (tail.lift > 0 ? 0.25 : 1); let bend = p.tailBend * (tail.lift > 0 ? 0.2 : 1); let seg: Float = 5.1 * tail.long
    for i in 0..<10 { // the tail: ten points, each a little further round
        let f = Float(i) / 9; put(23 + i, t, 0); var w = W(t); let fat = f < 0.6 ? blend(tail.root, tail.middle, ease(0, 0.6, f)) : blend(tail.middle, tail.end, ease(0.6, 1, f)); w.y = max(w.y, fat - 0.2); c.v[23 + i] = V4(w.x, w.y, w.z, fat)
        let wave = p.tailWave * sin(p.tailPhase - f * 3.4) * f, u = a + p.tailTip * f * f; t += V(sin(b + wave) * cos(u), sin(u), -cos(b + wave) * cos(u)) * seg; a += p.tailCurl + tail.curl; b += bend
    }
    let H = R * turnY(p.headYaw) * turnX(p.headPitch) * turnZ(p.headRoll), hc = W(p.head); c.v[33] = V4(hc.x, hc.y, hc.z, 0); for k in 0..<3 { c.v[34 + k] = V4(H[k].x, H[k].y, H[k].z, 0) }
    c.v[37] = V4(p.earL, p.earR, p.earOut, p.earOut); c.v[38] = V4(p.open, p.happy, p.dizzy, p.pupil); c.v[39] = V4(p.lookX, p.lookY, p.mouth, p.blush)
    let S = sin(TILT), K = cos(TILT); func flat(_ w: V3) -> SIMD2<Float> { SIMD2(w.x, w.y * K - w.z * S) }
    var lo = SIMD2<Float>(1e9, 1e9), hi = -lo; func see(_ q: SIMD2<Float>, _ r: Float) { lo = simd_min(lo, q - r); hi = simd_max(hi, q + r) }
    for i in [2, 3, 4, 5] + Array(7..<19) + Array(23..<33) { let q = c.v[i]; see(flat(V(q.x, q.y, q.z)), q.w + 10 + (coat.marks3.w > 0 || coat.gear.x > 0 ? 8 : 0) + (coat.gearA.w > 1 && i > 24 ? 42 : 0)); see(flat(V(q.x, 0, q.z)), q.w + 13) }; see(flat(hc), max(coat.gear.w > 0 ? 50 : 42, 26 + 18 * coat.ears.x))
    for (i, f) in p.fx.prefix(8).enumerated() { let q = flat(whole * f.at); c.v[40 + i] = V4(q.x, q.y, f.size, f.alpha > 0.02 ? f.kind : 0); c.v[48 + i] = V4(f.alpha, f.turn, 0, 0); if f.alpha > 0.02 { see(q, f.size * 1.6 + 2) } }
    let left = Int((lo.x * px).rounded(.down)), top = Int((-hi.y * px).rounded(.down)), w = Int((hi.x * px).rounded(.up)) - left, h = Int((-lo.y * px).rounded(.up)) - top
    c.v[0] = V4(S, K, px, Float(samples)); c.v[1] = V4(Float(left) / px, -Float(top) / px, Float(w), Float(h)); return (c, left, top, w, h)
}

// ------------------------------------------------------------------------------------------------ the poses
let stand = Pose()
let sitting: Pose = { var p = Pose(); p.pelvis = V(0, 13.2, -7); p.mid = V(0, 18, -2.5); p.chest = V(0, 25.5, 3.5); p.head = V(0, 46, 9); p.belly = 14.2; p.paws = [V(5.2, 0, 13), V(-5.2, 0, 13), V(12.5, 0, 7), V(-12.5, 0, 7)]
    p.tailUp = -0.25; p.tailSide = 0.55; p.tailCurl = 0.02; p.tailBend = 0.24; return p }()
let loafing: Pose = { var p = Pose(); p.pelvis = V(0, 12.4, -12); p.mid = V(0, 12.6, -2); p.chest = V(0, 13.6, 7); p.head = V(0, 31, 15); p.belly = 13.8; p.paws = [V(5, 0.4, 14), V(-5, 0.4, 14), V(11, 0, -4), V(-11, 0, -4)]
    p.tailUp = -0.3; p.tailSide = 0.7; p.tailBend = 0.27; p.open = 0.55; p.headPitch = 0.05; return p }()
let curled: Pose = { var p = Pose(); p.pelvis = V(11, 11.4, -4); p.mid = V(1, 12, -12); p.chest = V(-10, 11.6, -3); p.head = V(-6, 16.5, 9); p.belly = 13; p.paws = [V(-1, 0, 14), V(-13, 0, 12), V(12, 0, 9), V(5, 0, 7)]
    p.headPitch = 0.22; p.headRoll = 0.24; p.headYaw = 0.12; p.tailUp = -0.4; p.tailSide = 1.75; p.tailBend = 0.26; p.open = 0; p.earOut = 0.1; return p }()

func walk(_ t: Float) -> Pose {
    var p = stand; let L: Float = 34, duty: Float = 0.6
    for (i, o) in [Float(0.25), 0.75, 0, 0.5].enumerated() { let u = (t + o).truncatingRemainder(dividingBy: 1), half = L * duty / 2; if u < duty { p.paws[i].z += half - u * L } else { let k = (u - duty) / (1 - duty); p.paws[i].z += -half + 2 * half * ease(0, 1, k); p.paws[i].y = 5.2 * sin(k * .pi); p.pawPitch[i] = -0.5 * sin(k * tau) } }
    let b = cos(t * tau * 2); p.pelvis.y += 0.7 * b; p.chest.y -= 0.7 * b; p.mid.x = 0.9 * sin(t * tau); p.pelvis.x = 1.1 * sin(t * tau); p.chest.x = -0.8 * sin(t * tau); p.head.y -= 0.9 * cos(t * tau * 2 + 0.6); p.head.z += 0.6 * b; p.headRoll = 0.03 * sin(t * tau)
    p.tailUp = 1.2; p.tailCurl = 0.04; p.tailWave = 0.35; p.tailPhase = t * tau; p.tailTip = 0.3; return p
}
func gallop(_ t: Float) -> Pose {
    var p = stand; let duty: Float = 0.3, half: Float = 15
    for (i, o) in [Float(0.50), 0.58, 0.0, 0.08].enumerated() { let u = (t + 1 - o).truncatingRemainder(dividingBy: 1); if u < duty { p.paws[i].z += half - 2 * half * u / duty } else { let k = (u - duty) / (1 - duty); p.paws[i].z += -half + 2 * half * ease(0.05, 0.95, k); p.paws[i].y = 9 * pow(sin(k * .pi), 0.8); p.pawPitch[i] = -0.9 * sin(k * tau) } }
    let g = sin((t - 0.02) * tau), air = max(0, sin((t - 0.32) * tau * 2)) // gathered and stretched
    p.pelvis.z += 3.2 * g; p.chest.z += 1.5 - 1.8 * g; p.pelvis.y += 1.6 * cos(t * tau); p.chest.y += -1.6 * cos(t * tau) - 0.5; p.mid.y += 1.8 * max(0, g); p.at.y = 3.2 * air
    p.head = V(0, 38.5 - 1.5 * cos(t * tau + 0.5), 25 - 1.2 * g); p.headPitch = 0.06 + 0.05 * sin(t * tau); p.earL = 0.45; p.earR = 0.45; p.pupil = 1.12
    p.tailUp = 0.55 + 0.2 * sin(t * tau); p.tailCurl = 0.03; p.tailWave = 0.18; p.tailPhase = t * tau; p.tailTip = 0.35 * cos(t * tau); return p
}
func sit(_ t: Float) -> Pose { // calm: breathing, one blink, an ear flick, the tail tip taps
    var p = sitting; let b = sin(t * tau * 2); p.chest.y += 0.35 * b; p.head.y += 0.5 * b; p.mid.y += 0.2 * b; p.open = 1 - bump(0.30, 0.38, t); p.earR = 0.8 * bump(0.62, 0.70, t); p.headRoll = 0.07 * bump(0.55, 0.95, t); p.tailTip = 0.75 * bump(0.08, 0.26, t) + 0.55 * bump(0.72, 0.9, t); p.lookX = 0.5 * bump(0.42, 0.62, t); return p
}
func wash(_ t: Float) -> Pose { // lick the paw, then wipe the cheek with it
    var p = sitting; let up = ease(0, 0.12, t) * (1 - ease(0.9, 1, t)), rub = ease(0.45, 0.55, t) * (1 - ease(0.88, 0.94, t)), lick = sin(t * tau * 6) * (1 - rub), wipe = sin(t * tau * 5) * rub
    p.paws[0] = V(5.2, 0, 13) * (1 - up) + V(3.6 + 7 * rub, 31 + 5 * rub + 1.4 * lick - 5 * wipe, 23.5 - 1.5 * rub) * up; p.pawPitch[0] = 0.5 * up; p.headPitch = 0.26 * up + 0.05 * lick * up; p.headRoll = -0.16 * rub; p.headYaw = 0.10 * up; p.open = up > 0.5 ? 0 : 1; p.happy = 0; p.mouth = 0.22 * up * (1 - rub); return p
}
func loaf(_ t: Float) -> Pose { var p = loafing; let b = sin(t * tau); p.mid.y += 0.35 * b; p.chest.y += 0.3 * b; p.head.y += 0.45 * b; p.open = 0.55 * (1 - bump(0.4, 0.7, t)); p.earL = 0.7 * bump(0.76, 0.9, t); return p }
func snooze(_ t: Float) -> Pose {
    var p = curled; let b = sin(t * tau); p.belly += 0.35 * b; p.mid.y += 0.5 * b; p.chest.y += 0.25 * b; p.head.y += 0.25 * b
    for i in 0..<2 { let u = (t + Float(i) * 0.5).truncatingRemainder(dividingBy: 1); p.fx.append(Fx(at: V(4 + 9 * u + 2 * sin(u * 6), 36 + 24 * u, 10), size: 2.2 + 2.2 * u, kind: 3, alpha: sin(u * .pi), turn: 0.2 * sin(u * 5))) }; return p
}
func wakeUp(_ t: Float) -> Pose { // front down, bottom up, a big yawn
    var s = stand; s.chest = V(0, 13.5, 11); s.mid = V(0, 18, -1); s.pelvis = V(0, 25, -13); s.head = V(0, 28, 22); s.headPitch = -0.12; s.paws[0] = V(7, 0, 27); s.paws[1] = V(-7, 0, 27); s.tailUp = 1.35; s.tailCurl = -0.06; s.open = 0; s.mouth = 0.95; s.earL = 0.5; s.earR = 0.5
    return t < 0.5 ? .mix(sitting, s, ease(0, 0.42, t)) : .mix(s, sitting, ease(0.62, 1, t))
}
func bat(_ t: Float, _ side: Int) -> Pose { // a quick smack on the dot
    var p = sitting; let up = ease(0, 0.28, t) * (1 - ease(0.34, 0.52, t)), hit = ease(0.34, 0.52, t) * (1 - ease(0.72, 1, t)), s: Float = side == 0 ? 1 : -1, rest = p.paws[side]
    p.paws[side] = rest * (1 - up - hit) + V(s * 15, 29, 21) * up + V(s * 0.5, 0.3, 24) * hit; p.pawPitch[side] = -0.9 * up + 0.12 * hit; p.chest.z += 2.4 * hit; p.chest.y -= 1.2 * hit; p.head.z += 3.4 * hit; p.head.y -= 2.4 * hit; p.headPitch = 0.12 * up + 0.22 * hit; p.headRoll = -s * 0.10 * up; p.lookY = -0.7; p.pupil = 1.15; p.earL = -0.15; p.earR = -0.15; p.tailTip = 0.9 * up; return p
}
func pounce(_ t: Float) -> Pose { // a wiggle, a hop, both paws on it
    var c = stand; c.pelvis = V(0, 19, -15); c.mid = V(0, 15, -4); c.chest = V(0, 14, 7); c.head = V(0, 30, 15); c.paws[0].z = 11; c.paws[1].z = 11; c.pupil = 1.2; c.lookY = -0.5; c.tailUp = 0.7; c.pelvis.x = 1.8 * sin(t * tau * 7); c.earL = 0.15; c.earR = 0.15
    var j = stand; j.at = V(0, 9, 0); j.pelvis.z = -15; j.head = V(0, 43, 23); j.paws = [V(5, 9, 24), V(-5, 9, 24), V(7, -1, -21), V(-7, -1, -21)]; j.pawPitch = [-0.5, -0.5, 1, 1]; j.pupil = 1.2; j.tailUp = 0.5
    var d = stand; d.chest = V(0, 14.5, 10); d.mid = V(0, 18.5, -2); d.pelvis = V(0, 22, -13); d.head = V(0, 29.5, 21); d.headPitch = 0.28; d.paws[0] = V(3.4, 0, 23); d.paws[1] = V(-3.4, 0, 23); d.lookY = -0.8; d.pupil = 1.15; d.tailUp = 1.1
    if t < 0.36 { return .mix(sitting, c, ease(0, 0.14, t)) }; if t < 0.52 { return .mix(c, j, ease(0.36, 0.48, t)) }; if t < 0.8 { return .mix(j, d, ease(0.52, 0.62, t)) }; return .mix(d, sitting, ease(0.8, 1, t))
}
func knead(_ t: Float) -> Pose { // making biscuits
    var p = Pose.mix(sitting, stand, 0.55); let a = sin(t * tau); p.pelvis = V(0, 16, -10); p.mid = V(0, 17, -3); p.chest = V(1.2 * a, 20, 7); p.head = V(1.4 * a, 38.5, 15.5); p.headPitch = 0.16; p.headRoll = 0.05 * a; p.happy = 1; p.paws = [V(5.8, 6.5 * max(0, a), 20 + 2 * a), V(-5.8, 6.5 * max(0, -a), 20 - 2 * a), V(10.5, 0, 0), V(-10.5, 0, 0)]; p.tailUp = 0.9; p.tailSide = 0.2; p.tailBend = 0.05; p.tailWave = 0.3; p.tailPhase = t * tau; return p
}
func hold(_ t: Float) -> Pose { // hangs on to the dot while something is dragged
    var p = loafing; let a = sin(t * tau); p.pelvis = V(1.2 * a, 14.5, -16); p.mid = V(0, 13, -5); p.chest = V(0, 13, 6); p.head = V(0, 29.5, 15); p.headPitch = 0.1; p.paws = [V(3.2, 0, 22), V(-3.2, 0, 22), V(10, 0, -21 - 2 * a), V(-10, 0, -21 + 2 * a)]; p.open = 1; p.pupil = 1.25; p.lookY = -0.6; p.earL = 0.5; p.earR = 0.5; p.tailUp = 0.5; p.tailSide = 0; p.tailBend = 0; p.tailWave = 0.5; p.tailPhase = t * tau; return p
}
func meow(_ t: Float, _ loud: Float) -> Pose { var p = sitting; let o = ease(0.05, 0.3, t) * (1 - ease(0.66, 0.95, t)); p.mouth = loud * o; p.headPitch = -0.20 * o * loud; p.head.y += 1.2 * o; p.open = 1 - o * (loud > 0.7 ? 1 : 0.35); p.earL = 0.3 * o * loud; p.earR = p.earL; p.tailTip = 0.6 * o; return p }
func purr(_ t: Float) -> Pose {
    var p = sitting; let a = sin(t * tau); p.happy = 1; p.blush = 1; p.headRoll = 0.12 * a; p.head.x = 1.3 * a; p.chest.x = 0.6 * a; p.tailTip = 0.5 + 0.5 * a
    for i in 0..<3 { let u = (t + Float(i) / 3).truncatingRemainder(dividingBy: 1), s: Float = [-1, 1, 0.2][i]; p.fx.append(Fx(at: V(s * 17 + 2 * sin(u * 7), 60 + 20 * u, 8), size: 3.6, kind: 1, alpha: bump(-0.1, 1.05, u), turn: 0.2 * sin(u * 7 + Float(i)))) }; return p
}
func dizzy(_ t: Float) -> Pose {
    var p = sitting; let a = t * tau * 2, out = 1 - ease(0.86, 1, t); p.dizzy = t < 0.93 ? (t * tau * 3).truncatingRemainder(dividingBy: tau) : -1; p.head.x = 3 * sin(a) * out; p.head.z += 2 * cos(a) * out; p.headRoll = 0.24 * sin(a + 0.5) * out; p.headPitch = 0.08 * cos(a) * out; p.chest.x = 1.6 * sin(a - 0.4) * out; p.mouth = 0.18 * out; p.earOut = 0.3 * out
    for i in 0..<4 { let b = a * 0.75 + Float(i) * tau / 4; p.fx.append(Fx(at: V(17 * cos(b), 68 + 1.5 * sin(b * 2), 9 + 17 * sin(b)), size: 3.4 + 0.8 * sin(b), kind: 2, alpha: out, turn: b)) }; return p
}
func rollOver(_ t: Float, _ side: Float) -> Pose { // flops on its back, wiggles, comes back
    var b = loafing; b.roll = side * .pi * 0.66; b.pivot = 13; b.chest = V(0, 13, 8); b.mid = V(0, 12.4, -2); b.pelvis = V(0, 13, -12); b.head = V(0, 18, 25); b.headPitch = 0; b.headRoll = -side * .pi * 0.52; b.headYaw = side * 0.35; let w = sin(t * tau * 3); b.paws = [V(7 + w, -9, 13), V(-7 + w, -9, 13), V(8 - w, -9, -12), V(-8 - w, -9, -12)]; b.pawPitch = [0.9, 0.9, 0.9, 0.9]; b.pelvis.x = 2.2 * w; b.chest.x = -1.6 * w; b.happy = 1; b.tailUp = -0.1; b.tailBend = 0.1; b.tailSide = 0.4 * w; b.blush = 1
    return t < 0.5 ? .mix(loafing, b, ease(0, 0.26, t)) : .mix(b, loafing, ease(0.76, 1, t))
}
func dance(_ t: Float) -> Pose { // up on two legs, like the sticker cats
    var p = Pose(); let a = sin(t * tau), b = abs(cos(t * tau)); p.pelvis = V(2.2 * a, 15 + 1.2 * b, -2); p.mid = V(1.2 * a, 22 + b, -0.5); p.chest = V(-0.6 * a, 30 + b, 0.5); p.head = V(-1.8 * a, 50.5 + 1.4 * b, 4); p.headRoll = 0.14 * a; p.belly = 14
    p.paws = [V(16, 27 + 8 * a, 11), V(-16, 27 - 8 * a, 11), V(7.5, 2.6 * max(0, a), 4), V(-7.5, 2.6 * max(0, -a), 4)]; p.pawPitch = [-0.9, -0.9, 0, 0]; p.happy = b > 0.5 ? 1 : 0; p.mouth = 0.25; p.tailUp = 0.2; p.tailCurl = 0.12; p.tailWave = 0.7; p.tailPhase = t * tau; return p
}
func chase(_ t: Float) -> Pose { // round and round after its own tail
    var p = gallop((t * 5).truncatingRemainder(dividingBy: 1)); p.at.y *= 0.5; p.yaw = -t * tau * 2; p.pelvis.x += 6; p.mid.x -= 1; p.chest.x += 3; p.head.x = 12; p.head.z -= 4; p.headYaw = 0.75; p.tailUp = 0.25; p.tailSide = 0.9; p.tailBend = 0.17; p.earL = 0; p.earR = 0; return p
}
