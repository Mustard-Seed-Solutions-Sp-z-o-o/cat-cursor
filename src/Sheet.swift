// Which moments are drawn beforehand, and the list of cats. Shared by the painter and the app, so both count pictures the same way.
import Foundation
func ring(_ n: Int) -> [Double] { (0..<n).map { Double($0) * 2 * .pi / Double(n) } }        // two closures in one `let` line come out the same in Swift 6.4
let ring24 = ring(24)
let ring8 = ring(8)
let rest = [-Double.pi / 4, Double.pi / 4]
struct Clip { let name: String, headings: [Double], frames: Int, seconds: Double, loops: Bool; var start = 0 }
let clips: [Clip] = {
    var list = [
        Clip(name: "walk", headings: ring24, frames: 16, seconds: 0.6, loops: true), Clip(name: "run", headings: ring24, frames: 12, seconds: 0.34, loops: true),
        Clip(name: "sit", headings: rest, frames: 40, seconds: 5, loops: true), Clip(name: "down", headings: rest, frames: 8, seconds: 0.26, loops: false),
        Clip(name: "wash", headings: rest, frames: 40, seconds: 3.6, loops: false), Clip(name: "lie", headings: rest, frames: 8, seconds: 0.45, loops: false), Clip(name: "loaf", headings: rest, frames: 24, seconds: 4.4, loops: true),
        Clip(name: "curl", headings: rest, frames: 10, seconds: 0.8, loops: false), Clip(name: "sleep", headings: rest, frames: 24, seconds: 4, loops: true), Clip(name: "wake", headings: rest, frames: 20, seconds: 1.3, loops: false),
        Clip(name: "batL", headings: ring8, frames: 8, seconds: 0.3, loops: false), Clip(name: "batR", headings: ring8, frames: 8, seconds: 0.3, loops: false), Clip(name: "pounce", headings: ring8, frames: 16, seconds: 0.72, loops: false),
        Clip(name: "knead", headings: rest, frames: 14, seconds: 0.62, loops: true), Clip(name: "hold", headings: rest, frames: 10, seconds: 0.5, loops: true),
        Clip(name: "meow", headings: rest, frames: 12, seconds: 0.8, loops: false), Clip(name: "mew", headings: rest, frames: 10, seconds: 0.5, loops: false), Clip(name: "purr", headings: rest, frames: 24, seconds: 1.6, loops: true),
        Clip(name: "dizzy", headings: rest, frames: 44, seconds: 2.6, loops: false), Clip(name: "roll", headings: [-1.2, 1.2], frames: 30, seconds: 1.9, loops: false), Clip(name: "dance", headings: rest, frames: 16, seconds: 0.8, loops: true), Clip(name: "chase", headings: [0], frames: 40, seconds: 1.4, loops: false)]
    var at = 0; for i in list.indices { list[i].start = at; at += list[i].headings.count * list[i].frames }; return list
}()
let clipNamed = Dictionary(uniqueKeysWithValues: clips.map { ($0.name, $0) }), pictures = clips.last!.start + clips.last!.headings.count * clips.last!.frames
let reach = 26.0                                                                    // the dot lies this far in front of the cat's middle
/// Everyone in the menu: name, key, how high the voice is, and what kind of voice.
struct Who { let name: String, key: String, voice: Double, kind: String; init(_ n: String, _ k: String, _ v: Double, _ s: String = "meow") { name = n; key = k; voice = v; kind = s } }
let sections: [(title: String, who: [Who])] = [
    ("Cats", [Who("Black cat", "black", 1.06), Who("Orange cat", "orange", 0.88), Who("Grey tabby", "tabby", 1.0), Who("Russian blue", "blue", 0.94), Who("White cat", "white", 1.14), Who("Siamese", "siamese", 0.9), Who("Tuxedo", "tuxedo", 1.02), Who("Calico", "calico", 1.1), Who("Leopard", "leopard", 0.76), Who("Tiger", "tiger", 0.68)]),
    ("Sticker cats", [Who("Ginger tabby", "ginger", 0.92), Who("Ragdoll", "ragdoll", 1.08), Who("Brown tabby", "brown", 0.96), Who("Golden shaded", "golden", 1.12), Who("Cocoa tuxedo", "cocoa", 0.84), Who("Masked calico", "masked", 1.04)]),
    ("Animals", [Who("Fox", "fox", 1, "yip"), Who("Shiba", "shiba", 1, "bark"), Who("Bunny", "bunny", 0.9, "squeak"), Who("Panda", "panda", 1.15, "growl"), Who("Honey bear", "bear", 1, "growl"), Who("Red panda", "redpanda", 0.7, "squeak"), Who("Raccoon", "raccoon", 0.8, "chatter"), Who("Mouse", "mouse", 1.3, "squeak"), Who("Pig", "pig", 1, "oink"), Who("Koala", "koala", 0.85, "growl"), Who("Little dragon", "dragon", 1, "roar"), Who("Christmas reindeer", "reindeer", 1, "bells")]),
    ("Storybook", [Who("Cheshire Cat", "cheshire", 0.8), Who("White Rabbit", "whiterabbit", 1, "squeak"), Who("Monkey King", "monkeyking", 1.1, "chatter"), Who("Nine-tailed fox", "ninetails", 1.15, "yip"), Who("Puss in Boots", "puss", 0.9)])]
let everyone = sections.flatMap { $0.who }
