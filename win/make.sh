#!/bin/zsh
# On the Mac, after changing anything in src/: writes the files the Windows version takes from it (shader, characters, portraits, icon). Then run build.ps1 on Windows.
set -e; cd "${0:A:h}/.."; [[ -x build/painter ]] || ./build.sh; python3 win/port.py; build/painter dump 1 win/who.txt; cp build/menu-cats.png win/
python3 - <<'P'
import struct, subprocess, tempfile, pathlib
ps = []
with tempfile.TemporaryDirectory() as t:
    for n in (16, 20, 24, 32, 48, 64, 256): f = pathlib.Path(t) / 'i.png'; subprocess.run(['build/painter', 'icon', str(n), str(f)], check=True); ps.append((n, f.read_bytes()))
o = struct.pack('<HHH', 0, 1, len(ps)); at = 6 + 16 * len(ps); body = b''
for n, d in ps: o += struct.pack('<BBBBHHII', n % 256, n % 256, 0, 0, 1, 32, len(d), at + len(body)); body += d
pathlib.Path('win/cat.ico').write_bytes(o + body)
P
ls win
