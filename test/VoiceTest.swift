// Every voice, loud and soft: right length, no clicks at the ends, not silent, and where its loudest tone lies.
import Foundation
@main struct T { static func main() { var bad = 0
    for k in ["meow", "bark", "yip", "squeak", "growl", "roar", "oink", "chatter", "bells"] { for loud in [true, false] {
        let s = Voice.cry(k, loud: loud, pitch: 1), top = s.map(abs).max()!, long = Double(s.count) / Voice.rate, rms = sqrt(s.reduce(0) { $0 + $1 * $1 } / Double(s.count)) / top, ends = max(abs(s.first!), abs(s.last!)) / top
        var best = (0.0, 0.0); for f in stride(from: 80.0, to: 4000, by: 20) { var a = 0.0, b = 0.0; for i in stride(from: 0, to: s.count, by: 2) { a += s[i] * cos(2 * .pi * f * Double(i) / Voice.rate); b += s[i] * sin(2 * .pi * f * Double(i) / Voice.rate) }; let e = a * a + b * b; if e > best.1 { best = (f, e) } }
        let ok = top.isFinite && long > 0.05 && long < 1.5 && rms > 0.03 && ends < 0.05 && Voice.wav(s).count == 44 + s.count * 2; if !ok { bad += 1 }; print(ok ? "ok    " : "FAILED", k.padding(toLength: 8, withPad: " ", startingAt: 0), loud ? "loud" : "soft", String(format: "%.2f s, level %.2f, strongest at %.0f Hz, ends %.3f", long, rms, best.0, ends)) } }
    for snore in [false, true] { let s = Voice.purr(1, snore: snore), step = (1..<s.count).map { abs(s[$0] - s[$0 - 1]) }.max()!, seam = abs(s[0] - s.last!); print(seam <= step * 1.5 ? "ok    " : "FAILED", snore ? "snore" : "purr", "seam", seam / step); if seam > step * 1.5 { bad += 1 } }; exit(bad == 0 ? 0 : 1) } }
