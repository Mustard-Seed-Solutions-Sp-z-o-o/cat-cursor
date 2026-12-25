# Cat Cursor

<img src="https://github.com/user-attachments/assets/fa7c0fe3-b4e0-4617-9ebb-9e1cf4fd4cb7" width="1600" alt="Cat Cursor for Mac and Windows: eight of the characters standing in a row">

A cat that chases a laser dot, as your real mouse pointer. The dot is where you point; the cat runs after it, sits down, washes, naps, swats when you click and holds on when you drag.

33 characters: 10 cats, 6 sticker cats, 12 animals (fox, shiba, bunny, panda, honey bear, red panda, raccoon, mouse, pig, koala, little dragon, Christmas reindeer) and 5 from old stories (Cheshire Cat, White Rabbit, Monkey King, nine-tailed fox, Puss in Boots).

**[Try it in your browser](https://mustard-seed-solutions-sp-z-o-o.github.io/cat-cursor/)**: open the page and your pointer turns into a random animal.

**[Download Cat Cursor](https://github.com/Mustard-Seed-Solutions-Sp-z-o-o/cat-cursor/releases/latest)**: version 3.0 for Mac, and a test version for Windows. Your computer may warn you the first time you open it; the download page says what to do.

https://github.com/user-attachments/assets/3535ce64-ddaf-44c2-8e44-8ecd05fc4912

| | |
|---|---|
| <img src="https://github.com/user-attachments/assets/831f4bd2-fec9-44d3-bd47-97f92d06af91" alt="A calico cat swats at a folder on a Mac desktop"><br>Click, and it swats | <img src="https://github.com/user-attachments/assets/d93dab2d-09e3-4ea2-a0c3-a2c1388abc8e" alt="A little dragon runs across a window full of character pictures"><br>33 characters to pick from |
| <img src="https://github.com/user-attachments/assets/a21e8811-f30d-4df4-a492-404979f5f454" alt="A nine-tailed fox drags a photo onto a folder on a Windows desktop"><br>On Windows too: it holds on when you drag | <img src="https://github.com/user-attachments/assets/4ed84fb6-b656-4bb3-8af4-f101de065dd4" alt="The Monkey King sits down with stars around his head"><br>Shake the mouse, and it gets dizzy |

The desktops in the video and the pictures are simulated. The characters and their moves come from the app.

Inspired by the cat cursor website by [@bitan_builds](https://x.com/bitan_builds). Thank you! This is a separate app with its own drawings and code.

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
