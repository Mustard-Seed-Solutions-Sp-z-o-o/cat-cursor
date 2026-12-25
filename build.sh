#!/bin/zsh
# Build "Cat Cursor.app" into build/. With "install" as the first word it also replaces the one in Applications.
set -e
cd "${0:A:h}"; ID=${ID:-local.dali.catcursor}; A="build/Cat Cursor.app"; rm -rf "$A"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"; F=(-O -swift-version 5 -target arm64-apple-macos14)
swiftc $F -parse-as-library -o build/painter src/painter.swift src/Moves.swift src/Sheet.swift src/Coats.swift src/Animals.swift &
swiftc $F -o "$A/Contents/MacOS/CatCursor" src/main.swift src/Mind.swift src/Voice.swift src/Sheet.swift & wait
[[ -x build/painter && -x "$A/Contents/MacOS/CatCursor" ]]
build/painter menu 0.78 build/menu-cats.png
I=build/icon.iconset; mkdir -p $I; for s in 16 32 128 256 512; do build/painter icon $s $I/icon_${s}x${s}.png; build/painter icon $((s*2)) $I/icon_${s}x${s}@2x.png; done; iconutil -c icns -o build/icon.icns $I; rm -rf $I
cp build/painter "$A/Contents/MacOS/"; cp src/cat.metal src/menu.svg build/menu-cats.png build/icon.icns "$A/Contents/Resources/"
cat > "$A/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>$ID</string><key>CFBundleName</key><string>Cat Cursor</string><key>CFBundleExecutable</key><string>CatCursor</string>
<key>CFBundleIconFile</key><string>icon</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>3.0</string><key>CFBundleVersion</key><string>3</string>
<key>LSMinimumSystemVersion</key><string>14.0</string><key>LSUIElement</key><true/><key>NSAppSleepDisabled</key><true/><key>NSHighResolutionCapable</key><true/></dict></plist>
P
codesign --force -s - "$A/Contents/MacOS/painter"; codesign --force -s - "$A"; echo "built: $PWD/$A"
if [[ "$1" == install ]]; then pkill -x CatCursor 2>/dev/null || true; sleep 0.5; rm -rf "/Applications/Cat Cursor.app"; ditto "$A" "/Applications/Cat Cursor.app"; rm -rf "$A"; echo installed; fi
