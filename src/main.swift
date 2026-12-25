// Cat Cursor: draws the cat over every screen at the pointer and hides the arrow. Needs no permissions and no network.
// Mind.swift says where the cat is and what it does; its pictures were drawn beforehand by the painter (painter.swift, cat.metal).
import AppKit
import AudioToolbox
import AVFAudio
import Carbon.HIToolbox
import Compression
import CoreAudio
import IOSurface
import ServiceManagement

// ---- WindowServer calls that have no public header
private let lib = dlopen(nil, RTLD_NOW)
private func fn<T>(_ name: String, _ type: T.Type) -> T? { dlsym(lib, name).map { unsafeBitCast($0, to: T.self) } }
private let cgsConnection = fn("CGSMainConnectionID", (@convention(c) () -> Int32).self)
private let cgsSetProperty = fn("CGSSetConnectionProperty", (@convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32).self)
private let cgsVisible = fn("CGCursorIsVisible", (@convention(c) () -> Int32).self)
private let cgsSeed = fn("CGSCurrentCursorSeed", (@convention(c) () -> Int32).self)

/// Hides and shows the system pointer; every hide is paid back by a show. macOS also restores it if the app dies.
final class Arrow {
    private var count = 0
    private func allow() { if let c = cgsConnection?() { _ = cgsSetProperty?(c, c, "SetsCursorInBackground" as CFString, kCFBooleanTrue) } }   // AppKit drops it while launching, so ask every time
    var hidden: Bool { count > 0 }
    func hide() {
        if CommandLine.arguments.contains("--drive") { return }
        if count > 0 && (cgsVisible?() ?? 0) == 0 { return }
        if count > 8 { show() }                                  // something keeps showing it: start again
        allow(); CGDisplayHideCursor(CGMainDisplayID()); count += 1
    }
    func show() { while count > 0 { CGDisplayShowCursor(CGMainDisplayID()); count -= 1 } }
}

