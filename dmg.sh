#!/bin/zsh
# Pack the installed app (run ./build.sh first) as "Cat Cursor.dmg":  ./dmg.sh
set -e
cd "${0:A:h}"; A="${APP:-/Applications/Cat Cursor.app}"; codesign --verify --deep --strict "$A"
T=$(mktemp -d); chmod 755 "$T"; trap 'rm -rf "${T:?}"' EXIT
ditto "$A" "$T/Cat Cursor.app"; ln -s /Applications "$T/Applications"
cat > "$T/How to open.txt" <<'X'
Cat Cursor: a cat that chases a laser dot, as your Mac's pointer.
Needs an Apple silicon Mac (M1 or later) with macOS 14 or later.

1. Drag Cat Cursor onto Applications.
2. Open it from Applications. It lives in the menu bar (cat icon), not in the Dock.
3. If macOS says it cannot check the app: close the message, open System Settings >
   Privacy & Security, scroll down and click Open Anyway. This is needed once,
   because the app is not registered with Apple. Only do it if you trust who sent it.

Cat on or off, anywhere: control + option + command + C.
If you keep it in the Dock, a click on its icon does the same.
To remove it: Quit from its menu, then move the app to the Trash.
X
rm -f "Cat Cursor.dmg"; hdiutil create -quiet -volname "Cat Cursor" -srcfolder "$T" -fs HFS+ -format UDZO -imagekey zlib-level=9 "Cat Cursor.dmg"
hdiutil verify -quiet "Cat Cursor.dmg"; echo "made: $PWD/Cat Cursor.dmg"
