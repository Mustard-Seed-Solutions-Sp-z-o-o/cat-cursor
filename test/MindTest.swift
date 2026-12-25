// Drives the cat's mind without a screen: every hand movement and trick, at 60 and 15 steps a second and three sizes. Ends with an error if a rule is broken.
import Foundation
var bad = 0; func check(_ ok: Bool, _ what: String) { if !ok { bad += 1; print("FAILED:", what) } }
var seen = Set<String>(), total = 0
@main struct T { static func main() {
    if CommandLine.arguments.last == "trace" { // the same made-up afternoon as `CatCursor.exe --trace`, as numbers
        let m = Mind(); m.size = 0.945; var now = 100.0; m.wake(at: 800, 500, now)
        for i in 0..<2400 { now += 1 / 60.0; let t = Double(i) / 60; if t < 12 || t > 20 && t < 26 { m.dot(800 + 500 * sin(t * 1.3) * min(1, t), 500 + 260 * sin(t * 2.1), now) }; if i == 780 || i == 795 { m.press(0, now) }; if i == 850 { m.press(1, now) }; if i == 900 { m.press(2, now) }; if i == 1000 { m.grab() }; if i == 1060 { m.drop(now) }; if i > 1080 && i < 1120 { m.scroll(now) }; if i == 1700 { m.call(true) }; if i == 1800 { m.play("sleep") }; if i == 2100 { m.play("dance") }
            let r = m.step(now); print(m.name, m.picture, String(format: "%.3f %.3f %.3f", m.x, m.y, r.next), r.moving ? 1 : 0) }; return }
    for c in clips where c.headings.count > 2 { for (i, h) in c.headings.enumerated() { check(abs(h - Double(i) * 2 * .pi / Double(c.headings.count)) < 1e-9, "direction \(i) of \(c.name)") } }
    for hz in [60.0, 15.0] { for unit in [0.6, 0.945, 1.57] {
        let m = Mind(); m.size = unit; var now = 100.0, px = 800.0, py = 500.0, said: [String] = []; m.voice = { said.append($0) }; m.wake(at: px, py, now)
        func run(_ s: Double, _ path: ((Double) -> (Double, Double))? = nil, each: (() -> Void)? = nil) { // s seconds of hand movement
            let t0 = now; while now < t0 + s { now += 1 / hz; if let path { let p = path(min(1, (now - t0) / s)); px = p.0; py = p.1; m.dot(px, py, now) }; let r = m.step(now); total += 1; seen.insert(m.name)
                check(m.picture >= 0 && m.picture < pictures, "picture \(m.picture)"); check(m.x.isFinite && m.y.isFinite, "place"); check(r.next == -1 || r.next >= 0 && r.next < 1.5, "next \(r.next)")
                let d = hypot(m.x - px, m.y - py); if path != nil { check(d < 82 + 62 * unit, "too far behind: \(Int(d)) at \(m.name)") }; each?() } }
        func settled(_ what: String) { let d = hypot((px - m.x) / unit, (py - m.y) / unit / 0.407); check(abs(d - reach) < 15 / unit * 2.5, "\(what): dot \(Int(d)) units away, wants \(Int(reach))"); check(!m.state.contains("up true"), "\(what): still walking") }
        run(1); let still = m.name; check(still == "sit", "starts sitting")
        run(0.5) { (800 - 500 * $0, 500 + 100 * $0) }; check(m.name == "run", "a fast hand makes it run, not \(m.name)"); run(1.5); settled("after a run to the left"); check(m.picture < pictures && m.state.contains("heading -45"), "faces left: \(m.state)"); check(m.x > px, "sits right of the dot")
        run(0.6) { (300 + 700 * $0, 600 - 200 * $0) }; run(1.5); settled("after a run to the right"); check(m.state.contains("heading 45"), "faces right: \(m.state)"); check(m.x < px, "sits left of the dot")
        run(3) { (1000 + 60 * unit * 1.2 * 3 * $0, 400) }; check(m.name == "walk", "a slow hand makes it walk, not \(m.name)"); run(1.2); settled("after a walk")
        let sx = m.x, w = (px, py); run(0.4) { t in (w.0 + 0.3 * sin(t * 20), w.1) }; check(m.x == sx && m.name == "sit", "a trembling hand leaves it sitting")
        for (b, n) in [(0, "batR"), (1, "batL"), (2, "pounce")] { m.press(b, now); run(0.1); check(m.name == n, "button \(b): \(m.name)"); run(1); check(m.name == "sit", "sits again after \(n)") }
        m.press(0, now); let a = m.name; run(0.2); m.press(0, now); check(m.name != a, "a second quick click uses the other paw"); run(1)
        m.grab(); let g = (px, py); run(1) { (g.0 + 300 * $0, g.1 + 90 * $0) }; check(m.name == "hold", "holds on"); check(hypot(px - m.x, py - m.y) < 45 * unit + 6, "stays with what is dragged"); m.drop(now); run(1); check(m.name == "sit", "lets go")
        for _ in 0..<Int(hz) { m.scroll(now); run(1 / hz) }; check(m.name == "knead", "kneads while scrolling: \(m.name)"); run(1); check(m.name == "sit", "stops kneading: \(m.name)")
        let c = (px, py); run(1.1) { (c.0 + 140 * sin($0 * 2 * .pi * 4), c.1) }; check(m.name == "dizzy", "a hard shake makes it dizzy, not \(m.name)"); run(4); check(m.name == "sit", "recovers: \(m.name)")
        m.call(true); check(m.name == "meow", "meows"); run(1.2); m.call(false); check(m.name == "mew", "mews"); run(1)
        for t in ["purr", "dance", "roll", "stretch", "wash", "pounce", "chase", "sleep"] { m.play(t); run(3); check(m.name != "sit" || ["stretch", "pounce", "chase"].contains(t), "\(t) shows: \(m.name)"); run(6) }
        check(m.name == "sleep", "sleeps"); let z = (px, py); run(0.4) { (z.0 + 120 * $0, z.1) }; check(m.name == "run" || m.name == "walk", "wakes at once: \(m.name)"); run(0.75); check(m.name == "wake", "stretches after a nap: \(m.name)"); run(2)
        var quiet = Set<String>(); run(260); quiet.insert(m.name); check(m.name == "sleep", "falls asleep by itself: \(m.name)"); check(m.step(now + 0.01).next == -1, "then rests completely"); check(said.contains("pat") && said.contains("meow") && said.contains("mew"), "sounds: \(Set(said))")
        // corners: the dot must stay reachable
        m.bounds = (1470, 956); for p in [(2.0, 2.0), (1468, 2), (2, 954), (1468, 954)] { let q = (px, py); run(0.5) { (q.0 + (p.0 - q.0) * $0, q.1 + (p.1 - q.1) * $0) }; run(1.2); check(hypot(m.x - px, m.y - py) < 30 * unit, "corner \(p): cat at \(Int(m.x)) \(Int(m.y))") }
    } }
    print(bad == 0 ? "all good:" : "\(bad) failed:", total, "steps, clips seen", seen.count, "of", clips.count, Set(clips.map(\.name)).subtracting(seen).sorted()); exit(bad == 0 ? 0 : 1)
} }
extension T { static func nothing() {} }