/// The pre-drawn pictures of one coat. The file stays on disk (256 colours a picture); one at a time is unpacked into memory the screen reads directly.
final class Sprites {
    let file: NSData, count: Int, px: Double, index: UnsafePointer<Int32>, blobs: UnsafePointer<UInt8>, w: Int, h: Int
    private var pool: [(IOSurface, Int)] = [], at = 0
    private let raw: UnsafeMutablePointer<UInt8>, scratch: UnsafeMutableRawPointer
    init?(_ url: URL) {
        guard let f = try? NSData(contentsOf: url, options: .alwaysMapped), f.length > 1000 else { return nil }; file = f; let b = f.bytes
        count = Int(b.load(as: UInt32.self)); px = (Double(b.load(fromByteOffset: 4, as: Float32.self)) * 100).rounded() / 100; index = (b + 8).assumingMemoryBound(to: Int32.self); blobs = (b + 8 + count * 24).assumingMemoryBound(to: UInt8.self)
        var mw = 0, mh = 0; for i in 0..<count { mw = max(mw, Int(index[i * 6 + 4])); mh = max(mh, Int(index[i * 6 + 5])) }
        w = mw + 2; h = mh + 2; raw = .allocate(capacity: 1024 + mw * mh); scratch = .allocate(byteCount: compression_decode_scratch_buffer_size(COMPRESSION_LZ4), alignment: 16)
        let rgb = CGColorSpace(name: CGColorSpace.sRGB)!.copyPropertyList()!
        for _ in 0..<3 { let s = IOSurface(properties: [.width: w, .height: h, .bytesPerElement: 4, .pixelFormat: kCVPixelFormatType_32BGRA])!; IOSurfaceSetValue(s, kIOSurfaceColorSpace, rgb); pool.append((s, 0)) }
    }
    deinit { raw.deallocate(); scratch.deallocate() }
    /// Picture n: the surface, its size and where it sits from the cat's floor point, all in drawn pixels.
    func draw(_ n: Int) -> (IOSurface, x: Double, y: Double, w: Double, h: Double) {
        let e = index + n * 6, w = Int(e[4]), h = Int(e[5]), z = 1024 + w * h
        for _ in 0..<2 { at = (at + 1) % 3; if !pool[at].0.isInUse { break } }                     // one the screen is done with
        let s = pool[at].0; s.lock(options: [], seed: nil); let row = s.bytesPerRow, to = s.baseAddress
        if compression_decode_buffer(raw, z, blobs + Int(e[0]), Int(e[1]), scratch, COMPRESSION_LZ4) != z { memset(raw, 0, z) }
        memset(to, 0, row * max(pool[at].1, h + 2)); pool[at].1 = h + 2
        raw.withMemoryRebound(to: UInt32.self, capacity: 256) { pal in for y in 0..<h { let d = (to + (y + 1) * row + 4).assumingMemoryBound(to: UInt32.self), q = raw + 1024 + y * w; for x in 0..<w { d[x] = pal[Int(q[x])] } } }
        s.unlock(options: [], seed: nil)
        return (s, Double(e[2]), Double(e[3]), Double(w), Double(h))
    }
}

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let store = UserDefaults.standard, arrow = Arrow()
    var window: NSWindow!, item: NSStatusItem!, timer: Timer?, hotKey: EventHotKeyRef?
    var ready = false, away = false, faded = false, plain = true, seed: Int32 = -1
    var current: NSScreen?, area = CGRect.zero, last = CGPoint(x: -1e6, y: -1e6), lastMove = 0.0
    var down: CGPoint?, dragging = false, volume: Float = -1, muted = false, device = AudioObjectID(0)
    let dot = CALayer(), body = CALayer(), sounds = Voice()         // the laser moves straight with the mouse event, so it never trails
    var link: CADisplayLink!, ears: Any?, wheel: Any?, clicked: [UInt32] = [], scrolled: UInt32 = 0, rolled = 0.0, menuOpen = false, looked = 0.0, frame = CGRect.zero, offset = CGPoint.zero, floor = CGPoint.zero, from = CGPoint.zero, steps = 0
    let cat = Mind(); var sprites: Sprites?, picture = -1, painter: Process?, wanted = "", humming = ""
    var clock: Timer!, stepped = 0.0
    var wantDot = true, wantReal = true, wantTyping = true, wantSound = false, scale = 0.7, voice = 1.0, kind = "meow", period = 1.0 / 60, beat = 1.0 / 60
    let sizes: [(String, Double)] = [("Small", 0.45), ("Medium", 0.7), ("Large", 1.16)]
    let modes = [("Smooth (full performance)", "smooth"), ("Light (least power)", "light")]
    let tricks = [("Speak", "meow"), ("Purr", "purr"), ("Dance", "dance"), ("Roll over", "roll"), ("Stretch", "stretch"), ("Wash", "wash"), ("Pounce", "pounce"), ("Chase its tail", "chase"), ("Sleep", "sleep")]
    var unit: Double { scale * 1.35 }                                // points per unit of the cat's body

    var on: Bool { store.bool(forKey: "on") }
    var live: Bool { on && !away && ready && sprites != nil }
    var uptime: Double { ProcessInfo.processInfo.systemUptime }

    func applicationDidFinishLaunching(_ n: Notification) {
        store.register(defaults: ["on": true, "coat": "black", "scale": 0.7, "sound": false, "real": true, "typing": true, "laser": true, "mode": "smooth"])
        settings(); makeMenu(); makeWindow(); watchSystem(); watchVolume(); makeHotKey()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.check() }
        timer?.tolerance = 0.08; RunLoop.main.add(timer!, forMode: .common)
    }
    func settings() { wantDot = store.bool(forKey: "laser"); wantReal = store.bool(forKey: "real"); wantTyping = store.bool(forKey: "typing"); wantSound = store.bool(forKey: "sound"); scale = store.double(forKey: "scale"); let w = everyone.first { $0.key == store.string(forKey: "coat") } ?? everyone[0]; voice = w.voice; kind = w.kind; cat.size = unit; let light = store.string(forKey: "mode") == "light"; beat = light ? 1.0 / 30 : 1.0 / 60; period = light ? 1.0 / 15 : 1.0 / 60
        link?.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: light ? 30 : 60, preferred: light ? 30 : 60)
    }
    func applicationWillTerminate(_ n: Notification) { arrow.show(); painter?.terminate() }

    // ---- the see-through window
    func makeWindow() {
        window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.isOpaque = false; window.backgroundColor = .clear; window.hasShadow = false; window.ignoresMouseEvents = true; window.isReleasedWhenClosed = false
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.cursorWindow)) - 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        let v = NSView(); v.layer = CALayer(); v.wantsLayer = true; window.contentView = v                   // layers only: no window-sized picture is ever kept in memory
        for l in [body, dot] { l.actions = Dictionary(uniqueKeysWithValues: ["position", "bounds", "contents", "contentsRect", "hidden", "onOrderIn", "onOrderOut"].map { ($0, NSNull()) }); l.isHidden = true; v.layer!.addSublayer(l) }
        body.anchorPoint = CGPoint(x: 0, y: 1)
        dot.contents = App.laser(); dot.contentsScale = 3; dot.bounds = CGRect(x: 0, y: 0, width: 26, height: 26)
        dress(); start(); layoutScreens(); window.orderFrontRegardless(); ready = true; apply()
    }
    /// The chosen cat's pictures. They are drawn once, when a cat is first chosen (3 to 20 seconds), and kept in ~/Library/Caches.
    let tool = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/painter")
    lazy var closet: URL = {
        let page = ((try? Data(contentsOf: tool)) ?? Data()) + ((try? Data(contentsOf: Bundle.main.url(forResource: "cat", withExtension: "metal")!)) ?? Data()), key = String(page.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }, radix: 36)
        let all = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent((Bundle.main.bundleIdentifier ?? "catcursor") + "/cats"), u = all.appendingPathComponent(key)
        for old in (try? FileManager.default.contentsOfDirectory(at: all, includingPropertiesForKeys: nil)) ?? [] where old.lastPathComponent != key { try? FileManager.default.removeItem(at: old) }     // pictures of an earlier version
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u
    }()
    func dress() {
        let coat = store.string(forKey: "coat")!, px = String(format: "%.3f", unit * 2); wanted = "\(coat)-\(px)"; let name = wanted, file = closet.appendingPathComponent(name + ".cat")
        painter?.terminationHandler = nil; painter?.terminate(); painter = nil; progress("")
        if let s = Sprites(file) { guard s.count == pictures else { try? FileManager.default.removeItem(at: file); return }; let first = sprites == nil; sprites = s; picture = -1; if first, ready { apply() }; wake(); return }
        let p = Process(), pipe = Pipe(); p.executableURL = tool; p.arguments = [coat, px, file.path]; p.standardOutput = pipe
        pipe.fileHandleForReading.readabilityHandler = { [weak self] h in let t = String(decoding: h.availableData, as: UTF8.self); if t.isEmpty { h.readabilityHandler = nil }; if let l = t.split(separator: "\n").last, l.hasSuffix("%") { DispatchQueue.main.async { if self?.wanted == name, self?.painter != nil { self?.progress(String(l)) } } } }
        p.terminationHandler = { [weak self] q in DispatchQueue.main.async {
            guard let self, self.wanted == name else { return }; self.painter = nil; self.progress("")
            if q.terminationStatus == 0, FileManager.default.fileExists(atPath: file.path) { self.dress() } else { NSLog("cat cursor: could not draw %@", name); self.item.button?.toolTip = "Cat Cursor could not draw this cat. Choose another one." }
        } }
        painter = p; progress("0%"); try? p.run()
    }
    func progress(_ t: String) { item.length = t.isEmpty ? NSStatusItem.squareLength : NSStatusItem.variableLength; item.button?.title = t; item.button?.imagePosition = t.isEmpty ? .imageOnly : .imageLeading; item.button?.toolTip = t.isEmpty ? "Cat Cursor" : "Drawing the new cat. This happens once per cat and size." }

    // ---- the cat's behaviour: Mind.swift
    func start() {
        area = NSScreen.screens.map(\.frame).reduce(CGRect.null) { $0.union($1) }; let p = point(NSEvent.mouseLocation); cat.wake(at: p.x, p.y, uptime)
        cat.voice = { [weak self] n in guard let self, self.wantSound else { return }; self.sounds.play(n, kind: self.kind, pitch: self.voice, now: self.uptime) }
        cat.hum = { [weak self] n in guard let self else { return }; self.humming = n; if self.wantSound { self.sounds.hum(n, pitch: self.voice) } }
        clock = Timer(fire: .distantFuture, interval: 1e8, repeats: true) { [weak self] _ in self?.step() }; clock.tolerance = 0.003; RunLoop.main.add(clock, forMode: .common)
        link = window.contentView!.displayLink(target: self, selector: #selector(tick)); link.isPaused = true; settings(); link.add(to: .main, forMode: .common)
    }
    // Busy: once per screen refresh, read where the pointer is and whether a button went down; the cat steps every time (smooth, 60 a second) or every second time (light, 30 a second).
    // Calm: a slow timer, and listening for the mouse event that ends it. Listening all the time would cost more than the cat itself.
    var busy: Bool { link != nil && !link.isPaused }
    func wake() {
        guard link != nil, live, !faded, !busy else { return }
        link.isPaused = false; clock.fireDate = .distantFuture; clicked = presses(); scrolled = count(.scrollWheel); DispatchQueue.main.async { if self.busy { self.deaf() } }
    }
    func calm(_ next: Double) {
        link.isPaused = true; clock.fireDate = next > 0 ? Date(timeIntervalSinceNow: next) : .distantFuture
        if ears == nil { deaf(); ears = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged, .leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseUp, .scrollWheel]) { [weak self] e in self?.heard(e) } }
    }
    func deaf() { for m in [ears, wheel] { if let m { NSEvent.removeMonitor(m) } }; ears = nil; wheel = nil }
    func count(_ t: CGEventType) -> UInt32 { CGEventSource.counterForEventType(.combinedSessionState, eventType: t) }
    func presses() -> [UInt32] { [count(.leftMouseDown), count(.rightMouseDown), count(.otherMouseDown)] }
    @objc func tick() {
        let l = spot; moved(l, uptime); let c = presses()
        if c != clicked { for i in 0..<3 where c[i] != clicked[i] { press(i, l) }; clicked = c }
        if down != nil, !CGEventSource.buttonState(.combinedSessionState, button: .left) { release() }
        let w = count(.scrollWheel); if w != scrolled { scrolled = w; rolled = uptime; if wheel == nil { wheel = NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel) { [weak self] e in self?.scroll(e) } } } else if let m = wheel, uptime - rolled > 1 { NSEvent.removeMonitor(m); wheel = nil }
        let t = uptime - stepped; if t > period - 0.007 { step() } else { put(min(1, (t + beat) / period)) }      // light: 15 pictures a second, moved 30 times a second
    }
    /// Where the pointer is. With --drive (tests): a made-up path, always the same, and the real pointer is left alone.
    let driven = CommandLine.arguments.contains("--drive"), born = ProcessInfo.processInfo.systemUptime
    var spot: CGPoint {
        if !driven { return NSEvent.mouseLocation }
        if CommandLine.arguments.contains("--still") { return CGPoint(x: frame.midX, y: frame.midY) }
        let t = uptime - born, n = Darwin.floor(t / 1.1), u = min(1, (t / 1.1 - n) * 1.35), e = u * u * (3 - 2 * u), at = { (k: Double) in CGPoint(x: self.frame.minX + self.frame.width * (0.5 + 0.38 * sin(k * 2.4)), y: self.frame.minY + self.frame.height * (0.5 + 0.34 * cos(k * 1.7))) }
        let a = at(n), b = at(n + 1); return CGPoint(x: a.x + (b.x - a.x) * e, y: a.y + (b.y - a.y) * e)
    }
    func step() {
        guard live, !faded else { calm(-1); return }
        let now = uptime; stepped = now; steps += 1; let r = cat.step(now)
        show(cat.picture, CGPoint(x: cat.x, y: cat.y), glide: r.moving); shape()
        if menuOpen || r.next == 0 { wake() } else { calm(r.next) }
    }
    func show(_ n: Int, _ p: CGPoint, glide: Bool) {
        guard let sprites else { return }; let k = unit / sprites.px
        if n != picture {
            picture = n; let (s, sx, sy, w, h) = sprites.draw(n), W = Double(sprites.w), H = Double(sprites.h); offset = CGPoint(x: sx * k, y: sy * k)
            body.contents = s; body.contentsRect = CGRect(x: 1 / W, y: 1 - (1 + h) / H, width: w / W, height: h / H); body.bounds = CGRect(x: 0, y: 0, width: w * k, height: h * k)
        }
        let far = hypot(p.x - floor.x, p.y - floor.y) > 200; from = far ? p : floor; floor = p; put(glide ? min(1, beat / period) : 1)
        if body.isHidden { body.isHidden = false }
    }
    func put(_ f: Double) { // how far along from the last place to the new one
        let o = origin(), d = window.backingScaleFactor, x = from.x + (floor.x - from.x) * f, y = from.y + (floor.y - from.y) * f
        let q = CGPoint(x: ((x - o.x + offset.x) * d).rounded() / d, y: frame.height - ((y - o.y + offset.y) * d).rounded() / d); if q != body.position { body.position = q }
    }

    // ---- coordinates: one space over all screens, from the top left corner, never negative
    func layoutScreens() { area = NSScreen.screens.map(\.frame).reduce(CGRect.null) { $0.union($1) }; current = nil; place(NSEvent.mouseLocation) }
    func point(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x - area.minX, y: area.maxY - p.y) }
    func origin() -> CGPoint { CGPoint(x: frame.minX - area.minX, y: area.maxY - frame.maxY) }
    func place(_ p: CGPoint) {
        if current != nil, NSMouseInRect(p, frame, false) { return }
        guard let s = NSScreen.screens.first(where: { NSMouseInRect(p, $0.frame, false) }) ?? current ?? NSScreen.main, s != current else { return }
        current = s; frame = s.frame; window.setFrame(frame, display: true); cat.bounds = (area.width, area.height); wake()
    }

    // ---- input: none of this needs a permission
    func heard(_ e: NSEvent) { // the first event after a rest; the next ones are read in tick()
        guard live, !busy, !driven else { return }
        switch e.type {
        case .leftMouseDown, .rightMouseDown, .otherMouseDown: press(e.type == .leftMouseDown ? 0 : e.type == .rightMouseDown ? 1 : 2, NSEvent.mouseLocation)
        case .leftMouseUp: release()
        case .scrollWheel: scroll(e)
        default: moved(NSEvent.mouseLocation, e.timestamp)
        }
    }
    func press(_ button: Int, _ l: CGPoint) {
        unfade(); lastMove = uptime; let left = button == 0 && !CGEventSource.flagsState(.combinedSessionState).contains(.maskControl), p = point(l)
        if left { down = l }
        cat.dot(p.x, p.y, uptime); cat.press(left ? 0 : button == 2 ? 2 : 1, uptime); wake()
    }
    func release() { down = nil; if dragging { dragging = false; cat.drop(uptime); wake() } }
    func scroll(_ e: NSEvent) { if e.scrollingDeltaX != 0 || e.scrollingDeltaY != 0 { unfade(); cat.scroll(uptime); wake() } }
    func moved(_ l: CGPoint, _ t: Double) {
        guard live, l != last else { return }
        if let d = down, !dragging, hypot(l.x - d.x, l.y - d.y) > 12 { dragging = true; cat.grab() }
        last = l; lastMove = uptime; unfade(); place(l); aim()
        let p = point(l); cat.dot(p.x, p.y, t); wake()
    }

    // ---- the laser dot
    func aim() {
        let show = live && !faded && wantDot && (plain || !wantReal)    // the text and resize pointers show the spot themselves
        dot.position = CGPoint(x: last.x - frame.minX, y: last.y - frame.minY); if dot.isHidden == show { dot.isHidden = !show }
    }
    static func laser() -> CGImage { // soft red glow, red core, white-hot middle: reads on white, black and red
        let n = 78, c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let m = CGPoint(x: 39, y: 39), k = { (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) in CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
        let glow = CGGradient(colorsSpace: nil, colors: [k(1, 0.05, 0.1, 0.75), k(1, 0.05, 0.1, 0.28), k(1, 0.05, 0.1, 0)] as CFArray, locations: [0.25, 0.5, 1])!
        c.drawRadialGradient(glow, startCenter: m, startRadius: 0, endCenter: m, endRadius: 38, options: [])
        c.setFillColor(k(0.96, 0.02, 0.08, 1)); c.fillEllipse(in: CGRect(x: 27.5, y: 27.5, width: 23, height: 23))
        c.setFillColor(k(1, 0.93, 0.9, 1)); c.fillEllipse(in: CGRect(x: 34, y: 34, width: 10, height: 10))
        return c.makeImage()!
    }

    // ---- text, resize and crosshair pointers carry meaning: let the real one show next to the paw
    func shape() {
        let s = cgsSeed?() ?? seed &+ 1; if s == seed { return }; seed = s
        let was = plain
        if let c = NSCursor.currentSystem { plain = [NSCursor.arrow, .pointingHand].contains { $0.image.size == c.image.size && $0.hotSpot == c.hotSpot } } else { plain = true }
        if plain != was { pointer() }
    }
    func pointer() { if live && (plain || !wantReal) { arrow.hide() } else if !(live && faded) { arrow.show() }; aim() }

    // ---- four times a second
    func check() {
        sounds.tidy(); alarm(live ? 15 : 0); guard on, !away else { return }                 // stuck for 15 seconds: the alarm ends the app and macOS brings the arrow back
        guard live else { return }
        moved(spot, uptime)                                                  // menus and the like can swallow events
        shape(); pointer(); if busy, uptime - stepped > 0.5 { step() }        // the screen refresh stopped calling
        let rest = CommandLine.arguments.contains("--still") ? 0 : uptime - lastMove
        if !faded, rest > 0.4, wantTyping, CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) < min(rest, 1) { fade() }
        if !faded, rest > 3, looked < lastMove || uptime - looked > 5 { looked = uptime; if fullScreen() { fade() } }
    }
    func fade() { faded = true; calm(-1); body.isHidden = true; sounds.hush(); arrow.hide(); aim() }
    func unfade() { if faded { faded = false; seed = -1; pointer(); wake() } }
    func fullScreen() -> Bool { // a film, a game or slides in front
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier, let s = current, let main = NSScreen.screens.first,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return false }
        // on a screen with a notch the window stops below it, and macOS lays a strip of the same app over the menu bar
        let notch = s.safeAreaInsets.top + 6, f = CGRect(x: s.frame.minX, y: main.frame.maxY - s.frame.maxY, width: s.frame.width, height: s.frame.height)
        var body = false, strip = false
        for w in list where w[kCGWindowOwnerPID as String] as? pid_t == pid {
            guard let d = w[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: d), r.minX <= f.minX, r.maxX >= f.maxX else { continue }
            if r.contains(f) { return true }
            if r.maxY >= f.maxY, r.minY <= f.minY + notch { body = true }
            if r.minY <= f.minY, w[kCGWindowLayer as String] as? Int ?? 0 > Int(CGWindowLevelForKey(.mainMenuWindow)) { strip = true }
        }
        return body && strip
    }

    // ---- on, off, lock screen, displays
    func apply() {
        if on && !away { window.orderFrontRegardless(); faded = false; last = CGPoint(x: -1e6, y: -1e6); seed = -1; lastMove = uptime; if ready { moved(spot, uptime); plain = true; shape(); pointer(); wake() } }
        else { arrow.show(); body.isHidden = true; sounds.hush(); aim(); if link != nil { calm(-1) }; window.orderOut(nil) }
        item.button?.appearsDisabled = !on
    }
    func watchSystem() {
        let c = NSWorkspace.shared.notificationCenter, d = DistributedNotificationCenter.default()
        for n in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.willSleepNotification] { c.addObserver(self, selector: #selector(leave), name: n, object: nil) }
        for n in [NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification, NSWorkspace.didWakeNotification] { c.addObserver(self, selector: #selector(back), name: n, object: nil) }
        d.addObserver(self, selector: #selector(leave), name: .init("com.apple.screenIsLocked"), object: nil); d.addObserver(self, selector: #selector(back), name: .init("com.apple.screenIsUnlocked"), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(screens), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }
    @objc func leave() { away = true; apply() }
    @objc func back() {
        let s = CGSessionCopyCurrentDictionary() as? [String: Any]
        if s?["CGSSessionScreenIsLocked"] as? Bool == true { return }         // awake, but still at the password
        away = false; layoutScreens(); apply()
    }
    @objc func screens() { layoutScreens() }

    // ---- volume: louder = MEOW!, quieter = meow
    func address(_ s: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress { .init(mSelector: s, mScope: scope, mElement: kAudioObjectPropertyElementMain) }
    lazy var heard: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.volumeChanged() }
    func watchVolume() {
        var a = address(kAudioHardwarePropertyDefaultOutputDevice)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &a, .main) { [weak self] _, _ in self?.follow() }
        follow()
    }
    func follow() {
        var v = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyScopeOutput), m = address(kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput)
        if device != 0 { AudioObjectRemovePropertyListenerBlock(device, &v, .main, heard); AudioObjectRemovePropertyListenerBlock(device, &m, .main, heard) }
        var a = address(kAudioHardwarePropertyDefaultOutputDevice), n = UInt32(MemoryLayout<AudioObjectID>.size)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &n, &device)
        (volume, muted) = readVolume()
        AudioObjectAddPropertyListenerBlock(device, &v, .main, heard); AudioObjectAddPropertyListenerBlock(device, &m, .main, heard)
    }
    func readVolume() -> (Float, Bool) {
        var a = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyScopeOutput), v: Float32 = -1, n = UInt32(4); AudioObjectGetPropertyData(device, &a, 0, nil, &n, &v)
        var b = address(kAudioDevicePropertyMute, kAudioDevicePropertyScopeOutput), q: UInt32 = 0, k = UInt32(4); AudioObjectGetPropertyData(device, &b, 0, nil, &k, &q)
        return (v, q != 0)
    }
    func volumeChanged() {
        let (v, q) = readVolume(); if abs(v - volume) < 0.001 && q == muted { return }
        let loud = q == muted ? v > volume : !q; volume = v; muted = q
        if live { unfade(); cat.call(loud); wake() }
    }

    // ---- menu
    func makeMenu() {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let i = NSImage(contentsOf: Bundle.main.url(forResource: "menu", withExtension: "svg")!); i?.size = NSSize(width: 18, height: 18); i?.isTemplate = true
        item.button?.image = i; item.button?.toolTip = "Cat Cursor"
        let m = NSMenu(); m.delegate = self; item.menu = m
    }
    lazy var portraits = NSImage(contentsOf: Bundle.main.url(forResource: "menu-cats", withExtension: "png")!)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
    func portrait(_ i: Int) -> NSImage? { guard let p = portraits else { return nil }; let h = p.height / everyone.count; return p.cropping(to: CGRect(x: 0, y: i * h, width: p.width, height: h)).map { NSImage(cgImage: $0, size: NSSize(width: Double(p.width) / 2, height: Double(h) / 2)) } }
    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems()
        func add(_ to: NSMenu, _ t: String, _ a: Selector?, on: Bool = false, value: Any? = nil) -> NSMenuItem { let i = NSMenuItem(title: t, action: a, keyEquivalent: ""); i.target = self; i.state = on ? .on : .off; i.representedObject = value; to.addItem(i); return i }
        let main = add(m, "Cat cursor", #selector(toggleOn), on: on); main.keyEquivalent = "c"; main.keyEquivalentModifierMask = [.control, .option, .command]
        m.addItem(.separator())
        var i = 0; for g in sections { let sub = NSMenu(); var here = false; for w in g.who { let on = store.string(forKey: "coat") == w.key; let e = add(sub, w.name, #selector(setCoat), on: on, value: w.key); e.image = portrait(i); i += 1; here = here || on }; add(m, g.title, nil, on: here).submenu = sub }
        m.addItem(.separator())
        for (t, v) in sizes { _ = add(m, t, #selector(setSize), on: store.double(forKey: "scale") == v, value: v) }
        m.addItem(.separator())
        for (t, v) in modes { _ = add(m, t, #selector(setMode), on: store.string(forKey: "mode") == v, value: v) }
        m.addItem(.separator())
        _ = add(m, "Laser dot", #selector(flip), on: store.bool(forKey: "laser"), value: "laser")
        _ = add(m, "Sound", #selector(flip), on: store.bool(forKey: "sound"), value: "sound")
        _ = add(m, "Show text and resize pointers", #selector(flip), on: store.bool(forKey: "real"), value: "real")
        _ = add(m, "Hide while typing", #selector(flip), on: store.bool(forKey: "typing"), value: "typing")
        let sub = NSMenu(); for (t, n) in tricks { _ = add(sub, t, #selector(trick), value: n) }
        add(m, "Tricks", nil).submenu = sub
        m.addItem(.separator())
        _ = add(m, "Open at login", #selector(login), on: SMAppService.mainApp.status == .enabled)
        let q = NSMenuItem(title: "Quit Cat Cursor", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"); m.addItem(q)
    }
    // our own open menu swallows mouse events: stay busy meanwhile
    func menuWillOpen(_ m: NSMenu) { menuOpen = true; wake() }
    func menuDidClose(_ m: NSMenu) { menuOpen = false }
    @objc func toggleOn() { store.set(!on, forKey: "on"); apply() }
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows f: Bool) -> Bool { toggleOn(); return false }      // a click on the Dock icon while running: cat on or off
    @objc func setCoat(_ i: NSMenuItem) { store.set(i.representedObject as! String, forKey: "coat"); settings(); dress() }
    @objc func setMode(_ i: NSMenuItem) { store.set(i.representedObject as! String, forKey: "mode"); settings(); wake() }
    @objc func setSize(_ i: NSMenuItem) { let v = i.representedObject as! Double; store.set(v, forKey: "scale"); settings(); dress(); wake() }
    @objc func flip(_ i: NSMenuItem) { let k = i.representedObject as! String; store.set(!store.bool(forKey: k), forKey: k); settings(); if !wantSound { sounds.hush() } else { sounds.hum(humming, pitch: voice) }; pointer() }
    @objc func trick(_ i: NSMenuItem) { cat.play(i.representedObject as! String); wake() }
    @objc func login() {
        do { if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() } }
        catch { let a = NSAlert(error: error); NSApp.activate(); a.runModal() }
    }
    func makeHotKey() { // control + option + command + C, everywhere
        var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, me in Unmanaged<App>.fromOpaque(me!).takeUnretainedValue().toggleOn(); return noErr }, 1, &kind, Unmanaged.passUnretained(self).toOpaque(), nil)
        RegisterEventHotKey(UInt32(kVK_ANSI_C), UInt32(controlKey | optionKey | cmdKey), EventHotKeyID(signature: 0x43415443, id: 1), GetApplicationEventTarget(), 0, &hotKey)
    }
}

// Started with --debug: `kill -USR1 <pid>` writes the state and a picture of the overlay to /tmp/cat-cursor-debug
extension App {
    func dump() {
        let dir = "/tmp/cat-cursor-debug"; try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let head = "dot \(dot.isHidden ? "hidden" : "\(dot.position)") on \(on) away \(away) faded \(faded) plain \(plain) arrowHidden \(arrow.hidden) systemVisible \(cgsVisible?() ?? -1) icon \(item.button?.window?.frame ?? .zero) idle \(uptime - lastMove) pointer \(point(NSEvent.mouseLocation))"
        try? "\(head)\ncat \(cat.state) picture \(picture) steps \(steps) at \(cat.x) \(cat.y) body \(body.frame)\n".write(toFile: dir + "/state.txt", atomically: true, encoding: .utf8)
        // what the screen really shows of our own window (needs no permission)
        typealias Shot = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        if let f = fn("CGWindowListCreateImage", Shot.self), let i = f(.null, 8, UInt32(window.windowNumber), 1)?.takeRetainedValue() { try? NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: dir + "/overlay.png")) }
    }
}

// `kill -USR2 <pid>`: every trick in turn, silently, with a strip of pictures of what the screen shows
extension App {
    func reel() {
        typealias Shot = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?; guard let f = fn("CGWindowListCreateImage", Shot.self) else { return }
        let dir = "/tmp/cat-cursor-debug", n = 9; try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true); var i = 0, log = ""; sounds.level = 0; wantSound = true
        let c = CGContext(data: nil, width: n * 320, height: tricks.count * 320, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!; c.setFillColor(CGColor(gray: 0.93, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: 9999, height: 9999))
        Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [self] t in
            let row = i / n, k = i % n; if row == tricks.count { t.invalidate(); sounds.hush(); sounds.level = 0.7; settings(); try? NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: dir + "/reel.png")); try? log.write(toFile: dir + "/reel.txt", atomically: true, encoding: .utf8); return }
            if k == 0 { cat.play(tricks[row].1); wake(); log += "\n\(tricks[row].1):" }
            log += " \(cat.name)/\(picture)" + (sounds.live.isEmpty ? "" : "[" + sounds.live.map { "\($0.key) \($0.value.isPlaying)" }.joined(separator: ",") + "]")
            if k > 0, let g = f(.null, 8, UInt32(window.windowNumber), 1)?.takeRetainedValue(), let q = g.cropping(to: CGRect(x: body.frame.midX * 2 - 160, y: (frame.height - body.frame.midY) * 2 - 160, width: 320, height: 320)) { c.draw(q, in: CGRect(x: k * 320, y: (tricks.count - 1 - row) * 320, width: 320, height: 320)) }
            i += 1
        }
    }
}

if let id = Bundle.main.bundleIdentifier, NSRunningApplication.runningApplications(withBundleIdentifier: id).count > 1 { exit(0) }
let app = NSApplication.shared, me = App()
app.delegate = me; app.setActivationPolicy(.accessory)
signal(SIGTERM, SIG_IGN); let term = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main); term.setEventHandler { app.terminate(nil) }; term.resume()
signal(SIGUSR1, SIG_IGN); let dumps = DispatchSource.makeSignalSource(signal: SIGUSR1, queue: .main); dumps.setEventHandler { if CommandLine.arguments.contains("--debug") { me.dump() } }; dumps.resume()
signal(SIGUSR2, SIG_IGN); let reels = DispatchSource.makeSignalSource(signal: SIGUSR2, queue: .main); reels.setEventHandler { if CommandLine.arguments.contains("--debug") { me.reel() } }; reels.resume()
app.run()
