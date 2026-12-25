// What the cat does: it chases the dot, stops just behind it, and finds something to do when nothing happens.
// Places are in points from the top left corner of all screens. The cat's place is the spot on the floor under its middle.
import Foundation

final class Mind {
    private(set) var x = 0.0, y = 0.0, picture = 0, name = "sit"
    var size = 1.0                                                                  // points per unit of the cat's body
    var bounds = (w: 1e5, h: 1e5), voice: ((String) -> Void)?, hum: ((String) -> Void)?
    private var dx = 0.0, dy = 0.0, dotAt = -9.0, heading = -Double.pi / 4, clip = clipNamed["sit"]!, phase = 0.0, laps = 0.0, speed = 0.0, still = (x: 0.0, y: 0.0), was = 0.0
    private var idle = 0.0, next = 7.0, drowsy = false, running = false, up = false, held = false, tapped = -9.0, other = false, kneadUntil = 0.0, queue: [(String, Double)] = [], stay = 0.0
    private var turnX = 0.0, going = 0.0, turns: [Double] = []
    private static let flat = 0.55                                                  // how much depth shrinks on the screen, for directions
    private func ahead(_ h: Double) -> (x: Double, y: Double) { (sin(h) * reach * size, cos(h) * reach * size * 0.407) }
    private func near(_ h: Double) -> Double { abs(sin(h)) < 0.12 ? (heading < 0 ? rest[0] : rest[1]) : sin(h) < 0 ? rest[0] : rest[1] }
    private func bend(_ d: Double) -> Double { atan2(sin(d), cos(d)) }

    func wake(at px: Double, _ py: Double, _ now: Double) { dx = px; dy = py; let a = ahead(heading); x = dx - a.x; y = dy - a.y; still = (px, py); was = now; idle = 0; begin("sit") }
    private func begin(_ n: String, laps l: Double = 0) { clip = clipNamed[n]!; name = n; phase = 0; laps = l; hum?(n == "purr" || n == "knead" ? "purr" : n == "sleep" ? "snore" : "") }

    // ---- what the hand does
    func dot(_ px: Double, _ py: Double, _ now: Double) {
        dx = px; dy = py; dotAt = now; let d = px - turnX // a hard shake: five turns, each over 60 points, within a second
        if going == 0 || d * going > 0 { if abs(d) > 60 || going != 0 { going = d == 0 ? going : (d > 0 ? 1 : -1); turnX = px } } else if abs(d) > 60 { going = -going; turnX = px; turns.append(now); turns.removeAll { now - $0 > 1 }; if turns.count >= 5, name != "dizzy", !held { turns = []; queue = []; up = false; begin("dizzy"); voice?("mew") } }
    }
    func press(_ button: Int, _ now: Double) { // 0 left, 1 right, 2 middle
        idle = 0; next = 7; queue = []; if name == "dizzy" { return }; up = false
        if button == 2 { begin("pounce"); voice?("pat"); return }
        other = button == 0 && now - tapped < 0.45 ? !other : false; tapped = now; begin((button == 1) != other ? "batL" : "batR"); voice?("pat")                 // quick clicks: one paw, then the other
    }
    func grab() { held = true; up = false; queue = []; begin("hold") }
    func drop(_ now: Double) { if held { held = false; idle = 0; next = 7; begin("sit"); voice?("mew") } }
    func scroll(_ now: Double) { if held || name == "dizzy" { return }; kneadUntil = now + 0.55; idle = 0; if name != "knead", !up { queue = []; begin("knead") } }
    func call(_ loud: Bool) { if held || name == "dizzy" { return }; idle = 0; up = false; begin(loud ? "meow" : "mew"); voice?(loud ? "meow" : "mew") }
    func play(_ trick: String) {
        idle = 0; next = 7; up = false; queue = []; switch trick {
        case "meow": call(true); case "purr": begin("purr", laps: 4); case "dance": begin("dance", laps: 6); case "roll": begin("lie"); queue = [("roll", 1), ("loaf", 1)]
        case "sleep": begin("lie"); queue = [("curl", 1), ("sleep", 1e9)]; case "stretch": begin("wake"); voice?("mew"); case "chase": begin("chase"); case "wash": begin("wash"); case "pounce": begin("pounce"); voice?("pat"); default: break }
    }
    private func after(_ now: Double) { // a clip came to its end
        if !queue.isEmpty { let q = queue.removeFirst(); begin(q.0, laps: q.1); return }
        switch name {
        case "lie": begin("loaf", laps: 1e9); case "curl": begin("sleep", laps: 1e9); case "down" where drowsy: drowsy = false; begin("wake"); default: begin("sit", laps: 1e9) }
    }
    private func bored() { // nothing has happened for a while
        if name == "sit" { if idle > 24 { begin("lie"); next = 50 } else { let n = ["wash", "sit", "mew", "wash", "roll"].randomElement()!; if n == "roll" { begin("lie"); queue = [("roll", 1), ("loaf", 1)]; next = idle + 12 } else if n != "sit" { begin(n) }; next = min(24.5, idle + Double.random(in: 6...10)) } }
        else if name == "loaf" { begin("curl"); next = 1e9 }
    }

