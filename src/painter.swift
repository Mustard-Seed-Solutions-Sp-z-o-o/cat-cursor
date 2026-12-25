// Draws every picture of one cat on the graphics chip, then ends. The app starts it the first time a cat is chosen.
//   painter <cat> <pixels per unit> <out.cat>        the pictures: count, px, then per picture offset, bytes, x, y, w, h; then 256 colours + one byte a pixel, LZ4
//   painter sheet <pixels per unit> <out.png> [cats] [clip:t:heading ...]      a contact sheet
//   painter menu <pixels per unit> <out.png>         one small portrait each, for the menu
//   painter icon <size> <out.png>
import AppKit
import Metal
@main struct Painter {
    static let device = MTLCreateSystemDefaultDevice()!, queue = device.makeCommandQueue()!
    static let kernel: MTLComputePipelineState = {
        let here = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent(), places = [here.appendingPathComponent("../Resources/cat.metal"), here.appendingPathComponent("../src/cat.metal"), here.appendingPathComponent("cat.metal")]
        let code = try! String(contentsOf: places.first { FileManager.default.fileExists(atPath: $0.path) }!, encoding: .utf8)
        do { return try device.makeComputePipelineState(function: try device.makeLibrary(source: code, options: nil).makeFunction(name: "paint")!) } catch { print(error); exit(1) }
    }()
    static func pose(_ clip: String, _ t: Double, _ heading: Double) -> Pose {
        let t = Float(t); switch clip {
        case "walk": return walk(t); case "run": return gallop(t); case "sit": return sit(t); case "down": return .mix(stand, sitting, ease(0, 1, t)); case "wash": return wash(t); case "lie": return .mix(sitting, loafing, ease(0, 1, t)); case "loaf": return loaf(t)
        case "curl": return .mix(loafing, curled, ease(0, 1, t)); case "sleep": return snooze(t); case "wake": return wakeUp(t); case "batL": return bat(t, 0); case "batR": return bat(t, 1); case "pounce": return pounce(t); case "knead": return knead(t); case "hold": return hold(t)
        case "meow": return meow(t, 1); case "mew": return meow(t, 0.4); case "purr": return purr(t); case "dizzy": return dizzy(t); case "roll": return rollOver(t, heading < 0 ? 1 : -1); case "dance": return dance(t); case "chase": return chase(t); case "stand": return stand; default: fatalError(clip) }
    }
    struct Shot { let data: MTLBuffer, left: Int, top: Int, w: Int, h: Int }
    static func encode(_ e: MTLComputeCommandEncoder, _ p: Pose, _ coat: Look, _ heading: Double, _ px: Float, _ samples: Int) -> Shot {
        let (c, left, top, w, h) = build(p, coat.coat, coat.tail, heading: Float(heading), px: px, samples: samples); let b = device.makeBuffer(length: w * h * 4, options: .storageModeShared)!; var k = coat.coat
        e.setComputePipelineState(kernel); c.v.withUnsafeBytes { e.setBytes($0.baseAddress!, length: $0.count, index: 0) }; e.setBytes(&k, length: MemoryLayout<Coat>.stride, index: 1); e.setBuffer(b, offset: 0, index: 2)
        e.dispatchThreads(MTLSize(width: w, height: h, depth: 1), threadsPerThreadgroup: MTLSize(width: 16, height: 16, depth: 1)); return Shot(data: b, left: left, top: top, w: w, h: h)
    }
    static func image(_ s: Shot) -> CGImage { CGContext(data: s.data.contents(), width: s.w, height: s.h, bitsPerComponent: 8, bytesPerRow: s.w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!.makeImage()! }
    static func one(_ p: Pose, _ coat: Look, _ heading: Double, _ px: Float, _ samples: Int = 3) -> (CGImage, Shot) { let b = queue.makeCommandBuffer()!, e = b.makeComputeCommandEncoder()!, s = encode(e, p, coat, heading, px, samples); e.endEncoding(); b.commit(); b.waitUntilCompleted(); if let x = b.error { print(x); exit(1) }; return (image(s), s) }
    static func canvas(_ w: Int, _ h: Int) -> CGContext { CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)! }
    static func save(_ c: CGContext, _ to: String) { try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: to)) }

    static func main() {
        setvbuf(stdout, nil, _IOLBF, 0); let a = CommandLine.arguments; guard a.count > 3, let px = Float(a[2]) else { print("painter <cat|sheet|menu|icon> <px> <out>"); exit(2) }
        switch a[1] {
        case "sheet":
            let cats = a.count > 4 ? (a[4] == "all" ? everyone.map(\.key) : a[4].split(separator: ",").map(String.init)) : ["ginger"], shots = a.count > 5 ? Array(a[5...]) : ["sit:0:-45", "stand:0:-45", "stand:0:0", "walk:0.2:90", "run:0.3:-90", "stand:0:180", "sleep:0.2:-45", "batL:0.25:-45"]
            let cw = Int(132 * px), ch = Int(112 * px), c = canvas(cw * shots.count, ch * cats.count); c.setFillColor(CGColor(srgbRed: 0.86, green: 0.89, blue: 0.92, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: c.width, height: c.height)); let t0 = Date()
            for (j, k) in cats.enumerated() { for (i, s) in shots.enumerated() { let f = s.split(separator: ":"), (im, r) = one(pose(String(f[0]), Double(f[1])!, Double(f[2])!), look(k), Double(f[2])! * .pi / 180, px); c.draw(im, in: CGRect(x: i * cw + cw / 2 + r.left, y: c.height - (j * ch + Int(88 * px) + r.top + r.h), width: r.w, height: r.h)) } }
            save(c, a[3]); print("sheet", c.width, c.height, String(format: "%.1f ms a picture", Date().timeIntervalSince(t0) * 1000 / Double(cats.count * shots.count)))
        case "menu": // portraits of 75 x 64 pixels, one under the other
            let c = canvas(75, 64 * everyone.count); for (j, k) in everyone.enumerated() { let (im, r) = one(sitting, look(k.key), -.pi / 5, px, 5); c.saveGState(); c.clip(to: CGRect(x: 0, y: c.height - j * 64 - 64, width: 75, height: 64)); c.draw(im, in: CGRect(x: 32 + r.left, y: c.height - (j * 64 + 58 + r.top + r.h), width: r.w, height: r.h)); c.restoreGState() }; save(c, a[3])
        case "icon":
            let n = Int(px), c = canvas(n, n), s = CGFloat(n), box = CGRect(x: s * 0.1, y: s * 0.1, width: s * 0.8, height: s * 0.8); c.addPath(CGPath(roundedRect: box, cornerWidth: s * 0.18, cornerHeight: s * 0.18, transform: nil)); c.clip()
            c.drawLinearGradient(CGGradient(colorsSpace: nil, colors: [CGColor(srgbRed: 0.36, green: 0.70, blue: 0.72, alpha: 1), CGColor(srgbRed: 0.13, green: 0.36, blue: 0.47, alpha: 1)] as CFArray, locations: [0, 1])!, start: CGPoint(x: 0, y: s * 0.9), end: CGPoint(x: 0, y: s * 0.1), options: [])
            var p = bat(0.24, 1); p.lookX = -0.4; let u = Float(n) / 104, (im, r) = one(p, look("ginger"), -.pi / 5, u, 4); c.draw(im, in: CGRect(x: Int(s * 0.545) + r.left, y: Int(s * 0.24) - r.top - r.h, width: r.w, height: r.h))
            let m = CGPoint(x: s * 0.27, y: s * 0.235), g = CGGradient(colorsSpace: nil, colors: [CGColor(srgbRed: 1, green: 0.1, blue: 0.12, alpha: 0.9), CGColor(srgbRed: 1, green: 0.1, blue: 0.12, alpha: 0)] as CFArray, locations: [0.2, 1])!; c.drawRadialGradient(g, startCenter: m, startRadius: 0, endCenter: m, endRadius: s * 0.1, options: []); c.setFillColor(CGColor(srgbRed: 1, green: 0.93, blue: 0.9, alpha: 1)); c.fillEllipse(in: CGRect(x: m.x - s * 0.018, y: m.y - s * 0.018, width: s * 0.036, height: s * 0.036)); save(c, a[3])
        case "dump": // for the Windows version: everyone's colours and shapes, and the list of clips, as text
            func f(_ v: [Float]) -> String { v.map { String($0) }.joined(separator: " ") }; var t = "clips\n"; for c in clips { t += "\(c.name)|\(c.frames)|\(c.seconds)|\(c.loops)|\(c.headings.map { String($0) }.joined(separator: " "))\n" }; t += "who\n"
            for g in sections { for w in g.who { let l = look(w.key), n = MemoryLayout<Coat>.stride / 4; var k = l.coat; let v = withUnsafeBytes(of: &k) { Array($0.bindMemory(to: Float.self)) }; precondition(v.count == n); t += "\(g.title)|\(w.name)|\(w.key)|\(w.voice)|\(w.kind)|\(f([l.tail.long, l.tail.root, l.tail.middle, l.tail.end, l.tail.curl, l.tail.lift]))|\(f(v))\n" } }; try! t.write(toFile: a[3], atomically: true, encoding: .utf8)
        case "poses": // every pose as numbers, to compare the two versions
            let l = look(a[4]); var d = Data(); for c in clips { for h in c.headings { for i in 0..<c.frames { let (q, x, y, w, z) = build(pose(c.name, c.loops ? Double(i) / Double(c.frames) : Double(i) / Double(c.frames - 1), h), l.coat, l.tail, heading: Float(h), px: px, samples: 3); q.v.withUnsafeBytes { d.append(contentsOf: $0) }; for n in [x, y, w, z] { withUnsafeBytes(of: Int32(n)) { d.append(contentsOf: $0) } } } } }; try! d.write(to: URL(fileURLWithPath: a[3]))
        default: everything(look(a[1]), px, a[3], only: a.count > 4 ? a[4].split(separator: ",").map { Int($0)! } : nil)
        }
    }

    static func everything(_ coat: Look, _ px: Float, _ to: String, only: [Int]? = nil) { // only: just these pictures, for films
        var jobs: [(String, Double, Double)] = []; for c in clips { for h in c.headings { for f in 0..<c.frames { jobs.append((c.name, c.loops ? Double(f) / Double(c.frames) : Double(f) / Double(c.frames - 1), h)) } } }
        precondition(jobs.count == pictures); var done = [([Int32], Data)?](repeating: nil, count: jobs.count); let lock = NSLock(), group = DispatchGroup(), gate = DispatchSemaphore(value: 6); var n = 0, told = -1
        let ids = only ?? Array(0..<jobs.count); for at in stride(from: 0, to: ids.count, by: 12) { // twelve pictures at a time
            gate.wait(); let b = queue.makeCommandBuffer()!, e = b.makeComputeCommandEncoder()!, part = Array(ids[at..<min(at + 12, ids.count)]), shots = part.map { encode(e, pose(jobs[$0].0, jobs[$0].1, jobs[$0].2), coat, jobs[$0].2, px, 3) }; e.endEncoding(); group.enter()
            b.addCompletedHandler { b in if let x = b.error { print(x); exit(1) }
                DispatchQueue.global(qos: .userInitiated).async { DispatchQueue.concurrentPerform(iterations: part.count) { i in let r = pack(shots[i], part[i]); lock.lock(); done[part[i]] = r; n += 1; let p = n * 100 / jobs.count; if p > told { told = p; print("\(p)%") }; lock.unlock() }; gate.signal(); group.leave() } }
            b.commit()
        }
        group.wait(); var index: [Int32] = [], blob = Data(); for d in done { index += [Int32(blob.count), Int32(d?.1.count ?? 0)] + (d?.0 ?? [0, 0, 0, 0]); if let d { blob.append(d.1) } }
        var head = Data(), c = UInt32(jobs.count), p = px; head.append(Data(bytes: &c, count: 4)); head.append(Data(bytes: &p, count: 4)); index.withUnsafeBytes { head.append(contentsOf: $0) }
        try! (head + blob).write(to: URL(fileURLWithPath: to), options: .atomic); print("done", jobs.count, "pictures", blob.count / 1_000_000, "MB")
    }
    /// Cut to size, at most 256 colours (the common ones exactly, every other one within a small distance), squeezed.
    static func pack(_ s: Shot, _ id: Int) -> ([Int32], Data) {
        let q = s.data.contents().assumingMemoryBound(to: UInt32.self); var x0 = s.w, x1 = -1, y0 = s.h, y1 = -1
        for y in 0..<s.h { for x in 0..<s.w where q[y * s.w + x] >> 24 > 2 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = y } }
        if x0 == 0 || y0 == 0 || x1 == s.w - 1 || y1 == s.h - 1 { print("picture \(id) touches the edge", x0, y0, s.w - 1 - x1, s.h - 1 - y1, s.w, s.h); exit(1) }
        let w = x1 - x0 + 1, h = y1 - y0 + 1; var px = [UInt32](repeating: 0, count: w * h); for y in 0..<h { for x in 0..<w { px[y * w + x] = q[(y + y0) * s.w + x + x0] } }
        var seen: [UInt32: Int] = [:]; for c in px { seen[c, default: 0] += 1 }; let order = seen.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.map(\.key)
        let lanes = order.map { SIMD4<Int32>(Int32($0 & 255), Int32($0 >> 8 & 255), Int32($0 >> 16 & 255), Int32($0 >> 24)) }; var pal: [SIMD4<Int32>] = [], back = [UInt32: UInt8](minimumCapacity: order.count), names: [UInt32] = [], limit: Int32 = order.count <= 256 ? 0 : 90
        while true {
            pal = []; names = []; back.removeAll(keepingCapacity: true); var fits = true
            for (i, c) in lanes.enumerated() { var best = Int32.max, at = 0; for (k, p) in pal.enumerated() { let d = p &- c, e = (d &* d).wrappedSum(); if e < best { best = e; at = k; if e <= limit / 3 { break } } }
                if best > limit || pal.isEmpty { if pal.count == 256 { fits = false; break }; at = pal.count; pal.append(c); names.append(order[i]) }; back[order[i]] = UInt8(at) }
            if fits { break }; limit = limit * 3 / 2 + 1
        }
        var out = Data(count: 1024 + px.count); out.withUnsafeMutableBytes { o in for (k, c) in names.enumerated() { o.storeBytes(of: c, toByteOffset: k * 4, as: UInt32.self) }; var l = px[0], b = back[l]!; for i in 0..<px.count { if px[i] != l { l = px[i]; b = back[l]! }; o[1024 + i] = b } }
        return ([Int32(s.left + x0), Int32(s.top + y0), Int32(w), Int32(h)], try! (out as NSData).compressed(using: .lz4) as Data)
    }
}
