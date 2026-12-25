// Everyone's voice, made from nothing but arithmetic: no recordings.
import AVFAudio

final class Voice {
    private(set) var live: [String: AVAudioPlayer] = [:]; private var humming = "", last: [String: Double] = [:]; var level: Float = 0.6
    static let rate = 32000.0
    /// 16-bit mono sound as a file in memory.
    static func wav(_ s: [Double]) -> Data {
        let top = max(1e-6, s.map(abs).max()!), pcm = s.map { Int16($0 / top * 26000) }; var d = Data("RIFF".utf8); func u32(_ v: Int) { withUnsafeBytes(of: UInt32(v)) { d.append(contentsOf: $0) } }; func u16(_ v: Int) { withUnsafeBytes(of: UInt16(v)) { d.append(contentsOf: $0) } }
        u32(36 + pcm.count * 2); d.append(Data("WAVEfmt ".utf8)); u32(16); u16(1); u16(1); u32(Int(rate)); u32(Int(rate) * 2); u16(2); u16(16); d.append(Data("data".utf8)); u32(pcm.count * 2); pcm.withUnsafeBytes { d.append(contentsOf: $0) }; return d
    }
    /// A value that moves smoothly through (time 0..1, value) points.
    private static func along(_ p: [(Double, Double)], _ t: Double) -> Double { var i = 0; while i < p.count - 2, t > p[i + 1].0 { i += 1 }; let u = min(1, max(0, (t - p[i].0) / (p[i + 1].0 - p[i].0))), e = u * u * (3 - 2 * u); return p[i].1 + (p[i + 1].1 - p[i].1) * e }
    private struct Bell { var a = 0.0, b = 0.0; mutating func ring(_ x: Double, _ f: Double, _ w: Double) -> Double { let r = exp(-.pi * w / Voice.rate), c = 2 * r * cos(2 * .pi * f / Voice.rate), y = (1 - r) * x + c * a - r * r * b; b = a; a = y; return y } }
    /// A buzzing throat through a mouth that opens and closes: tone and the two mouth resonances over time, how much breath, how rough.
    private static func throat(_ long: Double, _ tone: [(Double, Double)], _ f1: [(Double, Double)], _ f2: [(Double, Double)], breath: Double = 0.05, rough: Double = 0, swell: [(Double, Double)] = [(0, 0.15), (0.14, 0.4), (0.4, 1), (0.75, 0.75), (1, 0.12)], start: Double = 0.07, stop: Double = 0.22) -> [Double] {
        let n = Int(long * rate); var out = [Double](repeating: 0, count: n), ph = 0.0, soft = 0.0, one = Bell(), two = Bell(), three = Bell(), air = 0.0, grit = 0.0
        for i in 0..<n {
            let t = Double(i) / Double(n), s = Double(i) / rate, f = along(tone, t) * (1 + 0.012 * sin(2 * .pi * 6.5 * s) * t); ph += f / rate; ph -= ph.rounded(.down)
            let open = 0.62, glot = ph < open ? pow(sin(.pi * ph / open), 2) * (1 - 0.3 * ph) : 0; air += (Double.random(in: -1...1) - air) * 0.5; grit += (Double.random(in: -1...1) - grit) * 0.02; let x = (glot - soft) * (1 + rough * grit * 8); soft += (glot - soft) * 0.3
            let m = along(swell, t); out[i] = (one.ring(x + air * breath * 0.6, along(f1, t), 130) + two.ring(x + air * breath, along(f2, t), 190) * 0.75 * m + three.ring(x + air * breath * 1.2, 3700, 320) * 0.35 * m) * min(1, t / start) * min(1, (1 - t) / stop) * (0.45 + 0.55 * m)
        }
        let top = max(1e-6, out.map(abs).max()!); return out.map { $0 / top }
    }
    private static func gap(_ s: Double) -> [Double] { [Double](repeating: 0, count: Int(s * rate)) }
    /// What each animal says, loud or soft.
    static func cry(_ kind: String, loud: Bool, pitch p0: Double) -> [Double] {
        let p = p0 * Double.random(in: 0.94...1.06); func up(_ a: [(Double, Double)]) -> [(Double, Double)] { a.map { ($0.0, $0.1 * p) } }; let quick: [(Double, Double)] = [(0, 0.6), (0.25, 1), (1, 0.2)]
        switch kind {
        case "bark": let w = throat(0.15, up([(0, 330), (0.3, 520), (1, 260)]), [(0, 600), (0.3, 950), (1, 500)], [(0, 1200), (0.3, 1500), (1, 1000)], breath: 0.3, rough: 0.5, swell: quick, start: 0.05, stop: 0.4); return loud ? w + gap(0.09) + w : w
        case "yip": let w = throat(0.11, up([(0, 620), (0.35, 1050), (1, 560)]), [(0, 700), (0.35, 1100), (1, 700)], [(0, 1900), (0.35, 2500), (1, 1700)], breath: 0.15, swell: quick, start: 0.06, stop: 0.4); return loud ? w + gap(0.06) + w + gap(0.06) + w : w
        case "squeak": let w = throat(0.08, up([(0, 1500), (0.4, 2300), (1, 1700)]), [(0, 1600), (0.4, 2300), (1, 1700)], [(0, 3000), (1, 3200)], breath: 0.03, swell: quick, start: 0.1, stop: 0.4); return loud ? w + gap(0.05) + w + gap(0.05) + w : w
        case "growl": return throat(loud ? 0.75 : 0.35, up([(0, 105), (0.35, 150), (1, 90)]), [(0, 350), (0.35, 620), (1, 330)], [(0, 900), (0.35, 1100), (1, 700)], breath: 0.25, rough: 1.4)
        case "roar": return throat(loud ? 0.8 : 0.35, up([(0, 190), (0.3, 330), (1, 130)]), [(0, 400), (0.3, 900), (1, 400)], [(0, 1100), (0.3, 1700), (1, 800)], breath: 0.4, rough: 1.8)
        case "oink": let w = throat(0.17, up([(0, 130), (0.4, 210), (1, 120)]), [(0, 420), (0.4, 700), (1, 380)], [(0, 1300), (0.4, 1750), (1, 1200)], breath: 0.7, rough: 2.2, start: 0.08); return loud ? w + gap(0.08) + w : w
        case "chatter": var s: [Double] = []; for i in 0..<(loud ? 5 : 2) { s += throat(0.1, up([(0, 420 + Double(i) * 50), (0.6, 820 + Double(i) * 60), (1, 640)]), [(0, 400), (0.6, 1000), (1, 700)], [(0, 900), (0.6, 1700), (1, 1200)], breath: 0.12, swell: quick, start: 0.08, stop: 0.3) + gap(0.035) }; return s
        case "bells": let n = Int((loud ? 1.3 : 0.7) * rate); var s = [Double](repeating: 0, count: n); for h in 0..<(loud ? 7 : 3) { let at = Int((Double(h) * 0.11 + Double.random(in: 0...0.02)) * rate), f = p * Double.random(in: 2050...2300); for (r, a) in [(1.0, 1.0), (1.51, 0.6), (2.03, 0.45), (2.74, 0.3)] { for i in at..<n { let t = Double(i - at) / rate; s[i] += a * sin(2 * .pi * f * r * t) * exp(-t * (7 + 4 * r)) } } }; return s
        default: return loud ? throat(0.72, up([(0, 470), (0.14, 640), (0.42, 720), (0.75, 600), (1, 430)]), [(0, 330), (0.16, 480), (0.42, 1050), (0.72, 900), (1, 420)], [(0, 1500), (0.16, 2500), (0.45, 1800), (0.75, 1250), (1, 850)])
                             : throat(0.3, up([(0, 620), (0.35, 860), (1, 700)]), [(0, 350), (0.4, 720), (1, 420)], [(0, 1700), (0.4, 2500), (1, 1600)])
        }
    }
    /// Breathing in and out, chopped 25 times a second. The end meets the beginning, so it can go on for ever.
    static func purr(_ pitch: Double, snore: Bool) -> [Double] {
        let long = snore ? 4.0 : 2.4, n = Int(long * rate); var out = [Double](repeating: 0, count: n), low = 0.0, lower = 0.0, body = Bell(), chest = Bell(); let beats = (long * 25 * pitch).rounded()
        for i in 0..<(n + 8000) { let t = Double(i % n) / Double(n), inn = t < 0.46, u = inn ? t / 0.46 : (t - 0.46) / 0.54, air = pow(sin(.pi * u), 0.7), b = (t * beats).truncatingRemainder(dividingBy: 1), knock = snore ? 0.5 : exp(-b * 7) * 2.2
            low += (Double.random(in: -1...1) - low) * (snore ? 0.10 : 0.16); lower += (low - lower) * 0.3; let x = lower * air * knock * (inn ? 1 : 0.8), y = body.ring(x, inn ? 210 : 170, 120) + chest.ring(x, inn ? 480 : 390, 260) * 0.6 + x * 0.15; if i >= 8000 { out[i % n] = y } else if i < n { out[i] = y } }
        return snore ? out.map { $0 * 0.4 } : out
    }
    static func pat() -> [Double] { let n = Int(0.13 * rate); var ph = 0.0, low = 0.0; return (0..<n).map { i in let t = Double(i) / rate; ph += (150 * exp(-t * 26) + 58) / rate; low += (Double.random(in: -1...1) - low) * 0.25; return sin(2 * .pi * ph) * exp(-t * 34) + low * 0.9 * exp(-t * 95) } }