    /// One step. Returns how long until the next one is needed (0: right away, below 0: never), and whether the cat is on its way.
    func step(_ now: Double) -> (next: Double, moving: Bool) {
        let dt = min(0.1, max(0.001, now - was)); was = now; idle += dt
        let far = hypot(dx - still.x, dy - still.y), hop = 9 + 6 * size, stuck = name == "dizzy" || name.hasPrefix("bat") || name == "pounce" || name == "meow" || name == "mew" || name == "knead" || held
        if far > hop { idle = 0; next = 7; if !up, !stuck { if name == "sleep" || name == "curl" { drowsy = true }; queue = []; up = true; hum?("") } }
        // where to be: behind the dot, seen along the way the cat looks
        if up { let vx = dx - x, vy = (dy - y) / Mind.flat, d = hypot(vx, vy); var h = d > reach * size * 1.15 ? atan2(vx, vy) : near(heading); if now - dotAt > 0.10, hypot(goal.x - x, goal.y - y) < 3 * size { h = near(heading) }; let b = bend(h - heading), most = 16 * dt; heading = bend(heading + max(-most, min(most, b * (1 - exp(-dt / 0.055))))) }
        else if held { let vx = dx - x; if abs(vx) > reach * size * 1.2 || vx * heading < 0 && abs(vx) > 14 * size { heading = vx < 0 ? rest[0] : rest[1] } }
        let ox = x, oy = y; if up || stuck, far > 0.01 || hypot(goal.x - x, goal.y - y) > 0.3 { follow(dt, stuck ? 0.05 : 0.115) }
        let went = hypot(x - ox, (y - oy) / Mind.flat); speed += (went / dt - speed) * (1 - exp(-dt / 0.07))
        let off = hypot(goal.x - x, goal.y - y), moving = went > 0.05 || off > 0.6
        if stuck { still = (dx, dy) }
        if up {
            let v = speed / size; running = running ? v > 95 : v > 130; let n = running ? "run" : "walk"; if n != name { let p = phase; clip = clipNamed[n]!; name = n; phase = p }
            phase += dt * (running ? min(4.6, max(2.1, v / 100)) : min(3.4, max(v / 34, abs(bend(near(heading) - heading)) > 0.03 ? 1.3 : 0.5))); phase -= phase.rounded(.down)
            if !moving, now - dotAt > 0.12, abs(bend(near(heading) - heading)) < 0.09 { heading = near(heading); up = false; still = (dx, dy); idle = 0; speed = 0; begin("down") }
        } else {
            phase += dt / clip.seconds
            if name == "knead", now > kneadUntil { begin("sit", laps: 1e9) } else if name == "hold", !held { begin("sit", laps: 1e9) }
            if clip.loops { if phase >= 1 { laps -= 1; phase -= phase.rounded(.down); if name != "hold", name != "knead", name != "sit", laps <= 0 { after(now) } } } else if phase >= 1 { let left = phase - 1; after(now); phase = min(0.5, left * 0.2) }
            if idle > next, queue.isEmpty, name == "sit" || name == "loaf" { bored() }
        }
        // the picture
        let k = clip.headings.count, i = k == 24 || k == 8 ? Int((heading / (2 * .pi / Double(k))).rounded() + Double(k * 4)) % k : k == 2 ? (heading < 0 ? 0 : 1) : 0
        let f = clip.loops ? min(clip.frames - 1, Int(phase * Double(clip.frames))) : min(clip.frames - 1, Int((phase * Double(clip.frames - 1)).rounded())); picture = clip.start + i * clip.frames + f
        if up || moving && stuck || now - dotAt < 0.25 { return (0, up || moving) }
        if name == "sleep", idle > 150 { return (-1, false) }                       // fast asleep: rest completely
        let one = clip.seconds / Double(clip.loops ? clip.frames : clip.frames - 1), at = phase * clip.seconds, to = clip.loops ? (Double(f) + 1) * one : (Double(f) + 0.5) * one; return (max(0.012, to - at + 0.001), false)
    }
    private var goal: (x: Double, y: Double) { let a = ahead(heading); return (min(bounds.w, max(0, dx - a.x)), min(bounds.h + 30, max(0, dy - a.y))) }
    private func follow(_ dt: Double, _ lag: Double) {
        let g = goal, e = exp(-dt / lag); x = g.x + (x - g.x) * e; y = g.y + (y - g.y) * e; let d = hypot(x - g.x, y - g.y), most = 55 + 25 * size, last = 34 * size * dt; if d <= last { x = g.x; y = g.y } else { let to = min(most, d - last) / d; x = g.x + (x - g.x) * to; y = g.y + (y - g.y) * to }   // no creeping at the end, and never far behind, however fast the hand
    }
    var state: String { "\(name) phase \(String(format: "%.2f", phase)) heading \(Int(heading * 180 / .pi)) idle \(Int(idle)) up \(up) held \(held)" }
}
