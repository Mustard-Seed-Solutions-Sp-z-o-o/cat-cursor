// The cats' colours and markings: the same layout as `Coat` in cat.metal.
import simd
struct Coat {
    var fur, light, dark, white, ear, nose, eyeL, eyeR, ink, patchA, patchB: V4
    var marks = V4(0, 0, 0, 0)          // stripes, spots, patches, points
    var whites = V4(0, 0, 0, 0)         // muzzle, blaze, bib, paws
    var face = V4(0, 0, 0, 0)           // mask, crown, two halves, cheeks
    var ends = V4(0, 0, 0, 0)           // tail rings, tail tip (negative: white), fluff, tail fluff
    var more = V4(0, 0, 0, 0)           // belly (negative: dark), back shade, dark ears, seed
    var ears = V4(1, 1, 0, 0)           // length, width, round, bend
    var set = V4(13, 10.4, 0.42, 1)     // ear root x, y, lean, inside showing
    var snout = V4(0, 1, 0, 0)          // forward, width, drop, nose (0 painted, 1 button, 2 pig, 3 koala)
    var skull = V4(1, 1, 1, 1)          // width, height, depth, cheeks
    var traits = V4(1, 1, 1, 0)         // eye size, eye gap, whiskers, mouth (0 cat, 1 grin, 2 front teeth, 3 plain smile)
    var marks2 = V4(0, 0, 0, 0)         // eye patches, brow spots, heart face, dark legs
    var marks3 = V4(0, 0, 0, 0)         // shoulder band, boots, horns, spikes
    var gear = V4(0, 0, 0, 0)           // scarf, headband, waistcoat, hat
    var gearA = V4(0, 0, 0, 0), gearB = V4(0, 0, 0, 0)      // their colours; gearA.w: tails side by side, gearB.w: raccoon mask
    init(_ fur: UInt32, light: UInt32, dark: UInt32, eye: UInt32, eye2: UInt32? = nil, nose: UInt32 = 0xE8848A, ear: UInt32 = 0xF2AFA6, white: UInt32 = 0xFFFBF3, ink: UInt32 = 0x1E1512, a: UInt32 = 0, b: UInt32 = 0, paleWhiskers: Bool = false) {
        func c(_ h: UInt32) -> V4 { V4(Float(h >> 16 & 255), Float(h >> 8 & 255), Float(h & 255), 0) / 255 }
        self.fur = c(fur); self.light = c(light); self.dark = c(dark); self.white = c(white); self.ear = c(ear); self.nose = c(nose); eyeL = c(eye); eyeR = c(eye2 ?? eye); self.ink = c(ink); patchA = c(a); patchB = c(b); eyeL.w = paleWhiskers ? 1 : 0
    }
    func with(_ f: (inout Coat) -> Void) -> Coat { var c = self; f(&c); return c }
}
let wardrobe: [String: Coat] = [
    "black": Coat(0x2B2A30, light: 0x3C3B44, dark: 0x17161B, eye: 0xF2C230, nose: 0x6B5358, ear: 0x7A5F66, ink: 0x08080A, paleWhiskers: true).with { $0.face.w = 0.5; $0.ends = V4(0, 0, 0.5, 0.8); $0.more = V4(0, 0.5, 0, 1) },
    "orange": Coat(0xF39A3E, light: 0xFFC777, dark: 0xCF6A1B, eye: 0x7FB83E).with { $0.marks.x = 0.85; $0.face.w = 0.7; $0.ends = V4(1, 0.12, 0.5, 0.8); $0.more = V4(0.7, 0, 0, 2) },
    "tabby": Coat(0xA9AFB6, light: 0xDADDE0, dark: 0x4E555E, eye: 0xC8D94A).with { $0.marks.x = 0.95; $0.face.w = 0.8; $0.ends = V4(1, 0.16, 0.6, 1); $0.more = V4(0.8, 0, 0, 3) },
    "blue": Coat(0x7C8CA3, light: 0x99A8BC, dark: 0x5C6B82, eye: 0x8FD14F, nose: 0x6A7185, ear: 0xB7A3AE).with { $0.face.w = 0.6; $0.ends = V4(0, 0, 0.5, 0.8); $0.more = V4(0.4, 0.45, 0, 4) },
    "white": Coat(0xFDFAF4, light: 0xFFFFFF, dark: 0xE9E1D6, eye: 0x3FA7F2, eye2: 0xFFBE1A, nose: 0xF29AA2, ear: 0xF7BDBB, ink: 0x3B332F).with { $0.ends = V4(0, 0, 0.9, 1.4); $0.more = V4(0, 0, 0, 5) },
    "siamese": Coat(0xF3E8D3, light: 0xFFF8EA, dark: 0x4A342A, eye: 0x45A5F0, nose: 0x5B4038, ear: 0x8A6A5E).with { $0.marks.w = 1; $0.ends = V4(0, 0, 0.4, 0.7); $0.more = V4(0.5, 0, 0.95, 6) },
    "tuxedo": Coat(0x26262B, light: 0x3A3A42, dark: 0x141418, eye: 0x86CC5A, nose: 0xE8848A, ear: 0x8D6A6E, ink: 0x08080A, paleWhiskers: true).with { $0.whites = V4(1.05, 1.0, 1.05, 0.2); $0.ends = V4(0, -0.13, 0.5, 0.8); $0.more = V4(0, 0.4, 0, 1.5) },
    "calico": Coat(0xFFFAF0, light: 0xFFFFFF, dark: 0x3A302C, eye: 0x9CCB4A, a: 0x3A302C, b: 0xF0933B).with { $0.marks.z = 1; $0.whites = V4(1, 1.0, 0, 0); $0.ends = V4(1, 0, 0.6, 1.0); $0.more = V4(0, 0, 0, 7) },
    "leopard": Coat(0xF0B95F, light: 0xFFE9BE, dark: 0x3E2616, eye: 0xB9D64C, nose: 0xC77466, a: 0xC98434).with { $0.marks.y = 1; $0.whites.x = 0.95; $0.face.w = 0.6; $0.ends = V4(1, 0.12, 0.4, 0.6); $0.more = V4(1, 0, 0, 8) },
    "tiger": Coat(0xF58A22, light: 0xFFF3DC, dark: 0x211713, eye: 0xF0C52E, nose: 0xE07A74).with { $0.marks.x = 1; $0.whites = V4(1.25, 0, 0.9, 0); $0.face.w = 0.9; $0.ends = V4(1, 0.1, 0.9, 0.7); $0.more = V4(1, 0, 0, 9) },
    "ginger": Coat(0xE5771E, light: 0xFBB443, dark: 0x7C3410, eye: 0xFFD23F, nose: 0xEA7F7C).with { $0.marks.x = 0.95; $0.whites = V4(1.05, 0.75, 1, 0.2); $0.face.w = 0.85; $0.ends = V4(1.5, 0.16, 1.1, 1.8); $0.more = V4(0.5, 0, 0, 10) },
    "ragdoll": Coat(0xFFFBF5, light: 0xFFFFFF, dark: 0x57504E, eye: 0x3E9FEF, nose: 0xEE6F8A, ink: 0x2A2423).with { $0.whites = V4(1.0, 1.1, 0, 0); $0.face.x = 1; $0.ends = V4(0, 0.88, 1.9, 3.0); $0.more = V4(0, 0, 0.9, 11) },
    "brown": Coat(0x94795F, light: 0xCDB291, dark: 0x33261E, eye: 0xFFCB2E, nose: 0xE07B55).with { $0.marks.x = 1; $0.whites = V4(1.0, 0, 0.95, 0.18); $0.face.w = 0.9; $0.ends = V4(1, 0.2, 0.8, 1.2); $0.more = V4(0.6, 0, 0, 12) },
    "golden": Coat(0xEFC873, light: 0xFFF0CC, dark: 0x86602C, eye: 0x4CC9BE, nose: 0xE77350).with { $0.whites = V4(1.0, 0, 0.7, 0); $0.face = V4(0, 0.75, 0, 0.6); $0.ends = V4(0, 0.42, 1.3, 2.2); $0.more = V4(1, 0.8, 0.8, 13) },
    "cocoa": Coat(0x33353F, light: 0x474A57, dark: 0x5A3A2B, eye: 0xF2A02E, nose: 0x4A3330, ear: 0x9A7468, ink: 0x0B0A0C, a: 0x363A46, b: 0x5E3E2E, paleWhiskers: true).with { $0.whites = V4(1.1, 0.8, 1.2, 0.24); $0.face.z = 1; $0.ends = V4(0, 0.2, 0.7, 1); $0.more = V4(0, 0.85, 0, 14) },
    "masked": Coat(0xFFFBF3, light: 0xFFFFFF, dark: 0x54423A, eye: 0xFFC92B, nose: 0xE98270, a: 0xE66F28, b: 0x54423A).with { $0.marks.z = 1; $0.whites = V4(1.25, 0.95, 0, 0); $0.face.x = 1.5; $0.ends = V4(1, 0.1, 0.8, 1.2); $0.more = V4(0, 0, 0.9, 2.4) },
]
