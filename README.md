# Cat Cursor

A cat that chases a laser dot, as your real mouse pointer. The dot is where you point; the cat runs after it, sits down, washes, naps, swats when you click and holds on when you drag.

33 characters: 10 cats, 6 sticker cats, 12 animals (fox, shiba, bunny, panda, honey bear, red panda, raccoon, mouse, pig, koala, little dragon, Christmas reindeer) and 5 from old stories (Cheshire Cat, White Rabbit, Monkey King, nine-tailed fox, Puss in Boots).

Everything is drawn and voiced by the code in this folder. There are no image files, sound files, downloads, web pages or network connections in it.

## Mac

Needs Apple silicon and macOS 14 or later. To build: the Command Line Tools (`xcode-select --install`), then

    ./build.sh            # makes build/Cat Cursor.app
    ./build.sh install    # and puts it in Applications
    ./dmg.sh              # packs the installed app as Cat Cursor.dmg

It lives in the menu bar. On or off from anywhere: control + option + command + C.

## Windows

Needs 64-bit Windows 10 or 11. In the `win` folder:

    powershell -ExecutionPolicy Bypass -File build.ps1

This uses the C# and shader compilers that are part of Windows and makes one file, `CatCursor.exe`. It lives next to the clock. On or off from anywhere: Ctrl + Alt + Shift + C.

The program is not signed. Windows may warn about it, and with Smart App Control on, Windows may refuse to start it.

## How it works

| File | What it does |
|---|---|
| `src/cat.metal` | the body as one smooth shape, its fur, eyes and ink line |
| `src/Coats.swift`, `src/Animals.swift` | colours and proportions of every character |
| `src/Moves.swift` | the 22 moves, as poses |
| `src/Sheet.swift` | the list of moves and the menu |
| `src/painter.swift` | draws all 1,636 pictures of a character once, into a small file |
| `src/Mind.swift` | what the cat does and when |
| `src/Voice.swift` | meows, barks, purrs and sleigh bells, from arithmetic |
| `src/main.swift` | the Mac app: window, menu, mouse |
| `win/` | the Windows app. `Cat.cs` copies `Moves` and `Mind`; `win/make.sh` turns the shader and the characters into their Windows form |

The first time you pick a character or a size, its pictures are drawn (5 to 30 seconds on an M5, depending on size; up to a minute on a small PC). After that the app only shows them, one at a time.

## Tests

    test/all.sh           # draws every picture of every character: none may be empty or cut off
    test/MindTest.swift   # every mouse movement and trick, without a screen
    test/VoiceTest.swift  # every voice: length, level, no clicks

`mindtest trace` and `CatCursor.exe --trace out.txt` must print the same numbers, and so must `painter poses` and `CatCursor.exe --poses`.