    func play(_ n: String, kind: String, pitch: Double, now: Double) {
        let gap = n == "meow" ? 0.7 : n == "mew" ? 0.35 : 0.04; if now - (last[n] ?? -9) < gap { return }; last[n] = now
        let s = n == "pat" ? Voice.pat() : Voice.cry(kind, loud: n == "meow", pitch: pitch); guard let p = try? AVAudioPlayer(data: Voice.wav(s)) else { return }; p.volume = level * (n == "pat" ? 0.7 : 1); p.play(); live[n] = p
    }
    func hum(_ n: String, pitch: Double) {
        if n == humming { return }; if let p = live["hum"] { p.setVolume(0, fadeDuration: 0.3); live["was"] = p; live["hum"] = nil }; humming = n; if n.isEmpty { return }
        guard let p = try? AVAudioPlayer(data: Voice.wav(Voice.purr(pitch, snore: n == "snore"))) else { return }; p.numberOfLoops = -1; p.volume = 0; p.play(); p.setVolume(level * (n == "snore" ? 0.25 : 0.7), fadeDuration: 0.4); live["hum"] = p
    }
    func tidy() { for (k, p) in live where !p.isPlaying || (k == "was" && p.volume == 0) { p.stop(); live[k] = nil } }      // lets go of the audio device
    func hush() { for p in live.values { p.stop() }; live = [:]; humming = "" }
}
